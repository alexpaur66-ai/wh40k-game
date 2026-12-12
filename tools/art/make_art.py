#!/usr/bin/env python3
"""Generates the code-made art library into assets/gen/ and the manifest.

Every image has the id used in /mnt/project-files/design/art-audio/image-prompts.md
(the manifest maps file -> prompt id). A painted image dropped into assets/art/ with
the same path replaces the code-made one in the game (scripts/ui/art.gd).

Seeded and deterministic. Run from the repo root:
    python3 tools/art/make_art.py [kind ...]     kinds: units heroes objects strongholds
                                                  terrain emblems screens relics badges ui
    python3 tools/art/make_art.py units/choir_pilgrims objects/null_spire
                                                  only these images (units and objects)
A run that makes only some images updates just their entries in the manifest.
"""
import json
import math
import os
import sys

import numpy as np
from PIL import Image, ImageDraw, ImageFilter, ImageFont
from scipy import ndimage

sys.path.insert(0, os.path.dirname(__file__))
import artlib as A  # noqa: E402
import figures as F  # noqa: E402
import relic_icons as R  # noqa: E402
from artlib import (P_ARMOUR, P_CLOTH, P_DARK, P_FIRE, P_GLOW, P_HAIR,  # noqa: E402
                    P_METAL, P_PARCH, P_SKIN, P_TRIM)

OUT = "assets/gen"
MANIFEST = []
ONLY = {a.split("/")[0] for a in sys.argv[1:]}
ONLY_IDS = {}   # kind -> ids, for arguments like units/choir_pilgrims
for _a in sys.argv[1:]:
    if "/" in _a:
        ONLY_IDS.setdefault(_a.split("/")[0], set()).add(_a.split("/")[1])
DATA = {k: json.load(open(f"data/{k}.json")) for k in ("units", "factions", "heroes", "world")}


def rng_for(name):
    return np.random.default_rng(abs(hash_str(name)) % (2 ** 32))


def hash_str(s):
    h = 2166136261
    for ch in s.encode():
        h = (h ^ ch) * 16777619 % (2 ** 32)
    return h


def save(img, kind, name, prompt_id, note=""):
    path = f"{OUT}/{kind}/{name}.png"
    os.makedirs(os.path.dirname(path), exist_ok=True)
    img.save(path, optimize=True)
    MANIFEST.append({"file": f"{kind}/{name}.png", "prompt_id": prompt_id, "size": list(img.size), "note": note})


# --- unit specs ---------------------------------------------------------------
# Each spec: palette key, list of figure layers. A figure is (rig, params) where rig
# is "h" (humanoid), "walker", "tank", "defiler" or "spawn".

SM = dict(torso_w=16, hip_w=13, leg_w=12, arm_w=10, pauldron=11.5, head="helmet", head_r=7.5)
SOR = dict(torso_w=12.5, hip_w=11, leg_w=9, arm_w=7.5, pauldron=8, head="bob", head_r=7.2, tabard=True, robe=False)
CSM = dict(SM, head="skull", horns=True, spikes=True, seals=False)
ORK = dict(torso_w=19, hip_w=13, leg_w=11, arm_w=12, head="ork", head_r=8, hunch=0.6, torso_part=P_SKIN, arm_part=P_SKIN, leg_part=P_CLOTH, tusks=True, seals=False, pauldron=0)

UNITS = {
    # Adepta Sororitas
    "battle_sisters": ("sororitas", "squad", dict(SOR, weapon="bolter")),
    "seraphim": ("sororitas", "air", dict(SOR, weapon="pistol", weapon2="pistol", pack="jump", arm_pose="dual", cloak=True)),
    "retributors": ("sororitas", "squad3", dict(SOR, weapon="heavy", pack="back")),
    "exorcist": ("sororitas", "tank", {"style": "exorcist"}),
    "novitiates": ("sororitas", "squad", dict(SOR, weapon="sword", arm_pose="raise", weapon2="pistol", pauldron=0, robe=True)),
    "dominions": ("sororitas", "squad3", dict(SOR, weapon="flamer", cloak=True)),
    "celestian_sacresants": ("sororitas", "squad3", dict(SOR, weapon="hammer", arm_pose="raise", pauldron=9, halo=True)),
    "paragon_warsuits": ("sororitas", "walker", {"style": "dread"}),
    # Space Marines
    "scouts": ("space_marines", "squad3", dict(torso_w=12, hip_w=10, leg_w=7, arm_w=6, pauldron=6, head="bare", head_r=6.5, hood=True, hood_part=P_METAL, cloak=True, cloak_part=P_METAL, weapon="lasgun", weapon_scale=1.3, seals=False)),
    "tactical_marines": ("space_marines", "squad", dict(SM, weapon="bolter", pack="back", front=dict(banner=True, weapon="heavy", weapon_scale=1.3))),
    "terminators": ("space_marines", "duo", dict(SM, torso_w=26, hip_w=17, leg_w=13, arm_w=13, pauldron=19, hunch=0.5, weapon="bolter", weapon2="fist", weapon2_scale=2.2, arm_pose="raise", head_r=5.5, collar=True)),
    "dreadnought": ("space_marines", "walker", {"style": "dread"}),
    "intercessors": ("space_marines", "squad", dict(SM, weapon="bolter", pack="back", lean=0.2)),
    "assault_intercessors": ("space_marines", "squad3", dict(SM, weapon="chainsword", weapon2="pistol", arm_pose="raise", pack="back", lean=0.4)),
    "hellblasters": ("space_marines", "squad3", dict(SM, weapon="plasma", weapon_scale=1.45, pack="back")),
    "land_raider": ("space_marines", "tank", {"style": "land_raider"}),
    # Orks
    "gretchin": ("orks", "mob", dict(ORK, torso_w=10, hip_w=7, leg_w=5, arm_w=5, head="gretchin", head_r=7, hunch=0.4, tusks=False, torso_part=P_CLOTH, weapon="pistol", belt=False)),
    "boyz": ("orks", "mob", dict(ORK, weapon="choppa", weapon2="pistol", arm_pose="raise", lean=0.5)),
    "nobz": ("orks", "squad3", dict(ORK, torso_w=21, torso_part=P_METAL, arm_part=P_SKIN, weapon="choppa", arm_pose="raise", weapon2="fist", trophies=True, pauldron=10, pauldron_part=P_METAL)),
    "deff_dread": ("orks", "walker", {"style": "deff_dread"}),
    "stormboyz": ("orks", "air", dict(ORK, weapon="choppa", arm_pose="raise", pack="jump", lean=0.4)),
    "burna_boyz": ("orks", "squad3", dict(ORK, weapon="flamer", pack="back")),
    "killa_kans": ("orks", "walker", {"style": "killa_kan"}),
    "meganobz": ("orks", "squad3", dict(ORK, torso_w=22, hip_w=14, leg_w=11, torso_part=P_METAL, arm_part=P_METAL, leg_part=P_METAL, pauldron=13, pauldron_part=P_TRIM, weapon="shoota", collar=True)),
    # Chaos
    "cultists": ("chaos", "mob", dict(torso_w=11, hip_w=9, leg_w=6, arm_w=5, head="bare", head_r=6, hood=True, hood_part=P_CLOTH, torso_part=P_CLOTH, leg_part=P_DARK, arm_part=P_CLOTH, robe=True, weapon="lasgun", seals=False, eyes="glow")),
    "chaos_marines": ("chaos", "squad", dict(CSM, weapon="bolter", pack="reactor")),
    "possessed": ("chaos", "squad3", dict(CSM, arm_pose="reach", weapon="bone_claws", tentacles=3, extra_arms=1, lean=0.5, horns=True, arm_part=P_SKIN)),
    "helbrute": ("chaos", "walker", {"style": "helbrute"}),
    "raptors": ("chaos", "air", dict(CSM, weapon="chainsword", weapon2="pistol", arm_pose="raise", pack="jump")),
    "havocs": ("chaos", "squad3", dict(CSM, weapon="heavy", pack="reactor", front=dict(weapon_scale=1.9, lean=-0.1))),
    "chosen": ("chaos", "squad3", dict(CSM, weapon="bolter", horn_scale=1.9, cloak=True, front=dict(weapon="daemon_sword", weapon_scale=1.4, arm_pose="raise", weapon2="pistol", trophies=True))),
    "defiler": ("chaos", "defiler", {}),
    # Neutral
    "plague_zombies": ("zombie", "mob", dict(torso_w=10, hip_w=8, leg_w=6, arm_w=5, head="zombie", head_r=6.5, hunch=0.7, torso_part=P_CLOTH, arm_part=P_SKIN, leg_part=P_CLOTH, arm_pose="reach", weapon="none", seals=False, belt=False, lean=0.3)),
    "genestealers": ("genestealer", "mob", dict(torso_w=13, hip_w=9, leg_w=7, arm_w=6, head="stealer", head_r=7, hunch=1.0, torso_part=P_ARMOUR, arm_part=P_SKIN, leg_part=P_SKIN, arm_pose="reach", weapon="bone_claws", extra_arms=1, seals=False, belt=False, lean=0.6)),
    "necron_warriors": ("necron", "squad", dict(torso_w=11, hip_w=8, leg_w=4.5, arm_w=4, head="necron", head_r=6.5, torso_part=P_ARMOUR, arm_part=P_ARMOUR, leg_part=P_METAL, weapon="gauss", seals=False, belt=False)),
    # Neutral families and their bosses (data/neutrals.json). Painted cards replace these.
    "plaguebearers": ("zombie", "squad3", dict(torso_w=13, hip_w=11, leg_w=7, arm_w=6, head="zombie", head_r=7, horns=True, hunch=0.6, torso_part=P_SKIN, arm_part=P_SKIN, leg_part=P_SKIN, weapon="daemon_sword", arm_pose="raise", seals=False, belt=False, lean=0.3)),
    "beasts_of_nurgle": ("zombie", "beast", {"style": "slug"}),
    "great_unclean_one": ("zombie", "beast", {"style": "nurgle"}),
    "neophyte_hybrids": ("genestealer", "mob", dict(torso_w=11, hip_w=9, leg_w=6, arm_w=5, head="bald", head_r=6.5, torso_part=P_CLOTH, leg_part=P_CLOTH, arm_part=P_SKIN, weapon="lasgun", seals=False, eyes="glow")),
    "aberrants": ("genestealer", "squad3", dict(torso_w=18, hip_w=12, leg_w=10, arm_w=10, head="stealer", head_r=7, hunch=1.0, torso_part=P_SKIN, arm_part=P_SKIN, leg_part=P_CLOTH, weapon="hammer", weapon_scale=1.4, arm_pose="raise", seals=False, lean=0.4)),
    "patriarch": ("genestealer", "beast", {"style": "patriarch"}),
    "canoptek_scarabs": ("necron", "mob", dict(torso_w=12, hip_w=10, leg_w=4, arm_w=4, head="necron", head_r=5.5, hunch=1.6, torso_part=P_METAL, arm_part=P_ARMOUR, leg_part=P_ARMOUR, arm_pose="reach", weapon="claws", seals=False, belt=False, lean=0.9)),
    "lychguard": ("necron", "squad3", dict(torso_w=13, hip_w=9, leg_w=5, arm_w=5, head="necron", head_r=6.8, pauldron=7, torso_part=P_ARMOUR, arm_part=P_ARMOUR, leg_part=P_METAL, weapon="daemon_sword", weapon_scale=1.4, arm_pose="raise", seals=False, belt=False)),
    "necron_overlord": ("necron", "lord", dict(torso_w=13, hip_w=9, leg_w=5, arm_w=5, head="necron", head_r=7, crest=True, cloak=True, cloak_part=P_CLOTH, torso_part=P_ARMOUR, arm_part=P_ARMOUR, leg_part=P_METAL, weapon="staff", arm_pose="aim", halo=True, seals=False, belt=False)),
    "termagants": ("tyranid", "mob", dict(torso_w=10, hip_w=8, leg_w=6, arm_w=5, head="stealer", head_r=6, hunch=1.2, torso_part=P_ARMOUR, arm_part=P_SKIN, leg_part=P_SKIN, weapon="gauss", seals=False, belt=False, lean=0.6)),
    "tyranid_warriors": ("tyranid", "squad3", dict(torso_w=14, hip_w=10, leg_w=8, arm_w=7, head="stealer", head_r=7, hunch=0.8, torso_part=P_ARMOUR, arm_part=P_SKIN, leg_part=P_SKIN, weapon="bone_claws", weapon_scale=1.3, extra_arms=1, seals=False, belt=False, lean=0.3)),
    "carnifex": ("tyranid", "beast", {"style": "carnifex"}),
    "hive_tyrant": ("tyranid", "beast", {"style": "tyrant"}),
    # Campaign neutrals (data/campaign.json)
    "choir_pilgrims": ("ash_choir", "mob", dict(torso_w=11, hip_w=9, leg_w=6, arm_w=5, head="bare", head_r=6, hood=True, hood_part=P_PARCH, torso_part=P_PARCH, leg_part=P_CLOTH, arm_part=P_PARCH, robe=True, weapon="censer", arm_pose="raise", belt=False)),
    "choir_wardens": ("ash_choir", "squad3", dict(torso_w=12, hip_w=10, leg_w=7, arm_w=6, pauldron=5, head="bare", head_r=6.5, hood=True, hood_part=P_CLOTH, cloak=True, cloak_part=P_PARCH, torso_part=P_ARMOUR, weapon="lasgun", weapon_scale=1.2)),
    "choir_cantors": ("ash_choir", "squad3", dict(torso_w=13, hip_w=11, leg_w=7, arm_w=6, head="bare", head_r=6.5, hood=True, hood_part=P_PARCH, robe=True, cloak=True, cloak_part=P_CLOTH, torso_part=P_PARCH, arm_part=P_PARCH, leg_part=P_CLOTH, weapon="staff", arm_pose="aim", belt=False, front=dict(weapon="censer", arm_pose="raise"))),
    "repentia": ("penitent", "squad3", dict(torso_w=11.5, hip_w=10, leg_w=7.5, arm_w=6, pauldron=0, head="bare", head_r=6.6, torso_part=P_CLOTH, arm_part=P_SKIN, leg_part=P_SKIN, tabard=True, weapon="chainsword", weapon_scale=1.9, arm_pose="raise", lean=0.35)),
    "penitent_engine": ("penitent", "walker", {"style": "penitent"}),
    "chained_one": ("chained", "giant", {"style": "chained"}),
    "sentry_guns": ("sanctum_guns", "guns", {"style": "sentry"}),
    "lascannon_turrets": ("sanctum_guns", "guns", {"style": "lascannon"}),
    "ancient_at_stair": ("sanctum", "ancient", {"style": "ancient"}),
    "ancient": ("sanctum", "ancient", {"style": "ancient_worn"}),
    "ancient_ork": ("tin_boss", "ancient", {"style": "tin_boss"}),
    "ancient_chaos": ("unsleeping", "ancient", {"style": "unsleeping"}),
}

HEROES = {
    "canoness": ("sororitas", dict(SOR, weapon="power_sword", weapon2="pistol", arm_pose="raise", cloak=True, halo=True, pauldron=9)),
    "hospitaller": ("sororitas", dict(SOR, weapon="censer", weapon2="pistol", arm_pose="raise", robe=True, torso_part=P_PARCH, pauldron=6, halo=False, cloak=True)),
    "captain": ("space_marines", dict(SM, head="helmet", head_r=7, crest=True, weapon="power_sword", weapon2="pistol", arm_pose="raise", cloak=True, halo=True, pack="back")),
    "librarian": ("space_marines", dict(SM, head="helmet", head_r=7, halo=True, weapon="staff", arm_pose="aim", hood=True, hood_part=P_TRIM, cloak=True, pack="back")),
    "warboss": ("orks", dict(ORK, torso_w=22, torso_part=P_METAL, weapon="choppa", weapon2="fist", arm_pose="raise", trophies=True, pauldron=12, pauldron_part=P_TRIM, horns=False)),
    "weirdboy": ("orks", dict(ORK, weapon="staff", arm_pose="aim", torso_part=P_CLOTH, eyes=True, hunch=0.3)),
    "chaos_lord": ("chaos", dict(CSM, weapon="daemon_sword", arm_pose="raise", weapon2="claws", cloak=True, trophies=True, pack="reactor")),
    "sorcerer": ("chaos", dict(CSM, head="skull", weapon="staff", arm_pose="aim", cloak=True, robe=True, crest=True, pack="reactor")),
    "chaos_spawn": ("chaos", None),
}


def draw_rig(cv, rig, params, cx, base, H, rng):
    if rig == "h":
        p = dict(F.DEFAULT)
        p.update(params)
        p["knee_w"] = p["leg_w"]
        p["leg_w"] = p["leg_w"] * LIMB_SCALE
        p["arm_w"] = p["arm_w"] * LIMB_SCALE
        F.humanoid(cv, cx, base, H, p, rng)
    elif rig == "walker":
        F.walker(cv, cx, base, H, rng, params.get("style", "dread"))
    elif rig == "turret":
        F.turret(cv, cx, base, H, rng, params.get("style", "sentry"))
    elif rig == "tank":
        F.tank(cv, cx, base, H, rng, params.get("style", "exorcist"))
    elif rig == "defiler":
        F.defiler(cv, cx, base, H, rng)
    elif rig == "spawn":
        F.spawn(cv, cx, base, H, rng)
    elif rig == "beast":
        F.beast(cv, cx, base, H, rng, params.get("style", "nurgle"))


def layout(group, W, Hh):
    """Figure placements (cx, base, height, depth) back to front for a card.
    At most three figures; the front one fills about 70 % of the height."""
    if group in ("squad", "squad3", "mob"):
        return [(0.22, 0.74, 0.46, 0.45), (0.80, 0.76, 0.48, 0.42), (0.52, 0.98, 0.70, 0.0)]
    if group == "air":
        return [(0.26, 0.62, 0.42, 0.45), (0.60, 0.92, 0.66, 0.0)]
    if group == "duo":
        return [(0.24, 0.78, 0.52, 0.4), (0.56, 0.99, 0.70, 0.0)]
    if group in ("walker", "defiler"):
        return [(0.50, 0.95, 0.70, 0.0)]
    if group == "beast":   # one great monster filling the card
        return [(0.48, 0.97, 0.66, 0.0)]
    if group == "lord":    # one tall figure, like a hero
        return [(0.50, 0.98, 0.80, 0.0)]
    if group == "giant":   # a walker drawn wider and taller than the others: stand further back
        return [(0.47, 0.96, 0.54, 0.0)]
    if group == "ancient":   # as wide again, with a long gun out to the right and a standard above
        return [(0.41, 0.96, 0.50, 0.0)]
    if group == "guns":   # a battery of emplaced guns, each much wider than a man
        return [(0.26, 0.60, 0.26, 0.55), (0.62, 0.75, 0.34, 0.42), (0.40, 0.97, 0.50, 0.0)]
    if group == "tank":
        return [(0.50, 0.92, 0.42, 0.0)]
    return [(0.5, 0.95, 0.7, 0.0)]


