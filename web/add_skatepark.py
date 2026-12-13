#!/usr/bin/env python3
"""Puts web/skatepark.js into the built page (safe to re-run).
   python3 web/add_skatepark.py worker/public/index.html
The model lives next to the page as worker/public/skate_park.glb."""
import sys
from pathlib import Path
p = Path(sys.argv[1]); h = p.read_text(encoding='utf-8')
js = (Path(__file__).parent / 'skatepark.js').read_text(encoding='utf-8')
blk = '/*skatepark-begin*/\n' + js + '/*skatepark-end*/\n'
if '/*skatepark-begin*/' in h:
    a = h.index('/*skatepark-begin*/'); b = h.index('/*skatepark-end*/\n') + len('/*skatepark-end*/\n')
    h = h[:a] + blk + h[b:]
else:
    i = h.rindex('    })();\n    </script>')
    h = h[:i] + blk + h[i:]
# movement is clamped to the walled world: route the player's and boards' clamps through the park helper
for old, axis in (('Math.max(-bound, Math.min(bound, nextX))', 'x'), ('Math.max(-bound, Math.min(bound, nextZ))', 'z')):
    new = f"window.parkClamp(next{axis.upper()},'{axis}',bound,playerState.position.z)"
    if new not in h:
        assert h.count(old) == 1, f'clamp anchor {axis}'
        h = h.replace(old, new)
for axis in 'xz':
    old = f'cy.mesh.position.{axis} = Math.max(-bound, Math.min(bound, n{axis}));'
    new = f"cy.mesh.position.{axis} = window.parkClamp(n{axis},'{axis}',bound,cy.mesh.position.z);"
    if new not in h:
        assert h.count(old) == 1, f'board clamp anchor {axis}'
        h = h.replace(old, new)
p.write_text(h, encoding='utf-8')
print('skate park added to', p)
