#!/usr/bin/env python3
"""Fits Saša's painted art to the files the game loads.

The paintings come in named by asset id (H-canoness-01.png, U-boyz.png, O-MANU.png,
ST-orks.png, T-ASH_01.png, S-TITLE.png ...; the names are in docs/art/all-art-asset-list.md
on PR #16). tools/art/painted.json says which painting feeds which game file and how
to fit it. This tool writes assets/art/<kind>/<id>.webp, which Art.tex() prefers over
the code-made picture in assets/gen/.

    python3 tools/art/import_painted.py                      # everything in painted.json
    python3 tools/art/import_painted.py heroes units         # only these kinds
    python3 tools/art/import_painted.py units/boyz           # only these entries
    python3 tools/art/import_painted.py --src DIR            # paintings elsewhere
    python3 tools/art/import_painted.py --sheet DIR          # contact sheets to check crops

Then run `godot --headless --path . --import` and tools/art/import_settings.py once more,
which keeps the paintings small in the build (lossy WebP inside the game's textures).

What it makes:
  heroes/<id>.webp            512 x 640 portrait (the whole painting)
  heroes/<id>_medallion.webp  192 x 192 round face for map tokens (face = [x, y, r])
  units/<id>.webp             256 x 320 card, cropped around the subject (crop = [x, y, zoom])
  units/<id>_full.webp        512 x 640, the whole painting, for large views
  objects/<id>.webp           256 x 256 cut-out, grey background removed, standing on the bottom
  strongholds/<f>_token.webp  320 x 320 cut-out for the map
  strongholds/<f>.webp        768 x 768 cut-out for the stronghold screen
  buildings/<f>_<id>.webp     up to 512 px cut-out, trimmed, standing on its plot in the town
                              screen (decision 0019); the walls ("card": true) stay a 3:2 picture
  terrain/<name>_0N.webp      512 x 512 tiles, three turns of one painting ("single": true makes
                              one terrain/<name>.webp, for the map's shroud)
  screens/<id>.webp           the painting at its own size (about 1672 x 941): title, battle
                              backdrops, windows, chapter cards, sub-faction paintings
  battle/<id>.webp            512 x 512 cut-out of a battlefield obstacle, standing on the bottom
and where flames burn on the cut-outs, for the map's flicker and embers: kept in
tools/art/anchors.json and written for the game as scripts/ui/art_anchors.gd.

Cut-outs need rembg with the isnet-general-use model (pip install "rembg[cpu]"; the model
downloads itself on first use, about 180 MB). Everything else needs only Pillow and numpy.
"""
import json
import os
import sys

import numpy as np
from PIL import Image, ImageDraw, ImageFilter

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
TABLE = os.path.join(ROOT, "tools", "art", "painted.json")
ANCHORS = os.path.join(ROOT, "tools", "art", "anchors.json")
ANCHORS_GD = os.path.join(ROOT, "scripts", "ui", "art_anchors.gd")
OUT = os.path.join(ROOT, "assets", "art")
DEFAULT_SRC = "/mnt/project-files"
Q_OPAQUE = 90
Q_ALPHA = 92

_session = None


def src_path(src_dir, name):
    for ext in (".png", ".jpg", ".jpeg", ".webp"):
        p = os.path.join(src_dir, name + ext)
        if os.path.exists(p):
            return p
    return None


def save(img, kind, name, quality=Q_OPAQUE):
    os.makedirs(os.path.join(OUT, kind), exist_ok=True)
    path = os.path.join(OUT, kind, name + ".webp")
    if img.mode == "RGBA":
        img.save(path, "WEBP", quality=Q_ALPHA, method=6, alpha_quality=100)
    else:
        img.convert("RGB").save(path, "WEBP", quality=quality, method=6)
    return path


def fit_aspect(img, aspect):
    """Crops the least it can from the edges so width / height == aspect."""
    w, h = img.size
    if w / h > aspect:
        nw = round(h * aspect)
        x = (w - nw) // 2
        return img.crop((x, 0, x + nw, h))
    nh = round(w / aspect)
    y = (h - nh) // 2
    return img.crop((0, y, w, y + nh))


def window(img, cx, cy, ww, wh):
    """A ww x wh window centred on (cx, cy), slid back inside the picture."""
    w, h = img.size
    ww = min(ww, w)
    wh = min(wh, h)
    x0 = int(round(min(max(cx - ww / 2, 0), w - ww)))
    y0 = int(round(min(max(cy - wh / 2, 0), h - wh)))
    return img.crop((x0, y0, x0 + int(ww), y0 + int(wh)))


