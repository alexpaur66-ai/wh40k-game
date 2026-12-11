#!/usr/bin/env python3
"""The UI forge: draws the interface as lit, engraved metal (decision 0017).

Every frame, button, bar, slot, ornament and interface icon in assets/ui/ is made here,
so the interface matches the painted art: blackened iron, engraved gold and ember
light, lit from the top left like the paintings (docs/ui-design.md).

Each piece is drawn as flat shapes, turned into a height field, lit (warm key light
from the top left, ember glow bouncing up from below), shaded by material and saved at
twice the game's layout size, so it stays sharp on large screens. The game draws them
at half size (scripts/ui/forged_box.gd, UIKit.piece).

This file is the toolkit; tools/ui/make_ui.py draws the pieces with it. Seeded and
deterministic. Run from the repo root:
    python3 tools/ui/make_ui.py                    every piece into assets/ui/
    python3 tools/ui/make_ui.py frames buttons     only these groups
    python3 tools/ui/make_ui.py --sheet /tmp/ui.png   also a contact sheet of every piece
then `godot --headless --path . --import`. assets/ui/slices.json lists each piece's
9-slice margins (in layout pixels); the game reads the same as scripts/ui/ui_slices.gd.
"""
import math
import os
import sys

import numpy as np
from PIL import Image, ImageDraw
from scipy import ndimage

sys.path.insert(0, os.path.dirname(__file__))

SS = 2          # working pixels per saved pixel
SCALE = 2       # saved pixels per layout pixel
DEFAULT_OUT = "assets/ui"
OUT = DEFAULT_OUT
SLICES = {}     # piece name -> {"margin": [l, t, r, b], "expand": [l, t, r, b], "content": [l, t, r, b]} in layout px


# --- colour and light ------------------------------------------------------------


def hexc(s):
    s = s.lstrip("#")
    return np.array([int(s[i:i + 2], 16) for i in (0, 2, 4)], np.float32) / 255.0


def unit(v):
    v = np.asarray(v, np.float32)
    return v / np.linalg.norm(v)


KEY = unit([-0.55, -0.72, 0.62])      # warm key light from the top left (x right, y down, z out)
BOUNCE = unit([0.3, 0.85, 0.42])      # ember glow from below
HALF = unit(KEY + np.array([0, 0, 1], np.float32))


def ramp(t, stops):
    t = np.clip(t, 0.0, 1.0)
    pos = np.array([p for p, _ in stops], np.float32)
    cols = np.stack([hexc(c) for _, c in stops])
    return np.stack([np.interp(t, pos, cols[:, k]) for k in range(3)], -1).astype(np.float32)


