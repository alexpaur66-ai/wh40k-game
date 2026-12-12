"""Orks: a scrap town. Rusted plate, corrugated roofs, hazard stripes, red glyph banners,
everything a little crooked (decision 0019). Every model faces -Y, stands on z = 0.

Material names follow styles.py: "stone" is rusted plate, "stone_dark" dark iron, "roof"
corrugated scrap, "armour" hazard stripes, "wood" planks, "cloth" red, "cloth2" hide.
"""

import math
import random

from parts import banner_on, barrel, brazier, cage, chimney, fence, gear, hall, scrap_pile, tower

ST = {"win": "slit", "frame": None, "wonky": 0.8}


def _glyph_banner(k, x, y, z, w=1.2, h=2.4, rot=0.0):
    banner_on(k, x, y, z, w, h, cloth="cloth", pole="stone_dark", rot=rot)
    r = math.radians(rot)
    k.skull((x + math.sin(r) * 0.2, y - math.cos(r) * 0.2, z - h * 0.55), 0.5, "cloth2")


def _spikes(k, x0, x1, y, z, n, mat="stone_dark", h=1.2):
    for i in range(n):
        x = x0 + (x1 - x0) * i / max(1, n - 1)
        k.cone((x, y, z), 0.18, h, mat, n=4, tilt=(-15.0, 0.0))


def grot_pens(k):  # dwelling_1: pens for gretchin and squigs, and a shack
    hall(k, ST, 4.6, 3.6, 2.8, x=-1.8, y=1.6, roof="shed", n=2, win_w=0.6, win_h=0.8, seed=3)
    cage(k, 2.2, 1.4, 3.0, 2.6, 2.0, mat="stone_dark")
    cage(k, 2.0, -2.0, 2.4, 2.0, 1.6, mat="iron")
    fence(k, [(-4.4, -1.0), (-4.4, -3.8), (0.4, -3.8)], 1.0, "wood", post="wood")
    for i, (x, y) in enumerate([(-2.6, -2.4), (-1.4, -2.8), (-0.4, -2.0)]):
        k.sphere((x, y, 0.45), 0.45, "cloth", rings=6, segs=8)  # squigs
        k.box((x, y - 0.38, 0.35), (0.5, 0.1, 0.12), "cloth2")
    barrel(k, -4.0, 0.4, 0, mat="armour", band="stone_dark")
    k.fire((-4.0, 0.4, 1.2))


def mob_hut(k):  # dwelling_2: a big ramshackle hut for da boyz
    hall(k, ST, 8.2, 5.2, 4.2, y=0.8, roof="shed", n=3, win_w=0.9, win_h=1.0, door=True, seed=5)
    k.box((-3.0, 1.2, 4.0), (3.0, 3.0, 2.2), "stone", tilt=(3.0, -4.0))  # top storey
    k.box((-3.0, 1.2, 6.2), (3.6, 3.6, 0.25), "roof", tilt=(-6.0, 5.0))
    k.slit((-3.0, -0.35, 4.6), 1.2, 0.8, "glow")
    _glyph_banner(k, 2.0, -1.9, 4.0, 1.4, 2.8)
    k.box((0, -1.95, 3.0), (3.6, 0.15, 0.7), "armour")
    _spikes(k, -3.8, 3.8, -1.9, 4.2, 6)
    for x in (-4.6, 4.6):
        k.box((x, -2.4, 0), (0.25, 0.25, 4.6), "wood", tilt=(0.0, 4.0 * (1 if x > 0 else -1)))
        k.skull((x, -2.4, 4.6), 0.55, "cloth2")
    k.fire((-4.6, -2.4, 5.3))
    k.fire((4.6, -2.4, 5.3))


