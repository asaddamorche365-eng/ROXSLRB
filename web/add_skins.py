#!/usr/bin/env python3
"""Adds the Furry, Sweater Girl and Fox Boy characters to the built page (run once).
   python3 web/add_skins.py worker/public/index.html
Needs web/skins.js; the models are worker/public/skin_*.glb."""
import sys
from pathlib import Path

p = Path(sys.argv[1]); h = p.read_text(encoding='utf-8')
if 'function attachSkin(' in h:
    sys.exit('skins already added')

def once(old, new, label):
    global h
    assert h.count(old) == 1, f'patch anchor [{label}] found {h.count(old)}x'
    h = h.replace(old, new)

once("['Officer','c','Object_11']]", "['Officer','c','Object_11'],['Furry','s','furry'],['Sweater Girl','s','girl'],['Fox Boy','s','boy']]", 'list')
once("const _build=buildBlockyAvatar;", (Path(__file__).parent / 'skins.js').read_text(encoding='utf-8') + "const _build=buildBlockyAvatar;", 'code')
once("if(cfg!==avatarConfig)return parts;\n", "if(cfg!==avatarConfig){if(cfg.ch)attachSkin(parts,cfg.ch);return parts}\n", 'others')
once("const def=CH[pick.ch];if(def[1]&&", "const def=CH[pick.ch];if(def[1]==='s')attachSkin(parts,def[2]);if(def[1]&&def[1]!=='s'&&", 'own')
once("b.onclick=()=>{pick.ch=i;", "b.onclick=()=>{pick.ch=i;avatarConfig.ch=c[1]==='s'?c[2]:'';", 'pick')
once("n: avatarConfig.name });", "n: avatarConfig.name, ch: avatarConfig.ch || '' });", 'send')
once("name: String(st.n || 'Player').slice(0, 16) };", "name: String(st.n || 'Player').slice(0, 16), ch: ['furry', 'girl', 'boy'].includes(st.ch) ? st.ch : '' };", 'receive')
p.write_text(h, encoding='utf-8')
print('characters added to', p)
