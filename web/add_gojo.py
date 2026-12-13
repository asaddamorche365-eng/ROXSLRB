#!/usr/bin/env python3
"""Floating emote -> 'GOJO': plays emote_gojo.mp3 (same sync/distance rules as the other emote songs) with subtitles.
   python3 web/add_gojo.py worker/public/index.html   (safe to re-run)"""
import sys
from pathlib import Path
p = Path(sys.argv[1]); h = p.read_text(encoding='utf-8')
def once(old, new):
    global h
    assert h.count(old) == 1, f'anchor x{h.count(old)}: {old[:60]!r}'
    h = h.replace(old, new)
if '/*gojo*/' not in h:
    once('"n":"Floating Meditation"', '"n":"GOJO"')
    once("const SONG={boogie:'emote_boogie.mp3',gambler:'emote_gambler.mp3'},snd={};",
         "const SONG={boogie:'emote_boogie.mp3',gambler:'emote_gambler.mp3',float:'emote_gojo.mp3'},SM={float:1.8},snd={};/*gojo*/")
    once("best={id:E.id,v:.36,t0:E.t0}", "best={id:E.id,v:.36*(SM[E.id]||1),t0:E.t0}")
    once("v=.3*Math.max(0,1-d/38)", "v=.3*(SM[p.E.id]||1)*Math.max(0,1-d/38)")
    once("\nfunction tick(){const now=performance.now();hookNet();", r"""
/* subtitles for voice-line emotes: [from s, to s, text]; follows the audio clock when it plays, else the emote clock */
const SUBS={float:[[0,2.3,"it'll be fine . after all....."],[2.4,99,"You're weak"]]};
const subEl=(()=>{const d=document.createElement('div');d.style.cssText='position:fixed;left:50%;bottom:19%;transform:translateX(-50%);max-width:80vw;padding:6px 16px;border-radius:10px;background:rgba(0,0,0,.62);color:#fff;font:600 clamp(14px,2.4vw,20px) sans-serif;text-align:center;z-index:40;pointer-events:none;display:none;text-shadow:0 1px 2px #000';document.body.appendChild(d);return d})();
function subs(now){let w=null;
 if(!isHomeVisible){if(E&&SUBS[E.id])w={id:E.id,t0:E.t0};else{let bd=38;Object.keys(others).forEach(id=>{const p=others[id];if(!p.E||!p.emOn||!SUBS[p.E.id]||!p.parts)return;const d=flatDist(p.parts.group.position,playerState.position);if(d<bd){bd=d;w={id:p.E.id,t0:p.E.t0}}})}}
 let txt='';if(w){const a=snd[w.id],dur=(a&&a.duration>0)?a.duration:5.851,c=(a&&!a.paused&&a.currentTime>0)?a.currentTime:((now-w.t0)/1000)%dur;for(const s of SUBS[w.id])if(c>=s[0]&&c<s[1]){txt=s[2];break}}
 if(txt){if(subEl.textContent!==txt)subEl.textContent=txt;subEl.style.display='block'}else subEl.style.display='none'}

function tick(){const now=performance.now();hookNet();""")
    once("try{music(now)}catch(e){console.error('emote music',e)}}", "try{music(now);subs(now)}catch(e){console.error('emote music',e)}}")
    p.write_text(h, encoding='utf-8')
print('gojo ok')
