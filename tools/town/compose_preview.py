"""Paste a whole town together the way the game draws it, to look at without the game.

  python3 tools/town/compose_preview.py sororitas /tmp/town.png [a|b|none]

a = every plot's first building, b = the second of each pair and the Great Shrine,
none = the empty town. Uses assets/gen/town, the keep painting and tools/town/towns.json.
"""

import json
import os
import sys

from PIL import Image

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.normpath(os.path.join(HERE, "..", ".."))
sys.path.insert(0, HERE)
from layout import PLOTS, WALLS  # noqa: E402

f = sys.argv[1]
out = sys.argv[2]
variant = sys.argv[3] if len(sys.argv) > 3 else "a"
S = 1920 / 1600.0
G = os.path.join(ROOT, "assets", "gen", "town")
town = json.load(open(os.path.join(HERE, "towns.json")))[f]
img = Image.open(os.path.join(G, f + "_sky.webp")).convert("RGBA")
cl = Image.open(os.path.join(G, f + "_clouds.webp")).convert("RGBA")
img.alpha_composite(cl, (0, 0))
img.alpha_composite(Image.open(os.path.join(G, f + "_base.webp")).convert("RGBA"))
items = []
if variant != "none":
    for pid, (_, _, _, ids) in PLOTS.items():
        ids = [i for i in ids if i != "keep"]
        if ids:
            items.append(ids[-1] if variant == "b" else ids[0])
    items.append(WALLS)
keep = town["keep"]
draws = [(-1e9 if b == WALLS else town["buildings"][b]["z"], b) for b in items if b in town["buildings"]]
kz = -9000.0
draws.append((kz, "keep"))
for z, b in sorted(draws):
    if b == "keep":
        k = Image.open(os.path.join(ROOT, "assets", "art", "strongholds", f + ".webp")).convert("RGBA")
        w = keep["width"] * S
        k = k.resize((int(w), int(w)), Image.LANCZOS)
        ax, ay = keep["anchor"]
        img.alpha_composite(k, (int(ax * S - w / 2), int(ay * S - w * 0.9)))
        continue
    info = town["buildings"][b]
    im = Image.open(os.path.join(G, "%s_%s.webp" % (f, b))).convert("RGBA")
    x, y, w, h = info["rect"]
    img.alpha_composite(im, (int(round(x * S)), int(round(y * S))))
img.convert("RGB").save(out, quality=90)
print(out)
