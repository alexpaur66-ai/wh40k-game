#!/usr/bin/env python3
"""Dresses the battlefield from paintings already in the game (decision 0027).

Nothing new is painted: the pieces come from Saša's paintings in assets/art. Writes to
assets/gen/battle/, so a real painted backdrop (assets/art/battle/<same name>) still wins:

  sky_<key>.webp      the far layer: a burning sky over a distant skyline, cut from the faction's
                      battle painting (S-BATTLE-<faction>), or the title painting's hive horizon for
                      "wild" (a lair, or no faction). The battlefield shows it above the field and
                      moves it less than the field when the camera shakes or zooms.
  ground_<code>.webp  the near layer: the ground under the hexes, laid from the terrain paintings
                      (all three variants and a second terrain in patches) in a gentle perspective,
                      lit in the middle and fading into haze at the horizon. One per terrain code.
  smoke.webp          a band of smoke that tiles sideways; it drifts along the horizon.
  obstacle_<kind>_<n>.webp   rubble, craters, wrecks, ruins and bones on the field, cut from the
                      site and stronghold paintings (assets/art/objects, assets/art/strongholds),
                      burnt, darkened or recoloured to fit a battlefield.

and scripts/ui/battle_dress_table.gd (where each obstacle's feet are and where its fires burn).
Also writes assets/gen/screens/battle_{field,lair,siege}.jpg, the flat backdrops behind the quick
battle and the battle reports, so they match the played battlefield.

    python3 tools/art/make_battlefields.py              # everything
    python3 tools/art/make_battlefields.py sky ground   # only some parts (sky, ground, smoke, obstacles, screens)
    python3 tools/art/make_battlefields.py --sheet /tmp/battle.jpg   # and a contact sheet to look at
Then run `godot --headless --path . --import` (the first time for new pictures: import, run this
tool again so it can make their import settings lossy, and import again).

Needs numpy and Pillow. The layout follows a 1600x900 window: the hex field fills the middle, the
horizon sits at HORIZON (in window pixels); every layer is MARGIN larger on each side, so the
camera's shake and zoom never show an edge.
"""
import argparse
import math
import os
import sys

import numpy as np
from PIL import Image, ImageFilter, ImageEnhance

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
ART = os.path.join(ROOT, "assets", "art")
OUT = os.path.join(ROOT, "assets", "gen", "battle")
SCREENS = os.path.join(ROOT, "assets", "gen", "screens")
TABLE_GD = os.path.join(ROOT, "scripts", "ui", "battle_dress_table.gd")

VIEW_W, VIEW_H = 1600, 900
MARGIN_X, MARGIN_Y = 80, 45          # layers are 1760x990, placed at (-80, -45)
LAYER_W, LAYER_H = VIEW_W + 2 * MARGIN_X, VIEW_H + 2 * MARGIN_Y
HORIZON = 196                        # window y of the skyline's foot, in the fog behind the top hex row (~135)
SKY_H = 330                          # the far layer's height from the layer's top (window y -45..285)
GROUND_FADE = (150, 232)             # window y where the ground starts to show and where it is solid
Q = 84

TERRAIN = {".": "ash_plains", "=": "imperial_road", "r": "hive_ruins", "h": "hills", "#": "crags", "~": "toxic_sludge"}
# File-safe names of the terrain codes.
CODE_NAME = {".": "ash", "=": "road", "r": "ruins", "h": "hills", "#": "crags", "~": "sludge"}
# A second terrain laid in patches, so no ground is one tile repeated.
PATCH = {".": "h", "=": ".", "r": ".", "h": ".", "#": "h", "~": "."}
# How each ground is lit: brightness, warmth (r, g, b gain) and contrast.
GROUND_GRADE = {
    ".": (1.14, (1.08, 0.98, 0.9), 1.1),
    "=": (1.02, (1.04, 1.00, 0.92), 1.06),
    "r": (1.12, (1.05, 1.00, 0.94), 1.10),
    "h": (1.06, (1.05, 0.98, 0.92), 1.06),
    "#": (1.45, (1.08, 1.00, 0.92), 1.04),
    "~": (0.98, (1.02, 1.02, 0.92), 1.08),
}

