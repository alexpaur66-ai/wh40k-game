#!/usr/bin/env python3
"""Generates the handmade skirmish maps besides The Ember Reach (decision 0029):

  ash_crossing        small, two seats, one stronghold a side
  sundered_bastions   large, two seats, two strongholds a side and two neutral ones
  four_spires         four seats in the four corners, for teams of two

Two-seat maps are point-symmetric, exactly as tools/make_map.py and the campaign maps:
every cell and object on one half is mirrored by a 180 degree rotation onto the other
half (odd-r offset hexes stay consistent under that rotation when the height is even).

The four-seat map is drawn in its top-left quarter and copied to the other three: to the
top right by flipping left and right, and to the bottom half by the same 180 degree
rotation. The rotation is exact, so the top two seats against the bottom two (the
teams the setup screen suggests) is exactly fair. Flipping left and right is not exact
on offset hexes (odd rows sit half a hex to the right), so between the two seats of one
half a walk may differ by a step; the tool prints every distance so it stays small.

Seats: on a two-seat map the first image of a stronghold belongs to seat 0 and its
mirror to seat 1. On the four-seat map the images are top left (seat 0), top right
(seat 1), bottom right (seat 2) and bottom left (seat 3), so seats 0 and 2, and 1 and 3,
face each other across the centre. A stronghold with "player": -1 is neutral: a garrison
of its faction holds it until a hero storms it. A seat nobody takes at setup leaves its
strongholds neutral the same way (GameState.new_game).

Heroes 4's map places (decision 0034) stand on every map (decision 0050), placed like on
The Ember Reach: transports and a proving ground near home, a shrine, a camp and a warp
nexus a little further, a scholam and an auspex relay out on the flanks, a trade post
toward the enemy. The small Ash Crossing takes one place of each kind of rule (shrine
blessing, scholam, camp, trade post, relay, nexus); the larger maps take all eight.

Run from the repo root:  python3 tools/make_skirmish_maps.py [map id ...]
It prints each map, the travel cost from every seat's first stronghold to each kind of
place, and fails loudly if anything is unreachable or unfair.
"""
import json
import os
import random
import sys

sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), "campaign"))
from make_maps import COST, grid_neighbors, line, travel  # noqa: E402  (shared hex helpers)


