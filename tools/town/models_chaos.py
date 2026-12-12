"""Chaos Space Marines: a dark citadel. Black stone, brass, spikes, chains, the eight-
pointed star, red and warp-violet light (decision 0019). Every model faces -Y, stands on z = 0."""

import math

from parts import banner_on, brazier, cage, chimney, hall, stairs, statue, tower

ST = {"win": "lancet", "frame": "gold"}


def _star(k, x, y, z, r, mat="gold", rot=0.0):
    k.star8((x, y, z), r, mat, t=0.16, rot=rot)


def _chain(k, x0, z0, x1, z1, y, links=7, mat="iron"):
    for i in range(links):
        t = (i + 0.5) / links
        x = x0 + (x1 - x0) * t
        z = z0 + (z1 - z0) * t - math.sin(t * math.pi) * 0.8
        k.torus((x, y, z), 0.16, 0.05, mat, n=8, m=4, tilt=(90.0 if i % 2 else 0.0, 0.0))


def cult_shrine(k):  # dwelling_1: an altar of cultists under a brass star
    k.box((0, 1.0, 0), (5.4, 4.0, 3.2), "stone")
    k.pyramid((0, 1.0, 3.2), 5.8, 4.4, 2.6, "roof")
    k.lancet((0, -1.05, 0), 1.2, 2.2, "glow", frame="gold")
    _star(k, 0, -1.2, 4.6, 1.1)
    k.box((0, -2.6, 0), (2.0, 1.0, 0.9), "stone_dark")  # altar
    k.box((0, -2.6, 0.9), (2.2, 1.2, 0.12), "glow")
    for i, (x, y) in enumerate([(-3.4, -1.2), (3.4, -1.0), (-3.0, 2.8)]):  # cultist tents
        k.cone((x, y, 0), 1.2, 1.9, "cloth2", n=5, rot=i * 30)
    for x in (-1.6, 1.6):
        k.box((x, -3.4, 0), (0.2, 0.2, 3.2), "iron")
        k.skull((x, -3.4, 3.2), 0.45, "cloth2")
        k.fire((x, -3.4, 3.9))


def legion_barracks(k):  # dwelling_2: a brutal black hall, spiked and trimmed in brass
    hall(k, ST, 8.6, 5.4, 5.4, y=0.8, roof="spiky", roof_h=2.4, n=5, win_w=0.6, win_h=2.0, buttress=True, trim="gold")
    _star(k, 0, -2.1, 6.6, 1.0)
    banner_on(k, -3.0, -2.0, 4.6, 1.0, 2.6)
    banner_on(k, 3.0, -2.0, 4.6, 1.0, 2.6)
    _chain(k, -2.4, 4.2, 2.4, 4.2, -2.2)
    brazier(k, -4.8, -2.8, 0, bowl="gold")
    brazier(k, 4.8, -2.8, 0, bowl="gold")


def havoc_redoubt(k):  # dwelling_2b: a gun bunker bristling with barrels
    k.box((0, 1.0, 0), (8.0, 5.0, 3.4), "stone")
    k.box((0, 0.6, 3.4), (6.0, 3.6, 1.8), "stone_dark")
    for x in (-2.4, -0.8, 0.8, 2.4):
        k.cyl((x, -0.8, 4.2), 0.22, 3.2, "iron", n=8, tilt=(95.0, 0.0))
        k.cyl((x, -0.7, 4.2), 0.4, 0.6, "gold", n=8, tilt=(95.0, 0.0))
    for x in (-3.0, -1.0, 1.0, 3.0):
        k.slit((x, -1.5, 1.6), 1.0, 0.6, "glow")
    k.box((0, -1.6, 0), (1.8, 0.2, 2.4), "void")
    k.spike_ring((0, 1.0, 3.4), 4.6, 14, 1.4, "gold", rad=0.2, tilt_out=25)
    _star(k, 0, -1.25, 5.8, 0.6)


