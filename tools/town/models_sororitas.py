"""Adepta Sororitas: a fortified convent. Pale stone, dark slate, gold, crimson, candlelight
(decision 0019). Every model faces -Y, stands on z = 0 and fits its plot (tools/town/layout.py)."""

from parts import banner_on, brazier, chimney, fence, hall, pinnacle, stairs, statue, tower

ST = {"win": "lancet", "frame": "stone_dark"}


def _tracery(k, x, y, z, r, mat="stone_dark"):
    """Stone spokes and a ring over a round window."""
    import math
    for i in range(8):
        a = math.pi * i / 8
        k.prism((x, y, z), [(-r * math.cos(a) - 0.05 * math.sin(a), -r * math.sin(a) + 0.05 * math.cos(a)),
                            (r * math.cos(a) - 0.05 * math.sin(a), r * math.sin(a) + 0.05 * math.cos(a)),
                            (r * math.cos(a) + 0.05 * math.sin(a), r * math.sin(a) - 0.05 * math.cos(a)),
                            (-r * math.cos(a) + 0.05 * math.sin(a), -r * math.sin(a) - 0.05 * math.cos(a))], 0.08, mat)
    k.torus((x, y, z), r * 0.45, 0.06, mat, n=16, m=4, tilt=(90.0, 0.0))


def schola(k):  # dwelling_1, Schola Progenium: a training hall and a drill yard
    hall(k, ST, 8.0, 4.6, 4.2, y=1.6, rows=2, n=5, win_w=0.6, win_h=1.5, roof_h=2.8, buttress=True)
    tower(k, ST, 1.1, 7.5, x=-3.4, y=-0.4, sides=8, roof="spire", roof_h=3.5, wins=2)
    banner_on(k, 1.2, -0.7, 3.6, 0.9, 2.0)
    banner_on(k, 2.9, -0.7, 3.6, 0.9, 2.0)
    fence(k, [(-1.8, -2.0), (-1.8, -4.4), (4.2, -4.4), (4.2, -2.0)], 0.8, "stone_dark", post="stone")
    for x in (0.2, 1.6, 3.0):
        k.cyl((x, -3.3, 0), 0.12, 1.4, "iron", n=6)  # drill targets
        k.cyl_y((x, -3.36, 1.25), 0.32, 0.08, "cloth2")
    brazier(k, -1.8, -4.4, 0.8, s=0.8)
    brazier(k, 4.2, -4.4, 0.8, s=0.8)


def seraphim_aerie(k):  # dwelling_2: a tall tower with an open launching crown
    k.box((0, 0.8, 0), (5.0, 4.2, 3.4), "stone")
    k.gable((0, 0.8, 3.4), 5.0, 4.2, 1.8, "roof")
    tower(k, ST, 1.7, 11.5, x=0, y=-1.0, sides=8, roof="none", wins=3)
    k.cyl((0, -1.0, 11.5), 2.3, 0.4, "stone_dark", n=12)
    for i in range(8):  # an open crown of slim columns
        import math
        a = 2 * math.pi * i / 8
        k.cyl((1.9 * math.cos(a), -1.0 + 1.9 * math.sin(a), 11.9), 0.14, 2.2, "stone", n=6)
    k.cyl((0, -1.0, 14.1), 2.2, 0.35, "stone_dark", n=12)
    k.dome((0, -1.0, 14.45), 1.7, "gold", segs=16, squash=1.2)
    statue(k, 0, -1.0, 11.9, s=0.75, body="gold", base="stone_dark", wings=True, halo="holy")
    k.box((0, -3.0, 8.0), (2.8, 1.4, 0.3), "stone_dark")  # launching ledge
    banner_on(k, 0, -2.75, 7.6, 1.1, 2.6)
    brazier(k, -2.6, -2.6, 0, s=0.9)
    brazier(k, 2.6, -2.6, 0, s=0.9)


def dominion_preceptory(k):  # dwelling_2b: a fortified hall with corner turrets
    hall(k, ST, 7.4, 5.0, 5.0, rows=1, n=3, win_w=0.9, win_h=2.4, roof="hip", roof_h=2.6)
    for x in (-3.7, 3.7):
        tower(k, ST, 1.0, 7.2, x=x, y=-2.5, sides=8, roof="cone", roof_h=2.6, wins=1, crenel=False)
    banner_on(k, -1.9, -2.5, 4.6, 1.0, 2.4)
    banner_on(k, 1.9, -2.5, 4.6, 1.0, 2.4)
    k.box((0, -3.3, 0), (3.2, 1.6, 0.5), "stone_dark")
    stairs(k, 0, -4.4, 0, 2.6, 2, step_h=0.25)


