"""Painted ground and sky for the stronghold towns (decision 0026).

The town renders (tools/town/make_town.py) stand on a plain one-colour plane. This lays
the terrain paintings (assets/art/terrain) under them in the town camera's perspective,
paves the yard and roads with the road painting, wears tracks to the plots, darkens the
ground under the keep, scatters rubble, grades everything into the faction's colours and
fades it into haze. Then it stands the props render (the keep's rock, braziers, statues,
with their shadows) on top. The sky is painted again in the faction's colours, with a far
skyline cut from the faction's battle painting (assets/art/screens/faction_<f>), blurred
by haze.

Writes, for each faction:

  assets/gen/town/ground_<faction>_base.webp     the ground and far hills (replaces <f>_base)
  assets/gen/town/ground_<faction>_sky.webp      the sky gradient (replaces <f>_sky)
  assets/gen/town/ground_<faction>_skyline.webp  the far skyline, a band that does not move
  assets/gen/town/ground_<faction>_clouds.webp   a cloud band that drifts and tiles in x

scripts/ui/town_ground.gd draws them, and falls back to the old pictures when they are
missing. A painting at assets/art/town/<same name> wins over any of them.

  python3 tools/town/make_ground.py [--src /tmp/town_renders] [--faction orks] [--sheet /tmp/g.jpg]

Needs the renders ground.png and props.png from make_town.py (--only ground,props is
enough), numpy, scipy and Pillow.
"""

import argparse
import math
import os
import sys

import numpy as np
from PIL import Image, ImageDraw, ImageFilter
from scipy import ndimage

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
from finish import _fbm, paint  # noqa: E402
from layout import BUILDING_SCALE, FOOT, PLOTS, ROADS, YARD  # noqa: E402

ROOT = os.path.normpath(os.path.join(HERE, "..", ".."))
OUT = os.path.join(ROOT, "assets", "gen", "town")
TERRAIN = os.path.join(ROOT, "assets", "art", "terrain")
SCREENS = os.path.join(ROOT, "assets", "art", "screens")
FACTIONS = ["sororitas", "space_marines", "orks", "chaos"]

# The town camera (tools/town/scene.py), in the 1920 x 1080 render.
W, H = 1920, 1080
F = 30.0 / 36.0 * W
CX, CY = W / 2.0, H / 2.0
PITCH = math.radians(12.5)
CAM_Z = 24.0
HORIZON = 154.0 * W / 1600.0
RIDGE = 150.0  # where the far hills' ridge runs, under the skyline
# The skyline band, as scripts/ui/town_ground.gd draws it (top and height, render pixels).
SKYLINE_TOP = int(14 * W / 1600.0)
SKYLINE_H = int(190 * W / 1600.0)


def _c(h):
    h = h.lstrip("#")
    return np.array([int(h[i:i + 2], 16) / 255.0 for i in (0, 2, 4)], np.float32)


