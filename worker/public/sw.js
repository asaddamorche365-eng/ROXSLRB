/* ROXSLOB offline cache.
   - Big files (models, sounds, images, the page itself) are saved on the device the first time they download.
   - Every start the game opens from that saved copy at once; in the background each file is re-checked with the server
     (a tiny 304 reply when nothing changed). A changed file is downloaded again and replaces the saved one;
     a file that was deleted from the server is deleted from the device too.
   - A new game page is saved quietly and a "Reload" bar appears; the old page keeps running until then.
   - Never touches /api/ or /ws/ (accounts, maps, live players). */
const CACHE = 'rx-assets';
const SAME = self.location.origin;
const FILE = /\.(?:glb|gltf|bin|mp3|ogg|wav|m4a|png|jpe?g|webp|gif|svg|ico|woff2?|js|css|json|hdr)$/i;
const CDN = new Set(['cdnjs.cloudflare.com', 'cdn.jsdelivr.net', 'cdn.tailwindcss.com', 'fonts.googleapis.com', 'fonts.gstatic.com']);
const INDEX = SAME + '/index.html';
const lastCheck = new Map();

self.addEventListener('install', () => self.skipWaiting());
self.addEventListener('activate', (e) => e.waitUntil((async () => {
  for (const n of await caches.keys()) if (n !== CACHE && n.startsWith('rx-')) await caches.delete(n);
  await self.clients.claim();
})()));

const isIndex = (u) => u.origin === SAME && (u.pathname === '/' || u.pathname === '/index.html');
function keyOf(r, u) {
  if (r.mode === 'navigate' || isIndex(u)) return u.origin === SAME ? INDEX : u.href;
  const k = new URL(u.href); k.hash = ''; if (u.origin === SAME) k.search = ''; return k.href;
}

self.addEventListener('fetch', (e) => {
  const r = e.request; if (r.method !== 'GET') return;
  const u = new URL(r.url);
  if (u.origin === SAME) {
    if (/^\/(api|ws)\//.test(u.pathname)) return;
    if (!(r.mode === 'navigate' || isIndex(u) || FILE.test(u.pathname))) return;
  } else if (!CDN.has(u.hostname)) return;
  e.respondWith(handle(e, r, u));
});

async function rangeOf(r, res) {            // audio asks for byte ranges: answer them from the saved copy
  const m = /bytes=(\d*)-(\d*)/.exec(r.headers.get('range') || '');
  const buf = await res.clone().arrayBuffer(); if (!m) return res;
  const s = m[1] === '' ? Math.max(0, buf.byteLength - +m[2]) : +m[1];
  const t = m[1] === '' || m[2] === '' ? buf.byteLength - 1 : Math.min(+m[2], buf.byteLength - 1);
  return new Response(buf.slice(s, t + 1), { status: 206, headers: {
    'Content-Type': res.headers.get('Content-Type') || 'audio/mpeg', 'Accept-Ranges': 'bytes',
    'Content-Range': 'bytes ' + s + '-' + t + '/' + buf.byteLength, 'Content-Length': String(t - s + 1) } });
}

async function handle(e, r, u) {
  const c = await caches.open(CACHE), k = keyOf(r, u), hit = await c.match(k);
  if (hit) {
    if (u.origin === SAME) e.waitUntil(revalidate(c, k, hit));
    return r.headers.has('range') ? rangeOf(r, hit) : hit;
  }
  if (r.headers.has('range')) {                   // not saved yet: pass the range through, and save the whole file for next time
    if (u.origin === SAME) e.waitUntil(store(c, k, u.href));
    return fetch(r);
  }
  const res = await fetch(r);
  if (res.status === 200 && !res.redirected && (res.type === 'basic' || res.type === 'cors')) { const html = (res.headers.get('Content-Type') || '').includes('text/html'); if (!html || k === INDEX) e.waitUntil(c.put(k, res.clone())); }
  else if (res.type === 'opaque') e.waitUntil(c.put(k, res.clone()).catch(() => {}));
  return res;
}

async function store(c, k, url) {
  try { const res = await fetch(url, { cache: 'no-store' }); if (res.status === 200 && !(res.headers.get('Content-Type') || '').includes('text/html')) await c.put(k, res); } catch (e) {}
}

async function revalidate(c, k, hit) {
  const now = Date.now(); if (now - (lastCheck.get(k) || 0) < 60000) return; lastCheck.set(k, now);
  try {
    const h = new Headers(), et = hit.headers.get('ETag'), lm = hit.headers.get('Last-Modified');
    if (et) h.set('If-None-Match', et); else if (lm) h.set('If-Modified-Since', lm);
    const res = await fetch(k, { headers: h, cache: 'no-store', credentials: 'same-origin' });
    if (res.status === 304) return;
    const html = (res.headers.get('Content-Type') || '').includes('text/html');
    if (res.status === 404 || (res.status === 200 && html && k !== INDEX)) { await c.delete(k); return; }   // file was deleted (the SPA fallback answers with the page)
    if (res.status !== 200) return;                                                                       // offline or server hiccup: keep what we have
    await c.put(k, res.clone());
    if (k === INDEX) for (const cl of await self.clients.matchAll()) cl.postMessage({ rxUpdate: true });
  } catch (e) {}
}
