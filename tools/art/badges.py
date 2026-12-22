"""Engraved-gold badges: one icon for every hero power, relic, skill, Chaos boon and
campaign Legend (decision 0028). make_art.py draws them with `python3 tools/art/make_art.py badges`
into assets/gen/icons/badges/<kind>_<id>.png; scripts/ui/ui_kit.gd finds them with UIKit.badge().

A badge is a plate (round for powers and Legends, an octagon for relics, a shield for skills,
a spiked ring for boons), its field enamelled in the colour of the power's discipline, the
relic's faction or the skill's family, a bevelled gold rim, and a gold glyph raised on it.
Glyphs are short lists of shapes in a 100 x 100 box, the same little language as
relic_icons.py ("p" polygon, "e" ellipse, "r" rectangle, "l" line; a leading "-" cuts).
"""
import json
import math

import numpy as np
from PIL import Image, ImageDraw
from scipy import ndimage

import relic_icons as R

S = 512          # drawing size; saved at OUT_SIZE
OUT_SIZE = 128


def _hex(s):
    s = s.lstrip("#")
    return np.array([int(s[i:i + 2], 16) for i in (0, 2, 4)], np.float32) / 255.0


# --- glyphs -------------------------------------------------------------------

def _star(cx, cy, r_out, r_in, n, rot=-math.pi / 2):
    pts = []
    for k in range(n * 2):
        a = rot + k * math.pi / n
        r = r_out if k % 2 == 0 else r_in
        pts.append((cx + math.cos(a) * r, cy + math.sin(a) * r))
    return pts


def _ring(cx, cy, r_out, r_in):
    return [("e", (cx - r_out, cy - r_out, cx + r_out, cy + r_out)), ("-e", (cx - r_in, cy - r_in, cx + r_in, cy + r_in))]


def _spiral(cx, cy, turns, r0, r1, n=80):
    pts = []
    for i in range(n + 1):
        t = i / n
        a = t * turns * math.tau
        r = r0 + (r1 - r0) * t
        pts.append((cx + math.cos(a) * r, cy + math.sin(a) * r))
    return pts


def _wave(y, amp, x0=10, x1=90, n=40, ph=0.0, k=2.0):
    return [(x0 + (x1 - x0) * i / n, y + amp * math.sin(ph + k * math.tau * i / n)) for i in range(n + 1)]


SKULL = [("e", (24, 10, 76, 62)), ("r", (32, 50, 68, 76)), ("-e", (32, 32, 47, 48)), ("-e", (53, 32, 68, 48)),
         ("-p", [(50, 50), (55, 60), (45, 60)]), ("-l", [(40, 66), (40, 76)], 2.5), ("-l", [(50, 66), (50, 76)], 2.5),
         ("-l", [(60, 66), (60, 76)], 2.5)]
HORNS = [("p", [(26, 26), (8, 4), (12, 24), (22, 36)]), ("p", [(74, 26), (92, 4), (88, 24), (78, 36)])]

