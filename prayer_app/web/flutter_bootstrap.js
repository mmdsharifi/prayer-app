{{flutter_js}}
{{flutter_build_config}}

// Offline: our own precaching service worker (web/sw.js, finalized by
// tool/postbuild_web.mjs). Flutter's built-in worker is disabled with
// --pwa-strategy=none.
// Registered only after the dashboard is on screen (see hideSplash in
// index.html) so precaching never competes with the first load.
window.registerOfflineWorker = function () {
  if (!('serviceWorker' in navigator) || window.__swRegistered) return;
  window.__swRegistered = true;
  const go = () => navigator.serviceWorker.register('sw.js').then(async () => {
    const reg = await navigator.serviceWorker.ready;
    const urls = performance.getEntriesByType('resource').map((e) => e.name)
      .filter((u) => /\/(main\.dart\.(js|wasm|mjs)|canvaskit\/.*\.(js|wasm))$/.test(new URL(u).pathname));
    reg.active?.postMessage({ type: 'cache-urls', urls });
  }).catch(() => {});
  if ('requestIdleCallback' in window) requestIdleCallback(go, { timeout: 4000 }); else setTimeout(go, 1500);
};

_flutter.loader.load({
  onEntrypointLoaded: async (engineInitializer) => {
    const appRunner = await engineInitializer.initializeEngine();
    await appRunner.runApp();
  },
});