# Far layers: sky colours (top, horizon glow) and the pieces of paintings that make the skyline.
# A piece: (painting, crop box as fractions of it, centre x in window pixels, height in pixels, flip,
# haze 0..1). Pieces are feathered into each other and the sky; the first is the landmark.
SKIES = {
    "chaos": {
        "top": (52, 10, 16), "glow": (236, 92, 50), "haze": (120, 48, 52),
        "pieces": [
            ("screens/faction_chaos", (0.50, 0.00, 1.00, 0.36), 800, 252, False, 0.0),
            ("screens/faction_chaos", (0.62, 0.00, 1.00, 0.36), 250, 222, True, 0.35),
            ("screens/faction_chaos", (0.62, 0.00, 1.00, 0.36), 1350, 222, True, 0.35),
        ],
    },
    "orks": {
        "top": (48, 38, 22), "glow": (240, 140, 60), "haze": (110, 84, 56),
        "pieces": [
            ("screens/faction_orks", (0.56, 0.00, 1.00, 0.33), 800, 252, False, 0.0),
            ("screens/faction_orks", (0.60, 0.00, 1.00, 0.33), 200, 215, True, 0.35),
            ("screens/faction_orks", (0.60, 0.00, 1.00, 0.33), 1400, 215, True, 0.4),
        ],
    },
    "sororitas": {
        "top": (70, 44, 28), "glow": (255, 196, 110), "haze": (150, 112, 80),
        "pieces": [
            ("screens/faction_sororitas", (0.58, 0.00, 0.82, 0.30), 820, 244, False, 0.0),
            ("screens/faction_sororitas", (0.79, 0.00, 1.00, 0.33), 1190, 252, False, 0.05),
            ("screens/faction_sororitas", (0.26, 0.00, 0.43, 0.30), 440, 244, False, 0.1),
            ("screens/faction_sororitas", (0.79, 0.00, 1.00, 0.33), 120, 222, True, 0.4),
            ("screens/faction_sororitas", (0.26, 0.00, 0.43, 0.30), 1480, 215, True, 0.4),
        ],
    },
    "space_marines": {
        "top": (26, 36, 56), "glow": (178, 196, 214), "haze": (92, 110, 132),
        "pieces": [
            ("screens/faction_space_marines", (0.48, 0.00, 1.00, 0.50), 880, 259, False, 0.0),
            ("screens/faction_space_marines", (0.17, 0.00, 0.48, 0.50), 340, 252, False, 0.2),
            ("screens/faction_space_marines", (0.70, 0.05, 1.00, 0.50), 1330, 222, True, 0.4),
        ],
    },
    "wild": {
        "top": (26, 20, 30), "glow": (220, 120, 80), "haze": (86, 64, 70),
        "pieces": [
            ("screens/title", (0.28, 0.34, 0.80, 0.64), 800, 237, False, 0.0),
            ("screens/title", (0.28, 0.34, 0.52, 0.64), 160, 222, True, 0.3),
            ("screens/title", (0.58, 0.34, 0.80, 0.64), 1440, 222, True, 0.3),
        ],
    },
}

