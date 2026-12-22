#!/usr/bin/env python3
"""The UI forge: draws the interface as worn, blackened metal (decisions 0017 and 0083).

Every frame, button, bar, slot, ornament, icon and mouse cursor in assets/ui/ is made
here. The look is a reliquary's: pitted black iron with its edges worn to bare steel,
bone, tarnished brass and a little ember light, dark and cold so that the paintings are
the warm thing on the screen (docs/ui-design.md).

Each piece is drawn as flat shapes, turned into a height field, lit from the top left
and shaded by material. A material is more than a colour: its edges wear to another
metal, it pits, grime gathers in its hollows and raised parts cast shadows on what lies
under them. Pieces are saved at twice the game's layout size, so they stay sharp on
large screens; the game draws them at half size (scripts/ui/forged_box.gd, UIKit.piece).

This file is the toolkit; tools/ui/make_ui.py draws the pieces with it and
tools/ui/glyphs.py gives it the outlines of skulls, wings and icons. Seeded and
deterministic. Run from the repo root:
    python3 tools/ui/make_ui.py                    every piece into assets/ui/
    python3 tools/ui/make_ui.py frames buttons     only these groups
    python3 tools/ui/make_ui.py --sheet /tmp/ui.png   also a contact sheet of every piece
then `godot --headless --path . --import`. assets/ui/slices.json lists each piece's
9-slice margins (in layout pixels); the game reads the same as scripts/ui/ui_slices.gd.
"""
import math
import os
import sys

import numpy as np
from PIL import Image, ImageDraw
from scipy import ndimage

sys.path.insert(0, os.path.dirname(__file__))
import glyphs as G  # noqa: E402

SS = 2          # working pixels per saved pixel
SCALE = 2       # saved pixels per layout pixel
DEFAULT_OUT = "assets/ui"
OUT = DEFAULT_OUT
SLICES = {}     # piece name -> {"margin": [l, t, r, b], "expand": [l, t, r, b], "content": [l, t, r, b]} in layout px


# --- colour and light ------------------------------------------------------------


def hexc(s):
    s = s.lstrip("#")
    return np.array([int(s[i:i + 2], 16) for i in (0, 2, 4)], np.float32) / 255.0


def unit(v):
    v = np.asarray(v, np.float32)
    return v / np.linalg.norm(v)


KEY = unit([-0.55, -0.72, 0.62])      # cold key light from the top left (x right, y down, z out)
BOUNCE = unit([0.3, 0.85, 0.42])      # ember glow from below
HALF = unit(KEY + np.array([0, 0, 1], np.float32))
# how far a raised part throws its shadow: the light's rise for each pixel towards it
_KEY_FLAT = float(np.hypot(KEY[0], KEY[1]))
_KEY_DIR = (float(KEY[0]) / _KEY_FLAT, float(KEY[1]) / _KEY_FLAT)
_KEY_RISE = float(KEY[2]) / _KEY_FLAT


def ramp(t, stops):
    t = np.clip(t, 0.0, 1.0)
    pos = np.array([p for p, _ in stops], np.float32)
    cols = np.stack([hexc(c) for _, c in stops])
    return np.stack([np.interp(t, pos, cols[:, k]) for k in range(3)], -1).astype(np.float32)


def mat(stops, spec=0.3, shin=16, spec_col="#ffffff", bounce=0.25, bounce_col="#ff6a18", mottle=0.2, grain=0.015, **more):
    """A material. `stops` colour it by how much a surface turns to the key light (0 away,
    0.56 flat, 1 into it). More:
      wear=(material, amount)    its ridges and edges wear through to that material
      pits=amount                corrosion pits
      grime=(colour, amount)     what gathers in its hollows: rust, soot, tarnish
      stain=amount               large stains and runs
      runs=amount                the runs alone, where they should differ from the stains (0: none)
      patina=(colour, amount, threshold)   blotches of another colour over it (rust, paint)"""
    return dict(ramp=stops, spec=spec, shin=shin, spec_col=spec_col, bounce=bounce, bounce_col=bounce_col,
                mottle=mottle, grain=grain, **more)