FIGURE_FILL = 0.75   # how far shadows lift to the body colour (0 = pure silhouette)
LIMB_SCALE = 1.5     # limbs drawn this much thicker than the base spec
GROUND_DIM = 1.0     # card backdrops are darkened so the figure stands out


def figure_layer(W, Hh, pal_key, rig, params, cx, base, H, depth, rng, smoke_col):
    cv = A.Canvas(W, Hh)
    draw_rig(cv, rig, params, cx, base, H, rng)
    return A.shade_figure(cv, A.FACTION_PARTS[pal_key], A.FACTION_RIM[pal_key], rng=rng, depth=depth, smoke_col=smoke_col, fill=FIGURE_FILL)


def card_backdrop(W, Hh, pal_key, rng, horizon=0.62):
    sky = A.smoke_backdrop(W, Hh, pal_key, rng, horizon=horizon, skyline=lambda w, h, r: A.ruins_skyline(w, h, r, base=horizon + 0.03))
    # darker and flatter than the figure in front of it
    mean = sky.mean(axis=(0, 1), keepdims=True)
    return (sky * 0.7 + mean * 0.3) * GROUND_DIM


def painterly(rgb, rng):
    """Breaks flat fills into brush-like patches: a mode filter, then smoke haze."""
    img = A.to_img(rgb).filter(ImageFilter.ModeFilter(7))
    out = np.asarray(img, np.float32) / 255.0
    out = out * 0.75 + rgb * 0.25
    h, w = rgb.shape[:2]
    haze = A.warp(A.fbm(h, w, 4, 5, rng), A.fbm(h, w, 7, 3, rng), A.fbm(h, w, 7, 3, rng), w * 0.15)
    haze = np.clip((haze - 0.45) * 1.6, 0, 1) * 0.28
    return out * (1 - haze[..., None]) + haze[..., None] * A.hexc("#5a3a26")


def finish(rgb, rng, embers=60, dissolve_from=0.82):
    h, w = rgb.shape[:2]
    rgb = painterly(rgb, rng)
    rgb = A.embers(rgb, embers, rng, (0, 0.1, 1, 1), size=(w / 400, w / 140))
    # smoke over the bottom so feet dissolve
    sm = A.fbm(h, w, 5, 5, rng)
    yy = np.linspace(0, 1, h, dtype=np.float32)[:, None]
    fog = np.clip((yy - dissolve_from) / (1 - dissolve_from), 0, 1) * (0.5 + 0.7 * sm)
    rgb = rgb * (1 - np.clip(fog, 0, 0.92)[..., None]) + np.clip(fog, 0, 0.92)[..., None] * A.UMBER * 0.5
    rgb = A.vignette(rgb, 0.65)
    rgb = A.grain(rgb, 0.03, rng)
    return rgb


def make_unit(uid):
    pal, group, params = UNITS[uid]
    rng = rng_for("unit-" + uid)
    W, Hh = 1024, 1280
    rgb = card_backdrop(W, Hh, pal, rng)
    # a soft fire glow behind the front figure, so its dark edge reads against light
    yy, xx = np.mgrid[0:Hh, 0:W].astype(np.float32)
    glow = np.exp(-(((xx - W * 0.52) / (W * 0.42)) ** 2 + ((yy - Hh * 0.42) / (Hh * 0.36)) ** 2))
    rgb += glow[..., None] * A.hexc(A.FACTION_SKY[pal][1]) * 0.45
    smoke_col = A.hexc(A.FACTION_SKY[pal][0]) * 2.0
    rig = {"walker": "walker", "giant": "walker", "ancient": "walker", "guns": "turret", "tank": "tank", "defiler": "defiler", "beast": "beast"}.get(group, "h")
    for (fx, fy, fh, depth) in layout(group, W, Hh):
        p = {k: v for k, v in params.items() if k != "front"}
        if depth == 0.0 and "front" in params:
            p.update(params["front"])
        if rig == "h":
            p["stance"] = rng.uniform(0.7, 1.2)
            p["aim"] = p.get("aim", -0.1) + rng.uniform(-0.1, 0.06)
        fr = np.random.default_rng(rng.integers(1 << 30))
        frgb, fa = figure_layer(W, Hh, pal, rig, p, fx * W, fy * Hh, fh * Hh, depth, fr, smoke_col)
        rgb = A.composite(rgb, frgb, fa)
    rgb = finish(rgb, rng)
    img = A.to_img(rgb).resize((256, 320), Image.LANCZOS)
    save(img, "units", uid, "U-" + uid)


HERO_H = 1.2
HERO_BASE = 1.3


def make_hero(cid):
    pal, params = HEROES[cid]
    rng = rng_for("hero-" + cid)
    W, Hh = 1024, 1280
    rgb = card_backdrop(W, Hh, pal, rng, horizon=0.75)
    # a pale glow behind the head
    yy, xx = np.mgrid[0:Hh, 0:W].astype(np.float32)
    glow = np.exp(-(((xx - W * 0.46) / (W * 0.32)) ** 2 + ((yy - Hh * 0.30) / (Hh * 0.26)) ** 2))
    rgb += glow[..., None] * A.hexc(A.FACTION_RIM[pal]) * 0.35
    if params is None:
        frgb, fa = figure_layer(W, Hh, pal, "spawn", {}, W * 0.5, Hh * 1.02, Hh * 0.95, 0.0, rng, None)
    else:
        # waist-up: a tall figure whose feet are far below the frame
        frgb, fa = figure_layer(W, Hh, pal, "h", dict(params, stance=0.8, scale_head=1.15), W * 0.42, Hh * HERO_BASE, Hh * HERO_H, 0.0, rng, None)
    rgb = A.composite(rgb, frgb, fa)
    rgb = finish(rgb, rng, embers=80, dissolve_from=0.78)
    img = A.to_img(rgb)
    save(img.resize((512, 640), Image.LANCZOS), "heroes", cid, f"H-{cid}-01")
    # medallion: circular crop around the head
    if params is None:
        box = (W * 0.18, Hh * 0.05, W * 0.82, Hh * 0.05 + W * 0.64)
    else:
        u = Hh * HERO_H / 100
        hx = W * 0.42 + (2 + params.get("hunch", 0) * 9) * u
        hy = Hh * HERO_BASE + (-88 + params.get("hunch", 0) * 12) * u
        r = 19 * u
        box = (hx - r, hy - r * 0.95, hx + r, hy + r * 1.05)
    crop = img.crop(tuple(int(v) for v in box)).resize((128, 128), Image.LANCZOS)
    mask = Image.new("L", (512, 512), 0)
    ImageDraw.Draw(mask).ellipse([6, 6, 506, 506], fill=255)
    crop.putalpha(mask.resize((128, 128), Image.LANCZOS))
    save(crop, "heroes", cid + "_medallion", f"H-{cid}-01", "circle crop of the portrait")


# --- props: map objects and strongholds -------------------------------------


def prop_render(draw_fn, size, pal, rim, rng, glow_col=None):
    """Draws a prop with draw_fn(cv, W) on a transparent ground, lit like the figures."""
    W = size * 4
    cv = A.Canvas(W, W)
    draw_fn(cv, W, rng)
    parts = dict(A.FACTION_PARTS[pal])
    if glow_col:
        parts[P_GLOW] = glow_col
    rgb, a = A.shade_figure(cv, parts, rim, rng=rng, hatch=True)
    rgb = A.vignette(rgb, 0.0)
    # soft contact shadow
    yy, xx = np.mgrid[0:W, 0:W].astype(np.float32)
    sh = np.exp(-(((xx - W / 2) / (W * 0.42)) ** 2 + ((yy - W * 0.88) / (W * 0.07)) ** 2)) * 0.75
    alpha = np.clip(a + sh * (1 - a), 0, 1)
    rgb = rgb * (a / np.maximum(alpha, 1e-4))[..., None]
    img = A.to_img(A.grain(rgb, 0.02, rng), alpha)
    return img.resize((size, size), Image.LANCZOS)


def _P(W):
    return lambda x, y: (W * (0.5 + x / 200.0), W * (0.86 + y / 200.0))


def obj_manufactorum(cv, W, rng):
    P = _P(W)
    cv.poly([P(-70, 0), P(70, 0), P(70, -60), P(30, -80), P(30, -60), P(-10, -80), P(-10, -60), P(-50, -80), P(-70, -60)], P_ARMOUR)
    for x in (-40, 40):
        cv.poly([P(x - 8, -60), P(x + 8, -60), P(x + 6, -150), P(x - 6, -150)], P_METAL)
        cv.glow_dot(P(x, -152), W * 0.01)
    for k in range(4):
        cv.poly([P(-55 + k * 30, -40), P(-40 + k * 30, -40), P(-40 + k * 30, -20), P(-55 + k * 30, -20)], P_FIRE)
        cv.glow_dot(P(-47 + k * 30, -30), W * 0.02)
    c = P(0, -40)
    cv.ellipse([c[0] - W * 0.06, c[1] - W * 0.06, c[0] + W * 0.06, c[1] + W * 0.06], P_TRIM)


def obj_refinery(cv, W, rng):
    P = _P(W)
    for x, r in ((-40, 34), (30, 40)):
        cv.ellipse([*P(x - r, -2 * r - 4), *P(x + r, -4)], P_METAL)
        cv.detail([P(x - r, -r - 4), P(x + r, -r - 4)])
    cv.poly([P(60, 0), P(70, 0), P(70, -150), P(60, -150)], P_DARK)
    pts = [P(65, -150)] + [P(65 + rng.uniform(-14, 14), -150 - k * 10) for k in range(1, 6)]
    cv.poly([P(56, -150), P(74, -150), P(66, -205)], P_FIRE, outline=False)
    cv.glow_dot(P(65, -165), W * 0.04)
    cv.line([P(-40, -40), P(30, -40)], P_TRIM, W * 0.02)


def obj_reliquary(cv, W, rng):
    P = _P(W)
    cv.poly([P(-55, 0), P(55, 0), P(55, -90), P(0, -150), P(-55, -90)], P_ARMOUR)
    cv.poly([P(-25, 0), P(25, 0), P(25, -70), P(0, -95), P(-25, -70)], P_TRIM)
    cv.glow_dot(P(0, -50), W * 0.05)
    for x in (-40, 40):
        cv.poly([P(x - 3, -2), P(x + 3, -2), P(x + 3, -20), P(x - 3, -20)], P_PARCH)
        cv.glow_dot(P(x, -24), W * 0.012)
    c = P(0, -120)
    cv.ellipse([c[0] - W * 0.04, c[1] - W * 0.04, c[0] + W * 0.04, c[1] + W * 0.04], P_PARCH)


def obj_memorial(cv, W, rng):
    P = _P(W)
    cv.poly([P(-50, 0), P(50, 0), P(40, -20), P(-40, -20)], P_ARMOUR)
    cv.poly([P(-22, -20), P(22, -20), P(16, -120), P(-16, -120)], P_ARMOUR)
    for k in range(5):
        cv.detail([P(-14, -35 - k * 15), P(14, -35 - k * 15)])
    cv.ellipse([*P(-12, -150), *P(12, -126)], P_METAL)
    cv.poly([P(-14, -128), P(14, -128), P(10, -120), P(-10, -120)], P_METAL)
    for x in (-36, 30):
        cv.glow_dot(P(x, -26), W * 0.012)
    cv.poly([P(22, -100), P(60, -96), P(56, -70), P(22, -76)], P_CLOTH)


def obj_waystone(cv, W, rng):
    P = _P(W)
    cv.poly([P(-30, 0), P(30, 0), P(22, -150), P(0, -175), P(-22, -150)], P_DARK)
    for k in range(4):
        cv.glow_dot(P(rng.uniform(-10, 10), -40 - k * 30), W * 0.018)
    cv.detail([P(-10, -20), P(-6, -160)])


def obj_cache(cv, W, rng):
    P = _P(W)
    for (x, y, w, h) in ((-60, 0, 60, 40), (0, 0, 64, 46), (-34, -40, 56, 38)):
        cv.poly([P(x, y), P(x + w, y), P(x + w, y - h), P(x, y - h)], P_METAL)
        cv.detail([P(x, y - h / 2), P(x + w, y - h / 2)])
        cv.poly([P(x + w * 0.4, y - h * 0.62), P(x + w * 0.6, y - h * 0.62), P(x + w * 0.6, y - h * 0.38), P(x + w * 0.4, y - h * 0.38)], P_TRIM)
    cv.poly([P(-50, -78), P(50, -84), P(66, -40), P(-66, -30)], P_CLOTH)


def obj_pit(cv, W, rng):
    P = _P(W)
    cv.ellipse([*P(-80, -50), *P(80, 0)], P_DARK)
    cv.ellipse([*P(-60, -42), *P(60, -8)], P_FIRE)
    for k in range(5):
        x = -60 + k * 30
        cv.poly([P(x - 4, -22), P(x + 4, -22), P(x + 6 + rng.uniform(-6, 6), -70), P(x - 2, -66)], P_SKIN)
    for x in (-70, 66):
        cv.poly([P(x - 4, -20), P(x + 4, -20), P(x + 2, -80), P(x - 6, -76)], P_METAL)
    for k in range(4):
        cv.glow_dot(P(rng.uniform(-40, 40), -30), W * 0.02)


def obj_gslair(cv, W, rng):
    P = _P(W)
    cv.poly([P(-80, 0), P(80, 0), P(60, -70), P(10, -100), P(-50, -80)], P_ARMOUR)
    cv.ellipse([*P(-40, -70), *P(40, -6)], P_DARK)
    for k in range(6):
        a = k / 6 * math.pi
        cv.poly([P(math.cos(a) * 44, -38 - math.sin(a) * 34), P(math.cos(a) * 60, -38 - math.sin(a) * 50), P(math.cos(a + 0.2) * 44, -38 - math.sin(a + 0.2) * 34)], P_SKIN)
    cv.glow_dot(P(-8, -34), W * 0.025)
    cv.glow_dot(P(10, -34), W * 0.025)


def obj_tomb(cv, W, rng):
    P = _P(W)
    for k in range(4):
        w = 80 - k * 18
        cv.poly([P(-w, -k * 34), P(w, -k * 34), P(w - 10, -(k + 1) * 34), P(-w + 10, -(k + 1) * 34)], P_DARK)
        cv.detail([P(-w + 8, -k * 34 - 17), P(w - 8, -k * 34 - 17)])
    cv.poly([P(-14, 0), P(14, 0), P(14, -40), P(-14, -40)], P_METAL)
    for k in range(4):
        cv.glow_dot(P(0, -50 - k * 22), W * 0.016)
    cv.glow_dot(P(0, -20), W * 0.03)


def obj_hab(cv, W, rng):
    P = _P(W)
    cv.poly([P(-70, 0), P(60, 0), P(60, -100), P(30, -120), P(10, -96), P(-20, -130), P(-70, -96)], P_ARMOUR)
    for r in range(3):
        for c in range(4):
            box = [P(-58 + c * 28, -22 - r * 28), P(-44 + c * 28, -22 - r * 28), P(-44 + c * 28, -38 - r * 28), P(-58 + c * 28, -38 - r * 28)]
            cv.poly(box, P_FIRE if (r + c) % 3 == 0 else P_DARK)
    for k in range(3):
        x = -40 + k * 40
        cv.poly([P(x - 5, 0), P(x + 5, 0), P(x + 3 + rng.uniform(-4, 4), -30), P(x - 3, -28)], P_SKIN)
    for k in range(3):
        cv.glow_dot(P(rng.uniform(-50, 40), -30 - rng.uniform(0, 60)), W * 0.014)


def obj_lost_wargear(cv, W, rng):
    """A blade and a torn standard left standing in the rubble."""
    P = _P(W)
    cv.poly([P(-70, 0), P(-48, -22), P(-10, -30), P(36, -24), (P(72, 0))], P_DARK)
    # the standard
    cv.line([P(26, -10), P(34, -150)], P_METAL, W * 0.022)
    cv.poly([P(34, -148), P(84, -138), P(78, -112), P(86, -92), P(62, -86), P(54, -70), P(38, -84)], P_CLOTH)
    cv.detail([P(44, -134), P(50, -90)])
    cv.detail([P(62, -132), P(66, -96)])
    # the sword, point down
    cv.poly([P(-30, -22), P(-22, -22), P(-18, -120), P(-34, -120)], P_METAL)
    cv.detail([P(-26, -30), P(-26, -116)])
    cv.poly([P(-52, -120), P(0, -120), P(0, -130), P(-52, -130)], P_TRIM)
    cv.poly([P(-30, -130), P(-22, -130), P(-22, -160), P(-30, -160)], P_DARK)
    cv.ellipse([P(-34, -172)[0], P(-34, -172)[1], P(-18, -156)[0], P(-18, -156)[1]], P_TRIM)
    for (x, y) in ((-26, -100), (-26, -70), (40, -118), (-60, -40), (10, -50)):
        cv.glow_dot(P(x + rng.uniform(-3, 3), y), W * 0.016)


def obj_pilgrims_gate(cv, W, rng):
    P = _P(W)
    for x in (-62, 36):
        cv.poly([P(x, 0), P(x + 26, 0), P(x + 23, -118), P(x + 3, -118)], P_ARMOUR)
        cv.detail([P(x + 4, -40), P(x + 22, -40)])
        cv.detail([P(x + 4, -80), P(x + 22, -80)])
    cv.poly([P(-72, -118), P(72, -118), P(60, -146), P(0, -176), P(-60, -146)], P_ARMOUR)
    cv.line([P(-64, -122), P(64, -122)], P_TRIM, W * 0.02)
    cv.poly([P(-36, 0), P(36, 0), P(36, -96), P(0, -116), P(-36, -96)], P_DARK)
    c = P(0, -146)
    cv.ellipse([c[0] - W * 0.035, c[1] - W * 0.035, c[0] + W * 0.035, c[1] + W * 0.035], P_TRIM)
    for x in (-22, -6, 12, 26):
        cv.poly([P(x - 2, -2), P(x + 2, -2), P(x + 2, -14), P(x - 2, -14)], P_PARCH)
        cv.glow_dot(P(x, -18), W * 0.012)


