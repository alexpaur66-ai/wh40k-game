#!/usr/bin/env python3
"""Makes every interface piece in assets/ui/ with the UI forge (tools/ui/forge.py).

    python3 tools/ui/make_ui.py                  every piece and every livery
    python3 tools/ui/make_ui.py frames buttons   only these groups
    python3 tools/ui/make_ui.py --no-liveries    only the shared pieces
    python3 tools/ui/make_ui.py --sheet /tmp/ui.png   also a contact sheet
Then `godot --headless --path . --import`. See docs/ui-design.md.

The look (decision 0083): heavy plates of pitted black iron with their corners cut off and
their edges worn to steel, bolted corner fittings, skulls in old bone, thin fillets of
tarnished brass and, where something is lit, an ember's light. Nothing is bright but
the words.
"""
import argparse
import json
import math
import os
import sys

import numpy as np
from PIL import Image
from scipy import ndimage

sys.path.insert(0, os.path.dirname(__file__))
import forge as F  # noqa: E402
import ornaments as O  # noqa: E402
from forge import Piece, save  # noqa: E402

GROUPS = {}
SS = F.SS


def group(name):
    def deco(fn):
        GROUPS.setdefault(name, []).append(fn)
        return fn
    return deco


def trim():
    """The second metal on a frame's fillets: brass, or the sub-faction's coat of paint.
    (The Orks' paint goes on their corner patches instead: _ork_paint.)"""
    return F.PAINT if F.PAINT and F.FACTION != "orks" else "brass"


def _inset(p, mask, at, width):
    """A line `width` saved px wide that follows a shape's edge `at` saved px inside it."""
    d = p.dist(mask)
    return np.clip((d - at) * 2, 0, 1) * np.clip((at + width - d) * 2, 0, 1)


def _four(T, c):
    """The four corners of a square piece, `c` in from its edges: (x, y, dx, dy), dx and dy
    pointing into the piece."""
    for sx, sy in ((0, 0), (1, 0), (0, 1), (1, 1)):
        yield (c if sx == 0 else T - c, c if sy == 0 else T - c, 1 if sx == 0 else -1, 1 if sy == 0 else -1)


# --- frames -------------------------------------------------------------------
# A frame is a 9-slice: the corners stay as drawn, the middle of each side and the
# centre repeat (Godot's tile-fit), so the noise and the studs repeat with that period.


def _band_frame(p, T, E, lip, band, step, fillet, scratch=30):
    """A frame's border from its visible edge E inwards: a raised outer lip, a flat band of
    iron, a lower lip inside it and a fillet of the second metal sunk under that. Returns
    where the inside begins."""
    w = lip + band + step
    whole = p.frame(E, E, T - E, T - E, w, r=2)
    p.add("iron", whole, p.bevel(whole, 3.0, 1.8, "round"))
    p.hammer(whole, 1.0)
    p.scratches(whole, count=scratch, length=(4, 22), depth=0.3)
    lipm = p.frame(E, E, T - E, T - E, lip, r=2)
    p.lift(lipm, p.bevel(lipm, lip * 0.5, 2.2, "round"))
    s0 = E + lip + band
    if step > 0:
        stepm = p.frame(s0, s0, T - s0, T - s0, step)
        p.lift(stepm, p.bevel(stepm, step * 0.5, 1.4, "round"))
    f0 = s0 + step
    fil = p.frame(f0, f0, T - f0, T - f0, fillet)
    p.add(trim(), fil, p.bevel(fil, fillet * 0.5, fillet * 0.4, "round"), raise_by=-0.8, wear=0.35)
    return f0 + fillet


def _along(M, PER, T, at, clear):
    """Where a pattern that repeats along a frame's sides falls: every x = M + PER * (k + at)
    that keeps `clear` of both corners. (The middle of each side repeats from M with PER.)"""
    out = []
    k = -2
    while M + PER * (k + at) < T:
        x = M + PER * (k + at)
        if clear <= x <= T - clear:
            out.append(x)
        k += 1
    return out


def _band_work(p, T, M, PER, c, clear, rivet=3.2, slot=19):
    """What is worked into a frame's band: a rivet at every half repeat and, between two
    rivets, a slot cut with pointed ends."""
    studs = []
    cuts = []
    for x in _along(M, PER, T, 0.0, clear) + _along(M, PER, T, 0.5, clear):
        studs += [(x, c), (x, T - c), (c, x), (T - c, x)]
    for x in _along(M, PER, T, 0.25, clear + slot) + _along(M, PER, T, 0.75, clear + slot):
        for horiz in (True, False):
            for far in (False, True):
                y = T - c if far else c
                pts = [(x - slot, y), (x - slot + 5, y - 2.6), (x + slot - 5, y - 2.6), (x + slot, y), (x + slot - 5, y + 2.6), (x - slot + 5, y + 2.6)]
                cuts.append(pts if horiz else [(b, a) for a, b in pts])
    if cuts:
        p.engrave(p.polys(cuts), depth=1.0, width=2.6, dirt=0.75)
    O.rivets(p, studs, rivet)


def _field(p, x0, y0, x1, y1, shade_w, motif=0.0, mat="field"):
    """The dark inside of a window, with a deep shadow under the frame. In a livery the
    slate carries its faction's sign, pressed faintly into it `motif` saved px tall
    (two to each repeat of the 9-slice, so the tiled middle stays seamless)."""
    m = p.rect(x0, y0, x1, y1)
    p.add(mat, m)
    p.hammer(m, amount=0.3, seed=9)
    if motif > 0 and F.FACTION and p.period is not None:
        _watermark(p, m, motif)
    # inner shadow: darkest at the frame, gone by shade_w
    d = p.dist(m)
    t = np.clip(d / shade_w, 0, 1)
    p.paint((0.0, 0.0, 0.0), (1 - t) ** 1.6 * 0.8 * m)


def _watermark(p, m, size):
    """The faction's sign pressed into the slate on a diamond lattice with the piece's period."""
    pw, ph = p.period
    ox, oy = p.origin
    spots = []
    for j in range(-2, int(p.h / ph) + 3):
        for i in range(-2, int(p.w / pw) + 3):
            for u, v in ((0.25, 0.25), (0.75, 0.75)):
                spots.append((ox + (i + u) * pw, oy + (j + v) * ph))
    spots = [(x, y) for x, y in spots if -size < x < p.w + size and -size < y < p.h + size]
    f = F.FACTION
    if f == "orks":
        # scrap plates: weld seams on the repeat's edges and a rivet at each crossing
        seams = []
        for j in range(-1, int(p.h / ph) + 2):
            y = oy + j * ph
            seams.append([(-4, y), (p.w + 4, y)])
        for i in range(-1, int(p.w / pw) + 2):
            x = ox + i * pw
            seams.append([(x, -4), (x, p.h + 4)])
        g = p.lines(seams, 1.2) * m
        p.engrave(g, depth=0.5, width=1.2, dirt=0.35)
        heads = p.ellipses([(x - pw / 4, y - ph / 4, 2.2, 2.2) for x, y in spots if (x - ox) % pw < pw / 2]) * m
        p.lift(heads, p.dome(heads, 0.9))
        return
    mk = np.zeros_like(m)
    for x, y in spots:
        if f == "sororitas":
            mk = np.maximum(mk, p.glyph("fleur-de-lys", x, y, size))
        elif f == "chaos":
            mk = np.maximum(mk, p.polys(O.star_polys(x, y, size * 0.5)))
        else:
            mk = np.maximum(mk, p.glyph("iron-cross", x, y, size * 0.8))
    mk = mk * m
    p.lift(mk, p.bevel(mk, 1.4, 1.1, "round"))


def _ork_paint(p, seg, cx, cy):
    """The clan's paint on a patch of an Ork piece: hazard stripes, Goff checks or a plain
    coat, all of it chipped to the scrap under it."""
    paint = F.PAINT or "hazard"
    if paint == "checks":
        p.add("paint_white", seg, p.bevel(seg, 3, 1.0), raise_by=0.3)
        sq = 9
        cells = []
        for j in range(-12, 12):
            for i in range(-12, 12):
                if (i + j) % 2 == 0:
                    x, y = cx + i * sq, cy + j * sq
                    cells.append([(x, y), (x + sq, y), (x + sq, y + sq), (x, y + sq)])
        p.paint((0.02, 0.02, 0.02), p.polys(cells) * seg * 0.92)
        return
    if paint == "hazard":
        p.add("hazard", seg, p.bevel(seg, 3, 1.0), raise_by=0.3)
        stripes = p.lines([[(cx + k, cy - 60), (cx + k + 60, cy + 60)] for k in range(-150, 150, 16)], 6) * seg
        p.paint((0.02, 0.018, 0.015), stripes * 0.88)
        return
    p.add(paint, seg, p.bevel(seg, 3, 1.0), raise_by=0.3)


def _ngon(cx, cy, r, n, turn=0.0):
    return [(cx + math.cos(turn + k * math.tau / n) * r, cy + math.sin(turn + k * math.tau / n) * r) for k in range(n)]


