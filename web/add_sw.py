#!/usr/bin/env python3
"""Registers worker/public/sw.js (offline cache) from the game page and shows a 'Reload' bar when a new version was saved.
   python3 web/add_sw.py worker/public/index.html   (safe to re-run)"""
import sys
from pathlib import Path
p = Path(sys.argv[1]); h = p.read_text(encoding='utf-8')
if 'id="sw-reg"' not in h:
    anchor = '<script id="limbs">'
    assert h.count(anchor) == 1, 'limbs anchor'
    blk = """<script id="sw-reg">/*swreg*/
if ('serviceWorker' in navigator) {
  addEventListener('load', function () {
    navigator.serviceWorker.register('/sw.js', { updateViaCache: 'none' }).catch(function () {});
    try { if (navigator.storage && navigator.storage.persist) navigator.storage.persist(); } catch (e) {}
  });
  navigator.serviceWorker.addEventListener('message', function (ev) {
    if (!ev.data || !ev.data.rxUpdate || document.getElementById('rx-upd')) return;
    var b = document.createElement('div'); b.id = 'rx-upd';
    b.style.cssText = 'position:fixed;left:50%;bottom:72px;transform:translateX(-50%);z-index:100000;display:flex;gap:10px;align-items:center;padding:8px 14px;border-radius:14px;background:rgba(20,24,40,.94);color:#fff;font:600 13px sans-serif;box-shadow:0 4px 18px #0006';
    b.innerHTML = '<span>New update downloaded</span><button style="padding:5px 12px;border:0;border-radius:9px;background:#f9a8c3;color:#2a1020;font:700 13px sans-serif;cursor:pointer">Reload</button>';
    b.querySelector('button').onclick = function () { location.reload(); };
    document.body.appendChild(b);
  });
}
</script>
"""
    h = h.replace(anchor, blk + anchor)
    p.write_text(h, encoding='utf-8')
print('service worker registration ok')