def obj_candle_mile(cv, W, rng):
    P = _P(W)
    cv.poly([P(-88, 0), P(88, 0), P(88, -64), P(-88, -64)], P_ARMOUR)
    cv.poly([P(-92, -64), P(92, -64), P(86, -78), P(-86, -78)], P_METAL)
    for k in range(5):
        x = -68 + k * 34
        cv.poly([P(x - 11, -8), P(x + 11, -8), P(x + 11, -44), P(x, -56), P(x - 11, -44)], P_DARK)
        cv.poly([P(x - 2, -10), P(x + 2, -10), P(x + 2, -26), P(x - 2, -26)], P_PARCH)
        cv.glow_dot(P(x, -31), W * 0.016)
    cv.detail([P(-88, -4), P(88, -4)])


def obj_kneeling_stone(cv, W, rng):
    P = _P(W)
    cv.poly([P(-18, -20), P(18, -20), P(13, -128), P(0, -150), P(-13, -128)], P_ARMOUR)
    for k in range(4):
        cv.detail([P(-10, -44 - k * 20), P(10, -44 - k * 20)])
    c = P(0, -150)
    cv.ellipse([c[0] - W * 0.055, c[1] - W * 0.055, c[0] + W * 0.055, c[1] + W * 0.055], P_TRIM)
    cv.glow_dot(c, W * 0.02)
    cv.poly([P(-76, 0), P(76, 0), P(60, -26), P(-60, -26)], P_METAL)
    for x in (-30, 30):
        cv.ellipse([*P(x - 17, -24), *P(x + 17, -10)], P_DARK)
    for x in (-66, 62):
        cv.poly([P(x - 2, -2), P(x + 2, -2), P(x + 2, -16), P(x - 2, -16)], P_PARCH)
        cv.glow_dot(P(x, -20), W * 0.012)


def obj_choir_band(cv, W, rng):
    P = _P(W)
    # two pilgrim tents, a banner and a watch-fire
    cv.poly([P(-84, 0), P(-14, 0), P(-48, -78)], P_PARCH)
    cv.poly([P(-56, 0), P(-42, 0), P(-48, -40)], P_DARK)
    cv.poly([P(6, 0), P(80, 0), P(42, -66)], P_CLOTH)
    cv.poly([P(36, 0), P(50, 0), P(42, -34)], P_DARK)
    cv.line([P(-4, 0), P(-4, -170)], P_METAL, W * 0.014)
    cv.poly([P(-4, -168), P(40, -160), P(34, -112), P(18, -122), P(-4, -110)], P_PARCH)
    c = P(16, -140)
    cv.ellipse([c[0] - W * 0.03, c[1] - W * 0.03, c[0] + W * 0.03, c[1] + W * 0.03], P_TRIM)
    cv.poly([P(-12, 0), P(8, 0), P(4, -14), P(-8, -14)], P_METAL)
    cv.poly([P(-8, -14), P(4, -14), P(-2, -40)], P_FIRE, outline=False)
    cv.glow_dot(P(-2, -22), W * 0.03)


def obj_feral_camp(cv, W, rng):
    P = _P(W)
    # scrap hut, a tusked totem and a cook-fire
    cv.poly([P(-80, 0), P(-6, 0), P(-12, -58), P(-44, -84), P(-78, -52)], P_ARMOUR)
    cv.poly([P(-52, 0), P(-30, 0), P(-30, -36), P(-52, -36)], P_DARK)
    cv.detail([P(-76, -30), P(-10, -34)])
    cv.poly([P(24, 0), P(44, 0), P(42, -150), P(26, -150)], P_METAL)
    for k in range(3):
        cv.poly([P(14 + k * 4, -60 - k * 26), P(54 - k * 4, -66 - k * 26), P(52 - k * 4, -52 - k * 26), P(16 + k * 4, -46 - k * 26)], P_CLOTH if k % 2 else P_TRIM)
    c = P(34, -160)
    cv.ellipse([c[0] - W * 0.07, c[1] - W * 0.06, c[0] + W * 0.07, c[1] + W * 0.06], P_SKIN)
    cv.poly([P(20, -150), P(27, -150), P(22, -174)], P_PARCH)
    cv.poly([P(41, -150), P(48, -150), P(46, -174)], P_PARCH)
    cv.glow_dot(P(28, -164), W * 0.012)
    cv.glow_dot(P(40, -164), W * 0.012)
    cv.poly([P(60, 0), P(84, 0), P(72, -34)], P_FIRE, outline=False)
    cv.glow_dot(P(72, -14), W * 0.03)


def obj_turned_den(cv, W, rng):
    P = _P(W)
    # a broken bunker of the old garrison under an eight-pointed star
    cv.poly([P(-84, 0), P(84, 0), P(74, -52), P(30, -70), P(10, -50), P(-30, -74), P(-76, -48)], P_ARMOUR)
    cv.poly([P(-22, 0), P(22, 0), P(22, -38), P(-22, -38)], P_DARK)
    cv.detail([P(-80, -24), P(80, -24)])
    cv.line([P(0, -60), P(0, -176)], P_METAL, W * 0.014)
    c = P(0, -150)
    for k in range(8):
        a = k * math.pi / 4
        r = (34 if k % 2 == 0 else 24) * W / 200.0
        cv.line([c, (c[0] + math.cos(a) * r, c[1] + math.sin(a) * r)], P_TRIM, W * 0.016)
    cv.ellipse([c[0] - W * 0.035, c[1] - W * 0.035, c[0] + W * 0.035, c[1] + W * 0.035], P_CLOTH)
    cv.glow_dot(c, W * 0.02)
    cv.glow_dot(P(0, -18), W * 0.03)
    for x in (-56, 54):
        cv.poly([P(x - 5, -50), P(x + 5, -50), P(x + 3, -96), P(x - 3, -96)], P_METAL)
        cv.glow_dot(P(x, -100), W * 0.012)


def obj_choir_watch(cv, W, rng):
    P = _P(W)
    # a pass between two crags, closed by a palisade with a gate and a watch-fire on a pole
    cv.poly([P(-96, 0), P(-40, 0), P(-48, -70), P(-66, -128), P(-84, -96), P(-96, -40)], P_ARMOUR)
    cv.poly([P(40, 0), P(96, 0), P(96, -52), P(80, -112), P(60, -134), P(46, -66)], P_ARMOUR)
    cv.detail([P(-90, -50), P(-56, -64)])
    cv.detail([P(52, -60), P(90, -70)])
    for k in range(7):
        x = -39 + k * 13
        cv.poly([P(x - 5, 0), P(x + 5, 0), P(x + 5, -52 - (k % 2) * 6), P(x, -62 - (k % 2) * 6), P(x - 5, -52 - (k % 2) * 6)], P_METAL)
    cv.poly([P(-12, 0), P(12, 0), P(12, -36), P(-12, -36)], P_DARK)
    cv.line([P(-44, -30), P(44, -30)], P_CLOTH, W * 0.014)
    cv.line([P(26, -40), P(26, -168)], P_METAL, W * 0.014)
    cv.poly([P(16, -168), P(36, -168), P(32, -152), P(20, -152)], P_METAL)
    cv.poly([P(19, -168), P(33, -168), P(26, -198)], P_FIRE, outline=False)
    cv.glow_dot(P(26, -176), W * 0.034)
    cv.poly([P(-26, -62), P(-26, -128), P(-58, -120), P(-52, -98), P(-58, -78)], P_PARCH)
    c = P(-42, -100)
    cv.ellipse([c[0] - W * 0.026, c[1] - W * 0.026, c[0] + W * 0.026, c[1] + W * 0.026], P_TRIM)


def obj_great_congregation(cv, W, rng):
    P = _P(W)
    # tiers of an amphitheatre full of candles under one tall standard
    for k in range(4):
        y = -k * 26
        half = 94 - k * 17
        cv.poly([P(-half, y), P(half, y), P(half - 9, y - 24), P(-half + 9, y - 24)], P_ARMOUR if k % 2 == 0 else P_METAL)
        n = 9 - k * 2
        for j in range(n):
            x = -half + 14 + j * (2 * half - 28) / max(n - 1, 1)
            cv.poly([P(x - 3, y - 26), P(x + 3, y - 26), P(x + 2, y - 44), P(x - 2, y - 44)], P_PARCH)
            cv.glow_dot(P(x, y - 49), W * 0.012)
    cv.line([P(0, -104), P(0, -196)], P_METAL, W * 0.016)
    cv.poly([P(0, -194), P(46, -186), P(40, -136), P(22, -148), P(0, -134)], P_PARCH)
    cv.poly([P(0, -194), P(-46, -186), P(-40, -136), P(-22, -148), P(0, -134)], P_PARCH)
    c = P(0, -166)
    cv.ellipse([c[0] - W * 0.04, c[1] - W * 0.04, c[0] + W * 0.04, c[1] + W * 0.04], P_TRIM)
    cv.glow_dot(c, W * 0.022)


def obj_hymnal_wall(cv, W, rng):
    P = _P(W)
    # a cliff cut smooth and carved from top to bottom, with candles at its foot
    cv.poly([P(-90, 0), P(90, 0), P(84, -150), P(40, -176), P(-30, -168), P(-86, -140)], P_ARMOUR)
    cv.poly([P(-70, -8), P(70, -8), P(66, -140), P(-66, -134)], P_METAL)
    for k in range(9):
        y = -22 - k * 13
        x0 = -60 + (k % 3) * 4
        cv.detail([P(x0, y), P(x0 + 44 + (k * 7) % 30, y)])
        cv.detail([P(x0 + 56 + (k * 5) % 20, y), P(60 - (k % 2) * 8, y)])
    for x in (-74, -48, -8, 30, 64):
        cv.poly([P(x - 2, -2), P(x + 2, -2), P(x + 2, -15), P(x - 2, -15)], P_PARCH)
        cv.glow_dot(P(x, -19), W * 0.012)


def obj_lantern_stair(cv, W, rng):
    P = _P(W)
    # a stair cut up a ridge, with an iron lantern at every landing
    cv.poly([P(-96, 0), P(96, 0), P(96, -160), P(62, -176), P(20, -120), P(-30, -90), P(-70, -40)], P_ARMOUR)
    steps = [(-78, -4), (-52, -34), (-22, -62), (10, -92), (40, -124), (70, -154)]
    for i in range(len(steps) - 1):
        (x0, y0), (x1, y1) = steps[i], steps[i + 1]
        cv.poly([P(x0, y0), P(x1, y0), P(x1, y1), P(x1 + 10, y1), P(x1 + 10, y0 + 6), P(x0, y0 + 6)], P_METAL)
    for x, y in steps:
        cv.line([P(x + 4, y), P(x + 4, y - 26)], P_METAL, W * 0.012)
        cv.poly([P(x - 1, y - 26), P(x + 9, y - 26), P(x + 7, y - 38), P(x + 1, y - 38)], P_TRIM)
        cv.glow_dot(P(x + 4, y - 31), W * 0.016)


def obj_sanctorum(cv, W, rng):
    P = _P(W)
    # a domed shrine between two bell towers, three doors, the middle one lit
    for x in (-88, 60):
        cv.poly([P(x, 0), P(x + 28, 0), P(x + 26, -132), P(x + 14, -160), P(x + 2, -132)], P_ARMOUR)
        cv.poly([P(x + 9, -96), P(x + 19, -96), P(x + 19, -116), P(x + 14, -122), P(x + 9, -116)], P_DARK)
        cv.detail([P(x + 3, -60), P(x + 25, -60)])
    cv.poly([P(-62, 0), P(62, 0), P(62, -84), P(-62, -84)], P_METAL)
    cv.poly([P(-66, -84), P(66, -84), P(60, -96), P(-60, -96)], P_ARMOUR)
    dome = [P(-44, -96)]
    for k in range(0, 13):
        a = math.pi - k * math.pi / 12
        dome.append(P(math.cos(a) * 44, -96 - math.sin(a) * 56))
    cv.poly(dome, P_TRIM)
    cv.line([P(0, -152), P(0, -190)], P_METAL, W * 0.014)
    cv.glow_dot(P(0, -190), W * 0.022)
    for x, lit in ((-40, False), (0, True), (40, False)):
        cv.poly([P(x - 12, 0), P(x + 12, 0), P(x + 12, -44), P(x, -58), P(x - 12, -44)], P_FIRE if lit else P_DARK, outline=not lit)
    cv.glow_dot(P(0, -24), W * 0.04)
    cv.poly([P(-72, 0), P(72, 0), P(78, 8), P(-78, 8)], P_ARMOUR)
    for x in (-20, 20):
        cv.poly([P(x - 2, -2), P(x + 2, -2), P(x + 2, -14), P(x - 2, -14)], P_PARCH)
        cv.glow_dot(P(x, -18), W * 0.012)


def obj_penitent_gate(cv, W, rng):
    P = _P(W)
    # a shut and barred gate in a high wall, hung with red rags, a brazier on each side
    cv.poly([P(-96, 0), P(96, 0), P(96, -128), P(-96, -128)], P_ARMOUR)
    for k in range(6):
        x = -96 + k * 34
        cv.poly([P(x, -128), P(x + 20, -128), P(x + 20, -146), P(x, -146)], P_ARMOUR)
    cv.detail([P(-94, -44), P(94, -44)])
    cv.detail([P(-94, -88), P(94, -88)])
    cv.poly([P(-40, 0), P(40, 0), P(40, -84), P(0, -108), P(-40, -84)], P_METAL)
    cv.line([P(0, 0), P(0, -104)], P_DARK, W * 0.012)
    for y in (-26, -58):
        cv.poly([P(-44, y), P(44, y), P(44, y - 10), P(-44, y - 10)], P_DARK)
    for x in (-28, 28):
        cv.poly([P(x - 5, -110), P(x + 5, -110), P(x + 7, -72), P(x + 1, -62), P(x - 6, -74)], P_CLOTH)
    for x in (-66, 66):
        cv.poly([P(x - 9, 0), P(x + 9, 0), P(x + 5, -30), P(x - 5, -30)], P_METAL)
        cv.poly([P(x - 10, -30), P(x + 10, -30), P(x + 7, -40), P(x - 7, -40)], P_DARK)
        cv.poly([P(x - 7, -40), P(x + 7, -40), P(x + rng.uniform(-3, 3), -70)], P_FIRE, outline=False)
        cv.glow_dot(P(x, -48), W * 0.03)


def obj_penitent_postern(cv, W, rng):
    P = _P(W)
    # a narrow iron door at the foot of the wall, between two buttresses, under one lamp
    cv.poly([P(-96, 0), P(96, 0), P(96, -150), P(-96, -150)], P_ARMOUR)
    cv.detail([P(-94, -50), P(94, -50)])
    cv.detail([P(-94, -100), P(94, -100)])
    for x in (-58, 58):
        cv.poly([P(x - 16, 0), P(x + 16, 0), P(x + 10, -168), P(x - 10, -168)], P_METAL)
    cv.poly([P(-18, 0), P(18, 0), P(18, -52), P(0, -66), P(-18, -52)], P_DARK)
    cv.poly([P(-14, -2), P(14, -2), P(14, -50), P(0, -60), P(-14, -50)], P_METAL)
    for y in (-16, -36):
        cv.poly([P(-18, y), P(18, y), P(18, y - 6), P(-18, y - 6)], P_DARK)
    cv.poly([P(-5, -112), P(5, -112), P(7, -78), P(1, -70), P(-6, -80)], P_CLOTH)
    cv.poly([P(-6, -84), P(6, -84), P(4, -96), P(-4, -96)], P_TRIM)
    cv.glow_dot(P(0, -86), W * 0.024)


def obj_field_of_staves(cv, W, rng):
    P = _P(W)
    # hundreds of pilgrim staves planted in the ground, each with its ribbon
    cv.poly([P(-92, 0), P(92, 0), P(70, -22), P(-70, -22)], P_ARMOUR)
    for k in range(13):
        x = -80 + k * 13.4 + rng.uniform(-3, 3)
        top = -70 - rng.uniform(0, 70) - (40 if k % 4 == 1 else 0)
        base = -4 - (k % 3) * 6
        cv.line([P(x, base), P(x + rng.uniform(-4, 4), top)], P_METAL, W * 0.011)
        if k % 2 == 0:
            cv.poly([P(x, top + 6), P(x + 16, top + 12), P(x + 12, top + 22), P(x, top + 18)], P_CLOTH if k % 4 == 0 else P_PARCH)
        if k % 5 == 2:
            cv.glow_dot(P(x, top - 3), W * 0.014)


def obj_last_well(cv, W, rng):
    P = _P(W)
    # a covered well with rows of small cairns behind it
    for row in range(3):
        for k in range(6 - row):
            x = -84 + row * 14 + k * 30
            y = -44 - row * 22
            cv.poly([P(x, y), P(x + 14, y), P(x + 7, y - 14)], P_ARMOUR)
    cv.poly([P(-34, 0), P(34, 0), P(30, -34), P(-30, -34)], P_METAL)
    cv.detail([P(-32, -16), P(32, -16)])
    cv.ellipse([*P(-24, -42), *P(24, -28)], P_DARK)
    for x in (-30, 26):
        cv.poly([P(x, -30), P(x + 5, -30), P(x + 5, -104), P(x, -104)], P_METAL)
    cv.poly([P(-44, -104), P(44, -104), P(0, -136)], P_ARMOUR)
    cv.line([P(0, -104), P(0, -52)], P_DARK, W * 0.008)
    cv.poly([P(-7, -52), P(7, -52), P(5, -40), P(-5, -40)], P_TRIM)
    cv.poly([P(52, 0), P(56, 0), P(56, -14), P(52, -14)], P_PARCH)
    cv.glow_dot(P(54, -18), W * 0.012)


