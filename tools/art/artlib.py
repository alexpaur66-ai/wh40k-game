"""Shared helpers for the procedural art: noise, lighting, palettes, figure rigs.

Style (see docs/decisions/0007-code-made-art.md): fire-lit engraved silhouettes over
painterly smoke. Figures are drawn as flat shapes at 4x size, lit from a height field
made from their own mask, coloured per part, hatched in the shadows, rim-lit by fire
from behind, and dissolved into smoke and embers at the bottom.
"""
import math

import numpy as np
from PIL import Image, ImageDraw, ImageFilter
from scipy import ndimage

# --- colour -------------------------------------------------------------------


def hexc(s):
    s = s.lstrip("#")
    return np.array([int(s[i:i + 2], 16) for i in (0, 2, 4)], dtype=np.float32) / 255.0


INK = hexc("#120f0d")
UMBER = hexc("#3a2a1e")
CRIMSON = hexc("#7a1a14")
EMBER = hexc("#e0782a")
GOLD = hexc("#d4a64a")
PARCH = hexc("#e8dcc0")

# Part ids used in the colour layer of a figure.
P_ARMOUR, P_TRIM, P_CLOTH, P_SKIN, P_METAL, P_GLOW, P_HAIR, P_DARK, P_PARCH, P_FIRE = range(1, 11)

FACTION_PARTS = {
    "sororitas": {P_ARMOUR: "#2c2c36", P_TRIM: "#c99a3e", P_CLOTH: "#8e1a18", P_SKIN: "#c9a48a", P_METAL: "#5a5550", P_GLOW: "#ffd27a", P_HAIR: "#e8e4dc", P_DARK: "#0b0a0a", P_PARCH: "#e6d7b0", P_FIRE: "#ff9a30"},
    "space_marines": {P_ARMOUR: "#2a52a0", P_TRIM: "#d0a24a", P_CLOTH: "#8a1c16", P_SKIN: "#b88a6e", P_METAL: "#55555a", P_GLOW: "#9fe0ff", P_HAIR: "#2a2420", P_DARK: "#0b0d14", P_PARCH: "#e6d7b0", P_FIRE: "#ff9a30"},
    "orks": {P_ARMOUR: "#6a5236", P_TRIM: "#d8b832", P_CLOTH: "#a02a1a", P_SKIN: "#5e9a2c", P_METAL: "#6d5a48", P_GLOW: "#ff4020", P_HAIR: "#222222", P_DARK: "#100c08", P_PARCH: "#c9b98a", P_FIRE: "#ff9a30"},
    "chaos": {P_ARMOUR: "#6a1a16", P_TRIM: "#b08a3e", P_CLOTH: "#7a1414", P_SKIN: "#c0a898", P_METAL: "#4d4642", P_GLOW: "#ff2a10", P_HAIR: "#111111", P_DARK: "#0a0707", P_PARCH: "#b8a888", P_FIRE: "#ff7020"},
    "zombie": {P_ARMOUR: "#5a5a48", P_TRIM: "#6a6050", P_CLOTH: "#4a3e32", P_SKIN: "#8a917a", P_METAL: "#4a4a44", P_GLOW: "#c8ff60", P_HAIR: "#222222", P_DARK: "#0e0e0b", P_PARCH: "#8a8070", P_FIRE: "#9fdc40"},
    "genestealer": {P_ARMOUR: "#3d3466", P_TRIM: "#6a3d78", P_CLOTH: "#2a2244", P_SKIN: "#7a5a9a", P_METAL: "#c8b8d8", P_GLOW: "#ffd040", P_HAIR: "#111111", P_DARK: "#0c0a14", P_PARCH: "#c0b0c0", P_FIRE: "#c080ff"},
    "necron": {P_ARMOUR: "#8a8e8c", P_TRIM: "#5c615e", P_CLOTH: "#1a1c1a", P_SKIN: "#9aa09c", P_METAL: "#6f7470", P_GLOW: "#40ff70", P_HAIR: "#111111", P_DARK: "#0a0c0a", P_PARCH: "#808a80", P_FIRE: "#40ff70"},
}

# Rim / fire light colour behind each faction's figures.
FACTION_RIM = {
    "sororitas": "#ff9a40", "space_marines": "#ff9a40", "orks": "#ffb040", "chaos": "#ff4a20",
    "zombie": "#a8d050", "genestealer": "#c070ff", "necron": "#50ff80",
}

