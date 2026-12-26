// Keeps the app itself on the phone, so that it opens without a connection. What it shows
// then is kept by lib/repositories/offline_copies.dart.

// Every file the app is made of, with its SHA-256: filled in by tool/service_worker.dart
// once the app is built. Empty while developing, when nothing is kept.
const FILES = {};

const CACHE = 'pawfolio-app';
const SCOPE = new URL(self.registration.scope);

// Filed under its content as well as its name: two versions of the app live side by side
// until the new one is complete, and share what hasn't changed.
const keyOf = (file) => `${SCOPE}${encodeURI(file)}?${encodeURIComponent(FILES[file])}`;

// The drawing engine comes in two versions. Flutter chooses in the same way, but for a test
// that only a page can do, and that every browser of this kind has passed since 2021.
const ENGINE =
  self.Intl?.v8BreakIterator && self.Intl?.Segmenter ? 'canvaskit/chromium/' : 'canvaskit/';
const isNeeded = (file) =>
  !file.startsWith('canvaskit/') || file.slice(0, file.lastIndexOf('/') + 1) === ENGINE;

self.addEventListener('install', (event) => {
  event.waitUntil(
    (async () => {
      const cache = await caches.open(CACHE);
      // Any failure leaves the previous version in place, to be tried again the next time.
      await Promise.all(
        Object.keys(FILES)
          .filter(isNeeded)
          .map(async (file) => {
            const key = keyOf(file);
            if (await cache.match(key)) return;
            // GitHub may still be handing out an older file: it is refused.
            const answer = await fetch(encodeURI(file), {
              cache: 'no-cache',
              integrity: `sha256-${FILES[file]}`,
            });
            if (!answer.ok) throw new Error(`${file}: ${answer.status}`);
            await cache.put(key, answer);
          }),
      );
      await self.skipWaiting();
    })(),
  );
});

self.addEventListener('activate', (event) => {
  event.waitUntil(
    (async () => {
      const cache = await caches.open(CACHE);
      const current = new Set(Object.keys(FILES).map(keyOf));
      for (const { url } of await cache.keys()) {
        if (!current.has(url)) await cache.delete(url);
      }
      await self.clients.claim();
    })(),
  );
});

// A reminder, sent by supabase/functions/push. An iPhone takes the permission back from those
// that receive one without showing anything.
self.addEventListener('push', (event) => {
  const { title = 'Pawfolio', body = 'Un rappel est à faire.' } = event.data?.json() ?? {};
  event.waitUntil(
    self.registration.showNotification(title, {
      body,
      lang: 'fr',
      icon: 'icons/apple-touch-icon.png',
    }),
  );
});

self.addEventListener('notificationclick', (event) => {
  event.notification.close();
  event.waitUntil(
    (async () => {
      const [page] = await self.clients.matchAll({ type: 'window', includeUncontrolled: true });
      if (!page) return self.clients.openWindow(`${SCOPE}#/reminders`);
      // Told where to go rather than sent there: it would lose what is being written.
      page.postMessage({ open: '#/reminders' });
      return page.focus();
    })(),
  );
});

self.addEventListener('fetch', (event) => {
  const { request } = event;
  const url = new URL(request.url);
  if (request.method !== 'GET' || !url.href.startsWith(SCOPE.href)) return;
  // The page's address may hold what Google sent back.
  const file = decodeURI(url.pathname.slice(SCOPE.pathname.length)) || 'index.html';
  if (!(file in FILES)) return;
  event.respondWith(
    (async () => {
      const cache = await caches.open(CACHE);
      return (await cache.match(keyOf(file))) ?? fetch(request);
    })(),
  );
});
