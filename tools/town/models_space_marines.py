"""Space Marines: a fortress-monastery. Grey granite, ceramite blue, gold, round arches,
heavy buttresses (decision 0019). Every model faces -Y, stands on z = 0."""

import math

from parts import banner_on, barrel, brazier, chimney, gear, hall, stairs, statue, tower

ST = {"win": "arch", "frame": "stone_dark"}


def scout_barracks(k):  # dwelling_1: low bunker-barracks with a firing range
    hall(k, ST, 8.0, 4.4, 3.4, y=1.2, roof="flat", n=5, win_w=0.7, win_h=1.0, buttress=True, win_mat="glow")
    k.box((-2.4, 1.2, 4.2), (2.2, 2.2, 1.6), "stone_dark")  # watch post
    k.slit((-2.4, 0.1, 4.6), 1.6, 0.6, "glow")
    k.cyl((2.8, 2.6, 4.2), 0.06, 4.0, "iron", n=6)  # vox mast
    k.cyl((2.8, 2.6, 7.4), 0.4, 0.05, "iron", n=8)
    for x in (-3.0, -1.6, 1.6, 3.0):  # sandbag line
        k.box((x, -2.3, 0), (1.3, 0.7, 0.6), "cloth2")
    for x in (-1.0, 0.6, 2.2):
        k.box((x, -4.0, 0), (0.15, 0.15, 1.5), "iron")
        k.cyl_y((x, -4.06, 1.4), 0.35, 0.06, "cloth")
    banner_on(k, 0, -0.95, 3.0, 1.0, 2.2)


def company_barracks(k):  # dwelling_2: the company's hall and its tower
    hall(k, ST, 8.6, 5.4, 5.6, y=0.8, roof="gable", roof_h=2.4, rows=2, n=5, win_w=0.6, win_h=1.4, buttress=True)
    tower(k, ST, 1.6, 10.0, x=3.2, y=-1.6, sides=4, roof="crenel", wins=3)
    k.pyramid((3.2, -1.6, 10.5), 2.4, 2.4, 1.8, "roof")
    banner_on(k, -2.0, -1.95, 5.0, 1.4, 3.2)
    k.disc((-2.0, -2.15, 5.6), 0.5, "gold", n=12)
    brazier(k, -4.6, -2.6, 0)


def assault_cloister(k):  # dwelling_2b: an arcaded cloister with a jump-pack launch pad
    hall(k, ST, 8.0, 5.0, 4.4, y=1.4, roof="gable", roof_h=2.0, n=3, win_w=0.9, win_h=2.0, door=False)
    for x in (-3.4, -1.7, 0, 1.7, 3.4):  # arcade
        k.box((x, -1.6, 0), (0.5, 0.5, 3.0), "stone")
    k.box((0, -1.6, 3.0), (7.4, 0.8, 0.6), "stone")
    k.box((0, -0.6, 0), (7.0, 1.2, 0.2), "stone_dark")
    k.cyl((0, -4.0, 0), 2.6, 0.5, "stone_dark", n=20)  # launch pad
    k.cyl((0, -4.0, 0.5), 2.0, 0.06, "gold", n=20)
    k.cyl((0, -4.0, 0.56), 1.6, 0.06, "stone_dark", n=20)
    for a in range(4):
        r = math.radians(a * 90 + 45)
        k.cyl((2.2 * math.cos(r), -4.0 + 2.2 * math.sin(r), 0.5), 0.12, 1.2, "iron", n=6)
        k.sphere((2.2 * math.cos(r), -4.0 + 2.2 * math.sin(r), 1.8), 0.16, "glow", rings=4, segs=6)
    statue(k, -3.8, -1.0, 4.0 - 0.6, s=0.55, body="armour", base="stone_dark", wings=True)


def teleportarium(k):  # dwelling_3: a dome ringed by teleport pylons
    k.box((0, 0.6, 0), (7.4, 6.6, 1.0), "stone_dark")
    k.cyl((0, 0.6, 1.0), 3.0, 3.6, "stone", n=16)
    k.cyl((0, 0.6, 4.6), 3.3, 0.5, "stone_dark", n=16)
    k.dome((0, 0.6, 5.1), 2.9, "roof", segs=20)
    k.torus((0, 0.6, 6.2), 2.6, 0.12, "glass", n=24, m=4)
    for i in range(6):
        a = math.radians(i * 60 + 30)
        x, y = 3.6 * math.cos(a), 0.6 + 3.6 * math.sin(a)
        k.box((x, y, 1.0), (0.6, 0.6, 4.4), "stone", rot=math.degrees(a))
        k.cone((x, y, 5.4), 0.5, 1.2, "gold", n=4, rot=45)
        k.sphere((x, y, 4.0), 0.28, "glass", rings=4, segs=8)
    for i in range(8):
        a = -math.pi / 2 + (i - 3.5) * 0.32
        k.slit((3.0 * math.cos(a), 0.6 + 3.0 * math.sin(a), 2.6), 0.4, 0.9, "glass", rot=math.degrees(a) + 90)
    k.arch((0, -2.4, 1.0), 1.6, 2.4, "glass", frame="stone_dark")
    k.glow_at((0, 0.6, 7.5))
    stairs(k, 0, -3.8, 0, 2.6, 3, step_h=0.33, step_d=0.45)


