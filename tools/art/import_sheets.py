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

and the small-size set of decision 0055 (tools/art/sheet_cells_small.json, V12 art prompt):

  units/<id>_token.webp           256 x 320 card, kind "cards": a unit painted again to be read at 56 px,
  heroes/<id>_token.webp          full-bleed on a flat field; found by the card's own edges on the sheet
                                  (a cell may say "also": [...] for a second file, the Ancient's token
                                  is the one at the stair too). The game's Art.small() picks it for cards
                                  under 120 px wide; the old painting stays for big pages.
  icons/<kind>_<id>_bold.webp     128 x 128, an icon's bold twin (kind "icons" as above), picked by
                                  UIKit.badge() for slots under 64 px.
  icons/power_<id>.webp           128 x 128, a new power's own icon from a batch's cell table (id
                                  I-POWER-<id>), cut like the icons above.

    python3 tools/art/import_sheets.py                       # every sheet in /mnt/project-files
    python3 tools/art/import_sheets.py SHEET-I-POWERS-1      # only these sheets
    python3 tools/art/import_sheets.py --src DIR --sheet /tmp/cells.jpg   # elsewhere; contact sheet
    python3 tools/art/import_sheets.py --csv COE-sheet-cells-07.csv       # a V12 batch's cell table:
                                  adds its sheets to sheet_cells_small.json, then cuts them; every
                                  card is measured as the art prompt asks (red-orange share, calm of
                                  the field, figure against field, the closest pair of a sheet)

