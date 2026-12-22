"""Glyphs for the UI forge: silhouettes drawn by the artists of game-icons.net.

tools/ui/glyphs.json holds the outlines the forge uses (SVG path data in a 512 box, with
each one's artist; CC BY 3.0, see docs/credits-icons.md). This module turns an outline
into a coverage mask the forge can raise, engrave or cast: the interface's icons, the
skulls and wings on its frames and the mouse cursors all start here.

    mask(name, size)           the glyph as a float array, `size` pixels square
    Piece.glyph(...)           (forge.py) the same, placed on a piece

tools/ui/pick_glyphs.py copies outlines from the full set into glyphs.json.
"""
import json
import math
import os

import numpy as np
from PIL import Image, ImageDraw

BOX = 512.0
_PATH = os.path.join(os.path.dirname(__file__), "glyphs.json")
_SET = None
_POLYS = {}


def load(path=None):
    """The outlines by name: {"d": path data, "by": artist}."""
    global _SET
    if _SET is None or path is not None:
        with open(path or _PATH) as f:
            _SET = json.load(f)["glyphs"]
    return _SET


def has(name):
    return name in load()


# --- SVG path data -> polygons ---------------------------------------------------------


def _numbers(d):
    """Splits path data into commands and numbers. Arc flags may be written without a
    separator ("a4 4 0 014 4"), so they are read one character at a time."""
    out = []
    i, n = 0, len(d)
    cmd = ""
    arg = 0
    while i < n:
        c = d[i]
        if c in " ,\t\r\n":
            i += 1
            continue
        if c.isalpha() and c not in "eE":
            cmd = c
            arg = 0
            out.append(c)
            i += 1
            continue
        if cmd in "Aa" and arg % 7 in (3, 4):
            out.append(float(c))
            arg += 1
            i += 1
            continue
        j = i
        if d[j] in "+-":
            j += 1
        dot = False
        while j < n and (d[j].isdigit() or (d[j] == "." and not dot)):
            dot = dot or d[j] == "."
            j += 1
        if j < n and d[j] in "eE":
            j += 1
            if j < n and d[j] in "+-":
                j += 1
            while j < n and d[j].isdigit():
                j += 1
        out.append(float(d[i:j]))
        arg += 1
        i = j
    return out


def _arc(x0, y0, rx, ry, phi, large, sweep, x1, y1, step=8.0):
    """An SVG elliptical arc as points (end point included, start not)."""
    if rx == 0 or ry == 0 or (x0 == x1 and y0 == y1):
        return [(x1, y1)]
    rx, ry = abs(rx), abs(ry)
    cp, sp = math.cos(math.radians(phi)), math.sin(math.radians(phi))
    dx, dy = (x0 - x1) / 2, (y0 - y1) / 2
    xp, yp = cp * dx + sp * dy, -sp * dx + cp * dy
    lam = xp * xp / (rx * rx) + yp * yp / (ry * ry)
    if lam > 1:
        rx *= math.sqrt(lam)
        ry *= math.sqrt(lam)
    num = rx * rx * ry * ry - rx * rx * yp * yp - ry * ry * xp * xp
    den = rx * rx * yp * yp + ry * ry * xp * xp
    k = math.sqrt(max(0.0, num / den)) if den else 0.0
    if large == sweep:
        k = -k
    cxp, cyp = k * rx * yp / ry, -k * ry * xp / rx
    cx = cp * cxp - sp * cyp + (x0 + x1) / 2
    cy = sp * cxp + cp * cyp + (y0 + y1) / 2
    a0 = math.atan2((yp - cyp) / ry, (xp - cxp) / rx)
    a1 = math.atan2((-yp - cyp) / ry, (-xp - cxp) / rx)
    da = a1 - a0
    if sweep and da < 0:
        da += math.tau
    elif not sweep and da > 0:
        da -= math.tau
    steps = max(2, int(abs(da) * max(rx, ry) / step) + 1)
    pts = []
    for s in range(1, steps + 1):
        a = a0 + da * s / steps
        ex, ey = rx * math.cos(a), ry * math.sin(a)
        pts.append((cx + cp * ex - sp * ey, cy + sp * ex + cp * ey))
    pts[-1] = (x1, y1)
    return pts


def _cubic(p0, p1, p2, p3, n=14):
    out = []
    for i in range(1, n + 1):
        t = i / n
        a, b, c, d = (1 - t) ** 3, 3 * (1 - t) ** 2 * t, 3 * (1 - t) * t * t, t ** 3
        out.append((a * p0[0] + b * p1[0] + c * p2[0] + d * p3[0], a * p0[1] + b * p1[1] + c * p2[1] + d * p3[1]))
    return out


def _quad(p0, p1, p2, n=10):
    out = []
    for i in range(1, n + 1):
        t = i / n
        a, b, c = (1 - t) ** 2, 2 * (1 - t) * t, t * t
        out.append((a * p0[0] + b * p1[0] + c * p2[0], a * p0[1] + b * p1[1] + c * p2[1]))
    return out


ARGS = {"M": 2, "L": 2, "H": 1, "V": 1, "C": 6, "S": 4, "Q": 4, "T": 2, "A": 7, "Z": 0}