# Backdrop tints (sky glow, smoke).
FACTION_SKY = {
    "sororitas": ("#2a0c08", "#c8501c"), "space_marines": ("#141826", "#b8601e"), "orks": ("#1e1608", "#c8781c"),
    "chaos": ("#1c0606", "#b82410"), "zombie": ("#101408", "#6a8a24"), "genestealer": ("#100a1c", "#6a3aa0"),
    "necron": ("#060e08", "#2a9a4a"), "neutral": ("#140e0a", "#a0501c"),
}

# --- noise --------------------------------------------------------------------


def periodic_noise(h, w, beta=2.0, rng=None):
    """Tileable fractal noise from filtered white noise in the FFT domain, 0..1."""
    rng = rng or np.random.default_rng(0)
    fy = np.fft.fftfreq(h)[:, None]
    fx = np.fft.rfftfreq(w)[None, :]
    f = np.sqrt(fx ** 2 + fy ** 2)
    f[0, 0] = 1
    spec = (rng.standard_normal((h, w // 2 + 1)) + 1j * rng.standard_normal((h, w // 2 + 1))) / f ** (beta / 2)
    spec[0, 0] = 0
    n = np.fft.irfft2(spec, s=(h, w))
    n -= n.min()
    return (n / (n.max() + 1e-9)).astype(np.float32)


def fbm(h, w, scale=4, octaves=5, rng=None):
    """Non-tiling fBm via bicubic-upscaled random grids, 0..1."""
    rng = rng or np.random.default_rng(0)
    total = np.zeros((h, w), np.float32)
    amp = 1.0
    norm = 0.0
    for o in range(octaves):
        gh = max(2, int(scale * 2 ** o * h / max(h, w)) + 2)
        gw = max(2, int(scale * 2 ** o * w / max(h, w)) + 2)
        g = Image.fromarray((rng.random((gh, gw)) * 255).astype(np.uint8))
        g = np.asarray(g.resize((w, h), Image.BICUBIC), np.float32) / 255.0
        total += amp * g
        norm += amp
        amp *= 0.5
    total /= norm
    total -= total.min()
    return total / (total.max() + 1e-9)


def warp(img, nx, ny, amount):
    h, w = img.shape[:2]
    yy, xx = np.mgrid[0:h, 0:w].astype(np.float32)
    coords = [yy + (ny - 0.5) * amount, xx + (nx - 0.5) * amount]
    if img.ndim == 2:
        return ndimage.map_coordinates(img, coords, order=1, mode="reflect")
    return np.stack([ndimage.map_coordinates(img[..., c], coords, order=1, mode="reflect") for c in range(img.shape[2])], -1)


# --- image helpers ------------------------------------------------------------


def to_img(rgb, alpha=None):
    rgb = np.clip(rgb, 0, 1)
    if alpha is None:
        return Image.fromarray((rgb * 255 + 0.5).astype(np.uint8), "RGB")
    a = np.clip(alpha, 0, 1)
    return Image.fromarray((np.dstack([rgb, a]) * 255 + 0.5).astype(np.uint8), "RGBA")


def grain(rgb, amount=0.035, rng=None):
    rng = rng or np.random.default_rng(1)
    n = rng.standard_normal(rgb.shape[:2]).astype(np.float32)[..., None]
    n = ndimage.gaussian_filter(n, (0.6, 0.6, 0))
    return rgb + n * amount + (rng.random(rgb.shape).astype(np.float32) - 0.5) / 255.0


def vignette(rgb, strength=0.6, power=2.2):
    h, w = rgb.shape[:2]
    yy, xx = np.mgrid[0:h, 0:w].astype(np.float32)
    d = np.sqrt(((xx - w / 2) / (w / 2)) ** 2 + ((yy - h / 2) / (h / 2)) ** 2) / math.sqrt(2)
    v = 1 - strength * np.clip(d, 0, 1) ** power
    return rgb * v[..., None]


def lerp(a, b, t):
    t = np.asarray(t, np.float32)
    if t.ndim and t.ndim < np.ndim(a) + 1 and np.ndim(a) == 1:
        t = t[..., None]
    return a + (b - a) * t


def ramp(t, stops):
    """Maps 0..1 to colours through a list of (pos, rgb) stops."""
    t = np.clip(t, 0, 1)
    out = np.zeros(t.shape + (3,), np.float32)
    for (p0, c0), (p1, c1) in zip(stops[:-1], stops[1:]):
        m = (t >= p0) & (t <= p1)
        f = ((t - p0) / max(p1 - p0, 1e-6))[m][:, None]
        out[m] = c0 + (c1 - c0) * f
    return out


def embers(rgb, count, rng, area=(0, 0, 1, 1), col=EMBER, size=(1.0, 3.0)):
    """Additive glowing specks and short streaks."""
    h, w = rgb.shape[:2]
    layer = Image.new("L", (w, h), 0)
    d = ImageDraw.Draw(layer)
    x0, y0, x1, y1 = area
    for _ in range(count):
        x = rng.uniform(x0, x1) * w
        y = rng.uniform(y0, y1) * h
        r = rng.uniform(*size)
        b = int(rng.uniform(120, 255))
        if rng.random() < 0.35:
            ang = rng.uniform(-2.0, -1.1)
            ln = rng.uniform(4, 14) * r
            d.line([(x, y), (x + math.cos(ang) * ln, y + math.sin(ang) * ln)], fill=b, width=max(1, int(r * 0.7)))
        else:
            d.ellipse([x - r, y - r, x + r, y + r], fill=b)
    a = np.asarray(layer.filter(ImageFilter.GaussianBlur(1.2)), np.float32) / 255.0
    glow = np.asarray(layer.filter(ImageFilter.GaussianBlur(5)), np.float32) / 255.0
    return rgb + (a[..., None] * 1.2 + glow[..., None] * 0.6) * col


# --- backdrops ----------------------------------------------------------------


def smoke_backdrop(w, h, faction, rng, horizon=0.72, skyline=None, fire=0.8):
    """Dark smoky sky lit by fire from below, optional skyline silhouette."""
    dark, glow = (hexc(c) for c in FACTION_SKY.get(faction, FACTION_SKY["neutral"]))
    n1 = fbm(h, w, 3, 6, rng)
    n2 = fbm(h, w, 6, 5, rng)
    n3 = fbm(h, w, 2, 3, rng)
    smoke = warp(n1, n2, n3, min(w, h) * 0.25)
    yy = np.linspace(0, 1, h, dtype=np.float32)[:, None]
    fire_light = np.clip((yy - 0.25) / 0.75, 0, 1) ** 1.6 * fire
    t = np.clip(smoke * 0.75 + fire_light * 0.7 - 0.15, 0, 1)
    rgb = ramp(t, [(0, INK), (0.35, dark), (0.7, glow * 0.75), (1.0, glow * 1.2 + 0.1)])
    # bright fire band near the horizon
    band = np.exp(-((yy - horizon) / 0.08) ** 2) * (0.4 + 0.6 * n2)
    rgb += band[..., None] * glow * 0.6
    if skyline is not None:
        sk = skyline(w, h, rng)
        rgb = rgb * (1 - sk[..., None] * 0.92) + sk[..., None] * dark * 0.25
    return rgb


def ruins_skyline(w, h, rng, base=0.78, spires=True):
    img = Image.new("L", (w, h), 0)
    d = ImageDraw.Draw(img)
    x = -20
    while x < w:
        bw = rng.uniform(0.03, 0.09) * w
        top = base * h - rng.uniform(0.02, 0.22) * h
        d.rectangle([x, top, x + bw, h], fill=255)
        if spires and rng.random() < 0.35:
            sx = x + bw / 2
            d.polygon([(sx - bw * 0.25, top), (sx, top - rng.uniform(0.08, 0.2) * h), (sx + bw * 0.25, top)], fill=255)
        if rng.random() < 0.5:  # broken top
            d.polygon([(x, top), (x + bw * 0.4, top + rng.uniform(0.01, 0.05) * h), (x + bw, top)], fill=0)
        x += bw * rng.uniform(0.55, 0.9)
    a = np.asarray(img.filter(ImageFilter.GaussianBlur(2)), np.float32) / 255.0
    return a * 0.85


# --- figure shading -----------------------------------------------------------


class Canvas:
    """Draws a figure as a mask, a part-colour layer, a shape-index layer (for the
    engraved outlines between overlapping shapes), detail lines and glow."""

    def __init__(self, w, h):
        self.w, self.h = w, h
        self.mask = Image.new("L", (w, h), 0)
        self.parts = Image.new("L", (w, h), 0)
        self.ids = Image.new("L", (w, h), 0)
        self.lines = Image.new("L", (w, h), 0)
        self.glow = Image.new("L", (w, h), 0)
        self.md = ImageDraw.Draw(self.mask)
        self.pd = ImageDraw.Draw(self.parts)
        self.idd = ImageDraw.Draw(self.ids)
        self.ld = ImageDraw.Draw(self.lines)
        self.gd = ImageDraw.Draw(self.glow)
        self.line_w = max(2, w // 260)
        self._n = 0

    def _next(self, outline):
        if not outline:
            return None
        self._n = self._n % 254 + 1
        return self._n

    def poly(self, pts, part, outline=True):
        pts = [tuple(map(float, p)) for p in pts]
        self.md.polygon(pts, fill=255)
        self.pd.polygon(pts, fill=part)
        i = self._next(outline)
        if i:
            self.idd.polygon(pts, fill=i)

    def ellipse(self, box, part, outline=True):
        box = [float(v) for v in box]
        self.md.ellipse(box, fill=255)
        self.pd.ellipse(box, fill=part)
        i = self._next(outline)
        if i:
            self.idd.ellipse(box, fill=i)

    def line(self, pts, part, width, outline=True, shape_id=None):
        pts = [tuple(map(float, p)) for p in pts]
        self.md.line(pts, fill=255, width=int(width), joint="curve")
        self.pd.line(pts, fill=part, width=int(width), joint="curve")
        i = shape_id if shape_id else self._next(outline)
        if i:
            self.idd.line(pts, fill=i, width=int(width), joint="curve")
        return i

    def round_cap(self, c, r, part, shape_id):
        box = [c[0] - r, c[1] - r, c[0] + r, c[1] + r]
        self.md.ellipse(box, fill=255)
        self.pd.ellipse(box, fill=part)
        if shape_id:
            self.idd.ellipse(box, fill=shape_id)

    def detail(self, pts, width=None):
        """Engraved interior line only (plate seams, folds)."""
        self.ld.line([tuple(map(float, p)) for p in pts], fill=255, width=width or self.line_w)

    def glow_dot(self, c, r):
        self.gd.ellipse([c[0] - r, c[1] - r, c[0] + r, c[1] + r], fill=255)


def shade_figure(cv, palette, rim_col, light=(-0.55, -0.65, 0.55), hatch=True, rng=None, depth=0.0, smoke_col=None, fill=0.0):
    """Returns (rgb, alpha) for a drawn Canvas."""
    rng = rng or np.random.default_rng(3)
    m = np.asarray(cv.mask, np.float32) / 255.0
    parts = np.asarray(cv.parts)
    lines = np.asarray(cv.lines, np.float32) / 255.0
    ids = np.asarray(cv.ids).astype(np.int16)
    edge = np.zeros(ids.shape, bool)
    edge[:, 1:] |= ids[:, 1:] != ids[:, :-1]
    edge[1:, :] |= ids[1:, :] != ids[:-1, :]
    mm = np.asarray(cv.mask) > 0
    edge[:, 1:] |= mm[:, 1:] != mm[:, :-1]
    edge[1:, :] |= mm[1:, :] != mm[:-1, :]
    edge = ndimage.binary_dilation(edge, iterations=max(1, cv.line_w // 2))
    lines = np.maximum(lines, edge.astype(np.float32) * (np.asarray(cv.mask) > 0))
    glow = np.asarray(cv.glow, np.float32) / 255.0
    h, w = m.shape
    s = max(w, h) / 1000.0

    # Height field from the mask: rounded forms. Part edges also dent the surface.
    height = ndimage.gaussian_filter(m, 14 * s) * 0.7 + ndimage.gaussian_filter(m, 5 * s) * 0.3
    height -= ndimage.gaussian_filter(lines, 2 * s) * 0.08
    gy, gx = np.gradient(height * 40 * s)
    nz = np.ones_like(gx)
    norm = np.sqrt(gx ** 2 + gy ** 2 + nz ** 2)
    nx, ny, nz = -gx / norm, -gy / norm, nz / norm
    L = np.array(light, np.float32)
    L /= np.linalg.norm(L)
    diff = np.clip(nx * L[0] + ny * L[1] + nz * L[2], 0, 1)
    # Specular glint for armour and metal.
    H = L + np.array([0, 0, 1], np.float32)
    H /= np.linalg.norm(H)
    spec = np.clip(nx * H[0] + ny * H[1] + nz * H[2], 0, 1) ** 24

    base = np.zeros((h, w, 3), np.float32)
    shiny = np.zeros((h, w), np.float32)
    for pid, col in palette.items():
        sel = parts == pid
        base[sel] = hexc(col)
        if pid in (P_ARMOUR, P_TRIM, P_METAL):
            shiny[sel] = 1.0 if pid != P_ARMOUR else 0.7
    # paint texture inside the figure
    tex = fbm(h, w, 18, 4, rng)
    base *= (0.85 + 0.3 * tex)[..., None]

    # Backlit by fire: forms stay dark, the key light only grazes the upper left.
    # `fill` lifts the shadows towards the part's own colour so bodies read at card size.
    shade = (0.10 + 0.62 * diff ** 2.2) * (1 - fill) + (0.62 + 0.7 * diff ** 1.4) * fill
    warm = np.array([1.0, 0.82, 0.62], np.float32)
    rgb = base * shade[..., None] * warm
    rgb += spec[..., None] * shiny[..., None] * np.array([1.0, 0.8, 0.5]) * 0.7

    # Hatching in the shadows: thresholded diagonal sine lines.
    if hatch:
        yy, xx = np.mgrid[0:h, 0:w].astype(np.float32)
        period = 7.0 * s * 4
        hl = (np.sin((xx + yy) * 2 * np.pi / period) > 0.55).astype(np.float32)
        hl2 = (np.sin((xx - yy) * 2 * np.pi / period) > 0.65).astype(np.float32)
        dark = np.clip((0.45 - diff) / 0.45, 0, 1)
        hatching = hl * (dark > 0.2) + hl2 * (dark > 0.6)
        rgb *= (1 - 0.35 * np.clip(hatching, 0, 1) * m)[..., None]

    # Rim light: where the mask ends towards the upper right (fire behind).
    off = int(9 * s)
    shifted = ndimage.shift(m, (off * 0.5, -off), order=0, mode="constant")
    rim = np.clip(m - shifted, 0, 1)
    rim2 = np.clip(m - ndimage.shift(m, (0, off * 0.8), order=0, mode="constant"), 0, 1)  # thin rim on the left too
    rim = ndimage.gaussian_filter(rim, 3.0 * s) + 0.35 * ndimage.gaussian_filter(rim2, 2.0 * s)
    rgb += rim[..., None] * hexc(rim_col) * 2.2

    # Engraved outlines.
    lines_s = ndimage.gaussian_filter(lines, 0.8 * s)
    rgb *= (1 - 0.85 * lines_s)[..., None]

    # Glowing eyes, lenses, weapons.
    gl = ndimage.gaussian_filter(glow, 2 * s)
    halo = ndimage.gaussian_filter(glow, 10 * s)
    gcol = hexc(palette[P_GLOW])
    rgb = rgb * (1 - gl[..., None]) + gl[..., None] * (gcol * 0.6 + 0.4)
    rgb += halo[..., None] * gcol * 1.2

    # Depth: farther figures sink into the smoke.
    if depth > 0:
        sc = smoke_col if smoke_col is not None else UMBER
        rgb = rgb * (1 - depth) + sc * depth * 0.8

    alpha = np.clip(m + halo * 0.8, 0, 1)
    return rgb, alpha


def composite(dst, rgb, alpha, dissolve=None):
    a = alpha if dissolve is None else alpha * dissolve
    return dst * (1 - a[..., None]) + rgb * a[..., None]


def bottom_dissolve(h, w, start, rng, strength=1.0):
    """1 at the top, eaten away by noise towards the bottom edge."""
    yy = np.linspace(0, 1, h, dtype=np.float32)[:, None]
    n = fbm(h, w, 8, 4, rng)
    t = np.clip((yy - start) / max(1 - start, 1e-3), 0, 1)
    return np.clip(1 - t * strength * (0.6 + n * 0.9), 0, 1)


def downsample(img, size):
    return img.resize(size, Image.LANCZOS)