class SkirmishMap:
    def __init__(self, map_id, name, description, w, h, seed, seats=2, size="medium", ruins=0.11, hills=0.09):
        assert h % 2 == 0, "height must be even for a fair mirror"
        assert seats in (2, 4)
        self.id, self.name, self.description, self.size = map_id, name, description, size
        self.w, self.h, self.seats = w, h, seats
        self.rng = random.Random(seed)
        self.grid = [["." for _ in range(w)] for _ in range(h)]
        self.objects = []
        # Rough ground scattered over the part that is drawn, then copied.
        for r in range(h):
            for c in range(w):
                if not self.drawn_part(c, r):
                    continue
                roll = self.rng.random()
                if roll < ruins:
                    self.put(c, r, "r")
                elif roll < ruins + hills:
                    self.put(c, r, "h")

    # --- Symmetry -------------------------------------------------------------------

    def images(self, c, r):
        """The cell and its copies, in seat order (see the module notes)."""
        if self.seats == 2:
            return [(c, r), (self.w - 1 - c, self.h - 1 - r)]
        return [(c, r), (self.w - 1 - c, r), (self.w - 1 - c, self.h - 1 - r), (c, self.h - 1 - r)]

    def drawn_part(self, c, r):
        if self.seats == 2:
            return r * self.w + c < (self.w * self.h) // 2
        return c < (self.w + 1) // 2 and r < self.h // 2

    def put(self, c, r, t):
        for ic, ir in self.images(c, r):
            self.grid[ir][ic] = t

    def cells(self, cells, t):
        for c, r in cells:
            self.put(c, r, t)

    def road(self, *waypoints):
        for a, b in zip(waypoints, waypoints[1:]):
            for c, r in line(a, b):
                self.put(c, r, "=")

    def passable(self, cell):
        return self.grid[cell[1]][cell[0]] not in "#~"

    def neighbors(self, c, r):
        return grid_neighbors(c, r, self.w, self.h)

    # --- Objects --------------------------------------------------------------------

    def add(self, type_, pos, types=None, places=None, **extra):
        """Adds an object and its copies. `types` gives each copy its own type (the bosses),
        `places` each copy of a stronghold its place name. A stronghold belongs to the seat
        of its copy unless player=-1 makes it neutral."""
        imgs = self.images(*pos)
        for i, (c, r) in enumerate(imgs):
            if not self.passable((c, r)):
                self.grid[r][c] = "."
            o = {"type": types[i] if types else type_, "pos": [c, r]}
            o.update(extra)
            if type_ == "town" and int(extra.get("player", 0)) >= 0:
                o["player"] = i
            if places:
                o["place"] = places[i]
            for key in ("guards", "loot"):
                if isinstance(extra.get(key), list) and extra[key] and isinstance(extra[key][0], list) and isinstance(extra[key][0][0], list):
                    o[key] = extra[key][i]   # a list per copy
            self.objects.append(o)

    # --- Checks and output ----------------------------------------------------------

    def finish(self, report=()):
        towns = [o for o in self.objects if o["type"] == "town"]
        homes = {}
        for t in towns:
            if t.get("player", -1) >= 0 and t["player"] not in homes:
                homes[t["player"]] = tuple(t["pos"])
        assert sorted(homes) == list(range(self.seats)), "%s: every seat needs a stronghold" % self.id
        seen = set()
        for o in self.objects:
            pos = tuple(o["pos"])
            assert 0 <= pos[0] < self.w and 0 <= pos[1] < self.h, "%s: %s is off the map" % (self.id, o)
            assert pos not in seen, "%s: two objects on %s" % (self.id, pos)
            seen.add(pos)
        for t in towns:
            for n in self.neighbors(*t["pos"]):
                if not self.passable(n):
                    self.put(n[0], n[1], ".")
        for o in self.objects:
            assert self.passable(tuple(o["pos"])), "%s: %s stands on impassable ground" % (self.id, o)
        # Every copy of a cell costs the same to cross.
        for r in range(self.h):
            for c in range(self.w):
                costs = {COST.get(self.grid[ir][ic]) for ic, ir in self.images(c, r)}
                assert len(costs) == 1, "%s: terrain is not symmetric at %s" % (self.id, (c, r))
        rows = ["".join(row) for row in self.grid]
        # Places and strongholds are the end of a march, never a way through: every place
        # must be reachable from every stronghold with the others standing in the way.
        stops = set(tuple(o["pos"]) for o in self.objects)
        dist = {s: travel_around(rows, homes[s], stops) for s in homes}
        for o in self.objects:
            pos = tuple(o["pos"])
            for s in homes:
                assert pos in dist[s], "%s: %s cannot be reached from seat %d" % (self.id, o, s)
        with open("data/artifacts.json") as f:
            pools = json.load(f)["rules"]["pools"]
        for o in self.objects:
            if o.get("artifact"):
                assert o["artifact"] in pools, "%s: %s is no relic pool" % (self.id, o)
        out = {"id": self.id, "name": self.name, "description": self.description,
               "width": self.w, "height": self.h, "seats": self.seats, "size": self.size,
               # Lair guards grow every week (data/neutrals.json "growth").
               "guards_grow": True,
               "rows": rows, "objects": self.objects}
        if self.seats == 4:
            out["teams"] = [[0, 1], [2, 3]]   # the exactly fair split: top against bottom
        with open("data/maps/%s.json" % self.id, "w") as f:
            json.dump(out, f, indent=1)
            f.write("\n")
        print("== %s (%s) %dx%d, %d seats, %d objects" % (self.id, self.name, self.w, self.h, self.seats, len(self.objects)))
        marks = {}
        for o in self.objects:
            p = tuple(o["pos"])
            if o["type"] == "town":
                marks[p] = str(o["player"]) if o.get("player", -1) >= 0 else "N"
            else:
                marks[p] = "B" if o["type"] in BOSSES else "o"
        for r, row in enumerate(rows):
            print(("  " if r & 1 else " ") + " ".join(marks.get((c, r), ch) for c, ch in enumerate(row)))
        # Each kind of place: the nearest one to each seat, and the spread between seats.
        # The four bosses count as one kind: which boss stands nearest differs by seat.
        def kind_of(o):
            if o["type"] in BOSSES:
                return "great monster"
            return "neutral town" if o["type"] == "town" and o.get("player", 0) < 0 else o["type"]
        kinds = sorted({kind_of(o) for o in self.objects})
        worst = 0
        for kind in kinds:
            spots = [tuple(o["pos"]) for o in self.objects if kind_of(o) == kind]
            if kind == "town" or not spots:
                continue
            near = [min(dist[s][p] for p in spots) for s in sorted(homes)]
            worst = max(worst, max(near) - min(near))
            print("  %-20s nearest from each seat: %s" % (kind, " ".join("%3d" % d for d in near)))
        if self.seats == 4:
            print("  across (0-2, 1-3): %d %d   beside (0-1, 2-3): %d %d   down (0-3, 1-2): %d %d" % (
                dist[0][homes[2]], dist[1][homes[3]], dist[0][homes[1]], dist[2][homes[3]], dist[0][homes[3]], dist[1][homes[2]]))
        else:
            print("  stronghold to stronghold: %d" % dist[0][homes[1]])
        for o in self.objects:
            if o["type"] in report:
                p = tuple(o["pos"])
                print("  %-20s at %-9s from seats: %s" % (o["type"], p, " ".join("%3d" % dist[s][p] for s in sorted(homes))))
        print("  largest spread between seats for the nearest place of a kind: %d" % worst)
        return out


