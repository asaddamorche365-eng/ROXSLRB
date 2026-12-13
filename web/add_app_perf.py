#!/usr/bin/env python3
"""Offline/app + low-end-phone patches for the game page. Safe to re-run.
   python3 web/add_app_perf.py worker/public/index.html [web/lobby.js]
 1. three.js / GLTFLoader / Tailwind / fonts load from /vendor/ (no CDN, works offline, no 15MB runtime Tailwind scan)
 2. inside the Android app (https://localhost) the API + WebSocket server defaults to the live Worker
 3. low-end phone profile (window.ROX_LOW): no antialias, pixel ratio 1, smaller + rarer shadows, faster resolution governor
    override: localStorage rx_low = '1' (force low) / '0' (force normal)"""
import sys
from pathlib import Path
SERVER = 'https://roxslob.asaddamorche365.workers.dev'

def rep(h, old, new, label, count=1):
    if new in h and old not in h: return h            # already applied
    assert h.count(old) == count, f'{label}: expected {count} match, found {h.count(old)}'
    return h.replace(old, new)

APIBASE_OLD = "var apiBase = (store.get('rx_api') || window.RX_API || '').replace(/\\/+$/, '');"
APIBASE_NEW = ("var apiBase = (store.get('rx_api') || window.RX_API || (location.hostname === 'localhost' && !location.port ? '%s' : '')).replace(/\\/+$/, '');" % SERVER)
LINK_OLD = "function mapLink(id) { return location.origin + location.pathname + '#join=' + id; }"
LINK_NEW = "function mapLink(id) { return (apiBase ? apiBase + '/' : location.origin + location.pathname) + '#join=' + id; }"

LOW_JS = ("<script>/*rox-low*/(function(){try{var f=localStorage.getItem('rx_low'),m=navigator.deviceMemory,c=navigator.hardwareConcurrency;"
          "window.ROX_LOW=f==='1'?true:f==='0'?false:!!((m&&m<=3)||(c&&c<=4));}catch(e){window.ROX_LOW=false}})();</script>\n")

def patch_index(h):
    if 'cdn.tailwindcss.com' in h:
        h = rep(h, '<script src="https://cdn.tailwindcss.com/3.4.17"></script>', LOW_JS.strip(), 'tailwind cdn')
    elif '/*rox-low*/' not in h:
        raise SystemExit('rox-low marker missing')
    h = rep(h, '<script src="https://cdnjs.cloudflare.com/ajax/libs/three.js/r128/three.min.js"></script>',
            '<script src="/vendor/three.min.js"></script>', 'three')
    h = rep(h, '<script src="https://cdn.jsdelivr.net/npm/three@0.128.0/examples/js/loaders/GLTFLoader.js"></script>',
            '<script src="/vendor/GLTFLoader.js"></script>', 'gltf')
    h = rep(h, '<link href="https://fonts.googleapis.com/css2?family=Fredoka:wght@500;600;700&family=Inter:wght@400;500;600;700;800&display=swap" rel="stylesheet">',
            '<link href="/vendor/fonts.css" rel="stylesheet">', 'fonts')
    # precompiled Tailwind goes LAST in <head>, same place the play CDN used to append its <style>
    if '/vendor/tailwind.css' not in h:
        i = h.index('</head>'); h = h[:i] + '<link rel="stylesheet" href="/vendor/tailwind.css">\n' + h[i:]
    h = rep(h, APIBASE_OLD, APIBASE_NEW, 'apiBase'); h = rep(h, LINK_OLD, LINK_NEW, 'mapLink')
    # low-end profile
    h = rep(h, "new THREE.WebGLRenderer({ canvas, antialias: true })",
            "new THREE.WebGLRenderer({ canvas, antialias: !window.ROX_LOW, powerPreference: 'high-performance' })", 'renderer')
    h = rep(h, "worldRenderer.setPixelRatio(Math.min(window.devicePixelRatio || 1, 2));",
            "worldRenderer.setPixelRatio(Math.min(window.devicePixelRatio || 1, window.ROX_LOW ? 1 : 2));", 'pixel ratio')
    h = rep(h, "ratio=Math.min(devicePixelRatio||1,1.5),merge=null", "ratio=Math.min(devicePixelRatio||1,window.ROX_LOW?1:1.5),merge=null", 'ratio init')
    h = rep(h, "const max=Math.min(devicePixelRatio||1,1.5),lo=Math.min(max,1.15);",
            "const max=Math.min(devicePixelRatio||1,window.ROX_LOW?1:1.5),lo=window.ROX_LOW?0.6:Math.min(max,0.9);", 'governor range')
    h = rep(h, "if(bad>=5){r=Math.max(lo,ratio-.1);bad=0}", "if(bad>=(window.ROX_LOW?2:4)){r=Math.max(lo,ratio-.1);bad=0}", 'governor speed')
    h = rep(h, "if(fr%3===0)R.shadowMap.needsUpdate=true;", "if(fr%(window.ROX_LOW?8:3)===0)R.shadowMap.needsUpdate=true;", 'shadow rate')
    h = rep(h, "sz=matchMedia('(pointer:coarse)').matches?1024:2048", "sz=window.ROX_LOW?512:matchMedia('(pointer:coarse)').matches?1024:2048", 'shadow size')
    return h

def patch_lobby(h):
    h = rep(h, APIBASE_OLD, APIBASE_NEW, 'lobby apiBase')
    return rep(h, LINK_OLD, LINK_NEW, 'lobby mapLink')

p = Path(sys.argv[1]); p.write_text(patch_index(p.read_text(encoding='utf-8')), encoding='utf-8')
if len(sys.argv) > 2:
    q = Path(sys.argv[2]); q.write_text(patch_lobby(q.read_text(encoding='utf-8')), encoding='utf-8')
print('app/perf patch ok')
