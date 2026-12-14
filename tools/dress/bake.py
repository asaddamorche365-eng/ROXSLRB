# Roblox shirt template (585x559) -> godot/assets/avatar/dress_*.png
# Usage: python3 tools/dress/bake.py web spider.jpg   |   python3 tools/dress/bake.py kitty kitty.jpg
import sys
from PIL import Image

name, src = sys.argv[1], sys.argv[2]
im = Image.open(src).convert("RGBA")
assert im.size == (585, 559), "not a shirt template"
px = im.load()

def white(x, y):
    return min(px[x, y][:3]) > 228

if name == "kitty":   # the jpg has no alpha: make the bare-skin parts transparent
    clear = set()
    # above the neckline: flood from the top edge of each torso face
    for x0, w in [(165, 64), (231, 128), (361, 64), (427, 128)]:
        todo = [(x, y) for x in range(x0 + 2, x0 + w - 2) for y in (75, 76) if white(x, y)]
        while todo:
            x, y = todo.pop()
            if (x, y) in clear or not (x0 <= x < x0 + w and 74 <= y < 150) or not white(x, y):
                continue
            clear.add((x, y))
            todo += [(x + 1, y), (x - 1, y), (x, y + 1), (x, y - 1)]
    clear |= {(x, y) for x in range(231, 359) for y in range(8, 72) if white(x, y)}   # shoulders (straps stay)
    # bare midriff, the navel piercing stays
    clear |= {(x, y) for x in range(165, 555) for y in range(155, 171)
              if min(px[x, y][:3]) > 200 and px[x, y][0] - px[x, y][1] < 25}
    for x, y in clear:
        px[x, y] = px[x, y][:3] + (0,)

im.save("godot/assets/avatar/dress_%s.png" % name)