def battle_sanctum(k):  # dwelling_3: a chapel with a great rose window
    k.box((0, 1.0, 0), (6.6, 6.0, 6.4), "stone")
    k.gable((0, 1.0, 6.4), 6.6, 6.0, 3.6, "roof", rot=90)
    k.box((0, -2.2, 0), (6.8, 0.6, 7.6), "stone")  # the facade
    k.prism((0, -2.2, 7.6), [(-3.4, 0), (3.4, 0), (0, 3.4)], 0.6, "stone")
    k.disc((0, -2.5, 5.2), 1.55, "stone_dark", depth=0.2)
    k.disc((0, -2.62, 5.2), 1.3, "glass", depth=0.12, n=20)
    _tracery(k, 0, -2.85, 5.2, 1.3)
    k.lancet((0, -2.5, 0), 1.6, 3.0, "void", frame="stone_dark")
    for x in (-2.4, 2.4):
        k.lancet((x, -2.5, 1.0), 0.7, 2.4, "glow", frame="stone_dark")
        pinnacle(k, x * 1.38, -2.2, 7.6, s=1.2)
    pinnacle(k, 0, -2.2, 10.9, s=0.9, tip="gold")
    for x in (-3.4, 3.4):
        tower(k, ST, 0.8, 8.5, x=x, y=-2.0, sides=8, roof="spire", roof_h=3.4, wins=1)
    stairs(k, 0, -4.4, 0, 3.0, 3, step_h=0.22, step_d=0.5)
    brazier(k, -1.9, -3.9, 0)
    brazier(k, 1.9, -3.9, 0)


def celestian_sanctum(k):  # dwelling_3b: a gilded dome over a colonnade
    k.box((0, 0.6, 0), (7.0, 6.0, 0.9), "stone_dark")
    k.cyl((0, 0.8, 0.9), 2.8, 4.4, "stone", n=16)
    import math
    for i in range(14):
        a = 2 * math.pi * i / 14
        k.cyl((3.25 * math.cos(a), 0.8 + 3.25 * math.sin(a), 0.9), 0.2, 3.8, "stone", n=8)
    k.cyl((0, 0.8, 4.7), 3.5, 0.6, "stone", n=24)
    k.cyl((0, 0.8, 5.3), 2.5, 1.2, "stone", n=16)
    for i in range(8):
        a = 2 * math.pi * i / 8 - math.pi / 2
        k.lancet((2.5 * math.cos(a), 0.8 + 2.5 * math.sin(a), 5.35), 0.45, 0.9, "glow", rot=math.degrees(a) + 90)
    k.dome((0, 0.8, 6.5), 2.6, "gold", segs=20, squash=1.15)
    k.cyl((0, 0.8, 9.4), 0.1, 1.4, "gold", n=6)
    k.sphere((0, 0.8, 10.9), 0.28, "holy", rings=6, segs=8)
    k.lancet((0, -2.0, 0.9), 1.3, 2.4, "void")
    for x in (-3.0, 3.0):
        statue(k, x, -2.8, 0, s=0.8, body="gold", wings=False, weapon="gold")
    stairs(k, 0, -3.6, 0, 2.6, 3, step_h=0.3, step_d=0.4)


def exorcist_chapel(k):  # dwelling_4: an organ-chapel, its great pipes over the facade
    k.box((0, 1.2, 0), (8.0, 6.2, 6.0), "stone")
    k.gable((0, 1.2, 6.0), 8.0, 6.2, 3.2, "roof", rot=90)
    k.box((0, -2.1, 0), (8.4, 0.8, 5.6), "stone")
    for i, x in enumerate([-3.0, -2.25, -1.5, -0.75, 0.0, 0.75, 1.5, 2.25, 3.0]):
        h = 6.0 + (4 - abs(i - 4)) * 1.3
        k.cyl((x, -2.4, 3.2), 0.32, h, "gold", n=10)
        k.frustum((x, -2.4, 3.2 + h), 0.32, 0.18, 0.5, "gold", n=10)
        k.box((x, -2.75, 3.7), (0.34, 0.08, 0.35), "void")
    k.box((0, -2.6, 2.6), (7.0, 1.0, 0.6), "stone_dark")
    k.lancet((0, -2.5, 0), 1.6, 2.4, "void", frame="stone_dark")
    for x in (-3.3, 3.3):
        k.lancet((x, -2.5, 0.6), 0.6, 1.7, "glow", frame="stone_dark")
    for x in (-4.3, 4.3):
        pinnacle(k, x, -2.1, 5.6, s=1.1)
    banner_on(k, -1.8, -2.5, 2.4, 0.8, 1.8)
    banner_on(k, 1.8, -2.5, 2.4, 0.8, 1.8)
    brazier(k, -4.6, -3.3, 0)
    brazier(k, 4.6, -3.3, 0)