# Obstacles: kind -> list of (source, crop box in fractions or None, treatment). Treatments:
# "burn" darkens and scorches, "ember" turns a glow to fire, "plain" keeps the painting.
OBSTACLES = {
    "rubble": [
        ("objects/waystone", None, "plain"),
        ("objects/necron_tomb", None, "stone"),
    ],
    "crater": [
        ("objects/genestealer_lair", None, "ember"),
        ("objects/zombie_pit", None, "scorch"),
    ],
    "wreck": [
        ("objects/refinery", None, "burn"),
        ("objects/cache", None, "burn"),
    ],
    "ruin": [
        ("objects/hab_outbreak", None, "plain"),
        ("objects/memorial", None, "plain"),
    ],
    "bones": [
        ("objects/zombie_pit", None, "plain"),
    ],
    # The broken wall before a stronghold's defenders: a stretch of that stronghold's own wall,
    # its top and sides knocked ragged.
    "wall_sororitas": [("strongholds/sororitas", (0.16, 0.40, 0.46, 0.78), "ragged")],
    "wall_space_marines": [("strongholds/space_marines", (0.10, 0.48, 0.46, 0.84), "ragged")],
    "wall_orks": [("strongholds/orks", (0.02, 0.46, 0.30, 0.88), "ragged")],
    "wall_chaos": [("strongholds/chaos", (0.02, 0.40, 0.32, 0.86), "ragged")],
}
OBST_PX = 300                        # longest side of an obstacle sprite


# --- helpers ------------------------------------------------------------------------------------

def load(key, mode="RGBA"):
    for ext in (".webp", ".png", ".jpg"):
        p = os.path.join(ART, key + ext)
        if os.path.exists(p):
            return Image.open(p).convert(mode)
    sys.exit("missing painting: assets/art/%s" % key)


def arr(im):
    return np.asarray(im).astype(np.float32) / 255.0


def to_img(a, mode=None):
    a = np.clip(a * 255.0 + 0.5, 0, 255).astype(np.uint8)
    return Image.fromarray(a, mode) if mode else Image.fromarray(a)


def smoothstep(e0, e1, x):
    t = np.clip((x - e0) / (e1 - e0), 0.0, 1.0)
    return t * t * (3.0 - 2.0 * t)


def noise(w, h, cell, seed, octaves=4, wrap_x=False):
    """Smooth value noise in 0..1, w x h pixels, features about `cell` pixels wide. With wrap_x
    it tiles both ways (w and h should be multiples of cell)."""
    rng = np.random.default_rng(seed)
    out = np.zeros((h, w), np.float32)
    amp, total = 1.0, 0.0
    for o in range(octaves):
        c = max(2.0, cell / (2 ** o))
        if wrap_x:
            kx, ky = max(1, int(round(w / c))), max(1, int(round(h / c)))
            g = rng.random((ky, kx)).astype(np.float32)
            g = np.tile(g, (3, 3))
            im = Image.fromarray(g, "F").resize((3 * w, 3 * h), Image.BICUBIC)
            out += np.asarray(im)[h:2 * h, w:2 * w] * amp
        else:
            gw, gh = int(math.ceil(w / c)) + 1, int(math.ceil(h / c)) + 1
            g = rng.random((gh, gw)).astype(np.float32)
            im = Image.fromarray(g, "F").resize((int((gw - 1) * c) + 1, int((gh - 1) * c) + 1), Image.BICUBIC)
            out += np.asarray(im)[:h, :w] * amp
        total += amp
        amp *= 0.5
    out /= total
    lo, hi = np.percentile(out, 1), np.percentile(out, 99)
    return np.clip((out - lo) / (hi - lo + 1e-6), 0.0, 1.0)


def sample_wrap(tex, u, v):
    """Bilinear sample of tex (h, w, c) at float pixel coords u, v, wrapping."""
    h, w = tex.shape[:2]
    u = np.mod(u, w)
    v = np.mod(v, h)
    x0 = np.floor(u).astype(np.int32)
    y0 = np.floor(v).astype(np.int32)
    fx = (u - x0)[..., None]
    fy = (v - y0)[..., None]
    x1 = (x0 + 1) % w
    y1 = (y0 + 1) % h
    a = tex[y0, x0] * (1 - fx) + tex[y0, x1] * fx
    b = tex[y1, x0] * (1 - fx) + tex[y1, x1] * fx
    return a * (1 - fy) + b * fy


def lerp(a, b, t):
    return a + (b - a) * t


