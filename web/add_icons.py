#!/usr/bin/env python3
"""Menu / chat / emote button art + 2-column text-only emote panel. Safe to re-run.
   python3 web/add_icons.py worker/public/index.html"""
import sys, base64
from pathlib import Path
p = Path(sys.argv[1]); h = p.read_text(encoding='utf-8'); art = Path(__file__).parent / 'icons'
uri = lambda n: 'url(data:image/png;base64,' + base64.b64encode((art / n).read_bytes()).decode() + ')'
def rep(a, b):
    global h
    if b in h: return
    assert a in h, a
    h = h.replace(a, b, 1)
rep("0,'Menu');", "0,'Menu');pb.id='rx-menu-btn';")
rep("btn.title='Emotes (G)';", "btn.title='Emotes (G)';btn.id='rx-emote-btn';")
rep("pn.style.cssText=css+", "pn.id='rx-emote-panel';pn.style.cssText=css+")
rep("b.innerHTML='<span style=\"font-size:20px\">'+e.i+'</span><br><span style=\"font-size:10px;line-height:1.1;display:block\">'+e.n+'</span>';", "b.textContent=e.n;")
rep("grid-template-columns:repeat(3,1fr);gap:6px", "grid-template-columns:repeat(2,1fr);gap:8px")
rep("<b>🤝 Dap Up</b>", "<b>Dap Up</b>")
rep("'⏹ Stop emote'", "'Stop emote'"); rep("'🤝 Dap with ':'🤝 Join '", "'Dap with ':'Join '"); rep("'🎭 Partner emotes'", "'Partner emotes'")
base = 'background:transparent center/contain no-repeat!important;border:0!important;border-radius:0!important;font-size:0!important;color:transparent!important;box-shadow:none!important;'
css = ('<style id="rx-icons">'
 '#rx-menu-btn,#rx-chat-btn,#rx-emote-btn{' + base + '}#rx-menu-btn>*{display:none!important}'
 '#rx-menu-btn{width:112px!important;height:50px!important;background-image:' + uri('menu.png') + '!important}'
 '#rx-chat-btn{width:70px!important;height:56px!important;background-image:' + uri('chat.png') + '!important}'
 '#rx-chat-feed{left:calc(max(env(safe-area-inset-left),10px) + 78px)!important}'
 '#rx-emote-btn{width:56px!important;height:60px!important;background-image:' + uri('emote.png') + '!important}'
 '#rx-emote-panel button{min-height:46px;padding:8px 6px!important;font:700 13px/1.2 system-ui,sans-serif!important;border-radius:12px!important;background:linear-gradient(#ffffff22,#ffffff0d)!important}'
 '#rx-emote-panel button:active{transform:scale(.96);background:#e11d48!important}'
 '</style>\n')
a = h.find('<style id="rx-icons">')
if a >= 0: h = h[:a] + h[h.index('</style>\n', a) + 9:]
i = h.rindex('</body>'); h = h[:i] + css + h[i:]
p.write_text(h, encoding='utf-8')