# ramp: colour by how much a surface turns to the key light (0 away, 0.56 flat, 1 into it)
MATERIALS = {
    "gold": dict(ramp=[(0.0, "#140b02"), (0.2, "#3e2709"), (0.42, "#8a5f1e"), (0.56, "#b88a3a"), (0.7, "#d9b05a"),
                       (0.84, "#f2d184"), (0.94, "#fff0c2"), (1.0, "#fffbe8")],
                 spec=0.85, shin=26, spec_col="#fff2cc", bounce=0.9, bounce_col="#ff7a1e", mottle=0.16, grain=0.018),
    "bronze": dict(ramp=[(0.0, "#0c0805"), (0.25, "#2a1d10"), (0.5, "#5a4226"), (0.62, "#74573a"), (0.8, "#a68456"),
                         (1.0, "#e0c48e")],
                   spec=0.45, shin=18, spec_col="#f0d8a8", bounce=0.6, bounce_col="#ff7a1e", mottle=0.2, grain=0.02),
    "iron": dict(ramp=[(0.0, "#020101"), (0.3, "#090706"), (0.5, "#13100d"), (0.6, "#1b1713"), (0.74, "#2b241d"),
                       (0.88, "#4a3f33"), (1.0, "#857563")],
                 spec=0.3, shin=14, spec_col="#d8c4a4", bounce=0.45, bounce_col="#ff6a18", mottle=0.2, grain=0.012),
    "well": dict(ramp=[(0.0, "#010101"), (0.4, "#060505"), (0.56, "#0c0a08"), (0.75, "#18140f"), (1.0, "#3a3127")],
                 spec=0.1, shin=10, spec_col="#c8b090", bounce=0.2, bounce_col="#ff6a18", mottle=0.25, grain=0.025),
    "lacquer": dict(ramp=[(0.0, "#040101"), (0.35, "#140303"), (0.5, "#260606"), (0.56, "#320808"), (0.72, "#5a0e0c"),
                          (0.88, "#a02a1a"), (1.0, "#ffb08a")],
                    spec=0.9, shin=34, spec_col="#ffd8c0", bounce=0.7, bounce_col="#ff6a10", mottle=0.12, grain=0.008),
    "velvet": dict(ramp=[(0.0, "#050404"), (0.5, "#0f0c0a"), (0.56, "#13100d"), (0.8, "#1c1814"), (1.0, "#2a241e")],
                   spec=0.0, shin=4, spec_col="#000000", bounce=0.1, bounce_col="#ff6a18", mottle=0.3, grain=0.03),
    "steel": dict(ramp=[(0.0, "#020306"), (0.3, "#0c1220"), (0.5, "#223252"), (0.62, "#33507a"), (0.8, "#6a8cb8"),
                        (1.0, "#dfe9ff")],
                  spec=0.9, shin=30, spec_col="#e8f0ff", bounce=0.5, bounce_col="#ff7a1e", mottle=0.15, grain=0.02),
    "ruby": dict(ramp=[(0.0, "#100101"), (0.35, "#3a0505"), (0.56, "#7a0d0b"), (0.75, "#b51d16"), (0.9, "#ff5a3a"),
                       (1.0, "#ffd0b0")],
                 spec=1.2, shin=60, spec_col="#fff4e8", bounce=0.6, bounce_col="#ff9a30", mottle=0.05, grain=0.0),
    "sapphire": dict(ramp=[(0.0, "#010210"), (0.35, "#06123a"), (0.56, "#11307a"), (0.75, "#2a5ac0"), (0.9, "#7ab0ff"),
                           (1.0, "#e8f2ff")],
                     spec=1.2, shin=60, spec_col="#ffffff", bounce=0.4, bounce_col="#ff9a30", mottle=0.05, grain=0.0),
    "emerald": dict(ramp=[(0.0, "#010801"), (0.35, "#08260a"), (0.56, "#1c5a1a"), (0.75, "#3e8f2c"), (0.9, "#a8e070"),
                          (1.0, "#f0ffe0")],
                    spec=1.2, shin=60, spec_col="#ffffff", bounce=0.4, bounce_col="#ff9a30", mottle=0.05, grain=0.0),
    "garnet": dict(ramp=[(0.0, "#0a0102"), (0.35, "#2a050a"), (0.56, "#5a0f1a"), (0.75, "#8c1f2c"), (0.9, "#e0506a"),
                         (1.0, "#ffd8e0")],
                   spec=1.2, shin=60, spec_col="#fff0f0", bounce=0.5, bounce_col="#ff9a30", mottle=0.05, grain=0.0),
    "amber": dict(ramp=[(0.0, "#120500"), (0.35, "#4a1800"), (0.56, "#a04000"), (0.75, "#e87a10"), (0.9, "#ffc860"),
                        (1.0, "#fff4d0")],
                  spec=1.1, shin=50, spec_col="#fffbe8", bounce=0.6, bounce_col="#ffb040", mottle=0.05, grain=0.0),
    "parchment": dict(ramp=[(0.0, "#3a2614"), (0.4, "#a07c4e"), (0.56, "#d4bd8e"), (0.75, "#e6d4a8"), (1.0, "#f6ecd0")],
                      spec=0.05, shin=6, spec_col="#ffffff", bounce=0.1, bounce_col="#ff8a30", mottle=0.16, grain=0.03),
    "wax": dict(ramp=[(0.0, "#120101"), (0.35, "#3e0606"), (0.56, "#6e0d0c"), (0.75, "#9a1a16"), (0.9, "#d85040"),
                      (1.0, "#ffc0a8")],
                spec=0.9, shin=40, spec_col="#ffe8e0", bounce=0.4, bounce_col="#ff8a30", mottle=0.12, grain=0.01),
    "bone": dict(ramp=[(0.0, "#100c08"), (0.3, "#3a3024"), (0.5, "#7c6c54"), (0.62, "#a8977a"), (0.8, "#d4c6a6"),
                       (1.0, "#fbf4e2")],
                 spec=0.35, shin=16, spec_col="#fff8ea", bounce=0.5, bounce_col="#ff8a30", mottle=0.2, grain=0.02),
    # yellowed tooth and tusk (the Orks' teef)
    "ivory": dict(ramp=[(0.0, "#140c04"), (0.3, "#4a3618"), (0.5, "#8e7444"), (0.62, "#b89c62"), (0.8, "#e0cc94"),
                        (1.0, "#fff6d8")],
                  spec=0.4, shin=18, spec_col="#fff8e0", bounce=0.5, bounce_col="#ff8a30", mottle=0.25, grain=0.025),
    # near-white enamel, made to be tinted in the game (bar fills): white times the tint is the tint
    "pearl": dict(ramp=[(0.0, "#3a3836"), (0.3, "#8e8a84"), (0.5, "#cfcac2"), (0.62, "#e4e0d8"), (0.8, "#f4f1ec"),
                        (1.0, "#ffffff")],
                  spec=0.5, shin=22, spec_col="#ffffff", bounce=0.15, bounce_col="#ffd0a0", mottle=0.06, grain=0.01),
}


