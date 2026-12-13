#!/usr/bin/env python3
"""Male default hair: replaces the 90 thin spiky locks with smooth rounded masses (safe to re-run).
   python3 web/add_smoothhair.py worker/public/index.html
Uses the same vertex-colour 'paint' helper as the girl's hair, so hair colour changes keep working."""
import sys
from pathlib import Path
p = Path(sys.argv[1]); h = p.read_text(encoding='utf-8')
START = "  for(let i=0;i<90;i++){const th=R()*1.75,ph=R()*6.283"
END = "  lock([[0,1.35,0],[.08,1.75,.05],[.34,1.78,.12]],.06,.2);\n"
NEW = """  /*smoothhair*/ /* soft swept cut: rounded blobs, no spikes */
  const blob=(p,s,r)=>{const geo=new THREE.SphereGeometry(1,24,16);geo.scale(s[0],s[1],s[2]);if(r){geo.rotateX(r[0]);geo.rotateZ(r[2])}geo.translate(p[0],p[1],p[2]);paint(geo,()=>0)};
  blob([0,.82,-.28],[.76,.46,.52]);                       /* back of the head */
  blob([.04,1.2,-.04],[.62,.28,.66],[-.1,0,.05]);         /* soft top volume */
  blob([-.3,1.05,.52],[.44,.15,.2],[.2,0,.45]);           /* side-swept fringe */
  blob([.3,1.07,.5],[.38,.14,.2],[.2,0,-.45]);
  blob([0,1.1,.55],[.32,.12,.17]);
  [-1,1].forEach(s=>blob([s*.63,.75,.2],[.1,.26,.28]));   /* sideburns */
"""
if '/*smoothhair*/' not in h:
    a = h.index(START); b = h.index(END, a) + len(END)
    h = h[:a] + NEW + h[b:]
    p.write_text(h, encoding='utf-8')
print('smooth male hair ok')
