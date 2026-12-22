"""Ornaments for the UI forge: rivets, bolts, spikes, stones, skulls, wings and the faction signs.

Each function lays its shapes onto a forge Piece at a centre and size given in saved
pixels. The skulls, wings and signs are raised from the outlines in tools/ui/glyphs.json
(tools/ui/glyphs.py); the rest is built from simple polygons and ellipses. The forge's
light does the rest (see forge.py).
"""
import math

import numpy as np
from scipy import ndimage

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


def F_hex(c):
    c = c.lstrip("#")
    return tuple(int(c[i:i + 2], 16) / 255.0 for i in (0, 2, 4))


# --- small hardware -----------------------------------------------------------------


def rivet(p, cx, cy, r, mat="iron", height=None):
    m = p.ellipse(cx, cy, r)
    p.add(mat, m, p.dome(m, height if height is not None else r * 0.7), wear=0.6)
    return m


def rivets(p, centres, r, mat="iron"):
    m = p.ellipses([(x, y, r, r) for x, y in centres])
    d = p.dist(m)
    h = np.sqrt(np.clip(1 - (1 - np.clip(d / r, 0, 1)) ** 2, 0, 1)) * r * 0.7 * SS
    p.add(mat, m, h, wear=0.6)
    return m


def bolt(p, cx, cy, r, mat="iron", turn=0.0):
    """A six-sided bolt head with a washer under it."""
    washer = p.ellipse(cx, cy, r * 1.32)
    p.add(mat, washer, p.bevel(washer, r * 0.3, r * 0.22, "round"))
    head = p.poly([(cx + math.cos(turn + k * math.tau / 6) * r, cy + math.sin(turn + k * math.tau / 6) * r) for k in range(6)])
    p.add(mat, head, p.bevel(head, r * 0.3, r * 0.45, "round"), raise_by=r * 0.2)
    dimple = p.ellipse(cx, cy, r * 0.26)
    p.engrave(dimple, depth=r * 0.2, width=r * 0.4, dirt=0.6)
    return head


def spike(p, x, y, ang, length, width, mat="iron", raise_by=0.0):
    """A four-sided spike lying on the piece, its root at (x, y), pointing along `ang`."""
    tip = (x + math.cos(ang) * length, y + math.sin(ang) * length)
    nx, ny = -math.sin(ang), math.cos(ang)
    back = (x - math.cos(ang) * width * 0.35, y - math.sin(ang) * width * 0.35)
    m = p.poly([tip, (x + nx * width / 2, y + ny * width / 2), back, (x - nx * width / 2, y - ny * width / 2)])
    p.add(mat, m, p.bevel(m, width / 2, width * 0.5, "linear"), raise_by=raise_by)
    return m


def spikes(p, roots, length, width, mat="iron", raise_by=0.0):
    """Many spikes at once: `roots` is a list of (x, y, angle)."""
    many = []
    for x, y, ang in roots:
        tip = (x + math.cos(ang) * length, y + math.sin(ang) * length)
        nx, ny = -math.sin(ang), math.cos(ang)
        back = (x - math.cos(ang) * width * 0.35, y - math.sin(ang) * width * 0.35)
        many.append([tip, (x + nx * width / 2, y + ny * width / 2), back, (x - nx * width / 2, y - ny * width / 2)])
    m = p.polys(many)
    p.add(mat, m, p.bevel(m, width / 2, width * 0.5, "linear"), raise_by=raise_by)
    return m


def gem(p, cx, cy, r, mat="garnet", setting="iron", prongs=True):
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
    p.paint((0.9, 0.9, 0.92), sp * 0.7)
    return stone


# --- glyphs raised in metal and bone ----------------------------------------------------


def holes(mask):
    """What a glyph encloses (a skull's eyes and nose), as a mask."""
    solid = ndimage.binary_fill_holes(mask > 0.5)
    return np.clip(solid.astype(np.float32) - mask, 0, 1)


def emboss(p, name, cx, cy, size, mat, depth=1.0, raise_by=0.0, back=None, rot=0.0, flip=False):
    """A glyph raised in `mat`, `size` saved px square. `back` fills what it encloses with
    that material, sunk below it (a skull's sockets)."""
    m = p.glyph(name, cx, cy, size, rot, flip)
    if back:
        solid = np.maximum(ndimage.binary_fill_holes(m > 0.5).astype(np.float32), m)
        p.add(back, solid, None, raise_by=raise_by)
        p.add(mat, m, p.bevel(m, size * 0.04, size * 0.034 * depth, "round"), raise_by=size * 0.012 * depth)
    else:
        p.add(mat, m, p.bevel(m, size * 0.04, size * 0.034 * depth, "round"), raise_by=raise_by)
    return m


