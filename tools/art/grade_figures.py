#!/usr/bin/env python3
"""Grades the battle models into their faction's colours (decision 0059).

The pose sheets were painted in one warm brown light, so on the battlefield, where a figure is 25 to
90 pixels tall, the four factions' troops read as the same brown (the saturation-weighted hue of every
faction figure sat between 0 and 60 degrees). This shifts what each faction's armour or skin is made of
toward the faction's own colour and leaves the rest of the painting alone:

    Space Marines   dull armour and what blue there was -> the Chapter's blue; skin, gold, red cloth stay
    Orks            olive and khaki skin -> Ork green; rust, hazard yellow and iron stay
    Sororitas       dark bronze armour -> black; red cloth richer; skin, pale hair and bright gold stay
    Chaos           dull dark armour -> black with violet in it; skin, brass and bone stay; red glows hotter

Neutral monsters are left as painted. Every mask is soft (no hard edge between graded and kept), and
skin is kept by its hue, richness and lightness, not by where it is.

It works on the poses already in the game (assets/art/figures/<id>_<pose>.webp) and writes them back.
A figure is graded once: tools/art/figure_grade.json lists the ids done and the grade's version, and a
second run leaves them alone, wherever it writes. The list is about the game's own folder only: poses
read from another --src are graded whatever it says, and no record is kept of that folder. To grade again with other numbers, bring the painted poses back first
(python3 tools/art/import_figures.py --only <ids>, or git checkout <commit before> -- the files) and
take the id out of the list, or pass --force when the files are known to be the painted ones.
A sheet repainted in its faction's colours needs no grade: leave its id out with --only.

    python3 tools/art/grade_figures.py --check                 # each faction's colour as it is now, nothing written
    python3 tools/art/grade_figures.py --sheet /tmp/grade.jpg   # grade every faction figure in place, with a before/after sheet
    python3 tools/art/grade_figures.py --src /tmp/painted --out /tmp/try --sheet /tmp/try.jpg   # try other numbers on painted poses elsewhere (import_figures.py --only boyz --out /tmp/painted makes them)
Then run `godot --headless --path . --import`.
"""
import argparse
import glob
import json
import os
import sys

import numpy as np
from PIL import Image

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
FIGURES = os.path.join(ROOT, "assets", "art", "figures")
RECORD = os.path.join(ROOT, "tools", "art", "figure_grade.json")
POSES = ["idle", "move", "attack", "hit", "death"]
FACTIONS = ["sororitas", "space_marines", "orks", "chaos"]
VERSION = 1


# --- Colour --------------------------------------------------------------------------------------

def to_hsv(rgb: np.ndarray):
    r, g, b = rgb[..., 0], rgb[..., 1], rgb[..., 2]
    mx = rgb.max(-1)
    mn = rgb.min(-1)
    d = mx - mn
    h = np.zeros_like(mx)
    m = d > 1e-6
    rm = m & (mx == r)
    gm = m & (mx == g) & ~rm
    bm = m & ~rm & ~gm
    h[rm] = ((g - b)[rm] / d[rm]) % 6
    h[gm] = (b - r)[gm] / d[gm] + 2
    h[bm] = (r - g)[bm] / d[bm] + 4
    s = np.where(mx > 1e-6, d / np.maximum(mx, 1e-6), 0)
    return h / 6.0, s, mx


def to_rgb(h: np.ndarray, s: np.ndarray, v: np.ndarray) -> np.ndarray:
    h = np.mod(h, 1.0).astype(np.float32)
    s = np.clip(s, 0, 1).astype(np.float32)
    v = np.clip(v, 0, 1).astype(np.float32)
    i = np.floor(h * 6).astype(int) % 6
    f = h * 6 - np.floor(h * 6)
    p = v * (1 - s)
    q = v * (1 - f * s)
    t = v * (1 - (1 - f) * s)
    out = np.zeros(h.shape + (3,), dtype=np.float32)
    for k, (a, b, c) in enumerate([(v, t, p), (q, v, p), (p, v, t), (p, q, v), (t, p, v), (v, p, q)]):
        m = i == k
        out[m, 0] = a[m]
        out[m, 1] = b[m]
        out[m, 2] = c[m]
    return out


def soft(x, lo: float, hi: float):
    """0 below lo, 1 above hi, smooth between."""
    t = np.clip((x - lo) / max(hi - lo, 1e-6), 0, 1)
    return t * t * (3 - 2 * t)


def band(deg, a: float, b: float, w: float = 8.0):
    """1 inside the hue band a..b (degrees), fading over w degrees outside it."""
    return soft(deg, a - w, a) * (1 - soft(deg, b, b + w))