def chapel_dark_gods(k):  # dwelling_3: a spiked chapel, its star window burning red
    k.box((0, 1.2, 0), (6.8, 6.4, 6.4), "stone")
    k.gable((0, 1.2, 6.4), 6.8, 6.4, 4.4, "roof", rot=90)
    k.box((0, -2.2, 0), (7.2, 0.8, 8.0), "stone")
    k.prism((0, -2.2, 8.0), [(-3.6, 0), (3.6, 0), (0, 4.0)], 0.8, "stone")
    k.disc((0, -2.62, 5.6), 1.6, "glow", n=24)
    _star(k, 0, -2.78, 5.6, 1.5, mat="gold")
    k.lancet((0, -2.6, 0), 1.6, 3.0, "glow", frame="gold")
    for x in (-3.6, 3.6):
        tower(k, ST, 0.9, 9.5, x=x, y=-2.0, sides=6, roof="spiky", roof_h=4.0, wins=2)
    k.cone((0, -2.2, 12.0), 0.3, 2.4, "gold", n=5)
    stairs(k, 0, -4.4, 0, 3.0, 3, step_h=0.22, step_d=0.5, mat="stone_dark")
    brazier(k, -2.0, -4.0, 0, bowl="gold")
    brazier(k, 2.0, -4.0, 0, bowl="gold")


def chosen_hall(k):  # dwelling_3b: a pillared hall of champions with trophy racks
    k.box((0, 0.6, 0), (8.0, 6.0, 0.8), "stone_dark")
    hall(k, ST, 7.0, 4.6, 5.6, y=1.4, z=0.8, roof="gable", roof_h=3.0, n=3, win_w=0.7, win_h=2.4, door=False, trim="gold")
    for x in (-3.2, -1.6, 1.6, 3.2):
        k.cyl((x, -1.8, 0.8), 0.35, 5.0, "stone", n=8)
        k.cone((x, -1.8, 5.8), 0.45, 2.4, "gold", n=6)
    k.box((0, -0.9, 0.8), (2.4, 0.2, 3.6), "gold")  # brass doors
    k.box((0, -1.0, 4.4), (3.0, 0.3, 0.5), "stone")
    for x in (-4.4, 4.4):  # trophy racks of helms
        k.box((x, -3.0, 0), (0.2, 0.2, 3.0), "iron")
        k.box((x, -3.0, 2.6), (1.6, 0.2, 0.15), "iron")
        for dx in (-0.5, 0.0, 0.5):
            k.skull((x + dx, -3.0, 2.0), 0.38, "cloth2")
    stairs(k, 0, -3.6, 0, 4.0, 2, step_h=0.4, mat="stone_dark")


def helbrute_pit(k):  # dwelling_4: a chained pit glowing from below
    k.cyl((0, 0, 0), 4.4, 0.6, "stone_dark", n=20)
    k.cyl((0, 0, 0.0), 3.4, 0.64, "glow", n=20)
    k.spike_ring((0, 0, 0.6), 4.0, 16, 1.6, "gold", rad=0.22, tilt_out=-20)
    for a in (40, 140):  # a brass gantry over the pit
        r = math.radians(a)
        k.box((4.0 * math.cos(r), 4.0 * math.sin(r), 0), (0.5, 0.5, 7.0), "gold")
    k.box((0, 2.6, 7.0), (6.6, 0.5, 0.5), "gold")
    _chain(k, -2.8, 6.8, 2.8, 6.8, 2.6, links=9)
    for x in (-1.2, 1.2):
        for z in range(5):
            k.torus((x, 1.4, 2.2 + z * 0.9), 0.18, 0.05, "iron", n=8, m=4, tilt=(90.0 if z % 2 else 0.0, 0.0))
    k.box((0, 1.4, 1.4), (2.4, 1.8, 1.0), "armour")  # a helbrute rising in its chains
    k.glow_at((0, 0, 0.8))
    k.sparks.append((0, 0, 0.8))
    statue(k, -4.6, -2.2, 0, s=0.65, body="stone", base="gold", weapon="gold")