# Each faction's look. Paintings are (terrain file, metres one tile covers). "ramp" is the
# colour grade from shadow through middle to light; "keep" how much of each painting's own
# colour survives it. "sky" is top, middle, at the horizon and the sun's glow; "skyline" the
# part of the battle painting (x0, y0, x1, y1 in its 1672 x 941 pixels) cut for the far
# skyline.
LOOKS = {
    "sororitas": {
        # Warm gold and crimson: a shrine world at dusk.
        "ground": [("hills_01", 14.0), ("ash_plains_02", 15.0)], "rubble": ("hive_ruins_02", 11.0),
        "road": ("imperial_road_01", 7.0), "yard": ("imperial_road_02", 8.0), "lot": "road",
        "ramp": ("#2a0e0c", "#9a5a36", "#ffd894"), "keep": 0.55, "value": 1.08,
        "haze": "#c88c64", "haze_amt": 0.6, "rock": ("#3a1e16", "#8a5a3c", "#e8b884"),
        "sky": ("#2a1426", "#8a3e3a", "#f0a868", "#ffe0a0"), "clouds": "#4a2228",
        "skyline": (1400, 30, 1672, 400), "skyline_haze": 0.5,
    },
    "space_marines": {
        # Cold blue stone under a pale sky: a fortress world.
        "ground": [("ash_plains_01", 15.0), ("crags_02", 20.0)], "rubble": ("hive_ruins_01", 11.0), "detail": 1.1,
        "road": ("imperial_road_03", 7.0), "yard": ("imperial_road_01", 8.0), "lot": "road",
        "ramp": ("#0c1220", "#56647a", "#e4ecf6"), "keep": 0.45, "value": 1.12,
        "haze": "#9aaabf", "haze_amt": 0.65, "rock": ("#141a24", "#5a6678", "#c8d4e2"),
        "sky": ("#1c2a40", "#5e7898", "#c8d6e4", "#f4f8ff"), "clouds": "#3a4a60",
        "skyline": (1000, 0, 1672, 470), "skyline_haze": 0.4, "fire": "#ffc890",
    },
    "orks": {
        # Rust and yellow under dirty green-brown smoke.
        "ground": [("hills_02", 14.0), ("ash_plains_03", 15.0)], "rubble": ("hive_ruins_03", 10.0),
        "road": ("ash_plains_01", 8.0), "yard": ("hive_ruins_02", 9.0), "lot": "rubble",
        "ramp": ("#100704", "#683418", "#d08a3c"), "keep": 0.5, "value": 0.92,
        "haze": "#8a7448", "haze_amt": 0.6, "rock": ("#22150c", "#7a4a26", "#d8a860"),
        "sky": ("#1e1c0c", "#6a5226", "#e8a04a", "#ffd070"), "clouds": "#3a3018",
        "skyline": (980, 0, 1672, 400), "skyline_haze": 0.6,
    },
    "chaos": {
        # Black and red, lit violet by the warp; cracks of fire in the ground.
        "ground": [("crags_01", 13.0), ("ash_plains_03", 15.0)], "rubble": ("hive_ruins_01", 11.0),
        "road": ("imperial_road_02", 7.0), "yard": ("imperial_road_03", 8.0), "lot": "scorch",
        "ramp": ("#080306", "#5a1a1a", "#e87a5a"), "keep": 0.45, "value": 0.95,
        "haze": "#5a2240", "haze_amt": 0.6, "rock": ("#0e0608", "#4a1a1c", "#c06a5a"),
        "sky": ("#0e0414", "#4a0e2e", "#d0402e", "#ff9a6a"), "clouds": "#2a0a1e",
        "skyline": (1100, 90, 1672, 330), "skyline_haze": 0.4, "cracks": "#ff4a12", "fire": "#ff5a30",
    },
}


# --- The ground plane ----------------------------------------------------------------

def world_grid():
    """World (x, y) on the ground plane under every pixel, the distance to it, and
    whether the pixel looks at the ground at all (below the horizon)."""
    py, px = np.mgrid[0:H, 0:W].astype(np.float32) + 0.5
    xc = (px - CX) / F
    yc = (CY - py) / F
    dz = yc * math.cos(PITCH) - math.sin(PITCH)
    below = dz < -1e-3
    t = np.where(below, CAM_Z / np.where(below, -dz, 1.0), 1e4)
    X = t * xc
    Y = t * (yc * math.sin(PITCH) + math.cos(PITCH))
    dist = t * np.sqrt(xc * xc + yc * yc + 1.0)
    return X, Y, dist, below


def to_screen(x, y, z=0.0):
    d = y * math.cos(PITCH) + (CAM_Z - z) * math.sin(PITCH)
    sx = CX + F * x / d
    sy = CY - F * (y * math.sin(PITCH) + (z - CAM_Z) * math.cos(PITCH)) / d
    return sx, sy, F / d


class Tile:
    """A seamless terrain painting with its mipmaps, sampled in world metres."""

    def __init__(self, name, metres):
        im = Image.open(os.path.join(TERRAIN, name + ".webp")).convert("RGB")
        n = 1 << int(math.log2(min(im.size)))
        im = im.resize((n, n), Image.LANCZOS)
        a = np.asarray(im).astype(np.float32) / 255.0
        self.levels = [a]
        while self.levels[-1].shape[0] > 4:
            b = self.levels[-1]
            h = b.shape[0] // 2
            self.levels.append(b.reshape(h, 2, h, 2, 3).mean((1, 3)))
        self.n = n
        self.metres = metres
        self.mean = float((a @ np.array([0.299, 0.587, 0.114], np.float32)).mean())

    def sample(self, u, v, lod):
        """u, v in tiles; lod per pixel (0 = full size)."""
        out = np.zeros(u.shape + (3,), np.float32)
        lod = np.clip(lod, 0, len(self.levels) - 1)
        for k, a in enumerate(self.levels):
            w = np.clip(1.0 - np.abs(lod - k), 0, 1)
            m = w > 0
            if not m.any():
                continue
            out[m] += w[m, None] * _bilinear(a, u[m], v[m])
        return out


