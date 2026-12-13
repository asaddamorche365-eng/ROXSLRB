-- ROXSLOB database (Cloudflare D1)
-- Run once:  npx wrangler d1 execute roxslob --remote --file=./schema.sql

CREATE TABLE IF NOT EXISTS users (
  id          INTEGER PRIMARY KEY AUTOINCREMENT,
  username    TEXT NOT NULL,
  username_lc TEXT NOT NULL UNIQUE,
  pass_hash   TEXT NOT NULL,
  pass_salt   TEXT NOT NULL,
  avatar      TEXT,
  created_at  INTEGER NOT NULL,
  last_seen   INTEGER NOT NULL DEFAULT 0,
  room_id     TEXT
);

CREATE TABLE IF NOT EXISTS sessions (
  token_hash TEXT PRIMARY KEY,
  user_id    INTEGER NOT NULL,
  expires_at INTEGER NOT NULL
);
CREATE INDEX IF NOT EXISTS idx_sessions_user ON sessions(user_id);

CREATE TABLE IF NOT EXISTS tickets (
  ticket     TEXT PRIMARY KEY,
  user_id    INTEGER NOT NULL,
  room_id    TEXT NOT NULL,
  expires_at INTEGER NOT NULL
);

CREATE TABLE IF NOT EXISTS friendships (
  pair_key     TEXT PRIMARY KEY,
  requester_id INTEGER NOT NULL,
  addressee_id INTEGER NOT NULL,
  status       TEXT NOT NULL,            -- 'pending' | 'accepted'
  created_at   INTEGER NOT NULL
);
CREATE INDEX IF NOT EXISTS idx_fr_req ON friendships(requester_id);
CREATE INDEX IF NOT EXISTS idx_fr_add ON friendships(addressee_id);

CREATE TABLE IF NOT EXISTS rooms (
  id          TEXT PRIMARY KEY,          -- 6 char join code
  name        TEXT NOT NULL,
  owner_id    INTEGER NOT NULL,
  zone        INTEGER NOT NULL DEFAULT 0,
  max_players INTEGER NOT NULL DEFAULT 4,
  visibility  TEXT NOT NULL DEFAULT 'friends',   -- 'invite' | 'friends' | 'public'
  players     INTEGER NOT NULL DEFAULT 0,
  created_at  INTEGER NOT NULL,
  last_active INTEGER NOT NULL
);
CREATE INDEX IF NOT EXISTS idx_rooms_owner ON rooms(owner_id);
CREATE INDEX IF NOT EXISTS idx_rooms_active ON rooms(last_active);

CREATE TABLE IF NOT EXISTS invites (
  room_id    TEXT NOT NULL,
  to_user    INTEGER NOT NULL,
  from_user  INTEGER NOT NULL,
  created_at INTEGER NOT NULL,
  PRIMARY KEY (room_id, to_user)
);
CREATE INDEX IF NOT EXISTS idx_invites_to ON invites(to_user);

CREATE TABLE IF NOT EXISTS auth_fail (
  k          TEXT PRIMARY KEY,           -- ip or ip|username
  n          INTEGER NOT NULL,
  window_end INTEGER NOT NULL
);
