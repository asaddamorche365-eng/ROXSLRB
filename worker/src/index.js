// ROXSLOB server — Cloudflare Worker + D1 (accounts, friends, maps) + Durable Object (live map relay)

const ZONE_COUNT = 11;                    // must match TELEPORT_ZONES in the game
const SESSION_MS = 180 * 24 * 3600 * 1000;   // sliding: renewed every time you open the game
const ONLINE_MS = 40 * 1000;             // "online" = lobby poll in the last 40s
const ROOM_ALIVE_MS = 6 * 3600 * 1000;   // a map vanishes after 6h without players
const ROOM_PURGE_MS = 30 * 24 * 3600 * 1000;   // my own maps stay in my list for 30 days
const INVITE_MS = 24 * 3600 * 1000;
const MAX_FRIENDS = 100;
const MAX_ROOMS_PER_USER = 4;
const RESERVED = new Set(['bot', 'admin', 'system', 'root', 'null', 'undefined', 'roxslob', 'moderator', 'support']);
const CODE_ALPHABET = 'ABCDEFGHJKLMNPQRSTUVWXYZ23456789';

const enc = new TextEncoder();

// ---------------------------------------------------------------- helpers
class HttpError extends Error {
  constructor(status, message) { super(message); this.status = status; }
}

const CORS = {
  'Access-Control-Allow-Origin': '*',
  'Access-Control-Allow-Headers': 'Authorization, Content-Type',
  'Access-Control-Allow-Methods': 'GET, POST, PUT, DELETE, OPTIONS',
  'Access-Control-Max-Age': '86400',
};

function json(data, status = 200) {
  return new Response(JSON.stringify(data), {
    status,
    headers: { 'Content-Type': 'application/json; charset=utf-8', 'Cache-Control': 'no-store', ...CORS },
  });
}

async function readBody(req) {
  const text = await req.text();
  if (text.length > 8192) throw new HttpError(413, 'Request too large');
  if (!text) return {};
  try {
    const v = JSON.parse(text);
    return v && typeof v === 'object' ? v : {};
  } catch { throw new HttpError(400, 'Bad JSON'); }
}