G = {
    "skull": SKULL,
    "horned_skull": [("e", (26, 18, 74, 66)), ("r", (34, 54, 66, 80)), ("-e", (34, 38, 48, 52)), ("-e", (52, 38, 66, 52)),
                     ("-p", [(50, 54), (55, 63), (45, 63)]), ("-l", [(42, 70), (42, 80)], 2.5), ("-l", [(50, 70), (50, 80)], 2.5),
                     ("-l", [(58, 70), (58, 80)], 2.5),
                     ("p", [(30, 32), (6, 14), (4, 0), (20, 22), (36, 24)]), ("p", [(70, 32), (94, 14), (96, 0), (80, 22), (64, 24)])],
    "sun": [("p", _star(50, 50, 46, 30, 12))] + _ring(50, 50, 27, 21) + [("e", (39, 39, 61, 61))],
    "eye": R.RELICS["eye"],
    "sun_eye": [("p", _star(50, 50, 48, 34, 16)), ("-e", (16, 16, 84, 84)),
                ("p", [(10, 50), (30, 32), (50, 26), (70, 32), (90, 50), (70, 68), (50, 74), (30, 68)]),
                ("-e", (34, 34, 66, 66)), ("e", (42, 42, 58, 58))],
    "wings": [("p", [(50, 40), (34, 26), (8, 16), (14, 26), (4, 30), (16, 38), (8, 46), (24, 50), (18, 58), (36, 56), (50, 70)]),
              ("p", [(50, 40), (66, 26), (92, 16), (86, 26), (96, 30), (84, 38), (92, 46), (76, 50), (82, 58), (64, 56), (50, 70)]),
              ("e", (42, 10, 58, 26)), ("r", (46, 30, 54, 92)), ("p", [(40, 84), (60, 84), (50, 98)])],
    "hand": [("p", [(30, 52), (30, 92), (70, 92), (76, 56), (86, 40), (80, 34), (68, 46), (66, 52)]),
             ("r", (30, 18, 38, 56)), ("r", (40, 8, 48, 54)), ("r", (50, 10, 58, 54)), ("r", (60, 18, 68, 56)),
             ("e", (30, 14, 38, 22)), ("e", (40, 4, 48, 12)), ("e", (50, 6, 58, 14)), ("e", (60, 14, 68, 22)),
             ("-e", (42, 62, 56, 76))],
    "hourglass": [("r", (22, 6, 78, 14)), ("r", (22, 86, 78, 94)), ("p", [(28, 14), (72, 14), (54, 50), (72, 86), (28, 86), (46, 50)]),
                  ("-p", [(34, 18), (66, 18), (52, 46), (48, 46)]), ("-p", [(48, 56), (52, 56), (64, 82), (36, 82)]),
                  ("p", [(40, 82), (60, 82), (50, 68)]), ("r", (22, 6, 28, 94)), ("r", (72, 6, 78, 94))],
    "null": _ring(50, 50, 44, 34) + [("l", [(22, 22), (78, 78)], 10), ("e", (40, 40, 60, 60))],
    "comet": [("e", (52, 52, 88, 88)), ("p", [(56, 58), (10, 6), (20, 30)]), ("p", [(58, 56), (6, 10), (30, 20)]),
              ("p", [(56, 64), (14, 40), (28, 50)]), ("p", [(64, 56), (40, 14), (50, 28)]), ("-e", (62, 62, 76, 76))],
    "strike": [("p", [(20, 4), (28, 4), (34, 66), (22, 66)]), ("p", [(46, 0), (54, 0), (58, 70), (42, 70)]),
               ("p", [(72, 4), (80, 4), (78, 66), (66, 66)]), ("p", _star(50, 80, 22, 9, 8)), ("r", (6, 92, 94, 98))],
    "spiral": [("l", _spiral(50, 50, 2.6, 4, 44), 7), ("e", (44, 44, 56, 56))],
    "flame": [("p", [(50, 2), (62, 22), (60, 34), (74, 26), (82, 52), (76, 76), (60, 94), (40, 94), (24, 76), (18, 52), (28, 30),
                     (36, 42), (40, 22)]),
              ("-p", [(50, 40), (60, 58), (58, 76), (50, 84), (42, 76), (40, 58)])],
    "chain_bolt": [("p", [(36, 2), (14, 42), (28, 42), (16, 74), (44, 34), (30, 34), (44, 2)]),
                   ("p", [(70, 22), (48, 62), (62, 62), (50, 98), (80, 52), (64, 52), (78, 22)])],
    "crosshair": _ring(50, 50, 40, 32) + [("r", (46, 2, 54, 30)), ("r", (46, 70, 54, 98)), ("r", (2, 46, 30, 54)), ("r", (70, 46, 98, 54)),
                                           ("e", (42, 42, 58, 58))],
    "burst": [("p", _star(50, 50, 48, 22, 9)), ("-e", (36, 36, 64, 64)), ("p", _star(50, 50, 13, 6, 5))],
    "vomit": [("e", (14, 6, 70, 60)), ("-p", [(30, 40), (66, 34), (62, 54), (36, 56)]),
              ("p", [(36, 40), (40, 48), (44, 40)]), ("p", [(50, 38), (54, 46), (58, 37)]),
              ("-e", (26, 18, 38, 30)), ("-e", (46, 16, 58, 28)),
              ("p", [(52, 48), (84, 54), (96, 80), (78, 96), (64, 84), (56, 92), (48, 70)])],
    "foot": [("p", [(26, 30), (70, 30), (84, 60), (88, 90), (14, 90), (18, 60)]),
             ("e", (14, 14, 32, 34)), ("e", (32, 8, 50, 30)), ("e", (50, 8, 68, 30)), ("e", (66, 14, 84, 34)),
             ("r", (6, 92, 94, 98))],
    "crowd": [("e", (6, 34, 34, 62)), ("e", (66, 34, 94, 62)), ("e", (32, 16, 68, 52)),
              ("p", [(2, 96), (8, 66), (32, 64), (38, 96)]), ("p", [(62, 96), (68, 64), (92, 66), (98, 96)]),
              ("p", [(26, 96), (30, 56), (70, 56), (74, 96)]),
              ("-p", [(40, 30), (48, 34), (40, 38)]), ("-p", [(60, 30), (52, 34), (60, 38)])],
    "wave": [("l", _wave(30, 9, ph=0.5), 9), ("l", _wave(54, 9, ph=1.8), 9), ("l", _wave(78, 9, ph=3.1), 9)],
    "threads": _ring(50, 50, 46, 38) + [("l", _wave(34, 10, 14, 86, ph=0.0, k=1.5), 5), ("l", _wave(50, 10, 12, 88, ph=2.0, k=1.5), 5),
                                         ("l", _wave(66, 10, 14, 86, ph=4.0, k=1.5), 5), ("e", (44, 44, 56, 56))],
    "fly": [("e", (38, 34, 62, 86)), ("e", (40, 14, 60, 36)), ("-e", (42, 20, 49, 27)), ("-e", (51, 20, 58, 27)),
            ("p", [(40, 42), (4, 20), (10, 52), (40, 58)]), ("p", [(60, 42), (96, 20), (90, 52), (60, 58)]),
            ("-l", [(40, 56), (60, 56)], 2.5), ("-l", [(40, 68), (60, 68)], 2.5), ("-l", [(42, 78), (58, 78)], 2.5),
            ("l", [(40, 64), (22, 80)], 3), ("l", [(60, 64), (78, 80)], 3)],
    "crown": [("p", [(10, 80), (10, 30), (28, 52), (40, 16), (50, 44), (60, 16), (72, 52), (90, 30), (90, 80)]),
              ("r", (8, 80, 92, 92)), ("-e", (44, 60, 56, 72)), ("-e", (22, 62, 30, 70)), ("-e", (70, 62, 78, 70)),
              ("e", (36, 6, 44, 14)), ("e", (56, 6, 64, 14)), ("e", (6, 22, 14, 30)), ("e", (86, 22, 94, 30))],
    "chaos_crown": [("p", _star(50, 50, 46, 16, 8, rot=-math.pi / 2)), ("-e", (34, 34, 66, 66)), ("e", (40, 40, 60, 60))],
    "heart": [("e", (12, 18, 52, 58)), ("e", (48, 18, 88, 58)), ("p", [(14, 46), (86, 46), (50, 90)]),
              ("-p", [(50, 30), (56, 46), (50, 72), (44, 46)])],
    "flame_heart": [("e", (14, 30, 50, 66)), ("e", (50, 30, 86, 66)), ("p", [(16, 56), (84, 56), (50, 96)]),
                    ("p", [(40, 30), (44, 10), (50, 20), (56, 2), (62, 20), (66, 30), (56, 40), (44, 40)])],
    "crossed": [("l", [(16, 84), (84, 16)], 8), ("l", [(84, 84), (16, 16)], 8),
                ("l", [(14, 64), (36, 86)], 7), ("l", [(86, 64), (64, 86)], 7),
                ("p", [(84, 16), (96, 4), (90, 20)]), ("p", [(16, 16), (4, 4), (10, 20)])],
    "chevrons_up": [("p", [(10, 50), (50, 14), (90, 50), (90, 64), (50, 30), (10, 64)]),
                    ("p", [(10, 80), (50, 44), (90, 80), (90, 94), (50, 60), (10, 94)]),
                    ("p", _star(50, 10, 10, 4, 4))],
    "aquila": [],     # filled below from make_art.em_space_marines
    "book": [("p", [(8, 24), (48, 16), (50, 86), (8, 92)]), ("p", [(92, 24), (52, 16), (50, 86), (92, 92)]),
             ("-l", [(16, 36), (40, 32)], 2.5), ("-l", [(16, 48), (40, 44)], 2.5), ("-l", [(16, 60), (40, 56)], 2.5),
             ("-l", [(60, 32), (84, 36)], 2.5), ("-l", [(60, 44), (84, 48)], 2.5), ("-l", [(60, 56), (84, 60)], 2.5),
             ("p", [(66, 86), (74, 86), (74, 100), (70, 94), (66, 100)])],
    "boot": [("p", [(26, 4), (60, 4), (60, 54), (90, 66), (94, 86), (20, 86), (22, 56)]), ("r", (16, 86, 96, 96)),
             ("-l", [(28, 18), (56, 18)], 3), ("-l", [(28, 32), (56, 32)], 3), ("-l", [(28, 46), (56, 46)], 3)],
    "helm": [("p", [(24, 40), (30, 14), (50, 6), (70, 14), (76, 40), (82, 74), (66, 90), (34, 90), (18, 74)]),
             ("-p", [(30, 42), (46, 46), (46, 54), (30, 52)]), ("-p", [(70, 42), (54, 46), (54, 54), (70, 52)]),
             ("-r", (42, 64, 58, 80)), ("-l", [(42, 70), (58, 70)], 2), ("l", [(50, 6), (50, 36)], 4)],
    "cog": [("p", _star(50, 50, 46, 36, 10, rot=0))] + _ring(50, 50, 38, 0)[0:1] + [("-e", (34, 34, 66, 66)), ("e", (42, 42, 58, 58))],
    "laurel": [],     # filled below
    "seal": R.RELICS["seal"],
    "shard": R.RELICS["shard"],
    "candle": [("r", (38, 34, 62, 86)), ("r", (24, 84, 76, 96)), ("p", [(50, 2), (60, 18), (56, 30), (44, 30), (40, 18)]),
               ("-p", [(50, 14), (54, 22), (50, 28), (46, 22)]), ("p", [(62, 40), (70, 42), (70, 60), (62, 58)])],
    "scroll": [("r", (24, 14, 76, 86)), ("e", (14, 6, 34, 22)), ("e", (66, 6, 86, 22)), ("e", (14, 78, 34, 94)), ("e", (66, 78, 86, 94)),
               ("-l", [(34, 32), (66, 32)], 3), ("-l", [(34, 44), (66, 44)], 3), ("-l", [(34, 56), (60, 56)], 3),
               ("-e", (52, 62, 66, 76))],
    "scope": [("p", [(8, 66), (60, 26), (72, 42), (20, 82)]), ("p", [(58, 20), (78, 6), (92, 26), (74, 42)]),
              ("-e", (76, 14, 86, 24)), ("l", [(36, 66), (30, 96)], 4), ("l", [(40, 64), (54, 96)], 4)],
    "crate": [("r", (12, 30, 88, 90)), ("p", [(12, 30), (30, 12), (98, 12), (88, 30)]), ("-r", (20, 38, 80, 82)),
              ("l", [(20, 38), (80, 82)], 6), ("l", [(80, 38), (20, 82)], 6)],
    "dice": [("p", [(50, 4), (90, 26), (90, 72), (50, 96), (10, 72), (10, 26)]), ("-l", [(10, 26), (50, 48), (90, 26)], 3),
             ("-l", [(50, 48), (50, 96)], 3), ("-e", (44, 20, 56, 30)), ("-e", (22, 50, 32, 62)), ("-e", (66, 64, 76, 76)),
             ("-e", (68, 46, 78, 58))],
}
G["laurel"] = ([("l", [(50 + math.cos(a) * 40, 52 + math.sin(a) * 40) for a in np.linspace(math.pi * 0.62, math.pi * 1.45, 12)], 4),
                ("l", [(50 + math.cos(a) * 40, 52 + math.sin(a) * 40) for a in np.linspace(math.pi * 0.38, -math.pi * 0.45, 12)], 4)]
               + [("e", (50 + math.cos(a) * 40 - 7 + side * 6, 52 + math.sin(a) * 40 - 4, 50 + math.cos(a) * 40 + 7 + side * 6, 52 + math.sin(a) * 40 + 4))
                  for side, arc in ((-1, np.linspace(math.pi * 0.7, math.pi * 1.4, 5)), (1, np.linspace(math.pi * 0.3, -math.pi * 0.4, 5))) for a in arc])