def _bilinear(a, u, v):
    n = a.shape[0]
    x = u * n - 0.5
    y = v * n - 0.5
    x0 = np.floor(x)
    y0 = np.floor(y)
    fx = (x - x0)[:, None]
    fy = (y - y0)[:, None]
    x0 = x0.astype(np.int64) % n
    y0 = y0.astype(np.int64) % n
    x1 = (x0 + 1) % n
    y1 = (y0 + 1) % n
    return (a[y0, x0] * (1 - fx) * (1 - fy) + a[y0, x1] * fx * (1 - fy)
            + a[y1, x0] * (1 - fx) * fy + a[y1, x1] * fx * fy)


class Grid:
    """Everything make_ground needs to know about each pixel, worked out once."""

    def __init__(self):
        self.X, self.Y, self.dist, self.below = world_grid()
        # World metres one pixel covers, across and along the ground.
        t = self.dist / np.sqrt(((np.mgrid[0:H, 0:W][1] + 0.5 - CX) / F) ** 2 + ((CY - np.mgrid[0:H, 0:W][0] - 0.5) / F) ** 2 + 1.0)
        self.fx = t / F
        self.fy = np.abs(np.gradient(self.Y, axis=0))
        self.fy = np.where(self.below, self.fy, 50.0)
        py, px = np.mgrid[0:H, 0:W].astype(np.float32)
        self.px, self.py = px, py
        # Far hills: above the horizon, or far beyond the town, the painting is laid in
        # screen space instead (the plane would stretch it to a smear).
        self.hills = np.where(self.below, np.clip((self.Y - 175.0) / 60.0, 0, 1), 1.0).astype(np.float32)

    def sample(self, tile, value=1.0, seed=0):
        """The painting laid on the ground in perspective (and in screen space on the far
        hills), its mean brightness brought to `value` x 0.45."""
        off = (seed * 0.37) % 1.0
        u = np.where(self.below, self.X / tile.metres + off, 0.0)
        v = np.where(self.below, -self.Y / tile.metres + off, 0.0)
        across = self.fx * tile.n / tile.metres
        along = self.fy * tile.n / tile.metres
        lod = np.log2(np.maximum(1.0, across ** 0.45 * along ** 0.55)) + 0.3
        near = tile.sample(u, v, lod)
        hu = self.px / 300.0 + off
        hv = self.py / 95.0 + off
        far = tile.sample(hu, hv, np.full(hu.shape, 1.6, np.float32))
        k = self.hills[..., None]
        col = near * (1 - k) + far * k
        return col * (0.45 * value / max(0.05, tile.mean))


def field(seed, sigma_m, lo=-260.0, size=520):
    """A smooth random field in world metres (0..1), sampled at every pixel."""
    rnd = np.random.default_rng(seed)
    a = ndimage.gaussian_filter(rnd.normal(size=(size, size)).astype(np.float32), sigma_m, mode="wrap")
    a = (a - a.mean()) / (a.std() + 1e-6)
    a = 0.5 + 0.5 * np.tanh(a * 0.9)

    def at(g: Grid):
        xi = np.where(g.below, g.X - lo, g.px * 0.2)
        yi = np.where(g.below, g.Y, g.py * 0.2 + 400.0)
        return ndimage.map_coordinates(a, [yi % size, xi % size], order=1, mode="wrap").astype(np.float32)
    return at


def smooth(e0, e1, x):
    t = np.clip((x - e0) / (e1 - e0), 0, 1)
    return t * t * (3 - 2 * t)


def seg_dist(X, Y, pts):
    d = np.full(X.shape, 1e6, np.float32)
    for (ax, ay), (bx, by) in zip(pts[:-1], pts[1:]):
        vx, vy = bx - ax, by - ay
        L2 = vx * vx + vy * vy
        t = np.clip(((X - ax) * vx + (Y - ay) * vy) / L2, 0, 1)
        dx = X - (ax + t * vx)
        dy = Y - (ay + t * vy)
        d = np.minimum(d, np.sqrt(dx * dx + dy * dy))
    return d


def lum(c):
    return c @ np.array([0.299, 0.587, 0.114], np.float32)