MATERIALS = {
    # --- the shared look: black iron, bare steel, tarnished brass, bone ---
    # blackened wrought iron: nearly black, cold, pitted, rust in its hollows, steel where it is worn
    "iron": mat([(0.0, "#000000"), (0.3, "#050607"), (0.5, "#0c0e10"), (0.6, "#13161a"), (0.74, "#20252b"),
                 (0.88, "#3a424b"), (1.0, "#77828d")],
                spec=0.32, shin=16, spec_col="#cfd8e2", bounce=0.2, mottle=0.24, grain=0.014,
                wear=("steel", 0.9), pits=0.85, grime=("#2e1608", 0.5), stain=0.3),
    # bare steel: blades, worn edges, the faces of icons
    "steel": mat([(0.0, "#020303"), (0.25, "#131517"), (0.45, "#373b40"), (0.56, "#51565c"), (0.7, "#7b8087"),
                  (0.85, "#b2b7bd"), (1.0, "#f2f4f6")],
                 spec=0.85, shin=30, spec_col="#ffffff", bounce=0.25, mottle=0.18, grain=0.016,
                 pits=0.5, grime=("#1d1209", 0.5), stain=0.2),
    # tarnished brass: plates and trims. Dark and dull until its edges, never yellow
    "brass": mat([(0.0, "#050301"), (0.2, "#150f06"), (0.42, "#352813"), (0.56, "#4c3b1e"), (0.7, "#6a552e"),
                  (0.84, "#8f7646"), (0.94, "#b89d62"), (1.0, "#e6d29a")],
                 spec=0.42, shin=22, spec_col="#ffe6b0", bounce=0.35, mottle=0.28, grain=0.018,
                 wear=("brass_bare", 0.8), pits=0.5, grime=("#10160d", 0.65), stain=0.3),
    "brass_bare": mat([(0.0, "#0c0803"), (0.25, "#3a2b12"), (0.45, "#7a6030"), (0.56, "#9c7f45"), (0.7, "#c2a564"),
                       (0.85, "#e6d095"), (1.0, "#fff6d6")],
                      spec=0.9, shin=30, spec_col="#fff2cc", bounce=0.4, mottle=0.14, grain=0.014),
    # old gold: the Sororitas' second metal, and the few things that must shine
    "gold": mat([(0.0, "#080501"), (0.2, "#221704"), (0.42, "#55400f"), (0.56, "#7c601c"), (0.7, "#a88732"),
                 (0.84, "#d6b660"), (0.94, "#f2dc98"), (1.0, "#fff7d8")],
                spec=0.75, shin=26, spec_col="#fff0c0", bounce=0.5, mottle=0.2, grain=0.016,
                wear=("gold_bare", 0.7), pits=0.3, grime=("#170f04", 0.6), stain=0.15),
    "gold_bare": mat([(0.0, "#120c02"), (0.25, "#4a380c"), (0.45, "#96782a"), (0.56, "#b89640"), (0.7, "#d8ba62"),
                      (0.85, "#f2dc98"), (1.0, "#fffbe6")],
                     spec=1.0, shin=34, spec_col="#fff6d6", bounce=0.5, mottle=0.1, grain=0.012),
    # old bone: skulls and inlays, brown in the cracks
    "bone": mat([(0.0, "#070503"), (0.28, "#2a2218"), (0.46, "#5a4f3b"), (0.58, "#84785f"), (0.74, "#b1a688"),
                 (0.9, "#d6ccb0"), (1.0, "#f3ecd8")],
                spec=0.2, shin=14, spec_col="#fff8ea", bounce=0.3, mottle=0.26, grain=0.022,
                pits=0.45, grime=("#22140a", 0.85), stain=0.45, runs=0.15),
    # the dark inside of a window: charred slate
    "field": mat([(0.0, "#000000"), (0.5, "#060708"), (0.56, "#090a0c"), (0.8, "#101215"), (1.0, "#191c20")],
                 spec=0.0, shin=4, spec_col="#000000", bounce=0.05, mottle=0.34, grain=0.022, stain=0.45),
    # a card on that field: a plate of dark iron, a shade lighter
    "plate": mat([(0.0, "#010101"), (0.5, "#0b0c0e"), (0.56, "#0f1113"), (0.8, "#171a1d"), (1.0, "#262a2f")],
                 spec=0.06, shin=8, spec_col="#b8c2cc", bounce=0.05, mottle=0.3, grain=0.02, stain=0.4, pits=0.35),
    "well": mat([(0.0, "#000000"), (0.4, "#030304"), (0.56, "#060708"), (0.75, "#0e1012"), (1.0, "#22262b")],
                spec=0.08, shin=10, spec_col="#aab4be", bounce=0.1, mottle=0.25, grain=0.022, stain=0.3),
    # oxblood enamel: the one main button. It chips to the brass under it
    "oxblood": mat([(0.0, "#020000"), (0.35, "#100202"), (0.5, "#210505"), (0.56, "#2c0706"), (0.72, "#4e0d0a"),
                    (0.88, "#872216"), (1.0, "#f09472")],
                   spec=0.8, shin=32, spec_col="#ffd2c0", bounce=0.5, bounce_col="#ff5a10", mottle=0.16, grain=0.01,
                   wear=("brass_bare", 0.55), pits=0.3, grime=("#000000", 0.4), stain=0.25),
    # aged vellum, darkened with soot
    "parchment": mat([(0.0, "#1e1408"), (0.4, "#6a5839"), (0.56, "#ad9d78"), (0.75, "#c4b58e"), (1.0, "#e6dbba")],
                     spec=0.04, shin=6, spec_col="#ffffff", bounce=0.08, bounce_col="#ff8a30", mottle=0.1, grain=0.03,
                     grime=("#36230f", 0.4), stain=0.3, runs=0.0),
    "wax": mat([(0.0, "#0c0000"), (0.35, "#2c0404"), (0.56, "#540a09"), (0.75, "#7c1512"), (0.9, "#c0473a"),
                (1.0, "#ffb8a0")],
               spec=0.85, shin=40, spec_col="#ffe4dc", bounce=0.35, bounce_col="#ff8a30", mottle=0.14, grain=0.01,
               grime=("#120000", 0.5)),
    # near-white enamel, made to be tinted in the game (bar fills): white times the tint is the tint
    "pearl": mat([(0.0, "#3a3836"), (0.3, "#8e8a84"), (0.5, "#cfcac2"), (0.62, "#e4e0d8"), (0.8, "#f4f1ec"),
                  (1.0, "#ffffff")],
                 spec=0.5, shin=22, spec_col="#ffffff", bounce=0.15, bounce_col="#ffd0a0", mottle=0.06, grain=0.01),
    # yellowed tooth and tusk (the Orks' teef)
    "ivory": mat([(0.0, "#100a04"), (0.3, "#44321a"), (0.5, "#8a7246"), (0.62, "#b09866"), (0.8, "#d8c693"),
                  (1.0, "#fff4d4")],
                 spec=0.4, shin=18, spec_col="#fff8e0", bounce=0.4, bounce_col="#ff8a30", mottle=0.26, grain=0.025,
                 pits=0.3, grime=("#3a2208", 0.75)),
    # a live coal: the lit day, a flame's heart
    "ember": mat([(0.0, "#2a0600"), (0.35, "#8a2400"), (0.56, "#d85a08"), (0.75, "#ff9a2a"), (0.9, "#ffd070"),
                  (1.0, "#fff6d8")],
                 spec=0.6, shin=30, spec_col="#fffbe8", bounce=0.5, bounce_col="#ffb040", mottle=0.2, grain=0.01),
    # stones, cut dark
    "garnet": mat([(0.0, "#060001"), (0.35, "#1e0306"), (0.56, "#470a12"), (0.75, "#761722"), (0.9, "#cc4658"),
                   (1.0, "#ffd0d8")],
                  spec=1.2, shin=60, spec_col="#fff0f0", bounce=0.4, bounce_col="#ff9a30", mottle=0.05, grain=0.0),
    "ruby": mat([(0.0, "#0a0000"), (0.35, "#2e0303"), (0.56, "#680a08"), (0.75, "#a01812"), (0.9, "#f0503a"),
                 (1.0, "#ffd0b8")],
                spec=1.2, shin=60, spec_col="#fff4e8", bounce=0.5, bounce_col="#ff9a30", mottle=0.05, grain=0.0),
    "sapphire": mat([(0.0, "#00010a"), (0.35, "#040e2e"), (0.56, "#0e2866"), (0.75, "#244ea8"), (0.9, "#6ea4f4"),
                     (1.0, "#e4f0ff")],
                    spec=1.2, shin=60, spec_col="#ffffff", bounce=0.3, bounce_col="#ff9a30", mottle=0.05, grain=0.0),
    "emerald": mat([(0.0, "#000600"), (0.35, "#062008"), (0.56, "#174e17"), (0.75, "#357c26"), (0.9, "#9cd866"),
                    (1.0, "#ecffd8")],
                   spec=1.2, shin=60, spec_col="#ffffff", bounce=0.3, bounce_col="#ff9a30", mottle=0.05, grain=0.0),
    "amber": mat([(0.0, "#0e0400"), (0.35, "#401400"), (0.56, "#8e3800"), (0.75, "#d86e0c"), (0.9, "#ffc058"),
                  (1.0, "#fff2cc")],
                 spec=1.1, shin=50, spec_col="#fffbe8", bounce=0.5, bounce_col="#ffb040", mottle=0.05, grain=0.0),
    "amethyst": mat([(0.0, "#05000c"), (0.35, "#1e0530"), (0.56, "#48126a"), (0.75, "#7a2ca6"), (0.9, "#c684ea"),
                     (1.0, "#f8e4ff")],
                    spec=1.2, shin=60, spec_col="#ffffff", bounce=0.3, bounce_col="#ff9a30", mottle=0.05, grain=0.0),
    # the Orks' toxic green stone and light
    "venom": mat([(0.0, "#010500"), (0.35, "#0c2402"), (0.56, "#2e5c06"), (0.75, "#62a012"), (0.9, "#b8ee4a"),
                  (1.0, "#f4ffd0")],
                 spec=1.1, shin=50, spec_col="#ffffff", bounce=0.3, bounce_col="#c8ff40", mottle=0.08, grain=0.0),

    # --- the liveries' own metals (see LIVERIES below): every one as dark as the shared iron ---
    # Sororitas: black lacquered plate, as their power armour; smoother and glossier than iron
    "jet": mat([(0.0, "#000000"), (0.3, "#040405"), (0.5, "#0b0b0d"), (0.6, "#131317"), (0.75, "#25252c"),
                (0.9, "#4e4e5a"), (1.0, "#d2d2e0")],
               spec=0.95, shin=40, spec_col="#f0eeff", bounce=0.25, bounce_col="#ff7a2a", mottle=0.12, grain=0.008,
               wear=("steel", 0.9), pits=0.35, grime=("#000000", 0.4), stain=0.2),
    # Space Marines: gunmetal ceramite with blue in it
    "ceramite": mat([(0.0, "#000103"), (0.3, "#04070d"), (0.5, "#0a1019"), (0.6, "#0f1723"), (0.75, "#1a2638"),
                     (0.9, "#34485f"), (1.0, "#9fb6d2")],
                    spec=0.6, shin=26, spec_col="#dce8f8", bounce=0.2, mottle=0.16, grain=0.012,
                    wear=("steel", 0.85), pits=0.5, grime=("#05080d", 0.5), stain=0.25),
    "field_navy": mat([(0.0, "#000001"), (0.5, "#05070b"), (0.56, "#07090e"), (0.8, "#0d1119"), (1.0, "#161c28")],
                      spec=0.0, shin=4, spec_col="#000000", bounce=0.05, mottle=0.3, grain=0.022, stain=0.45),
    "plate_navy": mat([(0.0, "#000102"), (0.5, "#090c12"), (0.56, "#0c1017"), (0.8, "#141a24"), (1.0, "#222b3a")],
                      spec=0.06, shin=8, spec_col="#b8c6d8", bounce=0.05, mottle=0.28, grain=0.02, stain=0.4, pits=0.35),
    "cobalt": mat([(0.0, "#000106"), (0.35, "#030916"), (0.5, "#071226"), (0.56, "#0a1832"), (0.72, "#142c58"),
                   (0.88, "#2e5494"), (1.0, "#a4c6f4")],
                  spec=0.8, shin=32, spec_col="#dcecff", bounce=0.4, bounce_col="#ff7a1e", mottle=0.16, grain=0.01,
                  wear=("steel", 0.55), pits=0.3, grime=("#000000", 0.4), stain=0.25),
    # Orks: scrap plate eaten by rust
    "scrap": mat([(0.0, "#010000"), (0.3, "#080605"), (0.5, "#12100d"), (0.6, "#1a1713"), (0.75, "#2b2620"),
                  (0.9, "#4b443a"), (1.0, "#958a78")],
                 spec=0.25, shin=12, spec_col="#f0e0c8", bounce=0.3, bounce_col="#ff7a1e", mottle=0.34, grain=0.03,
                 wear=("steel", 0.75), pits=1.3, grime=("#4a1f08", 0.7), stain=0.5, patina=("#8a3a12", 0.6, 0.56)),
    "field_scrap": mat([(0.0, "#000000"), (0.5, "#080705"), (0.56, "#0b0a07"), (0.8, "#13110c"), (1.0, "#1f1b13")],
                       spec=0.0, shin=4, spec_col="#000000", bounce=0.06, mottle=0.4, grain=0.03, stain=0.55),
    "plate_scrap": mat([(0.0, "#010100"), (0.5, "#0d0b08"), (0.56, "#12100b"), (0.8, "#1b1811"), (1.0, "#2b261b")],
                       spec=0.06, shin=8, spec_col="#d0c0a0", bounce=0.06, mottle=0.36, grain=0.028, stain=0.5, pits=0.7),
    # chipped hazard paint: mustard gone dirty, the metal showing through
    "hazard": mat([(0.0, "#0c0800"), (0.3, "#2e2204"), (0.5, "#66500a"), (0.6, "#866a10"), (0.75, "#ae8c20"),
                   (0.9, "#d8b84c"), (1.0, "#fff0b0")],
                  spec=0.3, shin=14, spec_col="#fff8e0", bounce=0.35, bounce_col="#ff7a1e", mottle=0.3, grain=0.04,
                  wear=("steel", 1.0), pits=0.8, grime=("#1a0e02", 0.7), stain=0.5, patina=("#14100a", 0.75, 0.56)),
    # Chaos: iron blackened in a daemon forge, a red heat still in it
    "hellforged": mat([(0.0, "#000000"), (0.3, "#060304"), (0.5, "#0d0708"), (0.6, "#140b0c"), (0.75, "#231416"),
                       (0.9, "#40282a"), (1.0, "#8c6a66")],
                      spec=0.45, shin=18, spec_col="#ffd0c0", bounce=0.5, bounce_col="#ff3a18", mottle=0.22, grain=0.014,
                      wear=("steel", 0.7), pits=0.9, grime=("#2a0604", 0.6), stain=0.3),
    "field_blood": mat([(0.0, "#000000"), (0.5, "#080405"), (0.56, "#0a0506"), (0.8, "#120809"), (1.0, "#1d0d0e")],
                       spec=0.0, shin=4, spec_col="#000000", bounce=0.08, bounce_col="#ff3a18", mottle=0.32, grain=0.024, stain=0.5),
    "plate_blood": mat([(0.0, "#010000"), (0.5, "#0d0708"), (0.56, "#11090a"), (0.8, "#1a0e10"), (1.0, "#2a181a")],
                       spec=0.06, shin=8, spec_col="#d8b0a8", bounce=0.08, bounce_col="#ff3a18", mottle=0.3, grain=0.02, stain=0.45, pits=0.5),
    # brass gone dark and red in the warp
    "darkbrass": mat([(0.0, "#050201"), (0.2, "#180c06"), (0.42, "#3a2010"), (0.56, "#55321a"), (0.7, "#7a4e2a"),
                      (0.84, "#aa7c4c"), (0.94, "#dcb688"), (1.0, "#ffe8cc")],
                     spec=0.6, shin=22, spec_col="#ffd8b0", bounce=0.6, bounce_col="#ff3a18", mottle=0.26, grain=0.02,
                     wear=("brass_bare", 0.6), pits=0.6, grime=("#120403", 0.65), stain=0.3),
    "black_enamel": mat([(0.0, "#000000"), (0.35, "#050303"), (0.5, "#0c0707"), (0.56, "#110a0a"), (0.72, "#221313"),
                         (0.88, "#56302a"), (1.0, "#f09a80")],
                        spec=0.9, shin=36, spec_col="#ffd0c0", bounce=0.6, bounce_col="#ff3a10", mottle=0.12, grain=0.008,
                        wear=("brass_bare", 0.5), pits=0.3, grime=("#000000", 0.4), stain=0.2),

    # --- the sub-factions' paint: a coat on the trim, chipped to the metal under it ---
    "paint_red": mat([(0.0, "#070101"), (0.3, "#1e0404"), (0.5, "#3e0a08"), (0.6, "#520f0b"), (0.75, "#781a12"),
                      (0.9, "#b03e2a"), (1.0, "#f4b49c")],
                     spec=0.4, shin=18, spec_col="#ffe4d8", bounce=0.3, bounce_col="#ff7a1e", mottle=0.24, grain=0.03,
                     wear=("steel", 1.0), pits=0.6, grime=("#0c0000", 0.6), stain=0.4),
    "paint_blue": mat([(0.0, "#00010a"), (0.3, "#040c20"), (0.5, "#0a1c44"), (0.6, "#10285c"), (0.75, "#1e4084"),
                       (0.9, "#4a70b8"), (1.0, "#c4d8f8")],
                      spec=0.4, shin=18, spec_col="#f0f4ff", bounce=0.3, bounce_col="#ff7a1e", mottle=0.24, grain=0.03,
                      wear=("steel", 1.0), pits=0.6, grime=("#00020a", 0.6), stain=0.4),
    "paint_white": mat([(0.0, "#0e0c0a"), (0.3, "#3a362f"), (0.5, "#74706a"), (0.6, "#8e8a82"), (0.75, "#aeaaa0"),
                        (0.9, "#d2cec4"), (1.0, "#fbf9f2")],
                       spec=0.3, shin=14, spec_col="#ffffff", bounce=0.25, bounce_col="#ff7a1e", mottle=0.26, grain=0.035,
                       wear=("steel", 1.0), pits=0.7, grime=("#1c140c", 0.75), stain=0.55),
    "paint_grey": mat([(0.0, "#020304"), (0.3, "#0f1418"), (0.5, "#222c34"), (0.6, "#2e3a44"), (0.75, "#465664"),
                       (0.9, "#70849a"), (1.0, "#ccd8e6")],
                      spec=0.4, shin=18, spec_col="#eef4ff", bounce=0.25, bounce_col="#ff7a1e", mottle=0.24, grain=0.03,
                      wear=("steel", 1.0), pits=0.6, grime=("#05080b", 0.6), stain=0.4),
    "paint_green": mat([(0.0, "#010300"), (0.3, "#0a1404"), (0.5, "#172c0a"), (0.6, "#203a0e"), (0.75, "#34561a"),
                        (0.9, "#628636"), (1.0, "#cce0a0")],
                       spec=0.3, shin=14, spec_col="#f0ffe0", bounce=0.3, bounce_col="#ff7a1e", mottle=0.3, grain=0.035,
                       wear=("steel", 1.0), pits=0.7, grime=("#0a0c02", 0.65), stain=0.5),
    "paint_rot": mat([(0.0, "#020300"), (0.3, "#0e1204"), (0.5, "#20260a"), (0.6, "#2c340e"), (0.75, "#465218"),
                      (0.9, "#768234"), (1.0, "#ccd494")],
                     spec=0.25, shin=12, spec_col="#f0f0c0", bounce=0.3, bounce_col="#ff7a1e", mottle=0.4, grain=0.035,
                     wear=("brass_bare", 0.8), pits=1.1, grime=("#201404", 0.7), stain=0.6, patina=("#6a4a1a", 0.6, 0.55)),
    "paint_purple": mat([(0.0, "#030006"), (0.3, "#0e0416"), (0.5, "#200a30"), (0.6, "#2c1042"), (0.75, "#481c68"),
                         (0.9, "#8448a8"), (1.0, "#ecc8ff")],
                        spec=0.6, shin=26, spec_col="#ffe8ff", bounce=0.3, bounce_col="#ff5a8a", mottle=0.2, grain=0.02,
                        wear=("brass_bare", 0.9), pits=0.5, grime=("#040008", 0.6), stain=0.35),
    "paint_black": mat([(0.0, "#000000"), (0.3, "#040404"), (0.5, "#0a0a0b"), (0.6, "#101012"), (0.75, "#1c1c20"),
                        (0.9, "#3c3c44"), (1.0, "#b0b0bc")],
                       spec=0.5, shin=22, spec_col="#f0f0ff", bounce=0.2, bounce_col="#ff7a1e", mottle=0.2, grain=0.02,
                       wear=("steel", 1.0), pits=0.6, grime=("#000000", 0.5), stain=0.3),
}