def obj_great_forge(cv, W, rng):
    P = _P(W)
    # the blast furnace of a hive: a mouth the height of a hab-block, lit from inside,
    # with the chains of what is kept there hanging across it
    cv.poly([P(-96, 0), P(96, 0), P(90, -96), P(60, -128), P(-60, -128), P(-90, -96)], P_ARMOUR)
    cv.detail([P(-92, -48), P(92, -48)])
    cv.detail([P(-90, -96), P(90, -96)])
    for x, top in ((-74, -196), (-46, -170), (52, -184), (78, -160)):
        cv.poly([P(x - 9, -110), P(x + 9, -110), P(x + 7, top), P(x - 7, top)], P_METAL)
        cv.poly([P(x - 7, top), P(x + 7, top), P(x + rng.uniform(-4, 4), top - 26)], P_FIRE, outline=False)
        cv.glow_dot(P(x, top - 6), W * 0.022)
    mouth = [P(-40, 0)]
    for k in range(0, 13):
        a = math.pi - k * math.pi / 12
        mouth.append(P(math.cos(a) * 40, -58 - math.sin(a) * 44))
    mouth.append(P(40, 0))
    cv.poly(mouth, P_FIRE, outline=False)
    cv.glow_dot(P(0, -40), W * 0.085)
    for x in (-26, -9, 9, 26):
        for k in range(9):
            y = -98 + k * 11
            if y > -4:
                break
            w, h = (3.4, 5.6) if k % 2 == 0 else (5.0, 3.6)
            cv.ellipse([*P(x - w, y - h), *P(x + w, y + h)], P_DARK, outline=False)
    cv.poly([P(-52, -110), P(52, -110), P(46, -124), P(-46, -124)], P_TRIM)
    cv.poly([P(-104, 0), P(104, 0), P(110, 8), P(-110, 8)], P_ARMOUR)


def obj_forge_door(cv, W, rng):
    P = _P(W)
    # a blast door in the furnace wall, shut, an eight-pointed star daubed across both leaves,
    # and the candles of those who pray to what is behind it
    cv.poly([P(-96, 0), P(96, 0), P(96, -150), P(-96, -150)], P_ARMOUR)
    cv.detail([P(-94, -60), P(94, -60)])
    cv.detail([P(-94, -112), P(94, -112)])
    cv.poly([P(-46, 0), P(46, 0), P(46, -112), P(-46, -112)], P_METAL)
    cv.line([P(0, 0), P(0, -112)], P_DARK, W * 0.012)
    for y in (-22, -90):
        cv.poly([P(-50, y), P(50, y), P(50, y - 8), P(-50, y - 8)], P_DARK)
    c = P(0, -58)
    for k in range(8):
        a = k * math.pi / 4
        r = (30 if k % 2 == 0 else 21) * W / 200.0
        cv.line([c, (c[0] + math.cos(a) * r, c[1] + math.sin(a) * r)], P_CLOTH, W * 0.016)
    cv.glow_dot(c, W * 0.018)
    for x in (-72, 72):
        cv.poly([P(x - 12, 0), P(x + 12, 0), P(x + 8, -170), P(x - 8, -170)], P_METAL)
        cv.glow_dot(P(x, -176), W * 0.016)
    for k in range(9):
        x = -40 + k * 10 + rng.uniform(-2, 2)
        hgt = 8 + rng.uniform(0, 10)
        cv.poly([P(x - 1.6, 4), P(x + 1.6, 4), P(x + 1.6, 4 - hgt), P(x - 1.6, 4 - hgt)], P_PARCH)
        cv.glow_dot(P(x, 1 - hgt), W * 0.010)


def obj_works_gate(cv, W, rng):
    P = _P(W)
    # the works gate of a manufactorum compound: two pylons, a lifting gate half down,
    # sandbags and a heavy gun behind them, the garrison's banner cut to rags
    for x in (-78, 78):
        cv.poly([P(x - 16, 0), P(x + 16, 0), P(x + 12, -150), P(x - 12, -150)], P_ARMOUR)
        cv.detail([P(x - 14, -50), P(x + 14, -50)])
        cv.detail([P(x - 13, -100), P(x + 13, -100)])
        cv.glow_dot(P(x, -132), W * 0.016)
    cv.poly([P(-66, -150), P(66, -150), P(66, -132), P(-66, -132)], P_METAL)
    cv.poly([P(-62, -132), P(62, -132), P(62, -58), P(-62, -58)], P_METAL)
    for k in range(7):
        cv.detail([P(-62 + k * 20.6, -132), P(-62 + k * 20.6, -58)])
    for k in range(8):
        cv.poly([P(-60 + k * 16, -58), P(-50 + k * 16, -58), P(-55 + k * 16, -46)], P_TRIM)
    for row, n in ((0, 6), (1, 5)):
        for k in range(n):
            x = -50 + row * 9 + k * 19
            y = -row * 11
            cv.ellipse([*P(x - 10, y - 12), *P(x + 10, y)], P_PARCH)
    cv.poly([P(-8, -22), P(34, -30), P(34, -24), P(-8, -14)], P_DARK)
    cv.glow_dot(P(36, -27), W * 0.012)
    cv.line([P(-78, -150), P(-78, -196)], P_METAL, W * 0.012)
    cv.poly([P(-78, -194), P(-46, -188), P(-52, -176), P(-44, -166), P(-78, -162)], P_CLOTH)


def obj_scrap_gate(cv, W, rng):
    P = _P(W)
    # a side gate walled up with wrecks: hull plates, a wheel, a tusked skull on a pole
    cv.poly([P(-96, 0), P(-56, 0), P(-58, -120), P(-96, -120)], P_ARMOUR)
    cv.poly([P(56, 0), P(96, 0), P(96, -120), P(58, -120)], P_ARMOUR)
    plates = [(-58, 0, 40, 46, P_METAL), (-22, 0, 44, 38, P_TRIM), (18, 0, 40, 52, P_METAL), (-52, -44, 36, 40, P_TRIM),
              (-18, -36, 38, 46, P_METAL), (16, -50, 42, 36, P_CLOTH), (-44, -82, 46, 30, P_METAL), (0, -80, 50, 34, P_TRIM)]
    for x, y, w, h, part in plates:
        sk = rng.uniform(-5, 5)
        cv.poly([P(x, y), P(x + w, y + rng.uniform(-3, 3)), P(x + w + sk, y - h), P(x + sk, y - h + rng.uniform(-3, 3))], part)
        cv.detail([P(x + 4, y - h / 2), P(x + w - 4, y - h / 2 + rng.uniform(-4, 4))])
    c = P(34, -18)
    cv.ellipse([c[0] - W * 0.08, c[1] - W * 0.08, c[0] + W * 0.08, c[1] + W * 0.08], P_DARK)
    cv.ellipse([c[0] - W * 0.035, c[1] - W * 0.035, c[0] + W * 0.035, c[1] + W * 0.035], P_METAL)
    for k in range(6):
        x = -50 + k * 20
        cv.poly([P(x, -112), P(x + 10, -112), P(x + 5, -134 - (k % 2) * 8)], P_METAL)
    cv.line([P(-8, -110), P(-8, -186)], P_METAL, W * 0.014)
    s = P(-8, -180)
    cv.ellipse([s[0] - W * 0.06, s[1] - W * 0.05, s[0] + W * 0.06, s[1] + W * 0.05], P_PARCH)
    cv.poly([P(-18, -172), P(-13, -172), P(-17, -156)], P_PARCH)
    cv.poly([P(-3, -172), P(2, -172), P(0, -156)], P_PARCH)
    cv.glow_dot(P(-13, -183), W * 0.010)
    cv.glow_dot(P(-3, -183), W * 0.010)


def obj_muster_square(cv, W, rng):
    P = _P(W)
    # a parade square: flagstones, a bare flagpole, a notice board with one sheet on it,
    # and the stacked rifles nobody came back for
    cv.poly([P(-96, 0), P(96, 0), P(70, -34), P(-70, -34)], P_ARMOUR)
    for k in range(5):
        cv.detail([P(-92 + k * 46, 0), P(-68 + k * 34, -34)])
    cv.detail([P(-84, -16), P(84, -16)])
    cv.line([P(-50, -30), P(-50, -196)], P_METAL, W * 0.014)
    cv.poly([P(-50, -196), P(-30, -192), P(-36, -184), P(-50, -182)], P_CLOTH)
    for x in (10, 62):
        cv.poly([P(x - 3, -30), P(x + 3, -30), P(x + 3, -110), P(x - 3, -110)], P_METAL)
    cv.poly([P(4, -112), P(68, -112), P(68, -64), P(4, -64)], P_METAL)
    cv.poly([P(24, -104), P(50, -104), P(50, -72), P(24, -72)], P_PARCH)
    for k in range(4):
        cv.detail([P(28, -98 + k * 7), P(46, -98 + k * 7)])
    cv.glow_dot(P(37, -116), W * 0.012)
    for k in range(3):
        x = -20 + k * 3
        cv.line([P(x - 10 + k * 8, -4), P(-12, -52)], P_DARK, W * 0.008, outline=False)


def obj_iron_graves(cv, W, rng):
    P = _P(W)
    # the wrecks of an old Waaagh!: walkers and wagons rusted where they stopped,
    # each with one neat hole in it
    cv.poly([P(-90, 0), P(-30, 0), P(-28, -54), P(-52, -84), P(-88, -60)], P_METAL)
    cv.detail([P(-86, -30), P(-30, -34)])
    cv.ellipse([*P(-62, -52), *P(-52, -42)], P_DARK, outline=False)
    cv.glow_dot(P(-57, -47), W * 0.008)
    for sx in (-1, 1):
        cv.poly([P(-58 + sx * 22, 0), P(-50 + sx * 22, 0), P(-52 + sx * 30, 18), P(-60 + sx * 30, 18)], P_DARK)
    cv.poly([P(-4, 0), P(84, 0), P(92, -30), P(60, -62), P(10, -56), P(-10, -28)], P_TRIM)
    cv.detail([P(-6, -28), P(90, -30)])
    for k in range(3):
        c = P(10 + k * 30, -2)
        cv.ellipse([c[0] - W * 0.05, c[1] - W * 0.05, c[0] + W * 0.05, c[1] + W * 0.05], P_DARK)
    cv.ellipse([*P(38, -46), *P(48, -36)], P_DARK, outline=False)
    cv.glow_dot(P(43, -41), W * 0.008)
    cv.poly([P(22, -56), P(34, -58), P(60, -128), P(52, -132)], P_METAL)
    cv.poly([P(46, -126), P(66, -134), P(70, -120), P(52, -114)], P_METAL)
    for k in range(4):
        cv.poly([P(-22 + k * 3, -84 - k * 6), P(-14 + k * 3, -88 - k * 6), P(-20 + k * 3, -100 - k * 6)], P_ARMOUR)


def _glow_poly(cv, pts, level=255):
    """Light as a shape: fills the canvas's glow layer. Level 0 cuts a silhouette out of it."""
    cv.gd.polygon([tuple(map(float, p)) for p in pts], fill=level)


def obj_sanctum_stair(cv, W, rng):
    P = _P(W)
    # the head of the sanctum's stair: a portal in a wall of plasteel, steps going down into a
    # cold light, a gun in an embrasure on each side, and at the foot the one who keeps it
    cv.poly([P(-98, 0), P(98, 0), P(98, -138), P(72, -164), P(-72, -164), P(-98, -138)], P_ARMOUR)
    for y in (-46, -100):
        cv.detail([P(-96, y), P(-54, y)])
        cv.detail([P(54, y), P(96, y)])
    for sx in (-1, 1):
        cv.poly([P(sx * 46 - 8, 0), P(sx * 46 + 8, 0), P(sx * 46 + 7, -126), P(sx * 46 - 7, -126)], P_METAL)
    cv.poly([P(-60, -126), P(60, -126), P(52, -142), P(-52, -142)], P_TRIM)
    cv.poly([P(-38, 0), P(38, 0), P(38, -124), P(-38, -124)], P_DARK)
    _glow_poly(cv, [P(-31, -30), P(31, -30), P(25, -116), P(-25, -116)], 150)
    for k in range(4):
        y, half = -2 - k * 8, 36 - k * 3.5
        cv.poly([P(-half, y), P(half, y), P(half - 1.5, y - 5), P(-half + 1.5, y - 5)], P_METAL)
    keeper = [[P(-14, -56), P(14, -56), P(16, -90), P(-16, -90)], [P(-11, -34), P(-3, -34), P(-3, -56), P(-11, -56)],
              [P(3, -34), P(11, -34), P(11, -56), P(3, -56)], [P(14, -82), P(31, -79), P(31, -74), P(14, -75)],
              [P(-23, -84), P(-15, -84), P(-15, -62), P(-23, -62)]]
    for part in keeper:
        _glow_poly(cv, part, 0)
    cv.glow_dot(P(0, -80), W * 0.008)
    for sx in (-1, 1):
        x = sx * 75
        cv.poly([P(x - 12, -60), P(x + 12, -60), P(x + 10, -76), P(x - 10, -76)], P_DARK)
        cv.poly([P(x - 2.5, -70), P(x + 2.5, -70), P(x + 3.5 - sx * 7, -50), P(x - 3.5 - sx * 7, -50)], P_METAL)
        cv.glow_dot(P(x, -83), W * 0.010)
    c = P(0, -150)
    for r, part in ((0.058, P_TRIM), (0.036, P_DARK)):
        cv.ellipse([c[0] - W * r, c[1] - W * r, c[0] + W * r, c[1] + W * r], part)
    cv.poly([P(-2.5, -159), P(2.5, -159), P(2.5, -141), P(-2.5, -141)], P_TRIM, outline=False)
    cv.poly([P(-104, 0), P(104, 0), P(110, 8), P(-110, 8)], P_ARMOUR)


def obj_gun_gallery(cv, W, rng):
    P = _P(W)
    # a gallery of the sanctum's outer works: a shut blast door under two tiers of embrasures,
    # a barrel and an eye in each, and before it what three centuries of callers left behind
    cv.poly([P(-98, 0), P(98, 0), P(98, -92), P(-98, -92)], P_ARMOUR)
    cv.poly([P(-74, -92), P(74, -92), P(66, -146), P(-66, -146)], P_ARMOUR)
    cv.poly([P(-100, -92), P(100, -92), P(96, -102), P(-96, -102)], P_METAL)
    cv.poly([P(-70, -146), P(70, -146), P(64, -156), P(-64, -156)], P_METAL)
    cv.poly([P(-28, 0), P(28, 0), P(28, -74), P(-28, -74)], P_METAL)
    cv.line([P(0, 0), P(0, -74)], P_DARK, W * 0.010)
    for y in (-20, -54):
        cv.poly([P(-30, y), P(30, y), P(30, y - 7), P(-30, y - 7)], P_DARK)
    for k in range(6):
        cv.poly([P(-28 + k * 9.4, -74), P(-23 + k * 9.4, -74), P(-19 + k * 9.4, -82), P(-24 + k * 9.4, -82)], P_TRIM, outline=False)

    def gun(x, y):
        cv.poly([P(x - 12, y), P(x + 12, y), P(x + 10, y - 13), P(x - 10, y - 13)], P_DARK)
        cv.poly([P(x - 2.5, y - 9), P(x + 2.5, y - 9), P(x + 3.5, y + 9), P(x - 3.5, y + 9)], P_METAL)
        cv.glow_dot(P(x, y - 19), W * 0.011)

    for x in (-78, -50, 50, 78):
        gun(x, -56)
    for x in (-44, 0, 44):
        gun(x, -112)
    cv.poly([P(-104, 0), P(104, 0), P(110, 8), P(-110, 8)], P_ARMOUR)
    for k in range(7):
        x = -66 + k * 22 + rng.uniform(-5, 5)
        y = 8 + rng.uniform(-2, 4)
        cv.line([P(x + 5, y + 2), P(x + 16, y + rng.uniform(-3, 3))], P_PARCH, W * 0.008, outline=False)
        cv.ellipse([*P(x - 5, y - 5), *P(x + 5, y + 4)], P_PARCH)


def obj_sergeants_post(cv, W, rng):
    P = _P(W)
    # a guard cell off the vestibule: a low door, one lumen still alight over it, a cot and a
    # book inside, and every wall covered with a tally of days, in fives
    cv.poly([P(-88, 0), P(88, 0), P(88, -132), P(70, -150), P(-70, -150), P(-88, -132)], P_ARMOUR)
    cv.poly([P(-31, 0), P(31, 0), P(31, -92), P(-31, -92)], P_METAL)
    cv.poly([P(-23, 0), P(23, 0), P(23, -84), P(-23, -84)], P_DARK)
    cv.poly([P(-21, -20), P(21, -20), P(21, -27), P(-21, -27)], P_METAL)
    for x in (-17, 17):
        cv.poly([P(x - 2, 0), P(x + 2, 0), P(x + 2, -20), P(x - 2, -20)], P_METAL)
    cv.poly([P(-8, -27), P(8, -27), P(8, -33), P(-8, -33)], P_PARCH)
    cv.poly([P(-9, -100), P(9, -100), P(6, -107), P(-6, -107)], P_METAL)
    cv.glow_dot(P(0, -99), W * 0.020)
    for row in range(6):
        y = -12 - row * 23
        for col in range(7):
            x = -83 + col * 25.5 + rng.uniform(-1.5, 1.5)
            if -42 < x < 34 and y > -116:
                continue   # the door and its lumen
            if y < -128 and not -66 < x < 52:
                continue   # the cut corners of the wall
            for k in range(4):
                cv.detail([P(x + k * 4.4, y), P(x + k * 4.4 + rng.uniform(-0.7, 0.7), y - 14)])
            cv.detail([P(x - 2, y - 3), P(x + 15.5, y - 11)])
    cv.poly([P(-96, 0), P(96, 0), P(102, 8), P(-102, 8)], P_ARMOUR)


def obj_hall_of_slabs(cv, W, rng):
    P = _P(W)
    # the dead of the lost company: upright slabs of forge-steel in rows, a name cut on each by
    # the same hand, and in the last row room left for two
    cv.poly([P(-84, -62), P(84, -62), P(84, -138), P(66, -154), P(-66, -154), P(-84, -138)], P_ARMOUR)
    cv.detail([P(-82, -108), P(82, -108)])
    cv.poly([P(-13, -62), P(13, -62), P(13, -124), P(0, -134), P(-13, -124)], P_DARK)
    cv.poly([P(-8, -140), P(8, -140), P(5, -146), P(-5, -146)], P_METAL)
    cv.glow_dot(P(0, -138), W * 0.020)

    def slab(x, y, k):
        w, h = 9.5 * k, 34 * k
        cv.poly([P(x - w, y), P(x + w, y), P(x + w, y - h), P(x + w * 0.55, y - h - 5 * k), P(x - w * 0.55, y - h - 5 * k), P(x - w, y - h)], P_METAL)
        cv.poly([P(x - w, y), P(x + w, y), P(x + w + 1.5, y + 3.5 * k), P(x - w - 1.5, y + 3.5 * k)], P_DARK)
        for j in range(3):
            cv.detail([P(x - w * 0.6, y - h + (6 + j * 6) * k), P(x + w * 0.6, y - h + (6 + j * 6) * k)])

    for x in (-74, -37, 0, 37, 74):
        slab(x, -56, 0.80)
    for x in (-55.5, -18.5, 18.5, 55.5):
        slab(x, -28, 0.95)
    for k, x in enumerate((-74, -37, 0, 37, 74)):
        if k < 3:
            slab(x, 4, 1.12)
        else:
            cv.poly([P(x - 12, 0), P(x + 12, 0), P(x + 13.5, 8), P(x - 13.5, 8)], P_DARK)


