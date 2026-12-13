#!/usr/bin/env python3
"""Exports the web game's hair styles, limbs and face/torso prints into godot/assets (safe to re-run).
   npm i three@0.128.0   (in any folder)
   THREE_JS=<folder>/node_modules/three/build/three.min.js python3 web/export_godot_hair.py
"""
import base64, json, os, re
from pathlib import Path
from playwright.sync_api import sync_playwright

root = Path(__file__).resolve().parent.parent
html = (root / 'worker/public/index.html').read_text(encoding='utf-8')
hair_dir, av_dir = root / 'godot/assets/hair', root / 'godot/assets/avatar'
hair_dir.mkdir(parents=True, exist_ok=True)
av_dir.mkdir(parents=True, exist_ok=True)

def save_url(url, path):
    path.write_bytes(base64.b64decode(url.split(',', 1)[1]))

def between(a, b):
    i = html.index(a)
    return html[i:html.index(b, i)]

# 1. baked styles
a = html.index('window.HAIR_DATA=') + len('window.HAIR_DATA=')
data = json.loads(html[a:html.index('</script>', a)].rstrip().rstrip(';'))
for key, d in data.items():
    d.pop('n', None)
    if d.get('tex'):
        ext = 'png' if d['tex'].startswith('data:image/png') else 'jpg'
        save_url(d['tex'], hair_dir / f'{key}.{ext}')
        d['tex'] = f'{key}.{ext}'
    (hair_dir / f'{key}.json').write_text(json.dumps(d, separators=(',', ':')))

# R15 limb meshes (web/limbs_data.js)
limbs = (root / 'web/limbs_data.js').read_text(encoding='utf-8').strip()
(av_dir / 'limbs.json').write_text(limbs[limbs.index('=') + 1:].rstrip(';'))

# 2. girl's procedural default hair + face / torso prints, produced by the web code itself
p0 = html.index('/* ===== Default hair: white-pink long waves')
build = html[p0:html.index('/* ===== Characters + Guns', p0)]
build = build.replace("C=h=>new THREE.Color(h).convertSRGBToLinear()", "C=h=>new THREE.Color(h==='#eeb4c4'?0xff0000:0)")
face = between('const faceCache = {};', 'const texCache = {};')
torso = between('function torsoTexture(', 'function buildBlockyAvatar') if 'function torsoTexture(' in html else ''

with sync_playwright() as pw:
    b = pw.chromium.launch()
    page = b.new_page()
    page.add_script_tag(path=os.environ['THREE_JS'])
    page.add_script_tag(content='var avatarConfig={hairColor:0},buildHair;' + build)
    girl = page.evaluate('''() => {
      const g = buildHair(true, new THREE.MeshStandardMaterial());
      g.position.y = -0.61; g.scale.set(1.04, 1.02, 1.04); g.updateMatrixWorld(true);
      const pos = [], t = [], idx = []; let base = 0;
      g.children.forEach((m) => {
        const geo = m.geometry.clone().applyMatrix4(m.matrixWorld), P = geo.attributes.position, C = geo.attributes.color;
        for (let i = 0; i < P.count; i++) { pos.push(P.getX(i), P.getY(i), P.getZ(i)); t.push(C.getX(i)); }
        const I = geo.index; for (let i = 0; i < I.count; i++) idx.push(I.getX(i) + base); base += P.count;
      });
      const b64 = (a) => { const u = new Uint8Array(a.buffer); let s = ''; for (let i = 0; i < u.length; i++) s += String.fromCharCode(u[i]); return btoa(s); };
      return { p: b64(Int16Array.from(pos, (v) => Math.round(v * 8000))), i: b64(Uint16Array.from(idx)), t: b64(Uint8Array.from(t, (v) => Math.round(v * 255))), name: 'Long Waves (Default)', verts: base };
    }''')
    print('girl verts', girl.pop('verts'))
    (hair_dir / 'girl_default.json').write_text(json.dumps(girl, separators=(',', ':')))
    page.add_script_tag(content='THREE.CanvasTexture=function(c){this.image=c};' + face.replace('const faceCache', 'var faceCache') + ';window.face=faceTexture;')
    for name, female in (('face_m', False), ('face_f', True)):
        save_url(page.evaluate('(f) => face(f, "smile", {}).image.toDataURL()', female), av_dir / f'{name}.png')
    if torso:
        page.add_script_tag(content="var texCache={};const css=()=>'rgba(0,0,0,0)';" +
                            between('function printTexture(', 'const css = (hex)') + torso + 'window.torso=torsoTexture;')
        for name, female in (('torso_m', False), ('torso_f', True)):
            save_url(page.evaluate('(f) => torso(f, 0).image.toDataURL()', female), av_dir / f'{name}.png')
    b.close()
print('styles:', ', '.join(sorted(data)))