# --- liveries (decision 0053, redone dark in 0083) ---------------------------------
# Each faction's interface is forged from its own metals: the same pieces, the same
# 9-slices, other materials and ornaments. Every livery is as dark as the shared one; a
# faction shows in its sign, its second metal, its stones and the light its buttons
# give off, a sub-faction in a coat of chipped paint on the trims. make_ui.py sets the
# livery while it forges a faction's set into assets/ui/liveries/<faction>/.

LIVERIES = {
    # black lacquered plate and bone under old gold; red only in the stones and the one main button
    "sororitas": dict(mats={"iron": "jet", "brass": "gold", "brass_bare": "gold_bare"},
                      glow="#ff8a3a", gem="ruby", primary="oxblood"),
    # gunmetal ceramite, steel and brass; the main button cobalt
    "space_marines": dict(mats={"iron": "ceramite", "field": "field_navy", "plate": "plate_navy"},
                          glow="#5aa0ff", gem="sapphire", primary="cobalt"),
    # rusted scrap; the main button chipped hazard paint, the light a toxic green
    "orks": dict(mats={"iron": "scrap", "field": "field_scrap", "plate": "plate_scrap", "brass": "steel", "brass_bare": "steel"},
                 glow="#9ae02a", gem="venom", primary="hazard", paint="hazard"),
    # hellforged iron and dark brass; the main button black enamel lit red
    "chaos": dict(mats={"iron": "hellforged", "field": "field_blood", "plate": "plate_blood", "brass": "darkbrass"},
                  glow="#ff2a14", gem="garnet", primary="black_enamel"),
}
# Each sub-faction's colours over its faction's livery (Saša's pick B, 2026-12-12): a coat of
# paint on the trims (`paint`), the stones, the light. Colours as in docs/decisions/0053
# (sources listed there); the frames themselves stay their faction's dark metal.
SUBLIVERIES = {
    "sororitas": {
        "martyred_lady": dict(paint="paint_red", gem="ruby"),                 # black armour, dark red cloaks
        "valorous_heart": dict(paint="paint_white", gem="ruby"),              # black armour, black cloaks lined white
        "bloody_rose": dict(paint="paint_red", gem="ruby", glow="#ff5a2a"),  # blood red armour, black cloaks
        "argent_shroud": dict(paint="paint_grey", gem="ruby", mats={"brass": "steel", "brass_bare": "steel"}),   # silver armour, white cloaks lined red
        "sacred_rose": dict(paint="paint_white", gem="ruby"),                 # white armour, black cloaks lined red
        "ebon_chalice": dict(paint="paint_black", gem="garnet"),              # black armour, white cloaks lined red
    },
    "space_marines": {
        "ultramarines": dict(paint="paint_blue", gem="sapphire"),             # blue, gold and white
        "blood_angels": dict(paint="paint_red", gem="ruby", primary="oxblood", glow="#ff6a2a"),   # red, gold and black
        "space_wolves": dict(paint="paint_grey", gem="amber"),                # blue-grey, pelts and fangs
        "white_scars": dict(paint="paint_white", gem="ruby", primary="oxblood", glow="#ff6a2a"),  # white with red markings
    },
    "orks": {
        "goffs": dict(paint="checks", gem="ruby"),                            # black, white checks, no bling
        "evil_sunz": dict(paint="paint_red", gem="ruby", glow="#ff7a1a"),    # red goes faster
        "bad_moons": dict(paint="hazard", gem="amber", mats={"brass": "brass", "brass_bare": "brass_bare"}),  # yellow, and rich enough for brass
        "blood_axes": dict(paint="paint_green", gem="emerald"),               # camouflage
        "deathskulls": dict(paint="paint_blue", gem="sapphire", glow="#4a9aff"),   # lucky blue
    },
    "chaos": {
        "undivided": dict(gem="garnet"),
        "khorne": dict(paint="paint_red", gem="ruby", glow="#ff2a14"),       # blood red, black, brass
        "nurgle": dict(paint="paint_rot", gem="venom", glow="#b0d030"),
        "tzeentch": dict(paint="paint_blue", gem="sapphire", glow="#3aa0ff", primary="cobalt"),   # blue and gold
        "slaanesh": dict(paint="paint_purple", gem="amethyst", glow="#ff4ac0"),
    },
}