def burna_works(k):  # dwelling_2b: fuel tanks, pipes and a flaming stack
    hall(k, ST, 6.0, 4.6, 3.6, x=-1.2, y=1.0, roof="shed", n=2, win_w=0.8, win_h=0.8, seed=7)
    for x, h in ((3.0, 4.0), (4.4, 3.2)):
        k.cyl((x, 0.6, 0), 1.1, h, "armour", n=14)
        k.dome((x, 0.6, h), 1.1, "stone_dark", segs=14)
    k.cyl((2.3, -1.6, 2.6), 0.18, 3.0, "stone_dark", n=8, tilt=(0.0, 90.0))
    k.cyl((-1.2, -1.4, 3.4), 0.18, 4.6, "stone_dark", n=8, tilt=(90.0, 0.0))
    chimney(k, -3.4, 2.4, 3.6, 4.6, r=0.5, mat="stone_dark", cap="stone", smoke=True)
    k.fire((-3.4, 2.4, 8.6))
    k.cyl((1.2, -2.6, 0), 0.5, 1.6, "stone_dark", n=10)  # burna nozzle stand
    k.cone((1.2, -2.6, 1.6), 0.4, 0.8, "glow", n=8)
    k.fire((1.2, -2.6, 2.4))
    barrel(k, -3.8, -2.4, 0, mat="armour")
    barrel(k, -3.0, -2.9, 0, mat="cloth")


def fightin_pit(k):  # dwelling_3: a sunken ring of scrap where the nobz brawl
    k.cyl((0, 0, -0.2), 4.2, 0.5, "stone_dark", n=20)
    k.cyl((0, 0, 0.0), 3.4, 0.32, "void", n=20)
    rnd = random.Random(4)
    for i in range(18):  # the ring of crooked plates
        a = 2 * math.pi * i / 18
        k.box((4.0 * math.cos(a), 4.0 * math.sin(a), 0), (1.4, 0.25, rnd.uniform(1.4, 2.4)),
              rnd.choice(["stone", "stone_dark", "armour"]), rot=math.degrees(a) + 90, tilt=(rnd.uniform(-8, 8), 0.0))
    for a in (60, 120):  # stands at the back
        r = math.radians(a)
        k.box((5.0 * math.cos(r), 5.0 * math.sin(r), 0), (3.0, 1.4, 2.8), "wood", rot=a - 90)
    k.box((0, 4.6, 0), (2.4, 1.6, 5.2), "stone")  # the boss's seat
    _glyph_banner(k, 0, 3.75, 5.0, 1.4, 2.6)
    for a in (210, 330):
        r = math.radians(a)
        k.box((4.6 * math.cos(r), 4.6 * math.sin(r), 0), (0.25, 0.25, 4.0), "wood")
        k.fire((4.6 * math.cos(r), 4.6 * math.sin(r), 4.4))


def mek_shop(k):  # dwelling_3b: a workshop with a crane, a cog sign and sparks
    hall(k, ST, 7.4, 5.0, 4.0, y=0.8, roof="shed", n=3, win_w=1.0, win_h=1.0, door=False, seed=9)
    k.box((0, -1.75, 0), (3.2, 0.2, 3.0), "void")
    k.box((0, -1.85, 3.0), (3.6, 0.3, 0.3), "armour")
    gear(k, -2.2, -1.85, 4.4, 1.0, mat="stone_dark", teeth=9)
    k.spark((0, -2.2, 1.0))
    k.box((3.6, -2.6, 0), (0.35, 0.35, 7.0), "stone_dark", tilt=(0.0, -4.0))  # crane
    k.box((2.2, -2.6, 6.8), (3.4, 0.3, 0.35), "stone_dark")
    k.box((1.0, -2.6, 5.0), (0.06, 0.06, 1.9), "iron")
    k.box((1.0, -2.6, 4.4), (1.0, 0.8, 0.6), "armour")
    scrap_pile(k, -3.2, -3.0, 0.8, 12)
    barrel(k, 2.4, -3.6, 0, mat="cloth")