def lanczos(img, size):
    return img.resize(size, Image.LANCZOS)


# --- Heroes -------------------------------------------------------------------

def make_hero(img, hid, spec):
    portrait = lanczos(fit_aspect(img, 0.8), (512, 640))
    out = [save(portrait, "heroes", hid)]
    x, y, r = spec.get("face", [img.size[0] / 2, img.size[1] * 0.25, img.size[0] * 0.2])
    face = window(img, x, y, 2 * r, 2 * r)
    n = 192
    face = lanczos(face, (n, n)).convert("RGBA")
    # A round mask with a soft rim, drawn large and shrunk so the rim is smooth.
    big = 4 * n
    mask = Image.new("L", (big, big), 0)
    ImageDraw.Draw(mask).ellipse((2, 2, big - 3, big - 3), fill=255)
    mask = mask.resize((n, n), Image.LANCZOS)
    face.putalpha(mask)
    out.append(save(face, "heroes", hid + "_medallion"))
    return out


# --- Units --------------------------------------------------------------------

def make_unit(img, uid, spec):
    w, h = img.size
    x, y, zoom = spec.get("crop", [w / 2, h * 0.46, 1.25])
    wh = h / zoom
    card = window(img, x, y, wh * 0.8, wh)
    out = [save(lanczos(card, (256, 320)), "units", uid)]
    out.append(save(lanczos(fit_aspect(img, 0.8), (512, 640)), "units", uid + "_full"))
    return out


# --- Cut-outs -----------------------------------------------------------------

def _mask(img):
    global _session
    try:
        from rembg import new_session, remove
    except ImportError:
        sys.exit("Cut-outs need rembg: pip install \"rembg[cpu]\"")
    if _session is None:
        _session = new_session("isnet-general-use")
    m = remove(img.convert("RGB"), session=_session, only_mask=True)
    return np.asarray(m.convert("L")).astype(np.float32) / 255.0


def cutout(img):
    """The painting on its grey card, as RGBA with the card gone.

    The model's mask gives the shape. Where it is unsure (smoke, a soft rim), the grey
    that shows through is taken back out of the colour, so a half-clear rim is the
    object's own colour at half strength instead of a light grey halo."""
    rgb = np.asarray(img.convert("RGB")).astype(np.float32)
    a = _mask(img)
    h, w = a.shape
    border = np.concatenate([rgb[:6].reshape(-1, 3), rgb[-6:].reshape(-1, 3), rgb[:, :6].reshape(-1, 3), rgb[:, -6:].reshape(-1, 3)])
    border_a = np.concatenate([a[:6].ravel(), a[-6:].ravel(), a[:, :6].ravel(), a[:, -6:].ravel()])
    bg = np.median(border[border_a < 0.2], axis=0) if (border_a < 0.2).sum() > 100 else np.median(border, axis=0)
    # Pixels far from the grey are the object whatever the model says (thin spikes, sparks).
    dist = np.sqrt(((rgb - bg) ** 2).sum(axis=2))
    near = np.asarray(Image.fromarray((a * 255).astype(np.uint8)).filter(ImageFilter.MaxFilter(9))).astype(np.float32) / 255.0
    sure = np.clip((dist - 40.0) / 50.0, 0.0, 1.0) * near
    a = np.maximum(a, sure)
    a[a < 0.03] = 0.0
    safe = np.maximum(a, 0.04)[..., None]
    fg = (rgb - (1.0 - a[..., None]) * bg) / safe
    fg = np.where(a[..., None] > 0.97, rgb, fg)
    fg = np.clip(fg, 0, 255)
    out = np.dstack([fg, a * 255.0]).astype(np.uint8)
    return Image.fromarray(out, "RGBA"), bg


def standing(cut, size, margin=0.03):
    """Trims the cut-out and stands it on the bottom middle of a size x size square."""
    bbox = cut.split()[-1].point(lambda v: 255 if v > 10 else 0).getbbox()
    cut = cut.crop(bbox)
    w, h = cut.size
    inner = size * (1.0 - 2 * margin)
    s = min(inner / w, inner / h)
    cut = cut.resize((max(1, round(w * s)), max(1, round(h * s))), Image.LANCZOS)
    canvas = Image.new("RGBA", (size, size), (0, 0, 0, 0))
    x = (size - cut.size[0]) // 2
    y = size - round(size * margin) - cut.size[1]
    canvas.paste(cut, (x, y), cut)
    return canvas