def grade(im: Image.Image, faction: str) -> Image.Image:
    """`im` (RGBA) in its faction's colours. Alpha is untouched."""
    a = np.asarray(im.convert("RGBA")).astype(np.float32) / 255.0
    h, s, v = to_hsv(a[..., :3])
    deg = h * 360.0
    warm = band(deg, 8, 48)                                         # skin, leather, brass, gold
    skin = warm * soft(s, 0.24, 0.34) * soft(v, 0.30, 0.42)
    if faction == "space_marines":
        # Armour: everything dull, and what blue there is, becomes the Chapter's blue.
        k = np.maximum(1 - soft(s, 0.24, 0.34), band(deg, 180, 280)) * soft(v, 0.06, 0.14) * (1 - soft(v, 0.78, 0.9))
        h2 = np.full_like(h, 218 / 360.0)
        s2 = np.clip(0.50 + 0.38 * (1 - v), 0, 0.88)
        v2 = v * 1.10
    elif faction == "orks":
        # Skin: the olive and khaki of the paintings turns the green of an Ork.
        k = band(deg, 40, 112, 6.0) * soft(s, 0.10, 0.18) * (1 - soft(s, 0.66, 0.78)) * (1 - soft(v, 0.74, 0.86))
        h2 = (deg + 36.0) / 360.0
        s2 = s * 1.45 + 0.05
        v2 = v * 1.08
    elif faction == "sororitas":
        # Armour: what is dark, or dull and not bright, goes to black. Skin is warmer, richer and lighter.
        red = np.maximum(band(deg, 0, 14, 4.0), band(deg, 346, 360, 4.0)) * soft(s, 0.3, 0.4)
        face = band(deg, 12, 27, 4.0) * soft(s, 0.38, 0.5) * soft(v, 0.30, 0.42)
        k = np.maximum(1 - soft(v, 0.26, 0.42), (1 - soft(s, 0.30, 0.44)) * (1 - soft(v, 0.48, 0.62)))
        k = k * (1 - red) * (1 - 0.9 * face)
        h2, s2, v2 = h, s * 0.30, v * 0.66
        s = s + (np.clip(s * 1.25, 0, 1) - s) * red
        v = v + (np.clip(v * 1.15, 0, 1) - v) * red
        pale = (1 - soft(s, 0.2, 0.28)) * soft(v, 0.58, 0.66)
        v = v + (np.clip(v * 1.10, 0, 1) - v) * pale
    elif faction == "chaos":
        # Armour: dull and dark goes to a black with violet in it; red glows hotter.
        k = (1 - soft(s, 0.38, 0.5)) * (1 - soft(v, 0.54, 0.66)) * (1 - skin)
        h2 = np.full_like(h, 268 / 360.0)
        s2 = s * 0.6 + 0.16
        v2 = v * 0.72
        glow = np.maximum(band(deg, 0, 25), band(deg, 335, 360)) * soft(s, 0.36, 0.46)
        v = v + (np.clip(v * 1.25, 0, 1) - v) * glow
    else:
        return im
    kept = to_rgb(h, s, v)
    new = to_rgb(h2, s2, v2)
    out = kept + (new - kept) * k[..., None]
    res = np.dstack([out, a[..., 3:4]])
    return Image.fromarray((np.clip(res, 0, 1) * 255 + 0.5).astype(np.uint8), "RGBA")


# --- Which figure is whose --------------------------------------------------------------------------

def factions_of_figures() -> dict:
    """{figure id: faction} for every unit and hero class of the four factions."""
    with open(os.path.join(ROOT, "data", "units.json"), encoding="utf-8") as f:
        units = json.load(f)
    units = units.get("units", units)
    with open(os.path.join(ROOT, "data", "heroes.json"), encoding="utf-8") as f:
        heroes = json.load(f)
    classes = heroes.get("classes", heroes)
    out = {}
    for uid, u in units.items():
        if isinstance(u, dict) and u.get("faction") in FACTIONS:
            out[uid] = u["faction"]
    for cid, c in classes.items():
        if isinstance(c, dict) and c.get("faction") in FACTIONS:
            out["hero_" + cid] = c["faction"]
    return out


def read_record() -> dict:
    if os.path.exists(RECORD):
        with open(RECORD, encoding="utf-8") as f:
            return json.load(f)
    return {"version": VERSION, "graded": []}


def write_record(rec: dict) -> None:
    rec["graded"] = sorted(set(rec["graded"]))
    with open(RECORD, "w", encoding="utf-8") as f:
        json.dump(rec, f, indent="\t")
        f.write("\n")


# --- Numbers ----------------------------------------------------------------------------------------

def figure_colour(im: Image.Image) -> np.ndarray:
    """Mean colour of a figure's solid pixels (linear mean of sRGB values, 0..1)."""
    a = np.asarray(im.convert("RGBA")).astype(np.float32) / 255.0
    m = a[..., 3] > 0.5
    return a[..., :3][m].mean(0) if m.any() else np.zeros(3, np.float32)


def chroma(c: np.ndarray) -> np.ndarray:
    """A colour's direction with its lightness taken out: what is left when grey is removed."""
    return c - c.mean()


