// Keeps the page itself on the phone, so that it opens without internet. Only
// these files: a backup is read inside the page and never passes through here.
const SHELL = 'shell';
const FILES = ['./', 'app.webmanifest', 'icon-180.png', 'icon-512.png'];

self.addEventListener('install', e => {
  self.skipWaiting();
  e.waitUntil(caches.open(SHELL).then(shell => shell.addAll(FILES.map(file => new Request(file, { cache: 'reload' })))));
});

self.addEventListener('activate', e => e.waitUntil(self.clients.claim()));

// The newest version while there is internet, the kept one while there is none.
self.addEventListener('fetch', e => {
  if (e.request.method !== 'GET' || new URL(e.request.url).origin !== location.origin) return;
  e.respondWith((async () => {
    const shell = await caches.open(SHELL);
    try {
      const fresh = await fetch(e.request);
      if (fresh.ok && await shell.match(e.request, { ignoreSearch: true })) await shell.put(e.request, fresh.clone());
      return fresh;
    } catch (offline) {
      return await shell.match(e.request, { ignoreSearch: true }) ?? Response.error();
    }
  })());
});