# Every glyph by power. Within a discipline no two powers share a glyph.
POWER_GLYPH = {
    # Acts of Faith
    "divine_guidance": "sun_eye", "hand_of_the_emperor": "hand", "light_of_the_emperor": "sun",
    "aegis_of_the_emperor": ("relic", "shield"), "the_passion": "flame_heart", "spirit_of_the_martyr": "wings",
    # Librarius
    "smite": ("power", "blast"), "might_of_heroes": ("relic", "fist"), "veil_of_time": "hourglass", "null_zone": "null",
    "fury_of_the_ancients": "comet", "gate_of_infinity": ("power", "teleport"), "vortex_of_doom": "spiral",
    "unleash_rage": "flame", "living_lightning": "chain_bolt",
    # Rites of Battle
    "oath_of_moment": "crosshair", "rites_of_battle": ("relic", "banner"), "combat_doctrines": "chevrons_up",
    "orbital_bombardment": "strike",
    # Power of the Waaagh!
    "frazzle": ("power", "blast"), "warpath": "crossed", "da_jump": ("power", "teleport"), "eadbanger": "burst",
    "zzap": "chain_bolt", "power_vomit": "vomit", "foot_of_gork": "foot",
    # Da Boss's Orders
    "get_stuck_in": ("relic", "klaw"), "waaagh_call": "orks", "mob_rule": "crowd", "green_tide": "wave",
    # Dark Hereticus
    "infernal_gaze": "eye", "prescience": "crosshair", "warptime": "hourglass", "death_hex": ("power", "curse"),
    "diabolic_strength": ("relic", "fist"), "gift_of_chaos": "horned_skull", "weaver_of_fates": "threads",
    "miasma_of_pestilence": "fly", "delightful_agonies": "heart",
    # Dark Pacts
    "dark_pact": "hand", "death_to_the_false_emperor": "skull", "the_long_war": "crossed", "dark_apotheosis": "chaos_crown",
    # Stage 1 of the larger spell set (decision 0046)
    "holy_fusillade": ("relic", "gun"), "purge_the_unclean": "flame", "the_emperors_wrath": "strike",
    "faith_is_our_shield": ("relic", "shield"), "wrath_of_the_righteous": "crossed", "divine_intervention": ("relic", "halo"),
    "blessed_radiance": ("relic", "brazier"),
    # Hymns and Rites
    "divine_ministration": "candle", "verse_of_holy_piety": "book", "rites_of_restoration": ("power", "prepare"),
    "chorus_of_spiritual_fortitude": "seal", "catechism_of_repugnance": "scroll", "refrain_of_blazing_piety": ("relic", "icon"),
    "psalm_of_righteous_smiting": ("relic", "mace"), "litany_of_enduring_faith": "heart", "pure_faith": ("relic", "amulet"),
    "blessings_of_the_faithful": ("power", "bless"), "suffering_and_sacrifice": ("relic", "nails"), "final_redemption": "laurel",
    # Stratagems
    "armour_of_contempt": ("relic", "armour"), "smokescreen": "wave", "honour_the_chapter": ("relic", "sword"), "hellfire_shells": "shard",
    "transhuman_physiology": "helm", "steady_advance": "boot", "linebreaker_bombardment": "comet", "combat_revival": ("relic", "device"),
    # Librarius
    "quickening": "wings", "the_avenger": "flame", "machine_curse": "cog", "temporal_corridor": "hourglass",
    "psychic_fortress": ("relic", "hood"), "force_dome": ("relic", "shield"), "psychic_scourge": "eye",
    "storm_of_the_emperors_wrath": "strike",
    # Waaagh! and Da Boss's Orders
    "fists_of_gork": ("relic", "fist"), "jabbin_fingerz": "hand", "da_krunch": ("relic", "hammer"),
    "hit_em_harder": ("relic", "axe"), "da_big_race": "boot", "more_dakka": ("relic", "gun"), "breakin_eads": "skull",
    "bigkilla_boss": "crown",
    # Dark Hereticus and Dark Pacts and Prayers
    "dark_flame": "flame", "warp_marked": "shard", "pact_of_flesh": ("relic", "nails"), "cursed_earth": "skull",
    "possession": "chaos_crown", "daemonforge": ("relic", "sword"), "litany_of_despair": "scroll",
    "hatred_eternal": ("relic", "axe"), "tide_of_traitors": "crowd", "winds_of_the_warp": "spiral",
    "soultearer_portent": "horned_skull",
    # Stage 2: sub-faction powers and the rest of the lists (decision 0047)
    "honour_the_martyrs": "candle", "martyred": "wings", "inviolate_shieldwall": ("relic", "shield"),
    "stoic_endurance": ("relic", "armour"), "holy_rage": "flame_heart", "quick_to_anger": "burst",
    "deeds_not_words": ("relic", "sword"), "selfless_heroism": ("relic", "halo"), "holy_trinity": ("relic", "gun"),
    "devout_serenity": "seal", "terrible_knowledge": "book", "suffer_not_the_witch": ("relic", "brazier"),
    "scions_of_guilliman": "space_marines", "tactical_flexibility": "chevrons_up", "wings_of_sanguinius": "wings",
    "jaws_of_the_world_wolf": "burst", "born_in_the_saddle": "boot", "the_howling_wind": "wave",
    "unbridled_carnage": ("relic", "axe"), "eadbutt_wave": "burst", "speedwaaagh": "chevrons_up",
    "zoomin_jump": ("power", "teleport"), "showin_off": ("relic", "gun"), "shiny_zzap": "chain_bolt",
    "ded_sneaky": ("relic", "cloak"), "kunnin_fog": ("relic", "hood"), "tough_as_squig_hide": ("relic", "squig"),
    "lucky_glow": ("relic", "orb"), "excessive_cruelty": ("relic", "nails"), "infernal_power": ("relic", "staff"),
    "fury_of_khorne": ("relic", "axe"), "wrathful_entreaty": "horned_skull", "cloud_of_flies": "fly",
    "warp_borne_foresight": "eye", "blissful_devotion": "heart", "only_in_death_does_duty_end": "skull",
    "careen": "cog", "orks_is_never_beaten": ("relic", "klaw"), "fear_of_the_darkness": "null",
    "roar_of_mork": "orks", "terrifying_phenomena": "horned_skull",
    # Psychic schools (decision 0057)
    "iron_arm": ("relic", "fist"), "enfeeble": "null", "warp_speed": "chevrons_up", "endurance": "heart",
    "haemorrhage": "chain_bolt", "life_leech": "flame_heart",
    "forewarning": "eye", "misfortune": "dice", "perfect_timing": "crosshair", "scriers_gaze": "sun_eye",
    "foreboding": "hourglass", "precognition": "eye",
    "flame_breath": "flame", "fire_shield": ("relic", "shield"), "fiery_form": "flame_heart",
    "spontaneous_combustion": "burst", "sunburst": "sun", "molten_beam": "strike", "inferno": "flame",
    "assail": "shard", "levitation": "wings", "crush": ("relic", "fist"), "telekine_dome": ("relic", "shield"),
    "objuration_mechanicum": "cog", "shockwave": "wave", "psychic_maelstrom": "spiral",
    "psychic_shriek": "burst", "terrify": "horned_skull", "mental_fortitude": ("relic", "hood"),
    "shrouding": ("relic", "cloak"), "invisibility": ("relic", "cloak"), "hallucination": "threads",
    "dominate": "crown",
}