def paragon_forge(k):  # dwelling_4b: a sacred forge where warsuits are made
    hall(k, ST, 8.4, 5.6, 5.2, y=0.6, rows=1, n=3, win_w=1.0, win_h=2.4, roof="gable", roof_h=2.6, door=False)
    k.arch((0, -2.2, 0), 2.6, 3.2, "glow", frame="stone_dark")  # the furnace mouth
    k.spark((0, -2.6, 1.0))
    chimney(k, -2.8, 1.8, 5.2, 5.5, r=0.7, mat="stone_dark", cap="gold")
    chimney(k, 2.8, 1.8, 5.2, 4.2, r=0.6, mat="stone_dark", cap="gold")
    k.box((3.6, -3.2, 0), (0.3, 0.3, 6.5), "iron")  # crane
    k.box((2.4, -3.2, 6.4), (3.0, 0.3, 0.3), "iron")
    k.box((1.2, -3.2, 4.6), (0.08, 0.08, 1.8), "iron")
    k.box((1.2, -3.2, 3.8), (1.2, 0.8, 0.9), "armour")
    k.box((-3.3, -3.4, 0), (1.8, 1.4, 1.0), "stone_dark")  # anvil block
    k.box((-3.3, -3.4, 1.0), (1.2, 0.6, 0.35), "iron")
    banner_on(k, -2.4, -2.2, 4.2, 0.9, 2.0)


def administratum(k):  # treasury: a columned office of the Administratum
    hall(k, ST, 8.0, 5.0, 4.8, y=0.8, rows=2, n=5, win_w=0.55, win_h=1.3, roof="hip", roof_h=2.2, door=False)
    k.box((0, -2.4, 0), (6.4, 2.2, 0.6), "stone_dark")
    for x in (-2.6, -1.3, 0, 1.3, 2.6):
        k.cyl((x, -3.0, 0.6), 0.28, 3.6, "stone", n=10)
    k.box((0, -2.6, 4.2), (6.8, 2.4, 0.6), "stone")
    k.prism((0, -2.6, 4.8), [(-3.4, 0), (3.4, 0), (0, 1.4)], 2.4, "stone")
    k.disc((0, -3.85, 5.25), 0.45, "gold", n=12)
    k.lancet((0, -1.8, 0.6), 1.2, 2.2, "void")
    stairs(k, 0, -4.4, 0, 5.4, 2, step_h=0.3)
    chimney(k, 2.6, 2.4, 4.8, 1.8, round_=False, r=0.4, smoke=True)


def walls(k):  # Void-Shielded Walls: a curtain wall behind the town (laid out in world space)
    _curtain(k, "stone", "stone_dark", "roof", tower_roof="spire")


def _curtain(k, wall, dark, roof, tower_roof="spire", st=ST, spikes=False, scrap=False, banner="cloth"):
    """The back wall from left to right with towers, in world coordinates (it is placed
    at 0). scrap: built of crooked plates (Orks); spikes: crowned with brass spikes."""
    import math
    import random
    from parts import tower as _tower
    rnd = random.Random(31)
    pts = [(-110, 150), (-70, 158), (-28, 162), (28, 162), (70, 158), (110, 150)]
    for a, b in zip(pts, pts[1:]):
        dx, dy = b[0] - a[0], b[1] - a[1]
        L = math.hypot(dx, dy)
        ang = math.degrees(math.atan2(dy, dx))
        mx, my = (a[0] + b[0]) / 2, (a[1] + b[1]) / 2
        if scrap:
            n = int(L / 3.0)
            for i in range(n):
                t = (i + 0.5) / n
                x, y = a[0] + dx * t, a[1] + dy * t
                k.box((x, y, 0), (3.4, 1.0, rnd.uniform(6.5, 9.5)), rnd.choice([wall, dark, "armour"]), rot=ang + rnd.uniform(-6, 6), tilt=(rnd.uniform(-5, 5), rnd.uniform(-5, 5)))
                if i % 3 == 0:
                    k.cone((x, y - 0.6, 7.0), 0.25, 2.2, dark, n=4)
            continue
        k.box((mx, my, 0), (L, 3.2, 9.0), wall, rot=ang)
        k.box((mx, my - 0.2, 9.0), (L, 3.8, 0.5), dark, rot=ang)
        n = int(L / 1.6)
        for i in range(n):
            t = (i + 0.5) / n
            x, y = a[0] + dx * t, a[1] + dy * t
            if spikes:
                k.cone((x, y - 1.6, 9.5), 0.3, 2.2 + (i % 3) * 0.6, "gold", n=5)
            else:
                k.box((x, y - 1.6, 9.5), (0.8, 0.6, 1.0), wall, rot=ang)
        nb = int(L / 9)
        for i in range(1, nb):
            t = i / nb
            x, y = a[0] + dx * t, a[1] + dy * t
            k.buttress((x, y - 1.6, 0), 8.0, 2.2, wall, w=1.2, rot=ang)
    for i, (x, y) in enumerate(pts):
        _tower(k, st, 4.0, 15.0, x=x, y=y, sides=10, roof=tower_roof, roof_h=8.0, wall=wall, roof_mat=roof, wins=2, crenel=tower_roof != "spiky")
        k.box((x, y - 4.2, 9.0), (2.2, 0.2, 5.0), banner)
        k.fire((x - 3.2, y - 3.0, 15.6))
        k.fire((x + 3.2, y - 3.0, 15.6))


