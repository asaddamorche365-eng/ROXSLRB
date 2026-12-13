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

# emote animations (6 parts x [quat xyzw, pos] int16 per frame), without the icons
a = html.index('const DATA=[{"id":"take_l"') + len('const DATA=')
emotes = json.JSONDecoder().raw_decode(html[a:])[0]
for em in emotes:
    em.pop('i', None)
(av_dir / 'emotes.json').write_text(json.dumps(emotes, separators=(',', ':')))

# 2. girl's procedural default hair + face / torso prints, produced by the web code itself
p0 = html.index('/* ===== Default hair: white-pink long waves')
build = html[p0:html.index('/* ===== Characters + Guns', p0)]
build = build.replace("C=h=>new THREE.Color(h).convertSRGBToLinear()", "C=h=>new THREE.Color(h==='#eeb4c4'?0xff0000:0)")
torso = between('function torsoTexture(', 'function buildBlockyAvatar') if 'function torsoTexture(' in html else ''

# Same coordinates as faceTexture() in the web game, one transparent layer per tintable part.
FACE_LAYERS = """() => {
  const S = 512, P = (u) => u * S, INK = '#0b0b0b', out = {};
  const layer = (name, draw) => {
    const c = document.createElement('canvas'); c.width = c.height = S;
    const g = c.getContext('2d'); g.lineCap = 'round'; g.lineWidth = P(0.03); g.strokeStyle = INK;
    const oval = (x, y, rx, ry, col) => { g.fillStyle = col; g.beginPath(); g.ellipse(P(x), P(y), P(rx), P(ry), 0, 0, Math.PI * 2); g.fill(); };
    const curve = (a, b, d) => { g.beginPath(); g.moveTo(P(a[0]), P(a[1])); g.quadraticCurveTo(P(b[0]), P(b[1]), P(d[0]), P(d[1])); g.stroke(); };
    draw(g, oval, curve); out[name] = c.toDataURL();
  };
  layer('blush', (g, oval) => { oval(0.2, 0.66, 0.1, 0.055, 'rgba(232,96,96,0.6)'); oval(0.8, 0.66, 0.1, 0.055, 'rgba(232,96,96,0.6)'); });
  layer('shadow', (g, oval) => { oval(0.32, 0.375, 0.1, 0.05, 'rgba(255,255,255,0.6)'); oval(0.68, 0.375, 0.1, 0.05, 'rgba(255,255,255,0.6)'); });
  for (const female of [false, true]) layer(female ? 'eyes_f' : 'eyes_m', (g, oval, curve) => {
    [0.32, 0.68].forEach((x, i) => {
      const side = i ? 1 : -1;
      oval(x, 0.45, 0.106, 0.14, INK); oval(x - 0.036, 0.4, 0.036, 0.036, '#fff'); oval(x + 0.04, 0.505, 0.016, 0.016, '#fff');
      if (female) curve([x + side * 0.05, 0.365], [x + side * 0.1, 0.35], [x + side * 0.135, 0.315]);
    });
  });
  layer('mouth', (g, oval, curve) => { g.lineWidth = P(0.05); curve([0.36, 0.73], [0.5, 0.9], [0.64, 0.73]); });
  layer('lips', (g, oval, curve) => { g.lineWidth = P(0.06); g.strokeStyle = '#fff'; curve([0.36, 0.73], [0.5, 0.9], [0.64, 0.73]); });
  return out;
}"""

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
    for name, data_url in page.evaluate(FACE_LAYERS).items():
        save_url(data_url, av_dir / f'{name}.png')
    if torso:
        page.add_script_tag(content="var texCache={};const css=()=>'rgba(0,0,0,0)';" +
                            between('function printTexture(', 'const css = (hex)') + torso + 'window.torso=torsoTexture;')
        for name, female in (('torso_m', False), ('torso_f', True)):
            save_url(page.evaluate('(f) => torso(f, 0).image.toDataURL()', female), av_dir / f'{name}.png')
    b.close()
print('styles:', ', '.join(sorted(data)))
