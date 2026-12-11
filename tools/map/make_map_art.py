#!/usr/bin/env python3
"""Pictures the world map makes from the paintings it already has (decision 0025).

    python3 tools/map/make_map_art.py            # then: godot --headless --path . --import

Writes into assets/gen/map/ (never assets/art, so a real painting always wins):
  smoke.png          tileable drifting-smoke texture for the fog shader (r and g: two cloud fields)
  crag_NN.png        standing crags: rock spires cut out of the crag painting and lit from the
                     upper left, with an ember glow on their right edges
  hill_NN.png        standing hills: mounds cut out of the hills painting, lit, melting into the ground
  ruin_NN.png        standing ruins: broken gothic walls cut out of the ruin and road paintings,
                     arched windows, some still lit, rubble at their feet
Needs numpy and Pillow. Deterministic (fixed seeds).
"""
import os
import sys

import numpy as np
from PIL import Image, ImageFilter

ROOT = os.path.normpath(os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", ".."))
OUT = os.path.join(ROOT, "assets", "gen", "map")
SS = 3  # supersampling: sprites are drawn three times larger, then shrunk


def painting(name):
    for root in ("assets/art/terrain", "assets/gen/terrain"):
        for ext in (".webp", ".png"):
            p = os.path.join(ROOT, root, name + ext)
            if os.path.exists(p):
                return np.asarray(Image.open(p).convert("RGB").resize((512, 512)), dtype=np.float32) / 255.0
    sys.exit("missing painting " + name)


def sample(tex, xs, ys, scale=1.0):
    h, w, _ = tex.shape
    xi = (np.floor(xs * scale).astype(np.int64)) % w
    yi = (np.floor(ys * scale).astype(np.int64)) % h
    return tex[yi, xi]


# --- tileable noise ----------------------------------------------------------

def periodic_value_noise(n, freq, rng):
    grid = rng.random((freq, freq)).astype(np.float32)
    xs = np.arange(n, dtype=np.float32) * freq / n
    x0 = np.floor(xs).astype(int)
    fx = xs - x0
    fx = fx * fx * (3 - 2 * fx)
    x1 = (x0 + 1) % freq
    x0 = x0 % freq
    a = grid[np.ix_(x0, x0)]
    b = grid[np.ix_(x0, x1)]
    c = grid[np.ix_(x1, x0)]
    d = grid[np.ix_(x1, x1)]
    fy = fx[:, None]
    fxx = fx[None, :]
    return (a * (1 - fxx) + b * fxx) * (1 - fy) + (c * (1 - fxx) + d * fxx) * fy


def tile_fbm(n, base, octaves, rng, billow=False):
    out = np.zeros((n, n), np.float32)
    amp = 1.0
    tot = 0.0
    f = base
    for _ in range(octaves):
        v = periodic_value_noise(n, f, rng)
        if billow:
            v = 1.0 - np.abs(v * 2.0 - 1.0)
        out += v * amp
        tot += amp
        amp *= 0.5
        f *= 2
    return out / tot


def make_smoke():
    rng = np.random.default_rng(7)
    n = 512
    a = tile_fbm(n, 4, 6, rng, billow=True)
    b = tile_fbm(n, 3, 6, rng)
    a = np.clip((a - a.min()) / (a.max() - a.min()), 0, 1) ** 1.3
    b = np.clip((b - b.min()) / (b.max() - b.min()), 0, 1)
    img = np.stack([a, b, (a + b) * 0.5, np.ones_like(a)], -1)
    Image.fromarray((img * 255).astype(np.uint8), "RGBA").save(os.path.join(OUT, "smoke.png"))


# --- lighting helpers --------------------------------------------------------

LIGHT = np.array([-0.55, -0.62, 0.56], np.float32)
LIGHT /= np.linalg.norm(LIGHT)


def shade(height, k=1.0):
    gy, gx = np.gradient(height)
    nx, ny, nz = -gx * k, -gy * k, np.ones_like(height)
    ln = np.sqrt(nx * nx + ny * ny + nz * nz)
    d = (nx * LIGHT[0] + ny * LIGHT[1] + nz * LIGHT[2]) / ln
    return np.clip(d, 0, 1)


def finish(rgb, alpha, name, size):
    """Shrink a supersampled sprite, soften its rim and save it."""
    a = np.clip(alpha, 0, 1)
    img = np.dstack([np.clip(rgb, 0, 1) * a[..., None], a])  # premultiplied for clean shrinking
    im = Image.fromarray((img * 255).astype(np.uint8), "RGBA")
    im = im.resize((size[0], size[1]), Image.LANCZOS)
    arr = np.asarray(im, dtype=np.float32) / 255.0
    al = arr[..., 3:4]
    rgb = np.where(al > 1e-3, arr[..., :3] / np.maximum(al, 1e-3), 0)
    out = np.dstack([np.clip(rgb, 0, 1), al])
    Image.fromarray((out * 255).astype(np.uint8), "RGBA").save(os.path.join(OUT, name))


def jag(rng, n, amp, freq):
    """A ragged 1-D profile: smooth noise of `freq` bumps over n samples."""
    k = max(2, int(freq))
    pts = rng.normal(0, 1, k + 3)
    xs = np.linspace(0, k, n)
    i = np.floor(xs).astype(int)
    f = xs - i
    f = f * f * (3 - 2 * f)
    return (pts[i] * (1 - f) + pts[i + 1] * f) * amp


# --- crags -------------------------------------------------------------------

def make_crag(idx, rng, rock, dark):
    W, H = 96 * SS, 104 * SS
    ys, xs = np.mgrid[0:H, 0:W].astype(np.float32)
    rgb = np.zeros((H, W, 3), np.float32)
    alpha = np.zeros((H, W), np.float32)
    n = rng.integers(2, 5)
    spires = []
    for i in range(n):
        w = rng.uniform(13, 22) * SS
        h = rng.uniform(42, 78) * SS * (1.0 if i == 0 else rng.uniform(0.55, 0.9))
        bx = W / 2 + rng.uniform(-24, 24) * SS
        by = H - rng.uniform(6, 20) * SS
        spires.append((by, bx, w, h))
    spires.sort()  # far (higher on the picture) first, near ones over them
    for (by, bx, w, h) in spires:
        lean = rng.uniform(-0.25, 0.25) * w
        t = (by - ys) / h                       # 0 at the foot, 1 at the tip
        prof_l = jag(rng, H, 0.16, 9)[ys.astype(int)]
        prof_r = jag(rng, H, 0.16, 9)[ys.astype(int)]
        cx = bx + lean * t
        hw = w * np.clip(1 - t, 0, 1) ** 0.85
        left = cx - hw * (1 + prof_l)
        right = cx + hw * (1 + prof_r)
        inside = (t >= 0) & (t <= 1) & (xs >= left) & (xs <= right)
        # a ridge running up the spire, with a few facets cut across it
        u = (xs - cx) / np.maximum(hw, 1)
        ridge = (1 - np.abs(u)) * hw * 0.9 + t * h * 0.3
        facet = np.sin((ys + xs * 0.35) / (9 * SS) + rng.uniform(0, 6)) * 2.5 * SS
        height = ridge + facet * (1 - np.abs(u))
        lit = shade(height / SS, 1.1)
        tex = sample(rock, xs / SS + rng.uniform(0, 512), ys / SS + rng.uniform(0, 512), 1.6)
        texd = sample(dark, xs / SS + rng.uniform(0, 512), ys / SS, 1.3)
        alb = tex * 0.75 + texd * 0.45
        m = alb.mean()
        alb = np.clip((alb - m) * 1.5 + m, 0, 1)
        col = alb * (0.34 + 1.6 * lit[..., None])
        col *= (0.62 + 0.38 * np.clip(t, 0, 1))[..., None]       # darker toward the foot
        # ember glow licking up the shadowed right edges
        edge = np.clip(1 - (right - xs) / (2.2 * SS), 0, 1) * (u > 0.3)
        col += edge[..., None] * np.array([0.7, 0.26, 0.05]) * (np.clip(1 - t, 0, 1) ** 1.6 * 0.6)[..., None]
        # dark rim outline
        rim = np.clip(1 - np.minimum(xs - left, right - xs) / (1.4 * SS), 0, 1)
        col *= (1 - 0.55 * rim)[..., None]
        rgb = np.where(inside[..., None], col, rgb)
        alpha = np.where(inside, 1.0, alpha)
    # contact shadow and a soft foot
    foot = np.clip((H - ys) / (10 * SS), 0, 1)
    alpha *= 0.35 + 0.65 * foot
    finish(rgb, alpha, "crag_%02d.png" % idx, (96, 104))


# --- hills -------------------------------------------------------------------

def make_hill(idx, rng, soil, grass):
    W, H = 112 * SS, 64 * SS
    ys, xs = np.mgrid[0:H, 0:W].astype(np.float32)
    height = np.zeros((H, W), np.float32)
    alpha = np.zeros((H, W), np.float32)
    n = rng.integers(2, 4)
    mounds = []
    for i in range(n):
        rx = rng.uniform(24, 40) * SS
        ry = rng.uniform(12, 22) * SS
        cx = W / 2 + rng.uniform(-26, 26) * SS
        by = H - rng.uniform(8, 18) * SS
        skew = rng.uniform(-0.35, 0.35)
        mounds.append((by, cx, rx, ry, skew))
    mounds.sort()
    detail = sample(soil, xs / SS + 77, ys / SS + 31, 2.2).mean(-1)
    for (by, cx, rx, ry, skew) in mounds:
        bump = jag(rng, W, 0.10, 9)[xs.astype(int)] + jag(rng, W, 0.04, 23)[xs.astype(int)]
        dx = (xs - cx) / rx
        dx = dx - skew * (1 - dx * dx) * 0.5          # the crest leans to one side
        dy = (by - ys) / (ry * (1 + bump))
        r2 = dx * dx + dy * dy
        inside = (r2 < 1) & (dy >= -0.3)
        hgt = np.sqrt(np.clip(1 - r2, 0, 1)) * ry * (0.85 + 0.3 * detail)
        height = np.where(inside, np.maximum(height, hgt), height)
        alpha = np.where(inside, np.maximum(alpha, np.clip((by - ys) / (16 * SS) + 0.05, 0, 1)), alpha)
    lit = shade(height / SS, 1.25)
    tex = sample(soil, xs / SS, ys / SS, 1.5)
    tg = sample(grass, xs / SS + 200, ys / SS, 1.2)
    alb = tex * 0.55 + tg * 0.5
    m = alb.mean()
    alb = np.clip((alb - m) * 1.35 + m, 0, 1)
    col = alb * (0.28 + 1.15 * lit[..., None])
    # paler crest where the light catches the top, a darker foot
    col += (np.clip(lit - 0.8, 0, 1) * 0.45)[..., None] * np.array([1.0, 0.85, 0.6])
    finish(col, alpha, "hill_%02d.png" % idx, (112, 64))


# --- ruins -------------------------------------------------------------------

def make_ruin(idx, rng, stone, debris):
    W, H = 100 * SS, 92 * SS
    ys, xs = np.mgrid[0:H, 0:W].astype(np.float32)
    rgb = np.zeros((H, W, 3), np.float32)
    alpha = np.zeros((H, W), np.float32)
    n = rng.integers(1, 3) + 1
    walls = []
    for i in range(n):
        ww = rng.uniform(18, 34) * SS
        wh = rng.uniform(34, 62) * SS
        x0 = W / 2 + rng.uniform(-38, 14) * SS
        by = H - rng.uniform(10, 26) * SS
        walls.append((by, x0, ww, wh))
    walls.sort()
    for (by, x0, ww, wh) in walls:
        depth = rng.uniform(5, 9) * SS
        top = by - wh + jag(rng, W, 0.22 * wh, 5)[xs.astype(int)] + np.abs(jag(rng, W, 0.1 * wh, 14)[xs.astype(int)])
        front = (xs >= x0) & (xs <= x0 + ww) & (ys <= by) & (ys >= top)
        # the side face: a slanted strip on the right, in shadow
        sx = xs - (x0 + ww)
        side = (sx > 0) & (sx <= depth) & (ys <= by - sx * 0.55) & (ys >= top + sx * 0.0 - sx * 0.55)
        tex = sample(stone, xs / SS, ys / SS, 1.1) * 0.45 + sample(debris, xs / SS + 90, ys / SS, 1.6) * 0.65
        grey = tex.mean(-1, keepdims=True)
        alb = tex * 0.6 + grey * 0.4
        m = alb.mean()
        alb = np.clip((alb - m) * 1.4 + m, 0, 1)
        light = 0.5 + 0.55 * np.clip((by - ys) / wh, 0, 1)
        colf = alb * light[..., None] * 1.05
        cols = alb * 0.38
        # gothic windows: pointed arches in a row, dark inside, a few still lit
        nwin = max(1, int(ww / (11 * SS)))
        win = np.zeros((H, W), bool)
        glow = np.zeros((H, W), np.float32)
        for k in range(nwin):
            cx = x0 + (k + 0.5) * ww / nwin
            hw = min(3.6 * SS, ww / nwin * 0.3)
            wy0 = by - wh * 0.78
            wy1 = by - wh * 0.38
            arch = (np.abs(xs - cx) <= hw) & (ys <= wy1) & (ys >= wy0 + hw * 1.6 * (1 - np.sqrt(np.clip(1 - (np.abs(xs - cx) / hw) ** 2, 0, 1))))
            win |= arch
            if rng.random() < 0.4:
                glow = np.where(arch, 1.0, glow)
        colf = np.where(win[..., None], np.where(glow[..., None] > 0, np.array([1.0, 0.62, 0.22]) * (0.8 + 0.2 * np.clip((ys - (by - wh * 0.78)) / (wh * 0.4), 0, 1))[..., None], alb * 0.12), colf)
        # lit top edge, dark outline
        topedge = front & (ys - top < 1.6 * SS)
        colf = np.where(topedge[..., None], colf * 1.3, colf)
        leftedge = front & (xs - x0 < 1.4 * SS)
        colf = np.where(leftedge[..., None], colf * 1.3, colf)
        rgb = np.where(side[..., None], cols, rgb)
        alpha = np.where(side, 1.0, alpha)
        rgb = np.where(front[..., None], colf, rgb)
        alpha = np.where(front, 1.0, alpha)
    # rubble heaped at the feet
    rub_h = np.zeros(W, np.float32) + H
    prof = np.abs(jag(rng, W, 1.0, 8))
    for (by, x0, ww, wh) in walls:
        xa = np.arange(W, dtype=np.float32)
        lo, hi = x0 - 10 * SS, x0 + ww + 14 * SS
        span = (xa > lo) & (xa < hi)
        taper = np.clip(np.sin(np.pi * np.clip((xa - lo) / (hi - lo), 0, 1)), 0, 1) ** 0.7
        mound = by + 3 * SS - (by + 3 * SS - (by - (2 + prof * 5) * SS)) * taper
        rub_h = np.where(span, np.minimum(rub_h, mound), rub_h)
    rub = ys >= rub_h[xs.astype(int)]
    rub &= ys <= H - 4 * SS
    rt = sample(debris, xs / SS, ys / SS, 2.0)
    rhgt = (H - ys) + prof[xs.astype(int)] * 4 * SS
    rl = shade(rhgt / SS + sample(debris, xs / SS, ys / SS, 2.0).mean(-1) * 6, 1.0)
    rcol = rt * (0.45 + 0.8 * rl[..., None])
    rgb = np.where(rub[..., None], rcol, rgb)
    alpha = np.where(rub, np.clip((H - 4 * SS - ys) / (4 * SS), 0.2, 1.0), alpha)
    finish(rgb, alpha, "ruin_%02d.png" % idx, (100, 92))


def main():
    os.makedirs(OUT, exist_ok=True)
    make_smoke()
    crags = painting("crags_01")
    road = painting("imperial_road_02")
    hills = painting("hills_01")
    ash = painting("ash_plains_02")
    ruins = painting("hive_ruins_01")
    rng = np.random.default_rng(25)
    for i in range(1, 7):
        make_crag(i, rng, crags, road * 0.5 + crags * 0.5)
    for i in range(1, 6):
        make_hill(i, rng, hills, ash)
    for i in range(1, 7):
        make_ruin(i, rng, road, ruins)
    print("wrote", OUT)


if __name__ == "__main__":
    main()
