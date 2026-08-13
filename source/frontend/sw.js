// Service Worker mínimo para satisfacer requisito PWA.
// Estrategia: network-first para /api/* y /legacy/*, cache-first para estáticos.
const CACHE = 'cafeboreal-v1';
const ASSETS = ['/', '/index.html', '/style.css', '/app.js', '/manifest.json'];

self.addEventListener('install', ev => {
  ev.waitUntil(caches.open(CACHE).then(c => c.addAll(ASSETS)));
  self.skipWaiting();
});
self.addEventListener('activate', ev => {
  ev.waitUntil(
    caches.keys().then(keys => Promise.all(keys.filter(k => k !== CACHE).map(k => caches.delete(k))))
  );
  self.clients.claim();
});
self.addEventListener('fetch', ev => {
  const url = new URL(ev.request.url);
  if (url.pathname.startsWith('/api/') || url.pathname.startsWith('/legacy/')) {
    // network-first (API): siempre datos frescos
    ev.respondWith(fetch(ev.request).catch(() => new Response(JSON.stringify({ error: 'offline' }), { status: 503 })));
    return;
  }
  // cache-first (estáticos)
  ev.respondWith(caches.match(ev.request).then(r => r || fetch(ev.request)));
});