def scriptorium(k):  # power_hall_1: a library tower lit by candles
    tower(k, ST, 2.0, 9.5, sides=4, roof="none", wins=3)
    k.pyramid((0, 0, 9.5), 4.6, 4.6, 4.5, "roof")
    k.cyl((0, 0, 14.0), 0.06, 1.0, "gold", n=6)
    hall(k, ST, 5.0, 3.6, 3.4, x=0.6, y=1.8, rows=1, n=2, win_w=0.6, win_h=1.6, roof="gable", roof_h=1.6, door=False)
    k.lancet((0, -1.95, 0), 1.0, 2.0, "void", frame="stone_dark")
    for x in (-1.9, 1.9):
        pinnacle(k, x, -1.9, 9.5, s=0.9)
    brazier(k, -1.6, -3.0, 0, s=0.8)


def convent_shrine(k):  # power_hall_2: the shrine grown into a great convent spire
    tower(k, ST, 2.2, 13.5, sides=4, roof="none", wins=4)
    for x in (-1.9, 1.9):
        pinnacle(k, x, -2.1, 13.5, s=1.1)
    k.cone((0, 0, 13.5), 2.3, 8.0, "roof", n=8)
    statue(k, 0, 0, 21.0, s=0.55, body="gold", base="gold", wings=True, halo="holy")
    hall(k, ST, 6.0, 4.0, 4.4, x=0.8, y=2.4, rows=1, n=3, win_w=0.7, win_h=2.0, roof="gable", roof_h=2.2, door=False, buttress=False)
    k.lancet((0, -2.15, 0), 1.2, 2.4, "void", frame="stone_dark")
    k.disc((0, -2.2, 9.5), 0.9, "glass", n=16)
    banner_on(k, -1.2, -2.2, 7.2, 0.8, 2.4)
    banner_on(k, 1.2, -2.2, 7.2, 0.8, 2.4)
    brazier(k, -1.8, -3.2, 0, s=0.9)
    brazier(k, 1.8, -3.2, 0, s=0.9)


def reliquary(k):  # relic_vault: a squat vault crowned by a gilded reliquary
    k.box((0, 0, 0), (6.0, 5.0, 3.6), "stone")
    k.box((0, 0, 3.6), (6.4, 5.4, 0.5), "stone_dark")
    k.box((0, 0.2, 4.1), (3.2, 2.0, 1.4), "gold")
    k.gable((0, 0.2, 5.5), 3.0, 2.0, 1.0, "gold", overhang=0.1)
    for x in (-1.6, 1.6):
        k.cyl((x, -0.8, 4.1), 0.12, 1.6, "gold", n=6)
    k.arch((0, -2.5, 0), 1.8, 2.6, "gold", frame="stone_dark")
    for x in (-3.0, 3.0):
        k.box((x, -2.5, 0), (0.9, 0.9, 4.4), "stone")
        k.cone((x, -2.5, 4.4), 0.6, 1.2, "roof", n=4, rot=45)
    brazier(k, -2.0, -3.4, 0, s=0.85)
    brazier(k, 2.0, -3.4, 0, s=0.85)