# --- noise --------------------------------------------------------------------


def periodic_noise(h, w, beta=2.0, seed=0):
    """Tileable fractal noise (period h x w), 0..1."""
    rng = np.random.default_rng(seed)
    fy = np.fft.fftfreq(h)[:, None]
    fx = np.fft.rfftfreq(w)[None, :]
    f = np.sqrt(fx ** 2 + fy ** 2)
    f[0, 0] = 1
    spec = (rng.standard_normal((h, w // 2 + 1)) + 1j * rng.standard_normal((h, w // 2 + 1))) / f ** (beta / 2)
    spec[0, 0] = 0
    n = np.fft.irfft2(spec, s=(h, w))
    n -= n.min()
    return (n / (n.max() + 1e-9)).astype(np.float32)


# --- the piece: shapes, height, materials, light --------------------------------


class Piece:
    """One interface picture. Coordinates are in saved pixels (2x layout); drawing
    happens at SS times that and is shrunk at the end."""

    def __init__(self, w, h, seed=1, period=None, origin=(0, 0)):
        self.w, self.h = int(w), int(h)
        self.W, self.H = self.w * SS, self.h * SS
        self.hf = np.zeros((self.H, self.W), np.float32)
        self.layers = []
        self.dirt = np.zeros((self.H, self.W), np.float32)
        self.glow = np.zeros((self.H, self.W, 3), np.float32)
        self.flat = []          # (rgb array, mask) painted after lighting (glows, ink)
        self.seed = seed
        self.rng = np.random.default_rng(seed)
        # noise that repeats with the 9-slice middle (period, in saved px), so tiled edges join
        self.period = period
        self.origin = origin

    # masks: float coverage at working size, drawn 2x finer and averaged

    def _canvas(self):
        img = Image.new("L", (self.W * 2, self.H * 2), 0)
        return img, ImageDraw.Draw(img), SS * 2

    @staticmethod
    def _done(img):
        small = img.resize((img.width // 2, img.height // 2), Image.BOX)
        return np.asarray(small, np.float32) / 255.0

    def rect(self, x0, y0, x1, y1, r=0):
        img, d, k = self._canvas()
        if r > 0:
            d.rounded_rectangle([x0 * k, y0 * k, x1 * k - 1, y1 * k - 1], radius=r * k, fill=255)
        else:
            d.rectangle([x0 * k, y0 * k, x1 * k - 1, y1 * k - 1], fill=255)
        return self._done(img)

    def poly(self, pts):
        img, d, k = self._canvas()
        d.polygon([(x * k, y * k) for x, y in pts], fill=255)
        return self._done(img)

    def polys(self, many):
        img, d, k = self._canvas()
        for pts in many:
            d.polygon([(x * k, y * k) for x, y in pts], fill=255)
        return self._done(img)

    def ellipse(self, cx, cy, rx, ry=None):
        ry = rx if ry is None else ry
        img, d, k = self._canvas()
        d.ellipse([(cx - rx) * k, (cy - ry) * k, (cx + rx) * k, (cy + ry) * k], fill=255)
        return self._done(img)

    def ellipses(self, many):
        img, d, k = self._canvas()
        for cx, cy, rx, ry in many:
            d.ellipse([(cx - rx) * k, (cy - ry) * k, (cx + rx) * k, (cy + ry) * k], fill=255)
        return self._done(img)

    def line(self, pts, width, closed=False):
        img, d, k = self._canvas()
        p = [(x * k, y * k) for x, y in pts]
        if closed:
            p = p + [p[0]]
        d.line(p, fill=255, width=max(1, int(round(width * k))), joint="curve")
        r = width * k / 2
        for x, y in (p if not closed else p[:-1]):
            d.ellipse([x - r, y - r, x + r, y + r], fill=255)
        return self._done(img)

    def lines(self, many, width):
        img, d, k = self._canvas()
        for pts in many:
            p = [(x * k, y * k) for x, y in pts]
            d.line(p, fill=255, width=max(1, int(round(width * k))), joint="curve")
            r = width * k / 2
            for x, y in (p[0], p[-1]):
                d.ellipse([x - r, y - r, x + r, y + r], fill=255)
        return self._done(img)

    def ring(self, cx, cy, r_out, r_in):
        return np.clip(self.ellipse(cx, cy, r_out) - self.ellipse(cx, cy, r_in), 0, 1)

    def frame(self, x0, y0, x1, y1, width, r=0):
        """A rectangular band `width` wide just inside the box."""
        inner_r = max(0, r - width)
        return np.clip(self.rect(x0, y0, x1, y1, r) - self.rect(x0 + width, y0 + width, x1 - width, y1 - width, inner_r), 0, 1)

    # height

    def dist(self, mask):
        """Distance from each covered pixel to the uncovered, in saved pixels."""
        return ndimage.distance_transform_edt(mask > 0.5).astype(np.float32) / SS

    def bevel(self, mask, width, height, profile="round", dist=None):
        d = self.dist(mask) if dist is None else dist
        t = np.clip(d / max(width, 1e-3), 0, 1)
        if profile == "round":
            p = np.sqrt(1 - (1 - t) ** 2)
        elif profile == "cove":
            p = 1 - np.sqrt(np.clip(1 - t ** 2, 0, 1))
        elif profile == "smooth":
            p = t * t * (3 - 2 * t)
        else:
            p = t
        return p * height * SS * (mask > 0.02)

    def dome(self, mask, height):
        d = self.dist(mask)
        m = d.max() if d.max() > 0 else 1
        return np.sqrt(np.clip(1 - (1 - d / m) ** 2, 0, 1)) * height * SS

    def add(self, mat, mask, height=None, raise_by=0.0):
        """Lays a material over the piece. `height` (working-pixel field) is added to the
        surface where the mask covers; `raise_by` lifts the whole layer (saved px)."""
        h = np.zeros_like(self.hf) if height is None else height
        self.hf += (h + raise_by * SS) * mask
        self.layers.append((mat, mask))

    def lift(self, mask, height):
        self.hf += height * mask

    def engrave(self, mask, depth=1.2, width=1.5, dirt=0.75):
        """A cut groove: lowers the surface and fills it with old black wash."""
        self.hf -= self.bevel(mask, width / 2, depth, "linear") + depth * SS * 0.35 * mask
        self.dirt = np.maximum(self.dirt, mask * dirt)

    def hammer(self, mask, amount=0.6, scale=0.08, seed=None):
        """Hammered metal: small dents."""
        n = self.noise(beta=2.6, seed=self.seed * 7 + (seed or 3))
        self.hf += (n - 0.5) * amount * SS * mask

    def scratches(self, mask, count=40, length=(6, 30), depth=0.25):
        img, d, k = self._canvas()
        for _ in range(count):
            x, y = self.rng.uniform(0, self.w), self.rng.uniform(0, self.h)
            a = self.rng.uniform(-0.6, 0.6) + (0 if self.rng.random() < 0.7 else math.pi / 2)
            L = self.rng.uniform(*length)
            d.line([(x * k, y * k), ((x + math.cos(a) * L) * k, (y + math.sin(a) * L) * k)], fill=255, width=1)
        m = self._done(img) * mask
        self.hf -= m * depth * SS
        self.dirt = np.maximum(self.dirt, m * 0.25)

    def paint(self, rgb, mask):
        """Flat colour over the lit result (ink, enamel shadows, glow cores)."""
        self.flat.append((np.broadcast_to(np.asarray(rgb, np.float32), (self.H, self.W, 3)), mask))

    def add_glow(self, mask, colour, radius=6, strength=1.0):
        g = ndimage.gaussian_filter(mask, radius * SS) if radius > 0 else mask
        self.glow += g[..., None] * hexc(colour) * strength

    def noise(self, beta=2.0, seed=0):
        if self.period is None:
            return periodic_noise(self.H, self.W, beta, seed)
        pw = self.period[0] * SS
        ph = self.period[1] * SS
        n = periodic_noise(ph, pw, beta, seed)
        ox, oy = self.origin[0] * SS, self.origin[1] * SS
        reps_y = self.H // ph + 2
        reps_x = self.W // pw + 2
        big = np.tile(n, (reps_y, reps_x))
        sy = (-oy) % ph
        sx = (-ox) % pw
        return big[sy:sy + self.H, sx:sx + self.W]

    # light

    def render(self, shadow=(1.5, 2.5, 3.0, 0.6), relief=1.0, glow_under=None):
        hf = self.hf * relief
        gy, gx = np.gradient(hf)
        n = np.dstack([-gx, -gy, np.ones_like(hf)])
        n /= np.linalg.norm(n, axis=2, keepdims=True)
        ndl = n @ KEY
        nh = np.clip(n @ HALF, 0, 1)
        nb = np.clip(n @ BOUNCE - 0.35, 0, 1) / 0.65
        cav = np.clip((ndimage.gaussian_filter(hf, 2.5 * SS) - hf) / (2.2 * SS), 0, 1)
        mott = self.noise(beta=2.2, seed=self.seed * 13 + 1)
        fine = self.noise(beta=0.6, seed=self.seed * 17 + 2)
        rgb = np.zeros((self.H, self.W, 3), np.float32)
        alpha = np.zeros((self.H, self.W), np.float32)
        for mat, mask in self.layers:
            m = MATERIALS[mat]
            t = 0.56 + 0.95 * (ndl - KEY[2]) + (mott - 0.5) * m["mottle"]
            col = ramp(t, m["ramp"])
            col = col + (fine[..., None] - 0.5) * m["grain"] * 2
            col = col + (nh ** m["shin"] * m["spec"])[..., None] * hexc(m["spec_col"])
            col = col + (nb ** 2 * m["bounce"] * 0.5)[..., None] * hexc(m["bounce_col"])
            col = col * (1 - 0.6 * cav)[..., None]
            mk = mask[..., None]
            rgb = rgb * (1 - mk) + col * mk
            alpha = alpha * (1 - mask) + mask
        rgb = rgb * (1 - self.dirt[..., None] * 0.85)
        for col, mask in self.flat:
            mk = mask[..., None]
            rgb = rgb * (1 - mk) + col * mk
            alpha = np.maximum(alpha, mask)
        rgb = rgb + self.glow
        ga = np.clip(self.glow.max(axis=2), 0, 1)
        if glow_under is not None:
            # light that spills outside the piece (ember halo), kept as its own alpha
            colour, radius, strength = glow_under
            halo = ndimage.gaussian_filter(alpha, radius * SS) * strength
            hc = hexc(colour)
            out_a = alpha + halo * (1 - alpha)
            rgb = (rgb * alpha[..., None] + hc * (halo * (1 - alpha))[..., None]) / np.maximum(out_a, 1e-6)[..., None]
            alpha = out_a
        alpha = np.maximum(alpha, ga * 0)  # glow never adds coverage by itself
        if shadow:
            dx, dy, blur, strength = shadow
            sh = ndimage.shift(alpha, (dy * SS, dx * SS), order=1, mode="constant")
            sh = ndimage.gaussian_filter(sh, blur * SS) * strength
            out_a = alpha + sh * (1 - alpha)
            rgb = rgb * (alpha / np.maximum(out_a, 1e-6))[..., None]
            alpha = out_a
        return to_image(rgb, alpha, self.w, self.h)


def to_image(rgb, alpha, w, h):
    rgb = np.clip(rgb, 0, 1)
    a = np.clip(alpha, 0, 1)
    pre = np.dstack([rgb * a[..., None], a])
    img = Image.fromarray((pre * 255 + 0.5).astype(np.uint8), "RGBa")
    img = img.resize((w, h), Image.LANCZOS)
    return img.convert("RGBA")


def save(img, name, margin=None, expand=None, content=None):
    """Saves assets/ui/<name>.png. Margins are in layout pixels (half the saved size)."""
    path = os.path.join(OUT, name + ".png")
    os.makedirs(os.path.dirname(path), exist_ok=True)
    img.save(path, optimize=True)
    if margin is not None:
        SLICES[name] = {"margin": list(margin), "expand": list(expand or [0, 0, 0, 0]),
                        "content": list(content or margin)}
    MADE.append(name)
    return img


MADE = []