def meks_foundry(k):  # dwelling_4: a furnace that pours deff dreads
    hall(k, ST, 8.4, 5.6, 5.0, y=0.8, roof="shed", n=3, win_w=0.9, win_h=1.0, door=False, seed=11)
    k.arch((0, -2.1, 0), 2.8, 3.0, "glow")
    k.spark((0, -2.6, 0.8))
    for x, h in ((-3.0, 6.4), (-1.6, 5.0), (2.8, 5.8)):
        chimney(k, x, 2.4, 5.0, h, r=0.6, mat="stone_dark", cap="stone")
    k.fire((-3.0, 2.4, 11.8))
    gear(k, 2.2, -2.05, 5.6, 1.2, mat="armour", teeth=10)
    # A half-built deff dread waits outside.
    k.cyl((-3.4, -3.4, 0), 0.9, 2.2, "stone", n=10)
    k.dome((-3.4, -3.4, 2.2), 0.9, "stone_dark", segs=10)
    k.box((-4.4, -3.4, 1.2), (0.6, 0.6, 1.6), "armour")
    k.box((-2.4, -3.4, 1.2), (0.6, 0.6, 1.6), "armour")
    _glyph_banner(k, 3.0, -2.1, 4.4, 1.2, 2.2)


def bossbunka(k):  # dwelling_4b: a bunker made of tank hulls
    k.box((0, 1.0, 0), (7.6, 5.4, 3.0), "stone_dark", tilt=(0.0, 2.0))
    k.box((-0.6, 0.6, 3.0), (5.0, 4.0, 2.2), "stone", tilt=(-3.0, 0.0))
    k.cyl((-0.4, 0.6, 5.2), 1.6, 1.0, "armour", n=12)  # turret
    k.cyl((-0.4, -1.0, 5.7), 0.22, 3.4, "stone_dark", n=8, tilt=(90.0, 0.0))
    for x in (-3.4, 3.4):  # tracks
        k.box((x, 0.4, 0), (1.1, 6.6, 1.4), "iron")
        for j in range(5):
            k.cyl_y((x, -2.95 + 0 * j, 0.7), 0.45, 0.2, "stone_dark", n=10)
    k.box((0, -1.8, 0), (2.4, 0.2, 2.2), "void")
    k.box((0, -1.95, 2.2), (3.2, 0.3, 0.6), "armour")
    _glyph_banner(k, 2.0, -1.9, 4.8, 1.2, 2.2)
    _spikes(k, -3.0, 3.0, -1.4, 5.2, 5, h=1.4)
    k.fire((3.4, -2.4, 1.8))


def teef_bank(k):  # treasury: a strongroom with a big painted tooth
    hall(k, ST, 6.6, 4.6, 3.6, y=0.6, roof="shed", n=2, win_w=0.6, win_h=0.6, door=True, seed=13)
    k.box((0, -1.8, 4.0), (3.0, 0.2, 1.4), "cloth2")
    k.cone((0, -1.95, 3.8), 0.5, 1.6, "stone", n=6, tilt=(180.0, 0.0))  # the tooth sign
    for x in (-2.6, 2.6):
        k.box((x, -2.4, 0), (0.25, 0.25, 4.0), "wood")
        k.fire((x, -2.4, 4.3))
    k.box((2.0, -3.2, 0), (1.4, 1.0, 1.0), "wood")  # a teef chest
    k.box((2.0, -3.2, 1.0), (1.2, 0.8, 0.25), "gold")


def walls(k):  # Scrap Ramparts
    from models_sororitas import _curtain
    _curtain(k, "stone", "stone_dark", "roof", tower_roof="cone", st=ST, scrap=True)


def weirdboy_tower(k):  # power_hall_1: a crooked tower crackling with green Waaagh! power
    tower(k, ST, 1.6, 9.0, sides=6, roof="none", wins=2, seed=17)
    k.box((0.3, 0, 9.0), (3.6, 3.6, 0.4), "roof", tilt=(5.0, -4.0))
    for a in range(3):
        r = math.radians(a * 120)
        k.box((1.0 * math.cos(r), 1.0 * math.sin(r), 9.4), (0.2, 0.2, 2.4), "stone_dark", tilt=(0.0, 12.0))
    k.sphere((0, 0, 11.4), 0.8, "glass", rings=6, segs=10)
    k.glow_at((0, 0, 11.4))
    hall(k, ST, 4.2, 3.2, 2.8, x=1.4, y=2.0, roof="shed", n=2, win_w=0.6, win_h=0.7, door=False, seed=19)
    k.box((0, -1.6, 0), (1.2, 0.2, 2.0), "void")
    _glyph_banner(k, 0, -1.55, 6.0, 0.9, 1.8)


