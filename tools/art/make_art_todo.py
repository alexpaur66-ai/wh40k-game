#!/usr/bin/env python3
"""Writes ART_TODO.md: every picture the game still needs, most important first, with prompts
ready for an image model.

What counts as done is read, not typed: a picture is done when the game has its file in
assets/art/ (the BM pose sheets: assets/art/figures/<id>_idle.*), and uploaded when its source
painting sits in Saša's upload folder (/mnt/project-files, or --src) but is not in the game yet.
A painting that tools/art/painted.json marks as a stand-in for another counts as missing until the
right one is uploaded.

The prompts come from docs/art/all-art-assets.json and the rules of each part from
docs/art/all-art-prompt.txt; the battle-model and sub-faction briefs and the few prompts the art
list lacks are in tools/art/art_todo_briefs.json. Which pictures the code picks up by itself, and
which need code first, is written in the SECTIONS below: check it against scripts/ui/art.gd and its
callers when that code changes.

    python3 tools/art/make_art_todo.py               # writes ART_TODO.md at the top of the repo
    python3 tools/art/make_art_todo.py --src DIR     # the uploads are elsewhere
    python3 tools/art/make_art_todo.py --out FILE    # write somewhere else
"""
import argparse
import datetime
import json
import os
import re
import subprocess

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
DEFAULT_SRC = "/mnt/project-files"
EXTS = (".png", ".webp", ".jpg", ".jpeg")


def jload(*parts):
    with open(os.path.join(ROOT, *parts), encoding="utf-8") as f:
        return json.load(f)


ASSETS = {i["file"]: i for i in jload("docs", "art", "all-art-assets.json")["items"]}
BRIEFS = jload("tools", "art", "art_todo_briefs.json")
PAINTED = jload("tools", "art", "painted.json")
UNITS = {k: v for k, v in jload("data", "units.json").items() if isinstance(v, dict)}
CAMPAIGN = jload("data", "campaign.json")
CAMPAIGN_UNITS = {k: v for k, v in CAMPAIGN["units"].items() if isinstance(v, dict)}
# The Ancient at the stair's prompts say "the same ... war machine", so the Ancient comes first.
CAMPAIGN_ORDER = [u for u in CAMPAIGN_UNITS if u != "ancient_at_stair"]
CAMPAIGN_ORDER.insert(CAMPAIGN_ORDER.index("ancient") + 1, "ancient_at_stair")
FACTIONS = {k: v for k, v in jload("data", "factions.json").items() if isinstance(v, dict)}
HEROES = jload("data", "heroes.json")["classes"]
WORLD = jload("data", "world.json")
SUBFACTIONS = {k: v for k, v in jload("data", "subfactions.json").items() if isinstance(v, dict)}
FACTION_ORDER = ["sororitas", "space_marines", "orks", "chaos"]


# --- what the game has, what is uploaded ------------------------------------------------

def game_has(rel):
    """rel: a path under assets/art without its extension, e.g. units/boyz."""
    return any(os.path.exists(os.path.join(ROOT, "assets", "art", rel + e)) for e in EXTS)


def stand_in(kind, gid):
    """The source a stand-in waits for (painted.json "stand_in"), or ""."""
    return str(PAINTED.get(kind, {}).get(gid, {}).get("stand_in", ""))


class Uploads:
    def __init__(self, src):
        self.src = src
        self.names = set()
        if os.path.isdir(src):
            for n in os.listdir(src):
                stem, ext = os.path.splitext(n)
                if ext.lower() in EXTS:
                    self.names.add(stem)

    def has(self, file_name):
        return os.path.splitext(file_name)[0] in self.names


# --- the parts' rules, from the prompt Saša pastes ----------------------------------------

def prompt_text():
    with open(os.path.join(ROOT, "docs", "art", "all-art-prompt.txt"), encoding="utf-8") as f:
        return f.read()


def style_block(text):
    start = text.index("STYLE FOR EVERY PAINTED PICTURE")
    end = text.index("SHAPES:")
    return text[start:end].strip()


def part_rules(text, part):
    """The rules line under '=== PART <part>. ...' (part like '4B')."""
    m = re.search(r"^=== PART %s\. .*?===\n(.+?)\n" % re.escape(part), text, re.M)
    return m.group(1).strip() if m else ""


def split_rules(line, start=None, end=None):
    """The part of a rules line from the sentence starting `start` up to the one starting `end`."""
    a = line.index(start) if start else 0
    b = line.index(end) if end else len(line)
    return line[a:b].strip()


# --- the sections, most important first ------------------------------------------------------
# Each item: file (the name the image model saves), shape, prompt, game (what the game loads),
# done (the game has it), and for sheets their cells.