def martyrs_ossuary(k):  # faction_building: Ossuary of the Martyrs, a bone chapel with a bell tower
    # The chapel: pale stone, a steep slate roof, candlelit lancets along its sides.
    hall(k, ST, 5.6, 6.0, 4.4, x=0.6, y=1.0, roof="gable_y", roof_h=3.0, n=1, win_w=0.55, win_h=1.6,
         door=False, buttress=True, seed=21)
    # Its front: a stone gable with a rose window over a deep door lined with bones, and a
    # frieze of the martyrs' skulls under the eaves.
    k.prism((0.6, -2.45, 4.4), [(-3.1, 0), (3.1, 0), (0, 3.0)], 0.3, "stone")
    k.prism((0.6, -2.62, 4.38), [(-3.25, 0), (3.25, 0), (3.25, 0.22), (0, 3.18), (-3.25, 0.22)], 0.06, "stone_dark")
    k.disc((0.6, -2.62, 5.55), 0.78, "glow", n=16)
    _tracery(k, 0.6, -2.72, 5.55, 0.78, mat="cloth2")
    k.box((0.6, -2.12, 3.55), (5.9, 0.3, 0.5), "stone_dark")
    for i in range(9):
        k.skull((0.6 - 2.4 + i * 0.6, -2.32, 3.58), 0.32, "cloth2")
    k.arch((0.6, -2.02, 0), 2.7, 3.2, "cloth2", depth=0.22)  # the bone lining of the door
    k.lancet((0.6, -2.16, 0), 1.6, 2.75, "glow", frame="stone_dark")
    k.box((0.6, -2.3, 1.2), (1.7, 0.06, 0.12), "iron")
    for x in (-1.45, 2.65):  # skulls in niches either side of the door
        for z in (0.5, 1.4, 2.3):
            k.arch((x, -2.0, z - 0.15), 0.6, 0.72, "void", depth=0.16)
            k.skull((x, -2.18, z), 0.32, "cloth2")
    statue(k, 0.6, -2.7, 4.38 + 3.0, s=0.42, body="gold", base="stone", wings=True, halo="holy")
    # The bell tower at its side, open at the top, a bell hanging in it.
    tower(k, ST, 1.05, 6.6, x=-2.9, y=-0.4, sides=4, roof="none", wins=1, seed=22)
    for dx, dy in ((-0.8, -0.8), (0.8, -0.8), (-0.8, 0.8), (0.8, 0.8)):
        k.box((-2.9 + dx, -0.4 + dy, 6.6), (0.35, 0.35, 1.9), "stone")
    k.sphere((-2.9, -0.4, 7.0), 0.55, "gold", rings=6, segs=10, half=True)
    k.box((-2.9, -0.4, 8.5), (2.2, 2.2, 0.3), "stone_dark")
    k.cone((-2.9, -0.4, 8.8), 1.5, 3.2, "roof", n=4, rot=45)
    k.cyl((-2.9, -0.4, 12.0), 0.06, 1.1, "gold", n=6)
    k.box((-2.9, -0.4, 12.6), (0.7, 0.08, 0.08), "gold")
    banner_on(k, -2.9, -1.4, 5.8, 0.8, 2.0)
    for x in (-0.9, 2.1):
        pinnacle(k, x, -2.1, 4.4, s=0.75)
    # The martyrs' yard before it: a low wall, headstones and a saint with her halo.
    fence(k, [(-3.6, -2.4), (-3.6, -4.8), (-0.6, -4.8)], 0.7, "stone_dark", post="stone", step=1.0)
    fence(k, [(1.8, -4.8), (4.2, -4.8), (4.2, -2.4)], 0.7, "stone_dark", post="stone", step=1.0)
    for i, (x, y) in enumerate([(-2.8, -3.2), (-2.0, -4.1), (-3.0, -4.3), (2.8, -3.2), (3.5, -4.1), (2.4, -4.3)]):
        k.box((x, y, 0), (0.55, 0.22, 0.9 + 0.15 * (i % 2)), "stone", rot=(i * 7) % 11 - 5)
        k.box((x, y, 0.75 + 0.15 * (i % 2)), (0.12, 0.24, 0.5), "stone_dark", rot=(i * 7) % 11 - 5)
    statue(k, -1.9, -3.4, 0, s=0.5, body="stone", base="stone_dark", wings=False, halo="gold")
    brazier(k, -0.6, -4.9, 0, s=0.75, bowl="gold")
    brazier(k, 1.8, -4.9, 0, s=0.75, bowl="gold")

MODELS = {
    "dwelling_1": schola,
    "dwelling_2": seraphim_aerie,
    "dwelling_2b": dominion_preceptory,
    "dwelling_3": battle_sanctum,
    "dwelling_3b": celestian_sanctum,
    "dwelling_4": exorcist_chapel,
    "dwelling_4b": paragon_forge,
    "treasury": administratum,
    "walls": walls,
    "power_hall_1": scriptorium,
    "power_hall_2": convent_shrine,
    "relic_vault": reliquary,
    "martyrs_ossuary": martyrs_ossuary,
}
