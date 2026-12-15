#!/usr/bin/env python3
"""Cuts Saša's battle model pose sheets (BM-<id>.png, docs/art part 4b) into the game's figures (decision 0018).

A pose sheet shows one unit five times in a row on a plain light-grey ground: idle, move, attack, hit,
death, facing right, feet on one ground line. This takes the ground away (rembg with BiRefNet, as
tools/art/cut_figures.py does: isnet lost the whole death pose of the Boyz and the Seraphim; the sheets'
grey is too noisy for --plain), finds the five figures, scales them all by the same amount
so the idle pose is FIG_H pixels tall, and puts each on a canvas of the same size with its feet on the
bottom edge, centred, so the poses can swap without the figure jumping. It writes
assets/art/figures/<id>_<pose>.webp, which Art.figure(id) finds, and <id>_<pose>_mask.webp, the pose's
silhouette in white (Art.figure_masks): the battlefield's outline, its gold rim and the white flash of a blow; a unit with figures is drawn as a model
on the battlefield instead of as a card, and a hero's (BM-hero_<class>) walks the adventure map too.

    python3 tools/art/import_figures.py                       # every BM-*.png in /mnt/project-files
    python3 tools/art/import_figures.py --only intercessors,hero_captain
    python3 tools/art/import_figures.py --src DIR --out DIR   # elsewhere, to try sheets without touching the game
    python3 tools/art/import_figures.py --masks               # only the silhouettes, from the poses already made
Then run `python3 tools/art/grade_figures.py` (a faction's figures in the faction's colours, decision 0059)
and `godot --headless --path . --import`.
"""
import argparse
import glob
import json
import os
import sys

import numpy as np
from PIL import Image

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
DEFAULT_SRC = "/mnt/project-files"
OUT = os.path.join(ROOT, "assets", "art", "figures")
GRADE_RECORD = os.path.join(ROOT, "tools", "art", "figure_grade.json")   # which figures tools/art/grade_figures.py has graded
POSES = ["idle", "move", "attack", "hit", "death"]
FIG_H = 320          # idle height of a unit's figure in the file (the battlefield draws it about 100 px tall)
HERO_H = 360
ALPHA_MIN = 24       # alpha below this counts as background when finding figures


_session = None


def _rembg_session(model: str):
    """One model session for every sheet. BiRefNet runs with onnxruntime's memory arena off, or it
    runs out of memory after two sheets (see tools/art/cut_figures.py)."""
    global _session
    if _session is None:
        if model == "birefnet-general":
            import onnxruntime as ort
            from rembg.sessions.birefnet_general import BiRefNetSessionGeneral
            opts = ort.SessionOptions()
            opts.enable_cpu_mem_arena = False
            _session = BiRefNetSessionGeneral(model, opts)
        else:
            from rembg import new_session
            _session = new_session(model)
    return _session


def cut_out(img: Image.Image, plain: bool, model: str = "birefnet-general") -> Image.Image:
    """The sheet with its background made clear."""
    if plain:
        # a flat light-grey ground: anything close to the corner colour goes
        a = np.asarray(img.convert("RGB")).astype(np.int32)
        corners = np.array([a[0, 0], a[0, -1], a[-1, 0], a[-1, -1]]).mean(axis=0)
        dist = np.abs(a - corners).sum(axis=2)
        alpha = np.clip((dist - 18) * 8, 0, 255).astype(np.uint8)
        out = img.convert("RGBA")
        out.putalpha(Image.fromarray(alpha))
        return out
    from rembg import remove
    return remove(img.convert("RGB"), session=_rembg_session(model))