def polygons(d):
    """Path data as a list of closed polygons (lists of points in the 512 box)."""
    toks = _numbers(d)
    polys = []
    cur = []
    x = y = sx = sy = 0.0
    last_c = None      # the last cubic's second control point, for S
    last_q = None      # the last quadratic's control point, for T
    i = 0
    cmd = ""
    while i < len(toks):
        if isinstance(toks[i], str):
            cmd = toks[i]
            i += 1
            if cmd in "Zz":
                if len(cur) > 2:
                    polys.append(cur)
                cur = []
                x, y = sx, sy
                last_c = last_q = None
                continue
        up = cmd.upper()
        k = ARGS[up]
        a = toks[i:i + k]
        i += k
        rel = cmd.islower()
        if up == "M":
            if len(cur) > 2:
                polys.append(cur)
            x, y = (x + a[0], y + a[1]) if rel else (a[0], a[1])
            sx, sy = x, y
            cur = [(x, y)]
            cmd = "l" if rel else "L"      # further pairs are line-tos
            last_c = last_q = None
            continue
        if not cur:
            cur = [(x, y)]
        if up == "L":
            x, y = (x + a[0], y + a[1]) if rel else (a[0], a[1])
            cur.append((x, y))
        elif up == "H":
            x = x + a[0] if rel else a[0]
            cur.append((x, y))
        elif up == "V":
            y = y + a[0] if rel else a[0]
            cur.append((x, y))
        elif up in "CS":
            if up == "C":
                c1 = (a[0] + x, a[1] + y) if rel else (a[0], a[1])
                rest = a[2:]
            else:
                c1 = (2 * x - last_c[0], 2 * y - last_c[1]) if last_c else (x, y)
                rest = a
            c2 = (rest[0] + x, rest[1] + y) if rel else (rest[0], rest[1])
            end = (rest[2] + x, rest[3] + y) if rel else (rest[2], rest[3])
            cur += _cubic((x, y), c1, c2, end)
            x, y = end
            last_c = c2
            last_q = None
            continue
        elif up in "QT":
            if up == "Q":
                c1 = (a[0] + x, a[1] + y) if rel else (a[0], a[1])
                rest = a[2:]
            else:
                c1 = (2 * x - last_q[0], 2 * y - last_q[1]) if last_q else (x, y)
                rest = a
            end = (rest[0] + x, rest[1] + y) if rel else (rest[0], rest[1])
            cur += _quad((x, y), c1, end)
            x, y = end
            last_q = c1
            last_c = None
            continue
        elif up == "A":
            end = (a[5] + x, a[6] + y) if rel else (a[5], a[6])
            cur += _arc(x, y, a[0], a[1], a[2], int(a[3]), int(a[4]), end[0], end[1])
            x, y = end
        last_c = last_q = None
    if len(cur) > 2:
        polys.append(cur)
    return polys


def outline(name):
    """A glyph's polygons in the 512 box."""
    if name not in _POLYS:
        g = load()[name]
        _POLYS[name] = polygons(g["d"])
    return _POLYS[name]


# --- polygons -> coverage ---------------------------------------------------------------


def _area(p):
    s = 0.0
    for (x0, y0), (x1, y1) in zip(p, p[1:] + p[:1]):
        s += x0 * y1 - x1 * y0
    return s


def raster(polys, w, h, transform, fine=3):
    """Fills polygons by the non-zero rule into a float mask w x h. `transform(x, y)` maps
    a point of the 512 box to the mask's pixels."""
    W, H = int(w) * fine, int(h) * fine
    wind = np.zeros((H, W), np.int16)
    for p in polys:
        pts = [transform(x, y) for x, y in p]
        xs = [q[0] for q in pts]
        ys = [q[1] for q in pts]
        x0, x1 = max(0, int(min(xs) * fine) - 1), min(W, int(max(xs) * fine) + 2)
        y0, y1 = max(0, int(min(ys) * fine) - 1), min(H, int(max(ys) * fine) + 2)
        if x1 <= x0 or y1 <= y0:
            continue
        img = Image.new("L", (x1 - x0, y1 - y0), 0)
        ImageDraw.Draw(img).polygon([(qx * fine - x0, qy * fine - y0) for qx, qy in pts], fill=1)
        sign = 1 if _area(pts) > 0 else -1
        wind[y0:y1, x0:x1] += np.asarray(img, np.int16) * sign
    cov = (wind != 0).astype(np.float32)
    return cov.reshape(int(h), fine, int(w), fine).mean(axis=(1, 3))


def mask(name, size, pad=0.0, fine=3):
    """The glyph alone, `size` pixels square, with `pad` (0..0.5) of the square left empty
    around it."""
    k = size * (1 - 2 * pad) / BOX
    off = size * pad
    return raster(outline(name), size, size, lambda x, y: (off + x * k, off + y * k), fine)


def place(name, w, h, cx, cy, size, rot=0.0, flip=False, fine=2):
    """The glyph drawn `size` pixels square around (cx, cy) on a canvas w x h, turned by
    `rot` radians and mirrored left to right with `flip`."""
    k = size / BOX
    c, s = math.cos(rot), math.sin(rot)

    def tf(x, y):
        u, v = (x - BOX / 2) * k, (y - BOX / 2) * k
        if flip:
            u = -u
        return (cx + u * c - v * s, cy + u * s + v * c)

    return raster(outline(name), w, h, tf, fine)
