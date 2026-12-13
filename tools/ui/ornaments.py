"""Ornaments for the UI forge: rivets, gems, skulls, laurels and the faction signs.

Each function lays its shapes onto a forge Piece at a centre and size given in saved
pixels. Shapes are built from simple polygons and ellipses; the forge's light does the
rest (see forge.py).
"""
import math

import numpy as np

from forge import SS


def _rot(pts, ang, cx=0.0, cy=0.0):
    c, s = math.cos(ang), math.sin(ang)
    return [(cx + x * c - y * s, cy + x * s + y * c) for x, y in pts]


def bezier(p0, p1, p2, p3, n=16):
    out = []
    for i in range(n + 1):
        t = i / n
        a = (1 - t) ** 3
        b = 3 * (1 - t) ** 2 * t
        c = 3 * (1 - t) * t ** 2
        d = t ** 3
        out.append((a * p0[0] + b * p1[0] + c * p2[0] + d * p3[0], a * p0[1] + b * p1[1] + c * p2[1] + d * p3[1]))
    return out


def rivet(p, cx, cy, r, mat="gold", height=None):
    m = p.ellipse(cx, cy, r)
    p.add(mat, m, p.dome(m, height if height is not None else r * 0.7))
    return m


def rivets(p, centres, r, mat="gold"):
    m = p.ellipses([(x, y, r, r) for x, y in centres])
    d = p.dist(m)
    h = np.sqrt(np.clip(1 - (1 - np.clip(d / r, 0, 1)) ** 2, 0, 1)) * r * 0.7 * SS
    p.add(mat, m, h)
    return m


def gem(p, cx, cy, r, mat="ruby", setting="gold", prongs=True):
    """A cabochon in a raised setting."""
    ring = p.ellipse(cx, cy, r + max(2.0, r * 0.3))
    p.add(setting, ring, p.bevel(ring, max(1.5, r * 0.25), max(1.5, r * 0.3), "round"))
    if prongs:
        for k in range(4):
            a = math.pi / 4 + k * math.pi / 2
            px, py = cx + math.cos(a) * (r + 1), cy + math.sin(a) * (r + 1)
            rivet(p, px, py, max(1.2, r * 0.2), setting)
    stone = p.ellipse(cx, cy, r)
    p.add(mat, stone, p.dome(stone, r * 0.75), raise_by=max(1.0, r * 0.25))
    # the sparkle the key light leaves on the stone
    sp = p.ellipse(cx - r * 0.35, cy - r * 0.4, r * 0.22, r * 0.14)
    p.paint((1.0, 0.97, 0.9), sp * 0.85)
    return stone


def skull(p, cx, cy, w, mat="gold", glow=None):
    """A skull seen from the front, `w` saved pixels wide. `glow` lights the eye sockets."""
    def P(u, v):
        return (cx + u * w, cy + v * w)

    cran = p.ellipse(*P(0, -0.12), 0.5 * w, 0.47 * w)
    face = p.poly([P(-0.48, -0.06), P(-0.46, 0.16), P(-0.36, 0.3), P(-0.24, 0.36), P(0.24, 0.36), P(0.36, 0.3),
                   P(0.46, 0.16), P(0.48, -0.06)])
    teeth = p.rect(*P(-0.23, 0.3), *P(0.23, 0.5), r=0.06 * w)
    jaw = p.poly([P(-0.27, 0.46), P(-0.25, 0.6), P(-0.12, 0.68), P(0.12, 0.68), P(0.25, 0.6), P(0.27, 0.46)])
    body = np.clip(cran + face + teeth + jaw, 0, 1)
    h = p.bevel(body, 0.3 * w, 0.2 * w, "round")
    h += p.dome(cran, 0.16 * w) * 0.8
    p.add(mat, body, h)
    cheeks = p.ellipses([(cx - 0.3 * w, cy + 0.2 * w, 0.12 * w, 0.07 * w), (cx + 0.3 * w, cy + 0.2 * w, 0.12 * w, 0.07 * w)])
    p.lift(cheeks, 0.035 * w * SS)
    eyes = p.ellipses([(cx - 0.19 * w, cy + 0.08 * w, 0.15 * w, 0.14 * w), (cx + 0.19 * w, cy + 0.08 * w, 0.15 * w, 0.14 * w)])
    p.engrave(eyes, depth=0.16 * w, width=0.22 * w, dirt=0.97)
    nose = p.poly([P(0, 0.2), P(-0.08, 0.33), P(-0.02, 0.31), P(0, 0.34), P(0.02, 0.31), P(0.08, 0.33)])
    p.engrave(nose, depth=0.09 * w, width=0.09 * w, dirt=0.95)
    lines = [[P(u, 0.36), P(u, 0.6)] for u in (-0.16, -0.08, 0, 0.08, 0.16)]
    lines.append([P(-0.22, 0.48), P(0.22, 0.48)])
    g = p.lines(lines, max(0.8, 0.028 * w))
    p.engrave(g * body, depth=0.035 * w, width=0.035 * w, dirt=0.85)
    if glow:
        core = p.ellipses([(cx - 0.19 * w, cy + 0.09 * w, 0.07 * w, 0.06 * w), (cx + 0.19 * w, cy + 0.09 * w, 0.07 * w, 0.06 * w)])
        p.paint(F_hex(glow[0]), core * 0.9)
        p.add_glow(eyes, glow[0], radius=0.1 * w, strength=glow[1])
    return body


