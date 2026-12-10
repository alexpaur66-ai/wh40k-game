#!/usr/bin/env python3
"""Generates the campaign maps in data/maps/cindrael_*.json.

Every map is point-symmetric for two players: each cell and object on one half is
mirrored by a 180 degree rotation onto the other half (odd-r offset hexes stay
consistent under that rotation when the map height is even). There is no central
cell, so a one-of-a-kind site sits on one of the two cells nearest the centre, on
the side of the player who moves second. A cell and its mirror image always cost the
same to cross; they need not look the same (crags or sludge, hills or ruins), so
that a map can have a north and a south.

A guarded place can hold a relic for the hero who beats it: artifact="<pool>", a pool of
data/artifacts.json ("common", "uncommon", "rare", "great", "legendary"). Only places with
guards hold one, and a place and its twin always hold the same.

The neutral monsters (decision 0023): every chapter has one family. From chapter 2 on a
pair of its lairs stands where the nearer Feral Ork Camps or Dens of the Turned stood, at
about the same strength (by turns, so that the Orks and Chaos lose as many camps that join
them); chapter 1 adds a pair and keeps its Choir bands. Each
half of the map holds a boss lair of that family (boss_lair()), its boss set to the
heroes' levels in that chapter with boss_pct (percent of its health and damage).

Run from the repo root:  python3 tools/campaign/make_maps.py [map id ...]
It prints each map, the travel cost from both strongholds to every named site, the relics
that wait on it, and fails loudly if anything is unreachable or unfair.
"""
import heapq
import json
import random
import sys
from collections import deque

COST = {".": 2, "=": 1, "r": 3, "h": 3}   # "#" and "~" are impassable (data/world.json)


def _cube(c, r):
    x = c - (r - (r & 1)) // 2
    return (x, -x - r, r)