def grade(col, look):
    """Pulls a painting's colours into the faction's ramp, keeping some of its own hue."""
    s, m, h = (_c(x) for x in look["ramp"])
    l = np.clip(lum(col), 0, 1.2)[..., None]
    lo = s + (m - s) * np.clip(l / 0.45, 0, 1)
    hi = m + (h - m) * np.clip((l - 0.45) / 0.55, 0, 1)
    ramp = np.where(l < 0.45, lo, hi)
    keep = look["keep"]
    own = col / np.maximum(l, 1e-3) * ramp.mean(-1, keepdims=True)  # own hue at the ramp's value
    return ramp * (1 - keep) + own * keep


# --- Rubble --------------------------------------------------------------------------

def rubble(look, masks_at, seed):
    """Stones and broken masonry scattered over the open ground, far to near: an RGBA layer
    and the stones' (x, y, r) for the record."""
    rnd = np.random.default_rng(seed)
    layer = Image.new("RGBA", (W * 2, H * 2), (0, 0, 0, 0))
    d = ImageDraw.Draw(layer, "RGBA")
    dark, mid, light = ((_c(x) * 255).astype(int) for x in look["rock"])
    stones = []
    tries = 0
    while len(stones) < 260 and tries < 6000:
        tries += 1
        x = rnd.uniform(-80, 80)
        y = rnd.uniform(38, 165)
        if masks_at(x, y) > 0.05:
            continue
        # More of them where the ground is rough: near the sides and the walls.
        if rnd.random() > 0.35 + 0.65 * min(1.0, abs(x) / 60.0 + max(0.0, y - 120) / 40.0):
            continue
        r = rnd.uniform(0.12, 0.5) * (1.6 if rnd.random() < 0.12 else 1.0)
        stones.append((x, y, r))
    stones.sort(key=lambda s: -s[1])
    for x, y, r in stones:
        sx, sy, ppm = to_screen(x, y)
        sx, sy, rp = sx * 2, sy * 2, r * ppm * 2
        if rp < 1.2:
            continue
        k = int(rnd.integers(5, 8))
        ang = rnd.uniform(0, math.pi)
        top = []
        for i in range(k):
            a = ang + 2 * math.pi * i / k + rnd.uniform(-0.3, 0.3)
            rr = rp * rnd.uniform(0.7, 1.1)
            top.append((sx + math.cos(a) * rr, sy + math.sin(a) * rr * 0.5 - rp * 0.35))
        h = rp * rnd.uniform(0.35, 0.7)
        body = [(px, py + h) for px, py in top]
        # Shadow away from the sun (front left): to the right and back.
        d.ellipse([sx - rp * 0.6, sy - rp * 0.55, sx + rp * 1.9, sy + rp * 0.35], fill=(0, 0, 0, 80))
        d.polygon(body, fill=tuple(dark) + (255,))
        d.polygon([(px, py + h * 0.5) for px, py in top], fill=tuple((dark * 0.6 + mid * 0.4).astype(int)) + (255,))
        d.polygon(top, fill=tuple((dark * 0.35 + mid * 0.65).astype(int)) + (255,))
        hl = [(px - rp * 0.12, py - rp * 0.05) for px, py in top[: max(2, k // 2)]] + [(sx, sy - rp * 0.35)]
        if len(hl) >= 3:
            d.polygon(hl, fill=tuple(light) + (110,))
    layer = layer.filter(ImageFilter.GaussianBlur(0.8)).resize((W, H), Image.LANCZOS)
    return np.asarray(layer).astype(np.float32) / 255.0


# --- The whole ground ------------------------------------------------------------------

def make_ground(faction, src, g: Grid):
    look = LOOKS[faction]
    rd = os.path.join(src, faction)
    gr = np.asarray(Image.open(os.path.join(rd, "ground.png")).convert("RGBA")).astype(np.float32) / 255.0
    # The far hills are cut down to a low ridge, so the skyline shows over them.
    rnd = np.random.default_rng(71 + len(faction))
    r = ndimage.gaussian_filter1d(rnd.normal(size=W).astype(np.float32), 45, mode="wrap")
    r = ndimage.gaussian_filter1d(r / (np.abs(r).max() + 1e-6), 4, mode="wrap")
    ridge = RIDGE + 14.0 * r + 4.0 * np.sin(np.arange(W) / 23.0)
    alpha = gr[..., 3] * smooth(ridge[None, :] - 1.2, ridge[None, :] + 1.2, g.py + 0.5)
    # Light and shade from the render: the broad light (sun from the left, the hills'
    # slopes) and the small shade (the edges of the yard and roads).
    L = ndimage.gaussian_filter(lum(gr[..., :3]), 2.0)
    ref = np.percentile(L[(alpha > 0.9) & g.below & (g.Y < 140)], 60)
    broad = ndimage.gaussian_filter(L, 40.0) / max(ref, 1e-3)
    small = L / np.maximum(ndimage.gaussian_filter(L, 12.0), 1e-3)
    light = np.clip(broad, 0.35, 1.7) ** 0.7 * np.clip(small, 0.55, 1.5) ** 0.9

    n1 = field(11 + len(faction), 9.0)(g)
    n2 = field(23 + len(faction), 5.0)(g)
    n3 = field(37 + len(faction), 2.0)(g)
    edge = field(41, 1.2)(g) - 0.5

    val = look["value"]
    tiles = [Tile(n, m) for n, m in look["ground"]]
    a = g.sample(tiles[0], val, 1)
    b = g.sample(tiles[1], val, 2)
    col = a + (b - a) * smooth(0.4, 0.62, n1)[..., None]
    rt = Tile(*look["rubble"])
    rub = g.sample(rt, val * 0.85, 3)
    near_wall = np.clip(np.abs(g.X) / 70.0 + np.clip((g.Y - 115) / 30.0, 0, 1), 0, 1)
    rub_m = smooth(0.58, 0.7, n2) * (0.35 + 0.65 * near_wall)
    col = col + (rub - col) * rub_m[..., None] * 0.85

    # Roads, the yard and the worn ground beside them.
    road_m = np.zeros((H, W), np.float32)
    worn = np.zeros((H, W), np.float32)
    for name, pts, w in ROADS:
        dd = seg_dist(g.X, g.Y, pts) + edge * 0.9
        road_m = np.maximum(road_m, 1 - smooth(w / 2 - 0.35, w / 2 + 0.35, dd))
        worn = np.maximum(worn, 1 - smooth(w / 2, w / 2 + 3.2, dd + (n3 - 0.5) * 2.0))
    # A beaten track to the relic vault, which has no road of its own.
    dd = seg_dist(g.X, g.Y, [(1.5, 82.0), (10.0, 84.5), (17.0, 84.0)]) + edge * 0.8
    worn = np.maximum(worn, 1 - smooth(0.9, 2.4, dd))
    (cx, cy), rad, squash = YARD
    e = np.sqrt((g.X - cx) ** 2 + ((g.Y - cy) / squash) ** 2) + edge * 2.2
    yard_m = 1 - smooth(rad - 0.6, rad + 0.6, e)
    worn = np.maximum(worn, 1 - smooth(rad, rad + 4.0, e + (n3 - 0.5) * 3.0))
    lots = np.zeros((H, W), np.float32)
    lot_ring = np.zeros((H, W), np.float32)
    for pid, (px, py, _rot, _ids) in PLOTS.items():
        if pid == "keep":
            continue
        r = FOOT[pid] * BUILDING_SCALE * 0.5
        dd = np.sqrt((g.X - px) ** 2 + (g.Y - py) ** 2) + edge * 1.4
        lots = np.maximum(lots, 1 - smooth(r * 0.8, r * 1.02, dd))
        lot_ring = np.maximum(lot_ring, np.exp(-((dd - r * 1.05) / 1.6) ** 2))
    worn = np.clip(worn - road_m - yard_m, 0, 1) * g.below

    rtile = Tile(*look["road"])
    road = g.sample(rtile, val * 1.0, 4)
    ytile = Tile(*look["yard"])
    yard = g.sample(ytile, val * 0.92, 5)
    # Worn ground: the same earth, trodden smooth and darker.
    trod = ndimage.gaussian_filter(col, (1.5, 1.5, 0)) * 0.78
    col = col + (trod - col) * (worn * 0.8)[..., None]
    col = col + (yard - col) * yard_m[..., None]
    col = col + (road - col) * road_m[..., None]
    lot_kind = look["lot"]
    lot_col = {"road": road * 1.04, "rubble": rub * 0.8, "scorch": col * 0.45}[lot_kind]
    col = col + (lot_col - col) * (lots * 0.4)[..., None]
    # Keep the paintings' own small strokes, which the grade would flatten.
    l0 = lum(col)
    detail = (l0 - ndimage.gaussian_filter(l0, 3.0)) / np.maximum(ndimage.gaussian_filter(l0, 3.0), 0.05)
    col = grade(col, look) * (1 + look.get("detail", 1.8) * np.clip(detail, -0.7, 0.7))[..., None]
    # Broad patches of light and dark earth (oil, ash, old burns), as a painter would lay them.
    macro = field(53 + len(faction), 14.0)(g)
    dark = smooth(0.62, 0.8, field(59 + len(faction), 6.0)(g)) * (1 - road_m) * (1 - yard_m)
    col = col * ((0.86 + 0.26 * macro) * (1 - 0.3 * dark))[..., None]

    # Shade: around the keep's rock, the lots' rims and the light from the render.
    kx, ky = PLOTS["keep"][0], PLOTS["keep"][1] - 2.0
    dk = np.sqrt((g.X - kx) ** 2 + ((g.Y - ky) * 1.15) ** 2)
    ao = 1 - 0.55 * (1 - smooth(18.0, 30.0, dk)) * g.below
    ao *= 1 - 0.1 * lot_ring * g.below
    col = col * (light * ao)[..., None]
    # Pools of firelight round the braziers at the gate and the keep's door, and the edges
    # of the picture left in shadow, so the eye goes to the town.
    fire = _c(look.get("fire", "#ffb060"))
    pool = np.zeros((H, W), np.float32)
    for fx, fy, fr in ((-4.2, 53.0, 5.0), (4.2, 53.0, 5.0), (-4.2, 60.0, 5.0), (4.2, 60.0, 5.0), (0.0, 112.0, 9.0)):
        pool += np.exp(-((g.X - fx) ** 2 + (g.Y - fy) ** 2) / (2 * fr * fr)) * g.below
    col = col * (1 + (fire * 0.75)[None, None, :] * np.clip(pool, 0, 1.2)[..., None])
    side = smooth(0.42, 1.0, np.abs(g.px - CX) / CX)
    col = col * (1 - 0.38 * side - 0.2 * smooth(0.7, 1.0, g.py / H))[..., None]

    # The faction's own touch: fire in the cracks of a Chaos town.
    glow = np.zeros((H, W), np.float32)
    if "cracks" in look:
        ct = Tile(look["ground"][0][0], look["ground"][0][1])
        cs = lum(g.sample(ct, 1.0, 1))
        crack = smooth(0.2, 0.06, cs) * smooth(0.55, 0.75, n2) * (1 - road_m) * (1 - lots) * g.below * (1 - g.hills)
        crack *= np.clip(1.4 - g.dist / 140.0, 0, 1)
        glow = crack
        col = col + (_c(look["cracks"]) - col) * (crack * 0.85)[..., None]

    # Rubble on the open ground.
    def masks_at(x, y):
        m = 0.0
        for _n, pts, w in ROADS:
            m = max(m, 1.0 if float(seg_dist(np.array([x], np.float32), np.array([y], np.float32), pts)[0]) < w / 2 + 1.0 else 0.0)
        if math.sqrt((x - cx) ** 2 + ((y - cy) / squash) ** 2) < rad + 2:
            m = 1.0
        for pid, (px2, py2, _r, _i) in PLOTS.items():
            rr = 22.0 if pid == "keep" else FOOT[pid] * BUILDING_SCALE * 0.5 + 1.5
            if math.hypot(x - px2, y - py2) < rr:
                m = 1.0
        return m
    st = rubble(look, masks_at, 5 + len(faction))
    sa = st[..., 3:4]
    col = col * (1 - sa) + st[..., :3] * sa

    # Haze: the far ground and the hills fade into the faction's air.
    fog = np.clip(1 - np.exp(-np.maximum(0.0, g.dist - 75.0) / 300.0), 0, 1) * 0.7
    high = np.clip((HORIZON + 5.0 - g.py) / 45.0, 0, 1)  # how near the ridge a pixel is
    fog = np.maximum(fog, g.hills * (0.3 + 0.5 * high)) * look["haze_amt"]
    haze = _c(look["haze"]) * np.clip(broad, 0.6, 1.3)[..., None] ** 0.5
    col = col + (haze - col) * fog[..., None]
    col = col + _c(look["cracks"]) * (glow * 0.35 * (1 - fog))[..., None] if "cracks" in look else col

    out = np.concatenate([np.clip(col, 0, 1), alpha[..., None]], -1)
    base = Image.fromarray((out * 255 + 0.5).astype(np.uint8), "RGBA")
    # The props render (the keep's rock, braziers, statues, wreckage, their shadows),
    # painted over like the buildings, on top.
    pp = os.path.join(rd, "props.png")
    if os.path.exists(pp):
        base.alpha_composite(Image.open(pp).convert("RGBA"))
    else:
        print("warning: no", pp, "(the ground is written without its props)")
    # One painterly pass over all of it, so the paintings and the renders share strokes.
    return paint(base, faction, 0.5)


# --- Sky -------------------------------------------------------------------------------

def make_sky(faction, horizon=154.0 * W / 1600.0):
    look = LOOKS[faction]
    top, mid, low, sun = (_c(x) for x in look["sky"])
    y = np.arange(H, dtype=np.float32)[:, None] / horizon
    t = np.clip(y, 0, 1)
    col = np.where((t < 0.6)[..., None], top + (mid - top) * (t / 0.6)[..., None],
                   mid + (low - mid) * ((t - 0.6) / 0.4)[..., None])
    col = np.broadcast_to(col, (H, W, 3)).copy()
    yy, xx = np.mgrid[0:H, 0:W].astype(np.float32)
    d = np.sqrt((xx - W * 0.14) ** 2 + ((yy - horizon * 0.9) * 2.4) ** 2)
    col = col + (sun - col) * (np.exp(-d / 460.0) * 0.8)[..., None]
    # A bright band of haze along the horizon, behind the skyline's foot.
    col = col + (np.clip(low * 1.18, 0, 1) - col) * (np.exp(-((y - 0.97) / 0.16) ** 2) * 0.7)[..., None]
    # High streaks, lit from below near the horizon.
    streak = ndimage.gaussian_filter(_fbm(H, W, 650, 5, 17 + len(faction)), (2, 34), mode="wrap")
    band = np.clip((streak - 0.5) * 4.0, 0, 1) * np.clip(1.25 - y, 0, 1)
    cl = _c(look["clouds"])
    lit = cl + (sun - cl) * (np.clip(y * 0.9, 0, 1) * 0.5)[..., None]
    col = col * (1 - band[..., None] * 0.5) + lit * band[..., None] * 0.5
    sky = Image.fromarray((np.clip(col, 0, 1) * 255).astype(np.uint8), "RGB")
    sky = paint(sky.convert("RGBA"), faction, 0.5).convert("RGB")

    # A cloud band that tiles left to right, transparent above and below.
    ch = int(horizon * 1.2)
    n = ndimage.gaussian_filter(_fbm(ch, W, 380, 6, 29 + len(faction)), (1.5, 7), mode="wrap")
    yy2 = np.arange(ch, dtype=np.float32)[:, None] / ch
    env = np.clip(np.sin(yy2 * math.pi) * 1.4, 0, 1) ** 1.4
    a = np.clip((n - 0.48) * 3.0, 0, 1) * env * 0.9
    litc = np.clip((n - 0.5) * 5, 0, 1) * yy2
    ccol = cl + ((sun * 0.6 + cl * 0.4) - cl) * (litc * 0.7)[..., None]
    ccol = np.broadcast_to(ccol, (ch, W, 3))
    clouds = Image.fromarray((np.clip(np.concatenate([ccol, a[..., None]], -1), 0, 1) * 255).astype(np.uint8), "RGBA")
    return sky, clouds


def make_skyline(faction, horizon=154.0 * W / 1600.0):
    """The far skyline: the background of the faction's battle painting (its spires,
    fortress or ruins), laid along the horizon, blurred and drowned in haze. A band as wide
    as the screen; its top fades into the sky."""
    look = LOOKS[faction]
    src = Image.open(os.path.join(SCREENS, "faction_%s.webp" % faction)).convert("RGB")
    sw, sh = src.size
    x0, y0, x1, y1 = look["skyline"]
    k = sw / 1672.0
    crop = src.crop((int(x0 * k), int(y0 * k), int(x1 * k), int(y1 * k)))
    band_h = SKYLINE_H
    cw = max(1, int(crop.width * band_h / crop.height))
    crop = crop.resize((cw, band_h), Image.LANCZOS)
    flip = crop.transpose(Image.FLIP_LEFT_RIGHT)
    # Copies side by side, every other one mirrored and each a little smaller or larger
    # (standing on the same horizon), cross-faded where they meet.
    rnd = np.random.default_rng(83 + len(faction))
    band = np.zeros((band_h, W + 2 * cw, 3), np.float32)
    wsum = np.zeros((band_h, W + 2 * cw, 1), np.float32)
    x = -cw // 3
    i = 0
    while x < W + cw:
        sc = rnd.uniform(0.74, 1.0)
        pw, ph = max(8, int(cw * sc)), max(8, int(band_h * sc))
        piece = np.asarray((flip if i % 2 else crop).resize((pw, ph), Image.LANCZOS)).astype(np.float32) / 255.0
        fade = max(8, pw // 4)
        ramp = np.ones(pw, np.float32)
        ramp[:fade] = np.linspace(0.02, 1, fade)
        ramp[-fade:] = np.linspace(1, 0.02, fade)
        vr = smooth(0.0, 0.25, np.arange(ph, dtype=np.float32) / ph)[:, None]
        wgt = (ramp[None, :] * vr)[..., None]
        a0, a1 = max(0, x), min(W + 2 * cw, x + pw)
        if a1 > a0:
            band[band_h - ph:, a0:a1] += piece[:, a0 - x:a1 - x] * wgt[:, a0 - x:a1 - x]
            wsum[band_h - ph:, a0:a1] += wgt[:, a0 - x:a1 - x]
        x += pw - fade
        i += 1
    cover = np.clip(wsum[:, :W, 0] * 1.6, 0, 1)
    band = (band / np.maximum(wsum, 1e-3))[:, :W]
    band = ndimage.gaussian_filter(band, (1.6, 1.6, 0))
    _top, mid, low, _sun = (_c(x) for x in look["sky"])
    # A dark, hazy silhouette against the bright horizon, keeping the painting's fires.
    haze = mid * 0.75 + low * 0.25
    l = lum(band)[..., None]
    tinted = haze * (0.45 + 0.85 * l)
    h = look["skyline_haze"]
    band = band * (1 - h) + tinted * h
    band = ndimage.gaussian_filter(band, (1.2, 1.2, 0))
    yy = np.arange(band_h, dtype=np.float32)[:, None] / band_h
    # Strongest a little above its foot: the bright haze of the horizon shows below it.
    a = smooth(0.0, 0.5, yy) * (1 - 0.6 * smooth(0.62, 1.0, yy)) * 0.88 * cover
    out = np.concatenate([np.clip(band, 0, 1), a[..., None]], -1)
    return Image.fromarray((out * 255 + 0.5).astype(np.uint8), "RGBA")


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--src", default="/tmp/town_renders")
    ap.add_argument("--faction", default="")
    ap.add_argument("--sheet", default="", help="also write a contact sheet of the results here")
    a = ap.parse_args()
    os.makedirs(OUT, exist_ok=True)
    g = Grid()
    factions = [a.faction] if a.faction else FACTIONS
    previews = []
    for f in factions:
        base = make_ground(f, a.src, g)
        sky, clouds = make_sky(f)
        skyline = make_skyline(f)
        base.save(os.path.join(OUT, "ground_%s_base.webp" % f), quality=88)
        sky.save(os.path.join(OUT, "ground_%s_sky.webp" % f), quality=86)
        clouds.save(os.path.join(OUT, "ground_%s_clouds.webp" % f), quality=88)
        skyline.save(os.path.join(OUT, "ground_%s_skyline.webp" % f), quality=86)
        print(f, "ground, sky, clouds and skyline written", flush=True)
        if a.sheet:
            # As town_ground.gd draws them.
            pv = sky.convert("RGBA")
            ch = clouds.height
            hi = Image.new("RGBA", (W, H), (0, 0, 0, 0))
            hi.alpha_composite(clouds.resize((W, int(ch * 1.15))), (0, int(-ch * 0.28)))
            pv.alpha_composite(Image.fromarray((np.asarray(hi) * np.array([1, 1, 1, 0.55])).astype(np.uint8)))
            pv.alpha_composite(skyline, (0, SKYLINE_TOP))
            lo = Image.new("RGBA", (W, H), (0, 0, 0, 0))
            lo.alpha_composite(clouds.resize((W, int(ch * 0.8))), (0, int(SKYLINE_TOP + SKYLINE_H - ch * 0.72)))
            pv.alpha_composite(Image.fromarray((np.asarray(lo) * np.array([1, 1, 1, 0.45])).astype(np.uint8)))
            pv.alpha_composite(base)
            previews.append(pv.convert("RGB").resize((W // 2, H // 2), Image.LANCZOS))
    if a.sheet and previews:
        sheet = Image.new("RGB", (W // 2 * min(2, len(previews)), H // 2 * ((len(previews) + 1) // 2)))
        for i, p in enumerate(previews):
            sheet.paste(p, ((i % 2) * (W // 2), (i // 2) * (H // 2)))
        sheet.save(a.sheet, quality=85)


if __name__ == "__main__":
    main()