def F_hex(c):
    c = c.lstrip("#")
    return tuple(int(c[i:i + 2], 16) / 255.0 for i in (0, 2, 4))


def leaf(length, width, ang, x, y, curl=0.0):
    pts = []
    n = 12
    for i in range(n + 1):
        t = i / n
        pts.append((t * length, width * math.sin(math.pi * t) ** 0.75 * (1 - 0.25 * t) + curl * t * t * length))
    for i in range(n, -1, -1):
        t = i / n
        pts.append((t * length, -width * math.sin(math.pi * t) ** 0.75 * (1 - 0.25 * t) + curl * t * t * length))
    return _rot(pts, ang, x, y)


def laurel(p, stem, leaf_len, leaf_w, mat="gold", every=None, flip=1, tip=True):
    """Leaves along a stem (list of points from the root to the tip)."""
    every = every or leaf_len * 0.55
    # walk the stem
    seg = []
    total = 0.0
    for a, b in zip(stem[:-1], stem[1:]):
        L = math.hypot(b[0] - a[0], b[1] - a[1])
        seg.append((a, b, L))
        total += L
    leaves = []
    veins = []
    s = every * 0.6
    k = 0
    while s < total - leaf_len * 0.25:
        acc = 0.0
        for a, b, L in seg:
            if acc + L >= s:
                t = (s - acc) / L
                x, y = a[0] + (b[0] - a[0]) * t, a[1] + (b[1] - a[1]) * t
                ang = math.atan2(b[1] - a[1], b[0] - a[0])
                side = 1 if k % 2 == 0 else -1
                la = ang + side * flip * 0.62
                leaves.append(leaf(leaf_len, leaf_w, la, x, y))
                veins.append([(x + math.cos(la) * leaf_len * 0.12, y + math.sin(la) * leaf_len * 0.12),
                              (x + math.cos(la) * leaf_len * 0.8, y + math.sin(la) * leaf_len * 0.8)])
                break
            acc += L
        s += every
        k += 1
    if tip:
        a, b = stem[-2], stem[-1]
        ang = math.atan2(b[1] - a[1], b[0] - a[0])
        leaves.append(leaf(leaf_len * 0.9, leaf_w * 0.9, ang, b[0], b[1]))
    stem_m = p.line(stem, max(1.0, leaf_w * 0.35))
    p.add(mat, stem_m, p.bevel(stem_m, leaf_w * 0.2, leaf_w * 0.2))
    lm = p.polys(leaves)
    p.add(mat, lm, p.bevel(lm, leaf_w * 0.7, leaf_w * 0.55, "round"), raise_by=leaf_w * 0.1)
    if veins:
        vm = p.lines(veins, max(0.6, leaf_w * 0.14))
        p.engrave(vm * lm, depth=leaf_w * 0.12, width=leaf_w * 0.2, dirt=0.6)
    return lm


