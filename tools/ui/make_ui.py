#!/usr/bin/env python3
"""Makes every interface piece in assets/ui/ with the UI forge (tools/ui/forge.py).

    python3 tools/ui/make_ui.py                  every piece
    python3 tools/ui/make_ui.py frames buttons   only these groups
    python3 tools/ui/make_ui.py --sheet /tmp/ui.png   also a contact sheet
Then `godot --headless --path . --import`. See docs/ui-design.md.
"""
import argparse
import json
import math
import os
import sys

import numpy as np
from PIL import Image

sys.path.insert(0, os.path.dirname(__file__))
import forge as F  # noqa: E402
import ornaments as O  # noqa: E402
from forge import Piece, save  # noqa: E402

GROUPS = {}


def group(name):
    def deco(fn):
        GROUPS.setdefault(name, []).append(fn)
        return fn
    return deco


# --- frames -------------------------------------------------------------------
# A frame is a 9-slice: the corners stay as drawn, the middle of each side and the
# centre repeat (Godot's tile-fit), so the noise and the studs repeat with that period.


def _band_frame(p, T, E, rim, band, fillet, mat_band="iron", studs=None, grooves=True):
    """Outer gold rim, an iron band and an inner gold fillet, from the visible edge E."""
    outer = p.frame(E, E, T - E, T - E, rim, r=3)
    p.add("gold", outer, p.bevel(outer, rim * 0.5, rim * 0.6, "round"), raise_by=1.0)
    b0 = E + rim
    bandm = p.frame(b0, b0, T - b0, T - b0, band)
    hb = p.bevel(bandm, band * 0.18, 2.5, "round")
    p.add(mat_band, bandm, hb)
    p.hammer(bandm, amount=0.9)
    p.scratches(bandm, count=30, length=(4, 18), depth=0.25)
    if grooves:
        for f in (0.22, 0.78):
            off = b0 + band * f
            g = p.frame(off, off, T - off, T - off, 1.1)
            p.engrave(g, depth=0.8, width=1.1, dirt=0.6)
    f0 = b0 + band
    fil = p.frame(f0, f0, T - f0, T - f0, fillet)
    p.add(F.TRIM, fil, p.bevel(fil, fillet * 0.5, fillet * 0.55, "round"), raise_by=0.6)
    return f0 + fillet


def _velvet_centre(p, x0, y0, x1, y1, shade_w, motif=0.0):
    """The dark inside of a window, with a soft shadow under the frame. In a livery the
    cloth carries its faction's sign, pressed faintly into it `motif` saved px tall
    (two to each repeat of the 9-slice, so the tiled middle stays seamless)."""
    m = p.rect(x0, y0, x1, y1)
    p.add("velvet", m)
    p.hammer(m, amount=0.25, seed=9)
    if motif > 0 and F.FACTION and p.period is not None:
        _watermark(p, m, motif)
    # inner shadow: darkest at the frame, gone by shade_w
    d = p.dist(m)
    t = np.clip(d / shade_w, 0, 1)
    shade = (1 - t) ** 1.6 * 0.75
    p.paint((0.0, 0.0, 0.0), shade * m)


def _watermark(p, m, size):
    """The faction's sign pressed into the cloth on a diamond lattice with the piece's period."""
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
    polys = []
    for x, y in spots:
        if f == "sororitas":
            polys += O.fleur_polys(x, y, size)
        elif f == "chaos":
            polys += O.star_polys(x, y, size * 0.5)
        else:
            polys += O.eagle_polys(x, y, size * 1.15)
    mk = p.polys(polys) * m
    p.lift(mk, p.bevel(mk, 1.4, 1.5, "round"))


def _ork_paint(p, seg, cx, cy):
    """The clan's paint on a patch of an Ork piece: hazard stripes, Goff checks or a plain coat."""
    paint = F.PAINT
    if paint == "checks":
        p.add("paint_white", seg, p.bevel(seg, 3, 1.2), raise_by=0.3)
        sq = 9
        cells = []
        for j in range(-12, 12):
            for i in range(-12, 12):
                if (i + j) % 2 == 0:
                    x, y = cx + i * sq, cy + j * sq
                    cells.append([(x, y), (x + sq, y), (x + sq, y + sq), (x, y + sq)])
        p.paint((0.03, 0.025, 0.02), p.polys(cells) * seg * 0.92)
        return
    if paint == "hazard":
        p.add("hazard", seg, p.bevel(seg, 3, 1.2), raise_by=0.3)
        stripes = p.lines([[(cx + k, cy - 60), (cx + k + 60, cy + 60)] for k in range(-150, 150, 16)], 6) * seg
        p.paint((0.03, 0.025, 0.02), stripes * 0.85)
        return
    p.add(paint, seg, p.bevel(seg, 3, 1.2), raise_by=0.3)
    if paint == "paint_red":
        # flames licking back from the corner: the Evil Sunz are fast
        dags = p.polys([[(cx + k, cy - 40), (cx + k + 7, cy + 40), (cx + k - 4, cy + 40)] for k in range(-150, 150, 22)]) * seg
        p.paint((0.85, 0.55, 0.1), dags * 0.35)


def _corner_sign(p, cx, cy, size, dx, dy, band_w):
    """What sits on a window's corner boss: the faction's sign, or the skull in laurel."""
    f = F.FACTION
    if f == "orks":
        plate = p.poly([(cx - 22, cy - 20), (cx + 20, cy - 23), (cx + 23, cy + 19), (cx - 19, cy + 22)])
        p.add("iron", plate, p.bevel(plate, 4, 3, "round"), raise_by=1.4)
        p.hammer(plate, 1.0, seed=31)
        # hazard paint running along the band from the corner
        for horiz in (True, False):
            if horiz:
                seg = p.rect(min(cx + dx * 24, cx + dx * 64), cy - band_w / 2 + 3, max(cx + dx * 24, cx + dx * 64), cy + band_w / 2 - 3)
            else:
                seg = p.rect(cx - band_w / 2 + 3, min(cy + dy * 24, cy + dy * 64), cx + band_w / 2 - 3, max(cy + dy * 24, cy + dy * 64))
            _ork_paint(p, seg, cx, cy)
            wear = np.clip((p.noise(beta=1.6, seed=55) - 0.55) * 5, 0, 1) * seg
            p.paint((0.07, 0.05, 0.03), wear * 0.75)
            p.scratches(seg, count=12, length=(3, 10), depth=0.4)
        O.rivets(p, [(cx - 14, cy - 13), (cx + 13, cy - 15), (cx + 15, cy + 12), (cx - 12, cy + 14)], 3.2, mat="iron")
        O.gem(p, cx, cy, 6, F.GEM, setting="gold", prongs=False)
        return
    boss = p.ellipse(cx, cy, 21)
    p.add("iron", boss, p.bevel(boss, 6, 4, "round"), raise_by=1.0)
    ringm = p.ring(cx, cy, 21, 17.5)
    p.add("gold", ringm, p.bevel(ringm, 1.8, 2.0), raise_by=3.0)
    if f == "chaos":
        # spiked studs along the band instead of laurel
        studs = []
        for k in range(4):
            t = 34 + k * 16
            r = 6.5 - k * 0.9
            for x, y in ((cx + dx * t, cy), (cx, cy + dy * t)):
                studs.append([(x - r, y), (x, y - r), (x + r, y), (x, y + r)])
        sm = p.polys(studs)
        p.add("gold", sm, p.bevel(sm, 6, 4.5, "linear"), raise_by=1.0)
        O.chaos_star(p, cx, cy, 16)
        return
    O.laurel(p, [(cx + dx * 20, cy), (cx + dx * 50, cy + dy * 0.6), (cx + dx * 88, cy)], 13, 4.4, mat=F.TRIM, every=7.0)
    O.laurel(p, [(cx, cy + dy * 20), (cx + dx * 0.6, cy + dy * 50), (cx, cy + dy * 88)], 13, 4.4, mat=F.TRIM, every=7.0)
    if f == "sororitas":
        O.fleur(p, cx, cy + 1, 30)
    else:
        O.skull(p, cx, cy - 2, 28)


