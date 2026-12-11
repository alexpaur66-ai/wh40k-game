#!/usr/bin/env python3
"""Cuts Saša's sheets of pictures (SHEET-I-*, SHEET-E-*, SHEET-M-*) into one game file each.

A sheet paints several small pictures in a grid: power, relic, skill, boon, legend, battle-status
and power-point icons on black, round sub-faction emblems on black, and map decorations on light
grey. tools/art/sheet_cells.json says where each picture sits on its sheet and which file it
becomes. This tool writes, under assets/art/:

  icons/<kind>_<id>.webp          128 x 128, the icon cut out of the black, its glow kept soft:
                                  power_, relic_, skill_, boon_ and legend_ (the windows show them
                                  in place of their code-made badges), battle_ and points_
  emblems/<id>.webp               256 x 256, the round badge cut to its circle
  objects/decor_<id>.webp         256 x 256 cut-out standing on the bottom edge, like a map site,
                                  with its fires added to tools/art/anchors.json (none where the
                                  cell says "fires": false)

    python3 tools/art/import_sheets.py                       # every sheet in /mnt/project-files
    python3 tools/art/import_sheets.py SHEET-I-POWERS-1      # only these sheets
    python3 tools/art/import_sheets.py --src DIR --sheet /tmp/cells.jpg   # elsewhere; contact sheet

Then run `godot --headless --path . --import`, tools/art/import_settings.py and --import again.
Decorations need rembg like tools/art/import_painted.py; icons and emblems need only Pillow,
numpy and scipy.
"""
import json
import os
import sys

import numpy as np
from PIL import Image, ImageDraw
from scipy import ndimage

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import import_painted as painted  # noqa: E402

ROOT = painted.ROOT
TABLE = os.path.join(ROOT, "tools", "art", "sheet_cells.json")
OUT = painted.OUT
ICON = 128
EMBLEM = 256
PROP = 256


def save(img, rel):
    path = os.path.join(OUT, rel + ".webp")
    os.makedirs(os.path.dirname(path), exist_ok=True)
    img.save(path, "WEBP", quality=painted.Q_ALPHA, method=6, alpha_quality=100)
    return path