def _boss(p, cx, cy, r, sign=True):
    """The boss on a window's corner: a thick plate of iron, a ring of the second metal let
    into it and, in the dark inside the ring, the side's sign: a skull where it has none."""
    f = F.FACTION
    if f == "orks":
        # a patch of scrap, bolted on askew, a toothy skull daubed with the clan's paint behind it
        plate = p.poly([(cx - r * 1.02, cy - r * 0.86), (cx + r * 0.9, cy - r * 1.0), (cx + r * 1.04, cy + r * 0.8), (cx - r * 0.86, cy + r * 0.98)])
        p.level(plate, 2.4)
        p.add("iron", plate, p.bevel(plate, 5, 3.6, "round"))
        p.hammer(plate, 1.6, seed=33)
        p.scratches(plate, count=10, length=(4, 14), depth=0.5)
        for k, (bx, by) in enumerate(((-0.8, -0.68), (0.72, -0.8), (0.84, 0.62), (-0.68, 0.78))):
            O.bolt(p, cx + bx * r, cy + by * r, r * 0.11, turn=0.5 * k)
        if sign:
            O.skull(p, cx, cy + r * 0.04, r * 1.3, kind="sharped-teeth-skull", raise_by=1.2)
        return
    if f == "space_marines":
        plate = p.cut(cx - r * 0.92, cy - r * 0.92, cx + r * 0.92, cy + r * 0.92, r * 0.3)   # machined square
    elif f == "sororitas":
        plate = p.poly(_ngon(cx, cy, r * 1.06, 4, 0.0))   # a square on its point
        plate = np.maximum(plate, p.ellipse(cx, cy, r * 0.84))
    else:
        plate = p.poly(_ngon(cx, cy, r, 8, math.pi / 8))
    if f == "chaos":
        O.spikes(p, [(cx + math.cos(a) * r * 0.8, cy + math.sin(a) * r * 0.8, a) for a in np.linspace(0, math.tau, 9)[:-1]],
                 r * 0.58, r * 0.3, "iron", raise_by=1.6)
    p.level(plate, 2.4)
    p.add("iron", plate, p.bevel(plate, 5, 4.0, "round"))
    p.hammer(plate, 1.2, seed=33)
    p.scratches(plate, count=8, length=(4, 12), depth=0.4)
    ring = p.ring(cx, cy, r * 0.74, r * 0.64)
    p.add(trim(), ring, p.bevel(ring, r * 0.05, r * 0.05, "round"), raise_by=0.6, wear=0.5)
    pit = p.ellipse(cx, cy, r * 0.64)
    p.add("well", pit, -p.bevel(pit, r * 0.3, 2.4, "round"), raise_by=-0.5)
    if not sign:
        O.bolt(p, cx, cy, r * 0.3, turn=0.3)
        return
    if f == "sororitas":
        O.fleur(p, cx, cy, r * 1.12, mat="brass", raise_by=3.2)
    elif f == "chaos":
        O.chaos_star(p, cx, cy, r * 0.62, raise_by=3.0)
        O.gem(p, cx, cy, r * 0.12, F.GEM, setting="brass", prongs=False)
    else:
        O.skull(p, cx, cy + r * 0.03, r * 1.16, raise_by=3.2, glow=(F.GLOW, 0.5))


def _corner_arms(p, x0, y0, dx, dy, L, w):
    """A corner fitting's two arms: plates along the frame from the corner, each ending in a
    point (machined square for the Space Marines), bolted down."""
    def P(u, v):
        return (x0 + dx * u, y0 + dy * v)

    f = F.FACTION
    if f == "space_marines":
        plate = p.poly([P(0, 0), P(L + 6, 0), P(L + 6, w), P(w, w), P(w, L + 6), P(0, L + 6)])
    elif f == "orks":
        plate = p.poly([P(-1, -1), P(L + 4, 1), P(L - 2, w + 1), P(w + 2, w - 1), P(w + 1, L - 4), P(1, L + 6)])
    else:
        plate = p.poly([P(0, 0), P(L, 0), P(L + 10, w / 2), P(L, w), P(w, w), P(w, L), P(w / 2, L + 10), P(0, L)])
    p.level(plate, 1.8)
    p.add("iron", plate, p.bevel(plate, 3.5, 2.4, "round"))
    p.hammer(plate, 1.1, seed=31)
    p.scratches(plate, count=12, length=(4, 14), depth=0.35)
    p.engrave(_inset(p, plate, 4.5, 1.3), depth=0.8, width=1.3, dirt=0.7)
    if f == "orks":
        # the clan's paint on the end of each arm
        for a, b in ((P(L * 0.62, 6), P(L - 16, w - 6)), (P(6, L * 0.62), P(w - 6, L - 16))):
            _ork_paint(p, p.rect(min(a[0], b[0]), min(a[1], b[1]), max(a[0], b[0]), max(a[1], b[1])), x0, y0)
        O.bolt(p, *P(L - 8, w * 0.5), 3.6, turn=0.4)
        O.bolt(p, *P(w * 0.5, L - 8), 3.6, turn=1.1)
    else:
        O.rivets(p, [P(L - 8, w / 2), P(w / 2, L - 8)], 3.0)