@group("frames")
def frame_window():
    T, M, PER, E = 352, 112, 128, 12
    p = Piece(T, T, seed=101, period=(PER, PER), origin=(M, M))
    inner = _band_frame(p, T, E, rim=5, band=30, fillet=4)
    _velvet_centre(p, inner, inner, T - inner, T - inner, 22, motif=26)
    c = E + 5 + 15  # centre line of the band
    # studs along the band, two per repeat
    studs = []
    for k in (0.25, 0.75):
        x = M + PER * k
        studs += [(x, c), (x, T - c), (c, x), (T - c, x)]
    O.rivets(p, studs, 3.4)
    # corners: a skull in laurel, the sprigs running along the band
    for sx, sy in ((0, 0), (1, 0), (0, 1), (1, 1)):
        cx = c if sx == 0 else T - c
        cy = c if sy == 0 else T - c
        dx = 1 if sx == 0 else -1
        dy = 1 if sy == 0 else -1
        _corner_sign(p, cx, cy, 28, dx, dy, 30)
    img = p.render(shadow=(1.5, 3, 4, 0.7))
    m = M // 2
    save(img, "frame_window", margin=[m] * 4, expand=[E // 2] * 4, content=[34, 30, 34, 30])


@group("frames")
def frame_panel():
    T, M, PER, E = 224, 64, 96, 8
    p = Piece(T, T, seed=102, period=(PER, PER), origin=(M, M))
    inner = _band_frame(p, T, E, rim=4, band=16, fillet=3, grooves=False)
    _velvet_centre(p, inner, inner, T - inner, T - inner, 16, motif=22)
    c = E + 4 + 8
    for sx, sy in ((0, 0), (1, 0), (0, 1), (1, 1)):
        cx = c if sx == 0 else T - c
        cy = c if sy == 0 else T - c
        dx = 1 if sx == 0 else -1
        dy = 1 if sy == 0 else -1
        # an L-shaped gold corner cap with a stud
        cap = p.polys([[(cx - dx * 10, cy - dy * 10), (cx + dx * 34, cy - dy * 10), (cx + dx * 26, cy + dy * 6),
                        (cx + dx * 6, cy + dy * 6), (cx + dx * 6, cy + dy * 26), (cx - dx * 10, cy + dy * 34)]])
        p.add("gold", cap, p.bevel(cap, 3, 3, "round"), raise_by=1.2)
        g = p.lines([[(cx + dx * 0, cy - dy * 4), (cx + dx * 24, cy - dy * 4)], [(cx - dx * 4, cy), (cx - dx * 4, cy + dy * 24)]], 1.0)
        p.engrave(g * cap, depth=0.7, width=1.0, dirt=0.7)
        O.rivet(p, cx - dx * 2, cy - dy * 2, 4.2)
    img = p.render(shadow=(1, 2, 3, 0.6))
    m = M // 2
    save(img, "frame_panel", margin=[m] * 4, expand=[E // 2] * 4, content=[18, 16, 18, 16])


@group("frames")
def frame_card():
    """A card inside a window: a dark plate raised a little off the cloth, one fine line of
    the second metal round it and gilt brackets on its corners (decision 0053: calmer than
    the old three-line frame, so a window of cards no longer reads as a form)."""
    T, M, PER, E = 112, 28, 56, 2
    p = Piece(T, T, seed=103, period=(PER, PER), origin=(M, M))
    plate = p.rect(E, E, T - E, T - E, r=4)
    p.add("velvet", plate, p.bevel(plate, 5, 1.6, "round"))
    p.hammer(plate, 0.25, seed=4)
    d = p.dist(plate)
    # light catches the plate's top edge, its foot sinks in shadow
    yy = np.linspace(0, 1, p.H, dtype=np.float32)[:, None]
    p.paint((0, 0, 0), plate * np.clip(1 - d / 10, 0, 1) ** 2 * 0.35)
    line = p.frame(E + 1, E + 1, T - E - 1, T - E - 1, 1.4, r=4)
    p.add(F.TRIM, line, p.bevel(line, 0.7, 0.8), raise_by=0.5)
    inner = p.frame(E + 6, E + 6, T - E - 6, T - E - 6, 1.0, r=2)
    p.engrave(inner, depth=0.4, width=1.0, dirt=0.35)
    br = []
    L, w = 17, 3.2
    for sx, sy in ((0, 0), (1, 0), (0, 1), (1, 1)):
        x = E if sx == 0 else T - E
        y = E if sy == 0 else T - E
        dx = 1 if sx == 0 else -1
        dy = 1 if sy == 0 else -1
        br.append([(x, y), (x + dx * L, y), (x + dx * (L - 3), y + dy * w), (x + dx * w, y + dy * w),
                   (x + dx * w, y + dy * (L - 3)), (x, y + dy * L)])
    bm = p.polys(br)
    p.add("gold", bm, p.bevel(bm, 1.4, 1.6), raise_by=1.0)
    for x, y in ((E + 5, E + 5), (T - E - 5, E + 5), (E + 5, T - E - 5), (T - E - 5, T - E - 5)):
        O.rivet(p, x, y, 1.8)
    img = p.render(shadow=(0.8, 1.6, 2.2, 0.65))
    save(img, "frame_card", margin=[14] * 4, expand=[1] * 4, content=[10, 8, 10, 8])


# --- the map's plates and marks (shared, or in the holder's livery) -----------------


@group("map")
def map_plate():
    """A stronghold's name plate on the world map: a dark plaque with pointed ends."""
    W, H = 224, 48
    p = Piece(W, H, seed=1401, period=(64, 16), origin=(80, 16))
    E, pt = 3, 14

    def pl(e):
        return [(E + e, H / 2), (E + pt + e * 0.6, E + e), (W - E - pt - e * 0.6, E + e), (W - E - e, H / 2),
                (W - E - pt - e * 0.6, H - E - e), (E + pt + e * 0.6, H - E - e)]

    outer = p.poly(pl(0))
    inner = p.poly(pl(4))
    ring = np.clip(outer - inner, 0, 1)
    p.add("gold", ring, p.bevel(ring, 1.8, 2.0), raise_by=0.8)
    p.add("iron", inner, p.bevel(inner, 6, 1.8))
    p.hammer(inner, 0.5)
    fil = np.clip(p.poly(pl(6.5)) - p.poly(pl(7.7)), 0, 1)
    p.add(F.TRIM, fil, p.bevel(fil, 0.5, 0.5), raise_by=0.3)
    for x in (E + 6.5, W - E - 6.5):
        O.gem(p, x, H / 2, 3.2, F.GEM, prongs=False)
    save(p.render(shadow=(0.8, 1.6, 2.5, 0.75)), "map_plate", margin=[26, 12, 26, 12], expand=[2, 2, 2, 2], content=[18, 2, 18, 3])


@group("map")
def map_tag():
    """A small tag over a guarded place, for the threat word."""
    W, H = 128, 36
    p = Piece(W, H, seed=1402, period=(32, 12), origin=(48, 12))
    outer = p.rect(2, 2, W - 2, H - 2, r=6)
    inner = p.rect(4.5, 4.5, W - 4.5, H - 4.5, r=4)
    ring = np.clip(outer - inner, 0, 1)
    p.add("bronze", ring, p.bevel(ring, 1.2, 1.4), raise_by=0.5)
    p.add("iron", inner, p.bevel(inner, 5, 1.4))
    save(p.render(shadow=(0.6, 1.2, 2, 0.75)), "map_tag", margin=[12, 8, 12, 8], expand=[1, 1, 1, 1], content=[8, 1, 8, 2])


@group("map")
def mark_lair():
    """The mark over a guarded lair: crossed blades on a round iron boss with a red enamel ring."""
    S = 64
    p = Piece(S, S, seed=1403)
    c = S / 2
    ring = p.ring(c, c, 29, 25.5)
    p.add("gold", ring, p.bevel(ring, 1.5, 1.8), raise_by=1.0)
    enamel = p.ring(c, c, 25.5, 21.5)
    p.add("garnet", enamel, p.bevel(enamel, 1.2, 0.8))
    core = p.ellipse(c, c, 21.5)
    p.add("iron", core, p.dome(core, 3.5))
    blades = []
    for a in (math.pi / 4, -math.pi / 4):
        ca, sa = math.cos(a), math.sin(a)
        nx, ny = -sa, ca
        L, w = 17, 2.6
        blades.append([(c - ca * L + nx * w, c - sa * L + ny * w), (c + ca * (L - 4) + nx * w, c + sa * (L - 4) + ny * w),
                       (c + ca * L, c + sa * L), (c + ca * (L - 4) - nx * w, c + sa * (L - 4) - ny * w),
                       (c - ca * L - nx * w, c - sa * L - ny * w)])
        gx, gy = c - ca * 9, c - sa * 9
        blades.append([(gx + nx * 6, gy + ny * 6), (gx + nx * 6 + ca * 2.5, gy + ny * 6 + sa * 2.5),
                       (gx - nx * 6 + ca * 2.5, gy - ny * 6 + sa * 2.5), (gx - nx * 6, gy - ny * 6)])
    bm = p.polys(blades)
    p.add("silver", bm, p.bevel(bm, 1.6, 1.8), raise_by=2.5)
    save(p.render(shadow=(0.8, 1.6, 2, 0.75)), "mark_lair")


# --- buttons ---# --- buttons --------------------------------------------------------------------


def _button(state, seed=201):
    W, H, E = 192, 76, 6
    PER = 64
    M = 64
    p = Piece(W, H, seed=seed, period=(PER, 32), origin=(M, 22))
    rim = p.rect(E, E, W - E, H - E, r=6)
    inner_e = E + 3
    plate = p.rect(inner_e, inner_e, W - inner_e, H - inner_e, r=4)
    ring = np.clip(rim - plate, 0, 1)
    rim_mat = {"disabled": "bronze"}.get(state, "gold")
    p.add(rim_mat, ring, p.bevel(ring, 1.6, 1.8), raise_by=1.0)
    if state == "pressed":
        hp = -p.bevel(plate, 9, 3.0, "round")
    elif state == "disabled":
        hp = p.bevel(plate, 10, 1.4, "round")
    else:
        hp = p.bevel(plate, 10, 3.2, "round")
    p.add("iron", plate, hp)
    p.hammer(plate, 0.7)
    # a fine engraved line just inside the plate, like the frames
    g = p.frame(inner_e + 5, inner_e + 5, W - inner_e - 5, H - inner_e - 5, 1.0, r=2)
    p.engrave(g, depth=0.6, width=1.0, dirt=0.5)
    if state == "hover":
        core = p.rect(inner_e + 6, inner_e + 6, W - inner_e - 6, H - inner_e - 6, r=4)
        yy = np.linspace(0, 1, p.H, dtype=np.float32)[:, None]
        p.add_glow(core * yy ** 4, F.GLOW, radius=5, strength=0.5)
        p.add_glow(ring, "#ffc060", radius=1.2, strength=0.55)
    if state == "disabled":
        p.paint((0.03, 0.025, 0.02), plate * 0.45)
    img = p.render(shadow=(0.8, 1.5, 2.5, 0.55) if state != "pressed" else (0.4, 0.8, 1.5, 0.4))
    save(img, "button_" + state, margin=[24, 16, 24, 16], expand=[3, 3, 3, 3],
         content=[14, 7 if state != "pressed" else 8, 14, 7 if state != "pressed" else 6])


@group("buttons")
def buttons():
    for st in ("normal", "hover", "pressed", "disabled"):
        _button(st)


def _primary(state):
    """The one big action on a screen: a pointed gold plaque with an ember-lit lacquer."""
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
    p.add("gold", ring, p.bevel(ring, 2.5, 3), raise_by=1.5)
    band = np.clip(mid - inner, 0, 1)
    p.add("iron", band, p.bevel(band, 1.5, 1))
    lac = inner
    hp = -p.bevel(lac, 8, 2.5) if state == "pressed" else p.bevel(lac, 10, 2.2)
    p.add(F.PRIMARY if state != "disabled" else "iron", lac, hp * 0.6)
    if F.FACTION == "orks" and state != "disabled":
        # the Orks' main button: hazard paint on its pointed ends
        for sx in (0, 1):
            x0, x1 = (E + 9, E + 9 + pt + 10) if sx == 0 else (W - E - 9 - pt - 10, W - E - 9)
            end = p.rect(x0, 0, x1, H) * lac
            _ork_paint(p, end, (x0 + x1) / 2, H / 2)
    p.hammer(lac, 0.3)
    yy = np.linspace(0, 1, p.H, dtype=np.float32)[:, None]
    glow = {"normal": 0.22, "hover": 0.75, "pressed": 0.1, "disabled": 0.0}[state]
    if glow:
        p.add_glow(lac * yy ** 2.2, F.GLOW, radius=8, strength=glow * (0.5 if F.PRIMARY == "hazard" else 1.0))
    if state == "disabled":
        p.paint((0.04, 0.03, 0.03), lac * 0.5)
    for sx in (0, 1):
        x = E + pt * 0.55 if sx == 0 else W - E - pt * 0.55
        O.rivet(p, x, H / 2, 4.5)
    img = p.render(shadow=(1, 2, 3, 0.6), glow_under=(F.GLOW if F.FACTION else "#ff6a10", 9, 0.3 * glow) if state == "hover" else None)
    save(img, "primary_" + state, margin=[22, 18, 22, 18], expand=[3, 3, 3, 3], content=[30, 9, 30, 9])


@group("buttons")
def primary_buttons():
    for st in ("normal", "hover", "pressed", "disabled"):
        _primary(st)


# --- more frames ------------------------------------------------------------------


@group("frames")
def frame_well():
    """A recessed well: inputs, slots, bar tracks."""
    T, M, PER = 96, 20, 56
    p = Piece(T, T, seed=104, period=(PER, PER), origin=(M, M))
    rim = p.frame(2, 2, T - 2, T - 2, 3, r=4)
    p.add("bronze", rim, p.bevel(rim, 1.4, 1.4), raise_by=0.8)
    floor = p.rect(5, 5, T - 5, T - 5, r=2)
    p.add("well", floor, -p.bevel(floor, 7, 3.2, "round"))
    p.hammer(floor, 0.35, seed=5)
    d = p.dist(floor)
    p.paint((0, 0, 0), floor * (1 - np.clip(d / 9, 0, 1)) ** 2 * 0.55)
    img = p.render(shadow=None)
    save(img, "frame_well", margin=[10] * 4, content=[8, 4, 8, 4])


def _overlay_frame(name, T, M, band, mat, fillet_mat, corner, seed, shade=9, content=None):
    """A frame drawn over a picture: transparent inside, with a soft shadow on the picture."""
    PER = T - 2 * M
    p = Piece(T, T, seed=seed, period=(PER, PER), origin=(M, M))
    outer = p.frame(1, 1, T - 1, T - 1, 2.5, r=2)
    p.add("gold", outer, p.bevel(outer, 1.2, 1.4), raise_by=0.8)
    b0 = 3.5
    bandm = p.frame(b0, b0, T - b0, T - b0, band)
    p.add(mat, bandm, p.bevel(bandm, band * 0.35, band * 0.3, "round"))
    p.hammer(bandm, 0.5)
    f0 = b0 + band
    fil = p.frame(f0, f0, T - f0, T - f0, 2)
    p.add(fillet_mat, fil, p.bevel(fil, 1, 1.0), raise_by=0.4)
    inside = p.rect(f0 + 2, f0 + 2, T - f0 - 2, T - f0 - 2)
    d = p.dist(inside)
    p.paint((0, 0, 0), inside * (1 - np.clip(d / shade, 0, 1)) ** 1.8 * 0.7)
    if corner == "rosette":
        for x, y in ((b0 + band / 2, b0 + band / 2), (T - b0 - band / 2, b0 + band / 2), (b0 + band / 2, T - b0 - band / 2),
                     (T - b0 - band / 2, T - b0 - band / 2)):
            ros = p.ellipses([(x + math.cos(a) * 5.5, y + math.sin(a) * 5.5, 5, 5) for a in (0, math.pi / 2, math.pi, 1.5 * math.pi)])
            p.add("gold", ros, p.bevel(ros, 2.5, 2.4), raise_by=1.5)
            O.gem(p, x, y, 3.6, F.GEM, prongs=False)
    elif corner == "rivet":
        for x, y in ((b0 + band / 2, b0 + band / 2), (T - b0 - band / 2, b0 + band / 2), (b0 + band / 2, T - b0 - band / 2),
                     (T - b0 - band / 2, T - b0 - band / 2)):
            O.rivet(p, x, y, band * 0.38)
    img = p.render(shadow=None)
    save(img, name, margin=[M // 2] * 4, content=content or [int(f0 // 2) + 1] * 4)


@group("frames")
def frame_portrait():
    _overlay_frame("frame_portrait", 160, 28, 8, "gold", "bronze", "rosette", 105, shade=12)


@group("frames")
def frame_unit():
    _overlay_frame("frame_unit", 96, 14, 4, "iron", "gold", "rivet", 106, shade=7)


@group("frames")
def frame_map():
    """Around the map: an iron frame whose inside shades the edge of the map."""
    T, M, PER = 288, 72, 144
    p = Piece(T, T, seed=107, period=(PER, PER), origin=(M, M))
    band = p.frame(0, 0, T, T, 18)
    p.add("iron", band, p.bevel(band, 5, 3, "round"))
    p.hammer(band, 0.9)
    p.scratches(band, 25)
    fil = p.frame(18, 18, T - 18, T - 18, 4)
    p.add("gold", fil, p.bevel(fil, 2, 2.2), raise_by=0.8)
    inside = p.rect(22, 22, T - 22, T - 22)
    d = p.dist(inside)
    p.paint((0.01, 0.008, 0.006), inside * (1 - np.clip(d / 46, 0, 1)) ** 1.7 * 0.85)
    for x, y in ((9, 9), (T - 9, 9), (9, T - 9), (T - 9, T - 9)):
        boss = p.ellipse(x, y, 14)
        p.add("iron", boss, p.dome(boss, 5), raise_by=1)
        O.rivet(p, x, y, 6)
    for k in (0.5,):
        x = M + PER * k
        for cx, cy in ((x, 9), (x, T - 9), (9, x), (T - 9, x)):
            O.rivet(p, cx, cy, 3.6)
    img = p.render(shadow=None)
    save(img, "frame_map", margin=[M // 2] * 4, content=[11] * 4)


@group("frames")
def parchment():
    """A sheet of old vellum with burnt edges, for story texts and reports."""
    T, M, PER = 448, 96, 256
    p = Piece(T, T, seed=108, period=(PER, PER), origin=(M, M))
    yy, xx = np.mgrid[0:p.H, 0:p.W].astype(np.float32) / F.SS
    d = np.minimum(np.minimum(xx, yy), np.minimum(T - xx, T - yy))
    n = p.noise(beta=1.4, seed=31)
    edge = (d > 5 + n * 22).astype(np.float32)
    edge = ndimage_smooth(edge)
    p.add("parchment", edge, p.bevel(edge, 10, 1.2, "smooth"))
    p.hammer(edge, 0.5, seed=12)
    de = p.dist(edge)
    burn = (1 - np.clip(de / 26, 0, 1)) ** 2
    p.paint((0.25, 0.14, 0.05), edge * burn * 0.55)
    p.paint((0.08, 0.04, 0.01), edge * (1 - np.clip(de / 5, 0, 1)) * 0.8)
    stains = p.noise(beta=2.4, seed=33)
    p.paint((0.55, 0.36, 0.16), edge * np.clip((stains - 0.66) * 3, 0, 1) * 0.22)
    img = p.render(shadow=(1.5, 3, 5, 0.6))
    save(img, "parchment", margin=[M // 2] * 4, content=[40, 34, 40, 34])


def ndimage_smooth(m):
    from scipy import ndimage
    return np.clip(ndimage.gaussian_filter(m, 0.8), 0, 1)


# --- more buttons ----------------------------------------------------------------


def _menu(state):
    W, H = 352, 88
    # the tiled middle is 128 px (two noise periods) from x 160; the skull and its glow stay in the left cap
    p = Piece(W, H, seed=401, period=(64, 32), origin=(160, 28))
    E = 6
    body = p.poly([(E + 30, E + 4), (W - E - 22, E + 4), (W - E, H / 2), (W - E - 22, H - E - 4), (E + 30, H - E - 4)])
    inner = p.poly([(E + 30, E + 8), (W - E - 24, E + 8), (W - E - 6, H / 2), (W - E - 24, H - E - 8), (E + 30, H - E - 8)])
    rim = np.clip(body - inner, 0, 1)
    p.add("gold" if state != "disabled" else "bronze", rim, p.bevel(rim, 1.5, 1.6), raise_by=0.8)
    p.add("iron", inner, p.bevel(inner, 10, 2.6) if state != "pressed" else -p.bevel(inner, 8, 2.0))
    p.hammer(inner, 0.6)
    if state == "hover":
        xs = np.arange(p.W, dtype=np.float32)[None, :] / F.SS
        xx = np.clip(1 - xs / 136, 0, 1)
        p.add_glow(inner * xx ** 2, "#ff6a18", radius=8, strength=0.55)
    if state == "disabled":
        p.paint((0.03, 0.025, 0.02), inner * 0.5)
    bx, by = E + 30, H / 2
    boss = p.ellipse(bx, by, 30)
    p.add("iron", boss, p.bevel(boss, 8, 4), raise_by=1.5)
    ring = p.ring(bx, by, 30, 26)
    p.add("gold" if state != "disabled" else "bronze", ring, p.bevel(ring, 2, 2.2), raise_by=3.5)
    O.skull(p, bx, by - 3, 30, mat="gold" if state != "disabled" else "bronze",
            glow=("#ff3a10", 1.2) if state == "hover" else None)
    img = p.render(shadow=(1, 2, 3, 0.6))
    save(img, "menu_" + state, margin=[80, 18, 32, 18], expand=[3, 3, 3, 3], content=[48, 6, 24, 6])


@group("buttons")
def menu_buttons():
    for st in ("normal", "hover", "pressed", "disabled"):
        _menu(st)


def _round(state):
    S = 104
    p = Piece(S, S, seed=501)
    c = S / 2
    outer = p.ring(c, c, 48, 43)
    p.add("gold", outer, p.bevel(outer, 2.4, 2.6), raise_by=1.2)
    band = p.ring(c, c, 43, 36)
    p.add("iron", band, p.bevel(band, 2, 1.5))
    O.rivets(p, [(c + math.cos(a) * 39.5, c + math.sin(a) * 39.5) for a in np.linspace(0, math.tau, 9)[:-1] + math.pi / 8], 2.0)
    fil = p.ring(c, c, 36, 33.5)
    p.add("gold", fil, p.bevel(fil, 1.2, 1.2), raise_by=0.5)
    core = p.ellipse(c, c, 33.5)
    if state == "pressed":
        p.add("iron", core, -p.bevel(core, 12, 3))
    else:
        p.add("iron", core, p.dome(core, 5))
    p.hammer(core, 0.4)
    if state == "hover":
        yy = np.linspace(0, 1, p.H, dtype=np.float32)[:, None]
        p.add_glow(core * yy ** 2, F.GLOW if F.FACTION else "#ff6a18", radius=6, strength=0.6)
    img = p.render(shadow=(1, 2, 3, 0.6))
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
        rim = p.frame(3, 3, S - 3, S - 3, 3, r=4)
        p.add("gold", rim, p.bevel(rim, 1.4, 1.5), raise_by=0.6)
        floor = p.rect(6, 6, S - 6, S - 6, r=2)
        p.add("well", floor, -p.bevel(floor, 6, 2.5))
        if on:
            mark = p.poly([(11, 22), (17, 16), (21, 21), (32, 8), (38, 14), (21, 34)])
            p.add("gold", mark, p.bevel(mark, 2.2, 2.6), raise_by=2.5)
        img = p.render(shadow=(0.6, 1.2, 1.5, 0.5))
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
        p.add("gold", m, p.bevel(m, 3, 2.6), raise_by=0.5)
        img = p.render(shadow=(0.6, 1.2, 1.2, 0.6))
        save(img, name)


@group("controls")
def knob():
    S = 40
    p = Piece(S, S, seed=603)
    m = p.ellipse(S / 2, S / 2, 15)
    p.add("gold", m, p.dome(m, 6))
    O.gem(p, S / 2, S / 2, 5, F.GEM, prongs=False)
    img = p.render(shadow=(0.8, 1.6, 2, 0.6))
    save(img, "knob")


@group("controls")
def bars():
    W, H = 128, 28
    p = Piece(W, H, seed=604, period=(64, 8), origin=(32, 10))
    rim = p.rect(1, 1, W - 1, H - 1, r=5)
    floor = p.rect(4, 4, W - 4, H - 4, r=3)
    ring = np.clip(rim - floor, 0, 1)
    p.add("bronze", ring, p.bevel(ring, 1.2, 1.2), raise_by=0.6)
    p.add("well", floor, -p.bevel(floor, 5, 2.5))
    d = p.dist(floor)
    p.paint((0, 0, 0), floor * (1 - np.clip(d / 6, 0, 1)) ** 2 * 0.5)
    save(p.render(shadow=None), "bar_track", margin=[8, 6, 8, 6], content=[4, 3, 4, 3])
    # fill: a pale glossy enamel strip, tinted in the game
    p = Piece(W, H, seed=605, period=(64, 8), origin=(32, 10))
    m = p.rect(4, 4, W - 4, H - 4, r=3)
    p.add("pearl", m, p.bevel(m, 6, 2.4, "round"))
    yy = np.linspace(0, 1, p.H, dtype=np.float32)[:, None]
    p.paint((1, 1, 1), m * np.clip(1 - np.abs(yy - 0.33) * 7, 0, 1) * 0.35)
    save(p.render(shadow=None), "bar_fill", margin=[8, 6, 8, 6], content=[0, 0, 0, 0])


@group("controls")
def gauges():
    """The gauges for XP, march and power points (decision 0053): a glass channel between two
    capped ends, a glowing enamel fill tinted in the game, and the glass's shine laid over it."""
    W, H = 256, 44
    PER = 64
    p = Piece(W, H, seed=611, period=(PER, 8), origin=(64, 18))
    rim = p.rect(2, 3, W - 2, H - 3, r=16)
    chan = p.rect(10, 9, W - 10, H - 9, r=10)
    ring = np.clip(rim - chan, 0, 1)
    p.add("iron", ring, p.bevel(ring, 3, 2.4, "round"), raise_by=0.8)
    p.hammer(ring, 0.6)
    edge = np.clip(p.rect(2, 3, W - 2, H - 3, r=16) - p.rect(4.5, 5.5, W - 4.5, H - 5.5, r=14), 0, 1)
    p.add(F.TRIM, edge, p.bevel(edge, 1.2, 1.4), raise_by=1.2)
    lip = np.clip(chan - p.rect(12, 11, W - 12, H - 11, r=8), 0, 1)
    p.add(F.TRIM, lip, p.bevel(lip, 1.0, 1.0), raise_by=0.4)
    floor = p.rect(12, 11, W - 12, H - 11, r=8)
    p.add("well", floor, -p.bevel(floor, 6, 3.0))
    d = p.dist(floor)
    p.paint((0, 0, 0), floor * (1 - np.clip(d / 7, 0, 1)) ** 2 * 0.6)
    # the capped ends: a stud in a collar at each end
    for x in (13, W - 13):
        collar = p.ellipse(x, H / 2, 12)
        p.add("gold", collar, p.bevel(collar, 3, 3, "round"), raise_by=1.6)
        O.gem(p, x, H / 2, 5.2, F.GEM, prongs=False)
    save(p.render(shadow=(0.6, 1.4, 2, 0.6)), "gauge_track", margin=[18, 11, 18, 11], content=[12, 6, 12, 6])
    # the fill: near-white enamel, tinted in the game, lit from above, a bright meniscus on top;
    # only the enamel, so it fills the channel the game gives it
    FH = 24
    p = Piece(W, FH, seed=612, period=(PER, 8), origin=(64, 8))
    m = p.rect(0, 0, W, FH, r=7)
    p.add("pearl", m, p.bevel(m, 7, 2.6, "round"))
    yy = np.linspace(0, 1, p.H, dtype=np.float32)[:, None]
    p.paint((1, 1, 1), m * np.clip(1 - np.abs(yy - 0.3) * 6, 0, 1) * 0.5)
    p.paint((0.25, 0.25, 0.25), m * np.clip((yy - 0.62) * 3.5, 0, 1) * 0.55)
    save(p.render(shadow=None), "gauge_fill", margin=[8, 5, 8, 5], content=[0, 0, 0, 0])
    # the glass: a shine across the top of the channel and a faint reflection below
    p = Piece(W, H, seed=613, period=(PER, 8), origin=(64, 18))
    band = p.rect(14, 12, W - 14, 19, r=4)
    p.paint((1, 0.97, 0.9), band * 0.22)
    low = p.rect(18, H - 16, W - 18, H - 13, r=2)
    p.paint((1, 0.95, 0.85), low * 0.08)
    img = p.render(shadow=None)
    save(img, "gauge_glass", margin=[18, 11, 18, 11], content=[0, 0, 0, 0])


@group("controls")
def scroll():
    W, H = 28, 128
    p = Piece(W, H, seed=606, period=(8, 64), origin=(10, 32))
    floor = p.rect(6, 2, W - 6, H - 2, r=7)
    p.add("well", floor, -p.bevel(floor, 4, 2))
    save(p.render(shadow=None), "scroll_track", margin=[6, 12, 6, 12], content=[2, 2, 2, 2])
    for st in ("normal", "hover"):
        p = Piece(W, H, seed=607, period=(8, 64), origin=(10, 32))
        cap = p.rect(4, 3, W - 4, H - 3, r=9)
        p.add("gold" if st == "hover" else "bronze", cap, p.bevel(cap, 2, 2), raise_by=0.5)
        core = p.rect(7, 8, W - 7, H - 8, r=6)
        p.add("iron", core, p.bevel(core, 4, 2), raise_by=1.5)
        save(p.render(shadow=(0.5, 1, 1.2, 0.5)), "scroll_grabber_" + st, margin=[6, 14, 6, 14], content=[2, 2, 2, 2])


# --- decoration -----------------------------------------------------------------


@group("decor")
def dividers():
    W, H = 512, 28
    p = Piece(W, H, seed=701)
    xx = np.linspace(0, 1, p.W, dtype=np.float32)[None, :]
    taper = np.clip(xx * 1.6, 0, 1)
    c = H / 2
    rod = p.rect(0, c - 2, W, c + 2) * (np.abs(np.linspace(-1, 1, p.H)[:, None]) * 0 + 1)
    thin = p.rect(0, c - 6, W, c - 5) + p.rect(0, c + 5, W, c + 6)
    m = np.clip(rod, 0, 1)
    p.add("gold", m * (taper > 0.02), p.bevel(m, 1.5, 1.6))
    p.add("gold", np.clip(thin, 0, 1) * (xx > 0.35), p.bevel(np.clip(thin, 0, 1), 0.5, 0.5))
    img = p.render(shadow=(0.6, 1.2, 1.5, 0.6))
    a = np.asarray(img).astype(np.float32)
    fade = np.clip(np.linspace(0, 1, img.width) * 1.8, 0, 1) ** 1.4
    a[..., 3] *= fade[None, :]
    save(Image.fromarray(a.astype(np.uint8), "RGBA"), "divider_line")
    # the knot in the middle
    W, H = 96, 40
    p = Piece(W, H, seed=702)
    cx, cy = W / 2, H / 2
    dia = p.poly([(cx - 22, cy), (cx, cy - 14), (cx + 22, cy), (cx, cy + 14)])
    p.add("gold", dia, p.bevel(dia, 4, 3.6), raise_by=1)
    inner = p.poly([(cx - 13, cy), (cx, cy - 8), (cx + 13, cy), (cx, cy + 8)])
    p.engrave(np.clip(dia * 0 + p.poly([(cx - 16, cy), (cx, cy - 10.5), (cx + 16, cy), (cx, cy + 10.5)]) - inner, 0, 1), 0.6, 1.0, 0.5)
    O.gem(p, cx, cy, 5, F.GEM, prongs=False)
    for sx in (-1, 1):
        O.rivet(p, cx + sx * 31, cy, 3.6)
        O.rivet(p, cx + sx * 41, cy, 2.4)
    save(p.render(shadow=(0.6, 1.2, 1.5, 0.6)), "divider_knot")


@group("decor")
def title_plaque():
    W, H = 384, 104
    PER = 128
    M = 128
    p = Piece(W, H, seed=703, period=(PER, 32), origin=(M, 36))
    E = 8
    pt = 26

    def plaque(e):
        return [(E + e, H / 2), (E + pt + e * 0.6, E + e), (W - E - pt - e * 0.6, E + e), (W - E - e, H / 2),
                (W - E - pt - e * 0.6, H - E - e), (E + pt + e * 0.6, H - E - e)]

    outer = p.poly(plaque(0))
    mid = p.poly(plaque(5))
    inner = p.poly(plaque(9))
    ring = np.clip(outer - mid, 0, 1)
    p.add("gold", ring, p.bevel(ring, 2.5, 3), raise_by=1.5)
    band = np.clip(mid - inner, 0, 1)
    p.add("iron", band, p.bevel(band, 1.5, 1))
    p.add("iron", inner, p.bevel(inner, 12, 2.6))
    p.hammer(inner, 0.6)
    fil = np.clip(p.poly(plaque(12)) - p.poly(plaque(14)), 0, 1)
    p.engrave(fil, 0.6, 1.0, 0.5)
    for sx in (0, 1):
        x = E + 3 if sx == 0 else W - E - 3
        ros = p.ellipses([(x + math.cos(a) * 6, H / 2 + math.sin(a) * 6, 5.5, 5.5) for a in (0, math.pi / 2, math.pi, 1.5 * math.pi)])
        p.add("gold", ros, p.bevel(ros, 2.5, 2.6), raise_by=2)
        O.gem(p, x, H / 2, 4, F.GEM, prongs=False)
    save(p.render(shadow=(1, 2, 3, 0.6)), "title_plaque", margin=[24, 20, 24, 20], expand=[4, 4, 4, 4], content=[40, 8, 40, 8])


@group("decor")
def crest():
    W, H = 520, 200
    p = Piece(W, H, seed=704)
    cx, cy = W / 2, H * 0.47
    if F.FACTION == "orks":
        # scrap plates bolted either side of the glyph, a pair of choppas behind it
        for side in (-1, 1):
            for k in range(3):
                x0 = cx + side * (46 + k * 52)
                y0 = cy - 30 + k * 10
                plate = p.poly([(x0, y0), (x0 + side * 58, y0 - 6 + k * 4), (x0 + side * 52, y0 + 40 - k * 6), (x0 + side * 4, y0 + 46 - k * 4)])
                p.add("iron", plate, p.bevel(plate, 5, 3, "round"), raise_by=0.6 + k * 0.4)
                p.hammer(plate, 1.1, seed=40 + k)
                O.rivets(p, [(x0 + side * 10, y0 + 8), (x0 + side * 44, y0 + 4 + k * 2)], 3.4, mat="iron")
            blade = p.poly([(cx + side * 40, cy + 50), (cx + side * 150, cy - 60), (cx + side * 168, cy - 56), (cx + side * 150, cy - 30),
                            (cx + side * 56, cy + 62)])
            p.add("silver", blade, p.bevel(blade, 4, 3), raise_by=0.2)
        stripe = p.rect(cx - 70, cy + 40, cx + 70, cy + 54)
        p.add("hazard", stripe, p.bevel(stripe, 3, 1.4), raise_by=1)
        p.paint((0.03, 0.025, 0.02), p.lines([[(x, cy + 30), (x + 18, cy + 64)] for x in range(int(cx - 90), int(cx + 80), 16)], 5) * stripe * 0.9)
        O.ork_glyph(p, cx, cy - 6, 112, mat="gold")
        save(p.render(shadow=(1.5, 3, 4, 0.65)), "crest")
        return
    O.wings(p, cx, cy, 210 if F.FACTION != "chaos" else 196, gap=26, rise=8, primaries=7 if F.FACTION != "chaos" else 5)
    halo = p.ring(cx, cy - 2, 50, 44)
    p.add("gold", halo, p.bevel(halo, 2.5, 3), raise_by=5)
    rays = p.polys([[(cx + math.cos(a) * 50, cy - 2 + math.sin(a) * 50), (cx + math.cos(a + 0.09) * 62, cy - 2 + math.sin(a + 0.09) * 62),
                     (cx + math.cos(a + 0.18) * 50, cy - 2 + math.sin(a + 0.18) * 50)] for a in np.linspace(math.pi, 2 * math.pi, 9)[:-1] + 0.1])
    p.add("gold", rays, p.bevel(rays, 2.5, 2.4), raise_by=4)
    disc = p.ellipse(cx, cy - 2, 44)
    p.add("iron", disc, p.bevel(disc, 8, 4), raise_by=5)
    if F.FACTION == "sororitas":
        O.fleur(p, cx, cy - 2, 74)
    elif F.FACTION == "chaos":
        O.chaos_star(p, cx, cy - 2, 38)
        O.gem(p, cx, cy - 2, 7, F.GEM, prongs=False)
    else:
        O.skull(p, cx, cy - 8, 60, glow=None)
    O.gem(p, cx, cy + 52, 7, F.GEM)
    save(p.render(shadow=(1.5, 3, 4, 0.65)), "crest")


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
    p.paint((0.16, 0.1, 0.05), ink * 0.85)
    n = p.noise(beta=1.8, seed=41)
    disc = p.ellipse(cx, cy, 70)
    d = p.dist(disc)
    blob = (d > n * 10).astype(np.float32)
    blob = ndimage_smooth(blob)
    p.add("wax", blob, p.bevel(blob, 16, 7, "round"))
    dip = p.ellipse(cx, cy, 50)
    p.lift(dip, -p.bevel(dip, 6, 4))
    O.skull(p, cx, cy - 8, 52, mat="wax")
    rim = p.ring(cx, cy, 52, 49)
    p.engrave(rim, 0.8, 1.2, 0.4)
    save(p.render(shadow=(2, 4, 5, 0.6)), "purity_seal")


@group("decor")
def pips():
    for on in (False, True):
        S = 32
        p = Piece(S, S, seed=706)
        O.gem(p, S / 2, S / 2, 7.5, "amber" if on else "garnet", prongs=False)
        if on:
            p.add_glow(p.ellipse(S / 2, S / 2, 6), "#ff8a20", radius=3, strength=0.9)
        else:
            p.paint((0.02, 0.0, 0.0), p.ellipse(S / 2, S / 2, 7.5) * 0.45)
        save(p.render(shadow=(0.5, 1, 1.2, 0.6), glow_under=("#ff8a20", 4, 0.5) if on else None), "pip_" + ("on" if on else "off"))


@group("decor")
def medallion():
    S = 136
    p = Piece(S, S, seed=707)
    c = S / 2
    outer = p.ring(c, c, 64, 58)
    p.add("gold", outer, p.bevel(outer, 3, 3.4), raise_by=1.5)
    beads = p.ellipses([(c + math.cos(a) * 61, c + math.sin(a) * 61, 2.4, 2.4) for a in np.linspace(0, math.tau, 33)[:-1]])
    p.add("gold", beads, p.dome(beads, 1.8) if False else p.bevel(beads, 1.6, 1.5), raise_by=2.5)
    band = p.ring(c, c, 58, 50)
    p.add("iron", band, p.bevel(band, 2.5, 2))
    p.hammer(band, 0.6)
    fil = p.ring(c, c, 50, 47)
    p.add("gold", fil, p.bevel(fil, 1.4, 1.4), raise_by=0.6)
    core = p.ellipse(c, c, 47)
    p.add("velvet", core, -p.bevel(core, 10, 2.5))
    d = p.dist(core)
    p.paint((0, 0, 0), core * (1 - np.clip(d / 12, 0, 1)) ** 2 * 0.6)
    save(p.render(shadow=(1, 2, 3, 0.6)), "medallion")


# --- the map screen's bars ---------------------------------------------------------


def _hud_bar(name, top):
    W, H = 256, 128
    M = 64
    PER = 128
    p = Piece(W, H, seed=801 if top else 802, period=(PER, 48), origin=(M, 32))
    body_y0, body_y1 = (0, 104) if top else (24, 128)
    body = p.rect(0, body_y0, W, body_y1)
    p.add("iron", body, p.bevel(body, 6, 2.5, "round"))
    p.hammer(body, 0.9)
    p.scratches(body, 30)
    for f in (0.18, 0.82):
        y = body_y0 + (body_y1 - body_y0) * f
        g = p.rect(0, y, W, y + 1.1)
        p.engrave(g, 0.7, 1.1, 0.5)
    ry = body_y1 if top else body_y0 - 7
    rim = p.rect(0, ry, W, ry + 7)
    p.add("gold", rim, p.bevel(rim, 2.5, 2.8), raise_by=1.2)
    studs = []
    for k in (0.25, 0.75):
        x = M + PER * k
        studs.append((x, ry + 3.5))
    O.rivets(p, studs, 2.6)
    img = p.render(shadow=(0, 3 if top else -3, 4, 0.8))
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
    p = Piece(S, S, seed=901)
    O.fleur(p, S / 2, S / 2 + 2, 170)
    O.gem(p, S / 2, S / 2 + 2 + (67 - 50) * 1.7, 7, "ruby", prongs=False)
    save(p.render(shadow=(1.5, 3, 4, 0.7)), "emblems/sororitas")
    p = Piece(S, S, seed=902)
    O.aquila(p, S / 2, S / 2 + 10, 196)
    O.gem(p, S / 2, S / 2 + 12, 6.5, "sapphire", prongs=False)
    save(p.render(shadow=(1.5, 3, 4, 0.7)), "emblems/space_marines")
    p = Piece(S, S, seed=903)
    O.ork_glyph(p, S / 2, S / 2 + 2, 160)
    save(p.render(shadow=(1.5, 3, 4, 0.7)), "emblems/orks")
    p = Piece(S, S, seed=904)
    O.chaos_star(p, S / 2, S / 2, 88)
    O.gem(p, S / 2, S / 2, 9, "garnet", prongs=False)
    save(p.render(shadow=(1.5, 3, 4, 0.7)), "emblems/chaos")


# --- interface icons ---------------------------------------------------------------
# Gold relief on nothing, drawn in a 100-unit box; saved 96 px, shown at 20-48 px.


def _icon(name, draw, seed=1000, size=96):
    p = Piece(size, size, seed=seed)
    s = size / 100.0

    def P(x, y):
        return (x * s, y * s)

    draw(p, P, s)
    save(p.render(shadow=(0.8, 1.6, 1.8, 0.75)), "icons/" + name)


def _gold(p, m, s, w=3.0, h=2.6, raise_by=0.0, mat="gold"):
    p.add(mat, m, p.bevel(m, w * s, h * s), raise_by=raise_by)


def ic_hourglass(p, P, s):
    caps = p.polys([[P(20, 10), P(80, 10), P(80, 19), P(20, 19)], [P(20, 81), P(80, 81), P(80, 90), P(20, 90)]])
    posts = p.lines([[P(25, 19), P(25, 81)], [P(75, 19), P(75, 81)]], 5 * s)
    glass = p.poly([P(32, 20), P(68, 20), P(68, 26), P(54, 46), P(54, 54), P(68, 74), P(68, 80), P(32, 80), P(32, 74), P(46, 54),
                    P(46, 46), P(32, 26)])
    p.add("well", glass, -p.bevel(glass, 3 * s, 1.5 * s))
    sand = p.polys([[P(36, 79), P(64, 79), P(57, 68), P(50, 62), P(43, 68)], [P(42, 32), P(58, 32), P(51, 42), P(49, 42)]])
    p.add("amber", sand, p.bevel(sand, 2 * s, 1.5 * s), raise_by=0.5)
    p.add_glow(sand, "#ff8a20", radius=2 * s, strength=0.35)
    _gold(p, np.clip(caps + posts, 0, 1), s, 2.5, 2.8, 1.0)
    edge = np.clip(glass - p.poly([P(35, 22), P(65, 22), P(65, 25), P(52, 45), P(52, 55), P(65, 75), P(65, 78), P(35, 78),
                                   P(35, 75), P(48, 55), P(48, 45), P(35, 25)]), 0, 1)
    _gold(p, edge, s, 0.8, 0.8, 0.5, mat="bronze")


def ic_next(p, P, s):
    a = p.polys([[P(14, 18), P(34, 18), P(62, 50), P(34, 82), P(14, 82), P(42, 50)],
                 [P(44, 18), P(64, 18), P(92, 50), P(64, 82), P(44, 82), P(72, 50)]])
    _gold(p, a, s, 4, 3.4)


def ic_stronghold(p, P, s):
    towers = p.polys([[P(10, 30), P(32, 30), P(32, 90), P(10, 90)], [P(68, 30), P(90, 30), P(90, 90), P(68, 90)]])
    crens = p.polys([[P(x, 20), P(x + 6, 20), P(x + 6, 31), P(x, 31)] for x in (10, 18.5, 26, 68, 76.5, 84)])
    wall = p.poly([P(30, 42), P(70, 42), P(70, 90), P(30, 90)])
    wcrens = p.polys([[P(x, 34), P(x + 6, 34), P(x + 6, 43), P(x, 43)] for x in (34, 47, 60)])
    m = np.clip(towers + crens + wall + wcrens, 0, 1)
    _gold(p, m, s, 2.5, 2.4)
    gate = p.poly([P(40, 90), P(40, 66), P(44, 58), P(50, 54), P(56, 58), P(60, 66), P(60, 90)])
    p.engrave(gate, depth=4 * s, width=5 * s, dirt=0.97)
    slits = p.lines([[P(21, 48), P(21, 62)], [P(79, 48), P(79, 62)]], 3 * s)
    p.engrave(slits, depth=2 * s, width=3 * s, dirt=0.95)
    flag = p.poly([P(50, 6), P(66, 11), P(50, 16)])
    pole = p.line([P(50, 6), P(50, 34)], 2.5 * s)
    _gold(p, np.clip(pole, 0, 1), s, 1, 1)
    p.add("ruby", flag, p.bevel(flag, 1.5 * s, 1.2 * s), raise_by=0.5)


def ic_helm(p, P, s):
    dome = p.poly([P(22, 50), P(24, 30), P(34, 16), P(50, 10), P(66, 16), P(76, 30), P(78, 50), P(78, 70), P(68, 86), P(56, 92),
                   P(44, 92), P(32, 86), P(22, 70)])
    _gold(p, dome, s, 10, 7)
    crest = p.poly([P(46, 4), P(54, 4), P(54, 40), P(46, 40)])
    p.add("ruby", crest, p.bevel(crest, 2.5 * s, 2.5 * s), raise_by=4 * s)
    visor = p.poly([P(28, 44), P(46, 50), P(54, 50), P(72, 44), P(72, 52), P(56, 58), P(56, 84), P(44, 84), P(44, 58), P(28, 52)])
    p.engrave(visor, depth=4 * s, width=4.5 * s, dirt=0.97)


def ic_quill(p, P, s):
    vane = []
    for i in range(16):
        t = i / 15
        x = 84 - t * 54
        y = 10 + t * 54
        w = 20 * math.sin(math.pi * min(1, t * 1.12)) ** 0.7
        vane.append((x, y, w))
    left = [P(x - w * 0.7, y - w * 0.7) for x, y, w in vane]
    right = [P(x + w * 0.7, y + w * 0.7) for x, y, w in vane]
    m = p.poly(left + right[::-1])
    _gold(p, m, s, 5, 3.5)
    barbs = p.lines([[P(x - w * 0.6, y - w * 0.6), P(x + 2, y - 2)] for x, y, w in vane[2:14:2]] +
                    [[P(x + w * 0.6, y + w * 0.6), P(x + 2, y - 2)] for x, y, w in vane[2:14:2]], 1.2 * s)
    p.engrave(barbs * m, depth=1 * s, width=1.4 * s, dirt=0.6)
    shaft = p.line([P(88, 6), P(20, 74)], 4.5 * s)
    _gold(p, shaft, s, 1.2, 1.5, 1.0)
    nib = p.poly([P(22, 70), P(28, 76), P(12, 90)])
    p.add("iron", nib, p.bevel(nib, 2 * s, 2 * s), raise_by=1.0)
    ink = p.ellipse(*P(16, 88), 6 * s, 3 * s)
    p.paint((0.05, 0.02, 0.01), ink * 0.0)


def ic_scroll(p, P, s):
    sheet = p.poly([P(22, 24), P(78, 24), P(78, 76), P(22, 76)])
    p.add("parchment", sheet, p.bevel(sheet, 3 * s, 1.2 * s))
    lines = p.lines([[P(30, y), P(70 - (k % 2) * 10, y)] for k, y in enumerate((34, 42, 50, 58, 66))], 2.2 * s)
    p.paint((0.2, 0.12, 0.05), lines * sheet * 0.85)
    rolls = p.polys([[P(10, 18), P(26, 18), P(26, 82), P(10, 82)], [P(74, 18), P(90, 18), P(90, 82), P(74, 82)]])
    _gold(p, rolls, s, 7, 4, 1.0)
    knobs = p.ellipses([(18 * s, 14 * s, 5 * s, 4 * s), (82 * s, 14 * s, 5 * s, 4 * s), (18 * s, 86 * s, 5 * s, 4 * s),
                        (82 * s, 86 * s, 5 * s, 4 * s)])
    p.add("gold", knobs, p.dome(knobs, 2.5 * s), raise_by=1.0)


def ic_door(p, P, s):
    arch = [P(14, 92), P(14, 44)] + O.bezier(P(14, 44), P(14, 22), P(34, 10), P(50, 4), 10)[1:] + \
        O.bezier(P(50, 4), P(66, 10), P(86, 22), P(86, 44), 10)[1:] + [P(86, 92)]
    m = p.poly(arch)
    _gold(p, m, s, 5, 3.5)
    inner = [P(24, 88), P(24, 46)] + O.bezier(P(24, 46), P(24, 30), P(38, 20), P(50, 15), 10)[1:] + \
        O.bezier(P(50, 15), P(62, 20), P(76, 30), P(76, 46), 10)[1:] + [P(76, 88)]
    im = p.poly(inner)
    p.add("iron", im, p.bevel(im, 3 * s, 1.5 * s), raise_by=-1)
    seam = p.line([P(50, 16), P(50, 88)], 2 * s)
    p.engrave(seam, 1.5 * s, 2 * s, 0.9)
    bands = p.lines([[P(25, 40), P(75, 40)], [P(25, 70), P(75, 70)]], 4 * s)
    _gold(p, bands * im, s, 1.5, 1.5, 0.5, mat="bronze")
    rings = p.ring(42 * s, 56 * s, 5 * s, 3 * s) + p.ring(58 * s, 56 * s, 5 * s, 3 * s)
    _gold(p, np.clip(rings, 0, 1), s, 1, 1.2, 1.5)


def ic_cog(p, P, s):
    teeth = []
    for k in range(8):
        a = k / 8 * math.tau
        c, sn = math.cos(a), math.sin(a)
        nx, ny = -sn, c
        pts = []
        for r, w in ((30, 9), (44, 6.5), (44, -6.5), (30, -9)):
            pts.append(P(50 + c * r + nx * w, 50 + sn * r + ny * w))
        teeth.append(pts)
    body = np.clip(p.polys(teeth) + p.ellipse(*P(50, 50), 34 * s), 0, 1)
    _gold(p, body, s, 4, 3.2)
    hole = p.ellipse(*P(50, 50), 13 * s)
    p.engrave(hole, 3 * s, 5 * s, 0.97)
    ring = p.ring(*P(50, 50), 24 * s, 21 * s)
    p.engrave(ring, 0.8 * s, 1.5 * s, 0.6)


def ic_shield(p, P, s):
    sh = [P(16, 14)] + O.bezier(P(16, 14), P(36, 8), P(64, 8), P(84, 14), 8)[1:] + \
        O.bezier(P(84, 14), P(86, 50), P(74, 76), P(50, 94), 12)[1:] + O.bezier(P(50, 94), P(26, 76), P(14, 50), P(16, 14), 12)[1:]
    m = p.poly(sh)
    _gold(p, m, s, 6, 4)
    inner = [P(24, 20)] + O.bezier(P(24, 20), P(40, 16), P(60, 16), P(76, 20), 8)[1:] + \
        O.bezier(P(76, 20), P(77, 50), P(68, 70), P(50, 85), 12)[1:] + O.bezier(P(50, 85), P(32, 70), P(23, 50), P(24, 20), 12)[1:]
    im = p.poly(inner)
    p.add("iron", im, p.bevel(im, 4 * s, 2 * s), raise_by=0.5)
    cross = p.polys([[P(46, 22), P(54, 22), P(54, 78), P(46, 78)], [P(30, 38), P(70, 38), P(70, 46), P(30, 46)]])
    _gold(p, cross * im, s, 2, 2, 1.0)


def ic_star(p, P, s):
    pts = []
    for k in range(16):
        a = k / 16 * math.tau - math.pi / 2
        r = 46 if k % 4 == 0 else (30 if k % 2 == 0 else 15)
        pts.append(P(50 + math.cos(a) * r, 50 + math.sin(a) * r))
    m = p.poly(pts)
    _gold(p, m, s, 7, 5)
    O.gem(p, 50 * s, 50 * s, 8 * s, "sapphire", prongs=False)


def ic_automate(p, P, s):
    ic_cog(p, lambda x, y: P(x * 0.8 + 4, y * 0.8 + 16), s * 0.8)
    blade = p.poly([P(84, 8), P(92, 16), P(36, 72), P(28, 64)])
    _gold(p, blade, s, 2.5, 2.5, 4.0)
    guard = p.poly([P(20, 60), P(26, 54), P(46, 74), P(40, 80)])
    _gold(p, guard, s, 2, 2.2, 5.0)
    grip = p.line([P(28, 72), P(14, 86)], 6 * s)
    p.add("iron", grip, p.bevel(grip, 2 * s, 2 * s), raise_by=5.0)
    O.rivet(p, 12 * s, 88 * s, 4.5 * s)


def ic_speed(p, P, s):
    ic_next(p, P, s)


def ic_next_hero(p, P, s):
    """A helm with a chevron: the next hero."""
    ic_helm(p, lambda x, y: P(x * 0.72 + 2, y * 0.72 + 14), s * 0.72)
    a = p.poly([P(66, 26), P(80, 26), P(98, 50), P(80, 74), P(66, 74), P(84, 50)])
    _gold(p, a, s, 3.5, 3.0, 1.0)


def ic_crossed_swords(p, P, s):
    for flip in (1, -1):
        def Q(x, y):
            return P(x if flip == 1 else 100 - x, y)
        blade = p.poly([Q(80, 10), Q(88, 18), Q(30, 76), Q(22, 68)])
        _gold(p, blade, s, 2.5, 2.5, 2.0 if flip == 1 else 0.5)
        guard = p.poly([Q(14, 60), Q(20, 54), Q(42, 76), Q(36, 82)])
        _gold(p, guard, s, 2, 2.2, 2.5 if flip == 1 else 1.0)
        grip = p.line([Q(24, 74), Q(12, 86)], 6 * s)
        p.add("iron", grip, p.bevel(grip, 2 * s, 2 * s), raise_by=2.5)


def ic_close(p, P, s):
    """A riveted saltire: closes a window."""
    bars = p.polys([[P(14, 24), P(24, 14), P(86, 76), P(76, 86)], [P(76, 14), P(86, 24), P(24, 86), P(14, 76)]])
    _gold(p, bars, s, 4, 3.2)
    groove = p.lines([[P(22, 22), P(78, 78)], [P(78, 22), P(22, 78)]], 1.6 * s)
    p.engrave(groove * bars, 0.8 * s, 1.6 * s, 0.7)
    O.rivet(p, 50 * s, 50 * s, 9 * s)


@group("icons")
def icons():
    for name, fn in (("end_turn", ic_hourglass), ("next_hero", ic_next_hero), ("stronghold", ic_stronghold), ("hero", ic_helm),
                     ("save", ic_quill), ("load", ic_scroll), ("menu", ic_door), ("settings", ic_cog), ("wait", ic_hourglass),
                     ("defend", ic_shield), ("power", ic_star), ("automate", ic_automate), ("speed", ic_speed), ("close", ic_close)):
        _icon(name, fn)


def ic_codex(p, P, s):
    """A closed tome bound in iron with a gilt skull and clasps: the codex."""
    cover = p.poly([P(20, 10), P(80, 10), P(84, 14), P(84, 86), P(80, 90), P(20, 90)])
    p.add("ruby", cover, p.bevel(cover, 4 * s, 2.5 * s))
    pages = p.poly([P(80, 14), P(88, 18), P(88, 92), P(24, 92), P(20, 90), P(80, 90)])
    p.add("parchment", np.clip(pages - cover, 0, 1), p.bevel(pages, 1.5 * s, 1 * s), raise_by=-1)
    spine = p.poly([P(14, 10), P(26, 10), P(26, 90), P(14, 90)])
    _gold(p, spine, s, 3, 3, 1.0)
    bands = p.lines([[P(15, 24), P(25, 24)], [P(15, 50), P(25, 50)], [P(15, 76), P(25, 76)]], 2.5 * s)
    p.engrave(bands * spine, 1 * s, 1.5 * s, 0.8)
    frame = p.ring(*P(54, 48), 22 * s, 18 * s)
    _gold(p, frame, s, 2, 2, 1.5)
    O.skull(p, 54 * s, 46 * s, 26 * s)
    clasps = p.polys([[P(78, 26), P(90, 26), P(90, 34), P(78, 34)], [P(78, 66), P(90, 66), P(90, 74), P(78, 74)]])
    _gold(p, clasps, s, 1.5, 1.8, 2.0)
    O.rivet(p, 86 * s, 30 * s, 2.5 * s)
    O.rivet(p, 86 * s, 70 * s, 2.5 * s)


def ic_spellbook(p, P, s):
    """An open book with a burning star over its pages: the spellbook."""
    left = p.poly([P(8, 40), P(30, 34), P(50, 40), P(50, 88), P(30, 82), P(8, 88)])
    right = p.poly([P(50, 40), P(70, 34), P(92, 40), P(92, 88), P(70, 82), P(50, 88)])
    p.add("parchment", np.clip(left + right, 0, 1), p.bevel(np.clip(left + right, 0, 1), 3 * s, 1.2 * s))
    lines = p.lines([[P(14, 50 + k * 8), P(44, 50 + k * 8 - 3)] for k in range(4)] +
                    [[P(56, 50 + k * 8 - 3), P(86, 50 + k * 8)] for k in range(4)], 1.8 * s)
    p.paint((0.2, 0.12, 0.05), lines * np.clip(left + right, 0, 1) * 0.8)
    edge = p.lines([[P(8, 88), P(30, 82), P(50, 88), P(70, 82), P(92, 88)]], 4 * s)
    _gold(p, edge, s, 1.5, 1.6, 1.0)
    spine = p.line([P(50, 40), P(50, 90)], 3 * s)
    _gold(p, spine, s, 1, 1.2, 1.5)
    pts = []
    for k in range(16):
        a = k / 16 * math.tau - math.pi / 2
        r = 24 if k % 4 == 0 else (15 if k % 2 == 0 else 7)
        pts.append(P(50 + math.cos(a) * r, 22 + math.sin(a) * r))
    star = p.poly(pts)
    _gold(p, star, s, 3, 3, 2.0)
    O.gem(p, 50 * s, 22 * s, 5 * s, "sapphire", prongs=False)
    p.add_glow(star, "#ffb040", radius=4 * s, strength=0.3)


@group("book_icons")
def book_icons():
    for name, fn in (("codex", ic_codex), ("spellbook", ic_spellbook)):
        _icon(name, fn)


def ic_coin(p, P, s):
    coin = p.ellipse(*P(50, 50), 40 * s)
    _gold(p, coin, s, 6, 4)
    rim = p.ring(*P(50, 50), 33 * s, 30 * s)
    p.engrave(rim, 1.2 * s, 2 * s, 0.6)
    O.skull(p, 50 * s, 46 * s, 34 * s)


def ic_drop(p, P, s):
    drop = [P(50, 6)] + O.bezier(P(50, 6), P(62, 30), P(82, 48), P(80, 66), 12)[1:] + \
        O.bezier(P(80, 66), P(78, 86), P(62, 94), P(50, 94), 10)[1:] + O.bezier(P(50, 94), P(38, 94), P(22, 86), P(20, 66), 10)[1:] + \
        O.bezier(P(20, 66), P(18, 48), P(38, 30), P(50, 6), 12)[1:]
    m = p.poly(drop)
    _gold(p, m, s, 3, 3)
    inner = [P(50, 18)] + O.bezier(P(50, 18), P(60, 36), P(72, 50), P(71, 66), 10)[1:] + \
        O.bezier(P(71, 66), P(70, 80), P(60, 86), P(50, 86), 8)[1:] + O.bezier(P(50, 86), P(40, 86), P(30, 80), P(29, 66), 8)[1:] + \
        O.bezier(P(29, 66), P(28, 50), P(40, 36), P(50, 18), 10)[1:]
    im = p.poly(inner)
    p.add("amber", im, p.dome(im, 6 * s), raise_by=1.0)
    p.add_glow(im, "#ff8a20", radius=3 * s, strength=0.35)
    # a flame burning in the fuel: this is Promethium, not water or blood
    flame = [P(50, 44)] + O.bezier(P(50, 44), P(56, 56), P(64, 62), P(62, 72), 8)[1:] + \
        O.bezier(P(62, 72), P(61, 79), P(56, 82), P(50, 82), 6)[1:] + O.bezier(P(50, 82), P(44, 82), P(38, 78), P(38, 71), 6)[1:] + \
        O.bezier(P(38, 71), P(38, 64), P(44, 60), P(45, 54), 6)[1:] + O.bezier(P(45, 54), P(48, 58), P(48, 50), P(50, 44), 4)[1:]
    fm = p.poly(flame)
    p.paint((1.0, 0.86, 0.45), fm * 0.85)
    core = p.ellipse(*P(50, 73), 6 * s, 7 * s)
    p.paint((1.0, 0.97, 0.82), core * 0.8)
    p.add_glow(fm, "#ffd070", radius=2 * s, strength=0.5)


def ic_reliquary(p, P, s):
    base = p.polys([[P(18, 78), P(82, 78), P(88, 92), P(12, 92)], [P(30, 66), P(70, 66), P(74, 78), P(26, 78)]])
    _gold(p, base, s, 2.5, 2.5)
    O.skull(p, 50 * s, 38 * s, 50 * s)
    O.gem(p, 50 * s, 85 * s, 4 * s, "ruby", prongs=False)


def _fang(p, P, s, mat="ivory"):
    fang = [P(28, 30)] + O.bezier(P(28, 30), P(26, 56), P(36, 78), P(30, 97), 14)[1:] + \
        O.bezier(P(30, 97), P(58, 80), P(76, 56), P(72, 30), 16)[1:]
    root = [P(31, 32)] + O.bezier(P(31, 32), P(30, 16), P(38, 4), P(50, 4), 8)[1:] + \
        O.bezier(P(50, 4), P(62, 4), P(70, 16), P(69, 32), 8)[1:]
    fm = p.poly(fang)
    m = np.clip(fm + p.poly(root), 0, 1)
    p.add(mat, m, p.bevel(m, 10 * s, 7 * s) + p.dome(fm, 5 * s))
    return m


def ic_tooth(p, P, s):
    """Two big Ork fangs bound with a crude gilt band: teef are what Orks pay with."""
    back = _fang(p, lambda x, y: P((100 - x) * 0.84 + 22, y * 0.84 + 2), s * 0.84)
    front = _fang(p, lambda x, y: P(x * 0.9 - 4, y * 0.9 + 6), s * 0.9)
    p.lift(front, 4 * s)
    m = np.clip(back + front, 0, 1)
    cracks = p.lines([[P(40, 50), P(37, 61), P(40, 69)], [P(28, 64), P(30, 72)], [P(70, 44), P(73, 54)]], 1.4 * s)
    p.engrave(cracks * m, 0.9 * s, 1.5 * s, 0.85)
    band = p.poly([P(12, 26), P(90, 22), P(91, 35), P(13, 39)])
    _gold(p, band, s, 2.6, 2.6, 6.0)
    wire = p.lines([[P(14, 30), P(89, 26)], [P(14, 35), P(90, 31)]], 1.5 * s)
    p.engrave(wire * band, 0.7 * s, 1.3 * s, 0.75)
    O.rivets(p, [(18 * s, 32 * s), (51 * s, 30.5 * s), (85 * s, 28.5 * s)], 4 * s, mat="bronze")


def ic_swords(p, P, s):
    ic_crossed_swords(p, P, s)


def ic_heart(p, P, s):
    heart = [P(50, 90)] + O.bezier(P(50, 90), P(30, 72), P(8, 56), P(10, 34), 12)[1:] + \
        O.bezier(P(10, 34), P(12, 14), P(40, 8), P(50, 28), 12)[1:] + O.bezier(P(50, 28), P(60, 8), P(88, 14), P(90, 34), 12)[1:] + \
        O.bezier(P(90, 34), P(92, 56), P(70, 72), P(50, 90), 12)[1:]
    m = p.poly(heart)
    p.add("ruby", m, p.bevel(m, 10 * s, 7 * s), raise_by=0.5)
    rim = np.clip(m - p.poly([(x * 0.86 + 7 * s, y * 0.86 + 6 * s) for x, y in heart]), 0, 1)
    _gold(p, rim, s, 2, 2, 1.0)


def ic_sword(p, P, s):
    blade = p.poly([P(50, 4), P(57, 14), P(57, 64), P(43, 64), P(43, 14)])
    _gold(p, blade, s, 3, 2.5, mat="gold")
    fuller = p.line([P(50, 14), P(50, 60)], 2.5 * s)
    p.engrave(fuller, 1 * s, 2 * s, 0.6)
    guard = p.poly([P(26, 64), P(74, 64), P(70, 72), P(30, 72)])
    _gold(p, guard, s, 2, 2.5, 1.5)
    grip = p.rect(*P(45, 72), *P(55, 88))
    p.add("iron", grip, p.bevel(grip, 2 * s, 2 * s), raise_by=1.0)
    O.rivet(p, 50 * s, 91 * s, 6 * s)


def ic_boot(p, P, s):
    boot = [P(30, 8), P(60, 8), P(60, 56), P(86, 66), P(90, 80), P(88, 90), P(20, 90), P(22, 60)]
    m = p.poly(boot)
    _gold(p, m, s, 5, 3.5)
    sole = p.rect(*P(18, 84), *P(90, 92), r=2 * s)
    p.add("iron", sole, p.bevel(sole, 2 * s, 2 * s), raise_by=1)
    cuff = p.rect(*P(26, 8), *P(64, 18), r=2 * s)
    _gold(p, cuff, s, 2, 2, 1.5)
    laces = p.lines([[P(34, 30 + k * 9), P(56, 26 + k * 9)] for k in range(3)], 2 * s)
    p.engrave(laces * m, 1 * s, 2 * s, 0.7)


@group("icons")
def stat_icons():
    for name, fn in (("req", ic_coin), ("teef", ic_tooth), ("prom", ic_drop), ("relics", ic_reliquary), ("attack", ic_swords),
                     ("defense", ic_shield), ("health", ic_heart), ("damage", ic_sword), ("move", ic_boot)):
        _icon(name, fn)


# --- mouse cursors -------------------------------------------------------------------
# What a click would do, shown on the pointer as on an old strategy map (decision 0021):
# a gilt arrow, a boot to march, crossed blades to attack, a reticle to shoot, a gate to
# enter, a banner to claim, the psychic star to cast, a saltire where nothing can go and
# an hourglass while the computer or a march is busy. Each is outlined in black so it
# reads on gilt, ash and shroud alike. Saved 64 px; scripts/ui/cursors.gd shows them at
# 32 px (more on a large window) and knows each one's hot spot.

CURSOR = 64


def _cursor(name, draw, seed=1300):
    p = Piece(CURSOR, CURSOR, seed=seed)
    s = CURSOR / 100.0

    def P(x, y):
        return (x * s, y * s)

    draw(p, P, s)
    img = p.render(shadow=None)
    a = np.asarray(img, np.float32)[..., 3] / 255.0
    # a black rim two pixels wide and a soft shadow down and right, under the metal
    from scipy import ndimage as nd
    rim = nd.grey_dilation(a, size=(5, 5))
    rim = np.clip(nd.gaussian_filter(rim, 0.6) * 1.4, 0, 1)
    sh = nd.shift(nd.gaussian_filter(a, 2.0), (2.5, 2.0), order=1, mode="constant") * 0.55
    under = np.clip(np.maximum(rim * 0.92, sh), 0, 1)
    base = np.zeros((CURSOR, CURSOR, 4), np.float32)
    base[..., 0:3] = np.array([0.02, 0.012, 0.006], np.float32)
    base[..., 3] = under
    top = np.asarray(img, np.float32) / 255.0
    ta = top[..., 3:4]
    out_a = ta + base[..., 3:4] * (1 - ta)
    rgb = (top[..., :3] * ta + base[..., :3] * base[..., 3:4] * (1 - ta)) / np.maximum(out_a, 1e-6)
    out = np.dstack([rgb, out_a])
    save(Image.fromarray((np.clip(out, 0, 1) * 255 + 0.5).astype(np.uint8), "RGBA"), "cursors/" + name)


def cur_pointer(p, P, s):
    arrow = [P(10, 6), P(10, 80), P(28, 64), P(42, 94), P(56, 88), P(42, 58), P(66, 58)]
    m = p.poly(arrow)
    _gold(p, m, s, 5, 3.6)
    inner = p.poly([P(17, 22), P(17, 62), P(29, 52), P(48, 52)])
    p.add("iron", inner, p.bevel(inner, 3 * s, 1.5 * s), raise_by=-0.5)
    O.gem(p, 24 * s, 44 * s, 4.5 * s, "ruby", prongs=False)


def cur_boot(p, P, s):
    ic_boot(p, lambda x, y: P(x * 0.86 + 7, y * 0.86 + 7), s * 0.86)


def cur_swords(p, P, s):
    ic_crossed_swords(p, lambda x, y: P(x * 0.9 + 5, y * 0.9 + 5), s * 0.9)


def cur_reticle(p, P, s):
    ring = p.ring(*P(50, 50), 34 * s, 27 * s)
    _gold(p, ring, s, 2.5, 2.4)
    ticks = p.polys([[P(47, 4), P(53, 4), P(53, 30), P(47, 30)], [P(47, 70), P(53, 70), P(53, 96), P(47, 96)],
                     [P(4, 47), P(30, 47), P(30, 53), P(4, 53)], [P(70, 47), P(96, 47), P(96, 53), P(70, 53)]])
    _gold(p, ticks, s, 1.8, 2.0, 0.6)
    O.gem(p, 50 * s, 50 * s, 6 * s, "ruby", prongs=False)
    p.add_glow(p.ellipse(*P(50, 50), 6 * s), "#ff3a10", radius=3 * s, strength=0.5)


def cur_gate(p, P, s):
    ic_stronghold(p, lambda x, y: P(x * 0.86 + 7, y * 0.86 + 7), s * 0.86)


def cur_banner(p, P, s):
    pole = p.line([P(22, 6), P(22, 94)], 6 * s)
    _gold(p, pole, s, 2, 2.2, 1.0)
    O.rivet(p, 22 * s, 7 * s, 6 * s)
    cloth = [P(26, 14), P(84, 14), P(84, 58), P(70, 50), P(56, 60), P(42, 50), P(26, 58)]
    m = p.poly(cloth)
    p.add("ruby", m, p.bevel(m, 4 * s, 2.5 * s), raise_by=0.5)
    trim = np.clip(m - p.poly([(x * 0.84 + 7 * s, y * 0.84 + 4 * s) for x, y in cloth]), 0, 1)
    _gold(p, trim, s, 1.2, 1.2, 1.0)
    O.skull(p, 55 * s, 33 * s, 22 * s)


def cur_star(p, P, s):
    ic_star(p, lambda x, y: P(x * 0.92 + 4, y * 0.92 + 4), s * 0.92)


def cur_blocked(p, P, s):
    ring = p.ring(*P(50, 50), 40 * s, 30 * s)
    bar = p.poly([P(24, 30), P(30, 24), P(76, 70), P(70, 76)])
    m = np.clip(ring + bar, 0, 1)
    p.add("ruby", m, p.bevel(m, 3 * s, 3 * s), raise_by=0.5)
    rim = np.clip(p.ring(*P(50, 50), 41 * s, 38.5 * s), 0, 1)
    _gold(p, rim, s, 1.0, 1.0, 1.2, mat="bronze")


def cur_hourglass(p, P, s):
    ic_hourglass(p, lambda x, y: P(x * 0.86 + 7, y * 0.86 + 7), s * 0.86)


@group("cursors")
def cursors():
    for name, fn in (("pointer", cur_pointer), ("move", cur_boot), ("attack", cur_swords), ("shoot", cur_reticle),
                     ("enter", cur_gate), ("visit", cur_banner), ("cast", cur_star), ("blocked", cur_blocked),
                     ("busy", cur_hourglass)):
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
    sheet = Image.new("RGBA", (W, H), (58, 52, 46, 255))
    for x, y, im in pos:
        sheet.alpha_composite(im, (x, y))
    sheet.save(path)
    print("sheet", path)


SLICES_GD = "scripts/ui/ui_slices.gd"
# The groups each faction gets its own of, and the pieces in them that stay shared.
LIVERY_GROUPS = ("frames", "buttons", "controls", "decor", "hud", "map")
DARK_GROUPS = ("hud", "buttons", "controls", "decor")   # words stand on these: a white livery keeps them dark
NOT_LIVERIED = ("parchment", "menu_buttons", "purity_seal", "pips", "map_tag", "mark_lair")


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
    a = ap.parse_args()
    F.OUT = a.out
    slices_path = os.path.join(F.OUT, "slices.json")
    if os.path.exists(slices_path):
        F.SLICES.update(json.load(open(slices_path)))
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
                    worn, trim = dict(F.LIVERY), F.TRIM
                    if F.DARK_MATS and g in DARK_GROUPS:
                        F.LIVERY.update(F.DARK_MATS)
                        F.TRIM = F.DARK_TRIM or F.TRIM
                    for fn in fns:
                        if fn.__name__ in NOT_LIVERIED:
                            continue
                        fn()
                    F.LIVERY.clear()
                    F.LIVERY.update(worn)
                    F.TRIM = trim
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
