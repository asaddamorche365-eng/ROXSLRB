#!/usr/bin/env python3
"""Adds a 'Full Screen' button to the in-game phone menu (enter full screen + lock landscape again after leaving it).
   python3 web/add_fullscreen_menu.py worker/public/index.html   (safe to re-run)"""
import sys
from pathlib import Path
p = Path(sys.argv[1]); h = p.read_text(encoding='utf-8')
anchor = "app(g1,'','Lobby'"
if '/*fsmenu*/' not in h:
    assert h.count(anchor) == 1, 'menu anchor x%d' % h.count(anchor)
    new = ("app(g1,'','Full Screen',()=>{shut();/*fsmenu*/const e=document.documentElement,rq=e.requestFullscreen||e.webkitRequestFullscreen,"
           "lk=()=>{try{screen.orientation&&screen.orientation.lock&&screen.orientation.lock('landscape').catch(()=>{})}catch(x){}};"
           "if(document.fullscreenElement||document.webkitFullscreenElement){const ex=document.exitFullscreen||document.webkitExitFullscreen;if(ex)ex.call(document)}"
           "else if(rq)Promise.resolve(rq.call(e)).then(lk).catch(lk);else lk()});\n")
    h = h.replace(anchor, new + anchor)
    p.write_text(h, encoding='utf-8')
print('fullscreen menu ok')
