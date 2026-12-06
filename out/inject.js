(function () {
  var ua = navigator.userAgent || '';
  var isIOS = /iPhone|iPad|iPod/.test(ua) || (navigator.platform === 'MacIntel' && navigator.maxTouchPoints > 1);
  var standalone = window.navigator.standalone === true || (window.matchMedia && matchMedia('(display-mode: fullscreen), (display-mode: standalone)').matches);
  // safe-area probe for the game (read by Godot through JavaScriptBridge)
  var probe = document.createElement('div');
  probe.style.cssText = 'position:fixed;left:0;top:0;width:0;height:0;visibility:hidden;padding:env(safe-area-inset-top) env(safe-area-inset-right) env(safe-area-inset-bottom) env(safe-area-inset-left)';
  document.documentElement.appendChild(probe);
  window.rxiInsets = function () {
    var s = getComputedStyle(probe); var k = window.devicePixelRatio || 1;
    return [(parseFloat(s.paddingLeft) || 0) * k, (parseFloat(s.paddingRight) || 0) * k, (parseFloat(s.paddingTop) || 0) * k, (parseFloat(s.paddingBottom) || 0) * k].join(',');
  };
  // fullscreen + landscape lock on the first tap (not available on iPhone Safari)
  if (!isIOS && !standalone) {
    var tried = false;
    var go = function () {
      if (tried) return; tried = true;
      var el = document.documentElement;
      var req = el.requestFullscreen || el.webkitRequestFullscreen;
      if (req) {
        var p = req.call(el);
        var lock = function () { try { screen.orientation.lock('landscape').catch(function () {}); } catch (e) {} };
        if (p && p.then) p.then(lock).catch(function () {}); else lock();
      }
    };
    window.addEventListener('pointerup', go, { once: true, capture: true });
    window.addEventListener('touchend', go, { once: true, capture: true });
  }
  // one-time iOS Safari hint
  if (isIOS && !standalone) {
    var seen = false;
    try { seen = localStorage.getItem('rxiHint') === '1'; } catch (e) {}
    if (!seen) {
      document.addEventListener('DOMContentLoaded', function () {
        var d = document.createElement('div');
        d.textContent = 'Tap Share, then Add to Home Screen for full screen';
        d.style.cssText = 'position:fixed;left:50%;top:calc(8px + env(safe-area-inset-top));transform:translateX(-50%);z-index:50;background:rgba(20,35,63,.92);color:#fff1cc;font:600 13px -apple-system,Arial,sans-serif;padding:8px 14px;border-radius:16px;border:2px solid #f5d68c;max-width:80%;text-align:center;pointer-events:none;transition:opacity .6s';
        document.body.appendChild(d);
        try { localStorage.setItem('rxiHint', '1'); } catch (e) {}
        var hide = function () { d.style.opacity = '0'; setTimeout(function () { d.remove(); }, 700); };
        setTimeout(hide, 30000);
        window.addEventListener('touchend', function () { setTimeout(hide, 2500); }, { once: true, capture: true });
      });
    }
  }
})();

// versioned offline caching: sw.js is generated per build by post_export.py,
// cache name embeds the build so a new publish never serves a stale game
if ('serviceWorker' in navigator) {
  window.addEventListener('load', function () {
    navigator.serviceWorker.register('sw.js').catch(function () {});
  });
}

