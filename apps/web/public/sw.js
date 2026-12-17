// Only published, same-origin static assets are eligible for offline storage.
const CACHE = 'dialoo-shell-v3';
const MAX_ENTRIES = 80;
const MAX_AGE_MS = 7 * 24 * 60 * 60 * 1000;
const publicAsset = /^\/(?:assets\/(?:fonts\/)?[\w.-]+\.(?:js|css|woff2|ttf|png|webp|svg)|service-icons\/[\w.-]+\.(?:png|webp|svg)|partner-avatars\/[\w.-]+\.(?:png|webp|svg)|dialoo-[\w.-]+\.(?:jpeg|webp)|icon-[\w.-]+\.png|manifest\.webmanifest)$/;
let pendingWrite = Promise.resolve();

self.addEventListener('install', (event) => event.waitUntil(self.skipWaiting()));
self.addEventListener('activate', (event) => event.waitUntil((async () => {
  for (const key of await caches.keys()) {
    if (key.startsWith('dialoo-shell-') && key !== CACHE) await caches.delete(key);
  }
  await self.clients.claim();
})()));

async function store(cache, request, response) {
  if (!response.ok || response.redirected || response.type !== 'basic' ||
      Number(response.headers.get("content-length") || Infinity) > 4 * 1024 * 1024 ||
      /(?:private|no-store)/i.test(response.headers.get('cache-control') || '') ||
      !Number.isFinite(Date.parse(response.headers.get('date') || ''))) return;
  const next = pendingWrite.then(async () => {
    await cache.put(request, response);
    const keys = await cache.keys();
    for (const key of keys.slice(0, Math.max(0, keys.length - MAX_ENTRIES))) await cache.delete(key);
  });
  pendingWrite = next.catch(() => {});
  await pendingWrite;
}

self.addEventListener('fetch', (event) => {
  const request = event.request;
  const url = new URL(request.url);
  if (request.method !== 'GET' || url.origin !== self.location.origin || url.search ||
      request.headers.has('authorization') || !publicAsset.test(url.pathname)) return;
  event.respondWith((async () => {
    const cache = await caches.open(CACHE).catch(() => null);
    let response;
    try {
      response = await fetch(new Request(request, { credentials: 'omit' }));
    } catch (error) {
      const cached = await cache?.match(request).catch(() => null);
      const age = Date.now() - Date.parse(cached?.headers.get('date') || '');
      if (cached && age >= 0 && age <= MAX_AGE_MS) return cached;
      throw error;
    }
    if (cache) await store(cache, request, response.clone());
    return response;
  })());
});
