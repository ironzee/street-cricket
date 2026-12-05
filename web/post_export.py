#!/usr/bin/env python3
"""Run after the Godot web export: python3 web/post_export.py out/
Adds the installable-web-app tags, fullscreen CSS, icons and inject.js."""
import sys, shutil, os
out = sys.argv[1] if len(sys.argv) > 1 else 'out'
here = os.path.dirname(os.path.abspath(__file__))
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