def obj_sluice_gate(cv, W, rng):
    P = _P(W)
    # the sluice between a hall and its cistern: a round grated gate in a wall of pipes, an
    # eight-pointed star daubed across it, a watch fire and a rag of a banner, black water under it
    cv.poly([P(-96, 0), P(96, 0), P(96, -150), P(-96, -150)], P_ARMOUR)
    for x in (-84, -66, 66, 84):
        cv.poly([P(x - 6, 0), P(x + 6, 0), P(x + 6, -164), P(x - 6, -164)], P_METAL)
        for y in (-40, -100, -150):
            cv.poly([P(x - 8, y), P(x + 8, y), P(x + 8, y - 6), P(x - 8, y - 6)], P_DARK)
    c = P(0, -78)
    for r, part in ((0.25, P_METAL), (0.20, P_DARK)):
        cv.ellipse([c[0] - W * r, c[1] - W * r, c[0] + W * r, c[1] + W * r], part)
    for k in range(5):
        x = -28 + k * 14
        h = math.sqrt(40 * 40 - x * x)
        cv.line([P(x, -78 - h), P(x, -78 + h)], P_METAL, W * 0.014, outline=False)
    for k in range(12):
        a = k * math.tau / 12
        b = (c[0] + math.cos(a) * W * 0.225, c[1] + math.sin(a) * W * 0.225)
        cv.ellipse([b[0] - W * 0.011, b[1] - W * 0.011, b[0] + W * 0.011, b[1] + W * 0.011], P_TRIM, outline=False)
    for k in range(8):
        a = k * math.pi / 4
        r = (35 if k % 2 == 0 else 24) * W / 200.0
        cv.line([c, (c[0] + math.cos(a) * r, c[1] + math.sin(a) * r)], P_CLOTH, W * 0.018)
    cv.glow_dot(c, W * 0.016)
    cv.poly([P(-6, -30), P(6, -30), P(9, 4), P(-9, 4)], P_METAL, outline=False)
    cv.poly([P(-88, 2), P(88, 2), P(100, 14), P(-100, 14)], P_DARK)
    for x, y, n in ((-56, 7, 26), (-10, 10, 30), (40, 6, 22)):
        cv.line([P(x, y), P(x + n, y)], P_METAL, W * 0.006, outline=False)
    cv.poly([P(-58, 4), P(-38, 4), P(-41, -10), P(-55, -10)], P_DARK)
    cv.poly([P(-55, -10), P(-41, -10), P(-44, -22), P(-48, -15), P(-52, -26)], P_FIRE, outline=False)
    cv.glow_dot(P(-48, -13), W * 0.016)
    cv.line([P(48, 4), P(48, -66)], P_METAL, W * 0.012)
    cv.poly([P(48, -64), P(72, -58), P(65, -47), P(71, -35), P(48, -32)], P_CLOTH)


def obj_sump_tribe(cv, W, rng):
    P = _P(W)
    # Feral Orks camped in a sump: huts of scrap, a fire, and in the middle their idol of the one
    # below, a box on two legs with one eye and one gun, the skulls of their chieftains before it
    cv.poly([P(-98, 0), P(-46, 0), P(-50, -50), P(-74, -72), P(-96, -46)], P_ARMOUR)
    cv.detail([P(-94, -30), P(-50, -34)])
    cv.poly([P(-80, 0), P(-62, 0), P(-64, -28), P(-78, -28)], P_DARK)
    cv.poly([P(-90, -52), P(-66, -58), P(-70, -44), P(-88, -40)], P_METAL)
    cv.poly([P(50, 0), P(98, 0), P(94, -40), P(72, -60), P(48, -42)], P_ARMOUR)
    cv.detail([P(52, -26), P(94, -24)])
    cv.poly([P(66, 0), P(82, 0), P(80, -24), P(68, -24)], P_DARK)
    cv.line([P(-14, -112), P(-16, -160)], P_METAL, W * 0.012)
    cv.poly([P(-30, -164), P(-4, -167), P(-2, -146), P(-30, -143)], P_CLOTH)
    for sx in (-1, 1):
        cv.poly([P(sx * 12 - 7, 0), P(sx * 12 + 7, 0), P(sx * 11 + 5, -46), P(sx * 11 - 5, -46)], P_ARMOUR)
        cv.poly([P(sx * 12 - 11, 0), P(sx * 12 + 11, 0), P(sx * 12 + 9, -7), P(sx * 12 - 9, -7)], P_DARK)
    cv.poly([P(-42, -102), P(-26, -102), P(-26, -84), P(-44, -80)], P_ARMOUR)
    cv.poly([P(-26, -44), P(26, -46), P(28, -112), P(-28, -108)], P_METAL)
    cv.detail([P(-26, -72), P(27, -74)])
    cv.poly([P(-31, -108), P(31, -112), P(35, -123), P(-35, -119)], P_TRIM)
    cv.ellipse([*P(-9, -101), *P(9, -83)], P_DARK)
    cv.glow_dot(P(0, -92), W * 0.020)
    for k in range(5):
        cv.poly([P(-22 + k * 9, -56), P(-13 + k * 9, -56), P(-17.5 + k * 9, -67)], P_PARCH)
    cv.poly([P(24, -98), P(78, -107), P(79, -96), P(26, -84)], P_DARK)
    cv.poly([P(74, -111), P(84, -112), P(85, -92), P(75, -91)], P_METAL)
    for k in range(7):
        x = -36 + k * 12
        cv.ellipse([*P(x - 5, 0), *P(x + 5, 9)], P_PARCH)
        cv.poly([P(x - 4.5, 8), P(x - 2, 8), P(x - 5, 2)], P_PARCH, outline=False)
        cv.poly([P(x + 2, 8), P(x + 4.5, 8), P(x + 5, 2)], P_PARCH, outline=False)
    cv.poly([P(36, 12), P(50, 12), P(46, 0), P(43, 6), P(40, -6)], P_FIRE, outline=False)
    cv.glow_dot(P(43, 6), W * 0.014)


def _robed(cv, P, x, y, k, robe, head=None):
    """A standing pilgrim seen from the front: a robe to the ground and a hooded head."""
    w, h = 7.5 * k, 34 * k
    cv.poly([P(x - w, y), P(x + w, y), P(x + w * 0.62, y - h), P(x - w * 0.62, y - h)], robe)
    cv.ellipse([*P(x - 5 * k, y - h - 8.5 * k), *P(x + 5 * k, y - h + 1.5 * k)], robe if head is None else head)


def obj_null_spire(cv, W, rng):
    P = _P(W)
    # the needle at the pole: black stone without a seam and with no ash on it, standing stones
    # about it, and at its foot seven splinters of itself in a row, each longer than the last
    cv.ellipse([*P(-98, -12), *P(98, 10)], P_ARMOUR)
    for x, h, w in ((-78, 44, 9), (-44, 30, 7), (50, 34, 8), (80, 48, 9)):
        cv.poly([P(x - w, -14), P(x + w, -14), P(x + w * 0.7, -14 - h), P(x - w * 0.2, -20 - h), P(x - w * 0.8, -14 - h)], P_METAL)
    cv.poly([P(-15, -4), P(15, -4), P(5.5, -150), P(0, -199), P(-5.5, -150)], P_DARK)
    cv.detail([P(-6.5, -12), P(-1.6, -182)])
    cv.glow_dot(P(0, -197), W * 0.009)
    for x, h, w in ((-90, 58, 11), (-58, 40, 9), (90, 52, 10)):
        cv.poly([P(x - w, 4), P(x + w, 4), P(x + w * 0.75, 4 - h), P(x + w * 0.1, -3 - h), P(x - w * 0.8, 6 - h)], P_ARMOUR)
        cv.detail([P(x - w * 0.4, -2), P(x - w * 0.2, 12 - h)])
    for k in range(7):
        x = 22 + k * 7.4
        h = 7 + k * 3.6
        cv.poly([P(x - 2.3, 6), P(x + 2.3, 6), P(x + 0.5, 6 - h), P(x - 0.5, 6 - h)], P_DARK)


def obj_ring_wardens(cv, W, rng):
    P = _P(W)
    # a gap in the ring of standing stones, closed by wardens of the Choir shoulder to shoulder,
    # a light in every hand, and a cantor's lantern on its staff above them
    for sx in (-1, 1):
        cv.poly([P(sx * 98, 0), P(sx * 60, 0), P(sx * 64, -118), P(sx * 78, -150), P(sx * 94, -124)], P_ARMOUR)
        cv.detail([P(sx * 90, -30), P(sx * 68, -44)])
        cv.detail([P(sx * 92, -84), P(sx * 68, -96)])
    for k in range(5):
        _robed(cv, P, -40 + k * 20, -12, 1.0, P_CLOTH, P_SKIN)
    cv.line([P(0, -44), P(0, -152)], P_METAL, W * 0.012)
    cv.poly([P(-8, -152), P(8, -152), P(6, -168), P(-6, -168)], P_METAL)
    cv.glow_dot(P(0, -160), W * 0.026)
    for k in range(6):
        x = -50 + k * 20
        _robed(cv, P, x, 4, 1.12, P_PARCH if k % 2 else P_CLOTH, P_SKIN)
        cv.glow_dot(P(x + 6, -22), W * 0.010)


def obj_standing_choir(cv, W, rng):
    P = _P(W)
    # the pilgrims of the pole: rank behind rank of the dead, upright and cased in ash, with
    # what was offered to them at their feet, and in front one rank that is still breathing
    for row, (y, k, n) in enumerate(((-70, 0.72, 8), (-46, 0.86, 7), (-22, 1.0, 6))):
        for j in range(n):
            x = (j - (n - 1) / 2.0) * 25.0 * k
            _robed(cv, P, x, y, k, P_PARCH if (row + j) % 2 == 0 else P_HAIR)
            if (row + j) % 3 == 0:
                cv.ellipse([*P(x - 2.4, y - 1), *P(x + 2.4, y + 3)], P_TRIM, outline=False)
    for j in range(5):
        x = -54 + j * 27
        _robed(cv, P, x, 6, 1.18, P_CLOTH, P_SKIN)
        cv.glow_dot(P(x + 7, -24), W * 0.012)


