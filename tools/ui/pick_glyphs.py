#!/usr/bin/env python3
"""Copies the outlines the UI forge uses out of the game-icons.net set into tools/ui/glyphs.json.

The interface's icons, the skulls and wings on its frames, the mouse cursors and the badges of
powers nobody has painted yet (tools/art/badges.py) are forged from silhouettes drawn by the
artists of https://game-icons.net (CC BY 3.0; docs/credits-icons.md names them, and so does the
game's Credits). The whole set is 4,000 pictures; the repo keeps only the ones in WANTED below,
as SVG path data with each one's artist.

    curl -L -o /tmp/game-icons.json https://raw.githubusercontent.com/iconify/icon-sets/master/json/game-icons.json
    python3 tools/ui/pick_glyphs.py --set /tmp/game-icons.json      # adds what WANTED names and glyphs.json lacks
    python3 tools/ui/pick_glyphs.py --set /tmp/game-icons.json --credits docs/credits-icons.md

The set's file lists no artists, so each new glyph's artist is looked up in the artists'
folders of https://github.com/game-icons/icons (needs the network; a glyph already in
glyphs.json is not looked up again).
"""
import argparse
import json
import os
import re
import sys
import urllib.request

HERE = os.path.dirname(__file__)
OUT = os.path.join(HERE, "glyphs.json")
RAW = "https://raw.githubusercontent.com/game-icons/icons/master/%s/%s.svg"
# the artists' folders, the busiest first; their names as the set's licence file writes them
ARTISTS = [
    ("lorc", "Lorc"), ("delapouite", "Delapouite"), ("skoll", "Skoll"), ("sbed", "Sbed"), ("carl-olsen", "Carl Olsen"),
    ("john-colburn", "John Colburn"), ("cathelineau", "Cathelineau"), ("darkzaitzev", "DarkZaitzev"),
    ("willdabeast", "Willdabeast"), ("lucasms", "Lucas"), ("viscious-speed", "Viscious Speed"),
    ("zeromancer", "Zeromancer"), ("heavenly-dog", "HeavenlyDog"), ("john-redman", "John Redman"),
    ("felbrigg", "Felbrigg"), ("priorblue", "PriorBlue"), ("faithtoken", "Faithtoken"), ("guard13007", "Guard13007"),
    ("generalace135", "GeneralAce135"), ("pierre-leducq", "Pierre Leducq"), ("quoting", "Quoting"),
    ("andymeneely", "Andy Meneely"), ("aussiesim", "Aussiesim"), ("catsu", "Catsu"), ("caro-asercion", "Caro Asercion"),
    ("pepijn-poolman", "Pepijn Poolman"), ("kier-heyl", "Kier Heyl"), ("rihlsul", "Rihlsul"), ("sparker", "Sparker"),
    ("spencerdub", "SpencerDub"), ("zajkonur", "Zajkonur"), ("starseeker", "Starseeker"), ("seregacthtuf", "SeregaCthtuf"),
    ("lord-berandas", "Lord Berandas"), ("irongamer", "Irongamer"),
]

# What the forge draws with. One name a line of use, so a reader sees why each is here.
WANTED = """
# ornaments on frames, crests and seals
death-skull crowned-skull daemon-skull dread-skull fanged-skull sharped-teeth-skull horned-skull skull-crossed-bones
feathered-wing spiky-wing bat-wing steelwing-emblem spiked-halo crown-of-thorns laurel-crown gothic-cross iron-cross
# the factions' signs
fleur-de-lys eagle-emblem orc-head crossed-axes
# interface icons
crossed-swords templar-shield bordered-shield edged-shield hearts broadsword bloody-sword metal-boot leather-boot
sprint wingfoot hourglass sands-of-time black-knight-helm closed-barbute visored-helm barbute white-tower medieval-gate
quill-ink scroll-unfurled tied-scroll exit-door cog gears beveled-star polar-star cross-mark cancel book-cover spell-book
fire small-fire skull-in-jar ivory-tusks fangs
# mouse cursors
reticule crosshair flying-flag knight-banner
# badges of the powers nobody has painted yet (tools/art/badges.py CARVED), by discipline
candle-skull shield-echoes angry-eyes sword-brandish bolter-gun evil-book
angel-wings layered-armor fire-dash arrows-shield prayer-beads pyre
switch-weapon cavalry winged-sword wolf-head whirlwind smoke-bomb
charging-bull rocket-flight focused-lightning fog ball-glow shouting
tire-tracks crossed-pistols cloak-dagger animal-hide cogsplosion fist
skull-staff nailed-head battle-axe diablo-skull fly eye-shield evil-love haunting
mailed-fist broken-bone heart-organ bleeding-eye neck-bite
crystal-ball cursed-star eye-target time-trap third-eye
fire-breath fire-shield fire-silhouette wildfires barbed-sun laser-blast fire-ring
punch-blast grasping-claws lightning-dome cog-lock sonic-boom vortex
screaming terror brain cloak invisible six-eyes puppet
teleport eclipse
"""