SKILL_GLYPH = {
    "close_combat": "crossed", "fortitude": ("relic", "armour"), "command": ("relic", "banner"), "logistics": "crate",
    "scouting": "scope", "requisition": "aquila", "acts_of_faith": "candle", "psychic_mastery": "eye",
    "waaagh": "orks", "marks_of_chaos": "chaos",
    "fire_discipline": ("relic", "gun"), "shock_assault": ("relic", "chainsword"), "warding": ("relic", "shield"),
    "recruitment": "crowd", "supply": ("relic", "pack"), "martyrdom": "flame_heart",
    "codex_tactics": "book", "big_mob": ("relic", "klaw"), "long_war": "hourglass",
}
SKILL_FAMILY_COL = {"Combat": "#b8452e", "Command": "#c9973a", "Logistics": "#6e8a4a", "Scouting": "#4f8a96",
                    "Faith": "#e0b850", "Psyker": "#6a7cf0", "Waaagh!": "#7cc03a", "Dark Gods": "#c03a30"}

BOON_GLYPH = {"daemonic_strength": ("relic", "fist"), "iron_hide": ("relic", "armour"), "unholy_vigour": "heart",
              "daemon_weapon": ("relic", "sword"), "unnatural_swiftness": "wings", "dark_charisma": "crown"}
