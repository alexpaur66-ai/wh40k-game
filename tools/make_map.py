#!/usr/bin/env python3
"""Generates data/maps/ember_reach.json, a point-symmetric 2-player map. The other
skirmish maps are made by tools/make_skirmish_maps.py.

The map is fair by construction: every cell and object on one half is mirrored
by a 180 degree rotation onto the other half. Odd-r offset hexes stay
consistent under that rotation when the map height is even.

Run from the repo root:  python3 tools/make_map.py
"""
import json
import random
from collections import deque

W, H = 28, 20
SEED = 40000
assert H % 2 == 0


def mirror(c, r):
    return (W - 1 - c, H - 1 - r)


def neighbors(c, r):
    if r & 1:
        dirs = [(1, 0), (1, -1), (0, -1), (-1, 0), (0, 1), (1, 1)]
    else:
        dirs = [(1, 0), (0, -1), (-1, -1), (-1, 0), (-1, 1), (0, 1)]
    for dc, dr in dirs:
        nc, nr = c + dc, r + dr
        if 0 <= nc < W and 0 <= nr < H:
            yield nc, nr


def first_half(c, r):
    return r * W + c < (W * H) // 2


rng = random.Random(SEED)
grid = [["." for _ in range(W)] for _ in range(H)]


def put(c, r, t):
    grid[r][c] = t
    mc, mr = mirror(c, r)
    grid[mr][mc] = t


# Scatter rough ground on one half, then mirror.
for r in range(H):
    for c in range(W):
        if not first_half(c, r):
            continue
        roll = rng.random()
        if roll < 0.13:
            put(c, r, "r")
        elif roll < 0.22:
            put(c, r, "h")

# Crag ridges and sludge pools that shape the routes.
ridges = [
    [(9, 0), (9, 1), (10, 2), (10, 3)],
    [(0, 11), (1, 11), (2, 11), (3, 12), (4, 12)],
    [(16, 2), (16, 3), (17, 4), (17, 5), (18, 6)],
    [(7, 14), (8, 14), (8, 15)],
    [(13, 4), (14, 4)],
]
for ridge in ridges:
    for c, r in ridge:
        put(c, r, "#")
for c, r in [(6, 10), (7, 10), (6, 11), (20, 9), (21, 9), (12, 15), (13, 15)]:
    put(c, r, "~")