def save(im, name, lossless=False):
    os.makedirs(OUT, exist_ok=True)
    p = os.path.join(OUT, name + ".webp")
    if lossless:
        im.save(p, "WEBP", lossless=True, quality=90, method=6)
    else:
        im.save(p, "WEBP", quality=Q, method=6)
    return p


# --- the far layer ------------------------------------------------------------------------------

def make_sky(key):
    spec = SKIES[key]
    w, h = LAYER_W, SKY_H
    yy = (np.arange(h, dtype=np.float32) - MARGIN_Y)[:, None]  # window y
    hz = HORIZON
    top = np.array(spec["top"], np.float32) / 255.0
    glow = np.array(spec["glow"], np.float32) / 255.0
    haze = np.array(spec["haze"], np.float32) / 255.0
    # The sky: dark overhead, burning toward the horizon.
    t = smoothstep(-40.0, hz + 10.0, yy)[..., None] ** 1.6
    rgb = np.broadcast_to(lerp(top, glow, t), (h, w, 3)).copy()
    # Clouds in the sky, lit from below.
    cl = noise(w, h, 260, hash(key) % 1000, 5)[..., None]
    rgb = rgb * (0.72 + 0.5 * cl)
    # The skyline pieces, back ones first.
    for i, (src, box, cx, ph, flip, hz_amt) in reversed(list(enumerate(spec["pieces"]))):
        im = load(src, "RGB")
        W, H = im.size
        crop = im.crop((int(box[0] * W), int(box[1] * H), int(box[2] * W), int(box[3] * H)))
        if flip:
            crop = crop.transpose(Image.FLIP_LEFT_RIGHT)
        pw = int(round(crop.width * ph / crop.height))
        crop = crop.resize((pw, ph), Image.LANCZOS)
        if hz_amt > 0:
            crop = crop.filter(ImageFilter.GaussianBlur(1.2 + 2.0 * hz_amt))
        c = arr(crop)
        # The landmark stands on the horizon: its foot a little below it (the ground's haze hides
        # the cut), its sky melting into ours at the top and sides.
        y0 = int(hz + MARGIN_Y + 12 - ph)
        x0 = int(cx + MARGIN_X - pw / 2)
        fx = np.minimum(np.arange(pw) / (pw * 0.2), (pw - 1 - np.arange(pw)) / (pw * 0.2))
        fx = smoothstep(0.0, 1.0, np.clip(fx, 0, 1))[None, :]
        fy = smoothstep(0.0, 0.3, np.arange(ph) / ph)[:, None]
        a = (fx * fy)[..., None]
        # Haze: the further pieces sink into the sky's colour.
        c = lerp(c, lerp(haze, glow, 0.35), hz_amt * 0.55)
        ys, xs = max(0, y0), max(0, x0)
        ye, xe = min(h, y0 + ph), min(w, x0 + pw)
        if ye <= ys or xe <= xs:
            continue
        sub = (slice(ys - y0, ye - y0), slice(xs - x0, xe - x0))
        rgb[ys:ye, xs:xe] = lerp(rgb[ys:ye, xs:xe], c[sub], a[sub])
    # Aerial haze thickens toward the horizon; a glow band right on it.
    hz_band = smoothstep(hz - 110.0, hz + 20.0, yy)[..., None]
    rgb = lerp(rgb, lerp(haze, glow, 0.5), hz_band * 0.42)
    glow_band = np.exp(-((yy - hz) / 26.0) ** 2)[..., None]
    rgb = rgb + glow * glow_band * 0.22
    # A soft darkening at the very top keeps the header readable.
    rgb = rgb * (0.62 + 0.38 * smoothstep(-45.0, 70.0, yy))[..., None]
    out = to_img(np.clip(rgb, 0, 1), "RGB")
    return save(out, "sky_" + key)


# --- the ground ---------------------------------------------------------------------------------