def line(a, b):
    """Cells of the straight hex line from a to b (odd-r offset coordinates)."""
    ax, ay, az = _cube(*a)
    bx, by, bz = _cube(*b)
    n = max(abs(ax - bx), abs(ay - by), abs(az - bz))
    out = []
    for i in range(n + 1):
        t = i / n if n else 0.0
        x = ax + (bx - ax) * t + 1e-6
        y = ay + (by - ay) * t + 2e-6
        z = az + (bz - az) * t - 3e-6
        rx, ry, rz = round(x), round(y), round(z)
        dx, dy, dz = abs(rx - x), abs(ry - y), abs(rz - z)
        if dx > dy and dx > dz:
            rx = -ry - rz
        elif dy > dz:
            ry = -rx - rz
        else:
            rz = -rx - ry
        out.append((rx + (rz - (rz & 1)) // 2, rz))
    return out


def grid_neighbors(c, r, w, h):
    if r & 1:
        dirs = [(1, 0), (1, -1), (0, -1), (-1, 0), (0, 1), (1, 1)]
    else:
        dirs = [(1, 0), (0, -1), (-1, -1), (-1, 0), (-1, 1), (0, 1)]
    for dc, dr in dirs:
        nc, nr = c + dc, r + dr
        if 0 <= nc < w and 0 <= nr < h:
            yield nc, nr


def travel(rows, start):
    """Cheapest movement cost from a cell to every cell (entering a cell costs its terrain)."""
    h, w = len(rows), len(rows[0])
    dist = {start: 0}
    heap = [(0, start)]
    while heap:
        d, cur = heapq.heappop(heap)
        if d > dist[cur]:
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


class Map:
    def __init__(self, map_id, name, description, w, h, seed, ruins=0.10, hills=0.08, fill="."):
        """`fill` is what the map is made of before anything is drawn on it: open ground
        with ruins and hills scattered over it, or "#" for a map that is carved out of
        solid structure with room() and road()."""
        assert h % 2 == 0, "height must be even for a fair mirror"
        self.id, self.name, self.description = map_id, name, description
        self.w, self.h = w, h
        self.rng = random.Random(seed)
        self.grid = [[fill for _ in range(w)] for _ in range(h)]
        self.objects = []
        if fill != ".":
            return
        for r in range(h):
            for c in range(w):
                if r * w + c >= (w * h) // 2:
                    continue
                roll = self.rng.random()
                if roll < ruins:
                    self.put(c, r, "r")
                elif roll < ruins + hills:
                    self.put(c, r, "h")

    def mirror(self, c, r):
        return (self.w - 1 - c, self.h - 1 - r)

    def neighbors(self, c, r):
        return grid_neighbors(c, r, self.w, self.h)

    def put(self, c, r, t):
        """Sets a cell and its mirror image."""
        self.grid[r][c] = t
        mc, mr = self.mirror(c, r)
        self.grid[mr][mc] = t

    def cells(self, cells, t):
        for c, r in cells:
            self.put(c, r, t)

    def room(self, c0, r0, c1, r1, rubble=0.0):
        """Carves a rectangle of floor (and its mirror image). `rubble` is the share of
        its cells that are strewn with ruins."""
        for r in range(r0, r1 + 1):
            for c in range(c0, c1 + 1):
                self.put(c, r, "r" if self.rng.random() < rubble else ".")

    def paint(self, cells, t):
        """Changes how cells look and leaves their mirror images as they are. Only for
        terrain that costs the same to cross (sludge for crags, ruins for hills), so
        that the map stays fair."""
        for c, r in cells:
            assert COST.get(self.grid[r][c]) == COST.get(t), "%s: painting %s over %s at %s changes the cost" % (self.id, t, self.grid[r][c], (c, r))
            self.grid[r][c] = t

    def passable(self, cell):
        return self.grid[cell[1]][cell[0]] not in "#~"

    def path(self, start, goal, avoid=()):
        """Shortest path in steps over passable ground."""
        prev = {start: None}
        q = deque([start])
        while q:
            cur = q.popleft()
            if cur == goal:
                break
            for n in self.neighbors(*cur):
                if n not in prev and self.passable(n) and n not in avoid:
                    prev[n] = cur
                    q.append(n)
        assert goal in prev, "%s: no path %s -> %s" % (self.id, start, goal)
        out, cur = [], goal
        while cur is not None:
            out.append(cur)
            cur = prev[cur]
        return out[::-1]

    def road(self, *waypoints):
        """Lays road in straight hex lines through the waypoints (and the mirrored road)."""
        for a, b in zip(waypoints, waypoints[1:]):
            for c, r in line(a, b):
                self.put(c, r, "=")

    def add(self, type_, pos, mirrored=True, **extra):
        """Adds an object. Mirrored objects get a twin; a mirrored town belongs to player 2."""
        c, r = pos
        if not self.passable((c, r)):
            if mirrored:
                self.put(c, r, ".")
            else:
                self.grid[r][c] = "."
        o = {"type": type_, "pos": [c, r]}
        o.update(extra)
        if type_ == "town":
            o["player"] = 0
        self.objects.append(o)
        if mirrored:
            m = dict(o)
            m["pos"] = list(self.mirror(c, r))
            if type_ == "town":
                m["player"] = 1
            self.objects.append(m)

    def travel(self, start):
        return travel(["".join(row) for row in self.grid], start)

    def finish(self, report=()):
        towns = [o for o in self.objects if o["type"] == "town"]
        assert len(towns) == 2 and towns[0]["player"] == 0 and towns[1]["player"] == 1
        seen = set()
        for o in self.objects:
            pos = tuple(o["pos"])
            assert pos not in seen, "%s: two objects on %s" % (self.id, pos)
            seen.add(pos)
            assert self.passable(pos), "%s: %s stands on impassable ground" % (self.id, o)
        for town in towns:
            for n in self.neighbors(*town["pos"]):
                if not self.passable(n):
                    self.grid[n[1]][n[0]] = "."
        # A cell and its mirror image must cost the same to cross.
        for r in range(self.h):
            for c in range(self.w):
                mc, mr = self.mirror(c, r)
                assert COST.get(self.grid[r][c]) == COST.get(self.grid[mr][mc]), "%s: terrain is not symmetric at %s" % (self.id, (c, r))
        d0 = self.travel(tuple(towns[0]["pos"]))
        d1 = self.travel(tuple(towns[1]["pos"]))
        for o in self.objects:
            pos = tuple(o["pos"])
            assert pos in d0 and pos in d1, "%s: %s cannot be reached" % (self.id, o)
        # A relic waits only where guards stand, and a place and its twin hold the same.
        with open("data/artifacts.json") as f:
            pools = json.load(f)["rules"]["pools"]
        relics = {tuple(o["pos"]): o for o in self.objects if o.get("artifact")}
        for pos, o in relics.items():
            assert o["artifact"] in pools, "%s: %s is no relic pool (%s)" % (self.id, o["artifact"], o)
            assert o.get("guards"), "%s: a relic without guards at %s" % (self.id, pos)
            twin = relics.get(self.mirror(*pos))
            assert twin is not None and twin is not o and (twin["type"], twin["artifact"]) == (o["type"], o["artifact"]), \
                "%s: the relic at %s has no twin that holds the same" % (self.id, pos)
        rows = ["".join(row) for row in self.grid]
        out = {"id": self.id, "name": self.name, "description": self.description,
               "width": self.w, "height": self.h, "rows": rows, "objects": self.objects}
        with open("data/maps/%s.json" % self.id, "w") as f:
            json.dump(out, f, indent=1)
            f.write("\n")
        print("== %s (%s) %dx%d, %d objects" % (self.id, self.name, self.w, self.h, len(self.objects)))
        marks = {tuple(o["pos"]): ("T" if o["type"] == "town" else "o") for o in self.objects}
        for name in report:
            for o in self.objects:
                if o["type"] == name:
                    marks[tuple(o["pos"])] = "*"
        for r, row in enumerate(rows):
            print(("  " if r & 1 else " ") + " ".join(marks.get((c, r), ch) for c, ch in enumerate(row)))
        for name in report:
            for o in self.objects:
                if o["type"] == name:
                    pos = tuple(o["pos"])
                    print("  %-22s at %-9s travel cost from stronghold 1: %3d, from stronghold 2: %3d" % (name, pos, d0[pos], d1[pos]))
        print("  stronghold to stronghold: %d" % d0[tuple(towns[1]["pos"])])
        told = set()
        for pos, o in relics.items():
            if self.mirror(*pos) not in told:
                told.add(pos)
                print("  a relic (%s) with %s at %s and with its twin: travel cost from stronghold 1: %3d, from stronghold 2: %3d" % (o["artifact"], o["type"], pos, d0[pos], d1[pos]))
        return out


def boss_lair(m, type_, pos, boss, escort, boss_pct, relic, loot):
    """A boss lair of the chapter's family in each half of the map (pos and its mirror)."""
    m.add(type_, pos, guards=[[boss, 1]] + escort, boss_pct=boss_pct, artifact=relic, loot=loot)


def landfall():
    """Chapter 1. Two landing zones on the ash plain. The pilgrim road runs between them from
    the Pilgrim's Gate in the south-west to the Kneeling Stone in the north-east, and passes
    through the Candle Mile: a short defile walled by crags, with an Ash Choir band at each end."""
    m = Map("cindrael_1_landfall", "Landfall",
            "The ash plain of Cindrael. Two landing zones, and between them the pilgrim road with its three shrines.",
            24, 16, seed=1001, ruins=0.09, hills=0.08)
    gate, mile, stone = (4, 12), (12, 8), (19, 3)
    choir_gate = (10, 9)            # its twin at (13, 6) closes the other end of the defile
    town = (3, 3)
    # A crag ridge shelters each landing zone from the far shrine; seeps of burning promethium.
    m.cells([(8, 0), (8, 1), (9, 2), (9, 3)], "#")
    m.cells([(0, 8), (1, 8), (2, 9)], "#")
    m.cells([(11, 1), (11, 2), (16, 5), (17, 5), (1, 13), (2, 13)], "~")
    # The pilgrim road with a stub to the map edge, then tracks from the landing zone to its
    # nearer shrine and to the road short of the Candle Mile.
    m.road((0, 15), (2, 14), gate, (7, 11), choir_gate, (11, 8), (11, 7))
    m.road((3, 4), (2, 6), (3, 9), (4, 11))
    m.road((4, 4), (6, 7), (7, 10))
    # The Candle Mile: four road cells ringed by crags, open only through the two Choir bands.
    m.cells([(12, 6), (11, 6), (10, 7), (10, 8)], "#")
    m.add("town", town)
    m.add("pilgrims_gate", gate, mirrored=False)
    m.add("kneeling_stone", stone, mirrored=False)
    m.add("candle_mile", mile, mirrored=False)
    m.add("choir_band", choir_gate, guards=[["choir_pilgrims", 50], ["choir_wardens", 24]], loot={"req": 2000, "relics": 1}, artifact="common")
    m.add("choir_band", (6, 11), guards=[["choir_pilgrims", 18], ["choir_wardens", 6]], loot={"req": 1000})
    # The Necrons: the landings have stirred a tomb under the plain.
    m.add("necron_tomb", (10, 12), guards=[["canoptek_scarabs", 14], ["necron_warriors", 3]], loot={"req": 1000})
    boss_lair(m, "overlord_vault", (9, 0), "necron_overlord", [["necron_warriors", 8], ["lychguard", 2]], -60, "rare", {"req": 2500, "prom": 2, "relics": 1})
    m.add("feral_camp", (6, 4), guards=[["gretchin", 16], ["boyz", 4]], loot={"req": 800})
    m.add("turned_den", (1, 10), guards=[["cultists", 20], ["chaos_marines", 2]], loot={"req": 1000, "prom": 2})
    m.add("manufactorum", (6, 2))
    m.add("refinery", (1, 6))
    m.add("reliquary", (10, 1))
    m.add("memorial", (8, 8))
    m.add("cache", (1, 1), loot={"req": 1500})
    m.add("cache", (5, 8), loot={"prom": 3})
    m.add("cache", (14, 1), loot={"relics": 1})
    return m.finish(report=["pilgrims_gate", "candle_mile", "kneeling_stone", "choir_band", "overlord_vault"])


def ash_choirs():
    """Chapter 2. The ridge country north of the plain. Each stronghold sits in a basin walled by
    crags, with two passes out, each held by a Choir watch: a lightly held pass into the wing on
    its own side and a strongly held one into the other wing. The two wings meet only in the
    Singing Hollow, where the great congregation stands in the way."""
    m = Map("cindrael_2_ash_choirs", "The Ash Choirs",
            "The ridge country north of the ash plain. The Ash Choir holds every pass, and the two halves of the land meet only in the Singing Hollow.",
            30, 20, seed=2002, ruins=0.07, hills=0.10)
    town = (5, 15)
    near_pass, far_pass = (4, 10), (12, 15)     # their twins, (25, 9) and (17, 4), are the other basin's
    hollow = (15, 10)                           # the congregation; its twin cell (14, 9) stays empty
    # The ridge: a wall along row 10 and down column 12 (mirrored: along row 9 and up column 17).
    m.cells([(c, 10) for c in range(0, 14)], "#")
    m.cells([(12, r) for r in range(11, 20)], "#")
    # The saddle between the two ridges is closed except for the two cells of the Hollow.
    m.cells([(14, 10), (13, 9)], "#")
    # Thicker crags away from the passes, and a tarn of burning sludge in each wing.
    m.cells([(0, 9), (1, 9), (8, 9), (9, 9), (10, 9), (11, 9), (13, 12), (13, 13), (13, 18), (13, 19), (11, 11), (10, 11)], "#")
    m.cells([(4, 2), (5, 2), (5, 3), (11, 8)], "~")
    # Open ground round the Hollow and in front of every pass.
    m.cells([(14, 9), (14, 8), (13, 8), (15, 8), (3, 9), (4, 9), (3, 11), (4, 11), (11, 15), (13, 14), (13, 15), (13, 16)], ".")
    # Roads: from each stronghold to its two passes, and the ridge road through each wing
    # from the near pass to the Hollow, with a spur towards the other side's far pass.
    m.road((5, 14), (4, 11))
    m.road((6, 15), (11, 15))
    m.road((4, 9), (6, 6), (11, 5), (14, 8))
    m.road((11, 5), (15, 4), (16, 4))
    m.add("town", town)
    m.add("choir_watch", near_pass, guards=[["choir_pilgrims", 40], ["choir_wardens", 30], ["choir_cantors", 6]], loot={"req": 2000})
    m.add("choir_watch", far_pass, guards=[["choir_pilgrims", 70], ["choir_wardens", 50], ["choir_cantors", 16]], loot={"req": 3000, "relics": 1})
    m.add("great_congregation", hollow, mirrored=False,
          guards=[["choir_pilgrims", 100], ["choir_wardens", 60], ["choir_cantors", 22]], loot={"req": 5000, "prom": 4, "relics": 2})
    # The basin.
    m.add("manufactorum", (9, 18))
    m.add("refinery", (1, 12))
    m.add("feral_camp", (9, 13), guards=[["gretchin", 30], ["boyz", 10]], loot={"req": 1200})
    # A Genestealer Cult hides among the ridge folk.
    m.add("genestealer_lair", (1, 18), guards=[["neophyte_hybrids", 24], ["genestealers", 8]], loot={"req": 1500, "prom": 2})
    boss_lair(m, "brood_temple", (2, 0), "patriarch", [["genestealers", 14], ["aberrants", 2]], -45, "rare", {"req": 3000, "prom": 3, "relics": 1})
    m.add("cache", (11, 19), loot={"req": 1500})
    m.add("cache", (0, 15), loot={"prom": 3})
    # The wing beyond the near pass (its twin lies beyond the other side's near pass).
    m.add("hymnal_wall", (8, 3), mirrored=False)
    m.add("lantern_stair", m.mirror(8, 3), mirrored=False)
    m.add("choir_band", (9, 6), guards=[["choir_pilgrims", 50], ["choir_wardens", 30], ["choir_cantors", 8]], loot={"req": 2000, "relics": 1})
    m.add("reliquary", (2, 2))
    m.add("manufactorum", (14, 2))
    m.add("memorial", (9, 8))
    m.add("waystone", (0, 6))
    m.add("feral_camp", (12, 1), guards=[["gretchin", 50], ["boyz", 20], ["nobz", 4]], loot={"prom": 4, "relics": 1})
    m.add("turned_den", (2, 6), guards=[["cultists", 50], ["chaos_marines", 10], ["havocs", 3]], loot={"req": 2500, "prom": 2}, artifact="common")
    m.add("cache", (0, 0), loot={"relics": 1})
    m.add("cache", (6, 0), loot={"req": 2000})
    m.add("cache", (15, 7), loot={"prom": 4})
    m.add("cache", (5, 4), loot={"req": 1500})
    return m.finish(report=["great_congregation", "choir_watch", "hymnal_wall", "lantern_stair", "choir_band", "brood_temple"])


def sanctorum():
    """Chapter 3. The head of the valley. The Sanctorum's wall runs across the whole map, from
    the north edge to the south edge, and the Sanctorum itself stands in the middle of it: four
    cells of courtyard ringed by crags, with a great gate on each side. The wall has two more
    gates, a postern near each end, which lead past the Sanctorum from one half of the valley
    to the other. The Penitent hold all four; nothing else joins the two halves."""
    m = Map("cindrael_3_sanctorum", "The Sanctorum of Saint Ilsabet",
            "The head of the pilgrim road. The Sanctorum's wall closes the valley from cliff to cliff, and the Penitent hold its gates.",
            30, 20, seed=3003, ruins=0.06, hills=0.09)
    town = (4, 15)
    gate, postern = (13, 9), (14, 3)            # their twins: the east gate (16, 10), the south postern (15, 16)
    shrine = (15, 10)                           # the Sanctorum; the courtyard is (14, 9), (15, 9), (14, 10) and this cell
    # The wall: column 14 from the north edge down to the Sanctorum (mirrored: column 15 up from
    # the south edge), and the ring of crags round the courtyard.
    m.cells([(14, r) for r in range(0, 9)], "#")
    m.cells([(15, 8), (16, 8), (16, 9)], "#")
    # Buttresses, so that the Sanctorum reads as a fortress and each gate has one approach.
    m.cells([(15, 7), (16, 7), (17, 8), (17, 9), (13, 6), (13, 7)], "#")
    m.cells([(14, 9), (15, 9)], ".")
    # Cliffs at the head of the valley and seeps of burning promethium.
    m.cells([(0, 0), (1, 0), (0, 1), (8, 0), (9, 0), (9, 1), (0, 10), (1, 10), (0, 11), (7, 11), (8, 11), (8, 12)], "#")
    m.cells([(5, 5), (6, 5), (6, 6), (10, 13), (10, 14)], "~")
    # Open ground before the gates.
    m.cells([(12, 9), (13, 8), (12, 8), (11, 9), (13, 3), (13, 2), (13, 4), (15, 3), (15, 2), (15, 4)], ".")
    # Roads: the pilgrim road from the stronghold to the west gate, a track to the south
    # postern, and the wall road north through the far wing to the north postern.
    m.road((5, 14), (8, 13), (11, 10), (12, 9))
    m.road((5, 15), (9, 16), (14, 16))
    m.road((11, 10), (11, 6), (12, 4), (13, 3))
    m.add("town", town)
    m.add("sanctorum", shrine, mirrored=False)
    m.add("penitent_gate", gate, guards=[["repentia", 28], ["penitent_engine", 7], ["exorcist", 2]], loot={"req": 4000, "relics": 2})
    m.add("penitent_postern", postern, guards=[["repentia", 22], ["penitent_engine", 5], ["exorcist", 1]], loot={"req": 2500, "prom": 2})
    m.add("field_of_staves", (10, 8), mirrored=False)
    m.add("last_well", m.mirror(10, 8), mirrored=False)
    # The home quarter, south of the pilgrim road.
    m.add("manufactorum", (1, 17))
    m.add("refinery", (7, 18))
    # The Plague: the pilgrims who died before the shut gates have risen.
    m.add("zombie_pit", (9, 15), guards=[["plague_zombies", 24], ["plaguebearers", 8]], loot={"req": 1500})
    boss_lair(m, "plague_rift", (3, 0), "great_unclean_one", [["plaguebearers", 20], ["beasts_of_nurgle", 4]], -10, "great", {"req": 3500, "prom": 3, "relics": 2})
    m.add("turned_den", (2, 12), guards=[["cultists", 44], ["chaos_marines", 7]], loot={"req": 1500, "prom": 2})
    m.add("cache", (0, 19), loot={"req": 1500})
    m.add("cache", (12, 18), loot={"prom": 3})
    m.add("cache", (6, 12), loot={"req": 1500})
    m.add("memorial", (12, 13))
    # The far wing, north of it.
    m.add("reliquary", (2, 3))
    m.add("manufactorum", (10, 2))
    m.add("waystone", (4, 8))
    m.add("feral_camp", (6, 2), guards=[["gretchin", 60], ["boyz", 26], ["nobz", 6]], loot={"prom": 4, "relics": 1}, artifact="uncommon")
    m.add("turned_den", (2, 6), guards=[["cultists", 60], ["chaos_marines", 12], ["havocs", 4]], loot={"req": 3000, "prom": 2})
    m.add("cache", (12, 0), loot={"relics": 1})
    m.add("cache", (0, 5), loot={"req": 2000})
    m.add("cache", (9, 5), loot={"prom": 4})
    out = m.finish(report=["sanctorum", "penitent_gate", "penitent_postern", "field_of_staves", "last_well", "plague_rift"])
    # Nothing joins the two halves but the four gates.
    gates = {tuple(o["pos"]) for o in m.objects if o["type"] in ("penitent_gate", "penitent_postern")}
    towns = [tuple(o["pos"]) for o in m.objects if o["type"] == "town"]
    seen, todo = {towns[0]}, [towns[0]]
    while todo:
        cur = todo.pop()
        for n in m.neighbors(*cur):
            if n not in seen and n not in gates and m.passable(n):
                seen.add(n)
                todo.append(n)
    assert towns[1] not in seen and tuple(shrine) not in seen, "%s: the wall leaks" % m.id
    return out


def cinder_forges():
    """Chapter 4. The floor of the dead forge-hive. Each stronghold stands in a walled compound
    with two ways out: the works gate, on the road to the Great Forge, and a side gate into the
    yard behind it. Beyond the gates the manufactorum is open ground that both players share,
    with the wells that still pump. The Great Forge stands in the middle: a hall of four cells
    ringed by furnace stacks, with a door on each side, and the Chained One inside it."""
    m = Map("cindrael_4_cinder_forges", "The Cinder Forges",
            "The floor of the dead forge-hive. Its wells still pump, its fields still burn, and in the Great Forge something is chained.",
            34, 22, seed=4004, ruins=0.15, hills=0.03)
    town = (4, 16)
    works_gate, side_gate = (10, 14), (5, 9)    # their twins: (23, 7) and (28, 12)
    door = (15, 10)                             # the west door of the hall; its twin, the east door, is (18, 11)
    forge = (17, 11)                            # the hall is (16, 10), (17, 10), (16, 11) and this cell
    # The compound: a wall along row 9 from the west edge and down column 10 to the south edge.
    m.cells([(c, 9) for c in range(0, 11)], "#")
    m.cells([(10, r) for r in range(10, 22)], "#")
    # The hall of the Great Forge: four cells ringed by furnace stacks, open only at the two doors.
    m.cells([(16, 9), (15, 9), (15, 11), (17, 9)], "#")
    m.cells([(16, 10), (17, 10)], "=")
    # Slag channels: burning sludge that cuts the floor into yards, and buttresses by the hall.
    m.cells([(13, 4), (13, 5), (14, 5), (14, 6), (12, 17), (12, 18), (13, 18), (13, 19)], "~")
    m.cells([(14, 8), (13, 12), (14, 12)], "#")
    m.cells([(0, 0), (1, 0), (0, 1), (7, 0), (8, 0), (0, 21), (1, 21)], "#")
    # Open ground before the gates and the doors.
    m.cells([(11, 14), (11, 13), (11, 15), (9, 14), (5, 8), (4, 8), (5, 10), (4, 10), (14, 10), (14, 9), (14, 11)], ".")
    # Roads: stronghold to the works gate and on to the west door; stronghold to the side gate;
    # the yard road north from the side gate and east along the top of the floor.
    m.road((5, 16), (9, 14), (11, 14), (14, 11), (14, 10))
    m.road((4, 15), (4, 11), (5, 10))
    m.road((5, 8), (6, 5), (9, 3), (15, 2), (20, 4), (22, 7))
    m.add("town", town)
    m.add("great_forge", forge, mirrored=False)
    m.add("forge_door", door, guards=[["cultists", 70], ["chaos_marines", 18], ["havocs", 6], ["possessed", 4]], loot={"req": 3000, "prom": 4, "relics": 1})
    m.add("works_gate", works_gate, guards=[["cultists", 70], ["chaos_marines", 16], ["havocs", 5]], loot={"req": 2500, "prom": 2})
    m.add("scrap_gate", side_gate, guards=[["gretchin", 70], ["boyz", 30], ["nobz", 6]], loot={"req": 2000, "relics": 1})
    m.add("muster_square", (12, 8), mirrored=False)
    m.add("iron_graves", m.mirror(12, 8), mirrored=False)
    # The compound.
    m.add("manufactorum", (1, 18))
    m.add("refinery", (7, 19))
    m.add("feral_camp", (8, 12), guards=[["gretchin", 50], ["boyz", 18]], loot={"req": 1500})
    # The Genestealer Cult again, at home among the forge workers.
    m.add("genestealer_lair", (1, 12), guards=[["neophyte_hybrids", 30], ["genestealers", 12], ["aberrants", 1]], loot={"req": 1500, "prom": 2})
    boss_lair(m, "brood_temple", (2, 0), "patriarch", [["genestealers", 36], ["aberrants", 8]], 40, "great", {"req": 4000, "prom": 4, "relics": 2})
    m.add("cache", (0, 20), loot={"req": 2000})
    m.add("cache", (8, 17), loot={"prom": 4})
    m.add("cache", (2, 14), loot={"relics": 1})
    m.add("memorial", (7, 21))
    # The yard behind the side gate.
    m.add("reliquary", (2, 5))
    m.add("refinery", (8, 6))
    m.add("waystone", (1, 2))
    m.add("feral_camp", (10, 1), guards=[["gretchin", 80], ["boyz", 36], ["nobz", 9]], loot={"prom": 5, "relics": 1})
    m.add("cache", (4, 1), loot={"req": 2500})
    m.add("cache", (11, 6), loot={"relics": 1})
    # The floor before the works gate.
    m.add("refinery", (13, 15))
    m.add("manufactorum", (14, 19))
    m.add("turned_den", (15, 16), guards=[["cultists", 80], ["chaos_marines", 16], ["havocs", 6]], loot={"req": 3000, "prom": 3}, artifact="rare")
    m.add("cache", (12, 21), loot={"prom": 4})
    m.add("cache", (12, 11), loot={"req": 2000})
    out = m.finish(report=["great_forge", "forge_door", "works_gate", "scrap_gate", "muster_square", "iron_graves", "brood_temple"])
    # Nobody leaves a compound, or enters one, except through its two gates.
    gates = {tuple(o["pos"]) for o in m.objects if o["type"] in ("works_gate", "scrap_gate")}
    towns = [tuple(o["pos"]) for o in m.objects if o["type"] == "town"]
    for own in towns:
        seen, todo = {own}, [own]
        while todo:
            cur = todo.pop()
            for n in m.neighbors(*cur):
                if n not in seen and n not in gates and m.passable(n):
                    seen.add(n)
                    todo.append(n)
        assert tuple(forge) not in seen and all(t in seen for t in towns if t == own) and not any(t in seen for t in towns if t != own), "%s: a compound leaks" % m.id
    return out


def sleeping_ancient():
    """Chapter 5. The under-hive, carved out of solid structure. Each stronghold stands in a
    hall with three ways out, and every one of them is held: the transit way to the Sanctum,
    kept by a gallery of sentry guns; the cistern stair up to the hall's own cistern, kept by
    cultists and renegade Astartes at a sluice gate; and the low road to the other side's cistern, kept by a tribe
    of Feral Orks. The Sanctum lies in the middle: one vestibule, a door at each end, and in
    it the stair that the Ancient holds."""
    m = Map("cindrael_5_sleeping_ancient", "The Sleeping Ancient",
            "The under-hive of the dead forge. Narrow ways, little to live on, and at the bottom of it the sanctum that a Chapter sealed three hundred years ago.",
            30, 20, seed=5005, fill="#")
    town = (4, 16)
    gallery = (12, 11)                          # the west door of the vestibule; its twin, the east door, is (17, 8)
    stair = (15, 10)                            # its twin cell (14, 9) stays empty
    sluice, tribe = (3, 9), (10, 17)            # their twins: (26, 10) and (19, 2)
    # The hall of the stronghold, and the cistern above it (mirrored: the other side's).
    m.room(1, 13, 8, 18, rubble=0.12)
    m.room(1, 1, 8, 5, rubble=0.18)
    # The vestibule of the Sanctum: eighteen cells, open only at its two doors.
    for r, c0, c1 in ((8, 13, 16), (9, 12, 16), (10, 13, 17), (11, 13, 16)):
        for c in range(c0, c1 + 1):
            m.put(c, r, ".")
    # The transit way from the hall to the west door of the vestibule.
    m.road((5, 16), (8, 14), (11, 13), (12, 12))
    # The cistern stair: north from the hall to the cistern, through the sluice gate.
    m.road((3, 13), (3, 12), sluice, (3, 6), (3, 5))
    # The low road: from the cistern east along the top of the map to the other side's hall
    # (mirrored: from this hall east along the bottom to the other side's cistern).
    m.road((8, 2), (21, 2))
    # A dead vault off the transit way, the sump under the cistern, and side chambers.
    m.cells([(10, 11), (10, 12), (9, 12)], ".")
    m.cells([(6, 7), (7, 7), (6, 8), (7, 8), (7, 9)], "~")
    m.cells([(14, 4), (15, 4), (14, 5)], ".")
    m.cells([(14, 3)], "=")
    m.add("town", town)
    m.add("sanctum_stair", stair, mirrored=False,
          guards=[["sentry_guns", 24], ["lascannon_turrets", 8], ["ancient_at_stair", 1]], loot={"req": 5000, "prom": 5, "relics": 2})
    m.add("gun_gallery", gallery, guards=[["sentry_guns", 30], ["lascannon_turrets", 6]], loot={"req": 3000, "relics": 1})
    m.add("sergeants_post", (13, 10), mirrored=False)
    m.add("hall_of_slabs", m.mirror(13, 10), mirrored=False)
    m.add("sluice_gate", sluice, guards=[["cultists", 80], ["chaos_marines", 18], ["havocs", 6]], loot={"req": 2500, "prom": 3})
    m.add("sump_tribe", tribe, guards=[["gretchin", 90], ["boyz", 40], ["nobz", 10]], loot={"req": 2500, "relics": 1})
    # The hall of the stronghold.
    m.add("manufactorum", (1, 18))
    # The Necrons: something older than the vault sleeps under the deep levels.
    m.add("necron_tomb", (7, 17), guards=[["canoptek_scarabs", 30], ["necron_warriors", 15], ["lychguard", 1]], loot={"req": 1500})
    boss_lair(m, "overlord_vault", (3, 1), "necron_overlord", [["necron_warriors", 30], ["lychguard", 10]], 60, "legendary", {"req": 5000, "prom": 5, "relics": 2})
    m.add("turned_den", (1, 13), guards=[["cultists", 60], ["chaos_marines", 11]], loot={"req": 1500, "prom": 2})
    m.add("cache", (8, 18), loot={"req": 2000})
    m.add("cache", (6, 13), loot={"prom": 3})
    m.add("cache", (10, 11), loot={"req": 1500})
    # The cistern.
    m.add("refinery", (6, 2))
    m.add("waystone", (1, 1))
    m.add("memorial", (8, 5))
    m.add("feral_camp", (2, 3), guards=[["gretchin", 90], ["boyz", 40], ["nobz", 12]], loot={"prom": 4, "relics": 2}, artifact="rare")
    m.add("cache", (5, 5), loot={"req": 2500})
    # The low road.
    m.add("cache", (14, 5), loot={"relics": 1})
    out = m.finish(report=["sanctum_stair", "gun_gallery", "sergeants_post", "hall_of_slabs", "sluice_gate", "sump_tribe", "overlord_vault"])
    # Nobody leaves a hall, or enters one, except through its gallery, its sluice gate and its tribe.
    gates = {tuple(o["pos"]) for o in m.objects if o["type"] in ("gun_gallery", "sluice_gate", "sump_tribe")}
    towns = [tuple(o["pos"]) for o in m.objects if o["type"] == "town"]
    for own in towns:
        seen, todo = {own}, [own]
        while todo:
            cur = todo.pop()
            for n in m.neighbors(*cur):
                if n not in seen and n not in gates and m.passable(n):
                    seen.add(n)
                    todo.append(n)
        assert tuple(stair) not in seen and not any(t in seen for t in towns if t != own), "%s: a hall leaks" % m.id
        assert not any(tuple(o["pos"]) in seen for o in m.objects if o["type"] in ("refinery", "sergeants_post", "hall_of_slabs")), "%s: a hall leaks" % m.id
    return out


def hex_distance(a, b):
    ax, ay, az = _cube(*a)
    bx, by, bz = _cube(*b)
    return max(abs(ax - bx), abs(ay - by), abs(az - bz))


def black_hour():
    """Chapter 6. The southern pole: an open plain of ash and broken blackstone, the first map
    on which nothing but distance and the storm stands between the two strongholds. The Null
    Spire stands in the middle, in a court of ten cells walled by a ring of standing stones,
    with a gap on each side that the wardens of the Ash Choir hold. Round the ring lie the
    remains of a wider one, and between the two stand the Standing Choir and the Long Trace.
    A causeway runs from each stronghold to its gap and on to the Spire."""
    m = Map("cindrael_6_black_hour", "The Black Hour",
            "The southern pole of Cindrael. Open ground, a storm that thickens by the week, and in the middle of it the Null Spire in its ring of stones.",
            36, 24, seed=6006, ruins=0.13, hills=0.05)
    town = (4, 19)
    centres = ((17, 11), (18, 12))
    spire = (18, 12)                            # its twin cell (17, 11) stays empty
    gap = (15, 11)                              # the west gap; its twin, the east gap, is (20, 12)
    choir = (17, 8)                             # the Standing Choir; the Long Trace is its twin, (18, 15)
    ring = lambda cell: min(hex_distance(cell, x) for x in centres)
    half = [(c, r) for r in range(m.h) for c in range(m.w) if r * m.w + c < (m.w * m.h) // 2]
    # The court and its wall: every cell next to one of the two middle cells is court, and
    # every cell next to the court is standing stone, except the two gaps.
    for cell in half:
        d = ring(cell)
        if d <= 1:
            m.put(cell[0], cell[1], ".")
        elif d == 2 and cell != gap:
            m.put(cell[0], cell[1], "#")
        elif d in (3, 4):
            m.put(cell[0], cell[1], "r" if m.rng.random() < 0.22 else ".")
    # The wider ring, five cells out: broken, so that it reads as a henge and stops nobody.
    for cell in half:
        if ring(cell) == 5 and (cell[0] * 2 + cell[1]) % 4 in (0, 1):
            m.put(cell[0], cell[1], "#")
    # Crags at the edges of the plain and rifts of burning sludge in the wilds.
    m.cells([(0, 10), (1, 10), (0, 11), (9, 0), (10, 0), (10, 1), (0, 23), (1, 23), (11, 22), (11, 23), (12, 23)], "#")
    m.cells([(6, 7), (7, 7), (7, 8), (12, 3), (13, 3), (13, 4), (9, 19), (10, 19)], "~")
    # The causeway: the ash has buried most of it. It shows only from the wider ring to
    # the gap, through it and across the court.
    m.road((10, 14), (11, 13), (14, 11), gap, (16, 11), (17, 11))
    # The survey track from the south edge to the Long Trace (mirrored: the pilgrims' path
    # from the north edge to the Standing Choir).
    m.road((20, 23), (19, 19), (18, 16))
    m.add("town", town)
    m.add("null_spire", spire, mirrored=False)
    m.add("ring_wardens", gap, guards=[["choir_pilgrims", 150], ["choir_wardens", 110], ["choir_cantors", 40]], loot={"req": 4000, "relics": 2})
    m.add("standing_choir", choir, mirrored=False)
    m.add("long_trace", m.mirror(*choir), mirrored=False)
    # The landing ground.
    m.add("manufactorum", (1, 21))
    m.add("refinery", (8, 21))
    m.add("feral_camp", (8, 18), guards=[["gretchin", 70], ["boyz", 26]], loot={"req": 2000})
    # The Plague: the Black Hour thins the veil, and a Greater Daemon comes through.
    m.add("zombie_pit", (1, 16), guards=[["plague_zombies", 40], ["plaguebearers", 13], ["beasts_of_nurgle", 1]], loot={"req": 2000, "prom": 2})
    boss_lair(m, "plague_rift", (5, 0), "great_unclean_one", [["plaguebearers", 60], ["beasts_of_nurgle", 15]], 120, "legendary", {"req": 5500, "prom": 5, "relics": 3})
    m.add("cache", (0, 20), loot={"req": 2000})
    m.add("cache", (6, 22), loot={"prom": 4})
    m.add("cache", (2, 13), loot={"relics": 1})
    m.add("memorial", (7, 14))
    # The wilds to the north of it (their twins: the wilds south of the other landing ground).
    m.add("reliquary", (2, 3))
    m.add("manufactorum", (8, 2))
    m.add("refinery", (1, 7))
    m.add("waystone", (11, 6))
    m.add("feral_camp", (5, 3), guards=[["gretchin", 110], ["boyz", 50], ["nobz", 14]], loot={"prom": 5, "relics": 2}, artifact="great")
    m.add("turned_den", (9, 8), guards=[["cultists", 100], ["chaos_marines", 22], ["havocs", 8], ["possessed", 5]], loot={"req": 3500, "prom": 3}, artifact="rare")
    m.add("cache", (0, 0), loot={"relics": 1})
    m.add("cache", (5, 9), loot={"req": 2500})
    m.add("cache", (14, 1), loot={"prom": 4})
    # Between the landing ground and the rings.
    m.add("refinery", (10, 16))
    m.add("feral_camp", (14, 18), guards=[["gretchin", 90], ["boyz", 40], ["nobz", 10]], loot={"req": 2500, "relics": 1})
    m.add("cache", (13, 21), loot={"req": 2500})
    m.add("cache", (12, 10), loot={"req": 2000})
    out = m.finish(report=["null_spire", "ring_wardens", "standing_choir", "long_trace", "plague_rift"])
    # Nobody reaches the Spire except through one of the two gaps.
    gaps = {tuple(o["pos"]) for o in m.objects if o["type"] == "ring_wardens"}
    towns = [tuple(o["pos"]) for o in m.objects if o["type"] == "town"]
    seen, todo = {towns[0]}, [towns[0]]
    while todo:
        cur = todo.pop()
        for n in m.neighbors(*cur):
            if n not in seen and n not in gaps and m.passable(n):
                seen.add(n)
                todo.append(n)
    assert tuple(spire) not in seen and towns[1] in seen, "%s: the ring leaks, or the plain is closed" % m.id
    assert all(tuple(o["pos"]) in seen for o in m.objects if o["type"] in ("standing_choir", "long_trace")), "%s: a named place is shut in" % m.id
    return out


def crusade_of_embers():
    """Chapter 7. The northern half of the world, from the valley of the Sanctorum at the
    top of the map to the northern works of the forge-hive at the bottom: hills and crags in
    the north, ruins and slag in the south. The pilgrim road runs down the middle of it, past
    the Kneeling Stone, through the Candle Mile and past the Pilgrim's Gate, from the
    Sanctorum to the Stair Head. Each stronghold stands on its first landing ground, behind a
    ridge with two passes. While the armies were at the pole the Turned and the Feral Orks
    came down on the empty north, and they hold all four."""
    m = Map("cindrael_7_crusade_of_embers", "Crusade of Embers",
            "The northern half of Cindrael, from the Sanctorum to the forge-hive. Both first landing grounds, the pilgrim road between them, and everything that the war left behind.",
            40, 26, seed=7007, ruins=0.09, hills=0.09)
    town = (5, 8)
    redoubt, stockade = (12, 5), (12, 20)       # the passes of the west ridge; their twins: (27, 20) and (27, 5)
    sanctorum_, stone, mile = (19, 2), (19, 7), (20, 13)   # the Stair Head and the Pilgrim's Gate are the twins of the first two
    band = (19, 10)                             # the north end of the Candle Mile; its twin, the south end, is (20, 15)
    # The ridge: column 12 from edge to edge, ragged, open only at its two passes.
    m.cells([(12, r) for r in range(m.h)], "#")
    m.cells([(11, 0), (11, 1), (13, 2), (11, 9), (11, 10), (13, 11), (13, 12), (11, 14), (11, 15), (13, 16), (13, 23), (11, 24), (11, 25)], "#")
    # The Candle Mile: six cells of road walled by crags, open only at its two ends.
    m.cells([(20, 10), (20, 11), (18, 11), (18, 12), (18, 13)], "#")
    # The crags behind the Sanctorum (mirrored: the hive wall behind the Stair Head).
    m.cells([(17, 0), (18, 0), (19, 0), (20, 0), (21, 0), (18, 1), (19, 1), (20, 1)], "#")
    # Crags at the edges of the map, seeps of burning promethium, and tarns in the wilds.
    m.cells([(0, 3), (0, 4), (1, 4), (7, 0), (8, 0), (0, 12), (0, 13), (1, 13), (7, 13), (8, 13), (8, 12), (0, 25), (1, 25), (6, 25), (7, 25)], "#")
    m.cells([(3, 15), (4, 15), (4, 16), (9, 20), (9, 21), (16, 13), (16, 14), (15, 14), (14, 3), (15, 4), (16, 24), (17, 24)], "~")
    # Roads: the pilgrim road down the middle of the map; from the stronghold through the
    # redoubt's pass to the Kneeling Stone; from the stronghold south through the wilds and
    # the stockade's pass to the Pilgrim's Gate.
    m.road(sanctorum_, band, (19, 11), (19, 12), mile)   # cell by cell through the Mile, so that the road breaks none of its walls
    m.road((6, 8), (9, 6), redoubt, (16, 6), stone)
    m.road((5, 9), (4, 13), (7, 17), stockade, (16, 19), m.mirror(*stone))
    m.add("town", town)
    # The named places of the road, each with the twin that it has on the other half.
    for a, b, pos in (("sanctorum", "stair_head", sanctorum_), ("kneeling_stone", "pilgrims_gate", stone),
                      ("field_of_staves", "iron_graves", (16, 3)), ("last_well", "muster_square", (23, 3)),
                      ("hymnal_wall", "lantern_stair", (15, 11))):
        m.add(a, pos, mirrored=False)
        m.add(b, m.mirror(*pos), mirrored=False)
    m.add("candle_mile", mile, mirrored=False)
    m.add("choir_band", band, guards=[["choir_pilgrims", 200], ["choir_wardens", 150], ["choir_cantors", 60]], loot={"req": 5000, "relics": 2})
    m.add("garrison_redoubt", redoubt, guards=[["cultists", 160], ["chaos_marines", 40], ["havocs", 14], ["possessed", 10]], loot={"req": 4000, "prom": 4})
    m.add("feral_stockade", stockade, guards=[["gretchin", 200], ["boyz", 90], ["nobz", 26]], loot={"req": 4000, "relics": 2})
    # The landing ground.
    m.add("manufactorum", (2, 10))
    m.add("refinery", (8, 11))
    # The Tyranids: the first of a swarm, drawn by the cults' call.
    m.add("spore_crater", (9, 9), guards=[["termagants", 50], ["tyranid_warriors", 20], ["carnifex", 1]], loot={"req": 2000})
    boss_lair(m, "capillary_towers", (0, 24), "hive_tyrant", [["tyranid_warriors", 70], ["carnifex", 20]], 250, "legendary", {"req": 6000, "prom": 6, "relics": 3})
    m.add("turned_den", (2, 5), guards=[["cultists", 80], ["chaos_marines", 15]], loot={"req": 2000, "prom": 2})
    m.add("cache", (0, 8), loot={"req": 2500})
    m.add("cache", (8, 4), loot={"prom": 4})
    m.add("memorial", (3, 12))
    # The hills north of it.
    m.add("reliquary", (3, 1))
    m.add("manufactorum", (9, 1))
    m.add("turned_den", (6, 2), guards=[["cultists", 120], ["chaos_marines", 26], ["havocs", 10], ["possessed", 6]], loot={"req": 4000, "prom": 3}, artifact="great")
    m.add("cache", (0, 0), loot={"relics": 1})
    # The wilds south of it, on the way to the stockade.
    m.add("refinery", (2, 17))
    m.add("manufactorum", (4, 22))
    m.add("waystone", (1, 21))
    m.add("feral_camp", (6, 20), guards=[["gretchin", 130], ["boyz", 60], ["nobz", 18]], loot={"prom": 5, "relics": 2}, artifact="legendary")
    m.add("cache", (9, 15), loot={"prom": 4})
    m.add("cache", (10, 24), loot={"req": 3000})
    m.add("cache", (0, 19), loot={"relics": 1})
    # The country of the road, west of it (their twins: east of it).
    m.add("refinery", (14, 8))
    m.add("turned_den", (15, 9), guards=[["cultists", 130], ["chaos_marines", 30], ["havocs", 12], ["possessed", 8]], loot={"req": 4000, "prom": 3})
    m.add("manufactorum", (14, 17))
    m.add("feral_camp", (15, 16), guards=[["gretchin", 150], ["boyz", 70], ["nobz", 22]], loot={"req": 3000, "relics": 2})
    m.add("memorial", (17, 15))
    m.add("cache", (14, 1), loot={"relics": 1})
    m.add("cache", (17, 20), loot={"req": 3000})
    m.add("cache", (14, 13), loot={"prom": 4})
    # A north and a south: hills and crags above the middle of the map, ruins and slag below it.
    north = lambda c, r: r * 2 + (c * 7 + r * 3) % 5 < m.h + 1
    for r in range(m.h):
        for c in range(m.w):
            t = m.grid[r][c]
            if t in "hr":
                m.paint([(c, r)], "h" if north(c, r) else "r")
            elif t in "#~" and c in (11, 12, 13, 26, 27, 28):
                m.paint([(c, r)], "#" if north(c, r) else "~")
    out = m.finish(report=["sanctorum", "stair_head", "kneeling_stone", "pilgrims_gate", "candle_mile", "choir_band", "garrison_redoubt", "feral_stockade", "capillary_towers"])
    # Nobody leaves a landing ground, or enters one, except through its two passes; and the
    # country of the road is one piece, with every named place in it.
    passes = {tuple(o["pos"]) for o in m.objects if o["type"] in ("garrison_redoubt", "feral_stockade")}
    towns = [tuple(o["pos"]) for o in m.objects if o["type"] == "town"]
    named = [tuple(o["pos"]) for o in m.objects if "income" not in o and o["type"] in (
        "sanctorum", "stair_head", "kneeling_stone", "pilgrims_gate", "field_of_staves", "iron_graves", "last_well", "muster_square", "hymnal_wall", "lantern_stair")]
    def reach(start, shut):
        seen, todo = {start}, [start]
        while todo:
            cur = todo.pop()
            for n in m.neighbors(*cur):
                if n not in seen and n not in shut and m.passable(n):
                    seen.add(n)
                    todo.append(n)
        return seen
    for own in towns:
        home = reach(own, passes)
        assert not any(t in home for t in towns if t != own) and not any(p in home for p in named), "%s: a landing ground leaks" % m.id
    road = reach(tuple(stone), passes)
    assert all(p in road for p in named) and not any(t in road for t in towns), "%s: the country of the road is not one piece" % m.id
    assert all(any(n in road for n in m.neighbors(*p)) for p in passes), "%s: a pass does not open on the road" % m.id
    # The Candle Mile is entered only past one of its two bands.
    bands = {tuple(o["pos"]) for o in m.objects if o["type"] == "choir_band"}
    assert tuple(mile) not in reach(tuple(stone), passes | bands), "%s: the Candle Mile leaks" % m.id
    return out


MAPS = {"cindrael_1_landfall": landfall, "cindrael_2_ash_choirs": ash_choirs, "cindrael_3_sanctorum": sanctorum,
        "cindrael_4_cinder_forges": cinder_forges, "cindrael_5_sleeping_ancient": sleeping_ancient,
        "cindrael_6_black_hour": black_hour, "cindrael_7_crusade_of_embers": crusade_of_embers}

if __name__ == "__main__":
    for map_id in (sys.argv[1:] or MAPS.keys()):
        MAPS[map_id]()
