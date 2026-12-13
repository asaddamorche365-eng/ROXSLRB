/* ROXSLOB: the offline cache is switched off. This file only removes the old cache + service worker from devices that still have it.
   It has no fetch handler, so every request goes straight to the server like before. */
self.addEventListener('install', () => self.skipWaiting());
self.addEventListener('activate', (e) => e.waitUntil((async () => {
  try { for (const n of await caches.keys()) await caches.delete(n); } catch (err) {}
  try { await self.registration.unregister(); } catch (err) {}
  try { for (const c of await self.clients.matchAll({ type: 'window' })) c.navigate(c.url); } catch (err) {}   // reload tabs that were stuck on the error page
})()));
