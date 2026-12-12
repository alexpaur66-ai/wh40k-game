"""Turns the town renders into game pictures (decision 0019).

Paints them over (a Kuwahara filter flattens the render into strokes, a colour grade
warms the lights and deepens the shadows), crops each building to what it covers, paints
each faction's sky, and writes:

  assets/gen/town/<faction>_base.webp       the empty town (ground, yards, far hills)
  assets/gen/town/<faction>_<building>.webp one picture per building, with its shadow,
                                            relit in the town's colours (decision 0026)
  assets/gen/town/<faction>_sky.webp        the sky behind it
  assets/gen/town/<faction>_clouds.webp     a cloud band that drifts across it
  scripts/ui/town_layout.gd                 where each picture goes, its fires and smoke

  python3 tools/town/finish.py [--src /tmp/town_renders] [--faction sororitas]

Needs numpy, scipy and Pillow (tools/requirements.txt). Renders come from make_town.py.
"""

import argparse
import json
import math
import os
import sys

import numpy as np
from PIL import Image
from scipy import ndimage

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from layout import BUILDING_SCALE, FOOT, PLOTS, WALLS  # noqa: E402
from styles import STYLES  # noqa: E402

ROOT = os.path.normpath(os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", ".."))
OUT = os.path.join(ROOT, "assets", "gen", "town")
FACTIONS = ["sororitas", "space_marines", "orks", "chaos"]
SCALE = 1920 / 1600.0


# --- Paint ---------------------------------------------------------------------------

def kuwahara(rgb: np.ndarray, r: int) -> np.ndarray:
    """Classic Kuwahara: each pixel takes the mean of the calmest of the four windows
    around it. rgb float32 H x W x 3."""
    lum = rgb @ np.array([0.299, 0.587, 0.114], dtype=np.float32)
    size = r + 1
    means, vars_ = [], []
    for dy, dx in ((-r, -r), (-r, 0), (0, -r), (0, 0)):
        # A window of `size` whose corner sits at (dy, dx) from the pixel.
        oy, ox = dy + r / 2.0, dx + r / 2.0
        m = np.stack([ndimage.uniform_filter(rgb[..., c], size, mode="nearest") for c in range(3)], -1)
        l1 = ndimage.uniform_filter(lum, size, mode="nearest")
        l2 = ndimage.uniform_filter(lum * lum, size, mode="nearest")
        v = l2 - l1 * l1
        m = ndimage.shift(m, (-oy, -ox, 0), order=0, mode="nearest")
        v = ndimage.shift(v, (-oy, -ox), order=0, mode="nearest")
        means.append(m)
        vars_.append(v)
    idx = np.argmin(np.stack(vars_, 0), 0)
    out = np.zeros_like(rgb)
    for i in range(4):
        out[idx == i] = means[i][idx == i]
    return out


def paint(img: Image.Image, faction: str, strength=1.0) -> Image.Image:
    """Painterly finish for an RGBA render (premultiplied work, straight alpha out)."""
    a = np.asarray(img).astype(np.float32) / 255.0
    rgb, al = a[..., :3], a[..., 3:4]
    pre = rgb * al
    k = kuwahara(pre, 4)
    k = 0.82 * k + 0.18 * pre  # keep some crisp detail
    # Gentle sharpening of the strokes' edges.
    blur = np.stack([ndimage.gaussian_filter(k[..., c], 1.2) for c in range(3)], -1)
    k = np.clip(k + (k - blur) * 0.6 * strength, 0, 1)
    # Grade: warm the lights, cool and deepen the darks, a touch more saturation.
    st = STYLES[faction]
    sun = np.array(st["sun"][1], dtype=np.float32)
    lum = (k @ np.array([0.299, 0.587, 0.114], dtype=np.float32))[..., None]
    shadow = np.array({"sororitas": (0.85, 0.8, 0.95), "space_marines": (0.82, 0.88, 1.0),
                       "orks": (0.9, 0.82, 0.78), "chaos": (0.95, 0.78, 0.9)}[faction], dtype=np.float32)
    tint = shadow + (np.clip(sun * 1.05, 0, 1.15) - shadow) * np.clip(lum * 1.6, 0, 1)
    k = k * (1 - 0.35 * strength) + k * tint * 0.35 * strength
    grey = lum
    k = np.clip(grey + (k - grey) * (1.0 + 0.12 * strength), 0, 1)
    # Canvas: a faint fibre noise, strongest in the mid tones.
    rnd = np.random.default_rng(5)
    n = rnd.normal(0, 1, k.shape[:2]).astype(np.float32)
    n = ndimage.gaussian_filter(n, (0.6, 1.4)) * 0.018 * strength
    k = np.clip(k + n[..., None] * al, 0, 1)
    out_rgb = np.where(al > 1e-4, k / np.maximum(al, 1e-4), 0)
    out = np.concatenate([np.clip(out_rgb, 0, 1), al], -1)
    return Image.fromarray((out * 255 + 0.5).astype(np.uint8), "RGBA")


# --- Relight -------------------------------------------------------------------------

# Each town's light on its buildings (decision 0026): shadows and lights pulled towards the
# town's colours, and the colour of the rim along the tops of roofs and towers.
RELIGHT = {
    "sororitas": {"shadow": (0.42, 0.16, 0.14), "light": (1.0, 0.86, 0.6), "rim": (1.0, 0.78, 0.45)},
    "space_marines": {"shadow": (0.12, 0.17, 0.3), "light": (0.86, 0.92, 1.0), "rim": (0.7, 0.85, 1.0)},
    "orks": {"shadow": (0.3, 0.14, 0.06), "light": (1.0, 0.82, 0.45), "rim": (1.0, 0.7, 0.3)},
    "chaos": {"shadow": (0.22, 0.04, 0.1), "light": (1.0, 0.55, 0.45), "rim": (0.85, 0.4, 1.0)},
}


def relight(img: Image.Image, faction: str, strength=1.0) -> Image.Image:
    """Grades a painted building into its town's colours and lays a thin rim of light along
    its top edges, so it sits in the painted ground and sky (straight alpha in and out)."""
    rl = RELIGHT[faction]
    a = np.asarray(img).astype(np.float32) / 255.0
    rgb, al = a[..., :3], a[..., 3]
    lum = (rgb @ np.array([0.299, 0.587, 0.114], dtype=np.float32))[..., None]
    sh, li = np.array(rl["shadow"], np.float32), np.array(rl["light"], np.float32)
    tint = sh + (li - sh) * np.clip(lum * 1.4, 0, 1)
    rgb = rgb * (1 - 0.3 * strength) + rgb * tint * 1.25 * 0.3 * strength
    # The rim: inside the picture, where the pixels just above (and a little to the side)
    # are sky.
    up = ndimage.shift(al, (3.0, 0.0), order=1, mode="constant", cval=0.0)
    side = ndimage.shift(al, (1.5, -1.5), order=1, mode="constant", cval=0.0)
    rim = np.clip(al - np.minimum(up, side), 0, 1)
    # Not on the shadows the buildings cast (dark and see-through).
    solid = np.clip((al - 0.88) / 0.1, 0, 1) * np.clip((lum[..., 0] - 0.02) / 0.05, 0, 1)
    rim = ndimage.gaussian_filter(rim, 0.8) * solid
    rgb = rgb + np.array(rl["rim"], np.float32) * (rim * 0.4 * strength)[..., None]
    out = np.concatenate([np.clip(rgb, 0, 1), al[..., None]], -1)
    return Image.fromarray((out * 255 + 0.5).astype(np.uint8), "RGBA")


# --- Sky -----------------------------------------------------------------------------

def _fbm(h, w, scale, octaves, seed, wrap_x=True):
    rnd = np.random.default_rng(seed)
    out = np.zeros((h, w), np.float32)
    amp, tot = 1.0, 0.0
    for o in range(octaves):
        cells_x = max(2, int(w / scale * 2 ** o))
        cells_y = max(2, int(h / scale * 2 ** o))
        g = rnd.random((cells_y + 1, cells_x + (0 if wrap_x else 1))).astype(np.float32)
        if wrap_x:
            g = np.concatenate([g, g[:, :1]], 1)
        layer = np.asarray(Image.fromarray(g).resize((w, h), Image.BICUBIC))
        out += layer * amp
        tot += amp
        amp *= 0.5
    return out / tot


def _hex(c):
    c = c.lstrip("#")
    return np.array([int(c[i:i + 2], 16) / 255.0 for i in (0, 2, 4)], np.float32)


def paint_sky(faction: str, horizon: float):
    """Sky picture (1920 x 1080) and a cloud band that tiles left to right."""
    st = STYLES[faction]
    W, H = 1920, 1080
    hy = horizon * SCALE
    y = np.arange(H, dtype=np.float32)[:, None] / hy
    top, mid, low = _hex(st["sky_top"]), _hex(st["sky_mid"]), _hex(st["sky_low"])
    t = np.clip(y, 0, 1)
    col = np.where((t < 0.55)[..., None], top + (mid - top) * (t / 0.55)[..., None],
                   mid + (low - mid) * ((t - 0.55) / 0.45)[..., None])
    col = np.broadcast_to(col, (H, W, 3)).copy()
    # The sun's glow, low on the left (where the light comes from).
    sx, sy = W * 0.16, hy * 0.92
    yy, xx = np.mgrid[0:H, 0:W].astype(np.float32)
    d = np.sqrt(((xx - sx) / 1.0) ** 2 + ((yy - sy) * 2.2) ** 2)
    glow = np.exp(-d / 520.0)[..., None]
    col = col + (_hex(st["sun_glow"]) - col) * glow * 0.75
    # Streaks of high cloud, lit from below near the horizon.
    streak = _fbm(H, W, 700, 5, 11)
    streak = ndimage.gaussian_filter(streak, (2, 30), mode="wrap")
    band = np.clip((streak - 0.5) * 4.0, 0, 1) * np.clip(1.2 - y, 0, 1)
    cl = _hex(st["clouds"])
    col = col * (1 - band[..., None] * 0.55) + cl * band[..., None] * 0.55
    sky = Image.fromarray((np.clip(col, 0, 1) * 255).astype(np.uint8), "RGB")
    _far_skyline(sky, faction, hy, mid, low)
    sky = paint(sky.convert("RGBA"), faction, 0.6).convert("RGB")
    # Drifting clouds: a wide band, transparent elsewhere, tiles in x.
    ch = int(hy * 1.15)
    n = _fbm(ch, W, 420, 6, 23)
    n = ndimage.gaussian_filter(n, (1.5, 6), mode="wrap")
    yy2 = np.arange(ch, dtype=np.float32)[:, None] / ch
    env = np.clip(np.sin(yy2 * math.pi) * 1.3, 0, 1) ** 1.5
    alpha = np.clip((n - 0.5) * 3.2, 0, 1) * env * 0.85
    lit = np.clip((n - 0.52) * 5, 0, 1)
    ccol = cl + (_hex(st["sun_glow"]) * 0.55 + cl * 0.45 - cl) * (lit * (1 - yy2))[..., None] * 0.6
    ccol = np.broadcast_to(ccol, (ch, W, 3))
    clouds = np.concatenate([ccol, alpha[..., None]], -1)
    clouds = Image.fromarray((np.clip(clouds, 0, 1) * 255).astype(np.uint8), "RGBA")
    return sky, clouds


def _far_skyline(sky: Image.Image, faction: str, hy: float, mid, low):
    """Far hive spires, smoke stacks or warp-twisted peaks on the horizon, two layers
    fading into the haze."""
    from PIL import ImageDraw, ImageFilter

    W = sky.width
    for layer, (shade, seed, base_h) in enumerate(((0.25, 3, 105), (0.45, 4, 80))):
        rnd = np.random.default_rng(seed + len(faction))
        mask = Image.new("L", sky.size, 0)
        d = ImageDraw.Draw(mask)
        ground = hy + 30
        x = -40.0
        while x < W + 40:
            w = rnd.uniform(18, 60)
            h = rnd.uniform(0.25, 1.0) ** 1.6 * base_h * (0.6 if faction == "orks" else 1.0)
            if faction == "chaos":
                d.polygon([(x, ground), (x + w * rnd.uniform(0.3, 0.7), ground - h * 1.5), (x + w, ground)], fill=255)
            elif faction == "orks":
                d.rectangle([x, ground - h * 0.4, x + w * 1.6, ground], fill=255)
                if rnd.random() < 0.5:
                    d.rectangle([x + w * 0.5, ground - h * 1.2, x + w * 0.5 + 9, ground], fill=255)
            else:
                d.rectangle([x, ground - h, x + w * 0.6, ground], fill=255)
                d.polygon([(x - 3, ground - h), (x + w * 0.3, ground - h - w * 1.3), (x + w * 0.6 + 3, ground - h)], fill=255)
                if rnd.random() < 0.35:
                    d.rectangle([x + w * 0.25, ground - h - w * 2.4, x + w * 0.35, ground - h], fill=255)
            x += w * rnd.uniform(0.7, 1.6)
        mask = mask.filter(ImageFilter.GaussianBlur(1.2 + layer))
        a = np.asarray(mask).astype(np.float32)[..., None] / 255.0
        haze = (mid * 0.55 + low * 0.45) * (1.0 - shade)
        arr = np.asarray(sky).astype(np.float32) / 255.0
        arr = arr * (1 - a * 0.9) + haze * a * 0.9
        sky.paste(Image.fromarray((np.clip(arr, 0, 1) * 255).astype(np.uint8), "RGB"))


# --- Layout --------------------------------------------------------------------------

def _foot_px(bid: str) -> float:
    """How wide the plot's footprint looks on screen (painted art is scaled to it)."""
    from layout import plot_of

    pid = plot_of(bid)
    if pid not in PLOTS:
        return 0.0
    x, y, _, _ = PLOTS[pid]
    pitch = math.radians(12.5)
    depth = y * math.cos(pitch) + 24.0 * math.sin(pitch)
    return FOOT[pid] * BUILDING_SCALE * (30.0 / 36.0 * 1600.0) / depth


def crop(img: Image.Image, origin=(0, 0)):
    """Crop to the alpha bounds. Returns the image and its top-left in game pixels."""
    bb = img.split()[-1].point(lambda v: 255 if v > 6 else 0).getbbox()
    if bb is None:
        return img, (0.0, 0.0)
    pad = 2
    bb = (max(0, bb[0] - pad), max(0, bb[1] - pad), min(img.width, bb[2] + pad), min(img.height, bb[3] + pad))
    return img.crop(bb), ((origin[0] + bb[0]) / SCALE, (origin[1] + bb[1]) / SCALE)


def write_layout(entries: dict, path: str):
    lines = [
        "## Where each stronghold picture goes on the town screen (decision 0019).",
        "## Written by tools/town/finish.py from the Blender renders; do not edit by hand.",
        "## Positions are in the 1600 x 900 game screen. \"rect\" is where the picture is drawn,",
        "## \"anchor\" the foot of the building (where painted art stands), \"foot\" its width",
        "## there, \"z\" the draw order (far first), and the fires, smoke, glows and sparks",
        "## are where the town's effects play once the building stands.",
        "",
        "const PLOTS := " + _gd(entries["plots"]),
        "",
        "const TOWNS := " + _gd(entries["towns"]),
        "",
    ]
    with open(path, "w") as fh:
        fh.write("\n".join(lines))


def _gd(v, ind=0):
    pad = "\t" * (ind + 1)
    if isinstance(v, dict):
        if not v:
            return "{}"
        items = [pad + '"%s": %s' % (k, _gd(x, ind + 1)) for k, x in v.items()]
        return "{\n" + ",\n".join(items) + "\n" + "\t" * ind + "}"
    if isinstance(v, (list, tuple)):
        if len(v) == 2 and all(isinstance(x, (int, float)) for x in v):
            return "Vector2(%.1f, %.1f)" % (v[0], v[1])
        if len(v) == 4 and all(isinstance(x, (int, float)) for x in v):
            return "Rect2(%.1f, %.1f, %.1f, %.1f)" % tuple(v)
        return "[" + ", ".join(_gd(x, ind + 1) for x in v) + "]"
    if isinstance(v, bool):
        return "true" if v else "false"
    if isinstance(v, float):
        return "%.1f" % v
    if isinstance(v, int):
        return str(v)
    return '"%s"' % v


def finish(src: str, factions, horizon: float):
    os.makedirs(OUT, exist_ok=True)
    layout_path = os.path.join(ROOT, "scripts", "ui", "town_layout.gd")
    # tools/town/towns.json holds every town as last finished: a building not rendered this
    # time (make_town.py --only) keeps its picture and its place from there.
    cache = os.path.join(os.path.dirname(os.path.abspath(__file__)), "towns.json")
    cached = json.load(open(cache)) if os.path.exists(cache) else {}
    towns = {}
    for f in factions:
        d = os.path.join(src, f)
        meta = json.load(open(os.path.join(d, "meta.json")))
        sky, clouds = paint_sky(f, horizon)
        sky.save(os.path.join(OUT, f + "_sky.webp"), quality=86)
        clouds.save(os.path.join(OUT, f + "_clouds.webp"), quality=88)
        # The empty town (the fallback under make_ground.py's painted ground), when rendered.
        if os.path.exists(os.path.join(d, "base.png")):
            base = paint(Image.open(os.path.join(d, "base.png")).convert("RGBA"), f)
            base.save(os.path.join(OUT, f + "_base.webp"), quality=88)
        town = {"keep": {"anchor": meta["keep"]["anchor"], "width": meta["keep"]["width"]},
                "buildings": dict(cached.get(f, {}).get("buildings", {}))}
        for bid, info in meta["buildings"].items():
            p = os.path.join(d, bid + ".png")
            if not os.path.exists(p):
                if bid not in town["buildings"]:
                    print("missing render", p)
                continue
            im = relight(paint(Image.open(p).convert("RGBA"), f), f)
            im, tl = crop(im)
            im.save(os.path.join(OUT, "%s_%s.webp" % (f, bid)), quality=90)
            town["buildings"][bid] = {
                "rect": [tl[0], tl[1], im.width / SCALE, im.height / SCALE],
                "anchor": info["anchor"],
                "foot_px": round(_foot_px(bid), 1),
                "z": round(-info["depth"], 1),
                "fires": info["fires"],
                "smokes": info["smokes"],
                "glows": info["glows"],
                "sparks": info["sparks"],
            }
            print(f, bid, im.size)
        towns[f] = town
    # Keep the factions not redone this time.
    for f, t in cached.items():
        towns.setdefault(f, t)
    towns = json.loads(json.dumps(towns, sort_keys=True))  # one key order for every town
    with open(cache, "w") as fh:
        json.dump(towns, fh, indent=1, sort_keys=True)
    plots = {}
    for pid, (x, y, rot, ids) in PLOTS.items():
        plots[pid] = {"buildings": ids, "foot": FOOT[pid]}
    plots[WALLS] = {"buildings": [WALLS], "foot": 0.0}
    write_layout({"plots": plots, "towns": {f: towns[f] for f in FACTIONS if f in towns}}, layout_path)


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--src", default="/tmp/town_renders")
    ap.add_argument("--faction", default="")
    ap.add_argument("--horizon", type=float, default=154.0)
    a = ap.parse_args()
    finish(a.src, [a.faction] if a.faction else FACTIONS, a.horizon)


if __name__ == "__main__":
    main()