# Heroes lead the armies and walk the map; then each faction's main four, the lair guards, the
# alternate dwellings and the campaign's units.
BM_ORDER = (
    ["hero_" + h for h in HEROES]
    + [u for f in FACTION_ORDER for u in FACTIONS[f]["units"]]
    + [u for u, v in UNITS.items() if v.get("faction") == "neutral"]
    + [u for f in FACTION_ORDER for u in FACTIONS[f]["alt_units"]]
    + CAMPAIGN_ORDER
)


def items_bm():
    out = []
    for fid in BM_ORDER:
        f = "BM-%s.png" % fid
        prompt = BRIEFS["bm"].get(fid) or ASSETS.get(f, {}).get("prompt", "")
        out.append({"file": f, "shape": "Wide", "prompt": prompt, "done": game_has("figures/%s_idle" % fid),
                    "game": "assets/art/figures/%s_{idle,move,attack,hit,death}.webp" % fid})
    return out


def items_units():
    """Units whose card is a stand-in, then units with no painting: the main game's first, then the campaign's."""
    out = []
    main = [u for f in FACTION_ORDER for u in FACTIONS[f]["units"] + FACTIONS[f]["alt_units"]]
    main += [u for u, v in UNITS.items() if v.get("faction") == "neutral"]
    stand_ins = [u for u in main if stand_in("units", u)]
    for uid in stand_ins + [u for u in main if u not in stand_ins] + CAMPAIGN_ORDER:
        si = stand_in("units", uid)
        f = (si or "U-" + uid) + ".png"
        prompt = ASSETS[f]["prompt"] if f in ASSETS else BRIEFS["units"].get(uid, "")
        out.append({"file": f, "shape": "Tall", "prompt": prompt,
                    "done": game_has("units/" + uid) and not si,
                    "game": "assets/art/units/%s.webp + %s_full.webp" % (uid, uid)})
    return out


def items_sites():
    out = []
    ids = list(WORLD["objects"]) + list(CAMPAIGN["objects"])
    # the art list's own names for the first sites (O-MANU ...), else O-<id>
    by_game = {}
    for f, it in ASSETS.items():
        if f.startswith("O-") and it.get("game_file"):
            by_game[os.path.splitext(os.path.basename(it["game_file"]))[0]] = f
    for oid in ids:
        f = by_game.get(oid, "O-%s.png" % oid)
        prompt = ASSETS[f]["prompt"] if f in ASSETS else BRIEFS["sites"].get(oid, "")
        si = stand_in("objects", oid)
        if si:
            f = si + ".png"
            prompt = ASSETS.get(f, {}).get("prompt", prompt)
        out.append({"file": f, "shape": "Square", "prompt": prompt, "done": game_has("objects/" + oid) and not si,
                    "game": "assets/art/objects/%s.webp" % oid})
    return out


def items_named(files, game_of):
    return [{"file": f, "shape": ASSETS[f]["shape"], "prompt": ASSETS[f]["prompt"],
             "done": game_has(game_of(f)[0]), "game": game_of(f)[1]} for f in files]


def items_backdrops():
    names = {"S-BATTLE-field.png": "battle_field", "S-BATTLE-lair.png": "battle_lair", "S-BATTLE-siege.png": "battle_siege"}
    return items_named(list(names), lambda f: ("screens/" + names[f], "assets/art/screens/%s.webp" % names[f]))


def items_shroud():
    return items_named(["T-SHROUD.png"], lambda f: ("terrain/shroud", "assets/art/terrain/shroud.webp"))


def sheet_items(files, proposed=False):
    out = []
    for f in files:
        it = ASSETS[f]
        cells = it.get("cells") or []
        rels = [os.path.splitext(c["game_file"].replace("assets/art/", ""))[0] for c in cells if c.get("game_file")]
        done = bool(rels) and all(game_has(r) for r in rels)
        first = cells[0]["game_file"] if cells else ""
        last = cells[-1]["game_file"] if cells else ""
        game = "%d pieces: %s ... %s" % (len(cells), os.path.basename(first), os.path.basename(last))
        if proposed:
            game = "(proposed) " + game
        out.append({"file": f, "shape": it["shape"], "prompt": it["prompt"], "done": done,
                    "game": game, "cells": cells})
    return out


def items_powers():
    return sheet_items(["SHEET-I-POWERS-%d.png" % i for i in range(1, 5)])


def items_relics():
    return sheet_items(["SHEET-I-RELICS-%d.png" % i for i in range(1, 5)])


def items_buildings():
    out = []
    for fac in FACTION_ORDER:
        for bid in WORLD["buildings"]:
            # A faction's own building (decision 0034) is painted for that faction only.
            if WORLD["buildings"][bid].get("faction", fac) != fac:
                continue
            f = "B-%s-%s.png" % (fac, bid)
            it = ASSETS.get(f, {"shape": "Square", "prompt": BRIEFS["buildings"].get(f, "")})
            out.append({"file": f, "shape": it["shape"], "prompt": it["prompt"],
                        "done": game_has("buildings/%s_%s" % (fac, bid)),
                        "game": "assets/art/buildings/%s_%s.webp" % (fac, bid)})
    return out


