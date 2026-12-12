// Offline-first service worker for اذکار من.
// tool/postbuild_web.mjs replaces the placeholders below after
// `flutter build web`, so every deploy gets a new cache.
const VERSION = '__BUILD_VERSION__';
const PRECACHE = __PRECACHE_LIST__;
const HAS_WASM_BUILD = __HAS_WASM__;

const APP_CACHE = `app-${VERSION}`;
const FONT_CACHE = 'fonts-v1'; // CDN fallback fonts (e.g. glyphs like ﷺ); survives deploys

// The Flutter loader picks one of four engine/app builds per browser; only
// precache the one this browser will use (same feature tests as flutter.js;
// ImageDecoder isn't exposed to workers, so the Intl check stands in for it).
const supportsWasmGC = (() => {
  try { return WebAssembly.validate(new Uint8Array([0,97,115,109,1,0,0,0,1,5,1,95,1,120,0])); }
  catch (_) { return false; }
})();
const chromium = typeof Intl !== 'undefined' &&
  typeof Intl.v8BreakIterator !== 'undefined' && typeof Intl.Segmenter !== 'undefined';
const ENGINE = HAS_WASM_BUILD && supportsWasmGC
  ? ['main.dart.wasm', 'main.dart.mjs',
     `canvaskit/${chromium ? 'skwasm' : 'skwasm_heavy'}.js`, `canvaskit/${chromium ? 'skwasm' : 'skwasm_heavy'}.wasm`]
  : ['main.dart.js',
     ...(chromium ? ['canvaskit/chromium/canvaskit.js', 'canvaskit/chromium/canvaskit.wasm']
                  : ['canvaskit/canvaskit.js', 'canvaskit/canvaskit.wasm'])];

self.addEventListener('install', (event) => {
  event.waitUntil(
    caches.open(APP_CACHE).then((cache) => cache.addAll([...PRECACHE, ...ENGINE]))
      .then(() => self.skipWaiting()),
  );
});

self.addEventListener('activate', (event) => {
  event.waitUntil((async () => {
    for (const key of await caches.keys()) {
      const stale = (key.startsWith('app-') && key !== APP_CACHE) ||
        key.startsWith('flutter-'); // left behind by Flutter's old built-in worker
      if (stale) await caches.delete(key);
    }
    await self.clients.claim();
  })());
});

// Safety net: the page reports the engine files it actually loaded.
self.addEventListener('message', (event) => {
  if (event.data?.type !== 'cache-urls') return;
  event.waitUntil(caches.open(APP_CACHE).then(async (cache) => {
    for (const u of event.data.urls) {
      if (new URL(u).origin === self.location.origin && !(await cache.match(u))) {
        try { await cache.add(u); } catch (_) {}
      }
    }
  }));
});

// Reminder taps (NTF-06): focus an open app and tell it where to go, or
// open the app at that route.
self.addEventListener('notificationclick', (event) => {
  event.notification.close();
  const route = typeof event.notification.data === 'string' ? event.notification.data : '/';
  event.waitUntil((async () => {
    const all = await self.clients.matchAll({ type: 'window', includeUncontrolled: true });
    for (const c of all) {
      if (new URL(c.url).origin !== self.location.origin) continue;
      await c.focus();
      c.postMessage({ type: 'notification-tap', route });
      return;
    }
    await self.clients.openWindow(`./#${route}`);
  })());
});

self.addEventListener('fetch', (event) => {
  const req = event.request;
  if (req.method !== 'GET') return;
  const url = new URL(req.url);

  // Google-hosted fallback fonts: cache-first, keep forever.
  if (url.hostname === 'fonts.gstatic.com') {
    event.respondWith(cacheFirst(req, FONT_CACHE));
    return;
  }
  if (url.origin !== self.location.origin) return; // e.g. weather API: network only

  // App shell & assets: cache-first. Navigations fall back to cached index.html.
  if (req.mode === 'navigate') {
    event.respondWith(
      caches.match('./', { cacheName: APP_CACHE })
        .then((hit) => hit || fetch(req))
        .catch(() => caches.match('index.html', { cacheName: APP_CACHE })),
    );
    return;
  }
  event.respondWith(cacheFirst(req, APP_CACHE));
});

async function cacheFirst(req, cacheName) {
  const cache = await caches.open(cacheName);
  const hit = await cache.match(req, { ignoreSearch: true });
  if (hit) return hit;
  const res = await fetch(req);
  if (res.ok || res.type === 'opaque') cache.put(req, res.clone());
  return res;
}