Then run `godot --headless --path . --import`, tools/art/import_settings.py and --import again.
Decorations need rembg like tools/art/import_painted.py; icons, cards and emblems need only Pillow,
numpy and scipy.
"""
import csv
import json
import os
import re
import sys

import numpy as np
from PIL import Image, ImageDraw
from scipy import ndimage

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import import_painted as painted  # noqa: E402

ROOT = painted.ROOT
TABLE = os.path.join(ROOT, "tools", "art", "sheet_cells.json")
SMALL_TABLE = os.path.join(ROOT, "tools", "art", "sheet_cells_small.json")
OUT = painted.OUT
ICON = 128
EMBLEM = 256
PROP = 256
CARD = (256, 320)


def save(img, rel):
    path = os.path.join(OUT, rel + ".webp")
    os.makedirs(os.path.dirname(path), exist_ok=True)
    if img.mode == "RGB":
        img.save(path, "WEBP", quality=painted.Q_OPAQUE, method=6)
    else:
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


def find_card(cell):
    """Where the painted card stands in its grid cell: (left, top, right, bottom) in the cell's pixels,
    or None. A card is a full-bleed rectangle on near-black gutters, so it is everything that differs
    from the colour of the cell's four corners by more than a little (the biggest piece of it)."""
    rgb = np.asarray(cell.convert("RGB")).astype(np.float32)
    h, w, _ = rgb.shape
    k = max(4, min(h, w) // 40)
    corners = np.concatenate([rgb[:k, :k].reshape(-1, 3), rgb[:k, -k:].reshape(-1, 3),
                              rgb[-k:, :k].reshape(-1, 3), rgb[-k:, -k:].reshape(-1, 3)])
    gutter = np.median(corners, axis=0)
    mask = ndimage.binary_opening(np.abs(rgb - gutter).max(axis=2) > 20.0, iterations=2)
    lab, n = ndimage.label(mask)
    if n == 0:
        return None
    sizes = ndimage.sum(mask, lab, range(1, n + 1))
    ys, xs = np.nonzero(lab == int(np.argmax(sizes)) + 1)
    return int(xs.min()), int(ys.min()), int(xs.max()) + 1, int(ys.max()) + 1


def cut_card(cell, art=None, name=""):
    """A card painted full-bleed on a flat field, cut out of its grid cell and made 256 x 320. The
    card's own edges decide; when they do not make a 4:5 rectangle, `art` (the sheet's table says
    where the card is, in the cell's pixels) does, with a warning. It is trimmed to exactly 4:5 and
    a pixel or two of the edge, where the gutter may still show, is cut off."""
    box = find_card(cell)
    if box is not None:
        w, h = box[2] - box[0], box[3] - box[1]
        if w < 120 or abs(w / float(h) - 0.8) > 0.08:
            print("  ! %s: the card's edges make a %dx%d box, not 4:5%s" % (name, w, h, "; using the table's box" if art else ""))
            box = None
    if box is None:
        if not art:
            raise SystemExit("%s: no card found in its cell and no box in the table" % name)
        box = tuple(int(v) for v in art)
    card = painted.fit_aspect(cell.convert("RGB").crop(box), 0.8)
    cut = max(1, int(round(min(card.size) * 0.006)))
    card = card.crop((cut, cut, card.size[0] - cut, card.size[1] - cut))
    return card.resize(CARD, Image.LANCZOS)


def card_report(img):
    """What the V12 art prompt's card_check measures, on the finished card shrunk to 56 x 70 (what the
    town shows): (warm, calm, apart). warm: the share of vivid red-orange; calm: how much the field
    along the top and sides varies; apart: how far the figure's lightness lies from the field's."""
    a = np.asarray(img.convert("RGB").resize((56, 70), Image.LANCZOS)).astype(np.float64) / 255.0
    r, g, b = a[..., 0], a[..., 1], a[..., 2]
    mx, mn = a.max(2), a.min(2)
    d = mx - mn
    hue = np.where(mx == r, ((g - b) / (d + 1e-9)) % 6, np.where(mx == g, (b - r) / (d + 1e-9) + 2, (r - g) / (d + 1e-9) + 4)) * 60
    warm = float((((hue < 40) | (hue > 340)) & (d / (mx + 1e-9) > 0.45) & (mx > 0.35)).mean())
    lum = 0.2126 * r + 0.7152 * g + 0.0722 * b
    field = np.concatenate([lum[:8].ravel(), lum[8:52, :6].ravel(), lum[8:52, -6:].ravel()])
    return warm, float(field.std()), float(np.median(np.abs(lum[14:56, 11:45] - field.mean())))


def report_cards(cards):
    """Prints the numbers of each card of a sheet, `cards` = [(name, image)], and the two most alike
    when shrunk to 8 x 10. The art prompt's targets: warm 0.12 or less (0.20 for Orks), calm 0.06 or
    less, apart 0.15 or more, any two cards 0.10 or more apart. A "!" marks a number outside them."""
    small = []
    for name, img in cards:
        warm, calm, apart = card_report(img)
        flags = ("W" if warm > 0.20 else "w" if warm > 0.12 else "") + ("C" if calm > 0.06 else "") + ("A" if apart < 0.15 else "")
        print("    %-34s warm %.2f  calm %.3f  apart %.2f %s" % (name, warm, calm, apart, ("! " + flags) if flags else ""))
        small.append(np.asarray(img.convert("RGB").resize((8, 10), Image.BOX)).astype(np.float64) / 255.0)
    worst = None
    for i in range(len(small)):
        for j in range(i + 1, len(small)):
            dist = float(np.abs(small[i] - small[j]).mean())
            if worst is None or dist < worst[0]:
                worst = (dist, cards[i][0], cards[j][0])
    if worst:
        print("    closest pair at 8 x 10: %.3f (%s, %s)%s" % (worst[0], worst[1], worst[2], "  !" if worst[0] < 0.10 else ""))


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


# --- the small-size set (decision 0055): a batch's COE-sheet-cells-NN.csv becomes table entries --------

SMALL_COMMENT = ("The sheets of the small-size set (decision 0055, the V12 art prompt). Kind cards: nine unit cards or hero "
                 "portraits a sheet, painted full-bleed on a flat faction field, each becoming units/<id>_token or "
                 "heroes/<id>_token, 256 x 320. Kind icons: the bold twins of older icons, icons/<kind>_<id>_bold, 128 x 128. "
                 "Written by tools/art/import_sheets.py --csv from the batch's COE-sheet-cells-NN.csv. cell = [left, top, "
                 "right, bottom) in sheet pixels; art = the card or icon inside it as the batch measured it (for a card only a "
                 "fallback: the card's own edges decide); also = more files made from the same picture.")
KINDS = {"UT": "cards", "HT": "cards", "IT": "icons", "I-POWER": "icons"}
OUTS = {"UT": "units/%s_token", "HT": "heroes/%s_token", "IT": "icons/%s_bold", "I-POWER": "icons/power_%s"}
# The Ancient at the stair is the same war machine as the Ancient: one token for both.
ALSO = {"UT-ancient": ["units/ancient_at_stair_token"]}
CSV_COLUMNS = ["sheet", "id", "cell_left", "cell_top", "cell_right_exclusive", "cell_bottom_exclusive",
               "approx_art_left", "approx_art_top", "approx_art_right_exclusive", "approx_art_bottom_exclusive"]


def load_table():
    """The big table of batches 15-34 and the small-size set's."""
    with open(TABLE, encoding="utf-8") as f:
        table = json.load(f)
    if os.path.exists(SMALL_TABLE):
        with open(SMALL_TABLE, encoding="utf-8") as f:
            table.update({k: v for k, v in json.load(f).items() if not k.startswith("_")})
    return table


def known_powers():
    with open(os.path.join(ROOT, "data", "powers.json"), encoding="utf-8") as f:
        return set(json.load(f)["powers"])


def table_from_csv(path):
    """{sheet: {"kind", "cells"}} from the rows of a batch's COE-sheet-cells-NN.csv. An id is UT-<unit>,
    HT-<hero portrait>, IT-<icon> or I-POWER-<power>, which becomes units/<id>_token, heroes/<id>_token,
    icons/<id>_bold or icons/power_<id> (a power's own icon, for powers that have none yet)."""
    with open(path, newline="", encoding="utf-8-sig") as f:
        rows = list(csv.DictReader(f))
    if not rows:
        raise SystemExit("%s has no rows" % path)
    lacking = [c for c in CSV_COLUMNS if c not in rows[0]]
    if lacking:
        raise SystemExit("%s lacks the columns %s" % (path, ", ".join(lacking)))
    table = {}
    for r in rows:
        sheet = os.path.splitext(r["sheet"].strip())[0]
        m = re.match(r"^(UT|HT|IT|I-POWER)-([A-Za-z0-9_]+)$", r["id"].strip())
        if not m:
            raise SystemExit("%s: the id %r is not UT-<unit>, HT-<hero>, IT-<icon> or I-POWER-<power>" % (sheet, r["id"]))
        prefix, gid = m.groups()
        out = OUTS[prefix] % gid
        if prefix == "I-POWER" and gid not in known_powers():
            print("  ! %s: no power %r in data/powers.json; the icon would show nowhere" % (r["id"], gid))
        target = r.get("target", "").strip().replace("\\", "/")
        if target and os.path.splitext(target)[0].replace("assets/art/", "") != out:
            print("  ! %s: the table's target %s is not %s; using %s" % (r["id"], target, out, out))
        spec = table.setdefault(sheet, {"kind": KINDS[prefix], "cells": []})
        if spec["kind"] != KINDS[prefix]:
            raise SystemExit("%s mixes cards and icons" % sheet)
        cell = {"id": r["id"].strip(), "out": out,
                "cell": [int(r[k]) for k in ("cell_left", "cell_top", "cell_right_exclusive", "cell_bottom_exclusive")],
                "art": [int(r[k]) for k in ("approx_art_left", "approx_art_top", "approx_art_right_exclusive", "approx_art_bottom_exclusive")],
                "motif": r.get("motif", "").strip()}
        if r["id"].strip() in ALSO:
            cell["also"] = ALSO[r["id"].strip()]
        spec["cells"].append(cell)
    return table


def write_small_table(table):
    """Writes sheet_cells_small.json in the style of sheet_cells.json: one picture a line."""
    names = [n for n in table if not n.startswith("_")]
    lines = ["{", ' "_comment": %s%s' % (json.dumps(SMALL_COMMENT, ensure_ascii=False), "," if names else "")]
    for i, name in enumerate(names):
        cells = table[name]["cells"]
        lines.append(' %s: {"kind": %s, "cells": [' % (json.dumps(name), json.dumps(table[name]["kind"])))
        for j, c in enumerate(cells):
            lines.append("  " + json.dumps(c, ensure_ascii=False) + ("," if j + 1 < len(cells) else ""))
        lines.append(" ]}" + ("," if i + 1 < len(names) else ""))
    lines.append("}")
    with open(SMALL_TABLE, "w", encoding="utf-8") as f:
        f.write("\n".join(lines) + "\n")


def lacks_painting(out):
    """A warning when the token or twin `out` has no picture of the game to be the token or twin of: the game
    finds a token through the painting's file name (Art.token_of), so it would never be shown."""
    if out.endswith("_token"):
        painting = out[:-len("_token")]
    elif out.endswith("_bold"):
        painting = out[:-len("_bold")]
    else:
        return ""
    if os.path.exists(os.path.join(OUT, painting + ".webp")):
        return ""
    return "! assets/art/%s.webp does not exist: nothing would show %s" % (painting, out)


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
    if "--csv" in args:
        i = args.index("--csv")
        added = table_from_csv(args[i + 1])
        del args[i:i + 2]
        small = {}
        if os.path.exists(SMALL_TABLE):
            with open(SMALL_TABLE, encoding="utf-8") as f:
                small = json.load(f)
        small.update(added)
        write_small_table(small)
        print("%d sheets, %d pictures written to %s" % (len(added), sum(len(s["cells"]) for s in added.values()), os.path.relpath(SMALL_TABLE, ROOT)))
        if not args:
            args = list(added)
    table = load_table()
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
        cards = []
        for c in spec["cells"]:
            box = tuple(c["cell"])
            cell = sheet.crop(box)
            if spec["kind"] == "icons":
                img = square(cut_icon(cell), ICON, 0.04)
            elif spec["kind"] == "emblems":
                img = cut_emblem(cell)
            elif spec["kind"] == "cards":
                art = c.get("art")
                img = cut_card(cell, [art[0] - box[0], art[1] - box[1], art[2] - box[0], art[3] - box[1]] if art else None, c["id"])
                cards.append((c["id"], img))
            else:
                img = cut_prop(cell, c["out"], anchors, c.get("fires", True))
            for rel in [c["out"]] + list(c.get("also", [])):
                made.append(save(img, rel))
                warning = lacks_painting(rel)
                if warning:
                    print("  " + warning)
        print("%-24s %2d pictures" % (name, len(spec["cells"])))
        if cards:
            report_cards(cards)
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
