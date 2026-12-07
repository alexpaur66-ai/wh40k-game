"""Larger pieces the town models are made of: halls, towers, chimneys, statues, braziers
(decision 0019). Each takes a Kit and a style dict:

  win    "lancet" | "arch" | "slit"     window shape
  frame  material name or None          stone surround of windows
  wonky  0..1                           how crooked (Orks)
"""

import math
import random


_DARK = random.Random(99)


def _win(k, st, pos, w, h, rot=0.0, mat="glow"):
    """A window: some lit, some dark, all with mullions so they read as glass."""
    if mat == "glow" and _DARK.random() < 0.3:
        mat = "void"
    kind = st.get("win", "lancet")
    if kind == "lancet":
        k.lancet(pos, w, h, mat, rot=rot, frame=st.get("frame"))
    elif kind == "arch":
        k.arch(pos, w, h, mat, rot=rot, frame=st.get("frame"))
    else:
        k.slit(pos, w, h * 0.7, mat, rot=rot)
        h = h * 0.7
    bar = st.get("frame") or "stone_dark"
    if w > 0.45 and kind != "slit":
        r = math.radians(rot)
        ox, oy = math.sin(r) * 0.2, -math.cos(r) * 0.2
        k.box((pos[0] + ox, pos[1] + oy, pos[2]), (0.07, 0.07, h * 0.92), bar, rot=rot)
        k.box((pos[0] + ox, pos[1] + oy, pos[2] + h * 0.45), (w * 0.95, 0.07, 0.07), bar, rot=rot)


def _jit(st, rnd, amt=1.0):
    wk = st.get("wonky", 0.0)
    if not wk:
        return (0.0, 0.0)
    return (rnd.uniform(-4, 4) * wk * amt, rnd.uniform(-4, 4) * wk * amt)


def hall(k, st, w, d, h, x=0.0, y=0.0, z=0.0, roof="gable", roof_h=None, wall="stone", rows=1, n=3,
         win_w=0.8, win_h=2.0, door=True, side=True, buttress=False, door_mat="void", roof_mat="roof",
         trim=None, win_mat="glow", seed=1):
    """A rectangular hall facing -Y with windows on the front and the sides and a roof."""
    rnd = random.Random(seed)
    k.box((x, y, z), (w, d, h), wall, tilt=_jit(st, rnd, 0.4))
    yf = y - d / 2
    row_h = h / rows
    for r in range(rows):
        zr = z + row_h * r + row_h * 0.25
        wh = min(win_h, row_h * 0.6)
        for i in range(n):
            xi = x - w / 2 + w * (i + 0.5) / n
            if door and r == 0 and n % 2 == 1 and i == n // 2:
                continue
            _win(k, st, (xi, yf, zr), win_w, wh, 0.0, win_mat)
        if side:
            ns = max(1, int(d / 3.2))
            for j in range(ns):
                yj = y - d / 2 + d * (j + 0.5) / ns
                _win(k, st, (x + w / 2, yj, zr), win_w * 0.9, wh, 90.0, win_mat)
                _win(k, st, (x - w / 2, yj, zr), win_w * 0.9, wh, -90.0, win_mat)
    if door:
        dw = min(2.2, w * 0.28)
        _door(k, st, (x, yf, z), dw, min(h * 0.55, dw * 1.7), door_mat)
    if buttress:
        nb = n + 1
        for i in range(nb):
            xi = x - w / 2 + w * i / (nb - 1)
            k.buttress((xi, yf, z), h * 0.8, 0.9, wall, w=0.55)
    if trim:
        k.box((x, y, z + h - 0.35), (w + 0.25, d + 0.25, 0.35), trim)
    rh = roof_h if roof_h is not None else w * 0.45
    _roof(k, st, roof, x, y, z + h, w, d, rh, roof_mat, wall, rnd)


def _door(k, st, pos, w, h, mat):
    kind = st.get("win", "lancet")
    fr = st.get("frame")
    if kind == "lancet":
        k.lancet(pos, w, h, mat, frame=fr)
    elif kind == "arch":
        k.arch(pos, w, h, mat, frame=fr)
    else:
        k.slit(pos, w, h / 0.7, mat)


