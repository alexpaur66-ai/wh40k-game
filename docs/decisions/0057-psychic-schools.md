# 0057: Spells stage 4: the five psychic schools

Date: 2026-12-14

Stage 4 of the spells Saša asked for (decision 0046, Saša's pick **"A: All of it, about 190"**). It adds the five psychic schools of 7th edition and how a psyker comes to one, as Saša chose on the doc "Spells and relics: audit and proposal":
- choice 2, **"A: Shrine teaches all, as today"**: nothing changes in how a stronghold teaches powers;
- choice 3, **"A: Pick one at first Great Shrine"**: a Librarian or a Sorcerer takes one school, for good, the first time it studies at the building that teaches level 3 and 4 powers;
- choice 4, **"A: Not now, after the five stages"**: no level 5 powers; skills keep four ranks.

## What is in the game now
170 powers (137 before, 33 new), every one with its `"text"`, a `"flavour"` line, `"lore": "canon"` and `"source": "B7"` (the 7th edition disciplines; the pages are listed under B7 in decision 0046). Biomancy and Divination have six: their primaris powers (Smite, Prescience) are already the Librarius' and the Dark Hereticus' own.

| School | Level I | Level II | Level III | Level IV |
|---|---|---|---|---|
| Biomancy | Iron Arm, Enfeeble | Warp Speed, Endurance | Haemorrhage | Life Leech |
| Divination | Forewarning, Misfortune | Perfect Timing, Scrier's Gaze | Foreboding | Precognition |
| Pyromancy | Flame Breath, Fire Shield | Fiery Form, Spontaneous Combustion | Sunburst, Molten Beam | Inferno |
| Telekinesis | Assail, Levitation | Crush, Telekine Dome | Objuration Mechanicum, Shockwave | Psychic Maelstrom |
| Telepathy | Psychic Shriek, Terrify | Mental Fortitude, Shrouding | Invisibility, Hallucination | Dominate |

## How a psyker comes to a school
- A school is a discipline in `data/powers.json` marked `"school": true` with no classes of its own. `"schools"` there says who takes one (`"classes"`: librarian, sorcerer), at which teaching level (`"at_hall": 4`, the Great Shrine) and the computer's pick per class (`"pick"`: Divination for the Librarian, Telekinesis for the Sorcerer; see "Fights that last" below for why not Telepathy).
- `Powers.school_due(hero, hall_level)`, `set_school` (once, for good), `school_of`, `default_school`. `Powers.discipline_powers` holds the school's powers beside the hero's own, so `Powers.sync` learns them as it learns the rest: level I at once, the others by the rank of Psychic Mastery and where the hero has studied. A school's powers are paid from the hero's own pool, and the backfire is its own discipline's (`Powers.home_discipline`).
- `GameState.study`: a computer's hero takes its class's pick at once; a person's hero gets an event `"school"`, which `main.show_events` answers with the choice (`main.school_choice`, `scripts/ui/school_picker.gd`: the five schools side by side with their signs, words and powers by level; the hovered school's painting behind; "Take it, for good" asked once more). "Later" leaves it to the spellbook, whose tab "Psychic schools" offers the choice while it waits (`GameState.school_waiting`, `choose_school`). Studying when a turn begins tells it in the news.
- Staged battles and balance runs (`Powers.learn_all`) give the class's pick.
- The spellbook shows the school as a tab of its own; the codex has a page for each school.