def idol_of_gork(k):  # power_hall_2: the tower grows a great idol of Gork, horned and grinning
    k.box((0, 0.6, 0), (6.4, 5.2, 6.0), "stone_dark", tilt=(0.0, 2.0))
    k.box((0, 0.2, 6.0), (5.6, 4.4, 4.6), "stone", tilt=(-2.0, 0.0))  # the head
    k.box((0, -2.0, 6.4), (5.0, 0.4, 1.6), "stone_dark")  # jaw
    for x in (-1.8, -0.9, 0.0, 0.9, 1.8):
        k.cone((x, -2.3, 7.9), 0.32, -0.9, "cloth2", n=4)  # teeth
    for x in (-1.4, 1.4):
        k.box((x, -1.9, 8.8), (1.2, 0.3, 0.6), "glass")  # glowing eyes
    for sgn in (-1, 1):
        k.cone((sgn * 3.0, 0.2, 9.6), 0.6, 3.4, "cloth2", n=6, tilt=(0.0, sgn * 40.0))  # horns
    k.box((0, 0.2, 10.6), (6.2, 5.0, 0.5), "roof")
    k.sphere((0, 0.2, 12.2), 0.8, "glass", rings=6, segs=10)
    k.glow_at((0, 0.2, 12.2))
    k.box((0, -2.05, 0), (2.0, 0.2, 2.8), "void")
    _glyph_banner(k, -2.4, -2.0, 5.4, 1.0, 2.4)
    _glyph_banner(k, 2.4, -2.0, 5.4, 1.0, 2.4)
    k.fire((-3.6, -2.6, 1.0))
    k.fire((3.6, -2.6, 1.0))
    brazier(k, -3.6, -2.6, 0, bowl="stone_dark")
    brazier(k, 3.6, -2.6, 0, bowl="stone_dark")


def loot_pile(k):  # relic_vault: Da Loot Pile, a heap of plunder under a tin roof
    for x in (-2.6, 2.6):
        for y in (-1.6, 1.8):
            k.box((x, y, 0), (0.3, 0.3, 4.0), "wood")
    k.box((0, 0.1, 4.0), (6.4, 4.6, 0.25), "roof", tilt=(-6.0, 3.0))
    scrap_pile(k, 0, 0.3, 1.4, 21, mats=("stone", "gold", "stone_dark", "armour", "gold"))
    k.box((0.4, -1.4, 0), (1.6, 1.0, 1.1), "wood")
    k.box((0.4, -1.4, 1.1), (1.4, 0.8, 0.35), "gold")
    barrel(k, -2.0, -2.4, 0, mat="gold", band="stone_dark")
    _glyph_banner(k, 0, -1.6, 4.0, 1.4, 1.6)


