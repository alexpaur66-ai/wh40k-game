# 0058: Battle looks: blasts and powers that look like themselves, roles on the plates, host styles, a calmer ground

Date: 2026-12-14

Saša, after playing the builds of 13 and 14 December (translated): "the fights are weird because everyone is ranged; every spell I tried looks the same: a purple ball flies, does damage and maybe a debuff, terribly boring; the units should be far more distinct by their look, nearly all of them look alike; the whole battlefield wants redoing."

This is the first stage of the answer and it changes looks and sounds only. No rule, number or AI choice changes: every report (`balance`, `skirmish`, `tactical`) stands as it was. The rules stage (a full range for each weapon, close-range Seraphim and Dominions, an AI that steps to its range) is a decision of its own, because it moves the class bands and needs its three reports.

## What was measured first

On main cd08139, 144 battles played by the battle AI on the battlefield (every class pairing, seed 7):

- 19 of the 32 faction units shoot. The line a faction starts with shoots most of all: Sororitas 4 of 4, Space Marines 3 of 4, Chaos 2 of 4, Orks 1 of 4.
- 62 to 75% of the troops' actions are shots; the first blow in close combat comes in round 2.3 to 3.4.
- The "purple ball" had three sources. (1) The free warp blast: every psyker, every round, in one fixed violet whatever the faction. (2) The quick battle drew every blast as one violet bolt and never asked `FxRecipes` for a look (decision 0048 did not reach it). (3) On the battlefield, every power aimed at one enemy (the psykers' starters, the curses) flew as its family's orb.
- Of 128 battle powers, 78 bless, 27 blast, 16 curse and 7 heal. That is a matter for the rules stages (new verbs: move, terrain, control, summon); this decision makes the ones that exist look apart.

## One enemy, eight ways across the field

`FxRecipes.WAYS`: how harm reaches one enemy. `FxLayer.deliver(way, from, to, colour, options)` plays one and says when it lands; `TacticalScene._deliver` and `BattleScene._send` call it for the battlefield and the quick battle.

| Way | What is seen | Who |
|---|---|---|
| `orb` | a ball flies (as everything did before) | Smite alone: a power flies a ball only when `FxRecipes.POWERS` names one |
| `arc` | forked lightning from the hand, a tongue grounding beside the target | the Librarian's warp blast, Frazzle |
| `lob` | a ball thrown high overhand, coming down on their heads | the Weirdboy's warp blast |
| `crawl` | a rift tearing along the ground to the target's feet, leaving a scorch | the Sorcerer's warp blast |
| `sky` | it falls from above (a pillar of light for a warp blast) | 'Eadbanger, Zzap, Gift of Chaos, Suffer Not the Witch; any new blast that names no way |
| `gaze` | twin beams from the eyes | Infernal Gaze |
| `tether` | a thread of power held between the two | Psychic Scourge, Shiny Zzap |
| `brand` | nothing flies: the mark burns onto the ground under the target and closes on it | every curse on one enemy (Death Hex, Warp Marked, Terrible Knowledge, Oath of Moment), Machine Curse |

Of the 14 powers aimed at one enemy, one still flies a ball. `FxRecipes.power()` returns the `"way"`; a new power takes `sky` (a blast) or `brand` (a curse) unless `POWERS` gives it its own.

## The free warp blast, each family's own

`FxRecipes.warp_blast(faction)` gives the family's colour, way, landing and sound (`WARP_BLAST_FX`):

| Family | Colour | Way | Lands as | Sound |
|---|---|---|---|---|
| psy (Librarian) | blue-white | `arc` | `zap_psy` | `wb_psy` |
| waaagh (Weirdboy) | green | `lob` (`orb_waaagh`) | `burst_waaagh` | `wb_waaagh` |
| warp (Sorcerer) | violet | `crawl` | `hands_warp` | `wb_warp` |
| holy (a Sororitas hero whose blast comes from a relic) | gold | `sky` | `smite_holy` | `wb_holy` |

`WARP_BLAST_FX` also has a row for the command family (`sky`, `lance_orbital`); no faction's blast uses it today, because a Space Marine hero's blast is the psy family's whoever he is.

The caster's aura, the tint on the target, the number that pops and the scorch left on the ground take the family's colour too. Violet is now the Sorcerer's, where the lore puts it.

## The quick battle shows the same powers

`BattleScene` has an `FxLayer` over its cards and asks `FxRecipes.power` for every power: the family's colour and cast sound, the way across (or the line, chain, storm, wave of decision 0048), the landing sheet and its sound. The warp blast goes as on the battlefield. Before, every blast was one violet bolt and one sound.

## New sounds

Made by `tools/audio/power_sfx.py` like the rest of decision 0048's (synthesis, OGG): `wb_psy` (2), `wb_waaagh` (2), `wb_warp` (2), `wb_holy`, `pw_brand`, `pw_crawl`. Nobody has heard them on Windows yet; they were checked for length, level and their place in `hit_ms.json` only.

## What a unit is for, beside its count

`UnitRole` reads the role from the data the game already has and `TacticalScene._paint_plate` draws its sign beside the count, in the side's colour:

| Role | From | Sign |
|---|---|---|
| hero | the hero's token | star |
| machine | `"vehicle"` | cog |
| jump | trait `jump` | two chevrons |
| flame | weapon sound `flamer`, `burna` | flame |
| heavy | shoots, weapon sound `heavy`, `rokkit`, `plasma`, `gauss` | crosshair with a heart |
| shoot | shoots | thin crosshair |
| melee | everything else | crossed blades |

Of the 48 units in `data/units.json`: 20 melee, 11 shoot, 7 machine, 5 heavy, 3 jump, 2 flame. A war machine that shoots shows the cog, not the crosshair: what it is said more than how it fights.

## Hosts: three ways to stand, the player's pick

Decision 0052 raised hosts to 64 pictures at Saša's wish; at that number each figure is about 20 to 25 pixels tall and the factions' figures read as one brown mass. Rather than take 0052 back, the host has a style (`FigureRig.host_style`, `HOST_STYLES`):

- **ranks** (as a game starts, and exactly decision 0052): up to 64 small pictures.
- **vanguard**: the same ranks, darker (`VANGUARD_SHADE`), behind a front picture that stands at 0.86 of a lone figure (`VANGUARD_K`, `lead_k()`).
- **few**: at most `FEW_MAX` 12 pictures, each larger (0.6 to 0.78 of a lone figure, where the ranks go down to 0.42).

H on the battlefield goes round them and stands the hosts again at once; the settings have "Hosts on the battlefield"; the choice is kept (`Prefs` `host_style`). The tests of decisions 0035 and 0052 hold in "ranks". Which one a game should start with is Saša's to say after seeing all three.

## A calmer ground

The ground under the troops had as much contrast and warm colour as the figures on it. `BattleBackdrop.FADE_SHADER` now takes `calm`, `calm_to` and `soften` for the ground layer (painted or composed): 62% of its colour goes toward a cool grey (`GROUND_CALM`, `GROUND_CALM_TO`), and its finest detail is softened by 35% (`GROUND_SOFTEN`, read from a blurred mip). The sky and the far land keep their colour. Three numbers to tune, no picture changed.

## What this does not do, and why

- **No rule.** A hard range fails while a move still ends the turn; making the warp blast cost the turn was tried and dropped in decision 0012 (psykers fell to 14 to 44%); the played and quick battles already differ by 30 to 40 points for some classes (`docs/tactical-report.md`), so a positional rule needs its reports. Those are the next stage.
- **The figures' own colour.** At battlefield size the four factions' figures still read as brown (Marines are blue-grey only when zoomed). A per-faction grade in code is the next small piece; the battle models' repaint waits to see whether that is enough.
- **`HOST_MAX` stays 64**, see above.

## Showcase

`battle_looks` in `data/showcase.json` (three variants: Librarian, Weirdboy, Sorcerer, each at level 12 with every power of its school, against a foe's hosts): the warp blast, the ways, H, the plates, the ground, and the quick battle.

## Tests and tools

- `tests/power_looks_tests.gd`: `one_enemy_is_reached_its_own_way` (every power aimed at one enemy has a way the screens can play, curses brand, at most one in five flies a ball, a new power falls from above or brands) and `each_family_has_its_warp_blast` (three psyker families differ in way, colour and sound; sheets baked, sounds there).
- `tests/honour_tests.gd`: `hosts_stand_in_three_styles` (decision 0052's numbers in ranks; vanguard and few) and `plates_name_the_role`.
- `tests/showcase_tests.gd` `_battle_looks`.
- `tests/ui_battle_looks.gd` (run by `ui_tactical.gd`; alone with `-- only=looks`): a Sorcerer's rift on the real battlefield, Infernal Gaze, every way played between two tokens, H through every style, the plates, the calmed ground, then the same armies' quick battle with its effects.
- `tools/dev/film_battle.gd`: `hosts=vanguard` (or `few`, `ranks`) and `quick=1` (films the quick battle).
