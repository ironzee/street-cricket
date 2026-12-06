#!/usr/bin/env python3
"""Run after the Godot web export: python3 web/post_export.py out/
Adds the installable-web-app tags, fullscreen CSS, icons, inject.js and sw.js."""

SW_TMPL = r'''// Rooftop XI offline cache, versioned per build. HTML/manifest: network-first
// (new publishes are always picked up online). Game assets: cache-first under a
// per-build cache name; old caches are deleted on activate.
var V = 'rooftopxi-__VER__';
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
'''
import sys, shutil, os, re
out = sys.argv[1] if len(sys.argv) > 1 else 'out'
here = os.path.dirname(os.path.abspath(__file__))
# build version from the in-game label (single source of truth: ui_skin.gd)
ver = 'dev'
try:
    src = open(os.path.join(here, '..', 'scripts', 'ui_skin.gd')).read()
    mver = re.search(r'build (integration-\d+)', src)
    if mver:
        ver = mver.group(1)
except Exception:
    pass
sw = SW_TMPL.replace('__VER__', ver)
open(os.path.join(out, 'sw.js'), 'w').write(sw)
print('service worker cache: rooftopxi-' + ver)
for f in ['manifest.webmanifest', 'icon-180.png', 'icon-192.png', 'icon-512.png', 'inject.js']:
    shutil.copy(os.path.join(here, f), os.path.join(out, f))
p = os.path.join(out, 'index.html')
s = open(p).read()
s = s.replace('width=device-width, user-scalable=no, initial-scale=1.0', 'width=device-width, initial-scale=1.0, maximum-scale=1.0, user-scalable=no, viewport-fit=cover')
s = s.replace('<link rel="apple-touch-icon" href="index.apple-touch-icon.png"/>', '<link rel="apple-touch-icon" href="icon-180.png"/>')
head = '''<link rel="manifest" href="manifest.webmanifest">
<meta name="apple-mobile-web-app-capable" content="yes">
<meta name="mobile-web-app-capable" content="yes">
<meta name="apple-mobile-web-app-status-bar-style" content="black-translucent">
<meta name="apple-mobile-web-app-title" content="Rooftop XI">
<meta name="theme-color" content="#14233f">
<style>
html, body { position: fixed; inset: 0; width: 100%; height: 100%; height: 100dvh; overflow: hidden; background: #14233f; overscroll-behavior: none; -webkit-user-select: none; user-select: none; -webkit-touch-callout: none; }
#canvas { position: fixed; inset: 0; width: 100vw; height: 100dvh; }
</style>
<script src="inject.js"></script>
'''
s = s.replace('</head>', head + '</head>', 1)
open(p, 'w').write(s)
print('patched', p)