def _roof(k, st, roof, x, y, z, w, d, rh, mat, wall, rnd):
    if roof == "gable":
        k.gable((x, y, z), w, d, rh, mat)
    elif roof == "gable_y":
        k.gable((x, y, z), d, w, rh, mat, rot=90)
    elif roof == "hip":
        k.pyramid((x, y, z), w + 0.6, d + 0.6, rh, mat)
    elif roof == "flat":
        k.box((x, y, z), (w + 0.3, d + 0.3, 0.35), wall)
        k.crenels((x, y, z + 0.35), w, d, wall, size=0.55, gap=0.55, h=0.6)
    elif roof == "spiky":
        k.box((x, y, z), (w + 0.4, d + 0.4, 0.4), wall)
        n = max(3, int(w / 1.6))
        for i in range(n):
            xi = x - w / 2 + w * i / (n - 1)
            k.cone((xi, y - d / 2, z + 0.4), 0.3, 1.6 + rnd.uniform(0, 0.8), "gold", n=5)
            k.cone((xi, y + d / 2, z + 0.4), 0.3, 1.4 + rnd.uniform(0, 0.8), "gold", n=5)
        k.pyramid((x, y, z + 0.4), w * 0.8, d * 0.7, rh, mat)
    elif roof == "shed":
        k.box((x, y + 0.2, z), (w + 0.8, d + 1.0, 0.25), mat, tilt=(-9.0, rnd.uniform(-4, 4)))
    elif roof == "dome":
        k.cyl((x, y, z), min(w, d) * 0.42, 0.8, wall, n=16)
        k.dome((x, y, z + 0.8), min(w, d) * 0.42, mat, segs=20)
    elif roof == "none":
        pass


def tower(k, st, r, h, x=0.0, y=0.0, z=0.0, sides=8, roof="spire", roof_h=None, wall="stone",
          roof_mat="roof", wins=2, win_mat="glow", crenel=False, seed=2):
    """A round or many-sided tower with windows round it and a roof."""
    rnd = random.Random(seed)
    k.frustum((x, y, z), r, r * 0.92, h, wall, n=sides, tilt=_jit(st, rnd, 0.5))
    for lvl in range(wins):
        zl = z + h * (0.3 + 0.55 * lvl / max(1, wins))
        for a in (-50.0, 0.0, 50.0):
            ra = math.radians(a)
            px, py = x + math.sin(ra) * r * 0.93, y - math.cos(ra) * r * 0.93
            _win(k, st, (px, py, zl), r * 0.45, min(2.0, h * 0.18), a, win_mat)
    zt = z + h
    rh = roof_h if roof_h is not None else r * 3.0
    if crenel or roof in ("crenel",):
        k.cyl((x, y, zt), r * 1.12, 0.5, wall, n=sides)
        k.ring_crenels((x, y, zt + 0.5), r * 1.02, wall, n=max(6, sides), size=0.45, h=0.55)
    if roof == "spire":
        k.frustum((x, y, zt), r * 1.08, r * 1.08, 0.4, wall, n=sides)
        k.cone((x, y, zt + 0.4), r * 1.08, rh, roof_mat, n=sides)
        k.cyl((x, y, zt + 0.4 + rh), 0.06, 1.2, "gold", n=6)
    elif roof == "cone":
        k.cone((x, y, zt), r * 1.2, rh, roof_mat, n=sides)
    elif roof == "dome":
        k.dome((x, y, zt), r * 1.02, roof_mat, segs=16)
    elif roof == "spiky":
        k.cyl((x, y, zt), r * 1.15, 0.5, wall, n=sides)
        k.spike_ring((x, y, zt + 0.5), r * 0.95, sides, 1.8, "gold", rad=0.22, tilt_out=18)
        k.cone((x, y, zt + 0.5), r * 0.8, rh, roof_mat, n=sides)


def pinnacle(k, x, y, z, s=1.0, mat="stone", tip="roof"):
    """Small gothic pinnacle: a slim shaft and a pointed cap."""
    k.box((x, y, z), (0.6 * s, 0.6 * s, 1.6 * s), mat)
    k.cone((x, y, z + 1.6 * s), 0.45 * s, 1.6 * s, tip, n=4, rot=45)


def chimney(k, x, y, z, h, r=0.55, mat="stone_dark", round_=True, smoke=True, cap="iron"):
    if round_:
        k.cyl((x, y, z), r, h, mat, n=10)
        k.cyl((x, y, z + h), r * 1.25, 0.35, cap, n=10)
    else:
        k.box((x, y, z), (r * 2, r * 2, h), mat)
        k.box((x, y, z + h), (r * 2.4, r * 2.4, 0.35), cap)
    if smoke:
        k.smoke((x, y, z + h + 0.4))


def brazier(k, x, y, z, s=1.0, bowl="iron", coal="glow"):
    """A bowl on a stand with live coals; a flame is drawn over it in the game."""
    k.cyl((x, y, z), 0.12 * s, 1.1 * s, bowl, n=6)
    k.frustum((x, y, z + 1.1 * s), 0.25 * s, 0.6 * s, 0.4 * s, bowl, n=10)
    k.cyl((x, y, z + 1.35 * s), 0.5 * s, 0.12 * s, coal, n=10)
    k.fire((x, y, z + 1.5 * s))