def obj_long_trace(cv, W, rng):
    P = _P(W)
    # the hive's survey station at the pole: a blockhouse with a mast of vanes and a dish, and
    # under its raised shutter the instrument, a drum of parchment with the Spire's note drawn
    # along it as one line, which breaks seven times, each gap wider than the last
    cv.poly([P(-92, 0), P(92, 0), P(92, -72), P(76, -90), P(-76, -90), P(-92, -72)], P_ARMOUR)
    cv.detail([P(-90, -36), P(-54, -36)])
    cv.detail([P(54, -36), P(90, -36)])
    cv.line([P(-62, -90), P(-62, -188)], P_METAL, W * 0.014)
    for y, half in ((-178, 22), (-154, 16), (-130, 10)):
        cv.poly([P(-62 - half, y), P(-62 + half, y), P(-62 + half, y - 5), P(-62 - half, y - 5)], P_METAL)
    cv.glow_dot(P(-62, -192), W * 0.012)
    cv.line([P(58, -90), P(58, -104)], P_METAL, W * 0.014)
    cv.ellipse([*P(34, -140), *P(82, -100)], P_METAL)
    cv.ellipse([*P(41, -134), *P(75, -106)], P_DARK)
    cv.poly([P(-48, -6), P(48, -6), P(48, -68), P(-48, -68)], P_DARK)
    cv.poly([P(-50, -68), P(50, -68), P(56, -79), P(-56, -79)], P_METAL)
    cv.poly([P(-38, -20), P(38, -20), P(38, -54), P(-38, -54)], P_PARCH)
    for x in (-38, 38):
        cv.ellipse([*P(x - 5, -54), *P(x + 5, -20)], P_PARCH)
    x = -35.0
    for gap in (0, 1.4, 2.0, 2.6, 3.2, 4.0, 4.8, 5.8):
        x += gap
        length = 12 if gap == 0 else 4.6
        cv.detail([P(x, -37), P(x + length, -37)], max(3, W // 150))
        x += length
    cv.line([P(31, -64), P(35, -39)], P_METAL, W * 0.008, outline=False)
    cv.glow_dot(P(0, -62), W * 0.012)
    cv.poly([P(-98, 0), P(98, 0), P(104, 8), P(-104, 8)], P_ARMOUR)


def obj_stair_head(cv, W, rng):
    P = _P(W)
    # the head of the sanctum's stair, where it comes up into the hive's northern works: a low
    # blockhouse, its blast door standing open, steps going down into a cold light, the seal of
    # the lost company over the lintel, one lumen still alight and the ash drifted against it
    cv.poly([P(-96, 0), P(96, 0), P(96, -70), P(70, -104), P(-70, -104), P(-96, -70)], P_ARMOUR)
    cv.detail([P(-94, -38), P(-80, -38)])
    cv.detail([P(80, -38), P(94, -38)])
    cv.poly([P(-48, 0), P(48, 0), P(42, -88), P(-42, -88)], P_METAL)
    cv.poly([P(-36, 0), P(36, 0), P(32, -78), P(-32, -78)], P_DARK)
    _glow_poly(cv, [P(-22, -40), P(22, -40), P(17, -72), P(-17, -72)], 150)
    for k in range(5):
        y, half = -2 - k * 8, 34 - k * 3
        cv.poly([P(-half, y), P(half, y), P(half - 2, y - 5), P(-half + 2, y - 5)], P_METAL)
    for sx in (-1, 1):
        cv.poly([P(sx * 48, 0), P(sx * 76, 10), P(sx * 78, -70), P(sx * 44, -86)], P_METAL)
        cv.detail([P(sx * 50, -42), P(sx * 75, -32)])
        cv.detail([P(sx * 62, -4), P(sx * 62, -70)])
    c = P(0, -122)
    for r, part in ((0.072, P_TRIM), (0.046, P_DARK)):
        cv.ellipse([c[0] - W * r, c[1] - W * r, c[0] + W * r, c[1] + W * r], part)
    cv.poly([P(-3, -133), P(3, -133), P(3, -111), P(-3, -111)], P_TRIM, outline=False)
    cv.poly([P(-10, -126), P(10, -126), P(10, -120), P(-10, -120)], P_TRIM, outline=False)
    cv.line([P(88, 0), P(88, -152)], P_METAL, W * 0.012)
    cv.glow_dot(P(88, -156), W * 0.022)
    cv.poly([P(-106, 2), P(-58, 2), P(-76, -16), P(-98, -10)], P_PARCH, outline=False)
    cv.poly([P(-104, 4), P(104, 4), P(110, 12), P(-110, 12)], P_ARMOUR)


def obj_garrison_redoubt(cv, W, rng):
    P = _P(W)
    # the last redoubt of the garrison regiment, dug across a pass: a rampart of gabions and
    # sandbags with stakes before it, two heavy guns, a watch fire, and the regiment's colour
    # with an eight-pointed star daubed where its device was cut out
    cv.poly([P(-100, 0), P(100, 0), P(88, -46), P(-88, -46)], P_ARMOUR)
    for k in range(6):
        x = -86 + k * 29
        cv.poly([P(x, -46), P(x + 26, -46), P(x + 24, -80), P(x + 2, -80)], P_METAL)
        cv.detail([P(x + 2, -63), P(x + 24, -63)])
    for row, n in ((0, 9), (1, 8)):
        for k in range(n):
            x = -76 + row * 9 + k * 19
            y = -80 - row * 10
            cv.ellipse([*P(x - 10, y - 11), *P(x + 10, y)], P_PARCH)
    for x in (-50, 34):
        cv.poly([P(x - 4, -98), P(x + 30, -110), P(x + 30, -103), P(x - 4, -90)], P_DARK)
        cv.glow_dot(P(x + 32, -107), W * 0.012)
    for k in range(9):
        x = -96 + k * 23
        cv.poly([P(x, 2), P(x + 8, 2), P(x + 15, -30)], P_METAL)
    cv.line([P(-4, -92), P(-4, -168)], P_METAL, W * 0.014)
    cv.poly([P(-4, -166), P(50, -160), P(42, -141), P(52, -121), P(-4, -117)], P_CLOTH)
    c = P(20, -141)
    for k in range(8):
        a = k * math.pi / 4
        r = (14 if k % 2 == 0 else 9) * W / 200.0
        cv.line([c, (c[0] + math.cos(a) * r, c[1] + math.sin(a) * r)], P_TRIM, W * 0.010, outline=False)
    cv.poly([P(68, -92), P(86, -92), P(82, -106), P(78, -98), P(74, -114)], P_FIRE, outline=False)
    cv.glow_dot(P(77, -98), W * 0.02)


def obj_feral_stockade(cv, W, rng):
    P = _P(W)
    # the biggest of the wild tribes has shut a pass with what the old Waaagh! left: a palisade
    # of girders and hull plate, a gate with two crossed choppas daubed on it, the skulls of
    # beaten bosses on poles and a fire behind
    for k in range(11):
        x = -104 + k * 19
        h = 92 + ((k * 37) % 5) * 9
        part = P_ARMOUR if k % 3 == 0 else P_METAL
        cv.poly([P(x, 0), P(x + 16, 0), P(x + 14 + rng.uniform(-2, 2), -h), P(x + 8, -h - 15), P(x + 2 + rng.uniform(-2, 2), -h)], part)
        cv.detail([P(x + 2, -h * 0.5), P(x + 14, -h * 0.5 + rng.uniform(-4, 4))])
    cv.poly([P(-104, -54), P(104, -60), P(104, -48), P(-104, -42)], P_TRIM)
    cv.poly([P(-36, 0), P(36, 0), P(36, -80), P(-36, -86)], P_ARMOUR)
    cv.poly([P(-31, -4), P(31, -4), P(31, -74), P(-31, -80)], P_CLOTH)
    cv.line([P(-21, -16), P(21, -64)], P_PARCH, W * 0.024)
    cv.line([P(21, -16), P(-21, -64)], P_PARCH, W * 0.024)
    for x in (-64, 64):
        cv.line([P(x, -92), P(x, -150)], P_METAL, W * 0.012)
        s = P(x, -152)
        cv.ellipse([s[0] - W * 0.055, s[1] - W * 0.045, s[0] + W * 0.055, s[1] + W * 0.045], P_PARCH)
        cv.poly([P(x - 9, -144), P(x - 4, -144), P(x - 8, -129)], P_PARCH)
        cv.poly([P(x + 4, -144), P(x + 9, -144), P(x + 8, -129)], P_PARCH)
        cv.glow_dot(P(x - 4, -155), W * 0.009)
        cv.glow_dot(P(x + 4, -155), W * 0.009)
    cv.poly([P(-7, -86), P(7, -86), P(11, -128), P(1, -112), P(-8, -142)], P_FIRE, outline=False)
    cv.glow_dot(P(0, -102), W * 0.03)


# --- The neutral families' lairs (data/neutrals.json) ---------------------------------

def obj_spore_crater(cv, W, rng):
    """A crater where a Tyranid spore came down: a split husk, and the brood's spines."""
    P = _P(W)
    cv.ellipse([*P(-82, -40), *P(82, 4)], P_DARK)
    cv.ellipse([*P(-60, -30), *P(60, -4)], P_CLOTH)
    for k, sx in enumerate((-1, 1)):
        cv.poly([P(sx * 6, -14), P(sx * 40, -30), P(sx * 52, -96), P(sx * 26, -120), P(sx * 8, -70)], P_ARMOUR)   # the husk, split
    for k in range(6):
        x = -66 + k * 26 + rng.uniform(-6, 6)
        cv.poly([P(x - 4, -16), P(x + 4, -16), P(x + rng.uniform(-6, 6), -54 - rng.uniform(0, 20))], P_SKIN)
    for k in range(5):
        cv.glow_dot(P(rng.uniform(-40, 40), rng.uniform(-30, -12)), W * 0.014)


def obj_band(cv, W, rng):
    """A roaming band's halt (decision 0049): a ragged standard of skulls over trampled ground,
    gnawed bones and the claw-marks of many feet."""
    P = _P(W)
    cv.ellipse([*P(-78, -26), *P(78, 4)], P_DARK)   # trampled earth
    for k in range(7):
        x = -64 + k * 21 + rng.uniform(-5, 5)
        y = -10 - rng.uniform(0, 12)
        cv.line([P(x - 9, y), P(x + 9, y - 5)], P_PARCH, W * 0.018)   # gnawed bones
    for k in range(9):
        x = rng.uniform(-70, 70)
        y = rng.uniform(-20, -4)
        cv.line([P(x, y), P(x + 4, y - 6)], P_CLOTH, W * 0.008)   # claw-marks
    cv.line([P(-6, 0), P(-6, -176)], P_METAL, W * 0.016)       # the standard
    cv.line([P(-30, -150), P(18, -150)], P_METAL, W * 0.012)
    cv.poly([P(-30, -150), P(18, -150), P(24, -96), P(4, -108), P(-12, -92), P(-34, -104)], P_TRIM)   # torn banner
    cv.poly([P(-22, -140), P(10, -140), P(12, -112), P(-8, -118), P(-24, -112)], P_FIRE, outline=False)
    for x, y in ((-6, -176), (-30, -152), (18, -152)):
        c = P(x, y)
        cv.ellipse([c[0] - W * 0.034, c[1] - W * 0.04, c[0] + W * 0.034, c[1] + W * 0.026], P_PARCH)   # skulls
        cv.glow_dot(P(x - 3, y - 2), W * 0.006)
    cv.glow_dot(P(-6, -120), W * 0.02)


def obj_plague_rift(cv, W, rng):
    """A torn rift in the air over rotting ground, green light and flies pouring out."""
    P = _P(W)
    cv.ellipse([*P(-84, -34), *P(84, 4)], P_DARK)
    for k in range(4):
        cv.ellipse([*P(-70 + k * 36, -24), *P(-44 + k * 36, -6)], P_FIRE)   # bubbling pools
    cv.poly([P(-6, -8), P(-30, -60), P(-14, -120), P(-2, -160), P(14, -118), P(32, -64), P(8, -8)], P_DARK)   # the rift
    cv.poly([P(-2, -20), P(-16, -62), P(-6, -112), P(0, -140), P(8, -110), P(18, -64), P(4, -20)], P_GLOW, outline=False)
    for x in (-62, 58):
        cv.poly([P(x - 6, -6), P(x + 6, -6), P(x + 3, -70), P(x - 4, -66)], P_METAL)   # broken pillars
    for k in range(10):
        cv.glow_dot(P(rng.uniform(-70, 70), rng.uniform(-150, -40)), W * 0.008)   # flies


def obj_brood_temple(cv, W, rng):
    """A cult shrine under a ruined hab-block: a pit lit purple from below, banners and bones."""
    P = _P(W)
    cv.poly([P(-78, 0), P(78, 0), P(72, -96), P(40, -112), P(20, -90), P(-24, -126), P(-74, -92)], P_ARMOUR)   # the ruin
    cv.ellipse([*P(-40, -40), *P(40, 2)], P_DARK)
    cv.ellipse([*P(-28, -30), *P(28, -6)], P_FIRE)                              # lit from below
    for x in (-56, 52):
        cv.poly([P(x - 2, -10), P(x + 2, -10), P(x + 2, -110), P(x - 2, -110)], P_METAL)
        cv.poly([P(x + 2, -108), P(x + 26, -100), P(x + 20, -70), P(x + 2, -76)], P_CLOTH)   # ragged banners
    for k in range(5):
        cv.ellipse([*P(-70 + k * 32, -8), *P(-60 + k * 32, 0)], P_PARCH)         # bones
    cv.glow_dot(P(-10, -60), W * 0.018)
    cv.glow_dot(P(10, -60), W * 0.018)


def obj_overlord_vault(cv, W, rng):
    """The great sealed door of a black stone tomb half buried in ash, green lines on it."""
    P = _P(W)
    cv.poly([P(-84, 0), P(84, 0), P(70, -70), P(40, -100), P(-40, -100), P(-70, -70)], P_DARK)
    cv.poly([P(-30, 0), P(30, 0), P(30, -84), P(0, -100), P(-30, -84)], P_METAL)   # the door
    cv.detail([P(0, -4), P(0, -92)])
    for k in range(4):
        y = -18 - k * 18
        cv.line([P(-24, y), P(24, y)], P_GLOW, W * 0.006, outline=False)
    for x in (-58, 58):
        cv.poly([P(x - 8, 0), P(x + 8, 0), P(x + 6, -60), P(x - 6, -60)], P_ARMOUR)   # metal sentinels
        cv.ellipse([*P(x - 6, -74), *P(x + 6, -60)], P_ARMOUR)
        cv.glow_dot(P(x + 2, -68), W * 0.01)
    cv.glow_dot(P(0, -110), W * 0.03)


def obj_capillary_towers(cv, W, rng):
    """Tall ribbed towers of living flesh rising from a stripped land, feeding tubes reaching up."""
    P = _P(W)
    cv.ellipse([*P(-84, -26), *P(84, 4)], P_DARK)
    for x, h, w in ((-44, 130, 16), (6, 170, 20), (50, 110, 14)):
        cv.poly([P(x - w, -6), P(x + w, -6), P(x + w * 0.5, -h), P(x - w * 0.5, -h)], P_SKIN)
        for k in range(6):
            y = -20 - k * (h - 30) / 6
            cv.detail([P(x - w * 0.9, y), P(x + w * 0.9, y)])
        cv.poly([P(x - w * 0.5, -h), P(x + w * 0.5, -h), P(x + rng.uniform(-10, 10), -h - 26)], P_ARMOUR)
    for k in range(5):
        cv.glow_dot(P(rng.uniform(-60, 60), rng.uniform(-60, -10)), W * 0.012)


# --- Heroes 4's map places (decision 0034) ---------------------------------------


def obj_proving_ground(cv, W, rng):
    """A ring of broken pillars round a sand floor, a training servitor on a post."""
    P = _P(W)
    cv.ellipse([*P(-86, -40), *P(86, 4)], P_PARCH)
    cv.ellipse([*P(-70, -32), *P(70, -4)], P_DARK)
    for k, x in enumerate((-76, -44, 44, 76)):
        h = 70 + (k % 2) * 30
        cv.poly([P(x - 8, -10), P(x + 8, -10), P(x + 7, -h), P(x - 7, -h + rng.uniform(-6, 6))], P_ARMOUR)
        cv.detail([P(x - 6, -40), P(x + 6, -40)])
    cv.line([P(0, -16), P(0, -110)], P_METAL, W * 0.02)
    cv.poly([P(-22, -84), P(22, -84), P(18, -128), P(-18, -128)], P_METAL)
    c = P(0, -142)
    cv.ellipse([c[0] - W * 0.045, c[1] - W * 0.05, c[0] + W * 0.045, c[1] + W * 0.04], P_SKIN)
    cv.line([P(-22, -110), P(-52, -90)], P_METAL, W * 0.014)
    cv.line([P(22, -110), P(54, -126)], P_METAL, W * 0.014)
    cv.glow_dot(P(-6, -144), W * 0.012)
    cv.glow_dot(P(6, -144), W * 0.012)
    cv.poly([P(52, -126), P(60, -132), P(70, -98), P(62, -94)], P_TRIM)


def obj_scholam(cv, W, rng):
    """A ruined schola hall: broken roof, a great cogitator lit in its door."""
    P = _P(W)
    cv.poly([P(-80, 0), P(80, 0), P(80, -86), P(40, -118), P(22, -96), P(-10, -126), P(-46, -104), P(-80, -86)], P_ARMOUR)
    for x in (-58, 58):
        cv.poly([P(x - 10, -14), P(x + 10, -14), P(x + 10, -62), P(x, -74), P(x - 10, -62)], P_DARK)
        cv.glow_dot(P(x, -40), W * 0.014)
    cv.poly([P(-28, 0), P(28, 0), P(28, -64), P(0, -84), P(-28, -64)], P_DARK)
    cv.poly([P(-18, -6), P(18, -6), P(18, -54), P(-18, -54)], P_METAL)
    for r in range(3):
        for c in range(3):
            cv.glow_dot(P(-10 + c * 10, -44 + r * 12), W * 0.009)
    cv.poly([P(-34, -92), P(34, -92), P(30, -108), P(-30, -108)], P_TRIM)
    c = P(0, -134)
    cv.ellipse([c[0] - W * 0.05, c[1] - W * 0.05, c[0] + W * 0.05, c[1] + W * 0.05], P_PARCH)
    cv.detail([P(-6, -134), P(6, -134)])
    cv.poly([P(-90, 0), P(-60, 0), P(-74, -22)], P_ARMOUR)
    cv.poly([P(60, 0), P(92, 0), P(78, -16)], P_ARMOUR)


def obj_wayside_shrine(cv, W, rng):
    """A roadside shrine: an aquila on a column under a little roof, candles at its foot."""
    P = _P(W)
    cv.poly([P(-50, 0), P(50, 0), P(40, -22), P(-40, -22)], P_ARMOUR)
    cv.poly([P(-20, -22), P(20, -22), P(16, -112), P(-16, -112)], P_ARMOUR)
    cv.poly([P(-46, -112), P(46, -112), P(0, -150)], P_METAL)
    cv.poly([P(-14, -60), P(14, -60), P(14, -104), P(-14, -104)], P_DARK)
    # the aquila: two wings and a skull
    cv.poly([P(0, -84), P(-30, -96), P(-24, -78)], P_TRIM)
    cv.poly([P(0, -84), P(30, -96), P(24, -78)], P_TRIM)
    c = P(0, -84)
    cv.ellipse([c[0] - W * 0.022, c[1] - W * 0.022, c[0] + W * 0.022, c[1] + W * 0.022], P_PARCH)
    cv.glow_dot(P(0, -84), W * 0.03)
    for x in (-36, -24, 24, 36):
        cv.poly([P(x - 2, -22), P(x + 2, -22), P(x + 2, -36), P(x - 2, -36)], P_PARCH)
        cv.glow_dot(P(x, -40), W * 0.012)
    cv.poly([P(28, -112), P(60, -104), P(54, -78), P(30, -86)], P_CLOTH)


def obj_motor_pool(cv, W, rng):
    """A rusted transport under a lean-to, fuel drums beside it."""
    P = _P(W)
    cv.poly([P(-88, -96), P(40, -110), P(40, -104), P(-88, -90)], P_METAL)
    for x in (-82, 34):
        cv.line([P(x, 0), P(x, -100)], P_METAL, W * 0.014)
    # the hull and its tracks
    cv.poly([P(-74, -14), P(30, -14), P(30, -60), P(4, -78), P(-74, -70)], P_ARMOUR)
    cv.poly([P(-80, 0), P(36, 0), P(30, -18), P(-74, -18)], P_DARK)
    for k in range(6):
        c = P(-66 + k * 18, -8)
        cv.ellipse([c[0] - W * 0.025, c[1] - W * 0.025, c[0] + W * 0.025, c[1] + W * 0.025], P_METAL)
    cv.poly([P(-50, -40), P(-20, -40), P(-20, -58), P(-50, -58)], P_FIRE)
    cv.glow_dot(P(-35, -49), W * 0.02)
    cv.detail([P(-70, -30), P(26, -30)])
    for x in (54, 76):
        cv.poly([P(x - 10, 0), P(x + 10, 0), P(x + 10, -36), P(x - 10, -36)], P_CLOTH)
        cv.detail([P(x - 10, -18), P(x + 10, -18)])
    cv.poly([P(62, -36), P(70, -36), P(66, -62)], P_FIRE, outline=False)
    cv.glow_dot(P(66, -44), W * 0.02)


def obj_muster_camp(cv, W, rng):
    """Tents of many colours, a weapon rack and a recruiting standard."""
    P = _P(W)
    for (x, w, part) in ((-74, 56, P_CLOTH), (-12, 50, P_PARCH), (40, 52, P_ARMOUR)):
        cv.poly([P(x, 0), P(x + w, 0), P(x + w / 2, -60)], part)
        cv.poly([P(x + w / 2 - 6, 0), P(x + w / 2 + 6, 0), P(x + w / 2, -28)], P_DARK)
    cv.line([P(0, -40), P(4, -176)], P_METAL, W * 0.016)
    cv.poly([P(4, -174), P(58, -166), P(50, -132), P(60, -110), P(4, -116)], P_TRIM)
    cv.detail([P(16, -160), P(18, -122)])
    c = P(30, -144)
    cv.ellipse([c[0] - W * 0.03, c[1] - W * 0.03, c[0] + W * 0.03, c[1] + W * 0.03], P_DARK)
    for k in range(4):
        x = -88 + k * 8
        cv.line([P(x, -2), P(x + 4, -48)], P_METAL, W * 0.008)
    cv.line([P(-92, -30), P(-58, -30)], P_METAL, W * 0.01)
    cv.poly([P(80, 0), P(98, 0), P(89, -24)], P_FIRE, outline=False)
    cv.glow_dot(P(89, -10), W * 0.026)


def obj_trade_post(cv, W, rng):
    """A trader's landing pad: a squat bunker, crates and a vox mast with a beacon."""
    P = _P(W)
    cv.ellipse([*P(-90, -26), *P(90, 6)], P_METAL)
    cv.ellipse([*P(-74, -20), *P(74, 0)], P_DARK)
    cv.poly([P(-60, -8), P(10, -8), P(10, -66), P(-14, -84), P(-60, -74)], P_ARMOUR)
    cv.poly([P(-44, -8), P(-24, -8), P(-24, -40), P(-44, -40)], P_FIRE)
    cv.glow_dot(P(-34, -24), W * 0.02)
    cv.poly([P(-60, -74), P(-14, -84), P(10, -66), P(10, -72), P(-14, -92), P(-64, -80)], P_TRIM)
    for (x, y, w, h) in ((20, -6, 30, 24), (50, -6, 26, 20), (30, -30, 26, 20)):
        cv.poly([P(x, y), P(x + w, y), P(x + w, y - h), P(x, y - h)], P_CLOTH)
        cv.detail([P(x, y - h / 2), P(x + w, y - h / 2)])
    cv.line([P(-30, -84), P(-30, -176)], P_METAL, W * 0.012)
    cv.line([P(-44, -150), P(-16, -150)], P_METAL, W * 0.01)
    cv.glow_dot(P(-30, -178), W * 0.026)


def obj_auspex_relay(cv, W, rng):
    """A lattice tower on a rock, its dish turned to the sky, a sweep of light."""
    P = _P(W)
    cv.poly([P(-70, 0), P(70, 0), P(48, -30), P(-40, -34)], P_ARMOUR)
    cv.poly([P(-30, -30), P(30, -30), P(10, -150), P(-10, -150)], P_METAL)
    for k in range(5):
        y = -46 - k * 22
        cv.detail([P(-26 + k * 4, y), P(26 - k * 4, y)])
        cv.detail([P(-26 + k * 4, y), P(22 - k * 4, y - 22)])
    cv.poly([P(-40, -170), P(40, -184), P(30, -150), P(-30, -142)], P_TRIM)
    cv.line([P(0, -160), P(0, -196)], P_METAL, W * 0.01)
    cv.glow_dot(P(0, -198), W * 0.024)
    cv.poly([P(4, -170), P(96, -196), P(96, -176)], P_FIRE, outline=False)
    cv.glow_dot(P(-18, -40), W * 0.014)


def obj_warp_nexus(cv, W, rng):
    """Standing stones round a rift of light, the air twisting above it."""
    P = _P(W)
    cv.ellipse([*P(-70, -30), *P(70, 6)], P_DARK)
    cv.ellipse([*P(-44, -22), *P(44, -2)], P_FIRE)
    cv.glow_dot(P(0, -12), W * 0.06)
    for k, x in enumerate((-64, -30, 30, 64)):
        h = 96 + (k % 2) * 34
        lean = 8 if x < 0 else -8
        cv.poly([P(x - 10, -6), P(x + 10, -6), P(x + 8 + lean, -h), P(x - 6 + lean, -h - 10)], P_ARMOUR)
        cv.glow_dot(P(x + lean / 2, -h * 0.6), W * 0.014)
    for k in range(5):
        a = k / 5 * math.pi * 2
        cv.glow_dot(P(math.cos(a) * 24, -70 - math.sin(a) * 30 - k * 8), W * 0.012)
    cv.poly([P(-6, -16), P(6, -16), P(2, -120), P(-2, -120)], P_FIRE, outline=False)


OBJECTS = {
    "lost_wargear": (obj_lost_wargear, "neutral_imperial", None, "#ffd27a"),
    "manufactorum": (obj_manufactorum, "neutral_imperial", "O-MANU", None),
    "refinery": (obj_refinery, "neutral_imperial", "O-REFINE", None),
    "reliquary": (obj_reliquary, "neutral_imperial", "O-RELIQ", "#ffd27a"),
    "memorial": (obj_memorial, "neutral_imperial", "O-MEMORIAL", "#ffd27a"),
    "waystone": (obj_waystone, "neutral_imperial", "O-WAYSTONE", "#7ad8ff"),
    "cache": (obj_cache, "neutral_imperial", "O-CACHE", None),
    "zombie_pit": (obj_pit, "zombie", "O-PLAGUEPIT", None),
    "hab_outbreak": (obj_hab, "zombie", "O-PLAGUEPIT", None),
    "genestealer_lair": (obj_gslair, "genestealer", "O-GSLAIR", None),
    "necron_tomb": (obj_tomb, "necron", "O-TOMB", None),
    # The neutral families' lairs and the bosses' lairs (data/neutrals.json). No painting yet.
    "spore_crater": (obj_spore_crater, "tyranid", None, "#d060ff"),
    "plague_rift": (obj_plague_rift, "zombie", None, "#b0ff40"),
    "brood_temple": (obj_brood_temple, "genestealer", None, "#c070ff"),
    "overlord_vault": (obj_overlord_vault, "necron", None, "#40ff70"),
    "capillary_towers": (obj_capillary_towers, "tyranid", None, "#d060ff"),
    # A roaming band's halt (decision 0049): shown in the codex and place card; on the map a
    # band stands as its own figures.
    "band": (obj_band, "chaos", None, "#ffb040"),
    # Campaign sites and camps (data/campaign.json). No painted prompt yet.
    "pilgrims_gate": (obj_pilgrims_gate, "neutral_imperial", None, "#ffd27a"),
    "candle_mile": (obj_candle_mile, "neutral_imperial", None, "#ffd27a"),
    "kneeling_stone": (obj_kneeling_stone, "neutral_imperial", None, "#ffd27a"),
    "choir_band": (obj_choir_band, "ash_choir", None, "#ffb040"),
    "feral_camp": (obj_feral_camp, "orks", None, None),
    "turned_den": (obj_turned_den, "chaos", None, None),
    "choir_watch": (obj_choir_watch, "ash_choir", None, "#ffb040"),
    "great_congregation": (obj_great_congregation, "ash_choir", None, "#ffd27a"),
    "hymnal_wall": (obj_hymnal_wall, "neutral_imperial", None, "#ffd27a"),
    "lantern_stair": (obj_lantern_stair, "neutral_imperial", None, "#ffd27a"),
    "sanctorum": (obj_sanctorum, "neutral_imperial", None, "#ffd27a"),
    "penitent_gate": (obj_penitent_gate, "penitent", None, "#ffb040"),
    "penitent_postern": (obj_penitent_postern, "penitent", None, "#ffb040"),
    "field_of_staves": (obj_field_of_staves, "neutral_imperial", None, "#ffd27a"),
    "last_well": (obj_last_well, "neutral_imperial", None, "#ffd27a"),
    "great_forge": (obj_great_forge, "chained", None, "#ff8a30"),
    "forge_door": (obj_forge_door, "chaos", None, "#ff8a30"),
    "works_gate": (obj_works_gate, "chaos", None, None),
    "scrap_gate": (obj_scrap_gate, "orks", None, None),
    "muster_square": (obj_muster_square, "neutral_imperial", None, "#ffd27a"),
    "iron_graves": (obj_iron_graves, "orks", None, None),
    "sanctum_stair": (obj_sanctum_stair, "sanctum", None, "#9fd8ff"),
    "gun_gallery": (obj_gun_gallery, "sanctum", None, "#ff5a3a"),
    "sergeants_post": (obj_sergeants_post, "sanctum", None, "#9fd8ff"),
    "hall_of_slabs": (obj_hall_of_slabs, "sanctum", None, "#9fd8ff"),
    "sluice_gate": (obj_sluice_gate, "chaos", None, None),
    "sump_tribe": (obj_sump_tribe, "orks", None, None),
    "null_spire": (obj_null_spire, "pole", None, "#cfe0ff"),
    "ring_wardens": (obj_ring_wardens, "ash_choir", None, "#ffb040"),
    "standing_choir": (obj_standing_choir, "ash_choir", None, "#ffd27a"),
    "long_trace": (obj_long_trace, "neutral_imperial", None, "#ffd27a"),
    "stair_head": (obj_stair_head, "sanctum", None, "#9fd8ff"),
    "garrison_redoubt": (obj_garrison_redoubt, "chaos", None, "#ff8a30"),
    "feral_stockade": (obj_feral_stockade, "orks", None, "#ff8a30"),
    # Heroes 4's map places (decision 0034). No painting yet.
    "proving_ground": (obj_proving_ground, "neutral_imperial", None, "#ffd27a"),
    "scholam": (obj_scholam, "neutral_imperial", None, "#9fe0ff"),
    "wayside_shrine": (obj_wayside_shrine, "neutral_imperial", None, "#ffd27a"),
    "motor_pool": (obj_motor_pool, "neutral_imperial", None, "#ff9a30"),
    "muster_camp": (obj_muster_camp, "neutral_imperial", None, "#ffb040"),
    "trade_post": (obj_trade_post, "neutral_imperial", None, "#ffd27a"),
    "auspex_relay": (obj_auspex_relay, "neutral_imperial", None, "#9fe0ff"),
    "warp_nexus": (obj_warp_nexus, "neutral_imperial", None, "#b070ff"),
}
# The Tyranids: pale bone carapace over dark purple flesh.
A.FACTION_PARTS["tyranid"] = {P_ARMOUR: "#cdbf9e", P_TRIM: "#8a6a9a", P_CLOTH: "#3a1a44", P_SKIN: "#5e2c6e", P_METAL: "#b8a888", P_GLOW: "#d060ff", P_HAIR: "#111111", P_DARK: "#0c0810", P_PARCH: "#cdbf9e", P_FIRE: "#d060ff"}
A.FACTION_RIM["tyranid"] = "#c070ff"
A.FACTION_SKY["tyranid"] = ("#120a16", "#7a3a8a")
A.FACTION_PARTS["neutral_imperial"] = {**A.FACTION_PARTS["space_marines"], P_ARMOUR: "#4a4440", P_METAL: "#5e5650"}
A.FACTION_RIM["neutral_imperial"] = "#ff9a40"
# The Ash Choirs: pilgrims in ash-grey robes by candlelight.
A.FACTION_PARTS["ash_choir"] = {P_ARMOUR: "#6e685e", P_TRIM: "#c9a24a", P_CLOTH: "#5a5148", P_SKIN: "#b89a84", P_METAL: "#5a5650", P_GLOW: "#ffd27a", P_HAIR: "#cfcac0", P_DARK: "#0d0c0b", P_PARCH: "#cfc6b0", P_FIRE: "#ffb040"}
A.FACTION_RIM["ash_choir"] = "#ffb060"
A.FACTION_SKY["ash_choir"] = ("#1a1410", "#b8642a")
# The Penitent: bare skin, red rags and black iron.
A.FACTION_PARTS["chained"] = {P_ARMOUR: "#3b3431", P_TRIM: "#7a4a2a", P_CLOTH: "#5a1c14", P_SKIN: "#8a6a5a", P_METAL: "#5c5450", P_GLOW: "#ff8a30", P_HAIR: "#4a4038", P_DARK: "#0b0a0a", P_PARCH: "#8d8474", P_FIRE: "#ff7a20"}
A.FACTION_RIM["chained"] = "#ff8a30"
A.FACTION_SKY["chained"] = ("#1c0e08", "#d0601c")

# The sanctum of the lost company: unpainted plasteel under cold lumens. Its guns have red eyes;
# the Ancient keeps the cold light whoever leads him, with Ork paint or a Chaos sky around him.
A.FACTION_PARTS["sanctum"] = {P_ARMOUR: "#46525e", P_TRIM: "#b08a3a", P_CLOTH: "#6a1c18", P_SKIN: "#8a8a84", P_METAL: "#66727e", P_GLOW: "#8fd8ff", P_HAIR: "#2a2a2a", P_DARK: "#0a0b0d", P_PARCH: "#d8cfb4", P_FIRE: "#9fdcff"}
A.FACTION_RIM["sanctum"] = "#9fd0ff"
# The pole: ash-grey standing stones under the Pall, and a black stone on which no ash lies.
A.FACTION_PARTS["pole"] = {P_ARMOUR: "#5c5c62", P_TRIM: "#8a8f9a", P_CLOTH: "#5a5148", P_SKIN: "#b89a84", P_METAL: "#46474e", P_GLOW: "#cfe0ff", P_HAIR: "#cfcac0", P_DARK: "#08080c", P_PARCH: "#cfc6b0", P_FIRE: "#cfe0ff"}
A.FACTION_RIM["pole"] = "#b4c4e6"
A.FACTION_SKY["sanctum"] = ("#0c1218", "#3a6a8a")
A.FACTION_PARTS["sanctum_guns"] = {**A.FACTION_PARTS["sanctum"], P_GLOW: "#ff3a20"}
A.FACTION_RIM["sanctum_guns"] = A.FACTION_RIM["sanctum"]
A.FACTION_SKY["sanctum_guns"] = A.FACTION_SKY["sanctum"]
A.FACTION_PARTS["tin_boss"] = {**A.FACTION_PARTS["sanctum"], P_TRIM: "#d8b832", P_CLOTH: "#a02a1a", P_PARCH: "#c9b98a"}
A.FACTION_RIM["tin_boss"] = A.FACTION_RIM["orks"]
A.FACTION_SKY["tin_boss"] = A.FACTION_SKY["orks"]
A.FACTION_PARTS["unsleeping"] = dict(A.FACTION_PARTS["sanctum"])
A.FACTION_RIM["unsleeping"] = A.FACTION_RIM["chaos"]
A.FACTION_SKY["unsleeping"] = A.FACTION_SKY["chaos"]

A.FACTION_PARTS["penitent"] = {P_ARMOUR: "#3a3634", P_TRIM: "#8a7a5a", P_CLOTH: "#8e1a18", P_SKIN: "#c9a48a", P_METAL: "#55504c", P_GLOW: "#ffb040", P_HAIR: "#5a5048", P_DARK: "#0b0a0a", P_PARCH: "#e6d7b0", P_FIRE: "#ff9a30"}
A.FACTION_RIM["penitent"] = "#ff9a40"
A.FACTION_SKY["penitent"] = ("#2a0c08", "#c8501c")


def stronghold(cv, W, rng, fac):
    P = _P(W)
    if fac == "orks":
        cv.poly([P(-85, 0), P(85, 0), P(80, -60), P(40, -70), P(10, -55), P(-30, -72), P(-80, -58)], P_METAL)
        for k in range(8):
            cv.detail([P(-80 + k * 20, -2), P(-78 + k * 20, -60)])
        cv.poly([P(-10, -60), P(30, -60), P(26, -150), P(-6, -150)], P_ARMOUR)
        cv.poly([P(-20, -150), P(40, -150), P(30, -175), P(-10, -175)], P_METAL)
        cv.poly([P(28, -170), P(70, -165), P(62, -135), P(28, -140)], P_CLOTH)
        for x in (-60, 60):
            cv.poly([P(x - 6, -60), P(x + 6, -60), P(x + 5, -110), P(x - 5, -110)], P_DARK)
            cv.glow_dot(P(x, -112), W * 0.015)
        for k in range(5):
            cv.poly([P(-70 + k * 30, -6), P(-58 + k * 30, -6), P(-64 + k * 30, -20)], P_TRIM)
        cv.glow_dot(P(10, -100), W * 0.02)
    elif fac == "chaos":
        cv.poly([P(-80, 0), P(80, 0), P(70, -70), P(-70, -70)], P_ARMOUR)
        for x, h in ((-55, 150), (0, 190), (55, 140)):
            cv.poly([P(x - 18, -70), P(x + 18, -70), P(x + 8, -h), P(x, -h - 30), P(x - 8, -h)], P_ARMOUR)
            for k in range(3):
                cv.poly([P(x + 18, -90 - k * 25), P(x + 30, -100 - k * 25), P(x + 16, -104 - k * 25)], P_TRIM)
            cv.glow_dot(P(x, -h + 20), W * 0.014)
        cv.ellipse([*P(-22, -60), *P(22, -16)], P_DARK)
        c = P(0, -38)
        for k in range(8):
            a = k / 8 * math.tau
            cv.line([c, (c[0] + math.cos(a) * W * 0.09, c[1] + math.sin(a) * W * 0.09)], P_TRIM, W * 0.012)
        cv.glow_dot(c, W * 0.03)
    else:
        stone = P_ARMOUR
        cv.poly([P(-85, 0), P(85, 0), P(80, -60), P(-80, -60)], stone)
        for k in range(9):
            cv.poly([P(-85 + k * 19, -60), P(-75 + k * 19, -60), P(-75 + k * 19, -70), P(-85 + k * 19, -70)], stone)
        cv.poly([P(-40, -60), P(40, -60), P(40, -120), P(0, -150), P(-40, -120)], stone)
        for x, h in ((-30, 200), (30, 190), (0, 230)):
            cv.poly([P(x - 9, -120), P(x + 9, -120), P(x, -h)], stone)
        cv.poly([P(-12, -70), P(12, -70), P(12, -110), P(0, -124), P(-12, -110)], P_FIRE)
        cv.glow_dot(P(0, -95), W * 0.03)
        for x in (-65, 65):
            cv.poly([P(x - 6, -60), P(x + 6, -60), P(x + 6, -90), P(x - 6, -90)], P_DARK)
            cv.glow_dot(P(x, -94), W * 0.016)
        cv.poly([P(44, -110), P(80, -106), P(74, -70), P(44, -74)], P_CLOTH)
        cv.poly([P(-28, 0), P(28, 0), P(28, -36), P(0, -52), P(-28, -36)], P_TRIM)


# --- terrain ------------------------------------------------------------------

TERRAIN = {
    ".": ("ash_plains", "T-ASH"), "=": ("imperial_road", "T-ROAD"), "r": ("hive_ruins", "T-RUIN"),
    "h": ("hills", "T-HILL"), "#": ("crags", "T-CRAG"), "~": ("toxic_sludge", "T-SLUDGE"),
}


TILE_BASE = {".": "#5c5a56", "h": "#7a5e3c", "#": "#665a50", "~": "#2c4a1a", "r": "#4a4640", "=": "#8d7f63"}


def terrain_tile(code, variant, rng):
    S = 256
    # Tile colours pull further apart than the minimap colours in world.json:
    # cool grey ash, warm hills, lit crag rock, saturated sludge.
    base = A.hexc(TILE_BASE.get(code, DATA["world"]["terrain"][code]["color"]))
    n1 = A.periodic_noise(S, S, 2.2, rng)
    n2 = A.periodic_noise(S, S, 1.2, rng)
    n3 = A.periodic_noise(S, S, 3.0, rng)
    t = n1 * 0.6 + n2 * 0.4
    rgb = base[None, None, :] * (0.72 + 0.5 * (t[..., None] - 0.5) * 2 * 0.5)
    rgb *= (0.92 + 0.16 * n2)[..., None]
    if code == "r":
        # broken masonry blocks
        img = Image.new("L", (S * 3, S * 3), 0)
        d = ImageDraw.Draw(img)
        for _ in range(60):
            x, y = rng.uniform(0, S), rng.uniform(0, S)
            w, h = rng.uniform(8, 30), rng.uniform(6, 20)
            for ox in (0, S, 2 * S):
                for oy in (0, S, 2 * S):
                    d.rectangle([x + ox, y + oy, x + ox + w, y + oy + h], fill=int(rng.uniform(90, 200)))
        blocks = np.asarray(img, np.float32)[S:2 * S, S:2 * S] / 255.0
        blocks = ndimage.gaussian_filter(blocks, 0.8)
        rgb = rgb * (1 - 0.45 * blocks[..., None]) + blocks[..., None] * base * 1.25 * 0.45
        rgb *= (1 - 0.5 * (ndimage.sobel(blocks, 0) ** 2 + ndimage.sobel(blocks, 1) ** 2).clip(0, 1))[..., None]
    if code == "h":
        # ridge lines lit from the upper left
        ridges = np.sin(ndimage.gaussian_filter(n3, 5, mode="wrap") * 40)
        lit = np.clip((np.gradient(ridges, axis=1) + np.gradient(ridges, axis=0)) * -4, -1, 1)
        rgb *= (0.9 + 0.3 * lit)[..., None]
    if code == "#":
        # lit rock faces split by deep dark cracks
        facets = np.clip((n3 - 0.35) * 2.5, 0, 1)
        rgb = rgb * (0.7 + 0.6 * facets[..., None]) * (0.85 + 0.3 * ndimage.gaussian_filter(n2, 2, mode="wrap"))[..., None]
        rgb += (ndimage.sobel(n1, 0) * 0.3).clip(0, 0.2)[..., None] * A.EMBER * 0.5
        sm1 = ndimage.gaussian_filter(n1, 3, mode="wrap")
        cracks = np.abs(n3 - 0.5) < 0.012
        cracks |= np.abs(sm1 - 0.5) < 0.008
        crack = ndimage.gaussian_filter(cracks.astype(np.float32), 1.0, mode="wrap")
        rgb *= (1 - 0.85 * np.clip(crack * 2.5, 0, 1))[..., None]
    if code == "~":
        bub = (n3 > 0.72).astype(np.float32)
        bub = ndimage.gaussian_filter(bub, 1.5, mode="wrap")
        rgb = rgb * 0.85 + bub[..., None] * A.hexc("#7ab030") * 0.22
        rgb += ndimage.gaussian_filter(bub, 4, mode="wrap")[..., None] * A.hexc("#b0ff50") * 0.12
        rgb += (np.sin(n2 * 40) * 0.5 + 0.5)[..., None] * A.hexc("#2a4020") * 0.25
    if code == "=":
        # stone slabs on a grid that tiles
        yy, xx = np.mgrid[0:S, 0:S]
        seam = ((xx % 64 < 3) | (((yy + (xx // 64) * 21) % 48) < 3)).astype(np.float32)
        rgb *= (1 - 0.35 * seam)[..., None]
    if code == ".":
        speck = (A.periodic_noise(S, S, 0.3, rng) > 0.8).astype(np.float32)
        rgb *= (1 - 0.18 * speck)[..., None]
    rgb = rgb + (rng.random((S, S, 1)) - 0.5) * 0.025
    return A.to_img(rgb)


def shroud_tile(rng):
    """Unexplored land: a seamless 512 px drift of ash cloud, soft structure only."""
    S = 512
    n1 = A.periodic_noise(S, S, 2.4, rng)
    n2 = A.periodic_noise(S, S, 3.2, rng)
    n3 = A.periodic_noise(S, S, 1.4, rng)
    t = np.clip(n1 * 0.6 + n2 * 0.25 + n3 * 0.15, 0, 1)
    t = ndimage.gaussian_filter(t, 2.0, mode="wrap")
    rgb = A.hexc("#262019") * (0.5 + 0.9 * t[..., None])
    glow = np.clip((n2 - 0.8) * 5, 0, 1) * np.clip(1 - n1, 0, 1)
    rgb = rgb + ndimage.gaussian_filter(glow, 6, mode="wrap")[..., None] * A.EMBER * 0.12
    rgb = rgb + (rng.random((S, S, 1)) - 0.5) * 0.012
    return A.to_img(rgb)


# --- emblems and icons --------------------------------------------------------


def engraved(draw_fn, size=128, col="#d4a64a", bg=None):
    W = size * 4
    img = Image.new("L", (W, W), 0)
    d = ImageDraw.Draw(img)
    draw_fn(d, W)
    m = np.asarray(img, np.float32) / 255.0
    edge = np.clip(m - ndimage.binary_erosion(m > 0.5, iterations=W // 60).astype(np.float32), 0, 1)
    c = A.hexc(col)
    yy = np.linspace(0, 1, W, dtype=np.float32)[:, None, None]
    rgb = c * (1.15 - 0.45 * yy) * np.ones((W, W, 3), np.float32)
    rgb = rgb * (0.75 + 0.35 * edge[..., None])
    shadow = ndimage.shift(m, (W * 0.01, W * 0.01), order=0) * (1 - m)
    alpha = np.clip(m + shadow * 0.6, 0, 1)
    rgb = rgb * m[..., None]
    out = A.to_img(rgb, alpha)
    return out.resize((size, size), Image.LANCZOS)


def em_sororitas(d, W):
    c = W / 2
    s = W / 100
    d.polygon([(c, 8 * s), (c + 9 * s, 30 * s), (c + 6 * s, 60 * s), (c, 70 * s), (c - 6 * s, 60 * s), (c - 9 * s, 30 * s)], fill=255)
    for sx in (-1, 1):
        d.polygon([(c + sx * 6 * s, 56 * s), (c + sx * 30 * s, 30 * s), (c + sx * 40 * s, 40 * s), (c + sx * 30 * s, 50 * s), (c + sx * 24 * s, 46 * s), (c + sx * 12 * s, 64 * s)], fill=255)
    d.rectangle([c - 26 * s, 62 * s, c + 26 * s, 70 * s], fill=255)
    d.polygon([(c - 8 * s, 70 * s), (c + 8 * s, 70 * s), (c + 4 * s, 92 * s), (c - 4 * s, 92 * s)], fill=255)


def em_space_marines(d, W):
    c = W / 2
    s = W / 100
    for sx in (-1, 1):
        pts = [(c, 40 * s)]
        for k in range(6):
            pts.append((c + sx * (14 + k * 7) * s, (30 - k * 3 + (k % 2) * 6) * s))
        pts.append((c + sx * 54 * s, 26 * s))
        for k in range(5, -1, -1):
            pts.append((c + sx * (14 + k * 7) * s, (48 + k * 4) * s))
        d.polygon(pts, fill=255)
        d.ellipse([c + sx * 10 * s - 7 * s, 22 * s, c + sx * 10 * s + 7 * s, 36 * s], fill=255)
        d.polygon([(c + sx * 10 * s, 27 * s), (c + sx * 22 * s, 30 * s), (c + sx * 12 * s, 34 * s)], fill=255)
    d.polygon([(c - 8 * s, 40 * s), (c + 8 * s, 40 * s), (c + 5 * s, 78 * s), (c - 5 * s, 78 * s)], fill=255)
    d.ellipse([c - 18 * s, 34 * s, c + 18 * s, 46 * s], fill=0)
    d.ellipse([c - 14 * s, 36 * s, c + 14 * s, 44 * s], fill=255)


def em_orks(d, W):
    c = W / 2
    s = W / 100
    d.polygon([(c - 36 * s, 26 * s), (c + 36 * s, 26 * s), (c + 30 * s, 62 * s), (c + 16 * s, 84 * s), (c - 16 * s, 84 * s), (c - 30 * s, 62 * s)], fill=255)
    for sx in (-1, 1):
        d.polygon([(c + sx * 26 * s, 38 * s), (c + sx * 8 * s, 44 * s), (c + sx * 22 * s, 50 * s)], fill=0)
        d.polygon([(c + sx * 14 * s, 64 * s), (c + sx * 20 * s, 64 * s), (c + sx * 16 * s, 50 * s)], fill=0)
        d.polygon([(c + sx * 30 * s, 26 * s), (c + sx * 46 * s, 10 * s), (c + sx * 40 * s, 32 * s)], fill=255)
    d.rectangle([c - 18 * s, 66 * s, c + 18 * s, 72 * s], fill=0)


def em_chaos(d, W):
    c = W / 2
    s = W / 100
    for k in range(8):
        a = k / 8 * math.tau - math.pi / 2
        tip = (c + math.cos(a) * 44 * s, c + math.sin(a) * 44 * s)
        base = (c + math.cos(a) * 30 * s, c + math.sin(a) * 30 * s)
        n = (math.cos(a + math.pi / 2), math.sin(a + math.pi / 2))
        d.line([(c, c), base], fill=255, width=int(6 * s))
        d.polygon([tip, (base[0] + n[0] * 7 * s, base[1] + n[1] * 7 * s), (base[0] - n[0] * 7 * s, base[1] - n[1] * 7 * s)], fill=255)
    d.ellipse([c - 14 * s, c - 14 * s, c + 14 * s, c + 14 * s], fill=255)
    d.ellipse([c - 7 * s, c - 7 * s, c + 7 * s, c + 7 * s], fill=0)


def ic_req(d, W):
    s = W / 100
    d.ellipse([22 * s, 22 * s, 78 * s, 78 * s], fill=255)
    d.ellipse([32 * s, 32 * s, 68 * s, 68 * s], fill=0)
    d.rectangle([46 * s, 28 * s, 54 * s, 72 * s], fill=255)
    d.rectangle([36 * s, 44 * s, 64 * s, 52 * s], fill=255)


def ic_prom(d, W):
    s = W / 100
    d.polygon([(50 * s, 12 * s), (74 * s, 52 * s), (68 * s, 76 * s), (50 * s, 88 * s), (32 * s, 76 * s), (26 * s, 52 * s)], fill=255)
    d.polygon([(50 * s, 40 * s), (60 * s, 60 * s), (50 * s, 76 * s), (40 * s, 60 * s)], fill=0)


def ic_relics(d, W):
    s = W / 100
    d.ellipse([28 * s, 14 * s, 72 * s, 58 * s], fill=255)
    d.ellipse([36 * s, 28 * s, 46 * s, 40 * s], fill=0)
    d.ellipse([54 * s, 28 * s, 64 * s, 40 * s], fill=0)
    d.rectangle([36 * s, 54 * s, 64 * s, 70 * s], fill=255)
    for k in range(3):
        d.rectangle([(40 + k * 8) * s, 62 * s, (43 + k * 8) * s, 70 * s], fill=0)
    d.rectangle([20 * s, 78 * s, 80 * s, 86 * s], fill=255)


def ic_attack(d, W):
    s = W / 100
    for sx in (-1, 1):
        a, b = (50 + sx * 32) * s, 82 * s
        e = (50 - sx * 30) * s, 18 * s
        d.line([(a, b), e], fill=255, width=int(8 * s))
        d.line([((50 + sx * 20) * s, 70 * s), ((50 + sx * 36) * s, 60 * s)], fill=255, width=int(7 * s))


def ic_defense(d, W):
    s = W / 100
    d.polygon([(50 * s, 12 * s), (82 * s, 22 * s), (78 * s, 58 * s), (50 * s, 88 * s), (22 * s, 58 * s), (18 * s, 22 * s)], fill=255)
    d.polygon([(50 * s, 24 * s), (70 * s, 30 * s), (67 * s, 56 * s), (50 * s, 76 * s)], fill=0)


def ic_health(d, W):
    s = W / 100
    d.ellipse([16 * s, 22 * s, 52 * s, 56 * s], fill=255)
    d.ellipse([48 * s, 22 * s, 84 * s, 56 * s], fill=255)
    d.polygon([(18 * s, 46 * s), (82 * s, 46 * s), (50 * s, 86 * s)], fill=255)


def ic_damage(d, W):
    s = W / 100
    d.polygon([(20 * s, 80 * s), (70 * s, 14 * s), (84 * s, 26 * s), (32 * s, 88 * s)], fill=255)
    d.polygon([(26 * s, 62 * s), (44 * s, 80 * s), (36 * s, 86 * s), (18 * s, 70 * s)], fill=255)


def ic_speed(d, W):
    s = W / 100
    for k in range(3):
        x = (24 + k * 18) * s
        d.polygon([(x, 22 * s), (x + 26 * s, 50 * s), (x, 78 * s), (x + 8 * s, 50 * s)], fill=255)


def ic_move(d, W):
    s = W / 100
    d.ellipse([30 * s, 14 * s, 62 * s, 60 * s], fill=255)
    d.ellipse([34 * s, 62 * s, 58 * s, 86 * s], fill=255)


def ic_xp(d, W):
    s = W / 100
    pts = []
    for k in range(10):
        a = k / 10 * math.tau - math.pi / 2
        r = 40 if k % 2 == 0 else 17
        pts.append((50 * s + math.cos(a) * r * s, 52 * s + math.sin(a) * r * s))
    d.polygon(pts, fill=255)


EMBLEMS = {"sororitas": em_sororitas, "space_marines": em_space_marines, "orks": em_orks, "chaos": em_chaos}
EMBLEM_COL = {"sororitas": "#e8dcc0", "space_marines": "#d4a64a", "orks": "#d9c23a", "chaos": "#c9a227"}
ICONS = {"req": ic_req, "prom": ic_prom, "relics": ic_relics, "attack": ic_attack, "defense": ic_defense, "health": ic_health,
         "damage": ic_damage, "speed": ic_speed, "move": ic_move, "xp": ic_xp}


# --- full-screen art ----------------------------------------------------------


def screen(kind, faction="neutral", seed_name=None):
    rng = rng_for("screen-" + (seed_name or kind))
    W, Hh = 1600, 900
    horizon = {"title": 0.62, "handover": 0.7}.get(kind, 0.58)
    rgb = A.smoke_backdrop(W, Hh, faction, rng, horizon=horizon, skyline=lambda w, h, r: A.ruins_skyline(w, h, r, base=horizon + 0.02), fire=0.95)
    if kind in ("title", "battle_field", "battle_siege", "battle_lair"):
        # foreground ground plane
        yy = np.linspace(0, 1, Hh, dtype=np.float32)[:, None]
        ground = np.clip((yy - (horizon + 0.04)) / 0.08, 0, 1)
        gtex = A.fbm(Hh, W, 10, 5, rng)
        gcol = A.ramp(gtex * 0.6 + (1 - yy) * 0.2, [(0, A.INK), (0.5, A.UMBER * 0.7), (1, A.CRIMSON * 0.8)])
        rgb = rgb * (1 - ground[..., None]) + gcol * ground[..., None]
    if kind == "title":
        rgb = A.embers(rgb, 400, rng, (0, 0.2, 1, 1), size=(1.0, 3.2))
    else:
        rgb = A.embers(rgb, 220, rng, (0, 0.1, 1, 1), size=(1.0, 2.6))
    if kind == "battle_siege":
        img = Image.new("L", (W, Hh), 0)
        d = ImageDraw.Draw(img)
        d.rectangle([W * 0.25, Hh * 0.30, W * 0.75, Hh * 0.62], fill=230)
        for k in range(12):
            d.rectangle([W * (0.25 + k * 0.043), Hh * 0.26, W * (0.27 + k * 0.043), Hh * 0.30], fill=230)
        for x in (0.25, 0.5, 0.75):
            d.polygon([(W * (x - 0.04), Hh * 0.30), (W * (x + 0.04), Hh * 0.30), (W * x, Hh * 0.08)], fill=230)
        m = np.asarray(img.filter(ImageFilter.GaussianBlur(3)), np.float32) / 255.0
        rgb = rgb * (1 - m[..., None] * 0.85)
    if kind == "battle_lair":
        rgb = rgb * np.array([0.8, 1.0, 0.7], np.float32)
    rgb = A.vignette(rgb, 0.7)
    rgb = A.grain(rgb, 0.03, rng)
    return A.to_img(rgb)


def save_jpg(img, kind, name, prompt_id, note=""):
    path = f"{OUT}/{kind}/{name}.jpg"
    os.makedirs(os.path.dirname(path), exist_ok=True)
    img.save(path, quality=86, optimize=True)
    MANIFEST.append({"file": f"{kind}/{name}.jpg", "prompt_id": prompt_id, "size": list(img.size), "note": note})


def main():
    want = lambda k: not ONLY or k in ONLY  # noqa: E731
    one = lambda k, i: not ONLY_IDS.get(k) or i in ONLY_IDS[k]  # noqa: E731
    if want("units"):
        for uid in UNITS:
            if not one("units", uid):
                continue
            make_unit(uid)
            print("unit", uid)
    if want("heroes"):
        for cid in HEROES:
            make_hero(cid)
            print("hero", cid)
    if want("objects"):
        for oid, (fn, pal, pid, glow) in OBJECTS.items():
            if not one("objects", oid):
                continue
            save(prop_render(fn, 128, pal, A.FACTION_RIM.get(pal, "#ff9a40"), rng_for("obj-" + oid), glow), "objects", oid, pid)
            print("object", oid)
    if want("strongholds"):
        for fac in EMBLEMS:
            fn = lambda cv, W, rng, f=fac: stronghold(cv, W, rng, f)  # noqa: E731
            save(prop_render(fn, 192, fac, A.FACTION_RIM[fac], rng_for("st-" + fac)), "strongholds", fac + "_token", "ST-" + fac)
            print("stronghold", fac)
    if want("terrain"):
        for code, (name, pid) in TERRAIN.items():
            for v in range(1, 4):
                save(terrain_tile(code, v, rng_for(f"t-{name}-{v}")), "terrain", f"{name}_{v:02d}", pid, "seamless tile")
            print("terrain", name)
        save(shroud_tile(rng_for("t-shroud")), "terrain", "shroud", None, "seamless tile, unexplored hexes; no painted prompt yet")
        print("terrain shroud")
    if want("emblems"):
        for fac, fn in EMBLEMS.items():
            save(engraved(fn, 256, EMBLEM_COL[fac]), "emblems", fac, "E-" + fac)
        for ic, fn in ICONS.items():
            save(engraved(fn, 64), "icons", ic, "I-RES" if ic in ("req", "prom", "relics") else "I-STAT")
        print("emblems and icons")
    if want("screens"):
        save_jpg(screen("title", "neutral"), "screens", "title", "S-TITLE")
        save_jpg(screen("handover", "neutral"), "screens", "handover", "S-HANDOVER")
        save_jpg(screen("battle_field", "neutral"), "screens", "battle_field", "S-BATTLE", "field battles")
        save_jpg(screen("battle_siege", "chaos", "siege"), "screens", "battle_siege", "S-BATTLE", "sieges")
        save_jpg(screen("battle_lair", "zombie", "lair"), "screens", "battle_lair", "S-BATTLE", "lair assaults")
        for fac in EMBLEMS:
            save_jpg(screen("faction", fac, "f-" + fac), "screens", "faction_" + fac, "S-BATTLE-" + fac, "faction backdrop: handover, stronghold")
        print("screens")
    if want("relics"):
        for name, shapes in R.RELICS.items():
            save(engraved(R.draw(shapes), 96, "#e6c97a"), "icons", "relic_" + name, None, "relic icon; no painted prompt yet")
        for name, shapes in R.POWERS.items():
            save(engraved(R.draw(shapes), 96, "#f2ead8"), "icons", "power_" + name, None, "power icon, tinted by discipline in the game; no painted prompt yet")
        print("relic and power icons")
    if want("badges"):
        # One engraved badge per power, relic, skill, Chaos boon and Legend (tools/art/badges.py).
        import badges as B
        icons = {"orks": em_orks, "chaos": em_chaos, "space_marines": em_space_marines, "sororitas": em_sororitas}
        for name, img, note in B.all_badges(icons, ICONS):
            save(img, "icons", "badges/" + name, None, note + "; no painted prompt yet")
        print("badges")
    write_manifest()


def write_manifest():
    # A partial run keeps the entries of everything it did not redraw.
    made = {m["file"] for m in MANIFEST}
    if ONLY and os.path.exists("assets/art-manifest.json"):
        for m in json.load(open("assets/art-manifest.json"))["images"]:
            if m["file"] not in made:
                MANIFEST.append(m)
    MANIFEST.sort(key=lambda m: m["file"])
    with open("assets/art-manifest.json", "w") as f:
        json.dump({
            "_comment": "Every code-made image in assets/gen/ and the prompt id in /mnt/project-files/design/art-audio/image-prompts.md that paints it. To replace one, put a PNG at assets/art/<file> (same path). Regenerate with python3 tools/art/make_art.py.",
            "images": MANIFEST,
        }, f, indent=1)


if __name__ == "__main__":
    main()