BOSSES = ("plague_rift", "brood_temple", "overlord_vault", "capillary_towers")


def travel_around(rows, start, stops):
    """Like travel(), but a march ends on a place or stronghold: they are reached, never
    walked through."""
    import heapq
    h, w = len(rows), len(rows[0])
    dist = {start: 0}
    heap = [(0, start)]
    while heap:
        d, cur = heapq.heappop(heap)
        if d > dist[cur] or (cur != start and cur in stops):
            continue
        for n in grid_neighbors(cur[0], cur[1], w, h):
            t = rows[n[1]][n[0]]
            if t not in COST:
                continue
            nd = d + COST[t]
            if nd < dist.get(n, 10 ** 9):
                dist[n] = nd
                heapq.heappush(heap, (nd, n))
    return dist


# The four bosses with their hosts (as on The Ember Reach), and their spoils.
BOSS_HOSTS = {
    "plague_rift": [["great_unclean_one", 1], ["plaguebearers", 14], ["beasts_of_nurgle", 3]],
    "brood_temple": [["patriarch", 1], ["genestealers", 18], ["aberrants", 5]],
    "overlord_vault": [["necron_overlord", 1], ["necron_warriors", 14], ["lychguard", 4]],
    "capillary_towers": [["hive_tyrant", 1], ["tyranid_warriors", 16], ["carnifex", 4]],
}
BOSS_LOOT = {"req": 5000, "prom": 5, "relics": 2}
ZOMBIES = [["plague_zombies", 8], ["plague_zombies", 8], ["plague_zombies", 8]]


def boss_pair(m, pos, a, b):
    """Two bosses on a cell and its mirror (a two-seat map)."""
    m.add(a, pos, types=[a, b], guards=[BOSS_HOSTS[a], BOSS_HOSTS[b]], loot=BOSS_LOOT, artifact="legendary")


def ash_crossing():
    """Small. Two strongholds a short march apart across an ash flat cut by crag ridges,
    a guarded Reliquary on each side of the middle, and a great monster on each of the
    two edges that lie as far from one stronghold as from the other."""
    m = SkirmishMap("ash_crossing", "The Ash Crossing",
                    "A small, quick war. Two strongholds across an ash flat, a reliquary on each side of the middle, a great monster on each far edge.",
                    22, 16, seed=41001, seats=2, size="small")
    m.cells([(8, 0), (8, 1), (9, 2)], "#")
    m.cells([(0, 9), (1, 9), (2, 10)], "#")
    m.cells([(13, 4), (14, 4), (15, 5)], "#")
    m.cells([(6, 8), (7, 8)], "~")
    m.road((4, 4), (7, 6), (10, 7), (11, 8))
    m.road((3, 4), (3, 7), (2, 8))
    m.add("town", (3, 3))
    m.add("manufactorum", (7, 5))
    m.add("refinery", (9, 3), guards=[["neophyte_hybrids", 10]])
    m.add("cache", (1, 6), loot={"req": 1500})
    m.add("cache", (12, 6), loot={"prom": 4})
    m.add("waystone", (11, 1))
    m.add("memorial", (4, 11))
    m.add("hab_outbreak", (6, 2), guards=ZOMBIES, loot={"req": 1000})
    m.add("genestealer_lair", (3, 12), guards=[["neophyte_hybrids", 12], ["genestealers", 8]], loot={"prom": 5, "relics": 1}, artifact="uncommon")
    m.add("lost_wargear", (2, 8), artifact="common")
    m.add("reliquary", (14, 7), guards=[["canoptek_scarabs", 14], ["necron_warriors", 6]])
    m.add("lost_wargear", (16, 2), artifact="rare", guards=[["neophyte_hybrids", 10], ["genestealers", 6]])
    # Heroes 4's places (decision 0050), one of each kind of rule: a shrine and a camp on
    # the way out, a nexus on the lower flank, a scholam in the far corner, a relay beyond
    # the crags watching the north edge, and a trade post on each side of the middle.
    m.add("wayside_shrine", (5, 6))
    m.add("muster_camp", (10, 5))
    m.add("warp_nexus", (3, 9))
    m.add("scholam", (1, 11))
    m.add("auspex_relay", (11, 3))
    m.add("trade_post", (12, 5))
    # The bosses where the walk from both strongholds is the same.
    boss_pair(m, (8, 14), "plague_rift", "brood_temple")
    return m.finish(report=list(BOSSES) + ["trade_post"])


