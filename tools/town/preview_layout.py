"""Quick look at the town layout: boxes on every plot, low samples, keep painting pasted.

  /path/to/bpy-python tools/town/preview_layout.py sororitas /tmp/town_preview.png
"""

import os
import sys

sys.path.insert(0, os.path.dirname(__file__))

import scene  # noqa: E402
from kit import Kit  # noqa: E402
from layout import FOOT, PLOTS  # noqa: E402
from styles import STYLES, palette  # noqa: E402

faction = sys.argv[1] if len(sys.argv) > 1 else "sororitas"
out = sys.argv[2] if len(sys.argv) > 2 else "/tmp/town_preview.png"

sc = scene.reset()
sc.render.resolution_percentage = 50
cam = scene.camera()
st = STYLES[faction]
scene.lights(st["sun"][0], st["sun"][1], st["sun"][2], st["sky"][0], st["sky"][1])
pal = palette(faction)
g, far, _ = scene.ground(pal)
scene.plaza(pal, (0, 92), 34, "paving", squash=0.8)
marks = {}
for pid, (x, y, rot, ids) in PLOTS.items():
    if pid == "keep":
        p = scene.project(cam, (x, y - FOOT[pid] * 0.35, 0))
        marks[pid] = p
        continue
    k = Kit(pal)
    f = FOOT[pid]
    k.box((0, 0, 0), (f, f * 0.8, f * 0.8), "stone")
    k.gable((0, 0, f * 0.8), f, f * 0.8, f * 0.5, "roof")
    k.build(pid, (x, y, 0), rot)
    marks[pid] = scene.project(cam, (x, y, 0))
scene.render(out, 16)

from PIL import Image, ImageDraw  # noqa: E402

im = Image.open(out).convert("RGBA")
w, h = im.size
sky = Image.new("RGBA", (w, h), st["sky_low"])
keep = Image.open(os.path.join(os.path.dirname(__file__), "../../assets/art/strongholds/%s.webp" % faction)).convert("RGBA")
kx, ky, _ = marks["keep"]
s = w / 1600.0
kw = int(FOOT["keep"] / (PLOTS["keep"][1]) * 1333 * s)
keep = keep.resize((kw, kw))
sky.alpha_composite(im)
base = sky
base.alpha_composite(keep, (int(kx * s - kw / 2), int(ky * s - kw * 0.93)))
d = ImageDraw.Draw(base)
for pid, (x, y, _) in marks.items():
    d.ellipse((x * s - 4, y * s - 4, x * s + 4, y * s + 4), fill="red")
    d.text((x * s + 6, y * s), pid, fill="white")
d.rectangle((0, 0, w, 64 * s), outline="yellow")
d.rectangle((0, 720 * s, w, h), outline="yellow")
base.save(out)
print({k: (round(v[0]), round(v[1])) for k, v in marks.items()})
