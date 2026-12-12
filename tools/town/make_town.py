"""Renders the four stronghold towns (decision 0019).

For each faction: the empty town (ground, yards, roads, far hills) and every building as
its own transparent picture, rendered with the same camera so it lands on its plot, with
its shadow on the ground. Then tools/town/finish.py paints them over, crops them and
writes assets/gen/town/ and scripts/ui/town_layout.gd.

The empty town is also rendered in two parts for tools/town/make_ground.py, which lays
painted ground under it: ground.png (the bare ground, yard, roads and far hills, for their
light and shade) and props.png (the keep's rock, braziers, statues and rubble, with their
shadows on a transparent ground).

Needs Blender's Python module (pip install bpy==5.3.0, Python 3.13):

  BPY_PYTHON tools/town/make_town.py [--faction sororitas] [--only base,dwelling_1]
                                     [--preview] [--samples 64] [--out /tmp/town_renders]
"""

import argparse
import json
import math
import os
import random
import sys
import time

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))

import bpy  # noqa: E402
import scene  # noqa: E402
from kit import Kit  # noqa: E402
from layout import BUILDING_SCALE, PLOTS, ROADS, WALLS, YARD  # noqa: E402
from styles import STYLES, palette  # noqa: E402

FACTIONS = ["sororitas", "space_marines", "orks", "chaos"]


def models_of(faction):
    mod = __import__("models_" + faction)
    return mod.MODELS, getattr(mod, "PROPS", None)


def build_town(faction):
    st = STYLES[faction]
    scene.reset()
    cam = scene.camera()
    scene.lights(st["sun"][0], st["sun"][1], st["sun"][2], st["sky"][0], st["sky"][1])
    scene.rim_light(*st["rim"])
    pal = palette(faction)
    ground, far, _h = scene.ground(pal, seed={"sororitas": 3, "space_marines": 5, "orks": 9, "chaos": 11}[faction])
    yard = scene.plaza(pal, YARD[0], YARD[1], "paving", squash=YARD[2], seed=2)
    roads = [scene.road(pal, pts, w, "paving", name, z=0.24 if name == "road_main" else 0.2) for name, pts, w in ROADS]
    catchers = [ground, yard] + roads
    models, props = models_of(faction)

    # The keep's rock: a low mound for Saša's painted keep to stand on.
    mound = Kit(pal)
    mound.frustum((0, 0, -0.5), 21.0, 15.0, 2.2, "rock", n=18)
    mound.frustum((0, 0, 1.7), 15.0, 11.0, 1.2, "rock", n=14)
    kx, ky = PLOTS["keep"][0], PLOTS["keep"][1]
    mound_obj = mound.build("mound", (kx, ky - 2.0, 0), 0, bevel=0.3)

    base_objs = [ground, far, yard, mound_obj] + roads
    standing = [mound_obj]
    if props:
        pk = Kit(pal)
        props(pk)
        standing.append(pk.build("props", (0, 0, 0), 0, bevel=0.03))
    # The near ground: braziers along the road, a gate where it enters, rubble and rocks.
    fk = Kit(pal)
    _foreground(fk, faction)
    standing.append(fk.build("foreground", (0, 0, 0), 0, bevel=0.04))
    base_objs += standing[1:]

    blds = {}
    for pid, (x, y, rot, ids) in PLOTS.items():
        for bid in ids:
            if bid == "keep" or bid not in models:
                continue  # the faction building plot: each town models its own only
            k = Kit(pal)
            models[bid](k)
            blds[bid] = k.build(bid, (x, y, 0), rot, scale=BUILDING_SCALE)
    kw = Kit(pal)
    models[WALLS](kw)
    blds[WALLS] = kw.build(WALLS, (0, 0, 0), 0)
    flat = [ground, far, yard] + roads
    return cam, base_objs, catchers, blds, (flat, standing)


