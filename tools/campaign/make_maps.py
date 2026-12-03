#!/usr/bin/env python3
"""Generates the campaign maps in data/maps/cindrael_*.json.

Every map is point-symmetric for two players: each cell and object on one half is
mirrored by a 180 degree rotation onto the other half (odd-r offset hexes stay
consistent under that rotation when the map height is even). There is no central
cell, so a one-of-a-kind site sits on one of the two cells nearest the centre, on
the side of the player who moves second.

Run from the repo root:  python3 tools/campaign/make_maps.py [map id ...]
It prints each map, the travel cost from both strongholds to every named site, and
fails loudly if anything is unreachable or unfair.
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
    def __init__(self, map_id, name, description, w, h, seed, ruins=0.10, hills=0.08):
        assert h % 2 == 0, "height must be even for a fair mirror"
        self.id, self.name, self.description = map_id, name, description
        self.w, self.h = w, h
        self.rng = random.Random(seed)
        self.grid = [["." for _ in range(w)] for _ in range(h)]
        self.objects = []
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
        # The mirror must be exact for terrain, and for every object that has a twin.
        for r in range(self.h):
            for c in range(self.w):
                mc, mr = self.mirror(c, r)
                assert self.grid[r][c] == self.grid[mr][mc], "%s: terrain is not symmetric at %s" % (self.id, (c, r))
        d0 = self.travel(tuple(towns[0]["pos"]))
        d1 = self.travel(tuple(towns[1]["pos"]))
        for o in self.objects:
            pos = tuple(o["pos"])
            assert pos in d0 and pos in d1, "%s: %s cannot be reached" % (self.id, o)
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
        return out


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
    m.add("choir_band", choir_gate, guards=[["choir_pilgrims", 50], ["choir_wardens", 24]], loot={"req": 2000, "relics": 1})
    m.add("choir_band", (6, 11), guards=[["choir_pilgrims", 18], ["choir_wardens", 6]], loot={"req": 1000})
    m.add("feral_camp", (6, 4), guards=[["gretchin", 16], ["boyz", 4]], loot={"req": 800})
    m.add("turned_den", (1, 10), guards=[["cultists", 20], ["chaos_marines", 2]], loot={"req": 1000, "prom": 2})
    m.add("manufactorum", (6, 2))
    m.add("refinery", (1, 6))
    m.add("reliquary", (10, 1))
    m.add("memorial", (8, 8))
    m.add("cache", (1, 1), loot={"req": 1500})
    m.add("cache", (5, 8), loot={"prom": 3})
    m.add("cache", (14, 1), loot={"relics": 1})
    return m.finish(report=["pilgrims_gate", "candle_mile", "kneeling_stone", "choir_band"])


MAPS = {"cindrael_1_landfall": landfall}

if __name__ == "__main__":
    for map_id in (sys.argv[1:] or MAPS.keys()):
        MAPS[map_id]()