def chapter_armoury(k):  # dwelling_3b: a fortified armoury with blast doors and cranes
    hall(k, ST, 8.6, 5.6, 5.4, y=0.6, roof="flat", n=3, win_w=0.5, win_h=1.2, door=False, buttress=True)
    k.box((0, -2.25, 0), (3.6, 0.4, 3.6), "iron")  # blast door
    k.box((0, -2.5, 0), (0.2, 0.2, 3.6), "stone_dark")
    for z in (0.9, 1.8, 2.7):
        k.box((0, -2.5, z), (3.4, 0.12, 0.18), "gold")
    k.box((0, -2.3, 3.6), (4.2, 0.6, 0.8), "stone")
    k.disc((0, -2.65, 4.0), 0.35, "gold", n=10)
    for x in (-3.8, 3.8):
        k.box((x, 2.4, 5.4), (0.3, 0.3, 3.0), "iron")
        k.box((x * 0.8, 1.2, 8.3), (0.3, 3.0, 0.3), "iron")
    for x in (-3.4, -2.6, 2.6, 3.4):
        barrel(k, x, -3.0, 0, mat="armour", band="gold")
    k.box((-3.0, -4.0, 0), (1.6, 1.0, 0.9), "iron")
    k.box((3.0, -4.0, 0), (1.6, 1.0, 0.9), "iron")


def sanctum_ancients(k):  # dwelling_4: the hall where the Ancients sleep in their sarcophagi
    hall(k, ST, 8.8, 6.0, 6.0, y=1.2, roof="gable", roof_h=3.0, n=3, win_w=0.8, win_h=2.6, door=False, buttress=True, win_mat="glass")
    k.box((0, -2.0, 0), (5.0, 1.2, 6.8), "stone")
    k.prism((0, -2.0, 6.8), [(-2.5, 0), (2.5, 0), (0, 1.6)], 1.2, "stone")
    k.arch((0, -2.6, 0), 2.4, 4.6, "void", frame="gold")
    # A Dreadnought, armoured and still, before the doors.
    k.box((0, -4.2, 0), (2.4, 1.8, 0.6), "stone_dark")
    k.box((0, -4.2, 0.6), (1.2, 1.0, 1.2), "armour")
    k.box((0, -4.2, 1.8), (2.0, 1.6, 1.9), "armour")
    k.box((0, -5.0, 2.1), (1.0, 0.1, 1.2), "gold")  # sarcophagus face
    for x in (-1.35, 1.35):
        k.box((x, -4.4, 1.6), (0.7, 0.8, 1.4), "armour")
        k.cyl((x, -4.9, 1.9), 0.18, 1.0, "iron", n=6, tilt=(90.0, 0.0))
    k.box((0, -4.0, 3.7), (0.8, 0.8, 0.4), "armour")
    for x in (-2.0, 2.0):
        brazier(k, x * 1.55, -3.2, 0)
    banner_on(k, -3.2, -1.85, 5.0, 1.0, 2.6)
    banner_on(k, 3.2, -1.85, 5.0, 1.0, 2.6)


def chapter_forge(k):  # dwelling_4b: forge halls under smoking stacks, a great cog on the gable
    hall(k, ST, 9.0, 5.8, 5.4, y=0.6, roof="gable", roof_h=2.8, n=3, win_w=0.9, win_h=2.2, door=False, buttress=True)
    k.arch((0, -2.3, 0), 2.6, 3.0, "glow", frame="stone_dark")
    k.spark((0, -2.8, 0.8))
    gear(k, 0, -2.45, 6.2, 1.3, mat="gold", teeth=12)
    for x, h in ((-3.0, 6.0), (-1.6, 4.6), (3.2, 5.4)):
        chimney(k, x, 2.2, 5.4, h, r=0.55, mat="stone_dark")
    k.box((3.8, -3.4, 0), (1.4, 1.4, 1.0), "iron")
    barrel(k, -3.6, -3.4, 0, mat="iron", band="gold")
    barrel(k, -2.8, -3.8, 0, mat="iron", band="gold")