def sundered_bastions():
    """Large, for a long war. Each side holds two strongholds: its home and a second
    keep on its flank. Down the middle runs a spine of places as far from one home as
    from the other: two neutral strongholds, the four great monsters and a Necron tomb
    on each side of the centre."""
    m = SkirmishMap("sundered_bastions", "The Sundered Bastions",
                    "A large, long war. Each side holds two strongholds. Down the middle, as far from both: two neutral strongholds, all four great monsters and two Necron tombs.",
                    40, 28, seed=42001, seats=2, size="large")
    # Crag ridges and sludge that shape the routes.
    m.cells([(11, 0), (11, 1), (12, 2), (12, 3), (13, 4)], "#")
    m.cells([(0, 12), (1, 12), (2, 12), (3, 13), (4, 13)], "#")
    m.cells([(18, 5), (19, 5), (19, 6), (20, 7)], "#")
    m.cells([(9, 19), (10, 19), (10, 20), (11, 21), (11, 22)], "#")
    m.cells([(28, 1), (29, 1), (29, 2)], "#")
    m.cells([(6, 7), (7, 7), (14, 9), (15, 9), (27, 11), (28, 11)], "~")
    # Roads: home to the second keep, home to the middle, keep to the middle.
    home, keep = (4, 4), (5, 18)
    m.road((4, 5), (4, 10), (5, 15), (5, 17))
    m.road((5, 4), (11, 8), (18, 11), (21, 13))
    m.road((6, 18), (12, 16), (17, 14), (18, 14))
    m.add("town", home)
    m.add("town", keep, places=["Ashgate", "Cindermouth"])
    # The spine: as far from one home as from the other.
    m.add("town", (23, 5), player=-1, faction="random", places=["Vael's Rest", "the Hollow Spire"], garrison_weeks=3)
    boss_pair(m, (23, 1), "plague_rift", "brood_temple")
    boss_pair(m, (23, 9), "overlord_vault", "capillary_towers")
    m.add("necron_tomb", (22, 12), guards=[["canoptek_scarabs", 20], ["necron_warriors", 20], ["lychguard", 6]], loot={"relics": 3, "req": 3000}, artifact="great")
    # Each side's own country.
    m.add("manufactorum", (8, 6))
    m.add("manufactorum", (9, 15))
    m.add("refinery", (2, 8), guards=[["neophyte_hybrids", 12]])
    m.add("refinery", (14, 2), guards=[["termagants", 16]])
    m.add("reliquary", (16, 7), guards=[["canoptek_scarabs", 16], ["necron_warriors", 8]])
    m.add("cache", (1, 2), loot={"req": 1500})
    m.add("cache", (10, 11), loot={"prom": 4})
    m.add("cache", (2, 22), loot={"req": 2000})
    m.add("cache", (18, 2), loot={"relics": 1}, guards=[["plaguebearers", 6]])
    m.add("memorial", (7, 10))
    m.add("waystone", (13, 12))
    m.add("waystone", (2, 16))
    m.add("hab_outbreak", (7, 2), guards=ZOMBIES, loot={"req": 1000})
    m.add("hab_outbreak", (8, 21), guards=ZOMBIES, loot={"req": 1000})
    m.add("zombie_pit", (12, 7), guards=[["plague_zombies", 35]], loot={"req": 2000}, artifact="common")
    m.add("genestealer_lair", (3, 25), guards=[["neophyte_hybrids", 14], ["genestealers", 10]], loot={"prom": 6, "relics": 1}, artifact="uncommon")
    m.add("spore_crater", (13, 20), guards=[["termagants", 30], ["tyranid_warriors", 10]], loot={"prom": 4, "req": 1500}, artifact="uncommon")
    m.add("lost_wargear", (5, 8), artifact="common")
    m.add("lost_wargear", (10, 25), artifact="rare", guards=[["neophyte_hybrids", 10], ["genestealers", 6]])
    # Heroes 4's places (decision 0050): transports and a proving ground by the home, a
    # shrine on the road to the second keep, a nexus and a scholam beyond it, a camp and a
    # relay toward the spine, and a trade post on the north road to the middle.
    m.add("motor_pool", (1, 5))
    m.add("proving_ground", (9, 4))
    m.add("wayside_shrine", (2, 13))
    m.add("warp_nexus", (8, 16))
    m.add("scholam", (6, 25))
    m.add("muster_camp", (14, 11))
    m.add("auspex_relay", (14, 14))
    m.add("trade_post", (16, 4))
    return m.finish(report=list(BOSSES) + ["town", "necron_tomb"])


