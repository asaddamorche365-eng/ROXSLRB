#!/usr/bin/env python3
"""Puts the R15-style limbs into the built page (safe to re-run).
   python3 web/add_limbs.py worker/public/index.html
Needs web/limbs_data.js (made by bake_limbs.py) and web/limbs.js."""
import sys
from pathlib import Path

p = Path(sys.argv[1]); h = p.read_text(encoding='utf-8')
here = Path(__file__).parent
blk = ('<script id="limbs">/*limbs-begin*/\n' + (here / 'limbs_data.js').read_text(encoding='utf-8')
       + (here / 'limbs.js').read_text(encoding='utf-8') + '/*limbs-end*/\n</script>\n')

# 1. data + builders, placed just before the hair data script
if '/*limbs-begin*/' in h:
    a = h.index('<script id="limbs">'); b = h.index('/*limbs-end*/\n</script>\n') + len('/*limbs-end*/\n</script>\n')
    h = h[:a] + blk + h[b:]
else:
    anchor = '<script id="hair-data">'
    assert h.count(anchor) == 1, 'hair-data anchor'
    h = h.replace(anchor, blk + anchor)

def once(old, new, label):
    global h
    assert h.count(old) == 1, f'patch anchor [{label}] found {h.count(old)}x'
    h = h.replace(old, new)

# 2. arms sit flush against the (slimmer) segmented sleeves
if 'window.LIMB_DATA ? 0.34' not in h:
    once('const armX = torsoW / 2 + 0.45,', 'const armX = torsoW / 2 + (window.LIMB_DATA ? 0.34 : 0.45),', 'armX')

# 3. makeArm / makeLeg use the segmented limbs when the data is present (old box limbs stay as a fallback)
if 'segmented R15-style arm' not in h:
    once('''            function makeArm(sx) {
                const pivot = new THREE.Group();''',
         '''            function makeArm(sx) {
                if (window.LIMB_DATA) { // segmented R15-style arm: shoulder pivot unchanged, elbow bends on its own
                    const ap = buildR15Arm(sx, { upper: female ? skin : cloth, lower: cloth, hand: skin });
                    ap.position.set(sx * armX, 3.65, 0); root.add(ap); return ap;
                }
                const pivot = new THREE.Group();''', 'makeArm')
    once('''            function makeLeg(sx) {
                const pivot = new THREE.Group();''',
         '''            function makeLeg(sx) {
                if (window.LIMB_DATA) { // segmented leg: hip pivot unchanged, knee + ankle bend on their own
                    const pants = flat(new THREE.Color(cfg.outfitColor).multiplyScalar(0.75).getHex());
                    const lp = buildR15Leg(sx, { upper: pants, lower: pants, foot: shoe });
                    lp.position.set(sx * legX, 1.9, 0);
                    if (female) { // flared trousers hang from the knee
                        const bell = new THREE.Mesh(new THREE.CylinderGeometry(0.6, 0.86, 0.9, 4, 1).rotateY(Math.PI / 4), pants);
                        bell.position.y = -1.45 - window.LIMB_DATA.J.knee; bell.scale.set(1, 1, 1.05); bell.castShadow = true;
                        lp.userData.knee.add(bell);
                    }
                    root.add(lp); return lp;
                }
                const pivot = new THREE.Group();''', 'makeLeg')

# 4. pelvis block: closes the gap between the shirt and the rounded thigh tops (moves with the torso)
if 'limb pelvis' not in h:
    once('            root.scale.setScalar(heightS);',
         """            if (window.LIMB_DATA) { // limb pelvis: pants-coloured hip block overlapping shirt hem and thigh tops
                const pelvisMat = flat(new THREE.Color(cfg.outfitColor).multiplyScalar(0.75).getHex());
                const pelvis = box(Math.min(torsoW, legX * 2 + 0.9) - 0.02, 0.5, 0.93, pelvisMat);
                pelvis.position.y = -0.95; torso.add(pelvis);
                const belt = box(torsoW + 0.02, 0.12, 0.97, flat(0x0d0c10)); belt.position.y = -0.7; torso.add(belt);
            }
            root.scale.setScalar(heightS);""", 'pelvis')
p.write_text(h, encoding='utf-8')
print('limbs added to', p, round(p.stat().st_size / 1e6, 1), 'MB')