def statue(k, x, y, z, s=1.0, body="stone", base="stone_dark", wings=False, halo=None, weapon=None, rot=0.0):
    """A robed figure on a plinth: a saint, a primarch, a champion."""
    k.box((x, y, z), (1.6 * s, 1.6 * s, 1.4 * s), base, rot=rot)
    z1 = z + 1.4 * s
    k.frustum((x, y, z1), 0.6 * s, 0.32 * s, 2.0 * s, body, n=10)
    k.box((x, y, z1 + 1.7 * s), (1.1 * s, 0.45 * s, 0.4 * s), body, rot=rot)  # shoulders
    k.sphere((x, y, z1 + 2.35 * s), 0.27 * s, body, rings=6, segs=8)
    if wings:
        r = math.radians(rot)
        for sgn in (-1, 1):
            out = [(0, 0), (1.6 * s * sgn, 1.2 * s), (1.9 * s * sgn, 2.2 * s), (0.6 * s * sgn, 1.0 * s)]
            if sgn < 0:
                out = list(reversed(out))
            k.prism((x + math.sin(r) * 0.3 * s, y + math.cos(r) * 0.3 * s, z1 + 1.2 * s), out, 0.12 * s, body, rot)
    if halo:
        k.torus((x, y + 0.15 * s, z1 + 2.45 * s), 0.42 * s, 0.05 * s, halo, n=16, m=4, tilt=(90.0, 0.0), rot=rot)
    if weapon:
        k.box((x + 0.55 * s, y - 0.2 * s, z1 + 0.6 * s), (0.12 * s, 0.12 * s, 2.6 * s), weapon, rot=rot)


def banner_on(k, x, y, z, w, h, cloth="cloth", pole="gold", rot=0.0, out=0.12):
    """A banner hanging on a wall that faces rot (0 = -Y)."""
    r = math.radians(rot)
    k.banner((x + math.sin(r) * out, y - math.cos(r) * out, z), w, h, cloth, pole=pole, rot=rot)


def fence(k, pts, h, mat, post="iron", step=1.2, bar=True):
    """Posts along a polyline with rails between."""
    for a, b in zip(pts, pts[1:]):
        dx, dy = b[0] - a[0], b[1] - a[1]
        L = math.hypot(dx, dy)
        n = max(1, int(L / step))
        ang = math.degrees(math.atan2(dy, dx))
        for i in range(n + 1):
            t = i / n
            k.box((a[0] + dx * t, a[1] + dy * t, 0), (0.18, 0.18, h), post)
        if bar:
            for zz in (h * 0.45, h * 0.9):
                k.box(((a[0] + b[0]) / 2, (a[1] + b[1]) / 2, zz), (L, 0.1, 0.1), mat, rot=ang)


def stairs(k, x, y, z, w, steps, step_h=0.3, step_d=0.45, mat="stone"):
    """Steps climbing towards +Y, the lowest at y."""
    for i in range(steps):
        k.box((x, y + step_d * i + step_d * (steps - i) / 2 - step_d / 2, z), (w, step_d * (steps - i), step_h * (i + 1)), mat)


def scrap_pile(k, x, y, s, seed, mats=("stone", "stone_dark", "iron", "roof")):
    rnd = random.Random(seed)
    for _ in range(int(9 * s)):
        m = rnd.choice(mats)
        k.box((x + rnd.uniform(-1.6, 1.6) * s, y + rnd.uniform(-1.2, 1.2) * s, rnd.uniform(0, 0.4) * s),
              (rnd.uniform(0.6, 1.8) * s, rnd.uniform(0.4, 1.4) * s, rnd.uniform(0.3, 1.1) * s), m,
              rot=rnd.uniform(0, 90), tilt=(rnd.uniform(-20, 20), rnd.uniform(-20, 20)))


def barrel(k, x, y, z=0.0, mat="iron", band="stone_dark", r=0.45, h=1.1, tilt=(0.0, 0.0)):
    k.cyl((x, y, z), r, h, mat, n=10, tilt=tilt)
    if not tilt[0] and not tilt[1]:
        k.cyl((x, y, z + h * 0.25), r * 1.04, 0.1, band, n=10)
        k.cyl((x, y, z + h * 0.7), r * 1.04, 0.1, band, n=10)


def gear(k, x, y, z, r, mat="iron", teeth=10, rot=0.0):
    """A cog facing -Y (turned by rot)."""
    out = []
    for i in range(teeth * 2):
        a = math.pi * i / teeth
        rr = r if i % 2 == 0 else r * 0.8
        out += [(rr * math.cos(a - 0.12), rr * math.sin(a - 0.12)), (rr * math.cos(a + 0.12), rr * math.sin(a + 0.12))]
    k.prism((x, y, z), out, 0.25, mat, rot)
    k.disc((x, y, z), r * 0.3, "stone_dark", rot=rot, n=10)


def cage(k, x, y, w, d, h, mat="iron", step=0.45):
    for i in range(int(w / step) + 1):
        xi = x - w / 2 + i * step
        k.box((xi, y - d / 2, 0), (0.08, 0.08, h), mat)
        k.box((xi, y + d / 2, 0), (0.08, 0.08, h), mat)
    for j in range(int(d / step) + 1):
        yj = y - d / 2 + j * step
        k.box((x - w / 2, yj, 0), (0.08, 0.08, h), mat)
        k.box((x + w / 2, yj, 0), (0.08, 0.08, h), mat)
    k.box((x, y, h), (w + 0.2, d + 0.2, 0.15), mat)