@group("frames")
def frame_window():
    """The large window: a heavy frame of iron that stands a little outside its box, with a
    boss on each corner."""
    T, M, PER, E = 376, 124, 128, 12
    p = Piece(T, T, seed=101, period=(PER, PER), origin=(M, M))
    lip, band, step, fillet = 7, 28, 6, 4
    inner = _band_frame(p, T, E, lip, band, step, fillet)
    _field(p, inner, inner, T - inner, T - inner, 30, motif=26)
    w = lip + band + step
    L = 104 if F.FACTION == "orks" else 86     # the Orks' arms are longer, to carry their paint
    _band_work(p, T, M, PER, E + lip + band / 2, E + L + 16)
    for x, y, dx, dy in _four(T, E):
        _corner_arms(p, x, y, dx, dy, L, w)
        _boss(p, x + dx * 33, y + dy * 33, 41)
    img = p.render(shadow=(1.5, 3, 4, 0.8))
    save(img, "frame_window", margin=[M // 2] * 4, expand=[12] * 4, content=[34, 30, 34, 30])


@group("frames")
def frame_panel():
    """A panel inside a screen: a lighter frame of the same iron, a bolt on each corner."""
    T, M, PER, E = 224, 64, 96, 8
    p = Piece(T, T, seed=102, period=(PER, PER), origin=(M, M))
    lip, band, step, fillet = 4, 13, 0, 3
    inner = _band_frame(p, T, E, lip, band, step, fillet, scratch=16)
    _field(p, inner, inner, T - inner, T - inner, 18, motif=22)
    w = lip + band
    for x, y, dx, dy in _four(T, E):
        _corner_arms(p, x, y, dx, dy, 36, w)
        _boss(p, x + dx * 13, y + dy * 13, 15, sign=False)
    img = p.render(shadow=(1, 2, 3, 0.65))
    m = M // 2
    save(img, "frame_panel", margin=[m] * 4, expand=[E // 2] * 4, content=[18, 16, 18, 16])


@group("frames")
def frame_card():
    """A card inside a window: a plate of dark iron with its corners cut off, a shade
    lighter than the slate it lies on, its edge worn to a thin line of steel."""
    T, M, PER, E = 112, 28, 56, 2
    p = Piece(T, T, seed=103, period=(PER, PER), origin=(M, M))
    plate = p.cut(E, E, T - E, T - E, 8)
    p.add("plate", plate, p.bevel(plate, 4, 1.4, "round"))
    p.hammer(plate, 0.3, seed=4)
    edge = np.clip(plate - p.cut(E + 1.6, E + 1.6, T - E - 1.6, T - E - 1.6, 7.3), 0, 1)
    p.add("iron", edge, p.bevel(edge, 0.8, 0.9), raise_by=0.5)
    # its foot sinks in shadow
    d = p.dist(plate)
    p.paint((0, 0, 0), plate * np.clip(1 - d / 9, 0, 1) ** 2 * 0.4)
    p.engrave(_inset(p, plate, 5.2, 1.0), depth=0.4, width=1.0, dirt=0.45)
    img = p.render(shadow=(0.8, 1.6, 2.2, 0.7))
    save(img, "frame_card", margin=[14] * 4, expand=[1] * 4, content=[10, 8, 10, 8])


# --- the map's plates and marks (shared, or in the holder's livery) -----------------


@group("map")
def map_plate():
    """A stronghold's name plate on the world map: a plaque of iron with pointed ends."""
    W, H = 224, 48
    p = Piece(W, H, seed=1401, period=(64, 16), origin=(80, 16))
    E, pt = 3, 14

    def pl(e):
        return [(E + e, H / 2), (E + pt + e * 0.6, E + e), (W - E - pt - e * 0.6, E + e), (W - E - e, H / 2),
                (W - E - pt - e * 0.6, H - E - e), (E + pt + e * 0.6, H - E - e)]

    outer = p.poly(pl(0))
    inner = p.poly(pl(4))
    ring = np.clip(outer - inner, 0, 1)
    p.add("iron", ring, p.bevel(ring, 1.8, 2.0), raise_by=0.8)
    p.add("plate", inner, p.bevel(inner, 6, 1.6))
    p.hammer(inner, 0.5)
    fil = np.clip(p.poly(pl(6.5)) - p.poly(pl(7.7)), 0, 1)
    p.add(trim(), fil, p.bevel(fil, 0.5, 0.5), raise_by=0.3)
    for x in (E + 6.5, W - E - 6.5):
        O.gem(p, x, H / 2, 3.0, F.GEM, prongs=False)
    save(p.render(shadow=(0.8, 1.6, 2.5, 0.8)), "map_plate", margin=[26, 12, 26, 12], expand=[2, 2, 2, 2], content=[18, 2, 18, 3])


@group("map")
def map_tag():
    """A small tag over a guarded place, for the threat word."""
    W, H = 128, 36
    p = Piece(W, H, seed=1402, period=(32, 12), origin=(48, 12))
    outer = p.cut(2, 2, W - 2, H - 2, 6)
    inner = p.cut(4.5, 4.5, W - 4.5, H - 4.5, 5)
    ring = np.clip(outer - inner, 0, 1)
    p.add("iron", ring, p.bevel(ring, 1.2, 1.4), raise_by=0.5)
    p.add("plate", inner, p.bevel(inner, 5, 1.2))
    save(p.render(shadow=(0.6, 1.2, 2, 0.8)), "map_tag", margin=[12, 8, 12, 8], expand=[1, 1, 1, 1], content=[8, 1, 8, 2])


@group("map")
def mark_lair():
    """The mark over a guarded lair: a skull over crossed bones on a round iron boss."""
    S = 64
    p = Piece(S, S, seed=1403)
    c = S / 2
    ring = p.ring(c, c, 30, 25.5)
    p.add("iron", ring, p.bevel(ring, 2.0, 2.2), raise_by=1.0)
    core = p.ellipse(c, c, 25.5)
    p.add("oxblood", core, p.dome(core, 3.0))
    O.emboss(p, "skull-crossed-bones", c, c, 40, "bone", depth=1.2, raise_by=1.5)
    save(p.render(shadow=(0.8, 1.6, 2, 0.8)), "mark_lair")


# --- buttons --------------------------------------------------------------------


def _button(state, seed=201):
    W, H, E = 192, 76, 6
    PER = 64
    M = 64
    p = Piece(W, H, seed=seed, period=(PER, 32), origin=(M, 22))
    slab = p.cut(E, E, W - E, H - E, 9)
    inner_e = E + 3.5
    face = p.cut(inner_e, inner_e, W - inner_e, H - inner_e, 7.5)
    p.add("iron", slab, p.bevel(slab, 2.0, 1.8, "round"), raise_by=0.6)
    if state == "pressed":
        p.lift(face, -p.bevel(face, 8, 2.6, "round"))
    elif state == "disabled":
        p.lift(face, p.bevel(face, 9, 0.9, "round"))
    else:
        p.lift(face, p.bevel(face, 9, 2.4, "round"))
    p.hammer(face, 0.8)
    if state != "disabled":
        p.scratches(face, count=10, length=(4, 16), depth=0.25)
    # a line cut just inside the face, where the light lives when the button is lit
    groove = _inset(p, face, 4.2, 1.2)
    p.engrave(groove, depth=0.7, width=1.2, dirt=0.65)
    if state == "hover":
        p.add_glow(groove, F.GLOW, radius=0.8, strength=1.1)
        p.add_glow(groove, F.GLOW, radius=4, strength=0.45)
        yy = np.linspace(0, 1, p.H, dtype=np.float32)[:, None]
        p.add_glow(face * yy ** 4, F.GLOW, radius=5, strength=0.22)
    if state == "disabled":
        p.paint((0.015, 0.015, 0.018), slab * 0.5)
    img = p.render(shadow=(0.8, 1.5, 2.5, 0.6) if state != "pressed" else (0.4, 0.8, 1.5, 0.45),
                   wear=0.25 if state == "disabled" else (1.25 if state == "hover" else 1.0))
    save(img, "button_" + state, margin=[24, 16, 24, 16], expand=[3, 3, 3, 3],
         content=[14, 7 if state != "pressed" else 8, 14, 7 if state != "pressed" else 6])


@group("buttons")
def buttons():
    for st in ("normal", "hover", "pressed", "disabled"):
        _button(st)


def _primary(state):
    """The one big action on a screen: a pointed plaque rimmed in brass, its face dark
    enamel that an ember lights from below."""
    W, H = 256, 96
    p = Piece(W, H, seed=301)
    pt = 18
    E = 6

    def plaque(e):
        return [(E + e, H / 2), (E + pt + e, E + e), (W - E - pt - e, E + e), (W - E - e, H / 2),
                (W - E - pt - e, H - E - e), (E + pt + e, H - E - e)]

    outer = p.poly(plaque(0))
    mid = p.poly(plaque(5))
    inner = p.poly(plaque(9))
    ring = np.clip(outer - mid, 0, 1)
    p.add("brass" if state != "disabled" else "iron", ring, p.bevel(ring, 2.5, 3), raise_by=1.5)
    band = np.clip(mid - inner, 0, 1)
    p.add("iron", band, p.bevel(band, 1.5, 1))
    lac = inner
    hp = -p.bevel(lac, 8, 2.5) if state == "pressed" else p.bevel(lac, 10, 2.2)
    p.add(F.PRIMARY if state != "disabled" else "iron", lac, hp * 0.6)
    if F.FACTION == "orks" and state != "disabled":
        # the Orks' main button: bare scrap between two painted ends
        mid_x0, mid_x1 = E + 9 + pt + 14, W - E - 9 - pt - 14
        bare = p.rect(mid_x0, 0, mid_x1, H) * lac
        p.add("iron", bare, None, raise_by=-0.4)
        stripes = p.lines([[(k, -10), (k + 70, H + 10)] for k in range(-40, int(mid_x0) + 10, 15)] +
                          [[(k, -10), (k + 70, H + 10)] for k in range(int(mid_x1) - 70, W + 40, 15)], 6) * lac * (1 - bare)
        if (F.PAINT or "hazard") == "hazard":
            p.paint((0.02, 0.018, 0.015), stripes * 0.88)
    p.hammer(lac, 0.4)
    if state != "disabled":
        p.cracks(lac, count=4, length=(10, 30), depth=0.35, seed=2)
    yy = np.linspace(0, 1, p.H, dtype=np.float32)[:, None]
    glow = {"normal": 0.16, "hover": 0.6, "pressed": 0.08, "disabled": 0.0}[state]
    if glow:
        p.add_glow(lac * yy ** 2.2, F.GLOW, radius=8, strength=glow)
    if state == "hover":
        p.add_glow(band, F.GLOW, radius=1.0, strength=0.7)
    if state == "disabled":
        p.paint((0.02, 0.02, 0.022), lac * 0.5)
    for sx in (0, 1):
        x = E + pt * 0.55 if sx == 0 else W - E - pt * 0.55
        O.rivet(p, x, H / 2, 4.2)
    img = p.render(shadow=(1, 2, 3, 0.65), glow_under=(F.GLOW, 9, 0.3 * glow) if state == "hover" else None,
                   wear=0.3 if state == "disabled" else 1.0)
    save(img, "primary_" + state, margin=[22, 18, 22, 18], expand=[3, 3, 3, 3], content=[30, 9, 30, 9])


@group("buttons")
def primary_buttons():
    for st in ("normal", "hover", "pressed", "disabled"):
        _primary(st)


# --- more frames ------------------------------------------------------------------


@group("frames")
def frame_well():
    """A recessed well: inputs, slots, the treasury's numbers."""
    T, M, PER = 96, 20, 56
    p = Piece(T, T, seed=104, period=(PER, PER), origin=(M, M))
    rim = p.frame(2, 2, T - 2, T - 2, 3, r=3)
    p.add("iron", rim, p.bevel(rim, 1.4, 1.5), raise_by=0.8)
    floor = p.rect(5, 5, T - 5, T - 5, r=2)
    p.add("well", floor, -p.bevel(floor, 7, 3.2, "round"))
    p.hammer(floor, 0.35, seed=5)
    d = p.dist(floor)
    p.paint((0, 0, 0), floor * (1 - np.clip(d / 9, 0, 1)) ** 2 * 0.6)
    img = p.render(shadow=None)
    save(img, "frame_well", margin=[10] * 4, content=[8, 4, 8, 4])


def _overlay_frame(name, T, M, band, mat, fillet_mat, corner, seed, shade=9, content=None):
    """A frame drawn over a picture: transparent inside, with a soft shadow on the picture."""
    PER = T - 2 * M
    p = Piece(T, T, seed=seed, period=(PER, PER), origin=(M, M))
    outer = p.frame(1, 1, T - 1, T - 1, 2.5, r=2)
    p.add("iron", outer, p.bevel(outer, 1.2, 1.4), raise_by=0.8)
    b0 = 3.5
    bandm = p.frame(b0, b0, T - b0, T - b0, band)
    p.add(mat, bandm, p.bevel(bandm, band * 0.35, band * 0.3, "round"))
    p.hammer(bandm, 0.6)
    f0 = b0 + band
    fil = p.frame(f0, f0, T - f0, T - f0, 2)
    p.add(fillet_mat, fil, p.bevel(fil, 1, 1.0), raise_by=0.4)
    inside = p.rect(f0 + 2, f0 + 2, T - f0 - 2, T - f0 - 2)
    d = p.dist(inside)
    p.paint((0, 0, 0), inside * (1 - np.clip(d / shade, 0, 1)) ** 1.8 * 0.75)
    for x, y, dx, dy in _four(T, b0 + band / 2):
        if corner == "boss":
            # a square boss set on its point, a stone in it
            r = band * 1.25
            boss = p.poly([(x - r, y), (x, y - r), (x + r, y), (x, y + r)])
            p.add("iron", boss, p.bevel(boss, r * 0.5, r * 0.4, "round"), raise_by=1.4)
            O.gem(p, x, y, band * 0.36, F.GEM, prongs=False)
        else:
            O.rivet(p, x, y, band * 0.42)
    img = p.render(shadow=None)
    save(img, name, margin=[M // 2] * 4, content=content or [int(f0 // 2) + 1] * 4)


@group("frames")
def frame_portrait():
    _overlay_frame("frame_portrait", 160, 28, 8, "brass", "iron", "boss", 105, shade=12)


@group("frames")
def frame_unit():
    _overlay_frame("frame_unit", 96, 14, 4, "iron", trim(), "rivet", 106, shade=7)


@group("frames")
def frame_map():
    """Around the map: an iron frame whose inside shades the edge of the map."""
    T, M, PER = 288, 72, 144
    p = Piece(T, T, seed=107, period=(PER, PER), origin=(M, M))
    band = p.frame(0, 0, T, T, 18)
    p.add("iron", band, p.bevel(band, 5, 3, "round"))
    p.hammer(band, 1.0)
    p.scratches(band, 30)
    fil = p.frame(18, 18, T - 18, T - 18, 3.5)
    p.add(trim(), fil, p.bevel(fil, 1.7, 1.8), raise_by=0.6)
    inside = p.rect(21.5, 21.5, T - 21.5, T - 21.5)
    d = p.dist(inside)
    p.paint((0.004, 0.005, 0.006), inside * (1 - np.clip(d / 46, 0, 1)) ** 1.7 * 0.88)
    for x, y, dx, dy in _four(T, 9):
        boss = p.poly([(x - 15, y - 15), (x + 15, y - 15), (x + 15, y + 15), (x - 15, y + 15)])
        p.add("iron", boss, p.bevel(boss, 4, 3, "round"), raise_by=1.4)
        O.bolt(p, x, y, 6.5, turn=0.3)
    x = M + PER * 0.5
    O.rivets(p, [(x, 9), (x, T - 9), (9, x), (T - 9, x)], 3.4)
    img = p.render(shadow=None)
    save(img, "frame_map", margin=[M // 2] * 4, content=[11] * 4)


@group("frames")
def parchment():
    """A sheet of old vellum, darkened with soot and burnt at its edges, for story texts and reports."""
    T, M, PER = 448, 96, 256
    p = Piece(T, T, seed=108, period=(PER, PER), origin=(M, M))
    yy, xx = np.mgrid[0:p.H, 0:p.W].astype(np.float32) / F.SS
    d = np.minimum(np.minimum(xx, yy), np.minimum(T - xx, T - yy))
    n = p.noise(beta=1.4, seed=31)
    edge = (d > 5 + n * 22).astype(np.float32)
    edge = _smooth(edge)
    p.add("parchment", edge, p.bevel(edge, 10, 1.2, "smooth"))
    p.hammer(edge, 0.6, seed=12)
    de = p.dist(edge)
    burn = (1 - np.clip(de / 30, 0, 1)) ** 2
    p.paint((0.16, 0.1, 0.05), edge * burn * 0.6)
    p.paint((0.03, 0.02, 0.012), edge * (1 - np.clip(de / 6, 0, 1)) * 0.88)
    stains = p.noise(beta=2.4, seed=33)
    p.paint((0.34, 0.24, 0.13), edge * np.clip((stains - 0.62) * 3, 0, 1) * 0.3)
    img = p.render(shadow=(1.5, 3, 5, 0.7), cast=False)
    save(img, "parchment", margin=[M // 2] * 4, content=[40, 34, 40, 34])


def _smooth(m):
    return np.clip(ndimage.gaussian_filter(m, 0.8), 0, 1)


# --- more buttons ----------------------------------------------------------------


def _menu(state):
    """The title menu's button: a long slab of iron, a skull on a boss at its left end
    whose sockets light when the mouse is on it."""
    W, H = 352, 88
    # the tiled middle is 128 px (two noise periods) from x 160; the skull and its glow stay in the left cap
    p = Piece(W, H, seed=401, period=(64, 32), origin=(160, 28))
    E = 6
    body = p.poly([(E + 30, E + 4), (W - E - 22, E + 4), (W - E, H / 2), (W - E - 22, H - E - 4), (E + 30, H - E - 4)])
    inner = p.poly([(E + 30, E + 8), (W - E - 24, E + 8), (W - E - 6, H / 2), (W - E - 24, H - E - 8), (E + 30, H - E - 8)])
    p.add("iron", body, p.bevel(body, 2.0, 1.8), raise_by=0.6)
    p.lift(inner, p.bevel(inner, 10, 2.4) if state != "pressed" else -p.bevel(inner, 8, 2.0))
    p.hammer(inner, 0.8)
    p.scratches(inner, count=14, length=(6, 24), depth=0.25)
    groove = _inset(p, inner, 4.5, 1.2)
    p.engrave(groove, depth=0.7, width=1.2, dirt=0.65)
    if state == "hover":
        xs = np.arange(p.W, dtype=np.float32)[None, :] / F.SS
        xx = np.clip(1 - xs / 150, 0, 1)
        p.add_glow(inner * xx ** 2, F.GLOW, radius=8, strength=0.5)
        p.add_glow(groove, F.GLOW, radius=0.8, strength=0.9)
    if state == "disabled":
        p.paint((0.015, 0.015, 0.018), inner * 0.5)
    bx, by = E + 30, H / 2
    boss = p.ellipse(bx, by, 30)
    p.level(boss, 1.5)
    p.add("iron", boss, p.bevel(boss, 8, 4))
    ring = p.ring(bx, by, 30, 26)
    p.add("brass" if state != "disabled" else "iron", ring, p.bevel(ring, 2, 2.2), raise_by=1.5, wear=0.4)
    pit = p.ellipse(bx, by, 26)
    p.add("well", pit, -p.bevel(pit, 9, 2.4, "round"))
    O.skull(p, bx, by + 1, 44, mat="bone" if state != "disabled" else "iron", raise_by=2.5,
            glow=(F.GLOW, 1.3) if state == "hover" else None)
    img = p.render(shadow=(1, 2, 3, 0.65), wear=0.3 if state == "disabled" else 1.0)
    save(img, "menu_" + state, margin=[80, 18, 32, 18], expand=[3, 3, 3, 3], content=[48, 6, 24, 6])


@group("buttons")
def menu_buttons():
    for st in ("normal", "hover", "pressed", "disabled"):
        _menu(st)


def _round(state):
    """A round button for an icon: an iron ring of rivets round a dark boss."""
    S = 104
    p = Piece(S, S, seed=501)
    c = S / 2
    outer = p.ring(c, c, 48, 42.5)
    p.add("iron", outer, p.bevel(outer, 2.6, 2.8), raise_by=1.2)
    band = p.ring(c, c, 42.5, 36)
    p.add("iron", band, p.bevel(band, 2, 1.2))
    O.rivets(p, [(c + math.cos(a) * 39.3, c + math.sin(a) * 39.3) for a in np.linspace(0, math.tau, 9)[:-1] + math.pi / 8], 2.0)
    fil = p.ring(c, c, 36, 33.5)
    p.add(trim(), fil, p.bevel(fil, 1.2, 1.2), raise_by=0.5)
    core = p.ellipse(c, c, 33.5)
    if state == "pressed":
        p.add("well", core, -p.bevel(core, 12, 3))
    else:
        p.add("plate", core, p.dome(core, 4))
    p.hammer(core, 0.5)
    if state == "hover":
        yy = np.linspace(0, 1, p.H, dtype=np.float32)[:, None]
        p.add_glow(core * yy ** 2, F.GLOW, radius=6, strength=0.5)
        p.add_glow(fil, F.GLOW, radius=1.0, strength=0.6)
    img = p.render(shadow=(1, 2, 3, 0.65), wear=1.25 if state == "hover" else 1.0)
    save(img, "round_" + state)


@group("buttons")
def round_buttons():
    for st in ("normal", "hover", "pressed"):
        _round(st)


# --- controls --------------------------------------------------------------------


@group("controls")
def checks():
    for on in (False, True):
        S = 44
        p = Piece(S, S, seed=601)
        rim = p.cut(3, 3, S - 3, S - 3, 5)
        floor = p.cut(6, 6, S - 6, S - 6, 3.5)
        p.add("iron", np.clip(rim - floor, 0, 1), p.bevel(np.clip(rim - floor, 0, 1), 1.4, 1.5), raise_by=0.6)
        p.add("well", floor, -p.bevel(floor, 6, 2.5))
        if on:
            mark = p.poly([(11, 22), (17, 16), (21, 21), (32, 8), (38, 14), (21, 34)])
            p.add("bone", mark, p.bevel(mark, 2.2, 2.6), raise_by=2.5)
        img = p.render(shadow=(0.6, 1.2, 1.5, 0.55))
        save(img, "check_" + ("on" if on else "off"))


@group("controls")
def arrows():
    for name, flip in (("arrow_down", False), ("arrow_up", True)):
        S = 32
        p = Piece(S, S, seed=602)
        pts = [(6, 11), (26, 11), (16, 23)]
        if flip:
            pts = [(x, S - y) for x, y in pts]
        m = p.poly(pts)
        p.add("bone", m, p.bevel(m, 3, 2.6), raise_by=0.5)
        img = p.render(shadow=(0.6, 1.2, 1.2, 0.65))
        save(img, name)


@group("controls")
def knob():
    S = 40
    p = Piece(S, S, seed=603)
    m = p.poly([(S / 2 + math.cos(k * math.tau / 8 + 0.39) * 15.5, S / 2 + math.sin(k * math.tau / 8 + 0.39) * 15.5) for k in range(8)])
    p.add("iron", m, p.bevel(m, 6, 4.5, "round"))
    O.gem(p, S / 2, S / 2, 4.6, F.GEM, prongs=False)
    img = p.render(shadow=(0.8, 1.6, 2, 0.65))
    save(img, "knob")


@group("controls")
def bars():
    W, H = 128, 28
    p = Piece(W, H, seed=604, period=(64, 8), origin=(32, 10))
    rim = p.rect(1, 1, W - 1, H - 1, r=4)
    floor = p.rect(4, 4, W - 4, H - 4, r=2)
    ring = np.clip(rim - floor, 0, 1)
    p.add("iron", ring, p.bevel(ring, 1.2, 1.3), raise_by=0.6)
    p.add("well", floor, -p.bevel(floor, 5, 2.5))
    d = p.dist(floor)
    p.paint((0, 0, 0), floor * (1 - np.clip(d / 6, 0, 1)) ** 2 * 0.55)
    save(p.render(shadow=None), "bar_track", margin=[8, 6, 8, 6], content=[4, 3, 4, 3])
    # fill: a pale glossy enamel strip, tinted in the game
    p = Piece(W, H, seed=605, period=(64, 8), origin=(32, 10))
    m = p.rect(4, 4, W - 4, H - 4, r=2)
    p.add("pearl", m, p.bevel(m, 6, 2.4, "round"))
    yy = np.linspace(0, 1, p.H, dtype=np.float32)[:, None]
    p.paint((1, 1, 1), m * np.clip(1 - np.abs(yy - 0.33) * 7, 0, 1) * 0.3)
    p.paint((0.2, 0.2, 0.2), m * np.clip((yy - 0.6) * 3.0, 0, 1) * 0.5)
    save(p.render(shadow=None, cast=False, wear=0.0), "bar_fill", margin=[8, 6, 8, 6], content=[0, 0, 0, 0])


@group("controls")
def gauges():
    """The gauges for XP, march and power points (decision 0053): a glass channel in an iron
    body bolted at both ends, an enamel fill tinted in the game, and the glass's shine over it."""
    W, H = 256, 44
    PER = 64
    p = Piece(W, H, seed=611, period=(PER, 8), origin=(64, 18))
    rim = p.cut(2, 3, W - 2, H - 3, 10)
    chan = p.rect(10, 9, W - 10, H - 9, r=6)
    ring = np.clip(rim - chan, 0, 1)
    p.add("iron", ring, p.bevel(ring, 3, 2.4, "round"), raise_by=0.8)
    p.hammer(ring, 0.7)
    lip = np.clip(chan - p.rect(12, 11, W - 12, H - 11, r=5), 0, 1)
    p.add(trim(), lip, p.bevel(lip, 1.0, 1.0), raise_by=0.4)
    floor = p.rect(12, 11, W - 12, H - 11, r=5)
    p.add("well", floor, -p.bevel(floor, 6, 3.0))
    d = p.dist(floor)
    p.paint((0, 0, 0), floor * (1 - np.clip(d / 7, 0, 1)) ** 2 * 0.65)
    # the capped ends: a bolt at each end
    for x in (12.5, W - 12.5):
        cap = p.cut(x - 10.5, H / 2 - 13, x + 10.5, H / 2 + 13, 6)
        p.add("iron", cap, p.bevel(cap, 3, 2.6, "round"), raise_by=1.6)
        O.bolt(p, x, H / 2, 5.0, turn=0.5)
    save(p.render(shadow=(0.6, 1.4, 2, 0.65)), "gauge_track", margin=[18, 11, 18, 11], content=[12, 6, 12, 6])
    # the fill: near-white enamel, tinted in the game, lit from above, a bright meniscus on top;
    # only the enamel, so it fills the channel the game gives it
    FH = 24
    p = Piece(W, FH, seed=612, period=(PER, 8), origin=(64, 8))
    m = p.rect(0, 0, W, FH, r=5)
    p.add("pearl", m, p.bevel(m, 7, 2.6, "round"))
    yy = np.linspace(0, 1, p.H, dtype=np.float32)[:, None]
    p.paint((1, 1, 1), m * np.clip(1 - np.abs(yy - 0.3) * 6, 0, 1) * 0.4)
    p.paint((0.16, 0.16, 0.16), m * np.clip((yy - 0.55) * 3.0, 0, 1) * 0.65)
    save(p.render(shadow=None, cast=False, wear=0.0), "gauge_fill", margin=[8, 5, 8, 5], content=[0, 0, 0, 0])
    # the glass: a shine across the top of the channel and a faint reflection below
    p = Piece(W, H, seed=613, period=(PER, 8), origin=(64, 18))
    band = p.rect(14, 12, W - 14, 18, r=3)
    p.paint((0.9, 0.94, 1.0), band * 0.16)
    low = p.rect(18, H - 16, W - 18, H - 13, r=2)
    p.paint((0.9, 0.94, 1.0), low * 0.06)
    img = p.render(shadow=None, cast=False)
    save(img, "gauge_glass", margin=[18, 11, 18, 11], content=[0, 0, 0, 0])


@group("controls")
def scroll():
    W, H = 28, 128
    p = Piece(W, H, seed=606, period=(8, 64), origin=(10, 32))
    floor = p.rect(6, 2, W - 6, H - 2, r=4)
    p.add("well", floor, -p.bevel(floor, 4, 2))
    save(p.render(shadow=None), "scroll_track", margin=[6, 12, 6, 12], content=[2, 2, 2, 2])
    for st in ("normal", "hover"):
        p = Piece(W, H, seed=607, period=(8, 64), origin=(10, 32))
        cap = p.cut(4, 3, W - 4, H - 3, 5)
        p.add("iron", cap, p.bevel(cap, 3, 2.4), raise_by=0.8)
        ridge = p.rect(W / 2 - 1.2, 12, W / 2 + 1.2, H - 12, r=1)
        p.add("brass" if st == "hover" else "iron", ridge, p.bevel(ridge, 1.2, 1.2), raise_by=0.6)
        if st == "hover":
            p.add_glow(ridge, F.GLOW, radius=1.5, strength=0.5)
        save(p.render(shadow=(0.5, 1, 1.2, 0.55), wear=1.3 if st == "hover" else 1.0), "scroll_grabber_" + st,
             margin=[6, 14, 6, 14], content=[2, 2, 2, 2])


# --- decoration -----------------------------------------------------------------


@group("decor")
def dividers():
    W, H = 512, 28
    p = Piece(W, H, seed=701)
    xx = np.linspace(0, 1, p.W, dtype=np.float32)[None, :]
    c = H / 2
    rod = p.rect(0, c - 1.6, W, c + 1.6)
    thin = np.clip(p.rect(0, c - 5.5, W, c - 4.5) + p.rect(0, c + 4.5, W, c + 5.5), 0, 1)
    p.add("iron", rod * (xx > 0.02), p.bevel(rod, 1.2, 1.4), raise_by=0.6)
    p.add(trim(), thin * (xx > 0.4), p.bevel(thin, 0.5, 0.5))
    img = p.render(shadow=(0.6, 1.2, 1.5, 0.6), wear=1.6)
    a = np.asarray(img).astype(np.float32)
    fade = np.clip(np.linspace(0, 1, img.width) * 1.8, 0, 1) ** 1.4
    a[..., 3] *= fade[None, :]
    save(Image.fromarray(a.astype(np.uint8), "RGBA"), "divider_line")
    # the knot in the middle: a boss set on its point between two spikes
    W, H = 96, 40
    p = Piece(W, H, seed=702)
    cx, cy = W / 2, H / 2
    O.spikes(p, [(cx - 15, cy, math.pi), (cx + 15, cy, 0.0)], 30, 9, "iron", raise_by=0.4)
    dia = p.poly([(cx - 17, cy), (cx, cy - 15), (cx + 17, cy), (cx, cy + 15)])
    p.add("iron", dia, p.bevel(dia, 5, 4.0), raise_by=1.2)
    p.engrave(_inset(p, dia, 3.2, 1.0), 0.6, 1.0, 0.6)
    O.gem(p, cx, cy, 4.4, F.GEM, prongs=False)
    save(p.render(shadow=(0.6, 1.2, 1.5, 0.65)), "divider_knot")


def _plaque(p, ox, oy, W, H):
    """A name plate W x H saved px with its corner at (ox, oy): a plaque of iron rimmed in
    brass, a stone on each of its points."""
    E = 8
    pt = 26

    def plaque(e):
        return [(ox + E + e, oy + H / 2), (ox + E + pt + e * 0.6, oy + E + e), (ox + W - E - pt - e * 0.6, oy + E + e), (ox + W - E - e, oy + H / 2),
                (ox + W - E - pt - e * 0.6, oy + H - E - e), (ox + E + pt + e * 0.6, oy + H - E - e)]

    outer = p.poly(plaque(0))
    p.level(outer)
    mid = p.poly(plaque(5))
    inner = p.poly(plaque(9))
    ring = np.clip(outer - mid, 0, 1)
    p.add("brass", ring, p.bevel(ring, 2.5, 3), raise_by=3.0, wear=0.3)
    band = np.clip(mid - inner, 0, 1)
    p.add("iron", band, p.bevel(band, 1.5, 1), raise_by=1.5)
    p.add("iron", inner, p.bevel(inner, 12, 2.4), raise_by=1.5)
    p.hammer(inner, 0.8)
    p.scratches(inner, count=16, length=(6, 26), depth=0.25)
    fil = np.clip(p.poly(plaque(12.5)) - p.poly(plaque(14)), 0, 1)
    if F.PAINT and F.FACTION != "orks":
        p.add(trim(), fil, p.bevel(fil, 0.7, 0.6), raise_by=0.3, wear=0.4)
    else:
        p.engrave(fil, 0.6, 1.0, 0.6)
    for sx in (0, 1):
        x = ox + E + 5 if sx == 0 else ox + W - E - 5
        boss = p.poly([(x - 10, oy + H / 2), (x, oy + H / 2 - 10), (x + 10, oy + H / 2), (x, oy + H / 2 + 10)])
        p.add("iron", boss, p.bevel(boss, 4, 3.4), raise_by=3.6)
        O.gem(p, x, oy + H / 2, 3.6, F.GEM, prongs=False)


@group("decor")
def title_plaque():
    """A name plate: the tag over a building in the stronghold."""
    W, H = 384, 104
    p = Piece(W, H, seed=703, period=(128, 32), origin=(128, 36))
    _plaque(p, 0, 0, W, H)
    save(p.render(shadow=(1, 2, 3, 0.7)), "title_plaque", margin=[24, 20, 24, 20], expand=[4, 4, 4, 4], content=[40, 8, 40, 8])


@group("decor")
def title_crown():
    """A window's title: the name plate between two wings, astride the window's top edge.
    The wings lie outside the plate's box, so a title is as wide as it was."""
    WING, EX = 150, 18          # saved px of wing either side, and of room above and below the plate
    PW, PH, PER, M = 384, 104, 128, 128
    W, H = PW + 2 * WING, PH + 2 * EX
    p = Piece(W, H, seed=708, period=(PER, 32), origin=(WING + M, EX + 36))
    cy = H / 2
    f = F.FACTION
    x0, x1 = WING + 8, W - WING - 8      # the plate's points
    if f == "orks":
        # no wings for Orks: jagged plates of scrap bolted on behind the plate, daubed in the clan's paint
        for side in (-1, 1):
            root = x0 + 16 if side < 0 else x1 - 16
            for k in range(3):
                a = root + side * (k * 40)
                b = a + side * (58 - k * 4)
                y_top = cy - 30 + k * 7
                y_bot = cy + 26 - k * 5
                plate = p.poly([(a, y_top), (b, y_top + 8 + k * 3), (b + side * 12, cy + 2), (b - side * 4, y_bot - 6), (a, y_bot)])
                p.add("iron", plate, p.bevel(plate, 5, 3.0, "round"), raise_by=1.6 - k * 0.5)
                p.hammer(plate, 1.4, seed=50 + k)
                if k == 1:
                    _ork_paint(p, plate * p.rect(min(a, b) + 6, y_top + 8, max(a, b) - 6, y_bot - 8), a, cy)
                O.bolt(p, a + side * 14, cy - 14 + k * 6, 3.6, turn=0.4 * k)
                O.bolt(p, a + side * 34, cy + 12 - k * 4, 3.6, turn=0.9 + k)
    elif f == "chaos":
        O.wings(p, W / 2, cy, WING * 0.98, mat="iron", kind="bat-wing", gap=(x1 - x0) / 2 - 30, raise_by=0.4, lift=-10, turn=0.95)
    else:
        O.aquila_wings(p, W / 2, cy, (x1 - x0) / 2 - 22, WING + 12, 74, feathers=5, raise_by=0.4, sweep=12)
    _plaque(p, WING, EX, PW, PH)
    save(p.render(shadow=(1, 2, 3, 0.7)), "title_crown", margin=[(WING + 48) // 2, 26, (WING + 48) // 2, 26],
         expand=[WING // 2 + 4, EX // 2 + 4, WING // 2 + 4, EX // 2 + 4], content=[40, 8, 40, 8])


@group("decor")
def crest():
    """What crowns the map's side panel: the side's sign between wings, under an iron halo."""
    W, H = 520, 200
    p = Piece(W, H, seed=704)
    cx, cy = W / 2, H * 0.5
    f = F.FACTION
    if f == "orks":
        # crossed choppas behind a slab of scrap, the Ork's face bolted on, a stripe of clan paint under it
        O.emboss(p, "crossed-axes", cx, cy - 4, 190, "steel", depth=1.0, raise_by=0.3)
        for side in (-1, 1):
            for k in range(2):
                x0 = cx + side * (58 + k * 54)
                y0 = cy - 22 + k * 12
                plate = p.poly([(x0, y0), (x0 + side * 60, y0 - 6 + k * 4), (x0 + side * 54, y0 + 40 - k * 6), (x0 + side * 4, y0 + 46 - k * 4)])
                p.add("iron", plate, p.bevel(plate, 5, 3, "round"), raise_by=1.0 + k * 0.4)
                p.hammer(plate, 1.2, seed=40 + k)
                O.bolt(p, x0 + side * 12, y0 + 10, 3.6, turn=0.3 * k)
                O.bolt(p, x0 + side * 46, y0 + 6 + k * 2, 3.6, turn=0.9)
        stripe = p.rect(cx - 74, cy + 52, cx + 74, cy + 68)
        _ork_paint(p, stripe, cx, cy + 60)
        O.ork(p, cx, cy - 6, 132, mat="iron", eyes=F.GLOW, raise_by=3.0)
        save(p.render(shadow=(1.5, 3, 4, 0.7)), "crest")
        return
    if f == "chaos":
        O.wings(p, cx, cy, 176, mat="iron", kind="bat-wing", gap=22, raise_by=0.5, lift=-50, turn=0.35)
    else:
        O.aquila_wings(p, cx, cy - 6, 34, 216, 92, feathers=6, raise_by=0.5, sweep=34, droop=0.13)
    # the iron halo behind the sign: spikes over its upper half
    O.halo(p, cx, cy, 54, "iron", points=9, length=24, raise_by=2.0, arc=(math.pi * 1.04, math.pi * 1.96))
    disc = p.ellipse(cx, cy, 47)
    p.level(disc, 2.0)
    p.add("iron", disc, p.bevel(disc, 8, 4), raise_by=1.0)
    fil = p.ring(cx, cy, 47, 43.5)
    p.add(trim(), fil, p.bevel(fil, 1.6, 1.5), raise_by=0.6, wear=0.4)
    pit = p.ellipse(cx, cy, 43.5)
    p.add("well", pit, -p.bevel(pit, 14, 3.0, "round"))
    if f == "sororitas":
        O.fleur(p, cx, cy + 1, 78, raise_by=3.0)
    elif f == "chaos":
        O.chaos_star(p, cx, cy, 44, raise_by=2.4)
        O.skull(p, cx, cy, 44, kind="daemon-skull", raise_by=3.0, glow=(F.GLOW, 0.9), cracked=False)
    else:
        O.skull(p, cx, cy + 2, 82, raise_by=3.0, glow=(F.GLOW, 0.7 if f else 0.45))
    O.gem(p, cx, cy + 58, 6, F.GEM)
    save(p.render(shadow=(1.5, 3, 4, 0.7)), "crest")


@group("decor")
def purity_seal():
    W, H = 220, 340
    p = Piece(W, H, seed=705)
    cx, cy = W / 2, 92
    strips = []
    inks = []
    for k, (ang, L) in enumerate(((-0.16, 220), (0.02, 236), (0.19, 214))):
        x0 = cx + (k - 1) * 30
        pts = []
        wv = 15
        for i in range(21):
            t = i / 20
            x = x0 + math.sin(ang) * L * t + math.sin(t * 5 + k) * 4
            y = cy + 20 + math.cos(ang) * L * t
            pts.append((x, y))
        left = [(x - wv, y) for x, y in pts]
        right = [(x + wv, y) for x, y in pts]
        tail = [(pts[-1][0] - wv, pts[-1][1]), (pts[-1][0], pts[-1][1] - 14), (pts[-1][0] + wv, pts[-1][1])]
        strips.append(left + tail[1:2] + right[::-1])
        for j in range(5, 19, 2):
            x, y = pts[j]
            inks.append([(x - wv + 5, y), (x + wv - 5 - (j % 3) * 4, y)])
    sm = p.polys(strips)
    p.add("parchment", sm, p.bevel(sm, 5, 1.4, "smooth"))
    ink = p.lines(inks, 1.6) * sm
    p.paint((0.1, 0.06, 0.03), ink * 0.85)
    n = p.noise(beta=1.8, seed=41)
    disc = p.ellipse(cx, cy, 70)
    d = p.dist(disc)
    blob = (d > n * 10).astype(np.float32)
    blob = _smooth(blob)
    p.add("wax", blob, p.bevel(blob, 16, 7, "round"))
    dip = p.ellipse(cx, cy, 50)
    p.lift(dip, -p.bevel(dip, 6, 4))
    sk = p.glyph("death-skull", cx, cy, 74)
    p.lift(sk * blob, p.bevel(sk, 3.5, 3.2, "round"))
    rim = p.ring(cx, cy, 52, 49)
    p.engrave(rim, 0.8, 1.2, 0.4)
    save(p.render(shadow=(2, 4, 5, 0.65)), "purity_seal")


@group("decor")
def pips():
    """The days of the week: a live coal for a day that has come, a dead stud for one that has not."""
    for on in (False, True):
        S = 32
        p = Piece(S, S, seed=706)
        seat = p.poly([(S / 2 - 10, S / 2), (S / 2, S / 2 - 10), (S / 2 + 10, S / 2), (S / 2, S / 2 + 10)])
        p.add("iron", seat, p.bevel(seat, 3, 2.0), raise_by=0.4)
        stone = p.ellipse(S / 2, S / 2, 5.4)
        if on:
            p.add("ember", stone, p.dome(stone, 3.5), raise_by=1.0)
            p.add_glow(stone, "#ff8a20", radius=3, strength=0.8)
        else:
            p.add("well", stone, -p.dome(stone, 1.5))
        save(p.render(shadow=(0.5, 1, 1.2, 0.65), glow_under=("#ff8a20", 4, 0.45) if on else None), "pip_" + ("on" if on else "off"))


@group("decor")
def medallion():
    """The round seat of a side's sign: iron, studded, dark inside."""
    S = 136
    p = Piece(S, S, seed=707)
    c = S / 2
    outer = p.ring(c, c, 64, 57)
    p.add("iron", outer, p.bevel(outer, 3.4, 3.6), raise_by=1.5)
    O.rivets(p, [(c + math.cos(a) * 60.5, c + math.sin(a) * 60.5) for a in np.linspace(0, math.tau, 17)[:-1]], 2.2)
    band = p.ring(c, c, 57, 50)
    p.add("iron", band, p.bevel(band, 2.5, 1.6))
    p.hammer(band, 0.7)
    fil = p.ring(c, c, 50, 47)
    p.add(trim(), fil, p.bevel(fil, 1.4, 1.4), raise_by=0.6)
    core = p.ellipse(c, c, 47)
    p.add("field", core, -p.bevel(core, 10, 2.5))
    d = p.dist(core)
    p.paint((0, 0, 0), core * (1 - np.clip(d / 12, 0, 1)) ** 2 * 0.65)
    save(p.render(shadow=(1, 2, 3, 0.65)), "medallion")


# --- the map screen's bars ---------------------------------------------------------


def _hud_bar(name, top):
    """The beams across the top and the foot of a screen: iron, riveted, a worn lip and a
    line of the second metal where they meet the picture."""
    W, H = 256, 128
    M = 64
    PER = 128
    p = Piece(W, H, seed=801 if top else 802, period=(PER, 48), origin=(M, 32))
    body_y0, body_y1 = (0, 104) if top else (24, 128)
    body = p.rect(0, body_y0, W, body_y1)
    p.add("iron", body, p.bevel(body, 6, 2.5, "round"))
    p.hammer(body, 1.0)
    p.scratches(body, 34)
    for fpos in (0.16, 0.84):
        y = body_y0 + (body_y1 - body_y0) * fpos
        p.engrave(p.rect(0, y, W, y + 1.2), 0.8, 1.2, 0.6)
    ry = body_y1 - 2 if top else body_y0 - 6
    lip = p.rect(0, ry, W, ry + 8)
    p.add("iron", lip, p.bevel(lip, 3, 3.0), raise_by=1.4)
    fy = ry + 8 if top else ry - 2.5
    fil = p.rect(0, fy, W, fy + 2.5)
    p.add(trim(), fil, p.bevel(fil, 1.2, 1.2), raise_by=0.5)
    studs = [(M + PER * k, ry + 4) for k in (0.25, 0.75)]
    O.rivets(p, studs, 2.6)
    img = p.render(shadow=(0, 3 if top else -3, 4, 0.85))
    save(img, name, margin=[32, 20, 32, 30] if top else [32, 30, 32, 20], expand=[0, 0, 0, 8] if top else [0, 8, 0, 0],
         content=[14, 6, 14, 6])


@group("hud")
def hud_bars():
    _hud_bar("bar_top", True)
    _hud_bar("bar_bottom", False)


# --- faction signs ----------------------------------------------------------------


@group("emblems")
def emblems():
    S = 200
    c = S / 2
    p = Piece(S, S, seed=901)
    O.emboss(p, "fleur-de-lys", c, c, 176, "gold", depth=1.3)
    save(_rimmed(p.render(shadow=None), 3.0), "emblems/sororitas")
    # the Imperialis: a skull between wings
    p = Piece(S, S, seed=902)
    O.wings(p, c, c, 92, mat="steel", gap=8, lift=-30)
    O.skull(p, c, c + 4, 96, raise_by=2.0)
    save(_rimmed(p.render(shadow=None), 3.0), "emblems/space_marines")
    p = Piece(S, S, seed=903)
    O.ork(p, c, c, 184, mat="scrap", eyes="#9ae02a")
    save(_rimmed(p.render(shadow=None), 3.0), "emblems/orks")
    p = Piece(S, S, seed=904)
    O.chaos_star(p, c, c, 90, mat="darkbrass")
    O.gem(p, c, c, 9, "garnet", setting="darkbrass", prongs=False)
    save(_rimmed(p.render(shadow=None), 3.0), "emblems/chaos")


# --- interface icons ---------------------------------------------------------------
# Raised from the glyphs in a material that says what they are: bone for what the
# interface does, steel for what a troop is, their own stuff for the resources. Saved
# 96 px, shown at 16 to 48 px, so each is rimmed in black to read on any ground.


def _rimmed(img, rim=2.5, shadow=True):
    """Puts a black rim `rim` saved px wide and a soft shadow under a picture."""
    top = np.asarray(img, np.float32) / 255.0
    a = top[..., 3]
    k = max(3, int(rim * 2) | 1)
    edge = ndimage.grey_dilation(a, size=(k, k))
    edge = np.clip(ndimage.gaussian_filter(edge, 0.7) * 1.5, 0, 1)
    under = edge * 0.95
    if shadow:
        sh = ndimage.shift(ndimage.gaussian_filter(a, rim * 0.9), (rim * 1.1, rim * 0.8), order=1, mode="constant") * 0.6
        under = np.clip(np.maximum(under, sh), 0, 1)
    ta = top[..., 3:4]
    out_a = ta + under[..., None] * (1 - ta)
    ink = np.array([0.012, 0.012, 0.014], np.float32)
    rgb = (top[..., :3] * ta + ink * under[..., None] * (1 - ta)) / np.maximum(out_a, 1e-6)
    out = np.dstack([rgb, out_a])
    return Image.fromarray((np.clip(out, 0, 1) * 255 + 0.5).astype(np.uint8), "RGBA")


def _icon(name, draw, seed=1000, size=96, rim=2.5):
    p = Piece(size, size, seed=seed)
    s = size / 100.0

    def P(x, y):
        return (x * s, y * s)

    draw(p, P, s)
    save(_rimmed(p.render(shadow=None), rim), "icons/" + name)


def _glyph(name, mat, scale=0.9, dx=0.0, dy=0.0, depth=1.0, glow=None, back=None):
    """An icon that is one glyph raised in one material."""
    def draw(p, P, s):
        m = O.emboss(p, name, (50 + dx) * s, (50 + dy) * s, 100 * s * scale, mat, depth=depth, back=back)
        if glow:
            p.add_glow(m, glow[0], radius=3 * s, strength=glow[1])
    return draw


def ic_next_hero(p, P, s):
    """A helm with a chevron: the next hero."""
    O.emboss(p, "barbute", 38 * s, 52 * s, 80 * s, "bone")
    a = p.poly([P(66, 26), P(78, 26), P(98, 50), P(78, 74), P(66, 74), P(86, 50)])
    p.add("bone", a, p.bevel(a, 3.2 * s, 2.8 * s), raise_by=1.0)


def ic_coin(p, P, s):
    """Requisition: a coin of tarnished brass struck with a skull."""
    coin = p.ellipse(*P(50, 50), 42 * s)
    p.add("brass", coin, p.bevel(coin, 6 * s, 3.5 * s))
    rim = p.ring(*P(50, 50), 35 * s, 32 * s)
    p.engrave(rim, 1.2 * s, 2 * s, 0.7)
    sk = p.glyph("death-skull", 50 * s, 51 * s, 50 * s)
    p.add("brass_bare", sk, p.bevel(sk, 2.2 * s, 2.4 * s), raise_by=0.8)


def ic_flame(p, P, s):
    """Promethium: fuel that burns."""
    m = O.emboss(p, "fire", 50 * s, 50 * s, 92 * s, "ember", depth=1.2)
    heart = (p.dist(m) > 5.5 * s).astype(np.float32)
    heart = ndimage.gaussian_filter(heart, 1.2 * SS)
    p.paint((1.0, 0.93, 0.66), heart * 0.75)
    p.add_glow(m, "#ff7a1a", radius=3 * s, strength=0.35)


def ic_heart(p, P, s):
    m = p.glyph("hearts", 50 * s, 51 * s, 90 * s)
    p.add("ruby", m, p.bevel(m, 10 * s, 7 * s), raise_by=0.5)


def ic_automate(p, P, s):
    """Cogs and a blade: the battle fights itself."""
    O.emboss(p, "gears", 46 * s, 54 * s, 84 * s, "bone")
    blade = p.poly([P(88, 6), P(95, 13), P(60, 48), P(53, 41)])
    p.add("steel", blade, p.bevel(blade, 2.5 * s, 2.5 * s), raise_by=3.0)


UI_ICONS = (
    ("end_turn", _glyph("hourglass", "bone", 0.88)), ("next_hero", ic_next_hero), ("stronghold", _glyph("white-tower", "bone", 0.92)),
    ("hero", _glyph("barbute", "bone", 0.92)), ("save", _glyph("quill-ink", "bone", 0.92)),
    ("load", _glyph("scroll-unfurled", "bone", 0.92)), ("menu", _glyph("exit-door", "bone", 0.9)),
    ("settings", _glyph("cog", "bone", 0.92)), ("wait", _glyph("sands-of-time", "bone", 0.9)),
    ("defend", _glyph("bordered-shield", "steel", 0.92)), ("power", _glyph("beveled-star", "bone", 0.96)),
    ("automate", ic_automate), ("speed", _glyph("sprint", "steel", 0.94)), ("close", _glyph("cross-mark", "bone", 0.86)),
)


@group("icons")
def icons():
    for name, fn in UI_ICONS:
        _icon(name, fn)


@group("book_icons")
def book_icons():
    for name, fn in (("codex", _glyph("book-cover", "bone", 0.94)), ("spellbook", _glyph("spell-book", "bone", 0.94))):
        _icon(name, fn)


@group("icons")
def stat_icons():
    for name, fn in (("req", ic_coin), ("teef", _glyph("ivory-tusks", "ivory", 0.94, depth=1.3)), ("prom", ic_flame),
                     ("relics", _glyph("skull-in-jar", "bone", 0.94)), ("attack", _glyph("crossed-swords", "steel", 0.94)),
                     ("defense", _glyph("templar-shield", "steel", 0.92)), ("health", ic_heart),
                     ("damage", _glyph("broadsword", "steel", 0.96)), ("move", _glyph("metal-boot", "steel", 0.92))):
        _icon(name, fn)


# --- mouse cursors -------------------------------------------------------------------
# What a click would do, shown on the pointer as on an old strategy map (decision 0021):
# a steel arrow, a boot to march, crossed blades to attack, a reticle to shoot, a gate to
# enter, a banner to claim, a star to cast, a barred ring where nothing can go and an
# hourglass while the computer or a march is busy. Each is rimmed in black so it reads on
# iron, ash and shroud alike. Saved 64 px; scripts/ui/cursors.gd shows them at 32 px
# (more on a large window) and knows each one's hot spot.

CURSOR = 64


def _cursor(name, draw, seed=1300):
    p = Piece(CURSOR, CURSOR, seed=seed)
    s = CURSOR / 100.0

    def P(x, y):
        return (x * s, y * s)

    draw(p, P, s)
    save(_rimmed(p.render(shadow=None), 2.6), "cursors/" + name)


def cur_pointer(p, P, s):
    arrow = [P(10, 6), P(10, 80), P(28, 64), P(42, 94), P(56, 88), P(42, 58), P(66, 58)]
    m = p.poly(arrow)
    p.add("bone", m, p.bevel(m, 5 * s, 3.6 * s))
    inner = p.poly([P(17, 22), P(17, 62), P(29, 52), P(48, 52)])
    p.add("iron", inner, p.bevel(inner, 3 * s, 1.5 * s), raise_by=-0.5)


def cur_blocked(p, P, s):
    ring = p.ring(*P(50, 50), 40 * s, 30 * s)
    bar = p.poly([P(24, 30), P(30, 24), P(76, 70), P(70, 76)])
    m = np.clip(ring + bar, 0, 1)
    p.add("ruby", m, p.bevel(m, 3 * s, 3 * s), raise_by=0.5)


def cur_shoot(p, P, s):
    m = O.emboss(p, "reticule", 50 * s, 50 * s, 96 * s, "bone")
    dot = p.ellipse(*P(50, 50), 6 * s)
    p.lit(dot * (1 - m), "#ff3a10", radius=3 * s, strength=0.6)


@group("cursors")
def cursors():
    for name, fn in (("pointer", cur_pointer), ("move", _glyph("metal-boot", "bone", 0.84)),
                     ("attack", _glyph("crossed-swords", "bone", 0.88)), ("shoot", cur_shoot),
                     ("enter", _glyph("white-tower", "bone", 0.84)), ("visit", _glyph("flying-flag", "bone", 0.86)),
                     ("cast", _glyph("beveled-star", "bone", 0.9)), ("blocked", cur_blocked),
                     ("busy", _glyph("hourglass", "bone", 0.82))):
        _cursor(name, fn)


# --- contact sheet -----------------------------------------------------------------


def _drop_same(sub_dir, faction_dir):
    """A sub-faction's piece that came out the same as its faction's is left to the faction's
    (the game looks there next), which keeps the build small."""
    import filecmp
    for f in sorted(os.listdir(sub_dir)):
        a, b = os.path.join(sub_dir, f), os.path.join(faction_dir, f)
        if f.endswith(".png") and os.path.exists(b) and filecmp.cmp(a, b, shallow=False):
            os.remove(a)
    # an import file left from an earlier forge would keep the old picture alive in Godot
    for f in sorted(os.listdir(sub_dir)):
        if f.endswith(".png.import") and not os.path.exists(os.path.join(sub_dir, f[:-7])):
            os.remove(os.path.join(sub_dir, f))


def contact_sheet(path):
    tiles = []
    for name in F.MADE:
        im = Image.open(os.path.join(F.OUT, name + ".png")).convert("RGBA")
        tiles.append((name, im))
    W = 1800
    x = y = 20
    row_h = 0
    pos = []
    for name, im in tiles:
        if x + im.width > W - 20:
            x = 20
            y += row_h + 40
            row_h = 0
        pos.append((x, y, im))
        x += im.width + 30
        row_h = max(row_h, im.height)
    H = y + row_h + 40
    sheet = Image.new("RGBA", (W, H), (46, 44, 42, 255))
    for x, y, im in pos:
        sheet.alpha_composite(im, (x, y))
    sheet.save(path)
    print("sheet", path)


SLICES_GD = "scripts/ui/ui_slices.gd"
# The groups each faction gets its own of, and the pieces in them that stay shared.
LIVERY_GROUPS = ("frames", "buttons", "controls", "decor", "hud", "map")
NOT_LIVERIED = ("parchment", "purity_seal", "pips", "map_tag", "mark_lair")


def write_slices_gd(slices, path):
    """The 9-slices for the game, as a script (no data file to add to the export)."""
    lines = [
        "## Each forged piece's 9-slice in layout pixels, as [left, top, right, bottom]: margin",
        "## (the corners that stay as forged), expand (how far the picture reaches outside its",
        "## box) and content (the padding inside). UIKit.piece() reads it.",
        "## Written by tools/ui/make_ui.py from assets/ui/slices.json; do not edit.",
        "",
        "const SLICES := {",
    ]
    for name, s in sorted(slices.items()):
        lines.append('\t"%s": {"margin": %s, "expand": %s, "content": %s},' % (name, s["margin"], s["expand"], s["content"]))
    lines.append("}")
    with open(path, "w") as f:
        f.write("\n".join(lines) + "\n")
    print("wrote", path)


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("groups", nargs="*")
    ap.add_argument("--sheet")
    ap.add_argument("--out", default=F.OUT)
    ap.add_argument("--liveries", help="only these factions' liveries, comma separated")
    ap.add_argument("--no-liveries", action="store_true", help="only the shared pieces")
    ap.add_argument("--as", dest="wear", help="forge the shared pieces as this livery: orks, chaos/khorne (with --out, to try a look)")
    a = ap.parse_args()
    F.OUT = a.out
    slices_path = os.path.join(F.OUT, "slices.json")
    if os.path.exists(slices_path):
        F.SLICES.update(json.load(open(slices_path)))
    if a.wear:
        F.use_livery(*(a.wear.split("/") + [""])[:2])
    for g, fns in GROUPS.items():
        if a.groups and g not in a.groups:
            continue
        for fn in fns:
            fn()
            print("made", fn.__name__)
    # each faction's livery: the same pieces from its own metals (decision 0053)
    if a.out == F.DEFAULT_OUT and not a.no_liveries:
        made = list(F.MADE)
        for faction in F.LIVERIES:
            for sub in [""] + list(F.SUBLIVERIES.get(faction, {})):
                name = faction + ("/" + sub if sub else "")
                if a.liveries and faction not in a.liveries.split(",") and name not in a.liveries.split(","):
                    continue
                F.use_livery(faction, sub)
                F.OUT = os.path.join(F.DEFAULT_OUT, "liveries", name)
                for g, fns in GROUPS.items():
                    if g not in LIVERY_GROUPS or (a.groups and g not in a.groups):
                        continue
                    for fn in fns:
                        if fn.__name__ in NOT_LIVERIED:
                            continue
                        fn()
                if sub:
                    _drop_same(F.OUT, os.path.join(F.DEFAULT_OUT, "liveries", faction))
                print("livery", name)
        F.use_livery("")
        F.OUT = F.DEFAULT_OUT
        F.MADE[:] = made
    os.makedirs(F.OUT, exist_ok=True)
    with open(slices_path, "w") as f:
        json.dump(dict(sorted(F.SLICES.items())), f, indent=1)
    if a.out == F.DEFAULT_OUT:
        write_slices_gd(F.SLICES, SLICES_GD)
    if a.sheet:
        contact_sheet(a.sheet)


if __name__ == "__main__":
    main()