def square(img, size, margin):
    """Trims to the visible pixels and centres them in a size x size square."""
    bbox = img.split()[-1].point(lambda v: 255 if v > 8 else 0).getbbox()
    if bbox is None:
        return Image.new("RGBA", (size, size), (0, 0, 0, 0))
    img = img.crop(bbox)
    w, h = img.size
    inner = size * (1.0 - 2 * margin)
    s = min(inner / w, inner / h)
    img = img.resize((max(1, round(w * s)), max(1, round(h * s))), Image.LANCZOS)
    canvas = Image.new("RGBA", (size, size), (0, 0, 0, 0))
    canvas.paste(img, ((size - img.size[0]) // 2, (size - img.size[1]) // 2), img)
    return canvas


def cut_icon(cell):
    """An icon painted on black: the object itself is solid (its dark parts too: the holes of the
    bright shape are filled), its glow and sparks fade out with their brightness, and the black that
    shows through a half-clear pixel is taken back out of its colour."""
    rgb = np.asarray(cell.convert("RGB")).astype(np.float32)
    bg = np.median(np.concatenate([rgb[:4].reshape(-1, 3), rgb[-4:].reshape(-1, 3), rgb[:, :4].reshape(-1, 3), rgb[:, -4:].reshape(-1, 3)]), axis=0)
    lum = (np.abs(rgb - bg)).max(axis=2)
    soft = np.clip((lum - 10.0) / 70.0, 0.0, 1.0)
    solid = ndimage.binary_closing(lum > 38.0, iterations=3)
    solid = ndimage.binary_fill_holes(solid)
    solid = ndimage.binary_erosion(solid, iterations=2)
    lab, n = ndimage.label(solid)
    if n:
        # Keep the shapes of some size; stray sparks stay soft instead.
        sizes = ndimage.sum(solid, lab, range(1, n + 1))
        keep = np.isin(lab, [i + 1 for i, s in enumerate(sizes) if s > 400])
        solid = keep
    solid_f = ndimage.gaussian_filter(solid.astype(np.float32), 1.2)
    a = np.maximum(soft, solid_f)
    a[a < 0.02] = 0.0
    safe = np.maximum(a, 0.02)[..., None]
    fg = bg + (rgb - bg) / safe
    fg = np.where(a[..., None] > 0.98, rgb, fg)
    fg = np.clip(fg, 0, 255)
    return Image.fromarray(np.dstack([fg, a * 255.0]).astype(np.uint8), "RGBA")


def cut_emblem(cell):
    """A round badge on black, cut to its circle with a smooth rim."""
    rgb = np.asarray(cell.convert("RGB")).astype(np.float32)
    lum = rgb.max(axis=2)
    disc = ndimage.binary_fill_holes(ndimage.binary_closing(lum > 30.0, iterations=4))
    lab, n = ndimage.label(disc)
    if n == 0:
        return square(cell.convert("RGBA"), EMBLEM, 0.02)
    sizes = ndimage.sum(disc, lab, range(1, n + 1))
    disc = lab == (int(np.argmax(sizes)) + 1)
    ys, xs = np.nonzero(disc)
    cx = (xs.min() + xs.max() + 1) / 2.0
    cy = (ys.min() + ys.max() + 1) / 2.0
    r = ((xs.max() - xs.min() + 1) + (ys.max() - ys.min() + 1)) / 4.0
    box = (int(round(cx - r)), int(round(cy - r)), int(round(cx + r)), int(round(cy + r)))
    crop = cell.convert("RGB").crop(box).resize((EMBLEM, EMBLEM), Image.LANCZOS).convert("RGBA")
    big = EMBLEM * 4
    mask = Image.new("L", (big, big), 0)
    ImageDraw.Draw(mask).ellipse((3, 3, big - 4, big - 4), fill=255)
    crop.putalpha(mask.resize((EMBLEM, EMBLEM), Image.LANCZOS))
    return crop


def cut_prop(cell, out, anchors, fires=True):
    cut, _ = painted.cutout(cell)
    key = out.split("/", 1)[1]
    anchors["objects/" + key] = painted.flames(cut, PROP) if fires else []
    return painted.standing(cut, PROP)


def contact_sheet(made, path):
    tile = 140
    cols = 12
    rows = (len(made) + cols - 1) // cols
    s = Image.new("RGB", (cols * tile, rows * (tile + 14)), (40, 34, 28))
    d = ImageDraw.Draw(s)
    for i, p in enumerate(made):
        im = Image.open(p).convert("RGBA")
        im.thumbnail((tile - 8, tile - 8), Image.LANCZOS)
        x, y = (i % cols) * tile, (i // cols) * (tile + 14)
        # Half the tile light, so a dark rim or a grey halo shows.
        s.paste((150, 140, 120), (x, y + 14 + tile // 2, x + tile, y + 14 + tile))
        s.paste(im, (x + (tile - im.size[0]) // 2, y + 14 + (tile - im.size[1]) // 2), im)
        d.text((x + 2, y + 1), os.path.basename(p)[:22], fill=(240, 200, 120))
    s.save(path, quality=88)


def main():
    args = sys.argv[1:]
    src = painted.DEFAULT_SRC
    sheet_path = None
    if "--src" in args:
        i = args.index("--src")
        src = args[i + 1]
        del args[i:i + 2]
    if "--sheet" in args:
        i = args.index("--sheet")
        sheet_path = args[i + 1]
        del args[i:i + 2]
    table = json.load(open(TABLE))
    anchors = json.load(open(painted.ANCHORS)) if os.path.exists(painted.ANCHORS) else {}
    made = []
    missing = []
    for name, spec in table.items():
        if name.startswith("_") or (args and name not in args):
            continue
        p = painted.src_path(src, name)
        if p is None:
            missing.append(name)
            continue
        sheet = Image.open(p)
        sheet.load()
        for c in spec["cells"]:
            cell = sheet.crop(tuple(c["cell"]))
            if spec["kind"] == "icons":
                img = square(cut_icon(cell), ICON, 0.04)
            elif spec["kind"] == "emblems":
                img = cut_emblem(cell)
            else:
                img = cut_prop(cell, c["out"], anchors, c.get("fires", True))
            made.append(save(img, c["out"]))
        print("%-24s %2d pictures" % (name, len(spec["cells"])))
    if any(spec["kind"] == "props" for n, spec in table.items() if not n.startswith("_") and (not args or n in args)):
        with open(painted.ANCHORS, "w") as f:
            json.dump(dict(sorted(anchors.items())), f, indent=1)
        painted.write_anchors_gd(anchors)
    if missing:
        print("not found in %s: %s" % (src, ", ".join(missing)))
    print("%d files in assets/art" % len(made))
    if sheet_path and made:
        contact_sheet(made, sheet_path)


if __name__ == "__main__":
    main()
