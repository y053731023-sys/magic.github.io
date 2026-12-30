const CACHE_NAME = 'eyetest-pwa-v1';
const PRECACHE_URLS = [
    './eyestest.html',
    './eyestest-manifest.webmanifest',
    './eyestest-assets/icon-180.png',
    './eyestest-assets/icon-192.png',
    './eyestest-assets/icon-512.png',
    './eyestest-assets/icon-maskable-512.png',
    './eyestest-assets/icon.svg'
];

self.addEventListener('install', (event) => {
    event.waitUntil(
        caches.open(CACHE_NAME)
            .then((cache) => cache.addAll(PRECACHE_URLS))
            .then(() => self.skipWaiting())
    );
});

self.addEventListener('activate', (event) => {
    event.waitUntil(
        caches.keys()
            .then((keys) => Promise.all(
                keys
                    .filter((key) => key.startsWith('eyetest-pwa-') && key !== CACHE_NAME)
                    .map((key) => caches.delete(key))
            ))
            .then(() => self.clients.claim())
    );
});

// 只攔截 EyeTest 專屬資源，避免影響同一倉庫內其他魔術網頁
function isEyeTestAsset(url) {
    const p = url.pathname;
    return p.endsWith('/eyestest.html') ||
        p.endsWith('/eyestest-manifest.webmanifest') ||
        p.includes('/eyestest-assets/');
}

self.addEventListener('fetch', (event) => {
    if (event.request.method !== 'GET') return;
    const url = new URL(event.request.url);
    if (url.origin !== self.location.origin || !isEyeTestAsset(url)) return;

    // Network-first：有網路時優先抓最新更新，沒網路時秒開離線快取
    event.respondWith(
        fetch(event.request)
            .then((response) => {
                if (response && response.ok) {
                    const copy = response.clone();
                    caches.open(CACHE_NAME).then((cache) => cache.put(event.request, copy));
                }
                return response;
            })
            .catch(() => caches.match(event.request))
    );
});
