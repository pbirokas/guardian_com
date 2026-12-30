// Service Worker von Guardian Com — bewusst minimal (Offline-Seite, Web Push):
// - Er cacht KEINEN App-Code (main.dart.js, CanvasKit …): neue Versionen
//   kommen wie bisher direkt vom Server (Cache-Control: no-cache, siehe
//   docs/ops/web-cache-headers.md). Alle Anfragen gehen unverändert ins Netz.
// - Nur wenn das Laden der Seite selbst scheitert (offline), zeigt er
//   offline.html statt der Fehlerseite des Browsers.
// Notbremse: eine sw.js ausliefern, die in `activate` nur
// `self.registration.unregister()` aufruft.
// Web Push: Nutzlast aus appwrite/functions/_shared/web-push.js, Gegenstück auf
// der Seite ist das Skript in index.html (docs/features/web-push.md).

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

// ── Web Push ────────────────────────────────────────────────────────────────

// Safari (Mac, iPhone, iPad) entzieht das Abo, wenn ein Push nichts anzeigt.
const IS_SAFARI = /AppleWebKit/.test(self.navigator.userAgent)
  && !/Chrome|Chromium|Edg\//.test(self.navigator.userAgent);

/** Zeigt das gerade benutzte Fenster schon die Seite, um die es geht? */
async function isTargetOpen(path) {
  if (!path) return false;
  const windows = await self.clients.matchAll({ type: 'window' });
  const active = windows.find((c) => c.focused && c.visibilityState === 'visible');
  if (!active) return false;
  return new Promise((resolve) => {
    const channel = new MessageChannel();
    const timer = setTimeout(() => resolve(false), 500);
    channel.port1.onmessage = (e) => {
      clearTimeout(timer);
      resolve(e.data === path);
    };
    active.postMessage({ type: 'gc-current-path' }, [channel.port2]);
  });
}

async function showPush(event) {
  let n = {};
  try {
    n = event.data.json().notification || {};
  } catch (_) {
    // Unlesbare Nutzlast: trotzdem etwas anzeigen (siehe IS_SAFARI).
  }
  const path = n.data && n.data.path;
  if (!IS_SAFARI && await isTargetOpen(path)) return;
  await self.registration.showNotification(n.title || 'Guardian Com', {
    body: n.body || '',
    lang: n.lang || 'de',
    icon: 'icons/Icon-192.png',
    data: { path: path || '/organizations' },
    // Gleiches Tag ersetzt die vorige Benachrichtigung, meldet sich aber neu.
    ...(n.tag ? { tag: n.tag, renotify: true } : {}),
  });
}

async function openTarget(path) {
  const windows = await self.clients.matchAll({ type: 'window', includeUncontrolled: true });
  const win = windows.find((c) => c.focused)
    || windows.find((c) => c.visibilityState === 'visible')
    || windows[0];
  if (win) {
    try {
      const focused = await win.focus();
      (focused || win).postMessage({ type: 'gc-open', path });
      return;
    } catch (_) {
      // Fenster inzwischen weg → neu öffnen.
    }
  }
  await self.clients.openWindow(`./?open=${encodeURIComponent(path)}`);
}

self.addEventListener('push', (event) => event.waitUntil(showPush(event)));

self.addEventListener('notificationclick', (event) => {
  event.notification.close();
  const path = (event.notification.data && event.notification.data.path) || '/organizations';
  event.waitUntil(openTarget(path));
});