TOWN = (3, 3)
# Guards are [unit, count] stacks of the neutral families in data/neutrals.json. An
# object with "twin" puts that type at the mirrored cell instead of its own: the four
# bosses stand in two such pairs, each boss as far from both strongholds as the other.
objects = [
    {"type": "town", "pos": list(TOWN), "player": 0},
    {"type": "manufactorum", "pos": [7, 6]},
    # Each side's refinery is held by a few cult hybrids, as Heroes 4 guards its mines.
    {"type": "refinery", "pos": [7, 1], "guards": [["neophyte_hybrids", 12]]},
    {"type": "cache", "pos": [2, 7], "loot": {"req": 1500}},
    {"type": "cache", "pos": [11, 5], "loot": {"prom": 4}},
    {"type": "memorial", "pos": [4, 9]},
    {"type": "waystone", "pos": [12, 1]},
    # A weak lair in sight of each stronghold, so a first battle is on offer on day 1.
    {"type": "hab_outbreak", "pos": [6, 2], "guards": [["plague_zombies", 8], ["plague_zombies", 8], ["plague_zombies", 8]], "loot": {"req": 1000}},
    {"type": "zombie_pit", "pos": [10, 8], "guards": [["plague_zombies", 35]], "loot": {"req": 2000}, "artifact": "common"},
    {"type": "genestealer_lair", "pos": [3, 15], "guards": [["neophyte_hybrids", 14], ["genestealers", 10]], "loot": {"prom": 6, "relics": 1}, "artifact": "uncommon"},
    {"type": "reliquary", "pos": [2, 17], "guards": [["canoptek_scarabs", 16], ["necron_warriors", 8]]},
    {"type": "manufactorum", "pos": [19, 2], "guards": [["termagants", 20], ["tyranid_warriors", 5]]},
    {"type": "necron_tomb", "pos": [12, 10], "guards": [["canoptek_scarabs", 20], ["necron_warriors", 20], ["lychguard", 6]], "loot": {"relics": 3, "req": 3000}, "artifact": "great"},
    {"type": "spore_crater", "pos": [9, 14], "guards": [["termagants", 30], ["tyranid_warriors", 10]], "loot": {"prom": 4, "req": 1500}, "artifact": "uncommon"},
    {"type": "cache", "pos": [15, 7], "loot": {"relics": 1}, "guards": [["plaguebearers", 6]]},
    # Heroes 4's map places (decision 0034): transports and a training ground near home,
    # a shrine, a camp and a scholam further out, a trade post and a relay toward the
    # middle, a warp nexus on the flank.
    {"type": "motor_pool", "pos": [1, 5]},
    {"type": "proving_ground", "pos": [9, 2]},
    {"type": "wayside_shrine", "pos": [9, 6]},
    {"type": "auspex_relay", "pos": [14, 2]},
    {"type": "scholam", "pos": [16, 4]},
    {"type": "muster_camp", "pos": [11, 7]},
    {"type": "trade_post", "pos": [17, 8]},
    {"type": "warp_nexus", "pos": [2, 9]},
    # Relics: a common one a short walk from home, a rare one in the contested middle.
    {"type": "lost_wargear", "pos": [5, 6], "artifact": "common"},
    {"type": "lost_wargear", "pos": [14, 8], "artifact": "rare", "guards": [["neophyte_hybrids", 10], ["genestealers", 6]]},
    # The four bosses, two in each far corner, at the same walking distance from both
    # strongholds (24 and 28 moves).
    {"type": "plague_rift", "twin": "brood_temple", "pos": [4, 17], "loot": {"req": 5000, "prom": 5, "relics": 2}, "artifact": "legendary",
     "guards": [["great_unclean_one", 1], ["plaguebearers", 14], ["beasts_of_nurgle", 3]],
     "twin_guards": [["patriarch", 1], ["genestealers", 18], ["aberrants", 5]]},
    {"type": "overlord_vault", "twin": "capillary_towers", "pos": [6, 15], "loot": {"req": 5000, "prom": 5, "relics": 2}, "artifact": "legendary",
     "guards": [["necron_overlord", 1], ["necron_warriors", 14], ["lychguard", 4]],
     "twin_guards": [["hive_tyrant", 1], ["tyranid_warriors", 16], ["carnifex", 4]]},
]

# Roads: from below each town toward the centre and to the side lane.
def bfs_path(start, goal, passable):
    prev = {start: None}
    q = deque([start])
    while q:
        cur = q.popleft()
        if cur == goal:
            break
        for n in neighbors(*cur):
            if n not in prev and passable(n):
                prev[n] = cur
                q.append(n)
    path, cur = [], goal
    while cur is not None:
        path.append(cur)
        cur = prev[cur]
    return path[::-1]


def passable(cell):
    return grid[cell[1]][cell[0]] not in "#~"


for goal in [(13, 9), (18, 3)]:
    for cell in bfs_path((3, 4), goal, passable):
        put(cell[0], cell[1], "=")

all_objects = []
for o in objects:
    c, r = o["pos"]
    put(c, r, "." if grid[r][c] in "#~" else grid[r][c])
    all_objects.append(o)
    m = dict(o)
    m["pos"] = list(mirror(c, r))
    if "player" in o:
        m["player"] = 1
    if "twin" in o:
        m["type"] = o["twin"]
        m["guards"] = o["twin_guards"]
        for d in (o, m):
            d.pop("twin", None)
            d.pop("twin_guards", None)
    all_objects.append(m)

# Clear terrain around towns so heroes can step out.
for town in [TOWN, mirror(*TOWN)]:
    for n in neighbors(*town):
        if grid[n[1]][n[0]] in "#~":
            put(n[0], n[1], ".")

# Sanity: towns must connect.
reach = bfs_path(TOWN, mirror(*TOWN), passable)
assert reach[0] == TOWN, "towns are not connected"
for o in all_objects:
    c, r = o["pos"]
    assert passable((c, r)), o

out = {
    "id": "ember_reach",
    "name": "The Ember Reach",
    "description": "A shattered hive world split by crags. Two strongholds, a Necron tomb at its heart, and great monsters in its far corners.",
    "width": W,
    "height": H,
    "seats": 2,
    "size": "medium",
    # Lair guards grow every week (data/neutrals.json "growth").
    "guards_grow": True,
    "rows": ["".join(row) for row in grid],
    "objects": all_objects,
}
with open("data/maps/ember_reach.json", "w") as f:
    json.dump(out, f, indent=1)
print("\n".join(out["rows"]))
print(f"{len(all_objects)} objects")
