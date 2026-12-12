#!/usr/bin/env python3
"""The UI forge: draws the interface as lit, engraved metal (decision 0017).

Every frame, button, bar, slot, ornament and interface icon in assets/ui/ is made here,
so the interface matches the painted art: blackened iron, engraved gold and ember
light, lit from the top left like the paintings (docs/ui-design.md).

Each piece is drawn as flat shapes, turned into a height field, lit (warm key light
from the top left, ember glow bouncing up from below), shaded by material and saved at
twice the game's layout size, so it stays sharp on large screens. The game draws them
at half size (scripts/ui/forged_box.gd, UIKit.piece).

This file is the toolkit; tools/ui/make_ui.py draws the pieces with it. Seeded and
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


KEY = unit([-0.55, -0.72, 0.62])      # warm key light from the top left (x right, y down, z out)
BOUNCE = unit([0.3, 0.85, 0.42])      # ember glow from below
HALF = unit(KEY + np.array([0, 0, 1], np.float32))


def ramp(t, stops):
    t = np.clip(t, 0.0, 1.0)
    pos = np.array([p for p, _ in stops], np.float32)
    cols = np.stack([hexc(c) for _, c in stops])
    return np.stack([np.interp(t, pos, cols[:, k]) for k in range(3)], -1).astype(np.float32)


# ramp: colour by how much a surface turns to the key light (0 away, 0.56 flat, 1 into it)
MATERIALS = {
    "gold": dict(ramp=[(0.0, "#140b02"), (0.2, "#3e2709"), (0.42, "#8a5f1e"), (0.56, "#b88a3a"), (0.7, "#d9b05a"),
                       (0.84, "#f2d184"), (0.94, "#fff0c2"), (1.0, "#fffbe8")],
                 spec=0.85, shin=26, spec_col="#fff2cc", bounce=0.9, bounce_col="#ff7a1e", mottle=0.16, grain=0.018),
    "bronze": dict(ramp=[(0.0, "#0c0805"), (0.25, "#2a1d10"), (0.5, "#5a4226"), (0.62, "#74573a"), (0.8, "#a68456"),
                         (1.0, "#e0c48e")],
                   spec=0.45, shin=18, spec_col="#f0d8a8", bounce=0.6, bounce_col="#ff7a1e", mottle=0.2, grain=0.02),
    "iron": dict(ramp=[(0.0, "#020101"), (0.3, "#090706"), (0.5, "#13100d"), (0.6, "#1b1713"), (0.74, "#2b241d"),
                       (0.88, "#4a3f33"), (1.0, "#857563")],
                 spec=0.3, shin=14, spec_col="#d8c4a4", bounce=0.45, bounce_col="#ff6a18", mottle=0.2, grain=0.012),
    "well": dict(ramp=[(0.0, "#010101"), (0.4, "#060505"), (0.56, "#0c0a08"), (0.75, "#18140f"), (1.0, "#3a3127")],
                 spec=0.1, shin=10, spec_col="#c8b090", bounce=0.2, bounce_col="#ff6a18", mottle=0.25, grain=0.025),
    "lacquer": dict(ramp=[(0.0, "#040101"), (0.35, "#140303"), (0.5, "#260606"), (0.56, "#320808"), (0.72, "#5a0e0c"),
                          (0.88, "#a02a1a"), (1.0, "#ffb08a")],
                    spec=0.9, shin=34, spec_col="#ffd8c0", bounce=0.7, bounce_col="#ff6a10", mottle=0.12, grain=0.008),
    "velvet": dict(ramp=[(0.0, "#050404"), (0.5, "#0f0c0a"), (0.56, "#13100d"), (0.8, "#1c1814"), (1.0, "#2a241e")],
                   spec=0.0, shin=4, spec_col="#000000", bounce=0.1, bounce_col="#ff6a18", mottle=0.3, grain=0.03),
    "steel": dict(ramp=[(0.0, "#020306"), (0.3, "#0c1220"), (0.5, "#223252"), (0.62, "#33507a"), (0.8, "#6a8cb8"),
                        (1.0, "#dfe9ff")],
                  spec=0.9, shin=30, spec_col="#e8f0ff", bounce=0.5, bounce_col="#ff7a1e", mottle=0.15, grain=0.02),
    "ruby": dict(ramp=[(0.0, "#100101"), (0.35, "#3a0505"), (0.56, "#7a0d0b"), (0.75, "#b51d16"), (0.9, "#ff5a3a"),
                       (1.0, "#ffd0b0")],
                 spec=1.2, shin=60, spec_col="#fff4e8", bounce=0.6, bounce_col="#ff9a30", mottle=0.05, grain=0.0),
    "sapphire": dict(ramp=[(0.0, "#010210"), (0.35, "#06123a"), (0.56, "#11307a"), (0.75, "#2a5ac0"), (0.9, "#7ab0ff"),
                           (1.0, "#e8f2ff")],
                     spec=1.2, shin=60, spec_col="#ffffff", bounce=0.4, bounce_col="#ff9a30", mottle=0.05, grain=0.0),
    "emerald": dict(ramp=[(0.0, "#010801"), (0.35, "#08260a"), (0.56, "#1c5a1a"), (0.75, "#3e8f2c"), (0.9, "#a8e070"),
                          (1.0, "#f0ffe0")],
                    spec=1.2, shin=60, spec_col="#ffffff", bounce=0.4, bounce_col="#ff9a30", mottle=0.05, grain=0.0),
    "garnet": dict(ramp=[(0.0, "#0a0102"), (0.35, "#2a050a"), (0.56, "#5a0f1a"), (0.75, "#8c1f2c"), (0.9, "#e0506a"),
                         (1.0, "#ffd8e0")],
                   spec=1.2, shin=60, spec_col="#fff0f0", bounce=0.5, bounce_col="#ff9a30", mottle=0.05, grain=0.0),
    "amber": dict(ramp=[(0.0, "#120500"), (0.35, "#4a1800"), (0.56, "#a04000"), (0.75, "#e87a10"), (0.9, "#ffc860"),
                        (1.0, "#fff4d0")],
                  spec=1.1, shin=50, spec_col="#fffbe8", bounce=0.6, bounce_col="#ffb040", mottle=0.05, grain=0.0),
    "parchment": dict(ramp=[(0.0, "#3a2614"), (0.4, "#a07c4e"), (0.56, "#d4bd8e"), (0.75, "#e6d4a8"), (1.0, "#f6ecd0")],
                      spec=0.05, shin=6, spec_col="#ffffff", bounce=0.1, bounce_col="#ff8a30", mottle=0.16, grain=0.03),
    "wax": dict(ramp=[(0.0, "#120101"), (0.35, "#3e0606"), (0.56, "#6e0d0c"), (0.75, "#9a1a16"), (0.9, "#d85040"),
                      (1.0, "#ffc0a8")],
                spec=0.9, shin=40, spec_col="#ffe8e0", bounce=0.4, bounce_col="#ff8a30", mottle=0.12, grain=0.01),
    "bone": dict(ramp=[(0.0, "#100c08"), (0.3, "#3a3024"), (0.5, "#7c6c54"), (0.62, "#a8977a"), (0.8, "#d4c6a6"),
                       (1.0, "#fbf4e2")],
                 spec=0.35, shin=16, spec_col="#fff8ea", bounce=0.5, bounce_col="#ff8a30", mottle=0.2, grain=0.02),
    # yellowed tooth and tusk (the Orks' teef)
    "ivory": dict(ramp=[(0.0, "#140c04"), (0.3, "#4a3618"), (0.5, "#8e7444"), (0.62, "#b89c62"), (0.8, "#e0cc94"),
                        (1.0, "#fff6d8")],
                  spec=0.4, shin=18, spec_col="#fff8e0", bounce=0.5, bounce_col="#ff8a30", mottle=0.25, grain=0.025),
    # near-white enamel, made to be tinted in the game (bar fills): white times the tint is the tint
    "pearl": dict(ramp=[(0.0, "#3a3836"), (0.3, "#8e8a84"), (0.5, "#cfcac2"), (0.62, "#e4e0d8"), (0.8, "#f4f1ec"),
                        (1.0, "#ffffff")],
                  spec=0.5, shin=22, spec_col="#ffffff", bounce=0.15, bounce_col="#ffd0a0", mottle=0.06, grain=0.01),
    # --- the liveries' own metals (see LIVERIES below) ---
    # Sororitas: black lacquered plate, as their power armour
    "jet": dict(ramp=[(0.0, "#000000"), (0.3, "#040405"), (0.5, "#09090b"), (0.6, "#0f0f12"), (0.75, "#1d1d23"),
                      (0.9, "#45454f"), (1.0, "#d8d8e4")],
                spec=1.05, shin=42, spec_col="#f4f2ff", bounce=0.3, bounce_col="#ff7a2a", mottle=0.06, grain=0.006),
    "velvet_jet": dict(ramp=[(0.0, "#030303"), (0.5, "#08080a"), (0.56, "#0b0b0d"), (0.8, "#131317"), (1.0, "#202026")],
                       spec=0.0, shin=4, spec_col="#000000", bounce=0.08, bounce_col="#ff7a2a", mottle=0.22, grain=0.025),
    "well_jet": dict(ramp=[(0.0, "#000000"), (0.4, "#040405"), (0.56, "#08080a"), (0.75, "#121216"), (1.0, "#2c2c34")],
                     spec=0.1, shin=10, spec_col="#c8c8d8", bounce=0.15, bounce_col="#ff7a2a", mottle=0.2, grain=0.02),
    # Space Marines: blue ceramite, silver trim
    "ceramite": dict(ramp=[(0.0, "#010207"), (0.3, "#040a18"), (0.5, "#0a1630"), (0.6, "#102142"), (0.75, "#1b3564"),
                           (0.9, "#3a5c94"), (1.0, "#b4ccf4")],
                     spec=0.75, shin=28, spec_col="#e4eeff", bounce=0.3, bounce_col="#ff7a1e", mottle=0.12, grain=0.012),
    "velvet_navy": dict(ramp=[(0.0, "#020306"), (0.5, "#050912"), (0.56, "#070c17"), (0.8, "#0d1426"), (1.0, "#172038")],
                        spec=0.0, shin=4, spec_col="#000000", bounce=0.08, bounce_col="#ff7a1e", mottle=0.22, grain=0.025),
    "well_navy": dict(ramp=[(0.0, "#000102"), (0.4, "#03060c"), (0.56, "#060b16"), (0.75, "#0e1628"), (1.0, "#24324e")],
                      spec=0.1, shin=10, spec_col="#b8c8e8", bounce=0.15, bounce_col="#ff7a1e", mottle=0.2, grain=0.02),
    "silver": dict(ramp=[(0.0, "#08090b"), (0.25, "#24272d"), (0.45, "#4c535e"), (0.56, "#6a727e"), (0.7, "#939ba8"),
                         (0.84, "#c4cad4"), (1.0, "#fbfcff")],
                   spec=0.9, shin=30, spec_col="#ffffff", bounce=0.5, bounce_col="#ff7a1e", mottle=0.12, grain=0.016),
    # Orks: rusted scrap plate, yellowed brass and hazard paint
    # dark gunmetal scrap with blotches of rust (the patina: colour, how much, how blotchy)
    "rust": dict(ramp=[(0.0, "#030303"), (0.3, "#0c0b0a"), (0.5, "#1a1816"), (0.6, "#24211e"), (0.75, "#3a3530"),
                       (0.9, "#645c54"), (1.0, "#b4aca0")],
                 spec=0.3, shin=12, spec_col="#f0e0c8", bounce=0.4, bounce_col="#ff7a1e", mottle=0.3, grain=0.03,
                 patina=("#c4561c", 0.8, 0.52)),
    "lacquer_green": dict(ramp=[(0.0, "#010401"), (0.35, "#061206"), (0.5, "#0c200c"), (0.56, "#102a10"), (0.72, "#1e4a1a"),
                                (0.88, "#4a8a34"), (1.0, "#d8ffb0")],
                          spec=0.9, shin=34, spec_col="#f0ffe0", bounce=0.6, bounce_col="#ff7a1e", mottle=0.14, grain=0.01),
    "velvet_rust": dict(ramp=[(0.0, "#040403"), (0.5, "#0b0a07"), (0.56, "#0f0d09"), (0.8, "#17140e"), (1.0, "#262017")],
                        spec=0.0, shin=4, spec_col="#000000", bounce=0.1, bounce_col="#ff7a1e", mottle=0.38, grain=0.035),
    "well_rust": dict(ramp=[(0.0, "#020100"), (0.4, "#070503"), (0.56, "#0d0a06"), (0.75, "#1a140c"), (1.0, "#3a2c1c")],
                      spec=0.1, shin=10, spec_col="#d0b090", bounce=0.2, bounce_col="#ff7a1e", mottle=0.3, grain=0.03),
    "brass": dict(ramp=[(0.0, "#0e0b02"), (0.2, "#2e2508"), (0.42, "#665214"), (0.56, "#8c7424"), (0.7, "#ad953c"),
                        (0.84, "#d4be6c"), (0.94, "#f0e2a4"), (1.0, "#fffbe0")],
                  spec=0.6, shin=18, spec_col="#fff4c8", bounce=0.8, bounce_col="#ff7a1e", mottle=0.3, grain=0.03),
    "hazard": dict(ramp=[(0.0, "#120c00"), (0.3, "#3e2e00"), (0.5, "#8a6800"), (0.6, "#b48a0c"), (0.75, "#dcb02a"),
                         (0.9, "#f6d462"), (1.0, "#fff2bc")],
                   spec=0.45, shin=18, spec_col="#fff8e0", bounce=0.5, bounce_col="#ff7a1e", mottle=0.25, grain=0.04),
    # Chaos: blackened iron and darkened brass
    "blackiron": dict(ramp=[(0.0, "#000000"), (0.3, "#050303"), (0.5, "#0a0606"), (0.6, "#100a09"), (0.75, "#1e1413"),
                            (0.9, "#3e2b27"), (1.0, "#8a665c")],
                      spec=0.5, shin=16, spec_col="#ffc8b4", bounce=0.5, bounce_col="#ff4a18", mottle=0.18, grain=0.012),
    "velvet_oxblood": dict(ramp=[(0.0, "#030102"), (0.5, "#080304"), (0.56, "#0a0405"), (0.8, "#110607"), (1.0, "#1c0a0b")],
                           spec=0.0, shin=4, spec_col="#000000", bounce=0.1, bounce_col="#ff4a18", mottle=0.3, grain=0.03),
    "well_oxblood": dict(ramp=[(0.0, "#010000"), (0.4, "#060203"), (0.56, "#0b0405"), (0.75, "#18090a"), (1.0, "#361718")],
                         spec=0.1, shin=10, spec_col="#e0a8a0", bounce=0.2, bounce_col="#ff4a18", mottle=0.25, grain=0.025),
    "darkbrass": dict(ramp=[(0.0, "#0a0603"), (0.2, "#24160a"), (0.42, "#4e3416"), (0.56, "#6e4c22"), (0.7, "#94703a"),
                            (0.84, "#c09a5c"), (0.94, "#e8cc94"), (1.0, "#fff0d0")],
                      spec=0.75, shin=22, spec_col="#ffe0b8", bounce=0.9, bounce_col="#ff4a18", mottle=0.2, grain=0.02),
    "lacquer_blue": dict(ramp=[(0.0, "#010208"), (0.35, "#030b24"), (0.5, "#06153e"), (0.56, "#0a1c52"), (0.72, "#173a8a"),
                               (0.88, "#3c6cd0"), (1.0, "#c4dcff")],
                         spec=0.9, shin=34, spec_col="#e0ecff", bounce=0.6, bounce_col="#ff7a1e", mottle=0.12, grain=0.008),
    "lacquer_black": dict(ramp=[(0.0, "#000000"), (0.35, "#060405"), (0.5, "#0e0a0b"), (0.56, "#140e0f"), (0.72, "#2a1c1c"),
                                (0.88, "#6a3a30"), (1.0, "#ffb08a")],
                          spec=0.95, shin=36, spec_col="#ffd8c0", bounce=0.7, bounce_col="#ff4a10", mottle=0.1, grain=0.008),
    # --- the sub-factions' colours ---
    "ceramite_red": dict(ramp=[(0.0, "#060101"), (0.3, "#1a0304"), (0.5, "#320708"), (0.6, "#450b0c"), (0.75, "#6a1414"),
                               (0.9, "#a43226"), (1.0, "#f0b098")],
                         spec=0.75, shin=28, spec_col="#ffe4d8", bounce=0.3, bounce_col="#ff7a1e", mottle=0.12, grain=0.012),
    "ceramite_grey": dict(ramp=[(0.0, "#030405"), (0.3, "#0e1216"), (0.5, "#1e262e"), (0.6, "#2a343e"), (0.75, "#42505e"),
                                (0.9, "#6e8090"), (1.0, "#d0dce8")],
                          spec=0.7, shin=26, spec_col="#eef4ff", bounce=0.3, bounce_col="#ff7a1e", mottle=0.14, grain=0.014),
    "ceramite_white": dict(ramp=[(0.0, "#0e0d0b"), (0.3, "#3a3732"), (0.5, "#76716a"), (0.6, "#948f86"), (0.75, "#b8b3a8"),
                                 (0.9, "#dcd8ce"), (1.0, "#fffdf6")],
                           spec=0.6, shin=26, spec_col="#ffffff", bounce=0.3, bounce_col="#ff7a1e", mottle=0.1, grain=0.012),
    "gunsilver": dict(ramp=[(0.0, "#050607"), (0.3, "#191c20"), (0.5, "#33383f"), (0.6, "#454b54"), (0.75, "#6a727c"),
                            (0.9, "#a6aeb8"), (1.0, "#f4f8ff")],
                      spec=1.0, shin=34, spec_col="#ffffff", bounce=0.4, bounce_col="#ff7a1e", mottle=0.1, grain=0.012),
    "rotgreen": dict(ramp=[(0.0, "#030401"), (0.3, "#0e1206"), (0.5, "#1e260c"), (0.6, "#2a3410"), (0.75, "#46521c"),
                           (0.9, "#7a8436"), (1.0, "#d0d490")],
                     spec=0.3, shin=12, spec_col="#f0f0c0", bounce=0.4, bounce_col="#ff7a1e", mottle=0.4, grain=0.035,
                     patina=("#8a6a24", 0.6, 0.55)),
    "warp_purple": dict(ramp=[(0.0, "#040106"), (0.3, "#120418"), (0.5, "#240a30"), (0.6, "#321042"), (0.75, "#4e1c66"),
                              (0.9, "#8a46a6"), (1.0, "#f0c8ff")],
                        spec=0.85, shin=32, spec_col="#ffe8ff", bounce=0.4, bounce_col="#ff5a8a", mottle=0.12, grain=0.01),
    "velvet_green": dict(ramp=[(0.0, "#020301"), (0.5, "#070a04"), (0.56, "#090d05"), (0.8, "#0f1409"), (1.0, "#1a2210")],
                         spec=0.0, shin=4, spec_col="#000000", bounce=0.1, bounce_col="#ff7a1e", mottle=0.35, grain=0.03),
    "velvet_purple": dict(ramp=[(0.0, "#030104"), (0.5, "#08040b"), (0.56, "#0b050f"), (0.8, "#120818"), (1.0, "#1e0e28")],
                          spec=0.0, shin=4, spec_col="#000000", bounce=0.1, bounce_col="#ff5a8a", mottle=0.25, grain=0.025),
    "amethyst": dict(ramp=[(0.0, "#080110"), (0.35, "#26073a"), (0.56, "#55167a"), (0.75, "#8a34b8"), (0.9, "#d08af0"),
                           (1.0, "#fbe8ff")],
                     spec=1.2, shin=60, spec_col="#ffffff", bounce=0.4, bounce_col="#ff9a30", mottle=0.05, grain=0.0),
    "paint_red": dict(ramp=[(0.0, "#120202"), (0.3, "#3e0806"), (0.5, "#7a140c"), (0.6, "#9a1e12"), (0.75, "#c43a22"),
                            (0.9, "#e87a52"), (1.0, "#ffd0b8")],
                      spec=0.35, shin=16, spec_col="#fff0e0", bounce=0.4, bounce_col="#ff7a1e", mottle=0.25, grain=0.04),
    "paint_blue": dict(ramp=[(0.0, "#010310"), (0.3, "#061436"), (0.5, "#0e2a6a"), (0.6, "#16388a"), (0.75, "#2c58b8"),
                             (0.9, "#6a94e0"), (1.0, "#d8e8ff")],
                       spec=0.35, shin=16, spec_col="#f0f4ff", bounce=0.4, bounce_col="#ff7a1e", mottle=0.25, grain=0.04),
    "paint_white": dict(ramp=[(0.0, "#141210"), (0.3, "#4a4640"), (0.5, "#8e8a82"), (0.6, "#aaa69c"), (0.75, "#cac6ba"),
                              (0.9, "#e8e4da"), (1.0, "#ffffff")],
                        spec=0.3, shin=14, spec_col="#ffffff", bounce=0.3, bounce_col="#ff7a1e", mottle=0.22, grain=0.04),
    "paint_camo": dict(ramp=[(0.0, "#040501"), (0.3, "#151a08"), (0.5, "#2c3412"), (0.6, "#3a441a"), (0.75, "#56602c"),
                             (0.9, "#8a8e58"), (1.0, "#d8d8a8")],
                       spec=0.2, shin=10, spec_col="#f0f0d0", bounce=0.4, bounce_col="#ff7a1e", mottle=0.3, grain=0.04,
                       patina=("#6a4a28", 0.85, 0.5)),
}

# --- liveries (decision 0053) ------------------------------------------------------
# Each faction's interface is forged from its own metals: the same pieces, the same
# 9-slices, other materials and ornaments. make_ui.py sets LIVERY, FACTION and GLOW
# while it forges a faction's set into assets/ui/liveries/<faction>/.

LIVERIES = {
    # black lacquer and ivory under gold; red only on the seals and the one main button
    "sororitas": dict(mats={"iron": "jet", "velvet": "velvet_jet", "bronze": "bone", "well": "well_jet"},
                      glow="#ff8a3a", gem="ruby", primary="lacquer", trim="bone"),
    # blue ceramite with gold and silver; the main button blue lacquer
    "space_marines": dict(mats={"iron": "ceramite", "velvet": "velvet_navy", "bronze": "silver", "well": "well_navy"},
                          glow="#6aa8ff", gem="sapphire", primary="lacquer_blue"),
    # rusted scrap, brass and hazard paint; the main button hazard yellow
    "orks": dict(mats={"iron": "rust", "velvet": "velvet_rust", "gold": "brass", "bronze": "brass", "well": "well_rust"},
                 glow="#ffb428", gem="emerald", primary="lacquer_green"),
    # blackened iron and dark brass; the main button black lacquer lit red
    "chaos": dict(mats={"iron": "blackiron", "velvet": "velvet_oxblood", "gold": "darkbrass", "bronze": "darkbrass", "well": "well_oxblood"},
                  glow="#ff3a1a", gem="garnet", primary="lacquer_black"),
}
# Each sub-faction's colours over its faction's livery (Saša's pick B, 2026-12-12): the
# second metal, the stones, the band's material where the armour colour is the sub-faction's
# own (Space Marine Chapters, the Chaos gods, the Bloody Rose, the Argent Shroud, the Sacred
# Rose), and the Ork clans' paint. Colours as in docs/decisions/0053 (sources listed there).
SUBLIVERIES = {
    "sororitas": {
        "martyred_lady": dict(trim="bone", gem="ruby"),                       # black armour, dark red cloaks
        "valorous_heart": dict(trim="pearl", gem="ruby"),                     # black armour, black cloaks lined white
        "bloody_rose": dict(mats={"iron": "ceramite_red"}, trim="bone", gem="ruby"),        # blood red armour, black cloaks
        "argent_shroud": dict(mats={"iron": "gunsilver"}, trim="pearl", gem="ruby"),        # silver armour, white cloaks lined red
        "sacred_rose": dict(mats={"iron": "ceramite_white"}, dark_mats={"iron": "jet"}, dark_trim="pearl", trim="jet", gem="ruby"),       # white armour, black cloaks lined red
        "ebon_chalice": dict(trim="bone", gem="garnet"),                      # black armour, white cloaks lined red
    },
    "space_marines": {
        "ultramarines": dict(trim="pearl", gem="sapphire"),                   # blue, gold and white
        "blood_angels": dict(mats={"iron": "ceramite_red", "velvet": "velvet_jet", "well": "well_jet", "bronze": "jet"},
                             trim="jet", gem="ruby", primary="lacquer", glow="#ff6a2a"),   # red, gold and black
        "space_wolves": dict(mats={"iron": "ceramite_grey", "bronze": "bone"}, trim="bone", gem="amber"),  # blue-grey, pelts and fangs
        "white_scars": dict(mats={"iron": "ceramite_white", "velvet": "velvet_jet", "well": "well_jet"}, dark_mats={"iron": "jet"},
                            trim="lacquer", gem="ruby", primary="lacquer", glow="#ff6a2a"),  # white with red markings
    },
    "orks": {
        "goffs": dict(mats={"gold": "blackiron", "bronze": "blackiron"}, paint="checks", gem="ruby"),   # black, white checks, no bling
        "evil_sunz": dict(paint="paint_red", gem="ruby"),                     # red goes faster
        "bad_moons": dict(mats={"gold": "gold"}, paint="hazard", gem="amber"),  # yellow, and rich enough for gold
        "blood_axes": dict(paint="paint_camo", gem="emerald"),                # camouflage
        "deathskulls": dict(paint="paint_blue", gem="sapphire"),              # lucky blue
    },
    "chaos": {
        "undivided": dict(gem="garnet"),
        "khorne": dict(mats={"iron": "ceramite_red", "velvet": "velvet_jet"}, gem="ruby", glow="#ff3a1a"),     # blood red, black, brass
        "nurgle": dict(mats={"iron": "rotgreen", "velvet": "velvet_green", "gold": "bronze"}, gem="emerald", glow="#b8d040"),
        "tzeentch": dict(mats={"iron": "ceramite", "velvet": "velvet_navy", "gold": "gold"}, gem="sapphire", glow="#4aa0ff",
                         primary="lacquer_blue"),                              # blue and gold
        "slaanesh": dict(mats={"iron": "warp_purple", "velvet": "velvet_purple"}, gem="amethyst", glow="#ff5ac0"),
    },
}
PAINT = "hazard"    # the Orks' paint on corners and the main button's ends

LIVERY = {}         # material -> the faction's material while a livery is forged
FACTION = ""        # the faction being forged, "" for the shared look
GLOW = "#ff5a10"    # the light a lit button gives off
GEM = "ruby"        # the stone set in plaques and knots
PRIMARY = "lacquer"  # the face of the one main button
TRIM = "gold"       # the second metal: inner fillets and laurels
DARK_MATS = {}      # a white livery's materials for the pieces that carry words (make_ui.DARK_GROUPS)
DARK_TRIM = ""


def use_livery(faction, sub=""):
    """Forges the next pieces in `faction`'s livery ("" for the shared gilt and iron), in
    `sub`'s colours when given."""
    global FACTION, GLOW, GEM, PRIMARY, TRIM, PAINT, DARK_MATS, DARK_TRIM
    lv = dict(LIVERIES.get(faction, {}))
    sv = SUBLIVERIES.get(faction, {}).get(sub, {})
    mats = dict(lv.get("mats", {}))
    mats.update(sv.get("mats", {}))
    lv.update({k: v for k, v in sv.items() if k not in ("mats", "dark_mats", "dark_trim")})
    DARK_TRIM = sv.get("dark_trim", "")
    # a white livery keeps its bars, buttons, gauges and plaques dark, where words stand on them
    DARK_MATS = dict(mats, **sv.get("dark_mats", {})) if sv.get("dark_mats") else {}
    LIVERY.clear()
    LIVERY.update(mats)
    PAINT = lv.get("paint", "hazard")
    FACTION = faction if lv else ""
    GLOW = lv.get("glow", "#ff5a10")
    GEM = lv.get("gem", "ruby")
    PRIMARY = lv.get("primary", "lacquer")
    TRIM = lv.get("trim", "gold")