## New kinds of effect
`scripts/core/powers.gd`, the quick battle (`AutoResolver`) and the battlefield (`TacticalBattle`); `_effects` in `data/powers.json` lists them.
- `push` (Assail, Shockwave, Psychic Maelstrom): on the battlefield each struck enemy is thrown that many hexes straight away from the caster (`TacticalBattle._push`, event `"move"` with `"pushed"`). The quick battle has no hexes, so there it is damage only.
- `flight` (Levitation): the unit leaps like jump troops while it lasts (`has_trait(u, "jump")`); its move event says `"flight"`, so no jump packs fire.
- `burn_back` + `burn_back_per_level` (Fire Shield, Fiery Form): whoever strikes the unit in close combat catches fire (`Powers.burn_back`), never a shooter.
- `steadfast` (Mental Fortitude): fear (`no_counter`) and control do not take hold.
- `control` (`dominate` or `confuse`), `control_turns`, `control_pct` (Dominate, Hallucination): a cursed troop stack, never a hero, spends its next turn striking a stack of its own side (dominate) or whoever stands nearest, friend or foe (confuse) (`Powers.controlled_target`; `TacticalBattle._controlled_turn` plays it, event `"controlled"`). With nobody of its own side left, a dominated stack stands bewildered, in both kinds of battle; a power that lifts curses lifts a turn still owed.
- Map type `scry` (Scrier's Gaze): the land within its radius of the hero is seen and charted (`GameState.cast_map_power`).
- The computer weighs all of them in `Powers._lasting_value` (`control` by the stack's output, times its chance; `burn_back` by the foe's share of close combat).
- The battlefield shows them (`PowerMarks`, `FxRecipes.marks_of`): strings over a turned stack, a mantle of flame at the shoulders, swirling air under a flying unit, a crown of light over a steadfast one; a pushed unit is thrown, still facing its foe.

## Where the rules are not the tabletop's
- Foreboding gives ranged units the first strike and one more return blow for 2 rounds; the game has no overwatch.
- Levitation works in battle only (the tabletop lets the psyker fly over terrain).
- Life Leech heals the caster alone.
- Perfect Timing: no long-range penalty and 50% of armour ignored, for a round.
- Invisibility: 60% less damage from shots, and powers aimed at the unit fail three times in four.
- Precognition (a level 4 power here, so that Divination has one): the first strike, one more return blow and 10% less damage for 2 rounds.
- The 7th edition's psychic tests and Leadership are a chance where they matter (Dominate takes hold 6 times in 10).

## Tuning
`tools/dev/power_probe.gd` now takes `school=<id>`, `school=all` (each of the five and none) or `school=none`. Each school for the Librarian and the Sorcerer against all eight classes, 20 fights a pair, at each stage. Changed from the first numbers:
- Crush: damage 12 + 8 a level and a stun 4 in 10 (it stunned every time: Sorcerer 79% at Border clash with Telekinesis).
- Telekine Dome: 20% less damage from shots (was 50%; in a quick battle it covers the whole army).
- Shockwave: stuns 1 in 4 (was 4 in 10).
- Psychic Shriek: within 2 hexes, 6 + 4 a level (was 3 hexes, 8 + 5).
- Shrouding 25% (was 30%), Invisibility 60% and 3 in 4 (was 75% and 9 in 10).
- Precognition: for 2 rounds, no attack and defence (was the whole battle, +3/+3: Sorcerer 85% at Warzone with Divination).
- Enfeeble: -1 attack, -1 speed, 3 rounds (was -2 attack for the battle: Sorcerer 73% at Border clash with Biomancy).
- Endurance: regains 4% a round (was 6%).
- Inferno: 16 + 7 a level, burns 4 + 2 (was 20 + 8, 6 + 2).
- Dominate: takes hold 6 times in 10 (it took the Sorcerer to 67% at Warzone).

After: every school within a few points of no school for the Librarian (48-55% at every stage); for the Sorcerer within about +5 at Border clash and Warzone and -6 to +1 at Apocalypse, where the computer sometimes casts a school's power in place of a stronger one of its own (Inferno, Precognition).

Class averages in `docs/skirmish-report.md` (200 fights a pair; main before this in brackets):

| Stage | Librarian | Sorcerer | the other six |
|---|---|---|---|
| Border clash | 46 (44) | 55 (57) | 38-55 |
| Warzone | 42 (42) | 62 (59) | 38-68 |
| Apocalypse | 51 (54) | 42 (43) | 40-66 |

The Weirdboy stays above the band at Warzone, 68 (68 on main), and now stands at 66 at Apocalypse (65.4 on main, 66.0 now: it beats the computer's Telekinesis Sorcerer 76 times in 100, where it beat main's Sorcerer 70 times). The Weirdboy was out of band before this stage and is left for the balance pass decision 0052 named. In played battles (`docs/tactical-report.md`, after decisions 0060 and 0061; 20 fights a pair, where one pairing flipping moves a class about 14 points, so read the margin) the Librarian wins 43 / 49 / 54% with margins +5 / +21 / +17 (main: 57 / 47 / 52%, +12 / +17 / +19) and the Sorcerer 85 / 74 / 60% with +35 / +41 / +6 (main: 74 / 76 / 62%, +28 / +44 / +3).

## Fights that last
The battle AI must finish its fights inside the 40 rounds (`tactical_tests`, `test_result_fits_the_contract`). The computer's first pick for the Sorcerer, Telepathy, broke that: its Sorcerer spends its points on the enemy's troops (Invisibility, Hallucination, Dominate, Terrify) where main's threw Gift of Chaos at the enemy hero, so a late fight against a Hospitaller ends as a duel against a hero untouched and healed each round by Acts of Faith. Played to the end by the battle AI, Sorcerer against all eight classes in both seats, 10 seeds a pair (160 fights):

| Sorcerer's school | Warzone | Apocalypse |
|---|---|---|
| main (no schools) | 0 | 1 |
| none | 0 | 1 |
| Biomancy | 0 | 1 |
| Divination | 0 | 0 |
| Pyromancy | 0 | 6 |
| Telekinesis | 0 | 0 |
| Telepathy | 0 | 18 (of the 20 against the Hospitaller) |

Every school for the Librarian: 0 at Warzone, at most 2 at Apocalypse (Pyromancy). So the computer's Sorcerer takes Telekinesis. A person's Sorcerer may still take Telepathy, and its fights against a Hospitaller at that level, finished by the battle AI, often end at the round limit (the side with more health left holds the field): a duel against Acts of Faith, which the battle rethink's AI work now knows of.

## Pictures
Saša's batch 143 held a set for the schools (`05-Game-files/03-Future`): its five school icons (`assets/art/icons/school_<id>`) sign the schools in the choice, the spellbook and its tabs, and its five school paintings (`assets/art/screens/school_<id>`) stand behind the choice. Its `power_scrying` icon is Scrier's Gaze's icon and the map's sign for scrying. The other 32 school powers have engraved badges (`tools/art/badges.py`) until they are painted.

## Not in it
- The computer never casts Scrier's Gaze, and its school is its class's pick, not a choice by the game it is in.
- A school power shows its effects in the Librarius' blue whoever casts it (`FxRecipes.family`); a Sorcerer's Pyromancy is not drawn in warp colours.
- Daemonology (summoning) waits for painted daemons (Saša's choice 5, B).
- Stage 5: relics, the Resurrection Orb and the Chaos gifts.