def skull(p, cx, cy, size, mat="bone", kind="", glow=None, raise_by=0.0, cracked=True):
    """A skull, `size` saved px tall. With no `kind` it is carved in the round, as the
    Imperium carves them: a heavy brow over slanted sockets, no lower jaw; with a `kind` it is
    that glyph raised flat (for the smallest sizes and for the Orks' and Chaos's own).
    `glow` (colour, strength) lights its sockets."""
    if kind:
        return _flat_skull(p, cx, cy, size, mat, kind, glow, raise_by, cracked)
    S = float(size)

    def X(x):
        return cx + x * S

    def Y(y):
        return cy + y * S

    def soft(m, r):
        return np.clip((ndimage.gaussian_filter(m, r * S * SS) - 0.5) * 3.0 + 0.5, 0, 1)

    cran = p.ellipse(X(0), Y(-0.13), 0.385 * S, 0.35 * S)
    face = p.poly([(X(-0.31), Y(-0.02)), (X(0.31), Y(-0.02)), (X(0.335), Y(0.13)), (X(0.215), Y(0.27)), (X(0.19), Y(0.455)),
                   (X(-0.19), Y(0.455)), (X(-0.215), Y(0.27)), (X(-0.335), Y(0.13))])
    solid = soft(np.maximum(cran, face), 0.022)
    # the sockets: slanted under the brow, the look of something that hates
    eyes = []
    for sd in (-1, 1):
        eyes.append([(X(sd * 0.052), Y(0.045)), (X(sd * 0.265), Y(-0.062)), (X(sd * 0.3), Y(0.03)), (X(sd * 0.255), Y(0.125)),
                     (X(sd * 0.125), Y(0.14)), (X(sd * 0.06), Y(0.1))])
    sockets = soft(p.polys(eyes), 0.016)
    nose = soft(p.polys([[(X(0), Y(0.105)), (X(0.062), Y(0.245)), (X(0.012), Y(0.215)), (X(0), Y(0.235)), (X(-0.012), Y(0.215)),
                          (X(-0.062), Y(0.245))]]), 0.008)
    holes_ = np.clip(np.maximum(sockets, nose), 0, 1) * solid
    # the bone: round at its edges, the cranium a dome, a ridge over the eyes, cheekbones
    h = p.bevel(solid, 0.2 * S, 0.12 * S, "round")
    h = h + p.dome(cran, 0.05 * S) * cran
    brow = soft(p.polys([[(X(-0.33), Y(-0.085)), (X(-0.03), Y(0.03)), (X(0.03), Y(0.03)), (X(0.33), Y(-0.085)), (X(0.3), Y(-0.15)),
                          (X(0), Y(-0.05)), (X(-0.3), Y(-0.15))]]), 0.02) * solid
    h = h + ndimage.gaussian_filter(brow, 0.02 * S * SS) * 0.035 * S * SS
    cheeks = p.ellipses([(X(-0.245), Y(0.17), 0.085 * S, 0.06 * S), (X(0.245), Y(0.17), 0.085 * S, 0.06 * S)])
    h = h + ndimage.gaussian_filter(cheeks, 0.025 * S * SS) * 0.03 * S * SS
    # the temples fall away under the cheekbones
    hollow = p.ellipses([(X(-0.3), Y(0.33), 0.1 * S, 0.12 * S), (X(0.3), Y(0.33), 0.1 * S, 0.12 * S)])
    h = h - ndimage.gaussian_filter(hollow, 0.03 * S * SS) * 0.03 * S * SS
    bone = np.clip(solid - holes_, 0, 1)
    p.add(mat, solid, h, raise_by=raise_by, wear=0.5)
    # what is inside it: dark
    p.add("well", holes_, -p.bevel(holes_, 0.05 * S, 0.1 * S, "round"), raise_by=0.0, wear=0.0)
    p.paint((0.0, 0.0, 0.0), np.clip(ndimage.gaussian_filter(holes_, 0.012 * S * SS) * 1.25 - 0.25, 0, 1) * 0.9)
    # the teeth: a line under the gum and a cut between each two
    cuts = [[(X(-0.185), Y(0.315)), (X(0.185), Y(0.315))]]
    for k in range(-2, 3):
        cuts.append([(X(k * 0.068 + 0.034), Y(0.325)), (X(k * 0.068 + 0.034), Y(0.47))])
    cuts.append([(X(-0.17), Y(0.325)), (X(-0.17), Y(0.47))])
    teeth = p.lines(cuts, max(0.9, 0.016 * S)) * solid
    p.engrave(teeth, depth=0.022 * S, width=max(0.9, 0.016 * S), dirt=0.8)
    if cracked and S >= 40:
        p.cracks(bone * cran, count=max(1, int(S / 40)), length=(S * 0.1, S * 0.24), depth=S * 0.004, seed=int(cx + cy))
    if glow:
        core = np.clip(ndimage.gaussian_filter(sockets, 0.02 * S * SS) * 1.8 - 0.8, 0, 1)
        p.lit(core, glow[0], radius=S * 0.05, strength=glow[1], core=0.85)
    return solid