def items_heroes():
    out = []
    for cid in HEROES:
        for n in (2, 3):
            f = "H-%s-%02d.png" % (cid, n)
            if f not in ASSETS:
                continue
            out.append({"file": f, "shape": "Tall", "prompt": ASSETS[f]["prompt"],
                        "done": game_has("heroes/%s_%02d" % (cid, n)),
                        "game": "assets/art/heroes/%s_%02d.webp + _medallion" % (cid, n)})
    return out


def items_subfactions():
    out = []
    for fac in FACTION_ORDER:
        for sid in SUBFACTIONS[fac]:
            b = BRIEFS["sf"][sid]
            prompt = "%s. Palette: %s Scene: %s" % (b["name"], b["palette"], b["scene"])
            out.append({"file": "SF-%s.png" % sid, "shape": "Wide", "prompt": prompt,
                        "done": game_has("screens/subfaction_" + sid),
                        "game": "(proposed) assets/art/screens/subfaction_%s.webp" % sid})
    out += sheet_items(["SHEET-E-ORDERS.png", "SHEET-E-CHAPTERS.png", "SHEET-E-CLANS.png", "SHEET-E-GODS.png"], proposed=True)
    return out


SCREEN_FILES = ["S-VICTORY-sororitas.png", "S-VICTORY-space_marines.png", "S-VICTORY-orks.png", "S-VICTORY-chaos.png",
                "S-DEFEAT.png", "S-LEVEL.png", "S-HERO.png", "S-WEEK.png", "S-SETUP.png", "S-SPAWN.png", "S-REVIVE.png",
                "CMP-WORLD.png", "CH-1-landfall.png", "CH-2-ash_choirs.png", "CH-3-sanctorum.png", "CH-4-cinder_forges.png",
                "CH-5-sleeping_ancient.png", "CH-6-black_hour.png", "CH-7-crusade_of_embers.png"]


def proposed_game(f):
    """The art list's game file for f, marked as proposed (nothing asks for it yet)."""
    g = os.path.splitext(ASSETS[f]["game_file"].replace("assets/art/", ""))[0]
    return g, "(proposed) assets/art/%s.webp" % g


def items_screens():
    return items_named(SCREEN_FILES, proposed_game)


OBSTACLES = ["BO-rubble.png", "BO-crater.png", "BO-wreck.png", "BO-ruin.png", "BO-bones.png", "BO-siege_wall.png"]


def items_obstacles():
    return items_named(OBSTACLES, proposed_game)


def items_other_icons():
    return sheet_items(["SHEET-I-SKILLS.png", "SHEET-I-BATTLE-STATUS.png", "SHEET-I-POWER-POINTS.png",
                        "SHEET-I-BOONS.png", "SHEET-I-LEGENDS.png"], proposed=True)


def items_decor():
    return sheet_items(["SHEET-M-DECOR.png"], proposed=True)


def items_lair_backdrops():
    return [{"file": "S-BATTLE-lair_%s.png" % lid, "shape": "Wide", "prompt": p,
             "done": game_has("screens/battle_lair_" + lid),
             "game": "assets/art/screens/battle_lair_%s.webp" % lid}
            for lid, p in BRIEFS["lair_backdrops"].items()]


PROMPT = prompt_text()
R = {p: part_rules(PROMPT, p) for p in ["1", "2", "3", "4", "4B", "5", "6", "7", "8", "9"]}

READY = "**Ready.** Drop the file in the project folder; Claude runs the importer. No code needed."
READY_LINE = ("**Ready.** Drop the file in the project folder; Claude adds one line per picture to "
              "`tools/art/painted.json` and runs the importer. No game code needed.")