def flames(cut, size):
    """Where fire burns on a cut-out that will be drawn size x size: [x, y, r] in 0..1 of
    the square, so the map can make them flicker. Bright, saturated orange pixels,
    grouped into blobs."""
    sq = standing(cut, 256)
    a = np.asarray(sq).astype(np.float32)
    r, g, b, al = a[..., 0], a[..., 1], a[..., 2], a[..., 3]
    hot = (al > 200) & (r > 220) & (g > 120) & (b < 140) & (r - b > 110)
    ys, xs = np.nonzero(hot)
    blobs = []
    if len(xs) == 0:
        return blobs
    used = np.zeros(len(xs), bool)
    pts = np.stack([xs, ys], 1).astype(np.float32)
    for i in range(len(xs)):
        if used[i]:
            continue
        d = np.sqrt(((pts - pts[i]) ** 2).sum(1))
        grp = (d < 14) & ~used
        used |= grp
        n = int(grp.sum())
        if n < 6:
            continue
        cx, cy = pts[grp].mean(0)
        rad = max(4.0, float(np.sqrt(n / np.pi)) * 1.6)
        blobs.append([round(float(cx) / 256, 3), round(float(cy) / 256, 3), round(rad / 256, 3), n])
    blobs.sort(key=lambda bl: -bl[3])
    return [bl[:3] for bl in blobs[:6]]


def make_object(img, oid, spec, anchors):
    cut, _ = cutout(img)
    sq = standing(cut, 256)
    # "fires": false for a painting whose warm highlights are not flames (gold, rust, red cloth).
    anchors["objects/" + oid] = flames(cut, 256) if spec.get("fires", True) else []
    return [save(sq, "objects", oid)]


def make_stronghold(img, fid, spec, anchors):
    cut, _ = cutout(img)
    anchors["strongholds/" + fid + "_token"] = flames(cut, 320)
    return [save(standing(cut, 320), "strongholds", fid + "_token"), save(standing(cut, 768, 0.01), "strongholds", fid)]


def make_building(img, bid, spec):
    """A building for the town screen: cut out and trimmed to its shape, its foot on the
    bottom edge, so TownScene can stand it on its plot. The walls are a wide picture for
    the build card only."""
    if spec.get("card"):
        return [save(lanczos(fit_aspect(img, 1.5), (600, 400)).convert("RGB"), "buildings", bid, 88)]
    cut, _ = cutout(img)
    bbox = cut.split()[-1].point(lambda v: 255 if v > 10 else 0).getbbox()
    cut = cut.crop(bbox)
    s = min(1.0, 512.0 / max(cut.size))
    cut = cut.resize((max(1, round(cut.size[0] * s)), max(1, round(cut.size[1] * s))), Image.LANCZOS)
    return [save(cut, "buildings", bid, Q_ALPHA)]


# --- Terrain and screens --------------------------------------------------------

def make_terrain(img, tid, spec):
    base = lanczos(fit_aspect(img, 1.0), (512, 512))
    if spec.get("single"):
        # One tile that repeats as it is (the map's shroud): no turned copies.
        return [save(base, "terrain", tid)]
    turns = [base, base.transpose(Image.ROTATE_180), base.transpose(Image.FLIP_LEFT_RIGHT)]
    return [save(t, "terrain", "%s_%02d" % (tid, i + 1)) for i, t in enumerate(turns)]


def make_screen(img, sid, spec):
    return [save(img.convert("RGB"), "screens", sid, 88)]


def make_battle(img, bid, spec):
    """An obstacle for the battlefield: cut out, standing on the bottom middle of a 512 px square."""
    cut, _ = cutout(img)
    return [save(standing(cut, 512), "battle", bid)]


MAKERS = {
    "heroes": make_hero,
    "units": make_unit,
    "terrain": make_terrain,
    "screens": make_screen,
    "buildings": make_building,
    "battle": make_battle,
}