def _terrain_tex(code, variant):
    name = TERRAIN[code]
    for v in (variant, 1):
        p = os.path.join(ART, "terrain", "%s_%02d.webp" % (name, v))
        if os.path.exists(p):
            return arr(Image.open(p).convert("RGB"))
    sys.exit("missing terrain painting for " + name)


def make_ground(code):
    w, h = LAYER_W, LAYER_H
    X = (np.arange(w, dtype=np.float32) - MARGIN_X)[None, :]
    Y = (np.arange(h, dtype=np.float32) - MARGIN_Y)[:, None]
    hz = float(GROUND_FADE[0])
    # Texture pixels per window pixel: 512 painted pixels show as about 330 near the bottom and
    # grow denser toward the horizon, as a plain seen from a little above would.
    s_near = 512.0 / 330.0
    s_far = s_near * 2.3
    t = np.clip((Y - hz) / (VIEW_H + MARGIN_Y - hz), 0.0, 1.0)
    s = 1.0 / (1.0 / s_far + (1.0 / s_near - 1.0 / s_far) * t)
    s = np.broadcast_to(s, (h, 1))
    v = np.cumsum(s[:, 0])[:, None] + 997.0
    u = (X - VIEW_W / 2.0) * s + 3001.0
    u = np.broadcast_to(u, (h, w))
    v = np.broadcast_to(v, (h, w))
    seed = sum(ord(c) for c in code) * 7
    t1, t2, t3 = _terrain_tex(code, 1), _terrain_tex(code, 2), _terrain_tex(code, 3)
    tp = _terrain_tex(PATCH[code], 1)
    g1 = sample_wrap(t1, u, v)
    g2 = sample_wrap(t2, u * 1.0 + 173.0, v + 311.0)
    g3 = sample_wrap(t3, u * 0.97 + 59.0, v * 0.97 + 401.0)
    gp = sample_wrap(tp, u * 1.1 + 17.0, v * 1.1 + 33.0)
    # Patches in ground space (so they shrink toward the horizon too).
    nz = noise(512, 512, 128, seed, 4, wrap_x=True)
    nz = np.stack([nz] * 3, -1)
    n1 = sample_wrap(nz, u * 0.55, v * 0.55)[..., 0]
    n2 = sample_wrap(nz, u * 0.42 + 211.0, v * 0.42 + 97.0)[..., 0]
    n3 = sample_wrap(nz, u * 0.35 + 77.0, v * 0.35 + 301.0)[..., 0]
    rgb = g1
    rgb = lerp(rgb, g2, smoothstep(0.35, 0.65, n1)[..., None])
    rgb = lerp(rgb, g3, smoothstep(0.45, 0.75, n2)[..., None] * 0.85)
    rgb = lerp(rgb, gp, smoothstep(0.62, 0.86, n3)[..., None] * 0.55)
    # Light: brighter mid-tones, a warm pool where the armies meet, darker toward the edges.
    bright, warm, contrast = GROUND_GRADE[code]
    lum = (rgb * np.array([0.3, 0.59, 0.11], np.float32)).sum(-1, keepdims=True)
    rgb = lerp(rgb, lum, 0.22)
    rgb = rgb * np.array(warm, np.float32) * bright
    mean = rgb.mean()
    rgb = (rgb - mean) * contrast + mean
    cx, cy = VIEW_W / 2.0, VIEW_H * 0.52
    d = np.sqrt(((X - cx) / (VIEW_W * 0.5)) ** 2 + ((Y - cy) / (VIEW_H * 0.55)) ** 2)
    pool = np.clip(1.0 - d, 0.0, 1.0) ** 1.5
    rgb = rgb * (0.82 + 0.34 * pool)[..., None] + np.array([0.05, 0.025, 0.0], np.float32) * pool[..., None]
    # Scorched ground in a few places, and ash that settles in big soft patches.
    # Haze toward the horizon, and the ground fades out above it so the far layer shows.
    haze_t = smoothstep(hz + 240.0, hz, Y)
    rgb = lerp(rgb, np.array([0.46, 0.4, 0.35], np.float32), (haze_t * 0.45)[..., None])
    rgb = rgb * (0.7 + 0.3 * smoothstep(VIEW_H + 40.0, VIEW_H - 200.0, Y))[..., None]
    edge = noise(w, 64, 220, seed + 9, 2)[0][None, :] * 18.0
    alpha = smoothstep(GROUND_FADE[0] + edge, GROUND_FADE[1] + edge, Y)
    alpha = np.broadcast_to(alpha, (h, w))
    out = np.concatenate([np.clip(rgb, 0, 1), alpha[..., None]], -1)
    return save(to_img(out, "RGBA"), "ground_" + CODE_NAME[code])