SECTIONS = [
    {
        "key": "bm", "title": "Battle models: pose sheets (the animation)", "items": items_bm,
        "where": "Every played battle: the unit stands, marches, strikes, flinches and falls as these five poses "
                 "instead of a sliding card. A hero's sheet also walks the adventure map. Heroes first (they "
                 "lead the armies and walk the map), then each faction's main four units, the guards of the "
                 "lairs on the map, the alternate dwelling units, and the campaign's own units last. Until "
                 "its sheet exists, a unit with a card painting fights as the figure cut from that painting and "
                 "bent into the poses in code (decision 0020); a unit with no painting fights as its card.",
        "make": "One Wide 3:2 PNG per line, like the sheets already uploaded (1536 × 1024).",
        "ingame": "`tools/art/import_figures.py` cuts the five poses out: `assets/art/figures/<id>_idle.webp`, "
                  "`_move`, `_attack`, `_hit`, `_death`, transparent, the idle pose 320 px tall (heroes 360).",
        "pickup": READY + " `Art.figure()` finds the poses; the battlefield and the map draw them.",
        "rules": R["4B"] + " Also: exactly five equal cells with broad empty gaps, every body and weapon inside "
                 "its own cell. No scenery, even where a line below seems to name some. Attach "
                 "BM-tactical_marines.png (or another uploaded sheet) as a reference so the camera, scale and "
                 "grey match.",
    },
    {
        "key": "units", "title": "Unit cards still missing", "items": items_units,
        "where": "Wherever the unit appears: the army row, the battle order list, recruiting and the quick "
                 "battle. The main game's units come first: the alternate dwelling units, then the neutral monster "
                 "families that guard the lairs and the boss lairs (decision 0023), on the skirmish map and in the "
                 "campaign. The campaign's own units come last. Today they show a code-drawn card, on the "
                 "battlefield too. A painted "
                 "card also gives the unit a cut-out battle figure until its pose sheet exists, so each of "
                 "these pictures helps twice.",
        "make": "One Tall PNG per line (4:5 like the uploaded cards, about 1120 × 1400, or 2:3).",
        "ingame": "`assets/art/units/<id>.webp` (256 × 320 card, cropped round the subject) and "
                  "`<id>_full.webp` (512 × 640).",
        "pickup": READY_LINE + " `Art.unit()` finds them everywhere a unit is shown.",
        "rules": R["4"],
    },
    {
        "key": "sites", "title": "Map sites still missing", "items": items_sites,
        "where": "The adventure map. First the main game's sites: Lost Wargear and the monster lairs of decision "
                 "0023 (the Spore Crater and the four boss lairs), which stand on the skirmish map and in every "
                 "campaign chapter. Then the campaign's named places, camps and gates, in chapter order. Today "
                 "they are code-drawn symbols.",
        "make": "One Square PNG per line (about 1254 × 1254, like the uploaded O- sites).",
        "ingame": "`assets/art/objects/<id>.webp`, 256 × 256, cut out of the grey background and standing on "
                  "the bottom edge; fires on it flicker by themselves.",
        "pickup": READY_LINE + " The map asks `Art.tex(\"objects\", <type>)` for every site.",
        "rules": split_rules(R["6"], "Map sites:"),
    },
    {
        "key": "backdrops", "title": "Battle backdrops", "items": items_backdrops,
        "where": "Behind the quick battle, the battle report and the edges of the played battlefield (the "
                 "middle of the field is painted with the terrain). Today code-drawn pictures.",
        "make": "One Wide PNG per line, 16:9 like the uploaded screens (1672 × 941); 3:2 also works but loses "
                "its top and bottom edges.",
        "ingame": "`assets/art/screens/battle_field.webp`, `battle_lair.webp`, `battle_siege.webp` at the "
                  "painting's own size.",
        "pickup": READY_LINE + " The battle screens already ask for these three names.",
        "rules": split_rules(R["7"], None, "Battlefield obstacles:"),
    },
    {
        "key": "shroud", "title": "Fog over unexplored land", "items": items_shroud,
        "where": "The adventure map: everything not yet explored, so most of the map at the start of a game. "
                 "Today a code-drawn smoke tile.",
        "make": "One Square PNG, seamless (it repeats).",
        "ingame": "`assets/art/terrain/shroud.webp`, 512 × 512.",
        "pickup": "**Needs a small importer change** (Claude): the importer turns a terrain painting into three "
                  "turned tiles named `_01` to `_03`, while the map asks for `terrain/shroud`. No game code.",
        "rules": split_rules(R["6"], None, "Map sites:"),
    },
    {
        "key": "powers", "title": "Power icons, one per power (the spells)", "items": items_powers,
        "where": "The hero screen, the map's side panel, the battlefield's list of powers to cast and the "
                 "message when a hero learns one. Today six "
                 "code-drawn glyphs, one per kind of power (blast, buff, curse, heal, march, teleport), tinted "
                 "with the discipline's colour.",
        "make": "Four sheets (9, 9, 9 and 16 icons), shapes as listed.",
        "ingame": "One 96 × 96 PNG per power: `assets/art/icons/power_<power id>.png`.",
        "pickup": "**Needs code first** (Claude, small): a tool that cuts a sheet into its cells; "
                  "`UIKit.power_tile` asks for `power_<kind>` and tints it, so it must ask for `power_<power id>` "
                  "first and not tint a painted icon.",
        "rules": R["2"],
    },
    {
        "key": "relics", "title": "Relic icons, one per relic", "items": items_relics,
        "where": "Relic slots on the hero screen and the side panel, the relic vault and the message when a "
                 "relic is found. Today 26 "
                 "code-drawn icons shared between the 48 relics (9 banners share one).",
        "make": "Four sheets of 12 icons each.",
        "ingame": "One 96 × 96 PNG per relic: `assets/art/icons/relic_<relic id>.png`.",
        "pickup": "**Needs a sheet cutter** (Claude, small) and each relic's `icon` in `data/artifacts.json` set "
                  "to its own id. No game code: `UIKit.relic_tile` already shows `relic_<icon>`.",
        "rules": R["2"],
    },
    {
        "key": "buildings", "title": "Town buildings", "items": items_buildings,
        "where": "The stronghold screen: each building stands on its plot once built, and its build card and "
                 "close-up. Today 52 Blender renders (decisions 0019 and 0050), which work; the four faction "
                 "buildings of decision 0034 (one per faction, only its own) stand on their own plot before the "
                 "keep, right of the main road.",
        "make": "One Square PNG per line, the building alone on light grey (the walls: a Wide picture).",
        "ingame": "`assets/art/buildings/<faction>_<id>.webp`: a cut-out trimmed to at most 512 px, standing "
                  "on its plot; the walls are a 600 × 400 build card only.",
        "pickup": "**Ready**: `tools/art/painted.json` lists all 52, and a painting replaces the render on its "
                  "plot, its build card and its close-up (decision 0050 gave the four faction buildings their plot).",
        "rules": split_rules(R["5"], "Buildings:"),
    },
    {
        "key": "heroes", "title": "More hero faces", "items": items_heroes,
        "where": "Every hero portrait and map medallion. Each hero keeps one face for life, picked by name, so "
                 "two heroes of a class can look different. Every class already has one painted face; "
                 "Hospitaller, Librarian and Sorcerer have two.",
        "make": "One Tall PNG per line (4:5 like H-canoness-01.png).",
        "ingame": "`assets/art/heroes/<class>_02.webp` / `_03.webp` (512 × 640) and a 192 × 192 round "
                  "`_medallion` of the face.",
        "pickup": "**Ready.** Drop the file in the project folder; Claude adds one line per picture to "
                  "`tools/art/painted.json` (with where the face is, for the medallion) and runs the importer. No "
                  "game code needed: `Art.hero_of()` already picks `_02` and `_03`.",
        "rules": R["3"],
    },
    {
        "key": "subfactions", "title": "Sub-faction paintings and badges", "items": items_subfactions,
        "where": "Nowhere yet. The game has 20 sub-factions (6 Orders, 4 Chapters, 5 Clans, 5 allegiances) "
                 "chosen at the start, shown only as text. A painting per sub-faction could open its side's "
                 "turn, and a badge could stand beside its name.",
        "make": "20 Wide paintings (16:9 or 3:2), then 4 badge sheets.",
        "ingame": "Proposed: `assets/art/screens/subfaction_<id>.webp` (falls back to the faction's painting) "
                  "and `assets/art/emblems/<id>.png`, 256 × 256.",
        "pickup": "**Needs code first:** nothing asks for these yet, and a sheet cutter for the badges.",
        "rules": "Paintings: one feature illustration per sub-faction, not a contact sheet. The sub-faction's "
                 "palette below overrides the faction colours; the Canoness anchor sets the technique. Put the "
                 "main figure at about 60 to 70% of the width and keep the left third quieter and darker for "
                 "text. Use the game's own heroes and troop types; approved heraldry as a symbol only. No "
                 "frames, captions or writing. Badges: enamelled metal heraldry on near-black, one bold symbol "
                 "per cell, all the same size, wide gaps, readable at 32 pixels.",
    },
    {
        "key": "screens", "title": "Full screens and campaign pictures", "items": items_screens,
        "where": "Nowhere yet. Victory and defeat, level-up, the hero screen, the new week, game setup, a Chaos "
                 "hero turning into a Spawn, a hero raised again, the campaign menu and one picture per campaign "
                 "chapter. None of these windows has a picture of its own yet.",
        "make": "One Wide PNG per line, 16:9 like the uploaded screens (1672 × 941).",
        "ingame": "Proposed: `assets/art/screens/<name>.webp` at the painting's own size.",
        "pickup": "**Needs code first** (Claude, small each): each window must ask for its picture, falling back "
                  "to what it shows today.",
        "rules": R["8"] + " " + R["9"],
    },
    {
        "key": "obstacles", "title": "Battlefield obstacles", "items": items_obstacles,
        "where": "The hexes that block the way on the battlefield (rubble, craters, wrecks on the field; ruins and "
                 "bones in lairs; the wall in a siege). Today drawn as shapes in code.",
        "make": "One Square PNG per line.",
        "ingame": "Proposed: `assets/art/battle/<kind>.webp`, a cut-out about 128 px.",
        "pickup": "**Needs code first:** `_paint_obstacle` in `scripts/ui/tactical_scene.gd` draws them; it would "
                  "draw a picture when there is one.",
        "rules": split_rules(R["7"], "Battlefield obstacles:"),
    },
    {
        "key": "icons", "title": "Other icons", "items": items_other_icons,
        "where": "Nowhere yet: nothing asks for these icons. Skills, power points, Chaos boons and the "
                 "campaign's Legends are shown as words; a defending unit shows the forged shield.",
        "make": "Five sheets, shapes as listed.",
        "ingame": "Proposed: one PNG per icon in `assets/art/icons/` (names in the list at the end).",
        "pickup": "**Needs code first:** nothing asks for these yet, and a sheet cutter.",
        "rules": R["2"],
    },
    {
        "key": "decor", "title": "Map decoration", "items": items_decor,
        "where": "Nowhere yet: small props for empty map hexes.",
        "make": "One Square sheet of 9.",
        "ingame": "Proposed: `assets/art/objects/decor_<name>.png`.",
        "pickup": "**Needs code first:** the map has no decoration layer, and a sheet cutter.",
        "rules": split_rules(R["6"], "Map sites:"),
    },
    {
        "key": "lairs", "title": "Optional: a battle backdrop per lair", "items": items_lair_backdrops,
        "where": "Fights at a lair, one line per kind of lair (the four boss lairs and the Spore Crater "
                 "included). The game already asks for "
                 "`battle_lair_<type>` first and falls back to the general lair backdrop, so these are extras "
                 "after section 4.",
        "make": "One Wide PNG per line, 16:9.",
        "ingame": "`assets/art/screens/battle_lair_<type>.webp`.",
        "pickup": READY_LINE,
        "rules": split_rules(R["7"], None, "Battlefield obstacles:"),
    },
]