# --- noise --------------------------------------------------------------------


def periodic_noise(h, w, beta=2.0, seed=0):
    """Tileable fractal noise (period h x w), 0..1."""
    rng = np.random.default_rng(seed)
    fy = np.fft.fftfreq(h)[:, None]
    fx = np.fft.rfftfreq(w)[None, :]
    f = np.sqrt(fx ** 2 + fy ** 2)
    f[0, 0] = 1
    spec = (rng.standard_normal((h, w // 2 + 1)) + 1j * rng.standard_normal((h, w // 2 + 1))) / f ** (beta / 2)
    spec[0, 0] = 0
    n = np.fft.irfft2(spec, s=(h, w))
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

    def add(self, mat, mask, height=None, raise_by=0.0):
        """Lays a material over the piece. `height` (working-pixel field) is added to the
        surface where the mask covers; `raise_by` lifts the whole layer (saved px)."""
        h = np.zeros_like(self.hf) if height is None else height
        self.hf += (h + raise_by * SS) * mask
        self.layers.append((mat, mask))

    def lift(self, mask, height):
        self.hf += height * mask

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

    def paint(self, rgb, mask):
        """Flat colour over the lit result (ink, enamel shadows, glow cores)."""
        self.flat.append((np.broadcast_to(np.asarray(rgb, np.float32), (self.H, self.W, 3)), mask))

    def add_glow(self, mask, colour, radius=6, strength=1.0):
        g = ndimage.gaussian_filter(mask, radius * SS) if radius > 0 else mask
        self.glow += g[..., None] * hexc(colour) * strength

    def noise(self, beta=2.0, seed=0):
        if self.period is None:
            return periodic_noise(self.H, self.W, beta, seed)
        pw = self.period[0] * SS
        ph = self.period[1] * SS
        n = periodic_noise(ph, pw, beta, seed)
        ox, oy = self.origin[0] * SS, self.origin[1] * SS
        reps_y = self.H // ph + 2
        reps_x = self.W // pw + 2
        big = np.tile(n, (reps_y, reps_x))
        sy = (-oy) % ph
        sx = (-ox) % pw
        return big[sy:sy + self.H, sx:sx + self.W]

    # light

    def render(self, shadow=(1.5, 2.5, 3.0, 0.6), relief=1.0, glow_under=None):
        hf = self.hf * relief
        gy, gx = np.gradient(hf)
        n = np.dstack([-gx, -gy, np.ones_like(hf)])
        n /= np.linalg.norm(n, axis=2, keepdims=True)
        ndl = n @ KEY
        nh = np.clip(n @ HALF, 0, 1)
        nb = np.clip(n @ BOUNCE - 0.35, 0, 1) / 0.65
        cav = np.clip((ndimage.gaussian_filter(hf, 2.5 * SS) - hf) / (2.2 * SS), 0, 1)
        mott = self.noise(beta=2.2, seed=self.seed * 13 + 1)
        fine = self.noise(beta=0.6, seed=self.seed * 17 + 2)
        rgb = np.zeros((self.H, self.W, 3), np.float32)
        alpha = np.zeros((self.H, self.W), np.float32)
        for mat, mask in self.layers:
            m = MATERIALS[LIVERY.get(mat, mat)]
            t = 0.56 + 0.95 * (ndl - KEY[2]) + (mott - 0.5) * m["mottle"]
            col = ramp(t, m["ramp"])
            col = col + (fine[..., None] - 0.5) * m["grain"] * 2
            col = col + (nh ** m["shin"] * m["spec"])[..., None] * hexc(m["spec_col"])
            col = col + (nb ** 2 * m["bounce"] * 0.5)[..., None] * hexc(m["bounce_col"])
            col = col * (1 - 0.6 * cav)[..., None]
            if "patina" in m:
                pc, amount, thr = m["patina"]
                blot = np.clip((mott - thr) * 6.0 + (fine - 0.5) * 0.8, 0, 1) * amount
                rust = col * 0.35 + hexc(pc) * (0.35 + 0.65 * np.clip(t, 0, 1))[..., None] * 0.55
                col = col * (1 - blot[..., None]) + rust * blot[..., None]
            mk = mask[..., None]
            rgb = rgb * (1 - mk) + col * mk
            alpha = alpha * (1 - mask) + mask
        rgb = rgb * (1 - self.dirt[..., None] * 0.85)
        for col, mask in self.flat:
            mk = mask[..., None]
            rgb = rgb * (1 - mk) + col * mk
            alpha = np.maximum(alpha, mask)
        rgb = rgb + self.glow
        ga = np.clip(self.glow.max(axis=2), 0, 1)
        if glow_under is not None:
            # light that spills outside the piece (ember halo), kept as its own alpha
            colour, radius, strength = glow_under
            halo = ndimage.gaussian_filter(alpha, radius * SS) * strength
            hc = hexc(colour)
            out_a = alpha + halo * (1 - alpha)
            rgb = (rgb * alpha[..., None] + hc * (halo * (1 - alpha))[..., None]) / np.maximum(out_a, 1e-6)[..., None]
            alpha = out_a
        alpha = np.maximum(alpha, ga * 0)  # glow never adds coverage by itself
        if shadow:
            dx, dy, blur, strength = shadow
            sh = ndimage.shift(alpha, (dy * SS, dx * SS), order=1, mode="constant")
            sh = ndimage.gaussian_filter(sh, blur * SS) * strength
            out_a = alpha + sh * (1 - alpha)
            rgb = rgb * (alpha / np.maximum(out_a, 1e-6))[..., None]
            alpha = out_a
        return to_image(rgb, alpha, self.w, self.h)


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