LIVERY = {}         # material -> the faction's material while a livery is forged
FACTION = ""        # the faction being forged, "" for the shared look
SUB = ""            # its sub-faction, "" for none
GLOW = "#ff6a1a"    # the light a lit button gives off
GEM = "garnet"      # the stone set in plaques and knots
PRIMARY = "oxblood"  # the face of the one main button
PAINT = ""          # the sub-faction's coat of paint on the trims ("" for bare metal)


def use_livery(faction, sub=""):
    """Forges the next pieces in `faction`'s livery ("" for the shared iron and brass), in
    `sub`'s colours when given."""
    global FACTION, SUB, GLOW, GEM, PRIMARY, PAINT
    lv = dict(LIVERIES.get(faction, {}))
    sv = SUBLIVERIES.get(faction, {}).get(sub, {})
    mats = dict(lv.get("mats", {}))
    mats.update(sv.get("mats", {}))
    lv.update({k: v for k, v in sv.items() if k != "mats"})
    LIVERY.clear()
    LIVERY.update(mats)
    FACTION = faction if lv else ""
    SUB = sub if FACTION else ""
    GLOW = lv.get("glow", "#ff6a1a")
    GEM = lv.get("gem", "garnet")
    PRIMARY = lv.get("primary", "oxblood")
    PAINT = lv.get("paint", "")