# Pictures in the art list that the game does not need, and why (checked against the code).
NOT_NEEDED = [
    ("All 31 `G-` and `SHEET-G-` interface pieces (Part 1)",
     "The forge makes them in code (decision 0017, `tools/ui/make_ui.py` into `assets/ui/`): window, card, "
     "panel, well, parchment, portrait and unit frames, top and bottom bars, the crest, title plaque, "
     "dividers, wide, primary, menu and round buttons, check boxes, scroll bar, slider knob, the days pips "
     "and the forged icons for resources, stats and buttons. Relic rarity is a coloured ring drawn in code. PR #29 forges the 9 cursors and "
     "the minimap; PR #28 draws the flags on captured sites. The game has no tab strip and no powers book "
     "screen. A painted piece would need code and would go against decision 0017."),
    ("`SHEET-I-RESOURCES-STATS.png`",
     "The forge makes Requisition, Promethium, Relics, Teef, attack, defence, health, damage, speed and "
     "move, and `Art.tex` takes the forged icon first, so a painting would not show. Ranged and experience "
     "icons are not shown anywhere."),
    ("`SHEET-E-FACTIONS.png`",
     "The four faction emblems are forged and come first in `Art.tex`."),
    ("`SHEET-FX.png`",
     "Battle and map effects come from pixelfx (decision 0018), baked into `assets/fx/`: weapons, powers, "
     "deaths, map events and building in towns. PR #28 adds more drawn in code; it needs no pictures."),
    ("`T-*_02.png`, `T-*_03.png` (12 terrain variants)",
     "The map and the battlefield draw variant 1 of each terrain only, broken up with shading."),
    ("`S-HANDOVER.png`",
     "The turn handover shows the side's faction painting, which is done."),
    ("`BO-siege_breach.png`, `BO-siege_tower.png`",
     "A siege has one kind of wall hex; no breach or tower is drawn."),
    ("`H-hospitaller-02.png`, `H-librarian-02.png`, `H-sorcerer-02.png`",
     "Done: the `-varianta` paintings are those classes' second faces."),
]