def contact_sheets(out_dir, table):
    """Review sheets: medallions over a dark map colour, unit cards, cut-outs on dark."""
    os.makedirs(out_dir, exist_ok=True)

    def sheet(paths, tile, cols, name, bg=(36, 30, 24)):
        if not paths:
            return
        rows = (len(paths) + cols - 1) // cols
        s = Image.new("RGB", (cols * tile[0], rows * (tile[1] + 16)), bg)
        d = ImageDraw.Draw(s)
        for i, p in enumerate(paths):
            im = Image.open(p).convert("RGBA")
            im.thumbnail(tile, Image.LANCZOS)
            x, y = (i % cols) * tile[0], (i // cols) * (tile[1] + 16)
            s.paste(im, (x + (tile[0] - im.size[0]) // 2, y + 16 + tile[1] - im.size[1]), im)
            d.text((x + 3, y + 2), os.path.basename(p), fill=(240, 200, 120))
        s.save(os.path.join(out_dir, name), quality=88)

    j = lambda k, n: os.path.join(OUT, k, n + ".webp")  # noqa: E731
    sheet([j("heroes", h + "_medallion") for h in table["heroes"]], (192, 192), 6, "medallions.jpg")
    sheet([j("heroes", h) for h in table["heroes"]], (256, 320), 6, "portraits.jpg")
    units = list(table["units"])
    sheet([j("units", u) for u in units[:18]], (192, 240), 9, "units_1.jpg")
    sheet([j("units", u) for u in units[18:]], (192, 240), 9, "units_2.jpg")
    sheet([j("objects", o) for o in table["objects"]] + [j("strongholds", f + "_token") for f in table["strongholds"]], (256, 256), 7, "cutouts.jpg")


def main():
    args = sys.argv[1:]
    src = DEFAULT_SRC
    sheet_dir = None
    if "--src" in args:
        i = args.index("--src")
        src = args[i + 1]
        del args[i:i + 2]
    if "--sheet" in args:
        i = args.index("--sheet")
        sheet_dir = args[i + 1]
        del args[i:i + 2]
    table = json.load(open(TABLE))
    want_kinds = {a for a in args if "/" not in a}
    want_ids = {a for a in args if "/" in a}
    anchors = json.load(open(ANCHORS)) if os.path.exists(ANCHORS) else {}
    made = 0
    missing = []
    for kind, entries in table.items():
        if kind.startswith("_"):
            continue
        for eid, spec in entries.items():
            if (want_kinds or want_ids) and kind not in want_kinds and ("%s/%s" % (kind, eid)) not in want_ids:
                continue
            p = src_path(src, spec["src"])
            if p is None:
                missing.append((kind, spec["src"]))
                continue
            img = Image.open(p)
            img.load()
            if kind == "objects":
                files = make_object(img, eid, spec, anchors)
            elif kind == "strongholds":
                files = make_stronghold(img, eid, spec, anchors)
            else:
                files = MAKERS[kind](img, eid, spec)
            made += len(files)
            print("%-12s %-22s <- %s" % (kind, eid, os.path.basename(p)))
    if anchors:
        with open(ANCHORS, "w") as f:
            json.dump(dict(sorted(anchors.items())), f, indent=1)
        write_anchors_gd(anchors)
    if missing:
        # Building paintings come one by one: count them instead of naming all 48.
        names = sorted({n for k, n in missing if k != "buildings"})
        nb = len({n for k, n in missing if k == "buildings"})
        if names:
            print("not found in %s: %s" % (src, ", ".join(names)))
        if nb:
            print("%d building paintings (B-<faction>-<id>) not painted yet" % nb)
    print("%d files in assets/art" % made)
    if sheet_dir:
        contact_sheets(sheet_dir, table)


def write_anchors_gd(anchors):
    """The anchors as a GDScript constant, so the game needs no data file in its build."""
    lines = [
        "## Where fires burn on the painted cut-outs, for the map's flicker and embers:",
        "## [x, y, r] in 0..1 of the image (r as a share of its width). Art.anchors() reads it.",
        "## Written by tools/art/import_painted.py from tools/art/anchors.json; do not edit.",
        "",
        "const FIRES := {",
    ]
    for key in sorted(anchors):
        pts = ", ".join("[%s, %s, %s]" % (round(float(a[0]), 3), round(float(a[1]), 3), round(float(a[2]), 3)) for a in anchors[key])
        lines.append('\t"%s": [%s],' % (key, pts))
    lines.append("}")
    with open(ANCHORS_GD, "w") as f:
        f.write("\n".join(lines) + "\n")


if __name__ == "__main__":
    main()