def waaagh_banner(k):  # faction_building: the Waaagh! Banner, a great scrap pole on a drum stage
    # The stage: a crooked platform of planks on scrap legs, steps up to it.
    for x in (-2.6, 2.6):
        for y in (-1.4, 1.6):
            k.box((x, y, 0), (0.45, 0.45, 1.5), "stone_dark", tilt=(random.Random(int(x * 10 + y)).uniform(-6, 6), 0.0))
    k.box((0, 0.1, 1.5), (6.2, 3.8, 0.35), "wood", tilt=(1.5, -1.0))
    k.box((0, -1.75, 1.85), (6.0, 0.15, 0.5), "armour")
    for i in range(3):
        k.box((-1.6, -2.4 - i * 0.45, 0), (1.4, 0.5, 1.5 - i * 0.5), "wood")
    # The pole: lashed girders, a crossbar, and the great banner of the clan with its glyph.
    k.box((0.8, 1.0, 1.85), (0.75, 0.75, 13.0), "stone_dark", tilt=(0.0, -2.0))
    k.box((0.8, 1.0, 1.85), (0.45, 1.0, 11.0), "stone", tilt=(0.0, -2.0))
    for z in (3.2, 5.6, 8.4):  # lashings of wire and plate
        k.box((0.8 - (z - 1.85) * 0.035, 1.0, z), (1.0, 1.05, 0.3), "iron", tilt=(0.0, -2.0))
    k.box((0.65, 0.4, 13.6), (5.6, 0.35, 0.35), "stone_dark", rot=4)
    k.banner((0.65, 0.2, 13.4), 4.6, 6.4, "cloth", rot=4)
    k.prism((0.65, 0.12, 10.6), [(-1.0, -0.6), (1.0, -0.6), (1.4, 0.6), (0.4, 0.2), (0, 1.0), (-0.4, 0.2), (-1.4, 0.6)], 0.05, "stone_dark", rot=4)
    k.skull((0.65, 0.05, 11.1), 0.9, "cloth2")
    for x in (-1.3, 2.6):
        k.cone((x, 0.4, 13.6), 0.3, 1.4, "cloth2", n=5, tilt=(0.0, 30.0 if x > 0 else -30.0))  # horns
    k.skull((0.7, 0.9, 15.0), 0.75, "cloth2")
    for i, x in enumerate((-1.6, -0.6, 1.9, 2.9)):  # trophy skulls on chains off the crossbar
        k.cyl((x, 0.4, 12.4 - (i % 2) * 0.6), 0.04, 1.2 + (i % 2) * 0.6, "iron", n=4)
        k.skull((x, 0.4, 11.9 - (i % 2) * 0.6), 0.45, "cloth2")
    # A big war drum and a gong of beaten brass on its frame.
    k.cyl((-1.6, 0.2, 1.85), 0.95, 1.2, "cloth", n=14)
    k.cyl((-1.6, 0.2, 3.05), 1.0, 0.12, "cloth2", n=14)
    for a in range(6):
        r = math.radians(a * 60)
        k.box((-1.6 + math.cos(r) * 0.95, 0.2 + math.sin(r) * 0.95, 1.85), (0.12, 0.12, 1.25), "iron")
    for x in (1.8, 3.6):
        k.box((x, -0.9, 1.85), (0.25, 0.25, 3.0), "wood")
    k.box((2.7, -0.9, 4.75), (2.3, 0.25, 0.25), "wood")
    k.cyl_y((2.7, -0.9, 3.55), 0.95, 0.12, "gold", n=18)
    k.cyl_y((2.7, -1.0, 3.55), 0.35, 0.1, "stone", n=10)
    # Spikes round the stage, fires at its corners, and a glyph banner on a post at the steps.
    _spikes(k, -3.0, 3.0, -1.9, 2.3, 6, h=0.9)
    for x in (-3.4, 3.4):
        barrel(k, x, -2.6, 0, mat="armour")
        k.fire((x, -2.6, 1.3))
    k.box((-3.4, 1.6, 0), (0.25, 0.25, 4.2), "stone_dark")
    _glyph_banner(k, -3.4, 1.4, 4.2, 0.9, 1.8)
    k.fire((0.7, 0.9, 15.9))


MODELS = {
    "dwelling_1": grot_pens,
    "dwelling_2": mob_hut,
    "dwelling_2b": burna_works,
    "dwelling_3": fightin_pit,
    "dwelling_3b": mek_shop,
    "dwelling_4": meks_foundry,
    "dwelling_4b": bossbunka,
    "treasury": teef_bank,
    "walls": walls,
    "power_hall_1": weirdboy_tower,
    "power_hall_2": idol_of_gork,
    "relic_vault": loot_pile,
    "waaagh_banner": waaagh_banner,
}