# Open pull requests that change what art is needed (none now: #28 and #29 are merged).
PR_NOTES = []


# --- writing ------------------------------------------------------------------------------------------

def git_head():
    try:
        return subprocess.check_output(["git", "-C", ROOT, "log", "-1", "--format=%h %cs"], text=True).strip()
    except Exception:
        return "unknown"


def n_fx():
    d = os.path.join(ROOT, "assets", "fx")
    return len([n for n in os.listdir(d) if n.endswith(".json")]) if os.path.isdir(d) else 0


def n_town_renders(painted=False):
    """Town buildings rendered by tools/town/ (assets/gen/town/<faction>_<building>.webp); with
    painted, only those whose painting (assets/art/buildings/) stands in the town instead."""
    def has(rel):
        return os.path.exists(os.path.join(ROOT, *rel.split("/")))
    return sum(1 for f in FACTION_ORDER for b in WORLD["buildings"]
               if has("assets/gen/town/%s_%s.webp" % (f, b))
               and (not painted or has("assets/art/buildings/%s_%s.webp" % (f, b))))


def count_files(rel, skip=("_medallion", "_full", "_mask", "_token", "_bold")):
    d = os.path.join(ROOT, rel)
    if not os.path.isdir(d):
        return 0
    return sum(1 for n in os.listdir(d)
               if os.path.splitext(n)[1].lower() in EXTS and not any(s in n for s in skip))


