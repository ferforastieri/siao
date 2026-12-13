// One-time cleanup for the Flutter web app that used to live at the site root.
//
// The app now lives at /app/ and the Jaspr landing owns /. Visitors who opened
// the old app still have a Flutter service worker registered with scope "/",
// which would keep serving the cached app shell at the root. This worker
// replaces that registration, clears the caches, unregisters itself and
// reloads every open window, so the next load comes from the network and shows
// the landing.
self.addEventListener('install', () => {
  self.skipWaiting();
});

self.addEventListener('activate', (event) => {
  event.waitUntil(
    (async () => {
      try {
        const keys = await caches.keys();
        await Promise.all(keys.map((key) => caches.delete(key)));
      } catch (_) {
        // A cache failure must not stop the cleanup.
      }
      try {
        await self.registration.unregister();
      } catch (_) {
        // Reloading the windows still picks up the new site.
      }
      const windows = await self.clients.matchAll({ type: 'window' });
      for (const client of windows) {
        try {
          client.navigate(client.url);
        } catch (_) {
          // A window that cannot navigate reloads on its next visit.
        }
      }
    })(),
  );
});