def soul_forge(k):  # dwelling_4b: an infernal forge where daemon engines are bound
    hall(k, ST, 8.6, 5.8, 5.4, y=0.6, roof="spiky", roof_h=2.2, n=3, win_w=0.8, win_h=2.2, door=False, buttress=True, trim="gold")
    k.lancet((0, -2.3, 0), 2.6, 3.6, "holy", frame="gold")
    k.spark((0, -2.8, 0.8))
    for x, h in ((-3.0, 6.8), (3.0, 5.8)):
        chimney(k, x, 2.0, 5.4, h, r=0.7, mat="stone_dark", cap="gold")
        k.spike_ring((x, 2.0, 5.4 + h), 0.8, 6, 1.0, "gold", rad=0.15, tilt_out=30)
    _star(k, 0, -2.4, 6.4, 0.9)
    _chain(k, -4.2, 3.0, -1.6, 3.0, -2.5)
    _chain(k, 1.6, 3.0, 4.2, 3.0, -2.5)
    k.glow_at((0, -2.6, 1.6))


def slave_pens(k):  # treasury: pens of slaves and a counting house
    hall(k, ST, 5.4, 4.0, 4.0, x=-1.6, y=1.4, roof="spiky", roof_h=1.8, n=2, win_w=0.6, win_h=1.6, trim="gold")
    cage(k, 2.6, 0.6, 3.0, 3.6, 2.4, mat="gold")
    cage(k, 0.2, -2.6, 2.8, 2.0, 2.0, mat="iron")
    for x in (-3.8, 4.2):
        k.box((x, -2.6, 0), (0.2, 0.2, 3.4), "iron")
        k.skull((x, -2.6, 3.4), 0.45, "cloth2")
        k.fire((x, -2.6, 4.1))


def walls(k):  # Noctilith Crown: black walls crowned with spikes
    from models_sororitas import _curtain
    _curtain(k, "stone", "stone_dark", "roof", tower_roof="spiky", st=ST, spikes=True)


def dark_fane(k):  # power_hall_1: a black spire with a burning star
    tower(k, ST, 1.8, 10.0, sides=6, roof="spiky", roof_h=5.0, wins=3, win_mat="glass")
    hall(k, ST, 5.0, 3.6, 3.6, x=0.6, y=2.2, roof="spiky", roof_h=1.6, n=2, win_w=0.6, win_h=1.6, door=False)
    _star(k, 0, -1.95, 7.6, 1.1)
    k.lancet((0, -1.75, 0), 1.0, 2.2, "glass", frame="gold")
    brazier(k, -2.0, -2.8, 0, bowl="gold")


def sorcerers_spire(k):  # power_hall_2: a twisting spire wrapped in floating warp rings
    for i in range(7):
        k.box((0, 0, i * 2.2), (3.6 - i * 0.3, 3.6 - i * 0.3, 2.3), "stone" if i % 2 else "stone_dark", rot=i * 13)
        k.slit((0, -(3.6 - i * 0.3) / 2, i * 2.2 + 0.6), 0.5, 1.2, "glass", rot=0)
    k.cone((0, 0, 15.4), 1.2, 4.0, "gold", n=5, rot=40)
    for z, R in ((6.0, 3.0), (10.0, 2.4), (13.6, 1.8)):
        k.torus((0, 0, z), R, 0.12, "glass", n=24, m=4, tilt=(12.0, 8.0))
    k.sphere((0, 0, 20.0), 0.6, "glass", rings=6, segs=10)
    k.glow_at((0, 0, 20.0))
    hall(k, ST, 5.6, 3.6, 3.6, x=0.8, y=2.6, roof="spiky", roof_h=1.6, n=2, win_w=0.6, win_h=1.6, door=False, win_mat="glass")
    _star(k, 0, -1.95, 4.0, 0.9)
    k.lancet((0, -1.85, 0), 1.2, 2.4, "glass", frame="gold")


