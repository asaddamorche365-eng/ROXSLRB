#!/usr/bin/env python3
"""Puts web/meadow.js into the built page (safe to re-run: it replaces the old meadow block).
   python3 web/add_meadow.py worker/public/index.html
The tree model lives next to the page as worker/public/meadow_tree.glb (loaded at runtime)."""
import re, sys
from pathlib import Path
p = Path(sys.argv[1]); h = p.read_text(encoding='utf-8')
js = (Path(__file__).parent / 'meadow.js').read_text(encoding='utf-8')
blk = '/*meadow-begin*/\n' + js + '/*meadow-end*/\n'
if '/*meadow-begin*/' in h:
    a = h.index('/*meadow-begin*/'); b = h.index('/*meadow-end*/\n') + len('/*meadow-end*/\n')
    h = h[:a] + blk + h[b:]
else:
    i = h.rindex('    })();\n    </script>')
    h = h[:i] + blk + h[i:]
a = "app(g1,'\U0001F3E0'"
if "window.MEADOW&&window.MEADOW.go()" not in h:
    assert h.count(a) == 1, 'phone anchor'
    h = h.replace(a, "app(g1,'\U0001F333','Meadow',()=>{shut();window.MEADOW&&window.MEADOW.go()});\n" + a)
p.write_text(h, encoding='utf-8')
