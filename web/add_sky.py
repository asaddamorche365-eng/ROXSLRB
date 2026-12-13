#!/usr/bin/env python3
"""Puts web/sky.js into the built page (safe to re-run: it replaces the old sky block) and adds a 'Sky Castle' phone-menu button.
   python3 web/add_sky.py worker/public/index.html
Models live next to the page: worker/public/sky_castle.glb (and later dragon_fly.glb)."""
import sys
from pathlib import Path
p = Path(sys.argv[1]); h = p.read_text(encoding='utf-8')
here = Path(__file__).parent
js = (here / 'sky.js').read_text(encoding='utf-8')
inc = '/*@include sky_castle.js@*/'
assert inc in js, 'include marker missing in sky.js'
js = js.replace(inc, (here / 'sky_castle.js').read_text(encoding='utf-8'))
blk = '/*sky-begin*/\n' + js + '/*sky-end*/\n'
if '/*sky-begin*/' in h:
    a = h.index('/*sky-begin*/'); b = h.index('/*sky-end*/\n') + len('/*sky-end*/\n')
    h = h[:a] + blk + h[b:]
else:
    i = h.rindex('    })();\n    </script>')
    h = h[:i] + blk + h[i:]
a = "app(g1,'','Lobby'"
if "window.SKY&&window.SKY.go()" not in h:
    assert h.count(a) == 1, 'phone menu anchor'
    h = h.replace(a, "app(g1,'','Sky Castle',()=>{shut();window.SKY&&window.SKY.go()});\n" + a)
p.write_text(h, encoding='utf-8')