def trophy_vault(k):  # relic_vault: a brass-doored vault heaped with skulls
    k.box((0, 0, 0), (6.4, 5.0, 4.2), "stone")
    k.box((0, 0, 4.2), (6.8, 5.4, 0.5), "gold")
    k.spike_ring((0, 0, 4.7), 3.2, 12, 1.4, "gold", rad=0.2, tilt_out=20)
    k.dome((0, 0, 4.7), 2.0, "stone_dark", segs=14)
    k.lancet((0, -2.5, 0), 2.0, 3.0, "gold", frame="stone_dark")
    _star(k, 0, -2.7, 1.6, 0.7, mat="stone_dark")
    for x in (-2.4, 2.4):  # skull heaps
        for i in range(6):
            k.skull((x + (i % 3 - 1) * 0.5, -3.3 + (i // 3) * 0.3, (i // 3) * 0.4), 0.42, "cloth2")
        k.fire((x, -3.2, 1.4))


def altar_of_sacrifice(k):  # faction_building: the Altar of Sacrifice, black stone under a spiked arch
    # The dais: three broad steps of black stone, blood running down channels in them.
    for i, (w, d) in enumerate(((8.0, 6.6), (6.4, 5.2), (4.8, 3.8))):
        k.box((0, 0.6, i * 0.55), (w, d, 0.55), "stone_dark" if i % 2 == 0 else "stone")
    for x in (-0.9, 0.9):
        for y, z in ((-2.35, 0.55), (-1.65, 1.1)):  # along the treads
            k.box((x, y - 0.35, z + 0.005), (0.3, 0.7, 0.03), "blood")
        for y, z in ((-2.7, 0.0), (-2.0, 0.55), (-1.3, 1.1)):  # down the risers
            k.box((x, y - 0.02, z), (0.3, 0.04, 0.56), "blood")
        k.box((x, -3.1, 0.005), (0.8, 0.9, 0.03), "blood")  # pooling at the foot
    # The altar on top, a slab laid with a red glow, chains to its corners.
    k.box((0, 0.6, 1.65), (2.6, 1.4, 1.0), "stone")
    k.box((0, 0.6, 2.65), (2.9, 1.6, 0.25), "stone_dark")
    k.box((0, 0.6, 2.9), (2.3, 1.1, 0.04), "glow")
    k.glow_at((0, 0.6, 3.2))
    for x in (-1.3, 1.3):
        _chain(k, x, 2.6, x * 2.2, 1.7, -0.1, links=4)
    # The spiked arch over it: two leaning pillars of black stone, a brass star where they meet.
    for sgn in (-1, 1):
        k.box((sgn * 2.75, 1.6, 1.1), (0.9, 0.9, 6.75), "stone", tilt=(0.0, -sgn * 8.0))
        k.spike_ring((sgn * 2.3, 1.6, 4.4), 0.55, 5, 1.1, "gold", rad=0.15, tilt_out=35)
        k.spike_ring((sgn * 2.1, 1.6, 6.6), 0.5, 5, 1.0, "gold", rad=0.14, tilt_out=35)
    k.prism((0, 1.6, 7.3), [(-2.9, 0), (2.9, 0), (2.0, 1.0), (0, 1.9), (-2.0, 1.0)], 0.9, "stone_dark")
    for i in range(7):
        a = math.radians(-60 + i * 20)
        k.cone((math.sin(a) * 2.3, 1.6, 7.6 + math.cos(a) * 1.1), 0.18, 1.6, "gold", n=5, tilt=(0.0, math.degrees(a)))
    _star(k, 0, 1.1, 8.2, 1.1)
    k.glow_at((0, 1.1, 8.2))
    # Braziers of red fire at the dais' corners, and chained skulls on posts.
    for x in (-3.6, 3.6):
        brazier(k, x, -2.2, 0.55, s=1.0, bowl="gold")
        k.box((x * 0.78, 4.3, 0), (0.2, 0.2, 3.6), "iron")
        k.skull((x * 0.78, 4.3, 3.6), 0.5, "cloth2")
        _chain(k, x * 0.78, 3.4, x * 0.3, 2.4, 4.3, links=5)
    for i, x in enumerate((-2.6, -2.1, 2.2, 2.7)):
        k.skull((x, -2.9 + (i % 2) * 0.3, 0), 0.4, "cloth2")
    banner_on(k, 0, 2.1, 5.6, 1.6, 3.0, cloth="cloth", pole="gold")


MODELS = {
    "dwelling_1": cult_shrine,
    "dwelling_2": legion_barracks,
    "dwelling_2b": havoc_redoubt,
    "dwelling_3": chapel_dark_gods,
    "dwelling_3b": chosen_hall,
    "dwelling_4": helbrute_pit,
    "dwelling_4b": soul_forge,
    "treasury": slave_pens,
    "walls": walls,
    "power_hall_1": dark_fane,
    "power_hall_2": sorcerers_spire,
    "relic_vault": trophy_vault,
    "altar_of_sacrifice": altar_of_sacrifice,
}