# Heroes 4's places on The Four Spires (decision 0050), drawn in the top-left quarter. Each
# cell was picked so that all four seats walk the same to their nearest place of each kind
# (the left-right flip is not exact on offset hexes, so many cells are not).
FOUR_SPIRES_PLACES = [("motor_pool", (1, 4)), ("proving_ground", (8, 6)), ("wayside_shrine", (6, 9)),
                      ("warp_nexus", (4, 12)), ("muster_camp", (10, 8)), ("auspex_relay", (12, 9)),
                      ("scholam", (15, 4)), ("trade_post", (8, 13))]


def four_spires(places=None):
    """Four seats, one in each corner. The top two against the bottom two is the fair
    split for teams; four alone works as well. Each corner has its own sites and a first
    lair; the four great monsters stand on the left and right edges between a top seat
    and a bottom one, and a ring of spore craters guards the middle."""
    m = SkirmishMap("four_spires", "The Four Spires",
                    "Four strongholds in four corners, for two against two or everyone alone. Great monsters stand between the sides; spore craters ring the middle.",
                    36, 32, seed=43001, seats=4, size="large")
    m.cells([(10, 0), (10, 1), (11, 2), (11, 3)], "#")
    m.cells([(0, 10), (1, 10), (2, 11), (3, 11)], "#")
    m.cells([(14, 7), (15, 7), (15, 8)], "#")
    m.cells([(7, 9), (8, 9), (12, 13)], "~")
    m.road((4, 5), (8, 8), (13, 12), (16, 15))
    m.road((5, 4), (12, 5), (17, 5))
    m.road((4, 6), (4, 11), (5, 15))
    m.add("town", (4, 4))
    m.add("manufactorum", (8, 3))
    m.add("refinery", (2, 7), guards=[["neophyte_hybrids", 12]])
    m.add("reliquary", (13, 3), guards=[["canoptek_scarabs", 14], ["necron_warriors", 6]])
    m.add("cache", (1, 1), loot={"req": 1500})
    m.add("cache", (9, 12), loot={"prom": 4})
    m.add("waystone", (6, 12))
    m.add("memorial", (16, 2))
    m.add("hab_outbreak", (7, 1), guards=ZOMBIES, loot={"req": 1000})
    m.add("zombie_pit", (11, 9), guards=[["plague_zombies", 35]], loot={"req": 2000}, artifact="common")
    m.add("lost_wargear", (6, 6), artifact="common")
    m.add("spore_crater", (15, 13), guards=[["termagants", 30], ["tyranid_warriors", 10]], loot={"prom": 4, "req": 1500}, artifact="uncommon")
    # Heroes 4's places (decision 0050): transports behind the stronghold, a proving ground
    # and a shrine near it, a nexus on the outer flank by the great monster, a camp on the
    # way to the middle, a relay over the spore craters, a scholam on the road toward the
    # seat beside, and a trade post toward the seat across the middle line.
    for kind, pos in (places or FOUR_SPIRES_PLACES):
        m.add(kind, pos)
    # The bosses on the edges between the top and bottom seats, one of each kind.
    hosts = [BOSS_HOSTS[b] for b in BOSSES]
    m.add("plague_rift", (2, 13), types=list(BOSSES), guards=hosts, loot=BOSS_LOOT, artifact="legendary")
    return m.finish(report=list(BOSSES))


MAPS = {"ash_crossing": ash_crossing, "sundered_bastions": sundered_bastions, "four_spires": four_spires}

if __name__ == "__main__":
    for map_id in (sys.argv[1:] or MAPS.keys()):
        MAPS[map_id]()