def administratum(k):  # treasury: a grim, columned office
    hall(k, ST, 8.0, 5.0, 5.2, y=0.8, roof="flat", rows=2, n=5, win_w=0.5, win_h=1.2, door=False)
    k.box((0, -2.4, 0), (6.4, 2.2, 0.6), "stone_dark")
    for x in (-2.6, -1.3, 0, 1.3, 2.6):
        k.box((x, -3.0, 0.6), (0.6, 0.6, 3.8), "stone")
    k.box((0, -2.6, 4.4), (6.8, 2.4, 0.8), "stone")
    k.disc((0, -3.85, 4.8), 0.4, "gold", n=12)
    k.arch((0, -1.8, 0.6), 1.2, 2.4, "void")
    stairs(k, 0, -4.4, 0, 5.4, 2, step_h=0.3)


def walls(k):  # Void-Shielded Walls: a bastioned curtain wall with gun towers
    from models_sororitas import _curtain
    _curtain(k, "stone", "stone_dark", "roof", tower_roof="crenel", st=ST)


def reclusiam(k):  # power_hall_1: the Chaplains' dark chapel, a skull over the door
    k.box((0, 0.8, 0), (6.0, 5.4, 6.2), "stone_dark")
    k.gable((0, 0.8, 6.2), 6.0, 5.4, 3.0, "roof", rot=90)
    k.box((0, -2.0, 0), (6.4, 0.6, 7.4), "stone_dark")
    k.prism((0, -2.0, 7.4), [(-3.2, 0), (3.2, 0), (0, 2.6)], 0.6, "stone_dark")
    k.arch((0, -2.3, 0), 1.8, 3.2, "glow", frame="stone")
    k.skull((0, -2.6, 4.2), 1.2, "stone")
    k.disc((0, -2.4, 6.9), 0.6, "glass", n=14)
    tower(k, ST, 1.1, 9.0, x=2.8, y=-1.4, sides=4, roof="spire", roof_h=4.0, wall="stone_dark", wins=2)
    brazier(k, -2.4, -3.0, 0)


def librarius(k):  # power_hall_2: a tall tower of psykers, a crystal burning blue on top
    tower(k, ST, 2.2, 14.0, sides=8, roof="none", wins=4, win_mat="glass")
    k.cyl((0, 0, 14.0), 2.8, 0.6, "stone_dark", n=16)
    k.ring_crenels((0, 0, 14.6), 2.6, "stone", n=12)
    for i in range(4):
        a = math.radians(i * 90 + 45)
        k.box((1.8 * math.cos(a), 1.8 * math.sin(a), 14.6), (0.35, 0.35, 3.0), "gold", rot=i * 90 + 45)
    k.cone((0, 0, 15.8), 0.9, 2.2, "glass", n=6)
    k.cone((0, 0, 15.8), 0.9, -1.2, "glass", n=6)
    k.glow_at((0, 0, 17.0))
    hall(k, ST, 6.4, 4.0, 4.6, x=0, y=2.6, roof="gable", roof_h=2.0, n=3, win_w=0.7, win_h=1.8, door=False, win_mat="glass")
    k.arch((0, -2.15, 0), 1.3, 2.6, "glass", frame="gold")
    banner_on(k, 0, -2.2, 9.5, 1.2, 3.0)


def relic_vault(k):  # relic_vault: a sealed vault, an aquila on its door
    k.box((0, 0, 0), (6.4, 5.0, 4.2), "stone")
    k.box((0, 0, 4.2), (6.8, 5.4, 0.6), "stone_dark")
    k.pyramid((0, 0, 4.8), 5.2, 4.0, 2.0, "roof")
    k.box((0, -2.55, 0.3), (2.6, 0.2, 3.0), "iron")
    k.box((0, -2.7, 1.6), (2.0, 0.1, 0.4), "gold")  # aquila wings
    k.prism((0, -2.72, 1.8), [(-1.6, 0), (0, -0.3), (1.6, 0), (0.9, 0.7), (0, 0.4), (-0.9, 0.7)], 0.12, "gold")
    for x in (-3.0, 3.0):
        k.box((x, -2.4, 0), (1.0, 1.0, 5.4), "stone")
    statue(k, -2.2, -3.6, 0, s=0.6, body="armour", base="stone_dark", weapon="gold")
    statue(k, 2.2, -3.6, 0, s=0.6, body="armour", base="stone_dark", weapon="gold")


MODELS = {
    "dwelling_1": scout_barracks,
    "dwelling_2": company_barracks,
    "dwelling_2b": assault_cloister,
    "dwelling_3": teleportarium,
    "dwelling_3b": chapter_armoury,
    "dwelling_4": sanctum_ancients,
    "dwelling_4b": chapter_forge,
    "treasury": administratum,
    "walls": walls,
    "power_hall_1": reclusiam,
    "power_hall_2": librarius,
    "relic_vault": relic_vault,
}
