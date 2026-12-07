// Rooftop XI offline cache, versioned per build. HTML/manifest: network-first
// (new publishes are always picked up online). Game assets: cache-first under a
// per-build cache name; old caches are deleted on activate.
var V = 'rooftopxi-integration-103';
var ASSETS = ['./', 'index.html', 'index.js', 'index.wasm', 'index.pck',
  'index.audio.worklet.js', 'index.audio.position.worklet.js', 'index.icon.png',
  'index.apple-touch-icon.png', 'index.png', 'manifest.webmanifest',
  'icon-180.png', 'icon-192.png', 'icon-512.png', 'inject.js'];
self.addEventListener('install', function (e) {
  e.waitUntil(caches.open(V).then(function (c) { return c.addAll(ASSETS); }).then(function () { return self.skipWaiting(); }));
});
self.addEventListener('activate', function (e) {
  e.waitUntil(caches.keys().then(function (ks) {
    return Promise.all(ks.map(function (k) {
      if (k.indexOf('rooftopxi-') === 0 && k !== V) return caches.delete(k);
    }));
  }).then(function () { return self.clients.claim(); }));
});
self.addEventListener('fetch', function (e) {
  var url = new URL(e.request.url);
  if (e.request.method !== 'GET' || url.origin !== location.origin) return;
  var html = e.request.mode === 'navigate' || /index\.html$|\.webmanifest$/.test(url.pathname);
  if (html) {
    e.respondWith(fetch(e.request).then(function (r) {
      var cp = r.clone(); caches.open(V).then(function (c) { c.put(e.request, cp); }); return r;
    }).catch(function () {
      return caches.match(e.request).then(function (m) { return m || caches.match('./index.html'); });
    }));
  } else {
    e.respondWith(caches.match(e.request).then(function (m) {
      return m || fetch(e.request).then(function (r) {
        var cp = r.clone(); caches.open(V).then(function (c) { c.put(e.request, cp); }); return r;
      });
    }));
  }
});
