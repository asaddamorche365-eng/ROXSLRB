#!/usr/bin/env python3
"""Injects web/meadow.js into the built page.  python3 web/add_meadow.py worker/public/index.html"""
import sys
from pathlib import Path
p=Path(sys.argv[1]);h=p.read_text(encoding='utf-8')
if 'id="meadow-begin"' in h or '/*meadow-begin*/' in h: sys.exit('already added')
js=(Path(__file__).parent/'meadow.js').read_text(encoding='utf-8')
i=h.rindex('    })();\n    </script>')
h=h[:i]+'/*meadow-begin*/\n'+js+'/*meadow-end*/\n'+h[i:]
a="app(g1,'🏠'"
assert h.count(a)==1,'phone anchor'
h=h.replace(a,"app(g1,'🌳','Meadow',()=>{shut();window.MEADOW&&window.MEADOW.go()});\n"+a)
p.write_text(h,encoding='utf-8')
