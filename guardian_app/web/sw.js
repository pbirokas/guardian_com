// Service Worker von Guardian Com — bewusst minimal:
// - Er cacht KEINEN App-Code (main.dart.js, CanvasKit …): neue Versionen
//   kommen wie bisher direkt vom Server (Cache-Control: no-cache, siehe
//   docs/ops/web-cache-headers.md). Alle Anfragen gehen unverändert ins Netz.
// - Nur wenn das Laden der Seite selbst scheitert (offline), zeigt er
//   offline.html statt der Fehlerseite des Browsers.
// Notbremse: eine sw.js ausliefern, die in `activate` nur
// `self.registration.unregister()` aufruft.
// Web Push (Stufe 2) erweitert diese Datei statt eine zweite zu registrieren.

const CACHE = 'gc-offline-v1';
const OFFLINE_URL = 'offline.html';
const OFFLINE_ASSETS = [OFFLINE_URL, 'icons/Icon-192.png'];

self.addEventListener('install', (event) => {
  event.waitUntil(
    caches.open(CACHE)
      .then((cache) => cache.addAll(OFFLINE_ASSETS.map((u) => new Request(u, { cache: 'reload' }))))
      .then(() => self.skipWaiting()),
  );
});

self.addEventListener('activate', (event) => {
  event.waitUntil(
    caches.keys()
      .then((keys) => Promise.all(keys.filter((k) => k !== CACHE).map((k) => caches.delete(k))))
      .then(() => self.clients.claim()),
  );
});

self.addEventListener('fetch', (event) => {
  const req = event.request;
  if (req.mode === 'navigate') {
    event.respondWith(fetch(req).catch(() => caches.match(OFFLINE_URL)));
    return;
  }
  // Icon der Offline-Seite: nur bei Netzfehler aus dem Cache.
  if (new URL(req.url).pathname.endsWith('/icons/Icon-192.png')) {
    event.respondWith(fetch(req).catch(() => caches.match('icons/Icon-192.png')));
  }
  // Alles andere: kein respondWith → der Browser lädt normal.
});