def _foreground(k, faction):
    """What stands on the near ground of every town, in the faction's manner. It is part
    of the empty town, so it keeps clear of the plots."""
    import parts

    rnd = random.Random(7 + len(faction))
    gold = "gold"
    # Braziers or totems in pairs along the road.
    for y in (53.0, 60.0):
        for x in (-4.2, 4.2):
            if faction == "orks":
                k.box((x, y, 0), (0.3, 0.3, 3.4), "wood", tilt=(rnd.uniform(-5, 5), rnd.uniform(-5, 5)))
                k.skull((x, y, 3.4), 0.6, "cloth2")
                k.fire((x, y, 4.2))
            elif faction == "chaos":
                k.cone((x, y, 0), 0.35, 4.2, "stone_dark", n=5)
                k.skull((x, y - 0.1, 2.6), 0.5, "cloth2")
                parts.brazier(k, x + (0.9 if x > 0 else -0.9), y, 0, s=1.1, bowl=gold)
            else:
                k.box((x, y, 0), (0.9, 0.9, 0.5), "stone_dark")
                k.cyl((x, y, 0.5), 0.22, 2.4, "stone", n=8)
                parts.brazier(k, x, y, 2.4, s=1.0, bowl=gold if faction == "sororitas" else "iron")
    # Rubble, rocks and wreckage on the open ground at the sides.
    for _ in range(70):
        x = rnd.uniform(-70, 70)
        y = rnd.uniform(48, 64)
        if abs(x) < 6 or abs(abs(x) - 13) < 6:
            continue
        s = rnd.uniform(0.3, 1.2)
        k.box((x, y, -0.1), (s * rnd.uniform(1, 2), s, s * rnd.uniform(0.5, 1.2)), rnd.choice(["rock", "rock", "stone_dark"]),
              rot=rnd.uniform(0, 90), tilt=(rnd.uniform(-20, 20), rnd.uniform(-20, 20)))
    for side in (-1, 1):
        x0 = side * rnd.uniform(24, 27)
        if faction == "orks":
            parts.scrap_pile(k, x0, 54, 1.6, 5)
            parts.barrel(k, x0 + 2.4, 52, 0, mat="armour")
        elif faction == "chaos":
            parts.cage(k, x0, 55, 2.2, 2.2, 2.6, mat="iron")
            k.cone((x0 + 3.0, 52, 0), 0.4, 5.0, "stone_dark", n=5)
            k.skull((x0 + 3.0, 51.9, 3.2), 0.6, "cloth2")
        elif faction == "space_marines":
            for i in range(4):  # tank traps
                xx = x0 + i * 2.2 * side
                k.box((xx, 55, 0), (2.2, 0.35, 0.35), "iron", rot=45, tilt=(0.0, 30.0))
                k.box((xx, 55, 0), (2.2, 0.35, 0.35), "iron", rot=-45, tilt=(0.0, 30.0))
            k.box((x0, 52, 0), (1.6, 1.2, 1.0), "armour")
        else:
            parts.statue(k, x0, 55, 0, s=1.4, body="stone", base="stone_dark", wings=False, halo=gold, weapon="gold")
            k.cone((x0 + 3.4 * side, 52, 0), 1.0, 1.8, "cloth2", n=6)  # pilgrims' tents
            k.cone((x0 + 5.6 * side, 54, 0), 1.2, 2.0, "cloth2", n=6)


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--faction", default="")
    ap.add_argument("--only", default="")
    ap.add_argument("--preview", action="store_true", help="everything at once, half size, few samples")
    ap.add_argument("--variant", default="a", help="preview: a = first dwelling of each pair, b = second")
    ap.add_argument("--samples", type=int, default=64)
    ap.add_argument("--out", default="/tmp/town_renders")
    args = ap.parse_args(sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else sys.argv[1:])
    factions = [args.faction] if args.faction else FACTIONS
    only = set(args.only.split(",")) if args.only else None
    for f in factions:
        t0 = time.time()
        cam, base_objs, catchers, blds, (flat, standing) = build_town(f)
        rim = bpy.context.scene.objects.get("rim")
        out = os.path.join(args.out, f)
        os.makedirs(out, exist_ok=True)
        if args.preview:
            bpy.context.scene.render.resolution_percentage = 50
            show = []
            for pid, (_, _, _, ids) in PLOTS.items():
                ids = [i for i in ids if i in blds]
                if not ids:
                    continue
                pick = ids[-1] if args.variant == "b" else ids[0]
                show.append(blds[pick])
            show.append(blds[WALLS])
            scene.only(base_objs + show)
            scene.render(os.path.join(out, "preview_%s.png" % args.variant), max(8, args.samples // 4))
            print(f, "preview", round(time.time() - t0, 1), "s")
            continue
        meta = {"faction": f, "buildings": {}}
        # The ground takes no rim light: it is lit from the front, as before.
        if rim is not None:
            rim.hide_render = True
        if only is None or "base" in only:
            scene.only(base_objs)
            scene.render(os.path.join(out, "base.png"), args.samples)
        if only is None or "ground" in only:
            scene.only(flat)
            scene.render(os.path.join(out, "ground.png"), args.samples)
        if only is None or "props" in only:
            scene.only(standing, flat)
            scene.render(os.path.join(out, "props.png"), args.samples)
        if rim is not None:
            rim.hide_render = False
        for bid, ob in blds.items():
            info = {
                "rect": scene.screen_rect(cam, ob),
                "depth": (ob.location - cam.location).length if bid != WALLS else 9999.0,
                "fires": [scene.project(cam, p)[:2] for p in ob["fires"]],
                "smokes": [scene.project(cam, p)[:2] for p in ob["smokes"]],
                "glows": [scene.project(cam, p)[:2] for p in ob["glows"]],
                "sparks": [scene.project(cam, p)[:2] for p in ob["sparks"]],
                "anchor": scene.project(cam, tuple(ob.location))[:2],
            }
            meta["buildings"][bid] = info
            if only is not None and bid not in only:
                continue
            x0, y0, x1, y1 = info["rect"]
            # Room for the shadow, which falls away from the sun (to the right and back).
            pad = (x1 - x0) * 0.6
            scene.only([ob], catchers)
            scene.render(os.path.join(out, bid + ".png"), args.samples, border=(x0 - 12, y0 - 12, x1 + pad, y1 + 24))
            print(f, bid, "rendered", round(time.time() - t0, 1), "s", flush=True)
        kx, ky = PLOTS["keep"][0], PLOTS["keep"][1]
        meta["keep"] = {
            "anchor": scene.project(cam, (kx, ky - 6.0, 2.4))[:2],
            "width": abs(scene.project(cam, (kx + 22.0, ky, 0))[0] - scene.project(cam, (kx - 22.0, ky, 0))[0]),
        }
        with open(os.path.join(out, "meta.json"), "w") as fh:
            json.dump(meta, fh, indent=1)
        print(f, "done in", round(time.time() - t0, 1), "s")


if __name__ == "__main__":
    main()