def fleur_polys(cx, cy, h):
    """The fleur-de-lis's outline as polygons (no band), for masks and watermarks."""
    s = h / 100.0

    def P(x, y):
        return (cx + x * s, cy + (y - 50) * s)

    centre = [P(0, 0)] + bezier(P(0, 0), P(14, 14), P(16, 36), P(7, 58), 8)[1:] + [P(0, 64), P(-7, 58)] + \
        bezier(P(-7, 58), P(-16, 36), P(-14, 14), P(0, 0), 8)[1:]
    right = bezier(P(6, 58), P(14, 34), P(44, 24), P(46, 44), 8) + bezier(P(46, 44), P(47, 54), P(38, 60), P(32, 54), 6)[1:] + \
        bezier(P(32, 54), P(36, 48), P(28, 44), P(20, 52), 5)[1:] + bezier(P(20, 52), P(16, 56), P(14, 60), P(12, 64), 4)[1:]
    left = [(2 * cx - x, y) for x, y in right]
    band = [P(-26, 62), P(26, 62), P(26, 71), P(-26, 71)]
    foot_c = [P(-6, 71), P(6, 71), P(4, 90), P(0, 96), P(-4, 90)]
    return [centre, right, left, band, foot_c]


def star_polys(cx, cy, r):
    """An eight-pointed star of Chaos as polygons, for masks and watermarks."""
    out = []
    for k in range(8):
        a = k / 8 * math.tau - math.pi / 2
        ca, sa = math.cos(a), math.sin(a)
        nx, ny = -sa, ca
        hw = r * 0.16
        sw = r * 0.06
        base = (cx + ca * r * 0.66, cy + sa * r * 0.66)
        out.append([(cx + ca * r, cy + sa * r), (base[0] + nx * hw, base[1] + ny * hw), (cx + ca * r * 0.72 + nx * sw, cy + sa * r * 0.72 + ny * sw),
                    (cx + nx * sw, cy + ny * sw), (cx - nx * sw, cy - ny * sw), (cx + ca * r * 0.72 - nx * sw, cy + sa * r * 0.72 - ny * sw),
                    (base[0] - nx * hw, base[1] - ny * hw)])
    return out


def eagle_polys(cx, cy, w):
    """A small heraldic two-headed eagle as polygons, for watermarks."""
    s = w / 100.0

    def P(x, y):
        return (cx + x * s, cy + y * s)

    out = []
    for side in (-1, 1):
        out.append([P(side * 6, -8), P(side * 50, -26), P(side * 44, -14), P(side * 50, -12), P(side * 40, -2), P(side * 44, 2),
                    P(side * 30, 8), P(side * 8, 8)])
        out.append([P(side * 2, -6), P(side * 10, -22), P(side * 18, -24), P(side * 20, -18), P(side * 12, -16), P(side * 6, -4)])
    out.append([P(-8, -8), P(8, -8), P(9, 10), P(0, 26), P(-9, 10)])
    out.append([P(-12, 20), P(12, 20), P(0, 34)])
    return out


def fleur(p, cx, cy, h, mat="gold"):
    """Fleur-de-lis, `h` saved pixels tall."""
    s = h / 100.0

    def P(x, y):
        return (cx + x * s, cy + (y - 50) * s)

    centre = [P(0, 0)] + bezier(P(0, 0), P(14, 14), P(16, 36), P(7, 58), 14)[1:] + [P(0, 64), P(-7, 58)] + \
        bezier(P(-7, 58), P(-16, 36), P(-14, 14), P(0, 0), 14)[1:]
    right = bezier(P(6, 58), P(14, 34), P(44, 24), P(46, 44), 14) + bezier(P(46, 44), P(47, 54), P(38, 60), P(32, 54), 10)[1:] + \
        bezier(P(32, 54), P(36, 48), P(28, 44), P(20, 52), 8)[1:] + bezier(P(20, 52), P(16, 56), P(14, 60), P(12, 64), 6)[1:]
    left = [(2 * cx - x, y) for x, y in right]
    band = [P(-26, 62), P(26, 62), P(26, 72), P(-26, 72)]
    foot_c = [P(-6, 72), P(6, 72), P(4, 90), P(0, 96), P(-4, 90)]
    foot_r = bezier(P(6, 72), P(16, 74), P(24, 84), P(18, 94), 10) + bezier(P(18, 94), P(16, 86), P(10, 80), P(4, 78), 8)[1:]
    foot_l = [(2 * cx - x, y) for x, y in foot_r]
    m = p.polys([centre, right, left, foot_c, foot_r, foot_l])
    p.add(mat, m, p.bevel(m, 6 * s, 5 * s, "round"))
    bm = p.poly(band)
    p.add(mat, bm, p.bevel(bm, 2.5 * s, 3 * s, "round"), raise_by=2 * s)
    vein = p.line([P(0, 10), P(0, 56)], max(0.8, 1.6 * s))
    p.engrave(vein, depth=1.2 * s, width=2 * s, dirt=0.6)
    return np.clip(m + bm, 0, 1)