# --- smoke --------------------------------------------------------------------------------------

def make_smoke():
    w, h = 1024, 192
    n = noise(w, h, 180, 77, 5, wrap_x=True)
    n2 = noise(w, h, 60, 78, 4, wrap_x=True)
    d = smoothstep(0.35, 0.85, n * 0.75 + n2 * 0.25)
    yy = np.arange(h, dtype=np.float32)[:, None] / h
    band = np.sin(np.pi * yy) ** 1.4
    a = d * band
    shade = 0.55 + 0.45 * (1.0 - yy) * n2
    rgb = np.stack([shade] * 3, -1)
    out = np.concatenate([rgb, a[..., None]], -1)
    return save(to_img(out, "RGBA"), "smoke")


# --- obstacles ----------------------------------------------------------------------------------

def _treat(a, how, seed):
    rgb, al = a[..., :3], a[..., 3:]
    lum = (rgb * np.array([0.3, 0.59, 0.11], np.float32)).sum(-1, keepdims=True)
    h, w = al.shape[:2]
    if how == "burn":
        # Fire-blackened: drained of colour, darker at the foot, embers kept.
        hot = smoothstep(0.62, 0.9, rgb[..., :1] - rgb[..., 2:3] * 0.6 + lum * 0.3)
        rgb = lerp(rgb, lum * np.array([0.95, 0.85, 0.75], np.float32), 0.55) * 0.82
        rgb = lerp(rgb, a[..., :3], hot)
    elif how == "stone":
        rgb = lerp(rgb, lum * np.array([1.0, 0.94, 0.86], np.float32), 0.6)
    elif how == "ember":
        # The lair's violet glow becomes the red heat of a fresh shell crater.
        vi = smoothstep(0.05, 0.3, rgb[..., 2:3] - rgb[..., 1:2])
        fire = np.concatenate([lum * 1.6 + 0.25, lum * 0.8 + 0.06, lum * 0.25], -1)
        rgb = lerp(rgb, fire, vi)
        rgb = lerp(rgb, lum * np.array([0.9, 0.82, 0.74], np.float32), 0.35 * (1 - vi))
    elif how == "scorch":
        # The plague pit's green slime becomes a smouldering black hollow.
        gr = smoothstep(0.02, 0.16, rgb[..., 1:2] - (rgb[..., :1] + rgb[..., 2:3]) * 0.5)
        dark = np.concatenate([lum * 0.35 + 0.05, lum * 0.22 + 0.02, lum * 0.15], -1)
        rgb = lerp(rgb, dark, gr)
        rgb = lerp(rgb, lum * np.array([0.9, 0.82, 0.74], np.float32), 0.3)
    elif how == "ragged":
        # Knock the cut edges ragged: a jagged top, crumbling sides.
        rng = np.random.default_rng(seed + 31)
        top = noise(w, 8, max(6, w // 10), seed + 11, 3)[0] * 0.22 + 0.02
        top += (rng.random(w) < 0.06) * rng.random(w) * 0.12
        yy = (np.arange(h, dtype=np.float32) / h)[:, None]
        cut = (yy > top[None, :]).astype(np.float32)
        side = noise(8, h, max(6, h // 8), seed + 13, 3)[:, 0] * 0.12 + 0.04
        xx = (np.arange(w, dtype=np.float32) / w)[None, :]
        cut *= smoothstep(0.0, 0.04, xx - side[:, None]) * smoothstep(0.0, 0.04, (1.0 - xx) - side[::-1, None])
        al = al * cut[..., None]
        rgb = rgb * (0.78 + 0.22 * yy[..., None] * 0 + 0.22 * smoothstep(0.0, 0.3, yy - top[None, :])[..., None])
    return np.concatenate([np.clip(rgb, 0, 1), al], -1)


def make_obstacles():
    rows = []
    for kind, srcs in OBSTACLES.items():
        for n, (src, box, how) in enumerate(srcs, 1):
            im = load(src, "RGBA")
            W, H = im.size
            if box:
                im = im.crop((int(box[0] * W), int(box[1] * H), int(box[2] * W), int(box[3] * H)))
            a = arr(im)
            a = _treat(a, how, n)
            im = to_img(a, "RGBA")
            bb = im.getchannel("A").point(lambda v: 255 if v > 24 else 0).getbbox()
            if bb:
                im = im.crop(bb)
            sc = OBST_PX / max(im.size)
            if sc < 1.0:
                im = im.resize((max(1, int(im.width * sc)), max(1, int(im.height * sc))), Image.LANCZOS)
            al = np.asarray(im.getchannel("A")).astype(np.float32) / 255.0
            # Where it stands: the centre of its lowest solid rows.
            ys = np.where(al.max(1) > 0.5)[0]
            foot_y = (ys.max() if len(ys) else im.height - 1) / im.height
            low = al[int(im.height * 0.75):]
            xs = np.where(low.max(0) > 0.5)[0]
            foot_x = ((xs.min() + xs.max()) / 2.0 / im.width) if len(xs) else 0.5
            # Its fires: the brightest warm spots (torches, burning windows).
            rgb = np.asarray(im.convert("RGB")).astype(np.float32) / 255.0
            heat = (rgb[..., 0] - rgb[..., 2]) * rgb[..., 0] * al
            fires = []
            small = Image.fromarray(np.clip(heat * 255, 0, 255).astype(np.uint8)).filter(ImageFilter.GaussianBlur(3))
            hm = np.asarray(small).astype(np.float32)
            for _ in range(3):
                i = int(hm.argmax())
                fy, fx = divmod(i, hm.shape[1])
                if hm[fy, fx] < 90:
                    break
                fires.append((round(fx / im.width, 3), round(fy / im.height, 3)))
                hm[max(0, fy - 30):fy + 30, max(0, fx - 30):fx + 30] = 0
            name = "obstacle_%s_%d" % (kind, n)
            save(im, name, lossless=False)
            rows.append((kind, n, im.size, (round(foot_x, 3), round(foot_y, 3)), fires))
    lines = [
        "## The battlefield's obstacles cut from the paintings: where each stands and where its fires burn.",
        "## Written by tools/art/make_battlefields.py; do not edit.",
        "",
        "## kind -> [{\"id\": texture id under assets/gen/battle, \"size\": [w, h], \"foot\": [x, y] in 0..1, \"fires\": [[x, y], ...]}]",
        "const OBSTACLES := {",
    ]
    by_kind = {}
    for kind, n, size, foot, fires in rows:
        by_kind.setdefault(kind, []).append(
            '{"id": "obstacle_%s_%d", "size": [%d, %d], "foot": [%s, %s], "fires": [%s]}'
            % (kind, n, size[0], size[1], foot[0], foot[1], ", ".join("[%s, %s]" % f for f in fires)))
    for kind, items in by_kind.items():
        lines.append('\t"%s": [' % kind)
        for it in items:
            lines.append("\t\t%s," % it)
        lines.append("\t],")
    lines.append("}")
    with open(TABLE_GD, "w") as f:
        f.write("\n".join(lines) + "\n")
    return rows


# --- flat screens for the quick battle and reports ----------------------------------------------

def make_screens():
    """The far layer, the ground and a few obstacles flattened into one picture per context."""
    os.makedirs(SCREENS, exist_ok=True)
    for ctx, sky, code, extra in (("field", "wild", ".", None), ("lair", "wild", "r", "objects/zombie_pit"),
                                  ("siege", "chaos", "=", "strongholds/chaos")):
        base = Image.new("RGB", (LAYER_W, LAYER_H), (10, 8, 6))
        base.paste(Image.open(os.path.join(OUT, "sky_%s.webp" % sky)).convert("RGB"), (0, 0))
        if extra:
            ex = load(extra, "RGBA")
            eh = 250 if ctx == "siege" else 170
            ex = ex.resize((int(ex.width * eh / ex.height), eh), Image.LANCZOS)
            exa = arr(ex)
            exa[..., :3] = exa[..., :3] * 0.8
            ex = to_img(exa, "RGBA")
            base.paste(ex, (LAYER_W // 2 - ex.width // 2, HORIZON + MARGIN_Y + 40 - ex.height), ex)
        g = Image.open(os.path.join(OUT, "ground_%s.webp" % CODE_NAME[code])).convert("RGBA")
        base.paste(g, (0, 0), g)
        out = base.crop((MARGIN_X, MARGIN_Y, MARGIN_X + VIEW_W, MARGIN_Y + VIEW_H))
        out.save(os.path.join(SCREENS, "battle_%s.jpg" % ctx), "JPEG", quality=86)


def contact_sheet(path):
    tiles = []
    for key in SKIES:
        sky = Image.open(os.path.join(OUT, "sky_%s.webp" % key)).convert("RGB")
        for code in ".r":
            base = Image.new("RGB", (LAYER_W, LAYER_H))
            base.paste(sky, (0, 0))
            g = Image.open(os.path.join(OUT, "ground_%s.webp" % CODE_NAME[code])).convert("RGBA")
            base.paste(g, (0, 0), g)
            tiles.append(base.crop((MARGIN_X, MARGIN_Y, MARGIN_X + VIEW_W, MARGIN_Y + VIEW_H)).resize((640, 360)))
    cols = 2
    sheet = Image.new("RGB", (640 * cols, 360 * ((len(tiles) + cols - 1) // cols)))
    for i, t in enumerate(tiles):
        sheet.paste(t, ((i % cols) * 640, (i // cols) * 360))
    sheet.save(path, quality=88)


def lossy_imports():
    """Lossy WebP and mipmaps for these pictures inside the game (they stay sharp enough and the
    camera's zoom shrinks them smoothly); takes effect at the next --import."""
    import glob
    import re
    want = {"compress/mode": "1", "compress/lossy_quality": "0.9", "mipmaps/generate": "true"}
    n = 0
    for path in glob.glob(os.path.join(OUT, "*.import")):
        text = open(path).read()
        new = text
        for key, value in want.items():
            new = re.sub(r"^%s=.*$" % re.escape(key), "%s=%s" % (key, value), new, flags=re.M)
        if new != text:
            open(path, "w").write(new)
            n += 1
    return n


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("parts", nargs="*", default=[])
    ap.add_argument("--sheet", default="")
    a = ap.parse_args()
    want = lambda p: not a.parts or p in a.parts
    if want("sky"):
        for k in SKIES:
            print("sky", k, make_sky(k))
    if want("ground"):
        for c in TERRAIN:
            print("ground", c, make_ground(c))
    if want("smoke"):
        print("smoke", make_smoke())
    if want("obstacles"):
        for r in make_obstacles():
            print("obstacle", r)
    if want("screens"):
        make_screens()
        print("screens battle_field, battle_lair, battle_siege")
    print("%d import settings made lossy (run --import, then this tool again the first time)" % lossy_imports())
    if a.sheet:
        contact_sheet(a.sheet)
        print("sheet", a.sheet)


if __name__ == "__main__":
    main()