// iOS audio unlock: track every AudioContext Godot makes, resume them on real
// gestures, route web audio as "playback" (ignores the silent switch) and prime speech.
(function () {
  var ctxs = [];
  ['AudioContext', 'webkitAudioContext'].forEach(function (n) {
    var Orig = window[n]; if (!Orig || Orig.__rxi) return;
    var W = function (o) { var c = new Orig(o); ctxs.push(c); return c; };
    W.prototype = Orig.prototype; W.__rxi = true;
    try { window[n] = W; } catch (e) {}
  });
  try { if (navigator.audioSession) navigator.audioSession.type = 'playback'; } catch (e) {}
  var el = null, speechPrimed = false;
  function mkSilent() {
    // 0.1s silent wav in a looping <audio>: makes iOS treat the page as media playback
    var n = 4410, b = new ArrayBuffer(44 + n * 2), v = new DataView(b);
    var w = function (o, s) { for (var i = 0; i < s.length; i++) v.setUint8(o + i, s.charCodeAt(i)); };
    w(0, 'RIFF'); v.setUint32(4, 36 + n * 2, true); w(8, 'WAVEfmt '); v.setUint32(16, 16, true); v.setUint16(20, 1, true);
    v.setUint16(22, 1, true); v.setUint32(24, 44100, true); v.setUint32(28, 88200, true); v.setUint16(32, 2, true);
    v.setUint16(34, 16, true); w(36, 'data'); v.setUint32(40, n * 2, true);
    var a = document.createElement('audio'); a.loop = true; a.setAttribute('playsinline', '');
    a.src = URL.createObjectURL(new Blob([b], { type: 'audio/wav' })); return a;
  }
  window.rxiUnlock = function () {
    try { if (navigator.audioSession) navigator.audioSession.type = 'playback'; } catch (e) {}
    try { if (!el) el = mkSilent(); el.play().catch(function () {}); } catch (e) {}
    ctxs.forEach(function (c) { try { if (c.state !== 'running') c.resume(); } catch (e) {} });
    try {
      if (!speechPrimed && window.speechSynthesis) {
        speechPrimed = true; var u = new SpeechSynthesisUtterance(' '); u.volume = 0; speechSynthesis.speak(u);
      }
    } catch (e) {}
  };
  window.rxiBeep = function () {
    window.rxiUnlock();
    try {
      var c = ctxs[0] || new (window.AudioContext || window.webkitAudioContext)(); if (ctxs.indexOf(c) < 0) ctxs.push(c);
      c.resume();
      var o = c.createOscillator(), g = c.createGain(); o.frequency.value = 880; g.gain.value = 0.25;
      o.connect(g); g.connect(c.destination); o.start(); o.stop(c.currentTime + 0.25);
    } catch (e) {}
    try { var u = new SpeechSynthesisUtterance('Sound test'); u.volume = 1; speechSynthesis.speak(u); } catch (e) {}
    return ctxs.map(function (c) { return c.state; }).join(',');
  };
  ['touchend', 'pointerup', 'click', 'keydown'].forEach(function (ev) {
    window.addEventListener(ev, window.rxiUnlock, { capture: true, passive: true });
  });
  document.addEventListener('visibilitychange', function () { if (!document.hidden) window.rxiUnlock(); });
})();

// portrait: the game keeps loading in a landscape layout; this banner floats above it and
// disappears by itself when the phone is turned
(function () {
  var d = null;
  function chk() {
    var portrait = window.innerHeight > window.innerWidth * 1.05;
    if (portrait && !d && document.body) {
      d = document.createElement('div');
      d.innerHTML = 'ROTATE YOUR PHONE<br><span style="font-weight:500;font-size:14px">ROOFTOP XI plays sideways</span>';
      d.style.cssText = 'position:fixed;left:50%;top:calc(10% + env(safe-area-inset-top));transform:translateX(-50%);z-index:60;background:rgba(20,35,63,.92);color:#fff1cc;font:700 20px -apple-system,Arial,sans-serif;padding:12px 22px;border-radius:18px;border:2px solid #f5d68c;text-align:center;pointer-events:none;transition:opacity .3s';
      document.body.appendChild(d);
    } else if (!portrait && d) { d.remove(); d = null; }
  }
  window.addEventListener('resize', chk); window.addEventListener('orientationchange', function () { setTimeout(chk, 200); });
  document.addEventListener('DOMContentLoaded', chk); setInterval(chk, 700);
})();