BOON_COL = "#b0202a"

LEGEND_GLYPH = {"boots": "boot", "hymn": "book", "hand": "hand", "writ": "seal", "ancient": "helm", "shard": "shard"}
LEGEND_COL = "#a8641e"

FACTION_COL = {"sororitas": "#b0222a", "space_marines": "#2f5fb8", "orks": "#5c9a2a", "chaos": "#7a2fa0", "any": "#7a6a58"}


def glyph_fn(spec, emblems):
    """A draw function fn(d, W) for a glyph name, ("relic"|"power", shape), or an emblem/icon name."""
    if isinstance(spec, tuple):
        src = R.RELICS if spec[0] == "relic" else R.POWERS
        return R.draw(src[spec[1]])
    if spec in emblems:
        return emblems[spec]
    return R.draw(G[spec])


# --- rendering ----------------------------------------------------------------

def _mask(draw_fn, size):
    img = Image.new("L", (size, size), 0)
    draw_fn(ImageDraw.Draw(img), size)
    return np.asarray(img, np.float32) / 255.0


def _plate(shape, W):
    """The plate's mask at W x W."""
    img = Image.new("L", (W, W), 0)
    d = ImageDraw.Draw(img)
    c = W / 2
    r = W * 0.47
    if shape == "round":
        d.ellipse([c - r, c - r, c + r, c + r], fill=255)
    elif shape == "octagon":
        pts = [(c + math.cos(math.pi / 8 + k * math.pi / 4) * r * 1.04, c + math.sin(math.pi / 8 + k * math.pi / 4) * r * 1.04) for k in range(8)]
        d.polygon(pts, fill=255)
    elif shape == "shield":
        d.polygon([(c - r * 0.88, c - r * 0.92), (c + r * 0.88, c - r * 0.92), (c + r * 0.9, c + r * 0.05),
                   (c + r * 0.55, c + r * 0.65), (c, c + r * 1.0), (c - r * 0.55, c + r * 0.65), (c - r * 0.9, c + r * 0.05)], fill=255)
        d.ellipse([c - r * 0.25, c - r * 1.02, c + r * 0.25, c - r * 0.62], fill=255)
    elif shape == "spiked":
        d.polygon(_star(c, c, r * 1.02, r * 0.84, 8, rot=-math.pi / 2), fill=255)
        d.ellipse([c - r * 0.88, c - r * 0.88, c + r * 0.88, c + r * 0.88], fill=255)
    return np.asarray(img.filter(__import__("PIL.ImageFilter", fromlist=["x"]).GaussianBlur(W / 400)), np.float32) / 255.0