function bytesToB64(bytes) {
  let s = '';
  bytes = new Uint8Array(bytes);
  for (let i = 0; i < bytes.length; i++) s += String.fromCharCode(bytes[i]);
  return btoa(s);
}
function b64ToBytes(b64) {
  const s = atob(b64);
  const out = new Uint8Array(s.length);
  for (let i = 0; i < s.length; i++) out[i] = s.charCodeAt(i);
  return out;
}
function randomToken(n = 32) {
  return bytesToB64(crypto.getRandomValues(new Uint8Array(n))).replace(/\+/g, '-').replace(/\//g, '_').replace(/=+$/, '');
}
async function sha256hex(str) {
  const d = await crypto.subtle.digest('SHA-256', enc.encode(str));
  return [...new Uint8Array(d)].map((b) => b.toString(16).padStart(2, '0')).join('');
}
async function hashPassword(password, saltBytes) {
  const key = await crypto.subtle.importKey('raw', enc.encode(password), 'PBKDF2', false, ['deriveBits']);
  // 100,000 is the maximum iteration count Workers allow for PBKDF2
  const bits = await crypto.subtle.deriveBits({ name: 'PBKDF2', hash: 'SHA-256', salt: saltBytes, iterations: 100000 }, key, 256);
  return bytesToB64(bits);
}
function safeEqual(a, b) {
  if (a.length !== b.length) return false;
  let r = 0;
  for (let i = 0; i < a.length; i++) r |= a.charCodeAt(i) ^ b.charCodeAt(i);
  return r === 0;
}
const pairKey = (a, b) => (a < b ? `${a}:${b}` : `${b}:${a}`);
const clean = (s, max) => String(s ?? '').replace(/[\u0000-\u001f\u007f<>]/g, '').replace(/\s+/g, ' ').trim().slice(0, max);

function genCode() {
  const bytes = crypto.getRandomValues(new Uint8Array(6));
  let out = '';
  for (const b of bytes) out += CODE_ALPHABET[b % CODE_ALPHABET.length];
  return out;
}

async function limited(env, key, max, windowMs) {
  const now = Date.now();
  const row = await env.DB.prepare('SELECT n, window_end FROM auth_fail WHERE k = ?').bind(key).first();
  if (!row || row.window_end < now) {
    await env.DB.prepare('INSERT OR REPLACE INTO auth_fail (k, n, window_end) VALUES (?, 1, ?)').bind(key, now + windowMs).run();
    return false;
  }
  if (row.n >= max) return true;
  await env.DB.prepare('UPDATE auth_fail SET n = n + 1 WHERE k = ?').bind(key).run();
  return false;
}

async function authUser(req, env) {
  const h = req.headers.get('Authorization') || '';
  const m = h.match(/^Bearer ([\w-]{20,80})$/);
  if (!m) return null;
  const th = await sha256hex(m[1]);
  return await env.DB.prepare(
    `SELECT u.id, u.username, u.avatar, u.room_id FROM sessions s JOIN users u ON u.id = s.user_id
     WHERE s.token_hash = ? AND s.expires_at > ?`
  ).bind(th, Date.now()).first();
}
async function requireUser(req, env) {
  const u = await authUser(req, env);
  if (!u) throw new HttpError(401, 'Please log in again');
  return u;
}

// keep the login alive: push the expiry forward (at most once an hour per session)
async function renewSession(req, env) {
  const m = (req.headers.get('Authorization') || '').match(/^Bearer ([\w-]{20,80})$/);
  if (!m) return;
  const now = Date.now();
  await env.DB.prepare('UPDATE sessions SET expires_at = ? WHERE token_hash = ? AND expires_at < ?')
    .bind(now + SESSION_MS, await sha256hex(m[1]), now + SESSION_MS - 3600 * 1000).run();
}

async function newSession(env, userId) {
  const token = randomToken(32);
  const th = await sha256hex(token);
  const now = Date.now();
  await env.DB.batch([
    env.DB.prepare('DELETE FROM sessions WHERE expires_at < ?').bind(now),
    env.DB.prepare('INSERT INTO sessions (token_hash, user_id, expires_at) VALUES (?, ?, ?)').bind(th, userId, now + SESSION_MS),
  ]);
  return token;
}

const publicUser = (u) => ({ id: u.id, username: u.username, avatar: u.avatar ? safeParse(u.avatar) : null });
function safeParse(s) { try { return JSON.parse(s); } catch { return null; } }

function sanitizeAvatar(a) {
  if (!a || typeof a !== 'object') throw new HttpError(400, 'Bad avatar');
  const num = (v, lo, hi, d) => (Number.isFinite(v) ? Math.min(hi, Math.max(lo, v)) : d);
  const body = a.body || {}, mk = a.makeup || {};
  return {
    name: clean(a.name, 16) || 'BloxPlayer',
    gender: a.gender === 'female' ? 'female' : 'male',
    hair: /^[\w-]{0,24}$/.test(a.hair || '') ? (a.hair || '') : '',
    hairColor: num(a.hairColor, 0, 0xffffff, 0),
    body: { height: num(body.height, 0.8, 1.2, 1), waist: num(body.waist, 0.8, 1.2, 1), hips: num(body.hips, 0.8, 1.4, 1) },
    makeup: { lip: num(mk.lip, 0, 0xffffff, 0), shadow: num(mk.shadow, 0, 0xffffff, 0), blush: num(mk.blush, 0, 2, 1) },
    skinColor: num(a.skinColor, 0, 0xffffff, 0xe0ac7c),
    outfitColor: num(a.outfitColor, 0, 0xffffff, 0x27242f),
  };
}

async function areFriends(env, a, b) {
  const r = await env.DB.prepare("SELECT 1 AS ok FROM friendships WHERE pair_key = ? AND status = 'accepted'").bind(pairKey(a, b)).first();
  return !!r;
}

async function canJoin(env, user, room) {
  if (room.owner_id === user.id) return true;
  const inv = await env.DB.prepare('SELECT 1 AS ok FROM invites WHERE room_id = ? AND to_user = ?').bind(room.id, user.id).first();
  if (inv) return true;
  if (room.visibility === 'public') return true;
  if (room.visibility === 'friends') return areFriends(env, room.owner_id, user.id);
  return false;
}

const roomOut = (r, extra = {}) => ({
  id: r.id, name: r.name, zone: r.zone, max: r.max_players, visibility: r.visibility,
  players: r.players, owner: r.owner_name, mine: !!r.mine, ...extra,
});

async function getRoom(env, id) {
  id = String(id || '').toUpperCase();
  if (!/^[A-Z0-9]{6}$/.test(id)) return null;
  return await env.DB.prepare(
    'SELECT r.*, u.username AS owner_name FROM rooms r JOIN users u ON u.id = r.owner_id WHERE r.id = ?'
  ).bind(id).first();
}

// ---------------------------------------------------------------- routes
async function register(req, env) {
  const ip = req.headers.get('CF-Connecting-IP') || 'local';
  if (await limited(env, `reg|${ip}`, 10, 3600 * 1000)) throw new HttpError(429, 'Too many sign-ups from here. Try later.');
  const { username, password } = await readBody(req);
  const name = String(username || '').trim();
  if (!/^[A-Za-z0-9_]{3,16}$/.test(name)) throw new HttpError(400, 'Username: 3-16 letters, numbers or _');
  if (RESERVED.has(name.toLowerCase())) throw new HttpError(400, 'That username is reserved');
  const pw = String(password || '');
  if (pw.length < 6 || pw.length > 72) throw new HttpError(400, 'Password must be 6-72 characters');

  const salt = crypto.getRandomValues(new Uint8Array(16));
  const hash = await hashPassword(pw, salt);
  const now = Date.now();
  let res;
  try {
    res = await env.DB.prepare(
      'INSERT INTO users (username, username_lc, pass_hash, pass_salt, created_at, last_seen) VALUES (?, ?, ?, ?, ?, ?)'
    ).bind(name, name.toLowerCase(), hash, bytesToB64(salt), now, now).run();
  } catch (e) {
    if (String(e && e.message).includes('UNIQUE')) throw new HttpError(409, 'Username already taken');
    throw e;
  }
  const id = res.meta.last_row_id;
  const token = await newSession(env, id);
  return json({ token, user: { id, username: name, avatar: null } }, 201);
}

async function login(req, env) {
  const ip = req.headers.get('CF-Connecting-IP') || 'local';
  const { username, password } = await readBody(req);
  const name = String(username || '').trim().toLowerCase();
  if (await limited(env, `login|${ip}`, 60, 600 * 1000) || await limited(env, `login|${ip}|${name}`, 8, 600 * 1000)) {
    throw new HttpError(429, 'Too many tries. Wait 10 minutes.');
  }
  const u = await env.DB.prepare('SELECT * FROM users WHERE username_lc = ?').bind(name).first();
  // run the hash even for unknown users so timing does not reveal which usernames exist
  const salt = u ? b64ToBytes(u.pass_salt) : crypto.getRandomValues(new Uint8Array(16));
  const hash = await hashPassword(String(password || ''), salt);
  if (!u || !safeEqual(hash, u.pass_hash)) throw new HttpError(401, 'Wrong username or password');
  await env.DB.prepare('DELETE FROM auth_fail WHERE k = ?').bind(`login|${ip}|${name}`).run();
  const token = await newSession(env, u.id);
  return json({ token, user: publicUser(u) });
}

async function logout(req, env) {
  const h = req.headers.get('Authorization') || '';
  const m = h.match(/^Bearer ([\w-]{20,80})$/);
  if (m) await env.DB.prepare('DELETE FROM sessions WHERE token_hash = ?').bind(await sha256hex(m[1])).run();
  return json({ ok: true });
}

async function lobby(req, env) {
  const me = await requireUser(req, env);
  const now = Date.now();
  await env.DB.prepare('UPDATE users SET last_seen = ? WHERE id = ?').bind(now, me.id).run();
  await renewSession(req, env);

  const [frs, invs, live] = await Promise.all([
    env.DB.prepare(
      `SELECT f.status, f.requester_id, u.id AS uid, u.username, u.last_seen, u.room_id
       FROM friendships f JOIN users u ON u.id = CASE WHEN f.requester_id = ?1 THEN f.addressee_id ELSE f.requester_id END
       WHERE f.requester_id = ?1 OR f.addressee_id = ?1 LIMIT 250`
    ).bind(me.id).all(),
    env.DB.prepare(
      `SELECT i.room_id, i.created_at, r.name, r.zone, r.players, r.max_players, r.visibility, u.username AS from_name
       FROM invites i JOIN rooms r ON r.id = i.room_id JOIN users u ON u.id = i.from_user
       WHERE i.to_user = ? AND i.created_at > ? AND r.last_active > ? ORDER BY i.created_at DESC LIMIT 30`
    ).bind(me.id, now - INVITE_MS, now - ROOM_ALIVE_MS).all(),
    env.DB.prepare("SELECT COUNT(*) AS n FROM rooms WHERE visibility = 'public' AND players > 0 AND last_active > ?").bind(now - ROOM_ALIVE_MS).first(),
  ]);

  const friends = [], incoming = [], outgoing = [];
  const roomIds = new Set();
  for (const r of frs.results) {
    if (r.status === 'accepted') {
      if (r.room_id) roomIds.add(r.room_id);
      friends.push(r);
    } else if (r.requester_id === me.id) outgoing.push({ username: r.username });
    else incoming.push({ username: r.username });
  }
  // which of the maps my friends are standing in can I join?
  const friendRooms = {};
  for (const id of [...roomIds].slice(0, 40)) {
    const room = await getRoom(env, id);
    if (room && room.last_active > now - ROOM_ALIVE_MS && await canJoin(env, me, room)) {
      friendRooms[id] = { id: room.id, name: room.name, players: room.players, max: room.max_players };
    }
  }
  return json({
    me: publicUser(me),
    friends: friends.map((f) => {
      const inRoom = f.room_id && friendRooms[f.room_id] ? friendRooms[f.room_id] : null;
      return {
        username: f.username,
        online: f.last_seen > now - ONLINE_MS || !!f.room_id,
        lastSeen: f.last_seen,
        room: inRoom,
      };
    }).sort((a, b) => (b.online - a.online) || a.username.localeCompare(b.username)),
    incoming, outgoing,
    invites: invs.results.map((i) => ({
      room: i.room_id, name: i.name, zone: i.zone, players: i.players, max: i.max_players, from: i.from_name, at: i.created_at,
    })),
    liveRooms: live ? live.n : 0,
  });
}

async function friendRequest(req, env) {
  const me = await requireUser(req, env);
  const { username } = await readBody(req);
  const lc = String(username || '').trim().toLowerCase();
  if (!lc) throw new HttpError(400, 'Type a username');
  const other = await env.DB.prepare('SELECT id, username FROM users WHERE username_lc = ?').bind(lc).first();
  if (!other) throw new HttpError(404, 'No player with that username');
  if (other.id === me.id) throw new HttpError(400, "That's you!");
  const key = pairKey(me.id, other.id);
  const existing = await env.DB.prepare('SELECT * FROM friendships WHERE pair_key = ?').bind(key).first();
  if (existing) {
    if (existing.status === 'accepted') throw new HttpError(409, 'Already friends');
    if (existing.requester_id === me.id) throw new HttpError(409, 'Request already sent');
    await env.DB.prepare("UPDATE friendships SET status = 'accepted' WHERE pair_key = ?").bind(key).run();
    return json({ ok: true, accepted: true, username: other.username });
  }
  const cnt = await env.DB.prepare("SELECT COUNT(*) AS n FROM friendships WHERE requester_id = ? OR addressee_id = ?").bind(me.id, me.id).first();
  if (cnt.n >= MAX_FRIENDS) throw new HttpError(409, 'Friend list is full');
  await env.DB.prepare("INSERT INTO friendships (pair_key, requester_id, addressee_id, status, created_at) VALUES (?, ?, ?, 'pending', ?)")
    .bind(key, me.id, other.id, Date.now()).run();
  return json({ ok: true, accepted: false, username: other.username });
}

async function friendRespond(req, env) {
  const me = await requireUser(req, env);
  const { username, accept } = await readBody(req);
  const other = await env.DB.prepare('SELECT id FROM users WHERE username_lc = ?').bind(String(username || '').toLowerCase()).first();
  if (!other) throw new HttpError(404, 'Player not found');
  const key = pairKey(me.id, other.id);
  if (accept) {
    const r = await env.DB.prepare("UPDATE friendships SET status = 'accepted' WHERE pair_key = ? AND addressee_id = ? AND status = 'pending'").bind(key, me.id).run();
    if (!r.meta.changes) throw new HttpError(404, 'No request from that player');
  } else {
    await env.DB.prepare("DELETE FROM friendships WHERE pair_key = ? AND status = 'pending'").bind(key).run();
  }
  return json({ ok: true });
}

async function friendRemove(req, env) {
  const me = await requireUser(req, env);
  const { username } = await readBody(req);
  const other = await env.DB.prepare('SELECT id FROM users WHERE username_lc = ?').bind(String(username || '').toLowerCase()).first();
  if (other) await env.DB.prepare('DELETE FROM friendships WHERE pair_key = ?').bind(pairKey(me.id, other.id)).run();
  return json({ ok: true });
}

async function listRooms(req, env) {
  const me = await requireUser(req, env);
  const now = Date.now();
  const rows = await env.DB.prepare(
    `SELECT r.*, u.username AS owner_name FROM rooms r JOIN users u ON u.id = r.owner_id
     WHERE r.owner_id = ?2 OR (r.last_active > ?1 AND (
       r.visibility = 'public'
       OR EXISTS (SELECT 1 FROM invites i WHERE i.room_id = r.id AND i.to_user = ?2)
       OR (r.visibility = 'friends' AND EXISTS (
            SELECT 1 FROM friendships f WHERE f.status = 'accepted'
            AND f.pair_key = (CASE WHEN r.owner_id < ?2 THEN CAST(r.owner_id AS TEXT) || ':' || CAST(?2 AS TEXT)
                                   ELSE CAST(?2 AS TEXT) || ':' || CAST(r.owner_id AS TEXT) END)))
     ))
     ORDER BY (r.owner_id = ?2) DESC, r.players DESC, r.last_active DESC LIMIT 60`
  ).bind(now - ROOM_ALIVE_MS, me.id).all();
  const friendIds = await env.DB.prepare(
    "SELECT CASE WHEN requester_id = ?1 THEN addressee_id ELSE requester_id END AS fid FROM friendships WHERE status = 'accepted' AND (requester_id = ?1 OR addressee_id = ?1)"
  ).bind(me.id).all();
  const fset = new Set(friendIds.results.map((f) => f.fid));
  return json({
    rooms: rows.results.map((r) => roomOut({ ...r, players: r.last_active > now - ROOM_ALIVE_MS ? r.players : 0, mine: r.owner_id === me.id }, { friend: fset.has(r.owner_id) })),
  });
}

async function createRoom(req, env) {
  const me = await requireUser(req, env);
  const b = await readBody(req);
  const name = clean(b.name, 24) || `${me.username}'s map`;
  const zone = Number.isInteger(b.zone) && b.zone >= 0 && b.zone < ZONE_COUNT ? b.zone : 0;
  const max = Number.isInteger(b.max) ? Math.min(10, Math.max(2, b.max)) : 4;
  const visibility = ['invite', 'friends', 'public'].includes(b.visibility) ? b.visibility : 'friends';
  const now = Date.now();

  // housekeeping: forget maps nobody has visited for a day
  await env.DB.batch([
    env.DB.prepare('DELETE FROM invites WHERE room_id IN (SELECT id FROM rooms WHERE last_active < ?)').bind(now - ROOM_PURGE_MS),
    env.DB.prepare('DELETE FROM rooms WHERE last_active < ?').bind(now - ROOM_PURGE_MS),
    env.DB.prepare('DELETE FROM tickets WHERE expires_at < ?').bind(now),
  ]);
  const mine = await env.DB.prepare('SELECT COUNT(*) AS n FROM rooms WHERE owner_id = ? AND last_active > ?').bind(me.id, now - ROOM_ALIVE_MS).first();
  if (mine.n >= MAX_ROOMS_PER_USER) throw new HttpError(409, `You can keep ${MAX_ROOMS_PER_USER} maps at once. Delete one first.`);

  for (let tries = 0; tries < 5; tries++) {
    const id = genCode();
    try {
      await env.DB.prepare(
        'INSERT INTO rooms (id, name, owner_id, zone, max_players, visibility, players, created_at, last_active) VALUES (?, ?, ?, ?, ?, ?, 0, ?, ?)'
      ).bind(id, name, me.id, zone, max, visibility, now, now).run();
      return json({ room: { id, name, zone, max, visibility, players: 0, owner: me.username, mine: true } }, 201);
    } catch (e) {
      if (!String(e && e.message).includes('UNIQUE')) throw e;
    }
  }
  throw new HttpError(500, 'Could not create map, try again');
}

async function roomInfo(req, env, id) {
  const me = await requireUser(req, env);
  const room = await getRoom(env, id);
  if (!room || (room.last_active < Date.now() - ROOM_ALIVE_MS && room.owner_id !== me.id)) throw new HttpError(404, 'Map not found (maybe it closed)');
  if (!(await canJoin(env, me, room))) throw new HttpError(403, 'This map is invite-only');
  return json({ room: roomOut({ ...room, mine: room.owner_id === me.id }) });
}

async function joinRoom(req, env, id) {
  const me = await requireUser(req, env);
  const room = await getRoom(env, id);
  if (!room || (room.last_active < Date.now() - ROOM_ALIVE_MS && room.owner_id !== me.id)) throw new HttpError(404, 'Map not found (maybe it closed)');
  if (!(await canJoin(env, me, room))) throw new HttpError(403, 'This map is invite-only');
  if (room.last_active > Date.now() - ROOM_ALIVE_MS && room.players >= room.max_players && me.room_id !== room.id) throw new HttpError(409, 'Map is full');
  const ticket = randomToken(24);
  const now = Date.now();
  await env.DB.batch([
    env.DB.prepare('DELETE FROM tickets WHERE expires_at < ?').bind(now),
    env.DB.prepare('INSERT INTO tickets (ticket, user_id, room_id, expires_at) VALUES (?, ?, ?, ?)').bind(ticket, me.id, room.id, now + 60000),
    env.DB.prepare('DELETE FROM invites WHERE room_id = ? AND to_user = ?').bind(room.id, me.id),
  ]);
  return json({ ticket, room: roomOut({ ...room, mine: room.owner_id === me.id }) });
}

async function inviteToRoom(req, env, id) {
  const me = await requireUser(req, env);
  const { username } = await readBody(req);
  const room = await getRoom(env, id);
  if (!room || (room.last_active < Date.now() - ROOM_ALIVE_MS && room.owner_id !== me.id)) throw new HttpError(404, 'Map not found');
  const isOwner = room.owner_id === me.id;
  if (!isOwner && (room.visibility === 'invite' || !(await canJoin(env, me, room)))) throw new HttpError(403, 'Only the host can invite to this map');
  const other = await env.DB.prepare('SELECT id, username FROM users WHERE username_lc = ?').bind(String(username || '').toLowerCase()).first();
  if (!other) throw new HttpError(404, 'No player with that username');
  if (other.id === me.id) throw new HttpError(400, "That's you!");
  if (!(await areFriends(env, me.id, other.id))) throw new HttpError(403, 'You can only invite friends');
  await env.DB.prepare('INSERT OR REPLACE INTO invites (room_id, to_user, from_user, created_at) VALUES (?, ?, ?, ?)')
    .bind(room.id, other.id, me.id, Date.now()).run();
  return json({ ok: true, username: other.username });
}

async function deleteRoom(req, env, id) {
  const me = await requireUser(req, env);
  const room = await getRoom(env, id);
  if (!room) return json({ ok: true });
  if (room.owner_id !== me.id) throw new HttpError(403, 'Only the host can delete a map');
  await env.DB.batch([
    env.DB.prepare('DELETE FROM rooms WHERE id = ?').bind(room.id),
    env.DB.prepare('DELETE FROM invites WHERE room_id = ?').bind(room.id),
    env.DB.prepare('UPDATE users SET room_id = NULL WHERE room_id = ?').bind(room.id),
  ]);
  try {
    await env.ROOM.get(env.ROOM.idFromName(room.id)).fetch('https://room/close', { method: 'POST' });
  } catch { /* nobody inside */ }
  return json({ ok: true });
}

async function dismissInvite(req, env) {
  const me = await requireUser(req, env);
  const { room } = await readBody(req);
  await env.DB.prepare('DELETE FROM invites WHERE room_id = ? AND to_user = ?').bind(String(room || '').toUpperCase(), me.id).run();
  return json({ ok: true });
}

async function saveAvatar(req, env) {
  const me = await requireUser(req, env);
  const { avatar } = await readBody(req);
  const clean_ = sanitizeAvatar(avatar);
  await env.DB.prepare('UPDATE users SET avatar = ? WHERE id = ?').bind(JSON.stringify(clean_), me.id).run();
  return json({ ok: true, avatar: clean_ });
}

async function wsConnect(req, env, id) {
  if ((req.headers.get('Upgrade') || '').toLowerCase() !== 'websocket') return new Response('Expected WebSocket', { status: 426 });
  const url = new URL(req.url);
  const ticket = url.searchParams.get('ticket') || '';
  const now = Date.now();
  const t = await env.DB.prepare('DELETE FROM tickets WHERE ticket = ? AND expires_at > ? RETURNING user_id, room_id').bind(ticket, now).first();
  if (!t || t.room_id !== String(id).toUpperCase()) return new Response('Bad ticket', { status: 401 });
  const [user, room] = await Promise.all([
    env.DB.prepare('SELECT id, username FROM users WHERE id = ?').bind(t.user_id).first(),
    env.DB.prepare('SELECT id, max_players FROM rooms WHERE id = ?').bind(t.room_id).first(),
  ]);
  if (!user || !room) return new Response('Gone', { status: 404 });
  const h = new Headers(req.headers);
  h.set('X-Rx-Uid', String(user.id));
  h.set('X-Rx-Id', 'u_' + user.username.toLowerCase());
  h.set('X-Rx-Name', user.username);
  h.set('X-Rx-Room', room.id);
  h.set('X-Rx-Max', String(room.max_players));
  return env.ROOM.get(env.ROOM.idFromName(room.id)).fetch(new Request(req, { headers: h }));
}

// ---------------------------------------------------------------- entry
export default {
  async fetch(req, env) {
    const url = new URL(req.url);
    const path = url.pathname;
    if (req.method === 'OPTIONS') return new Response(null, { status: 204, headers: CORS });
    try {
      let m;
      if (path.startsWith('/ws/') && (m = path.match(/^\/ws\/([A-Za-z0-9]{6})$/))) return await wsConnect(req, env, m[1]);
      if (!path.startsWith('/api/')) return env.ASSETS ? env.ASSETS.fetch(req) : new Response('Not found', { status: 404 });

      const method = req.method;
      if (path === '/api/register' && method === 'POST') return await register(req, env);
      if (path === '/api/login' && method === 'POST') return await login(req, env);
      if (path === '/api/logout' && method === 'POST') return await logout(req, env);
      if (path === '/api/me' && method === 'GET') { const u = await requireUser(req, env); await renewSession(req, env); return json({ user: publicUser(u) }); }
      if (path === '/api/me/avatar' && method === 'PUT') return await saveAvatar(req, env);
      if (path === '/api/lobby' && method === 'GET') return await lobby(req, env);
      if (path === '/api/friends/request' && method === 'POST') return await friendRequest(req, env);
      if (path === '/api/friends/respond' && method === 'POST') return await friendRespond(req, env);
      if (path === '/api/friends/remove' && method === 'POST') return await friendRemove(req, env);
      if (path === '/api/rooms' && method === 'GET') return await listRooms(req, env);
      if (path === '/api/rooms' && method === 'POST') return await createRoom(req, env);
      if (path === '/api/invites/dismiss' && method === 'POST') return await dismissInvite(req, env);
      if ((m = path.match(/^\/api\/rooms\/([A-Za-z0-9]{6})(?:\/(join|invite))?$/))) {
        const [, id, action] = m;
        if (!action && method === 'GET') return await roomInfo(req, env, id);
        if (!action && method === 'DELETE') return await deleteRoom(req, env, id);
        if (action === 'join' && method === 'POST') return await joinRoom(req, env, id);
        if (action === 'invite' && method === 'POST') return await inviteToRoom(req, env, id);
      }
      throw new HttpError(404, 'Not found');
    } catch (e) {
      if (e instanceof HttpError) return json({ error: e.message }, e.status);
      console.error(e && e.stack || e);
      return json({ error: 'Server error' }, 500);
    }
  },
};

// ---------------------------------------------------------------- live map (one Durable Object per map code)
export class RoomDO {
  constructor(state, env) {
    this.state = state;
    this.env = env;
    this.rate = new WeakMap();
    this.chatAt = new WeakMap();
  }

  open() {
    return this.state.getWebSockets().filter((w) => w.readyState === 1);
  }

  broadcast(obj, exceptId) {
    const msg = JSON.stringify(obj);
    for (const w of this.open()) {
      const a = w.deserializeAttachment();
      if (!a || a.id === exceptId) continue;
      try { w.send(msg); } catch { /* closing */ }
    }
  }

  async fetch(req) {
    const url = new URL(req.url);
    if (url.pathname === '/close') {
      for (const w of this.state.getWebSockets()) { try { w.close(4004, 'Map closed'); } catch {} }
      return new Response('ok');
    }
    if ((req.headers.get('Upgrade') || '').toLowerCase() !== 'websocket') return new Response('Expected WebSocket', { status: 426 });

    const me = {
      uid: Number(req.headers.get('X-Rx-Uid')),
      id: req.headers.get('X-Rx-Id'),
      name: req.headers.get('X-Rx-Name'),
      room: req.headers.get('X-Rx-Room'),
    };
    const max = Number(req.headers.get('X-Rx-Max')) || 4;
    if (!me.id || !me.room) return new Response('Bad request', { status: 400 });

    // same account joining twice (second phone / refresh): the newest connection wins
    for (const w of this.open()) {
      const a = w.deserializeAttachment();
      if (a && a.id === me.id) { try { w.serializeAttachment({ ...a, replaced: true }); w.close(4001, 'Opened somewhere else'); } catch {} }
    }
    const others = this.open().map((w) => w.deserializeAttachment()).filter((a) => a && !a.replaced);
    if (others.length >= max) return new Response('Map is full', { status: 409 });

    const pair = new WebSocketPair();
    const [client, server] = Object.values(pair);
    this.state.acceptWebSocket(server);
    server.serializeAttachment(me);
    server.send(JSON.stringify({ t: 'welcome', id: me.id, max, players: others.map((a) => ({ id: a.id, name: a.name })) }));
    this.broadcast({ t: 'join', id: me.id, name: me.name }, me.id);

    this.state.waitUntil(this.report(me, true));
    if (!(await this.state.storage.getAlarm())) await this.state.storage.setAlarm(Date.now() + 5 * 60 * 1000);
    return new Response(null, { status: 101, webSocket: client });
  }

  async webSocketMessage(ws, message) {
    if (typeof message !== 'string' || message.length > 4096) return;
    // gentle flood guard: ~40 messages / second
    const now = Date.now();
    let r = this.rate.get(ws);
    if (!r || now - r.t > 1000) { r = { t: now, n: 0 }; this.rate.set(ws, r); }
    if (++r.n > 40) return;

    let m;
    try { m = JSON.parse(message); } catch { return; }
    const me = ws.deserializeAttachment();
    if (!me || !m) return;

    if (m.t === 's' && m.st && typeof m.st === 'object') {
      this.broadcast({ t: 's', id: me.id, st: m.st }, me.id);
    } else if (m.t === 'e' && m.ev && typeof m.ev === 'object' && typeof m.to === 'string') {
      const ev = { ...m.ev, from: me.id };   // sender id is stamped by the server, it cannot be faked
      for (const w of this.open()) {
        const a = w.deserializeAttachment();
        if (a && a.id === m.to) { try { w.send(JSON.stringify({ t: 'e', ev })); } catch {} }
      }
    } else if (m.t === 'c' && typeof m.text === 'string') {
      // in-map chat: trimmed, max 200 chars, at most one message per 700 ms per player
      const text = m.text.trim().slice(0, 200);
      if (!text || Date.now() - (this.chatAt.get(ws) || 0) < 700) return;
      this.chatAt.set(ws, Date.now());
      this.broadcast({ t: 'c', id: me.id, name: me.name, text }, me.id);
    } else if (m.t === 'ping') {
      try { ws.send('{"t":"pong"}'); } catch {}
    }
  }

  async webSocketClose(ws, code, reason) {
    try { ws.close(code === 1005 ? 1000 : code, reason); } catch {}
    await this.left(ws);
  }

  async webSocketError(ws) {
    await this.left(ws);
  }

  async left(ws) {
    const me = ws.deserializeAttachment();
    if (!me) return;
    // if the same account already reconnected, do not announce a departure
    const still = this.open().some((w) => w !== ws && (w.deserializeAttachment() || {}).id === me.id);
    if (!still) this.broadcast({ t: 'left', id: me.id }, me.id);
    await this.report(me, false, still);
  }

  async report(me, joined, stillHere = false) {
    const live = this.open().map((w) => w.deserializeAttachment()).filter((a) => a && !a.replaced);
    const count = new Set(live.map((a) => a.id)).size;
    const now = Date.now();
    try {
      const stmts = [this.env.DB.prepare('UPDATE rooms SET players = ?, last_active = ? WHERE id = ?').bind(count, now, me.room)];
      if (joined) stmts.push(this.env.DB.prepare('UPDATE users SET room_id = ?, last_seen = ? WHERE id = ?').bind(me.room, now, me.uid));
      else if (!stillHere) stmts.push(this.env.DB.prepare('UPDATE users SET room_id = NULL WHERE id = ? AND room_id = ?').bind(me.uid, me.room));
      await this.env.DB.batch(stmts);
    } catch (e) { console.error('report failed', e && e.message); }
  }

  async alarm() {
    const live = this.open().map((w) => w.deserializeAttachment()).filter(Boolean);
    if (!live.length) return;
    const now = Date.now();
    try {
      await this.env.DB.batch([
        this.env.DB.prepare('UPDATE rooms SET players = ?, last_active = ? WHERE id = ?').bind(live.length, now, live[0].room),
        ...live.map((a) => this.env.DB.prepare('UPDATE users SET last_seen = ? WHERE id = ?').bind(now, a.uid)),
      ]);
    } catch (e) { console.error('alarm failed', e && e.message); }
    await this.state.storage.setAlarm(now + 5 * 60 * 1000);
  }
}