def split_poses(rgba: Image.Image) -> list:
    """Five boxes (x0, x1) along the sheet: split at the four widest empty gaps, else in equal fifths."""
    a = np.asarray(rgba)[:, :, 3] >= ALPHA_MIN
    cols = a.sum(axis=0) > max(2, a.shape[0] // 200)
    w = a.shape[1]
    gaps = []
    x = 0
    while x < w:
        if not cols[x]:
            s = x
            while x < w and not cols[x]:
                x += 1
            if s > 0 and x < w:
                gaps.append((x - s, s, x))
        else:
            x += 1
    gaps = sorted(sorted(gaps, reverse=True)[:4], key=lambda g: g[1])
    if len(gaps) == 4:
        cuts = [0] + [(g[1] + g[2]) // 2 for g in gaps] + [w]
    else:
        cuts = [round(i * w / 5) for i in range(6)]
    return [(cuts[i], cuts[i + 1]) for i in range(5)]


def bbox(rgba: Image.Image):
    a = np.asarray(rgba)[:, :, 3] >= ALPHA_MIN
    ys, xs = np.nonzero(a)
    if len(xs) == 0:
        return None
    return xs.min(), ys.min(), xs.max() + 1, ys.max() + 1


def save_mask(pose: Image.Image, path: str) -> None:
    """The pose's silhouette in white, on the same canvas, beside it (<id>_<pose>_mask.webp)."""
    alpha = pose.convert("RGBA").split()[-1]
    mask = Image.merge("RGBA", (Image.new("L", pose.size, 255),) * 3 + (alpha,))
    mask.save(path[:-len(".webp")] + "_mask.webp", "WEBP", quality=80, method=6)


def make(src: str, uid: str, out_dir: str, plain: bool, model: str = "birefnet-general") -> list:
    sheet = Image.open(src)
    rgba = cut_out(sheet, plain, model)
    figs = []
    for x0, x1 in split_poses(rgba):
        cell = rgba.crop((x0, 0, x1, rgba.height))
        b = bbox(cell)
        if b is None:
            raise SystemExit(f"{src}: a pose cell is empty")
        figs.append(cell.crop(b))
    target = HERO_H if uid.startswith("hero_") else FIG_H
    k = target / figs[0].height                      # one scale for all five, set by the idle pose
    figs = [f.resize((max(1, round(f.width * k)), max(1, round(f.height * k))), Image.LANCZOS) for f in figs]
    cw = max(f.width for f in figs) + 8
    ch = max(f.height for f in figs) + 4
    os.makedirs(out_dir, exist_ok=True)
    if os.path.abspath(out_dir) == os.path.abspath(OUT):
        ungrade(uid)   # before the first pose is overwritten: from here on the figure is as painted
    written = []
    for pose, f in zip(POSES, figs):
        canvas = Image.new("RGBA", (cw, ch), (0, 0, 0, 0))
        canvas.paste(f, ((cw - f.width) // 2, ch - f.height), f)
        path = os.path.join(out_dir, f"{uid}_{pose}.webp")
        canvas.save(path, "WEBP", quality=90, method=6)
        save_mask(canvas, path)
        written.append(path)
    return written


def ungrade(uid: str) -> None:
    """A figure about to be cut again is as painted: takes its id out of the faction grade's record
    (decision 0059), so that tools/art/grade_figures.py grades it. Called before its first pose is
    overwritten, so the record is right even when a later sheet of the same run fails."""
    if not os.path.exists(GRADE_RECORD):
        return
    with open(GRADE_RECORD, encoding="utf-8") as f:
        rec = json.load(f)
    if uid in rec.get("graded", []):
        rec["graded"] = sorted(set(rec["graded"]) - {uid})
        with open(GRADE_RECORD, "w", encoding="utf-8") as f:
            json.dump(rec, f, indent="\t")
            f.write("\n")


def main() -> int:
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("--src", default=DEFAULT_SRC, help="folder holding BM-<id>.png sheets")
    ap.add_argument("--out", default=OUT)
    ap.add_argument("--only", help="comma-separated ids (unit ids, or hero_<class>)")
    ap.add_argument("--plain", action="store_true", help="key out a flat ground by colour instead of using rembg")
    ap.add_argument("--masks", action="store_true", help="only write the silhouettes of the poses already in --out")
    ap.add_argument("--model", default="birefnet-general", help="rembg model (isnet-general-use is faster, but lost whole death poses of the first sheets)")
    a = ap.parse_args()
    only = set(a.only.split(",")) if a.only else None
    if a.masks:
        n = 0
        for path in sorted(glob.glob(os.path.join(a.out, "*.webp"))):
            name = os.path.basename(path)[:-len(".webp")]
            uid, _, pose = name.rpartition("_")
            if pose not in POSES or (only and uid not in only):
                continue
            save_mask(Image.open(path), path)
            n += 1
        print(f"wrote {n} silhouettes in", os.path.relpath(a.out, ROOT))
        return 0
    sheets = sorted(glob.glob(os.path.join(a.src, "BM-*.png")))
    done = 0
    fresh = []   # ids whose poses in the game are the painted ones again
    for src in sheets:
        uid = os.path.basename(src)[3:-4]
        if only and uid not in only:
            continue
        for p in make(src, uid, a.out, a.plain, a.model):
            print("wrote", os.path.relpath(p, ROOT))
        done += 1
        if os.path.abspath(a.out) == os.path.abspath(OUT):
            fresh.append(uid)
    if done == 0:
        print("no BM-*.png pose sheets found in", a.src)
    if fresh:
        print("these are as painted now; a faction's figures take its colours with: python3 tools/art/grade_figures.py --only " + ",".join(fresh))
    return 0


if __name__ == "__main__":
    sys.exit(main())