def _bevel(mask, width, light=(-0.6, -0.75)):
    """Light on a raised shape: 0.5 flat, more facing the light, less away from it."""
    dist = ndimage.distance_transform_edt(mask > 0.5)
    h = np.clip(dist / width, 0, 1)
    h = np.sin(h * math.pi / 2)
    gy, gx = np.gradient(ndimage.gaussian_filter(h, 1.2))
    return np.clip(0.5 - (gx * light[0] + gy * light[1]) * width * 0.9, 0, 1), h


def _gold(shade, base="#d9ab4f"):
    g = _hex(base)
    lo = np.array([0.22, 0.12, 0.04], np.float32)
    hi = np.array([1.0, 0.95, 0.78], np.float32)
    s = shade[..., None]
    return np.where(s < 0.5, lo + (g - lo) * (s / 0.5), g + (hi - g) * ((s - 0.5) / 0.5)).astype(np.float32)


def render(glyph, field_col, shape="round", glyph_scale=0.56, seed=0):
    W = S
    rng = np.random.default_rng(seed)
    plate = _plate(shape, W)
    rim_w = W * 0.055
    inner = ndimage.binary_erosion(plate > 0.5, iterations=int(rim_w)).astype(np.float32)
    inner = ndimage.gaussian_filter(inner, 1.0)
    # The enamel field: the colour deep in the middle, nearly black at the rim, with a cloudy grain.
    yy, xx = np.mgrid[0:W, 0:W].astype(np.float32) / W
    rad = np.sqrt((xx - 0.44) ** 2 + (yy - 0.40) ** 2)
    col = _hex(field_col)
    lum = float(col @ np.array([0.3, 0.59, 0.11], np.float32))
    if lum > 0.5:   # gold on a pale field would vanish: deepen the enamel
        col = col * (0.5 / lum) * 0.85
    t = np.clip(1.0 - rad / 0.62, 0, 1)[..., None]
    cloud = ndimage.gaussian_filter(rng.random((W // 8, W // 8)).astype(np.float32), 2.0)
    cloud = np.kron(cloud, np.ones((8, 8), np.float32))[:W, :W]
    cloud = (cloud - cloud.mean()) / (cloud.std() + 1e-6)
    field = col * (0.16 + 0.78 * t ** 1.4) * (1.0 + 0.10 * cloud[..., None])
    field = np.clip(field, 0, 1)
    # The glyph, centred, with a soft glow of the field's colour behind it and a cast shadow.
    gs = int(W * glyph_scale)
    gm_small = _mask(glyph, gs)
    gm = np.zeros((W, W), np.float32)
    o = (W - gs) // 2
    gm[o:o + gs, o:o + gs] = gm_small
    gm *= inner
    glow = ndimage.gaussian_filter(gm, W * 0.035)
    field = field + col[None, None, :] * 0.0 + (np.clip(col * 1.6, 0, 1) * glow[..., None] * 0.9)
    shadow = ndimage.shift(ndimage.gaussian_filter(gm, W * 0.006), (W * 0.014, W * 0.010), order=1)
    field = field * (1 - 0.65 * np.clip(shadow - gm, 0, 1)[..., None])
    gshade, _ = _bevel(gm, W * 0.018)
    gold_glyph = _gold(gshade * 0.85 + 0.15 * (1 - yy))
    # The rim: gold, bevelled, with a dark line where it meets the field.
    rim = np.clip(plate - inner, 0, 1)
    rshade, _ = _bevel(plate, rim_w)
    rim_rgb = _gold(rshade, "#c79a44")
    line = np.clip(ndimage.gaussian_filter(inner, 2.0) - inner, 0, 1) + np.clip(inner - ndimage.binary_erosion(inner > 0.5, iterations=3), 0, 1) * 0.6
    rgb = field * inner[..., None] + rim_rgb * rim[..., None]
    rgb = rgb * (1 - 0.6 * np.clip(line, 0, 1)[..., None])
    rgb = rgb * (1 - gm[..., None]) + gold_glyph * gm[..., None]
    # A glint on the upper left of the rim.
    glint = np.exp(-(((xx - 0.24) ** 2 + (yy - 0.2) ** 2) / 0.004)) * rim
    rgb = np.clip(rgb + glint[..., None] * 0.5, 0, 1)
    alpha = np.clip(plate, 0, 1)
    out = Image.fromarray(np.dstack([rgb * 255, alpha * 255]).astype(np.uint8), "RGBA")
    return out.resize((OUT_SIZE, OUT_SIZE), Image.LANCZOS)


def all_badges(emblems, icons):
    """[(name, image, note)] for every badge, from the game's data."""
    em = dict(emblems)
    em.update(icons)
    G["aquila"] = []
    out = []
    powers = json.load(open("data/powers.json"))
    for pid, p in powers["powers"].items():
        disc = powers["disciplines"][p["discipline"]]
        spec = POWER_GLYPH.get(pid, ("power", p["effect"]["type"]))
        out.append(("power_" + pid, render(glyph_fn(spec, em), disc["color"], "round", 0.56, hash_seed(pid)), "power badge"))
    arts = json.load(open("data/artifacts.json"))["artifacts"]
    for aid, a in arts.items():
        who = a.get("who", ["any"])
        fac = who[0] if len(who) == 1 else "any"
        col = FACTION_COL.get(fac, FACTION_COL["any"])
        if a.get("rarity") == "legendary":
            col = "#c8781e" if fac == "any" else col
        spec = ("relic", a["icon"]) if a.get("icon") in R.RELICS else "skull"
        out.append(("relic_" + aid, render(glyph_fn(spec, em), col, "octagon", 0.6, hash_seed(aid)), "relic badge"))
    skills = json.load(open("data/skills.json"))["skills"]
    for sid, sk in skills.items():
        spec = SKILL_GLYPH.get(sid, "crossed")
        spec = "space_marines" if spec == "aquila" else spec
        out.append(("skill_" + sid, render(glyph_fn(spec, em), SKILL_FAMILY_COL.get(sk.get("family", ""), "#8a7a5a"), "shield", 0.52, hash_seed(sid)), "skill badge"))
    boons = json.load(open("data/heroes.json"))["chaos_boons"]["boons"]
    for bid in boons:
        out.append(("boon_" + bid, render(glyph_fn(BOON_GLYPH.get(bid, "chaos"), em), BOON_COL, "spiked", 0.5, hash_seed(bid)), "Chaos boon badge"))
    legends = json.load(open("data/campaign.json"))["legends"]
    for lid in legends:
        out.append(("legend_" + lid, render(glyph_fn(LEGEND_GLYPH.get(lid, "laurel"), em), LEGEND_COL, "round", 0.5, hash_seed(lid)), "campaign Legend badge"))
    return out


def hash_seed(s):
    h = 2166136261
    for ch in s.encode():
        h = (h ^ ch) * 16777619 % (2 ** 32)
    return h