def material(name):
    """A material as the livery being forged wears it."""
    return MATERIALS[LIVERY.get(name, name)]


# --- noise --------------------------------------------------------------------


def periodic_noise(h, w, beta=2.0, seed=0, blur=None):
    """Tileable fractal noise (period h x w), 0..1. `blur` (rows, columns) smears it, still
    tileable: long thin streaks for runs and scratches."""
    rng = np.random.default_rng(seed)
    fy = np.fft.fftfreq(h)[:, None]
    fx = np.fft.rfftfreq(w)[None, :]
    f = np.sqrt(fx ** 2 + fy ** 2)
    f[0, 0] = 1
    spec = (rng.standard_normal((h, w // 2 + 1)) + 1j * rng.standard_normal((h, w // 2 + 1))) / f ** (beta / 2)
    spec[0, 0] = 0
    n = np.fft.irfft2(spec, s=(h, w))
    if blur is not None:
        n = ndimage.gaussian_filter(n, blur, mode="wrap")
    n -= n.min()
    return (n / (n.max() + 1e-9)).astype(np.float32)


# --- the piece: shapes, height, materials, light --------------------------------


class Piece:
    """One interface picture. Coordinates are in saved pixels (2x layout); drawing
    happens at SS times that and is shrunk at the end."""

    def __init__(self, w, h, seed=1, period=None, origin=(0, 0)):
        self.w, self.h = int(w), int(h)
        self.W, self.H = self.w * SS, self.h * SS
        self.hf = np.zeros((self.H, self.W), np.float32)
        self.layers = []
        self.wear = np.ones((self.H, self.W), np.float32)   # how much of its wear each spot keeps
        self.dirt = np.zeros((self.H, self.W), np.float32)
        self.glow = np.zeros((self.H, self.W, 3), np.float32)
        self.flat = []          # (rgb array, mask) painted after lighting (glows, ink)
        self.seed = seed
        self.rng = np.random.default_rng(seed)
        # noise that repeats with the 9-slice middle (period, in saved px), so tiled edges join
        self.period = period
        self.origin = origin

    # masks: float coverage at working size, drawn 2x finer and averaged

    def _canvas(self):
        img = Image.new("L", (self.W * 2, self.H * 2), 0)
        return img, ImageDraw.Draw(img), SS * 2

    @staticmethod
    def _done(img):
        small = img.resize((img.width // 2, img.height // 2), Image.BOX)
        return np.asarray(small, np.float32) / 255.0

    def rect(self, x0, y0, x1, y1, r=0):
        img, d, k = self._canvas()
        if r > 0:
            d.rounded_rectangle([x0 * k, y0 * k, x1 * k - 1, y1 * k - 1], radius=r * k, fill=255)
        else:
            d.rectangle([x0 * k, y0 * k, x1 * k - 1, y1 * k - 1], fill=255)
        return self._done(img)

    def cut(self, x0, y0, x1, y1, c):
        """A rectangle with its corners cut off `c` saved px along each edge: the shape of
        the interface's plates, buttons and cards."""
        return self.poly(cut_points(x0, y0, x1, y1, c))

    def poly(self, pts):
        img, d, k = self._canvas()
        d.polygon([(x * k, y * k) for x, y in pts], fill=255)
        return self._done(img)

    def polys(self, many):
        img, d, k = self._canvas()
        for pts in many:
            d.polygon([(x * k, y * k) for x, y in pts], fill=255)
        return self._done(img)

    def ellipse(self, cx, cy, rx, ry=None):
        ry = rx if ry is None else ry
        img, d, k = self._canvas()
        d.ellipse([(cx - rx) * k, (cy - ry) * k, (cx + rx) * k, (cy + ry) * k], fill=255)
        return self._done(img)

    def ellipses(self, many):
        img, d, k = self._canvas()
        for cx, cy, rx, ry in many:
            d.ellipse([(cx - rx) * k, (cy - ry) * k, (cx + rx) * k, (cy + ry) * k], fill=255)
        return self._done(img)

    def line(self, pts, width, closed=False):
        img, d, k = self._canvas()
        p = [(x * k, y * k) for x, y in pts]
        if closed:
            p = p + [p[0]]
        d.line(p, fill=255, width=max(1, int(round(width * k))), joint="curve")
        r = width * k / 2
        for x, y in (p if not closed else p[:-1]):
            d.ellipse([x - r, y - r, x + r, y + r], fill=255)
        return self._done(img)

    def lines(self, many, width):
        img, d, k = self._canvas()
        for pts in many:
            p = [(x * k, y * k) for x, y in pts]
            d.line(p, fill=255, width=max(1, int(round(width * k))), joint="curve")
            r = width * k / 2
            for x, y in (p[0], p[-1]):
                d.ellipse([x - r, y - r, x + r, y + r], fill=255)
        return self._done(img)

    def ring(self, cx, cy, r_out, r_in):
        return np.clip(self.ellipse(cx, cy, r_out) - self.ellipse(cx, cy, r_in), 0, 1)

    def frame(self, x0, y0, x1, y1, width, r=0):
        """A rectangular band `width` wide just inside the box."""
        inner_r = max(0, r - width)
        return np.clip(self.rect(x0, y0, x1, y1, r) - self.rect(x0 + width, y0 + width, x1 - width, y1 - width, inner_r), 0, 1)

    def glyph(self, name, cx, cy, size, rot=0.0, flip=False):
        """A glyph of tools/ui/glyphs.json, `size` saved px square around (cx, cy)."""
        return G.place(name, self.W, self.H, cx * SS, cy * SS, size * SS, rot, flip)

    # height

    def dist(self, mask):
        """Distance from each covered pixel to the uncovered, in saved pixels."""
        return ndimage.distance_transform_edt(mask > 0.5).astype(np.float32) / SS

    def bevel(self, mask, width, height, profile="round", dist=None):
        d = self.dist(mask) if dist is None else dist
        t = np.clip(d / max(width, 1e-3), 0, 1)
        if profile == "round":
            p = np.sqrt(1 - (1 - t) ** 2)
        elif profile == "cove":
            p = 1 - np.sqrt(np.clip(1 - t ** 2, 0, 1))
        elif profile == "smooth":
            p = t * t * (3 - 2 * t)
        else:
            p = t
        return p * height * SS * (mask > 0.02)

    def dome(self, mask, height):
        d = self.dist(mask)
        m = d.max() if d.max() > 0 else 1
        return np.sqrt(np.clip(1 - (1 - d / m) ** 2, 0, 1)) * height * SS

    def add(self, mat, mask, height=None, raise_by=0.0, wear=1.0):
        """Lays a material over the piece. `height` (working-pixel field) is added to the
        surface where the mask covers; `raise_by` lifts the whole layer (saved px); `wear`
        scales how far it wears through (a thin fillet is all edge, and would wear away)."""
        h = np.zeros_like(self.hf) if height is None else height
        self.hf += (h + raise_by * SS) * mask
        self.wear = self.wear * (1 - mask) + wear * mask
        self.layers.append((mat, mask))

    def lift(self, mask, height):
        self.hf += height * mask

    def level(self, mask, height=0.0):
        """Flattens the surface under a mask to `height` saved px, so that what is laid there
        next does not carry the shape of what lies under it."""
        self.hf = self.hf * (1 - mask) + height * SS * mask

    def engrave(self, mask, depth=1.2, width=1.5, dirt=0.75):
        """A cut groove: lowers the surface and fills it with old black wash."""
        self.hf -= self.bevel(mask, width / 2, depth, "linear") + depth * SS * 0.35 * mask
        self.dirt = np.maximum(self.dirt, mask * dirt)

    def hammer(self, mask, amount=0.6, scale=0.08, seed=None):
        """Hammered metal: small dents."""
        n = self.noise(beta=2.6, seed=self.seed * 7 + (seed or 3))
        self.hf += (n - 0.5) * amount * SS * mask

    def scratches(self, mask, count=40, length=(6, 30), depth=0.25):
        img, d, k = self._canvas()
        for _ in range(count):
            x, y = self.rng.uniform(0, self.w), self.rng.uniform(0, self.h)
            a = self.rng.uniform(-0.6, 0.6) + (0 if self.rng.random() < 0.7 else math.pi / 2)
            L = self.rng.uniform(*length)
            d.line([(x * k, y * k), ((x + math.cos(a) * L) * k, (y + math.sin(a) * L) * k)], fill=255, width=1)
        m = self._done(img) * mask
        self.hf -= m * depth * SS
        self.dirt = np.maximum(self.dirt, m * 0.25)

    def cracks(self, mask, count=3, length=(8, 22), depth=0.5, seed=0):
        """Fine cracks wandering over a surface (old bone, enamel)."""
        rng = np.random.default_rng(self.seed * 31 + seed)
        ys, xs = np.nonzero(mask > 0.6)
        if len(xs) == 0:
            return
        many = []
        for _ in range(count):
            i = rng.integers(len(xs))
            x, y = xs[i] / SS, ys[i] / SS
            a = rng.uniform(0, math.tau)
            pts = [(x, y)]
            for _ in range(int(rng.uniform(*length) / 3)):
                a += rng.uniform(-0.7, 0.7)
                x, y = x + math.cos(a) * 3, y + math.sin(a) * 3
                pts.append((x, y))
            many.append(pts)
        m = self.lines(many, 0.7) * mask
        self.hf -= m * depth * SS
        self.dirt = np.maximum(self.dirt, m * 0.7)

    def paint(self, rgb, mask):
        """Flat colour over the lit result (ink, enamel shadows, glow cores)."""
        self.flat.append((np.broadcast_to(np.asarray(rgb, np.float32), (self.H, self.W, 3)), mask))

    def add_glow(self, mask, colour, radius=6, strength=1.0):
        g = ndimage.gaussian_filter(mask, radius * SS) if radius > 0 else mask
        self.glow += g[..., None] * hexc(colour) * strength

    def lit(self, mask, colour, radius=3, strength=1.0, core=0.9):
        """Something that burns: a hot core painted over the metal and its light round it."""
        c = hexc(colour)
        self.paint(tuple(np.clip(c * 0.55 + 0.5, 0, 1)), mask * core)
        self.add_glow(mask, colour, radius=radius, strength=strength)

    def noise(self, beta=2.0, seed=0, blur=None):
        if self.period is None:
            return periodic_noise(self.H, self.W, beta, seed, blur)
        pw = self.period[0] * SS
        ph = self.period[1] * SS
        n = periodic_noise(ph, pw, beta, seed, blur)
        ox, oy = self.origin[0] * SS, self.origin[1] * SS
        reps_y = self.H // ph + 2
        reps_x = self.W // pw + 2
        big = np.tile(n, (reps_y, reps_x))
        sy = (-oy) % ph
        sx = (-ox) % pw
        return big[sy:sy + self.H, sx:sx + self.W]

    # light

    def _cast(self, hf, reach=26):
        """How much of the key light each point loses to something taller standing between
        it and the light (0 lit, 1 in shadow)."""
        sh = np.zeros_like(hf)
        d = 1.5
        while d <= reach:
            there = ndimage.shift(hf, (-_KEY_DIR[1] * d, -_KEY_DIR[0] * d), order=1, mode="nearest")
            sh = np.maximum(sh, np.clip((there - hf - d * _KEY_RISE) / (0.7 * SS), 0, 1))
            d += 2.0
        return ndimage.gaussian_filter(sh, 0.7 * SS)

    def render(self, shadow=(1.5, 2.5, 3.0, 0.6), relief=1.0, glow_under=None, cast=True, wear=1.0):
        hf = self.hf * relief
        H, W = self.H, self.W
        mott = self.noise(beta=2.2, seed=self.seed * 13 + 1)
        fine = self.noise(beta=0.6, seed=self.seed * 17 + 2)
        chip = self.noise(beta=1.5, seed=self.seed * 19 + 3)
        speck = self.noise(beta=1.0, seed=self.seed * 23 + 4)
        stain = self.noise(beta=2.8, seed=self.seed * 29 + 5)
        runs = self.noise(beta=1.0, seed=self.seed * 37 + 6, blur=(9 * SS, 0.5 * SS))
        runs = np.clip((runs - runs.mean()) / (runs.std() + 1e-6) * 0.5 + 0.5, 0, 1)
        # which material lies on top where, and how much it pits and wears there
        pits_amt = np.zeros((H, W), np.float32)
        for name, mask in self.layers:
            pits_amt = pits_amt * (1 - mask) + material(name).get("pits", 0.0) * mask
        pit = np.clip((speck - 0.74) * 7.0, 0, 1)
        hf = hf - pit * pits_amt * 0.55 * SS
        gy, gx = np.gradient(hf)
        n = np.dstack([-gx, -gy, np.ones_like(hf)])
        n /= np.linalg.norm(n, axis=2, keepdims=True)
        ndl = n @ KEY
        nh = np.clip(n @ HALF, 0, 1)
        nb = np.clip(n @ BOUNCE - 0.35, 0, 1) / 0.65
        near = ndimage.gaussian_filter(hf, 2.5 * SS)
        cav = np.clip((near - hf) / (2.2 * SS), 0, 1)
        cav_wide = np.clip((ndimage.gaussian_filter(hf, 7.0 * SS) - hf) / (6.0 * SS), 0, 1)
        # edges and ridges stand above what is round them: there the metal is worn
        ridge = np.clip((ndimage.gaussian_filter(hf, 0.6 * SS) - near) / (0.55 * SS), 0, 1)
        # ... in patches: here an edge is rubbed bare, there it still has its black
        patch = np.clip((self.noise(beta=2.3, seed=self.seed * 41 + 7) - 0.36) * 3.0, 0, 1)
        worn = np.clip(ridge * 2.4 * (0.3 + 1.4 * chip) - 0.28, 0, 1) * (0.22 + 0.78 * patch)
        worn = np.maximum(worn, np.clip((chip * speck - 0.42) * 6.0, 0, 1) * 0.3) * wear * self.wear
        sh = self._cast(hf) if cast else np.zeros_like(hf)
        lit = 1.0 - sh
        t_base = 0.56 + 0.95 * (ndl - KEY[2]) - 0.2 * sh
        occl = (1 - 0.6 * cav) * (1 - 0.4 * cav_wide) * (1 - 0.22 * sh)
        rgb = np.zeros((H, W, 3), np.float32)
        alpha = np.zeros((H, W), np.float32)
        for name, mask in self.layers:
            ys, xs = np.nonzero(mask > 0.003)
            if len(xs) == 0:
                continue
            s = (slice(ys.min(), ys.max() + 1), slice(xs.min(), xs.max() + 1))
            m = material(name)
            t = t_base[s] + (mott[s] - 0.5) * m["mottle"]
            col = ramp(t, m["ramp"])
            col = col + (fine[s][..., None] - 0.5) * m["grain"] * 2
            if m.get("stain"):
                dark = np.clip((stain[s] - 0.45) * 2.2, 0, 1) * 0.55 * m["stain"]
                dark = dark + np.clip((runs[s] - 0.6) * 2.5, 0, 1) * 0.45 * m.get("runs", m["stain"])
                col = col * (1 - dark)[..., None]
            col = col + (nh[s] ** m["shin"] * m["spec"] * lit[s])[..., None] * hexc(m["spec_col"])
            col = col + (nb[s] ** 2 * m["bounce"] * 0.5)[..., None] * hexc(m["bounce_col"])
            if "patina" in m:
                pc, amount, thr = m["patina"]
                blot = np.clip((mott[s] - thr) * 6.0 + (fine[s] - 0.5) * 0.8, 0, 1) * amount
                rust = col * 0.35 + hexc(pc) * (0.35 + 0.65 * np.clip(t, 0, 1))[..., None] * 0.55
                col = col * (1 - blot[..., None]) + rust * blot[..., None]
            if "grime" in m:
                gc, ga = m["grime"]
                g = np.clip(cav[s] * 1.5 + cav_wide[s] * 0.9 + pit[s] * 0.8 + (mott[s] - 0.6) * 0.5, 0, 1) * ga
                col = col * (1 - g[..., None]) + hexc(gc) * (g * (0.35 + 0.65 * np.clip(t, 0, 1)))[..., None]
            if "wear" in m:
                wm = MATERIALS[LIVERY.get(m["wear"][0], m["wear"][0])]
                w = np.clip(worn[s] * m["wear"][1], 0, 1)
                bare = ramp(t + 0.04, wm["ramp"]) + (nh[s] ** wm["shin"] * wm["spec"] * lit[s])[..., None] * hexc(wm["spec_col"])
                col = col * (1 - w[..., None]) + bare * w[..., None]
            col = col * occl[s][..., None]
            mk = mask[s][..., None]
            rgb[s] = rgb[s] * (1 - mk) + col * mk
            alpha[s] = alpha[s] * (1 - mask[s]) + mask[s]
        rgb = rgb * (1 - self.dirt[..., None] * 0.85)
        for col, mask in self.flat:
            mk = mask[..., None]
            rgb = rgb * (1 - mk) + col * mk
            alpha = np.maximum(alpha, mask)
        rgb = rgb + self.glow
        if glow_under is not None:
            # light that spills outside the piece (ember halo), kept as its own alpha
            colour, radius, strength = glow_under
            halo = ndimage.gaussian_filter(alpha, radius * SS) * strength
            hc = hexc(colour)
            out_a = alpha + halo * (1 - alpha)
            rgb = (rgb * alpha[..., None] + hc * (halo * (1 - alpha))[..., None]) / np.maximum(out_a, 1e-6)[..., None]
            alpha = out_a
        if shadow:
            dx, dy, blur, strength = shadow
            sh2 = ndimage.shift(alpha, (dy * SS, dx * SS), order=1, mode="constant")
            sh2 = ndimage.gaussian_filter(sh2, blur * SS) * strength
            out_a = alpha + sh2 * (1 - alpha)
            rgb = rgb * (alpha / np.maximum(out_a, 1e-6))[..., None]
            alpha = out_a
        return to_image(rgb, alpha, self.w, self.h)


def cut_points(x0, y0, x1, y1, c):
    """The corners of a rectangle with its corners cut off."""
    return [(x0 + c, y0), (x1 - c, y0), (x1, y0 + c), (x1, y1 - c), (x1 - c, y1), (x0 + c, y1), (x0, y1 - c), (x0, y0 + c)]


def to_image(rgb, alpha, w, h):
    rgb = np.clip(rgb, 0, 1)
    a = np.clip(alpha, 0, 1)
    pre = np.dstack([rgb * a[..., None], a])
    img = Image.fromarray((pre * 255 + 0.5).astype(np.uint8), "RGBa")
    img = img.resize((w, h), Image.LANCZOS)
    return img.convert("RGBA")


def save(img, name, margin=None, expand=None, content=None):
    """Saves assets/ui/<name>.png. Margins are in layout pixels (half the saved size)."""
    path = os.path.join(OUT, name + ".png")
    os.makedirs(os.path.dirname(path), exist_ok=True)
    img.save(path, optimize=True)
    if margin is not None:
        SLICES[name] = {"margin": list(margin), "expand": list(expand or [0, 0, 0, 0]),
                        "content": list(content or margin)}
    MADE.append(name)
    return img


MADE = []