def chaos_star(p, cx, cy, r, mat="gold"):
    arrows = []
    shafts = []
    for k in range(8):
        a = k / 8 * math.tau - math.pi / 2
        ca, sa = math.cos(a), math.sin(a)
        nx, ny = -sa, ca
        tip = (cx + ca * r, cy + sa * r)
        base = (cx + ca * r * 0.66, cy + sa * r * 0.66)
        hw = r * 0.16
        arrows.append([tip, (base[0] + nx * hw, base[1] + ny * hw), (cx + ca * r * 0.72, cy + sa * r * 0.72),
                       (base[0] - nx * hw, base[1] - ny * hw)])
        shafts.append([(cx, cy), (cx + ca * r * 0.7, cy + sa * r * 0.7)])
    sm = p.lines(shafts, r * 0.11)
    am = p.polys(arrows)
    core = p.ellipse(cx, cy, r * 0.3)
    hole = p.ellipse(cx, cy, r * 0.14)
    m = np.clip(sm + am + core, 0, 1)
    p.add(mat, m, p.bevel(m, r * 0.07, r * 0.07, "round"))
    p.engrave(hole, depth=r * 0.06, width=r * 0.1, dirt=0.9)
    return m


def aquila(p, cx, cy, w, mat="gold"):
    """A two-headed eagle with raised wings, `w` saved pixels wide (heraldic, simplified)."""
    s = w / 100.0

    def P(x, y):
        return (cx + x * s, cy + y * s)

    wings(p, cx, cy - 4 * s, 54 * s, mat=mat, gap=7 * s, primaries=7, coverts=4, tilt=14)
    tail = []
    for a in (-0.32, 0.0, 0.32):
        tail.append(feather(20 * s, 7 * s, math.pi / 2 + a, cx, cy + 14 * s))
    tm = p.polys(tail)
    p.add(mat, tm, p.bevel(tm, 2.5 * s, 2 * s), raise_by=0.5)
    body = p.poly([P(-9, -10), P(9, -10), P(10, 6), P(6, 18), P(0, 23), P(-6, 18), P(-10, 6)])
    p.add(mat, body, p.bevel(body, 5 * s, 4.5 * s, "round"), raise_by=2.5)
    for side in (-1, 1):
        neck = p.poly([P(side * 2, -6), P(side * 9, -9), P(side * 15, -20), P(side * 17, -28), P(side * 9, -26), P(side * 3, -14)])
        p.add(mat, neck, p.bevel(neck, 2.5 * s, 2.5 * s), raise_by=2.8)
        head = p.ellipse(*P(side * 14, -29), 6.2 * s, 5.6 * s)
        p.add(mat, head, p.dome(head, 3 * s), raise_by=3.2)
        beak = p.poly([P(side * 18, -32), P(side * 27, -30), P(side * 28, -26), P(side * 24, -27), P(side * 18, -25)])
        p.add(mat, beak, p.bevel(beak, 1.5 * s, 1.8 * s), raise_by=3.0)
        eye = p.ellipse(*P(side * 15.5, -30), 1.3 * s, 1.3 * s)
        p.engrave(eye, depth=1.2 * s, width=1.4 * s, dirt=0.95)
    g = p.lines([[P(-6, -4), P(6, -4)], [P(-5, 2), P(5, 2)], [P(-4, 8), P(4, 8)]], max(0.6, 0.9 * s))
    p.engrave(g * body, depth=0.6 * s, width=1.0 * s, dirt=0.6)
    return body