def _flat_skull(p, cx, cy, size, mat, kind, glow, raise_by, cracked):
    m = emboss(p, kind, cx, cy, size, mat, raise_by=raise_by, back="well")
    dome = p.dome(np.maximum(ndimage.binary_fill_holes(m > 0.5).astype(np.float32), m), size * 0.06)
    p.lift(m, dome)
    if cracked and size >= 40:
        p.cracks(m, count=max(1, int(size / 40)), length=(size * 0.12, size * 0.3), depth=size * 0.004, seed=int(cx + cy))
    if glow:
        eyes = holes(m)
        lab, n = ndimage.label(eyes > 0.5)
        if n:
            sizes = ndimage.sum(eyes > 0.5, lab, range(1, n + 1))
            keep = np.argsort(sizes)[::-1][:2] + 1
            sockets = np.isin(lab, keep).astype(np.float32)
            core = (p.dist(sockets) > size * 0.022).astype(np.float32)
            core = ndimage.gaussian_filter(core, 0.6 * SS)
            p.lit(core, glow[0], radius=size * 0.05, strength=glow[1], core=0.8)
    return m


def aquila_wings(p, cx, cy, gap, length, height, mat="iron", feathers=5, raise_by=0.0, sweep=0.0, droop=0.16):
    """The wings of the Imperial eagle, one either side of (cx, cy), their roots `gap` from
    it: `feathers` long blades laid one under the other, each shorter than the one above,
    curving up to a point, under a riveted shoulder plate. `sweep` lifts their tips (saved px)."""
    out = np.zeros((p.H, p.W), np.float32)
    fh = height / feathers
    steps = 9
    for side in (-1, 1):
        rx = cx + side * gap
        blades = []
        ribs = []
        for k in range(feathers):
            L = length * (1.0 - droop * k)
            y0 = cy - height / 2 + k * fh
            y1 = y0 + fh - 1.2
            lift = -sweep * (1 - 0.8 * k / feathers)
            tip = fh * 1.5
            top = []
            low = []
            rib = []
            for i in range(steps + 1):
                t = i / steps
                up = lift * t ** 1.7
                top.append((rx + side * L * t, y0 + up))
                # the lower edge stops short and rises to the point
                tl = min(t, 1.0) * (L - tip)
                low.append((rx + side * tl, y1 + lift * (tl / L) ** 1.7))
                rib.append((rx + side * (8 + (L - tip - 8) * t), (y0 + y1) / 2 + lift * ((8 + (L - tip - 8) * t) / L) ** 1.7))
            blades.append(top + low[::-1])
            ribs.append(rib)
        m = p.polys(blades)
        p.add(mat, m, p.bevel(m, fh * 0.42, fh * 0.36, "round"), raise_by=raise_by)
        p.engrave(p.lines(ribs, 1.0) * m, depth=0.5, width=1.0, dirt=0.5)
        out = np.maximum(out, m)
        w = max(9.0, height * 0.2)
        sh = p.poly([(rx - side * 4, cy - height / 2 - 2.5), (rx + side * w, cy - height / 2 - 2.5), (rx + side * w * 0.55, cy + height / 2 + 1.5),
                     (rx - side * 4, cy + height / 2 + 1.5)])
        p.level(sh, raise_by + 1.0)
        p.add("iron", sh, p.bevel(sh, 3, 2.4, "round"), raise_by=0.8, wear=0.7)
        rivets(p, [(rx + side * w * 0.3, cy - height * 0.28), (rx + side * w * 0.22, cy + height * 0.26)], max(1.6, height * 0.035), "steel")
        out = np.maximum(out, sh)
    return out


def wings(p, cx, cy, span, mat="steel", kind="feathered-wing", gap=0.0, raise_by=0.0, lift=0.0, turn=0.0):
    """A pair of wings, each `span` saved px square, their roots `gap` either side of
    (cx, cy) and `lift` above it. `turn` (radians) lowers their tips towards the level."""
    out = np.zeros((p.H, p.W), np.float32)
    # where each glyph's root sits in its box (0..1), and whether it is drawn as a left wing
    root, left = {"feathered-wing": ((0.86, 0.84), True), "bat-wing": ((0.9, 0.93), True),
                  "spiky-wing": ((0.05, 0.6), False)}[kind]
    for side in (-1, 1):
        flip = (side > 0) == left
        u, v = (root[0] - 0.5) * span, (root[1] - 0.5) * span
        if flip:
            u = -u
        rot = turn * side
        c, s = math.cos(rot), math.sin(rot)
        x = cx + side * gap - (u * c - v * s)
        y = cy - lift - (u * s + v * c)
        m = p.glyph(kind, x, y, span, rot, flip)
        p.add(mat, m, p.bevel(m, span * 0.035, span * 0.03, "round"), raise_by=raise_by)
        out = np.maximum(out, m)
    return out