def report(colours: dict, title: str) -> float:
    """Prints each faction's mean colour and the smallest distance between two factions' chroma."""
    print(title)
    means = {}
    for f in FACTIONS:
        if colours.get(f):
            means[f] = np.mean(colours[f], axis=0)
            r, g, b = (means[f] * 255).round().astype(int)
            print("  %-14s rgb %3d %3d %3d   chroma %+.3f %+.3f %+.3f   (%d figures)" % ((f, r, g, b) + tuple(chroma(means[f])) + (len(colours[f]),)))
    least = 9.0
    names = list(means)
    for i in range(len(names)):
        for j in range(i + 1, len(names)):
            d = float(np.linalg.norm(chroma(means[names[i]]) - chroma(means[names[j]])))
            least = min(least, d)
            print("  %-14s - %-14s %.3f" % (names[i], names[j], d))
    if len(names) > 1:
        print("  least distance between two factions: %.3f" % least)
    return least


def contact_sheet(pairs: list, path: str) -> None:
    """pairs: [(id, faction, before, after)] of idle poses; one column a figure, painted above graded."""
    cw, ch = 150, 190
    per_row = 10
    rows = (len(pairs) + per_row - 1) // per_row
    sheet = Image.new("RGB", (cw * per_row, ch * 2 * rows), (46, 44, 46))
    for n, (_uid, _fac, before, after) in enumerate(pairs):
        col, row = n % per_row, n // per_row
        for r, pic in enumerate([before, after]):
            k = min((cw - 6) / pic.width, (ch - 6) / pic.height)
            t = pic.resize((max(1, int(pic.width * k)), max(1, int(pic.height * k))), Image.LANCZOS)
            sheet.paste(t, (col * cw + (cw - t.width) // 2, (row * 2 + r) * ch + ch - t.height - 3), t)
    sheet.save(path, quality=88)
    print("sheet: %s" % path)


# --- Main -------------------------------------------------------------------------------------------

def main() -> int:
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("--src", default=FIGURES, help="folder holding <id>_<pose>.webp")
    ap.add_argument("--out", default=None, help="where to write (default: back into --src)")
    ap.add_argument("--only", help="comma-separated figure ids (unit ids, or hero_<class>)")
    ap.add_argument("--check", action="store_true", help="print each faction's colour as it is and write nothing")
    ap.add_argument("--sheet", help="write a before/after contact sheet of the idle poses here")
    ap.add_argument("--force", action="store_true", help="grade ids the record says are graded already")
    args = ap.parse_args()

    whose = factions_of_figures()
    only = set(args.only.split(",")) if args.only else None
    ids = sorted(i for i in whose if (only is None or i in only) and os.path.exists(os.path.join(args.src, i + "_idle.webp")))
    if only:
        for i in sorted(only - set(ids)):
            print("skipped %s: not a faction figure in %s" % (i, args.src))
    in_place = args.out is None or os.path.abspath(args.out) == os.path.abspath(args.src)
    out_dir = args.src if in_place else args.out
    # The record speaks of the game's own figures and of nothing else: poses read from another
    # folder are not skipped because of it, and only a grade written back into the game is put in it.
    from_game = os.path.abspath(args.src) == os.path.abspath(FIGURES)
    recorded = in_place and from_game
    rec = read_record() if from_game else {"version": VERSION, "graded": []}
    if in_place and not from_game and not args.check:
        print("%s is not the game's figures: no record is kept of it, so grade it in place once only" % args.src)

    before_cols = {f: [] for f in FACTIONS}
    after_cols = {f: [] for f in FACTIONS}
    pairs = []
    done = 0
    for uid in ids:
        fac = whose[uid]
        idle = Image.open(os.path.join(args.src, uid + "_idle.webp")).convert("RGBA")
        already = from_game and uid in rec["graded"] and not args.force
        before_cols[fac].append(figure_colour(idle))
        if args.check or already:
            after_cols[fac].append(figure_colour(idle))
            if already and not args.check:
                print("left %s: graded already (figure_grade.json)" % uid)
            continue
        graded_idle = grade(idle, fac)
        after_cols[fac].append(figure_colour(graded_idle))
        pairs.append((uid, fac, idle, graded_idle))
        os.makedirs(out_dir, exist_ok=True)
        for pose in POSES:
            src = os.path.join(args.src, "%s_%s.webp" % (uid, pose))
            if not os.path.exists(src):
                continue
            pic = graded_idle if pose == "idle" else grade(Image.open(src).convert("RGBA"), fac)
            pic.save(os.path.join(out_dir, "%s_%s.webp" % (uid, pose)), "WEBP", quality=90, method=6)   # as import_figures.py saves them
        if recorded:
            rec["graded"].append(uid)
            rec["version"] = VERSION
            write_record(rec)   # after each figure: a run that is cut short must not grade the same one twice
        done += 1
        print("graded %s (%s)" % (uid, fac))

    if args.check:
        report(before_cols, "As the figures are now:")
        return 0
    report(before_cols, "Before:")
    report(after_cols, "After:")
    if args.sheet and pairs:
        contact_sheet(pairs, args.sheet)
    print("%d figures graded into %s" % (done, out_dir))
    return 0


if __name__ == "__main__":
    sys.exit(main())