def count_suffix(rel, suffix):
    """How many pictures in assets/art/<rel> are named <something><suffix>, e.g. "_token"."""
    d = os.path.join(ROOT, rel)
    if not os.path.isdir(d):
        return 0
    return sum(1 for n in os.listdir(d)
               if os.path.splitext(n)[1].lower() in EXTS and os.path.splitext(n)[0].endswith(suffix))


def main():
    ap = argparse.ArgumentParser(description=__doc__.split("\n")[0])
    ap.add_argument("--src", default=DEFAULT_SRC, help="folder with Saša's uploads")
    ap.add_argument("--out", default=os.path.join(ROOT, "ART_TODO.md"))
    args = ap.parse_args()
    up = Uploads(args.src)

    sections = []
    pending = []
    for i, s in enumerate(SECTIONS, 1):
        items = s["items"]()
        todo = []
        for it in items:
            if it["done"]:
                continue
            if up.has(it["file"]):
                pending.append(it)
            else:
                todo.append(it)
        sections.append((i, s, todo))
    no_prompt = [it["file"] for i, s, t in sections for it in t if not it["prompt"].strip()]
    if no_prompt:
        raise SystemExit("no prompt for %s: add one to tools/art/art_todo_briefs.json" % ", ".join(no_prompt))

    stand_ins = []
    for kind, table in PAINTED.items():
        if isinstance(table, dict):
            for gid, spec in table.items():
                if isinstance(spec, dict) and spec.get("stand_in"):
                    stand_ins.append((kind, gid, spec["src"], spec["stand_in"]))

    n_ready = sum(len(t) for i, s, t in sections if s["pickup"].startswith("**Ready"))
    n_code = sum(len(t) for i, s, t in sections if not s["pickup"].startswith("**Ready"))
    n_pieces = sum(len(it.get("cells") or [1]) for i, s, t in sections for it in t)

    L = []
    w = L.append
    w("# ART_TODO: every picture the game still needs")
    w("")
    w("Written by `tools/art/make_art_todo.py` on %s from the repository at %s and the uploads in `%s`. "
      "Run it again after new art is uploaded or imported, and the list shrinks."
      % (datetime.date.today().isoformat(), git_head(), args.src))
    w("")
    w("## In short")
    w("")
    w("- **%d images to make**, in %d sections below, most important first. A few are sheets of icons or "
      "badges; counted one by one that is %d pictures." % (n_ready + n_code, len([1 for i, s, t in sections if t]), n_pieces))
    w("- **%d of them work as soon as they are uploaded** (the game already looks for them; Claude only runs "
      "the importer, sometimes after adding a line to a table). **%d need a little code first**, said in "
      "each section." % (n_ready, n_code))
    if pending:
        w("- **%d %s uploaded but not in the game yet.** Nothing to paint: Claude imports them (list below)."
          % (len(pending), "is" if len(pending) == 1 else "are"))
    else:
        w("- **Nothing is waiting to be imported:** every picture in the project folder is in the game.")
    w("- **Already done:** %d battle-model pose sheets, %d figures cut from the paintings (they fight until "
      "their unit's sheet comes), %d unit cards, %d hero portraits, %d map sites, %d strongholds, %d terrain "
      "paintings, %d screens (title and the four factions); the whole interface (forged in code); %d animated "
      "effects for weapons, powers, deaths and map and town events (pixelfx); %d town buildings rendered in "
      "Blender, %d of them standing in the town as Saša's paintings."
      % (count_files("assets/art/figures", skip=("_move", "_attack", "_hit", "_death", "_mask")),
         count_files("assets/art/cutouts"),
         count_files("assets/art/units") - len([1 for k, *_ in stand_ins if k == "units"]),
         count_files("assets/art/heroes"),
         count_files("assets/art/objects") - len([1 for k, *_ in stand_ins if k == "objects"]),
         len(PAINTED["strongholds"]), len(PAINTED["terrain"]), count_files("assets/art/screens"), n_fx(),
         n_town_renders(), n_town_renders(painted=True)))
    w("- **The small-size set** (decision 0055; its own prompt, `chatgpt-art-prompt-v12-small-and-clear.txt` in "
      "`design/art-audio`): %d of %d unit tokens, %d of %d hero tokens and %d bold icon twins are in the game. "
      "A card under 120 px wide or an icon under 64 px shows its token or twin when it has one and today's "
      "painting when not, so nothing waits for them."
      % (count_suffix("assets/art/units", "_token"), count_files("assets/art/units"),
         count_suffix("assets/art/heroes", "_token"), count_files("assets/art/heroes"),
         count_suffix("assets/art/icons", "_bold")))
    w("- **Animation** comes from the battle-model pose sheets: five poses per unit, moved, squashed and "
      "blended in code. Spells and effects are code (pixelfx)%s."
      % (", so the only spell pictures still missing are the power icons" if n_ready + n_code else ""))
    w("")
    if not any(t for _, _, t in sections):
        w("Nothing left to paint: every picture on the list is in the game.")
    else:
        w("| # | Section | Images | Picked up |")
        w("|---|---|---|---|")
    for i, s, t in sections:
        if not t:
            continue
        pk = "ready" if s["pickup"].startswith("**Ready") else "needs code first"
        pieces = sum(len(it.get("cells") or [1]) for it in t)
        cnt = str(len(t)) if pieces == len(t) else "%d (%d pieces)" % (len(t), pieces)
        w("| %d | [%s](#%d-%s) | %s | %s |" % (i, s["title"], i, slug(s["title"]), cnt, pk))
    w("")

    w("## How to use this with an image model")
    w("")
    w("1. Start a chat with the image model and attach the style anchor, "
      "[`docs/art/H-canoness-01.png`](docs/art/H-canoness-01.png), for its brushwork only, not its colours. "
      "For pose sheets also attach one uploaded sheet (for example `BM-tactical_marines.png`) so the camera, "
      "scale and grey match.")
    w("2. Paste the style block below once.")
    w("3. Work down the sections. For each, paste the section's rules, then one line at a time: one line is "
      "one image. Save it under the exact file name at the start of the line (`BM-terminators.png`).")
    w("4. Upload the finished PNGs to the project folder, as before. Skip any file that is already there.")
    w("5. Tell Claude. Claude imports them, checks them in the game, and runs this tool again.")
    w("")
    w("Shapes: Square = 1:1. Tall = portrait (4:5 or 2:3). Wide = landscape (16:9 for full screens and "
      "backdrops, 3:2 for sheets). A SHEET is one image holding a grid of separate pieces in equal cells, "
      "counted left to right, top to bottom.")
    w("")
    w("### Style block (paste once)")
    w("")
    w("```text")
    w(style_block(PROMPT))
    w("```")
    w("")

    if pending:
        w("## Uploaded, waiting to be imported (Claude's job, nothing to paint)")
        w("")
        w("| File | Becomes |")
        w("|---|---|")
        for it in pending:
            note = ""
            for kind, gid, src, want in stand_ins:
                if want + ".png" == it["file"]:
                    note = " (replaces the stand-in `%s`: change its line in `tools/art/painted.json`)" % src
            w("| `%s` | %s%s |" % (it["file"], it["game"], note))
        w("")
        w("Pose sheets: `python3 tools/art/import_figures.py`. Paintings: `python3 tools/art/import_painted.py`, "
          "then `python3 tools/art/import_settings.py` and `godot --headless --path . --import`.")
        w("")

    for i, s, t in sections:
        if not t:
            continue
        w("## %d. %s" % (i, s["title"]))
        w("")
        pieces = sum(len(it.get("cells") or [1]) for it in t)
        w("- **Count:** %d image%s%s." % (len(t), "" if len(t) == 1 else "s",
                                           "" if pieces == len(t) else " (%d pieces)" % pieces))
        w("- **Where it shows:** " + s["where"])
        w("- **Make:** " + s["make"])
        w("- **In the game as:** " + s["ingame"])
        w("- **Picked up:** " + s["pickup"])
        w("")
        w("```text")
        w("RULES: " + s["rules"])
        w("")
        for it in t:
            w("%s | %s | %s" % (it["file"], it["shape"], it["prompt"]))
        w("```")
        w("")

    w("## Not needed (already made another way)")
    w("")
    w("| In the art list | Why it is not needed |")
    w("|---|---|")
    for a, b in NOT_NEEDED:
        w("| %s | %s |" % (a, b))
    w("")

    if PR_NOTES:
        w("## Open pull requests")
        w("")
        for a, b in PR_NOTES:
            w("- **PR %s.** %s" % (a, b))
        w("")

    w("## Every file, one line each")
    w("")
    w("For checking off and for the importer. *Proposed* paths need the code named in their section first.")
    w("")
    w("| # | File to make | Game file |")
    w("|---|---|---|")
    for i, s, t in sections:
        for it in t:
            w("| %d | `%s` | %s |" % (i, it["file"], it["game"]))
            for c in it.get("cells") or []:
                if c.get("game_file"):
                    w("| | cell %d: %s | `%s` |" % (c["cell"], c["id"], c["game_file"]))
    w("")

    with open(args.out, "w", encoding="utf-8") as f:
        f.write("\n".join(L))
    print("wrote %s: %d to make (%d ready, %d need code), %d uploaded and waiting"
          % (os.path.relpath(args.out, ROOT), n_ready + n_code, n_ready, n_code, len(pending)))


def slug(title):
    s = title.lower()
    s = re.sub(r"[^a-z0-9 -]", "", s)
    return s.replace(" ", "-")


if __name__ == "__main__":
    main()