def ork_glyph(p, cx, cy, w, mat="bronze", eyes="#ff3a10"):
    """A crude, toothy Ork skull glyph with glowing eyes."""
    s = w / 100.0

    def P(x, y):
        return (cx + x * s, cy + y * s)

    head = [P(-44, -26), P(-34, -42), P(-14, -36), P(0, -46), P(14, -36), P(34, -42), P(44, -26), P(48, -2), P(38, 10),
            P(34, 32), P(18, 46), P(-18, 46), P(-34, 32), P(-38, 10), P(-48, -2)]
    m = p.poly(head)
    p.add(mat, m, p.bevel(m, 8 * s, 6 * s, "round"))
    p.hammer(m, 1.2, seed=77)
    brow = p.poly([P(-42, -16), P(0, -2), P(42, -16), P(42, -6), P(0, 8), P(-42, -6)])
    p.lift(brow, p.bevel(brow, 3 * s, 3.5 * s))
    sockets = p.polys([[P(-34, -2), P(-10, 6), P(-30, 16)], [P(34, -2), P(10, 6), P(30, 16)]])
    p.engrave(sockets, depth=5 * s, width=7 * s, dirt=0.97)
    glow = p.polys([[P(-28, 4), P(-15, 8), P(-26, 12)], [P(28, 4), P(15, 8), P(26, 12)]])
    p.paint(F_hex(eyes), glow)
    p.add_glow(sockets, eyes, radius=3 * s, strength=1.1)
    mouth = p.poly([P(-26, 22), P(26, 22), P(22, 36), P(-22, 36)])
    p.engrave(mouth, depth=5 * s, width=6 * s, dirt=0.97)
    teeth = p.polys([[P(x - 3, 22), P(x + 3, 22), P(x, 29)] for x in (-16, -6, 4, 14)] +
                    [[P(x - 3, 36), P(x + 3, 36), P(x, 30)] for x in (-11, -1, 9)])
    p.add("bone", teeth, p.bevel(teeth, 1.2 * s, 1.5 * s), raise_by=-0.5 * s)
    tusks = p.polys([[P(-24, 40), P(-16, 40), P(-22, 16)], [P(24, 40), P(16, 40), P(22, 16)]])
    p.add("bone", tusks, p.bevel(tusks, 2 * s, 3 * s), raise_by=2 * s)
    return m


def feather(length, width, ang, x, y, curve=0.0):
    pts = []
    n = 14
    for i in range(n + 1):
        t = i / n
        half = width / 2 * (1 - t ** 5) ** 0.5 * (1 - 0.15 * t)
        pts.append((t * length, half + curve * t * t * length))
    for i in range(n, -1, -1):
        t = i / n
        half = width / 2 * (1 - t ** 5) ** 0.5 * (1 - 0.15 * t)
        pts.append((t * length, -half + curve * t * t * length))
    return _rot(pts, ang, x, y)


def wings(p, cx, cy, span, mat="gold", gap=0.0, primaries=7, coverts=5, rise=0.0, tilt=0.0):
    """Two spread wings from either side of (cx, cy); each about `span` saved px long."""
    out = np.zeros((p.H, p.W), np.float32)
    for side in (-1, 1):
        # primaries: from the lowest and shortest to the top and longest
        for k in range(primaries - 1, -1, -1):
            t = k / max(1, primaries - 1)
            ang = math.radians(-24 + t * 46 - tilt)
            L = span * (1.0 - 0.42 * t)
            fw = span * 0.13 * (1 - 0.25 * t)
            rx = cx + side * (gap + span * 0.06 * t)
            ry = cy - span * 0.06 + t * span * 0.14 - rise
            a = ang if side > 0 else math.pi - ang
            pts = feather(L, fw, a, rx, ry, curve=0.0)
            m = p.poly(pts)
            p.add(mat, m, p.bevel(m, fw * 0.45, fw * 0.32, "round"), raise_by=0.4)
            out = np.maximum(out, m)
            tipx, tipy = rx + math.cos(a) * L * 0.85, ry + math.sin(a) * L * 0.85
            v = p.line([(rx + math.cos(a) * L * 0.12, ry + math.sin(a) * L * 0.12), (tipx, tipy)], max(0.6, fw * 0.08))
            p.engrave(v * m, depth=fw * 0.06, width=fw * 0.1, dirt=0.55)
        # coverts: short rounded feathers over the roots
        for k in range(coverts - 1, -1, -1):
            t = k / max(1, coverts - 1)
            ang = math.radians(-14 + t * 34 - tilt)
            L = span * (0.42 - 0.12 * t)
            fw = span * 0.14
            rx = cx + side * gap
            ry = cy - span * 0.05 + t * span * 0.1 - rise
            a = ang if side > 0 else math.pi - ang
            m = p.poly(feather(L, fw, a, rx, ry))
            p.add(mat, m, p.bevel(m, fw * 0.45, fw * 0.35, "round"), raise_by=1.2)
            out = np.maximum(out, m)
    return out
