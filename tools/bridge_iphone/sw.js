// Keeps the page on the phone so that it opens without internet, and is woken
// when something is waiting. The push itself says nothing: what it is, is fetched
// and opened here.
importScripts('words.js', 'bridge.js');
try {
  importScripts('config.js');
} catch {
  // Not set up: the page says so.
}

const SHELL = 'shell';
const FILES = ['./', 'app.js', 'bridge.js', 'words.js', 'app.webmanifest', 'icon-180.png', 'icon-512.png'];
const HOUR_MS = 60 * 60_000;

self.addEventListener('install', (e) => {
  self.skipWaiting();
  e.waitUntil(caches.open(SHELL).then((shell) => shell.addAll([...FILES, ...(self.BRIDGE_CONFIG ? ['config.js'] : [])].map((file) => new Request(file, { cache: 'reload' })))));
});

self.addEventListener('activate', (e) => e.waitUntil(self.clients.claim()));

// The newest version while there is internet, the kept one while there is none.
self.addEventListener('fetch', (e) => {
  if (e.request.method !== 'GET' || new URL(e.request.url).origin !== location.origin) return;
  e.respondWith((async () => {
    const shell = await caches.open(SHELL);
    try {
      const fresh = await fetch(e.request);
      if (fresh.ok && await shell.match(e.request, { ignoreSearch: true })) await shell.put(e.request, fresh.clone());
      return fresh;
    } catch {
      return await shell.match(e.request, { ignoreSearch: true }) ?? Response.error();
    }
  })());
});

self.addEventListener('push', (e) => e.waitUntil(arrived()));

/**
 * Something is shown for every push, whatever comes of it: iOS takes the
 * permission away from a page that is woken and stays silent.
 */
async function arrived() {
  const t = self.WORDS[self.LANG];
  let shown = 0;
  try {
    const store = Bridge.indexedDb();
    const bridge = Bridge.create(self.BRIDGE_CONFIG, { store });
    await bridge.receive();
    const device = (await store.get('peer'))?.name || t.other;
    // Including what the open page has fetched a moment ago.
    for (const row of await bridge.untold(Date.now() - HOUR_MS)) {
      const { title, ...options } = self.noticeOf(row, device);
      await self.registration.showNotification(title, { icon: 'icon-180.png', ...options });
      shown++;
    }
    for (const page of await self.clients.matchAll({ type: 'window' })) page.postMessage('arrived');
    // The other phone gets to know that this one is reached.
    if (shown) await bridge.checkIn();
  } catch (error) {
    console.error(error);
  }
  if (!shown) await self.registration.showNotification(t.something, { body: t.openIt, icon: 'icon-180.png', tag: 'something' });
}

self.addEventListener('notificationclick', (e) => {
  e.notification.close();
  const id = e.notification.data?.id;
  e.waitUntil((async () => {
    const [page] = await self.clients.matchAll({ type: 'window' });
    if (!page) return self.clients.openWindow(id ? `./#${id}` : './');
    page.postMessage({ show: id });
    return page.focus();
  })());
});