def wanted():
    return [w for line in WANTED.splitlines() if not line.strip().startswith("#") for w in line.split()]


def artist_of(name):
    for folder, who in ARTISTS:
        try:
            with urllib.request.urlopen(RAW % (folder, name), timeout=20) as r:
                if r.status == 200:
                    return who
        except Exception:
            continue
    return ""


def credits(glyphs, path):
    by = {}
    for name, g in sorted(glyphs.items()):
        by.setdefault(g.get("by") or "the artists of game-icons.net", []).append(name)
    lines = [
        "# Interface icons and ornaments",
        "",
        "The interface's icons, the skulls, wings and signs on its frames and the mouse cursors (`tools/ui/make_ui.py`)",
        "and the carved signs of the powers nobody has painted (`tools/art/badges.py`) are forged from silhouettes",
        "drawn by the artists of [game-icons.net](https://game-icons.net), used under the",
        "[Creative Commons Attribution 3.0](https://creativecommons.org/licenses/by/3.0/) licence. The outlines are",
        "kept in `tools/ui/glyphs.json`; the forge raises, wears and lights them, so the pictures in `assets/ui/` and",
        "`assets/gen/icons/badges/` are changed from the originals. The game's Credits name the same artists.",
        "Written by `tools/ui/pick_glyphs.py --credits`.",
        "",
        "| Icons made by | Which |",
        "|---|---|",
    ]
    for who in sorted(by, key=lambda w: (-len(by[w]), w)):
        lines.append("| %s | %s |" % (who, ", ".join(by[who])))
    with open(path, "w") as f:
        f.write("\n".join(lines) + "\n")
    print("wrote", path)


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--set", help="the whole set: Iconify's game-icons.json")
    ap.add_argument("--credits", help="write the credits page here")
    ap.add_argument("--offline", action="store_true", help="do not look artists up")
    a = ap.parse_args()
    data = {"source": "https://game-icons.net", "licence": "CC BY 3.0", "box": 512, "glyphs": {}}
    if os.path.exists(OUT):
        data = json.load(open(OUT))
    glyphs = data["glyphs"]
    missing = [n for n in wanted() if n not in glyphs]
    if missing and not a.set:
        sys.exit("glyphs.json lacks %s: give --set (see this file's header)" % ", ".join(missing))
    if missing:
        full = json.load(open(a.set))["icons"]
        for n in missing:
            if n not in full:
                sys.exit("the set has no glyph named " + n)
            d = " ".join(re.findall(r'\sd="([^"]+)"', full[n]["body"]))
            glyphs[n] = {"d": d, "by": "" if a.offline else artist_of(n)}
            print("added", n, "by", glyphs[n]["by"] or "?")
    for n in [n for n in glyphs if n not in wanted()]:
        del glyphs[n]
        print("dropped", n)
    for n, g in glyphs.items():
        if not g.get("by") and not a.offline:
            g["by"] = artist_of(n)
    data["glyphs"] = dict(sorted(glyphs.items()))
    with open(OUT, "w") as f:
        json.dump(data, f, indent=0, sort_keys=False)
        f.write("\n")
    print("wrote", OUT, len(glyphs), "glyphs")
    if a.credits:
        credits(glyphs, a.credits)


if __name__ == "__main__":
    main()
