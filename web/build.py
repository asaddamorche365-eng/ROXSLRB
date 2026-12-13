#!/usr/bin/env python3
"""
Builds worker/public/index.html from the ORIGINAL ROXSLOB game file + the lobby UI.

    python3 build.py ORIGINAL_GAME.html ../worker/public/index.html

The original file is never modified. Every patch below must match exactly once,
so if you change the original game the build fails loudly instead of silently
producing a half-patched file.
"""
import re
import sys
from pathlib import Path

here = Path(__file__).parent
src_path, out_path = Path(sys.argv[1]), Path(sys.argv[2])
s = src_path.read_text(encoding="utf-8")


def once(old, new, label):
    global s
    n = s.count(old)
    if n != 1:
        sys.exit(f"PATCH FAILED [{label}]: expected 1 match, found {n}")
    s = s.replace(old, new)


css = (here / "lobby.css").read_text(encoding="utf-8")
html = (here / "lobby.html").read_text(encoding="utf-8")
js = (here / "lobby.js").read_text(encoding="utf-8")
bridge = (here / "bridge.js").read_text(encoding="utf-8")
addon = (here / "plaza_villa.js").read_text(encoding="utf-8")  # skate plaza + villa, goes right before the bridge

# 1. styles
once("</head>", f'<style id="rx-style">\n{css}\n</style>\n</head>', "css")

# 2. lobby / account markup (sits above the old home screen)
once("    <!-- 3. ROBLOX-STYLE HOME PAGE & 3D AVATAR CUSTOMIZER -->",
     html + "\n    <!-- 3. ROBLOX-STYLE HOME PAGE & 3D AVATAR CUSTOMIZER -->", "markup")

# 3. the old PLAY button becomes "save & back to lobby" (the game's own click handler is optional-chained, so it simply finds nothing)
s, n = re.subn(
    r'(<button type="button" id=")btn-play-game(".*?>\s*<svg class="w-6 h-6 fill-current" viewBox="0 0 24 24">)<path d="M8 5v14l11-7z"/>(</svg>\s*)PLAY(\s*</button>)',
    r'\1rx-save-back\2<path d="M9 16.2 4.8 12l-1.4 1.4L9 19 21 7l-1.4-1.4z"/>\3SAVE &amp; BACK\4', s, count=1, flags=re.S)
if n != 1:
    sys.exit("PATCH FAILED [play button]")

# 4. back-to-lobby button in the customizer header
once('cursor-pointer">⛶ Fullscreen</button>',
     'cursor-pointer">⛶ Fullscreen</button>\n'
     '                <button id="rx-back-lobby" type="button" class="hud-btn bg-white/10 hover:bg-white/15 text-xs font-semibold px-3 py-1.5 rounded-lg border border-white/10 cursor-pointer">← Lobby</button>',
     "back button")

# 5. network: let the lobby supply a Cloudflare WebSocket transport
once("""        async function connectNet() {
            if (net) return;
""", """        async function connectNet() {
            if (net) return;
            if (window.RXNET_FACTORY) {
                net = window.RXNET_FACTORY({ onState: (i, st) => onState(i, st), onEvent: (e) => onEvent(e), drop: (i) => dropPlayer(i), myId: MY_ID });
                if (net) return;
            }
""", "connectNet")

# 6. respawn at the map's own start area instead of always the first park
once("""                playerState.position.copy(TELEPORT_ZONES[0].pos);
                playerState.velocity.set(0, 0, 0);
                showToast('Respawned at Sakura Flower Park');""",
     """                const rz = TELEPORT_ZONES[window.RXG_ZONE || 0];
                playerState.position.copy(rz.pos);
                playerState.velocity.set(0, 0, 0);
                showToast('Respawned at ' + rz.name.replace(/^\\S+\\s/, ''));""", "respawn")

# 7. in-game phone: Home -> Lobby (+ Invite)
once("app(g1,'🏠','Home',()=>{shut();$('btn-open-home').click()});",
     "app(g1,'🏠','Lobby',()=>{shut();window.RXUI&&RXUI.toLobby()});"
     "app(g1,'💌','Invite',()=>{shut();window.RXUI&&RXUI.invitePanel()});", "phone")

# sofa kiss: the seated kiss loop also runs for villa sofa seats
once("!r || r[0] !== 'wheel') { social.wk = null;", "!r || (r[0] !== 'wheel' && r[0] !== 'vseat')) { social.wk = null;", "sofa kiss self")
once("st.rd[0] === 'wheel' && st.k)", "(st.rd[0] === 'wheel' || st.rd[0] === 'vseat') && st.k)", "sofa kiss remote")

# 8. bridge goes inside the game closure, right before it ends
tail = re.search(r"\n(\s*)\}\)\(\);\s*\n\s*</script>\s*\n</body>", s)
if not tail:
    sys.exit("PATCH FAILED [bridge anchor]")
s = s[:tail.start()] + "\n" + addon + "\n" + bridge + s[tail.start():]

# 9. lobby logic runs after the game's own DOMContentLoaded setup
once("</body>", f"<script id=\"rx-lobby-js\">\n{js}\n</script>\n</body>", "lobby js")

out_path.parent.mkdir(parents=True, exist_ok=True)
out_path.write_text(s, encoding="utf-8")
print(f"built {out_path}  ({out_path.stat().st_size / 1e6:.1f} MB)")