def halo(p, cx, cy, r, mat="iron", points=12, length=None, raise_by=0.0, arc=(0.0, math.tau)):
    """An iron halo: a ring with spikes standing out of it."""
    length = length or r * 0.42
    ring = p.ring(cx, cy, r, r * 0.84)
    p.add(mat, ring, p.bevel(ring, r * 0.07, r * 0.07, "round"), raise_by=raise_by)
    roots = []
    for k in range(points):
        a = arc[0] + (arc[1] - arc[0]) * (k + 0.5) / points
        roots.append((cx + math.cos(a) * r * 0.94, cy + math.sin(a) * r * 0.94, a))
    spikes(p, roots, length, r * 0.2, mat, raise_by=raise_by)
    return ring


def star_polys(cx, cy, r):
    """An eight-pointed star of Chaos as polygons."""
    out = []
    for k in range(8):
        a = k / 8 * math.tau - math.pi / 2
        ca, sa = math.cos(a), math.sin(a)
        nx, ny = -sa, ca
        hw = r * 0.17
        sw = r * 0.065
        base = (cx + ca * r * 0.64, cy + sa * r * 0.64)
        out.append([(cx + ca * r, cy + sa * r), (base[0] + nx * hw, base[1] + ny * hw), (cx + ca * r * 0.7 + nx * sw, cy + sa * r * 0.7 + ny * sw),
                    (cx + nx * sw, cy + ny * sw), (cx - nx * sw, cy - ny * sw), (cx + ca * r * 0.7 - nx * sw, cy + sa * r * 0.7 - ny * sw),
                    (base[0] - nx * hw, base[1] - ny * hw)])
    return out


def chaos_star(p, cx, cy, r, mat="brass", raise_by=0.0):
    """The eight-pointed star: eight arrows from a ring."""
    m = np.clip(p.polys(star_polys(cx, cy, r)) + p.ring(cx, cy, r * 0.36, r * 0.2), 0, 1)
    p.add(mat, m, p.bevel(m, r * 0.07, r * 0.08, "round"), raise_by=raise_by)
    return m


def fleur(p, cx, cy, size, mat="brass", raise_by=0.0):
    """The Sororitas' fleur-de-lys, `size` saved px square."""
    return emboss(p, "fleur-de-lys", cx, cy, size, mat, depth=1.2, raise_by=raise_by)


def ork(p, cx, cy, size, mat="iron", eyes="#9ae02a", raise_by=0.0):
    """An Ork's face, `size` saved px square, something burning behind its eyes."""
    m = emboss(p, "orc-head", cx, cy, size, mat, depth=1.2, raise_by=raise_by, back="well")
    p.hammer(m, 0.9, seed=77)
    if eyes:
        s = size / 512.0
        sockets = p.ellipses([(cx - 62 * s, cy - 22 * s, 30 * s, 16 * s), (cx + 62 * s, cy - 22 * s, 30 * s, 16 * s)])
        p.add_glow(sockets * (1 - m), eyes, radius=size * 0.03, strength=1.0)
        p.paint(F_hex(eyes), sockets * (1 - m) * 0.85)
    return m


def laurel(p, stem, leaf_len, leaf_w, mat="brass", every=None, flip=1, tip=True):
    """Leaves along a stem (list of points from the root to the tip)."""
    every = every or leaf_len * 0.55
    seg = []
    total = 0.0
    for a, b in zip(stem[:-1], stem[1:]):
        L = math.hypot(b[0] - a[0], b[1] - a[1])
        seg.append((a, b, L))
        total += L
    leaves = []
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
                leaves.append(_leaf(leaf_len, leaf_w, ang + side * flip * 0.62, x, y))
                break
            acc += L
        s += every
        k += 1
    if tip:
        a, b = stem[-2], stem[-1]
        leaves.append(_leaf(leaf_len * 0.9, leaf_w * 0.9, math.atan2(b[1] - a[1], b[0] - a[0]), b[0], b[1]))
    lm = p.polys(leaves)
    p.add(mat, lm, p.bevel(lm, leaf_w * 0.7, leaf_w * 0.55, "round"), raise_by=leaf_w * 0.1)
    return lm


def _leaf(length, width, ang, x, y):
    pts = []
    n = 12
    for i in range(n + 1):
        t = i / n
        pts.append((t * length, width * math.sin(math.pi * t) ** 0.75 * (1 - 0.25 * t)))
    for i in range(n, -1, -1):
        t = i / n
        pts.append((t * length, -width * math.sin(math.pi * t) ** 0.75 * (1 - 0.25 * t)))
    return _rot(pts, ang, x, y)
