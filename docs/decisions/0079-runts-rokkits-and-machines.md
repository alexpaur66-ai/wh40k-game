# 0079: Runts, rokkits and machines: Thievin' Scavengers, Full Throttle, Piston-driven Brutality and the Shooty Power Trip

Date: 2026-12-21. Played battles only: the quick battle has no ground, no walk and no die of the Killa Kans, and nothing in it changes.

## Why

Decision 0078 left thirteen troops with only rules they share with others. Four of them are Orks: the Gretchin, who stand in every Ork army, the Stormboyz, the Deff Dread and the Killa Kans. The two walkers did not even carry the Waaagh!, so on the field they were a stack of numbers with a wreck that may blow apart. This piece gives each of the four the rule of its datasheet.

## What changes

Each rule is a trait in `data/tactics.json`.

- **Gretchin: Thievin' Scavengers** (`thievin_scavengers`). When a round begins with them on or next to ground worth holding that their side holds, 1 time in 2 their hero gets 3 points for its powers back, never past its pool (`"chance"`, `"points"`; `TacticalBattle.scavengers_at`, `scavenging`, `_scavenge`, called when a round begins, after the ground is counted; the event `scavenge`). One roll for each such objective. What they bring goes home with the hero: a battle has always handed the hero's points back to the map.
- **Stormboyz: Full Throttle** (`full_throttle`). Every leap ends in a charge: a blow after a move of 1 hex or more is one, where everyone else must cover 3 (`"run"` beside the rule `charge_min`; `TacticalBattle.charge_run`, read by `melee_mult`). Beside an enemy, a hop to another hex next to it is a charge again. The forecast and the hit carry `"throttle"` when the blow is a charge only by this rule.
- **Deff Dread: Piston-driven Brutality** (`piston_brutality`). On a charge each machine first rams its klaws home for 6 to 12 more damage, which no armour turns (`"damage"`; `TacticalBattle.pistons`). It is rolled apart from the blow and added to it; the forecast's `"pistons"` is the span, counted in `"min"` and `"max"`, and the hit's `"pistons"` what was dealt.
- **Killa Kans: Shooty Power Trip** (`shooty_power_trip`). Every shot of their own turn rolls a die of six faces. On 1 or 2 their own guns kick back and take 6% of the stack's health first, never the last of it, and the shot gains nothing; on 3 or 4 it deals 15% more; on 5 or 6 it deals 30% more (`"harm"`, `"more"`, `"toll_pct"`, `"pct"`, `"more_pct"`; `TacticalBattle.trip_toll`, `_power_trip`; the toll is a `tick` event marked `"trip"`, the hit says `"trip"`). The forecast says `"trip"`, `"trip_more"` and `"trip_toll"`, and runs from the wounded stack's plain shot to the luckiest face. The fire they answer with rolls nothing.

**The battle AI** reads the charge, the pistons and the die from the forecasts it already asks for. One thing is new: Gretchin fire on the move, and between shots worth much the same they now fire from on or beside ground their side holds, while their hero lives and its pool is not full (`BattleAI._loot_worth`, `LOOT`).

**The screen.** The plate says "Full Throttle: a charge after any leap: +25%", "Piston-driven Brutality: 12-24 of it no armour turns" and "Shooty Power Trip: a die adds 15% or 30%, or their guns kick back (25)". Over the stacks rise "Full Throttle!", "Piston-driven Brutality!", "Power trip: +30%", "The guns kick back!" and, when a round begins, "Thievin' Scavengers!" with the points over the hero. The Gretchin's card says "Scavenging" while they stand by the ground. The cards name all four traits.

**Words.** The codex page "Specialists of the line" has the four rules with the data's numbers; showcase "Runts, rokkits and machines" (build 2026-12-21: a Warboss with Gretchin, Boyz, Stormboyz, Killa Kans and Deff Dreads against a Canoness).

## Sources

The tabletop's 10th edition, on Wahapedia, through a tool that sums up a page and marks what it quotes (https://wahapedia.ru/wh40k10ed/factions/orks/Gretchin, .../Stormboyz, .../Deff-Dread, .../Killa-Kans; read 2026-12-21, the Stormboyz page from the tool's stored copy of 2026-12-20). The lines in quotation marks are the ones the tool gave as quoted; the rest is its summary.

- Gretchin, Thievin' Scavengers: "At the start of your Movement phase, roll one D6 for each objective marker you control" that has one or more units with this ability within range of it; if any of those rolls is a 4 or more, the player gains 1 Command point.
- Stormboyz, Full Throttle: "This unit is eligible to declare a charge in a turn in which it Advanced or Fell Back."
- Deff Dread, Piston-driven Brutality: "Each time this model ends a Charge move," the player picks an enemy unit within Engagement Range and rolls a D6: on a 2 to 5 that unit suffers D3 mortal wounds, on a 6 D3+3.
- Killa Kans, Shooty Power Trip: when the unit is picked to shoot, a D6 is rolled: on 1 or 2 the unit suffers D3 mortal wounds, on 3 or 4 its ranged weapons have +1 Strength until the phase ends, on 5 or 6 +1 Attacks.

What the game takes from them and what it does not:

- **Thievin' Scavengers.** The game has no Command points. What a hero spends on its orders and powers is its pool of points, so the Gretchin's find goes there: 3 points, the price of a power of the first level. The roll of 4 or more is 1 time in 2. "Within range" of a marker is on or next to it, as for Shock Assault (decision 0068).
- **Full Throttle.** The game has no Advance and nobody is held in a fight. What the rule gives on the tabletop, a charge where others may not make one, is read as a charge after a run too short for anyone else.
- **Piston-driven Brutality.** Mortal wounds are damage that no armour turns, which the game has for a wreck that blows apart. On the tabletop the dread's four klaw attacks deal 3 each and the ram D3 five times in six; 6 to 12 a machine beside a blow of 35 to 50 keeps about that share.
- **Shooty Power Trip.** The three thirds of the die are kept. More Strength and one more shot are both more damage here, the second the larger; the numbers are the game's.

## What was measured

Played win % of each class at Border clash / Warzone / Apocalypse, 20 fights a pairing (`docs/tactical-report.md`), with the margin in brackets:

| class | before | after |
|---|---|---|
| Canoness | 59 (-8) / 64 (-6) / 52 (-7) | 59 (-9) / 62 (-7) / 51 (-8) |
| Hospitaller | 46 (+9) / 36 (-1) / 54 (+15) | 46 (+8) / 36 (+0) / 53 (+14) |
| Captain | 56 (+7) / 53 (-5) / 41 (-5) | 57 (+7) / 50 (-6) / 36 (-5) |
| Librarian | 36 (-4) / 33 (-3) / 56 (+10) | 36 (-4) / 32 (-3) / 57 (+10) |
| Warboss | 49 (-6) / 52 (-4) / 41 (-2) | 48 (-7) / 53 (-3) / 43 (-1) |
| Weirdboy | 49 (+1) / 55 (+10) / 49 (+7) | 46 (+0) / 56 (+10) / 54 (+9) |
| Chaos Lord | 49 (-5) / 42 (-7) / 55 (-10) | 50 (-5) / 41 (-7) / 55 (-10) |
| Sorcerer | 54 (+9) / 52 (+9) / 54 (-2) | 56 (+9) / 52 (+9) / 55 (-2) |

By faction:

| faction | before | after |
|---|---|---|
| Adepta Sororitas | 53 (+1) / 50 (-4) / 53 (+4) | 53 (-1) / 49 (-4) / 52 (+3) |
| Space Marines | 46 (+2) / 43 (-4) / 49 (+3) | 47 (+2) / 41 (-5) / 47 (+3) |
| Orks | 49 (-3) / 54 (+3) / 45 (+3) | 47 (-4) / 55 (+4) / 49 (+4) |
| Chaos Space Marines | 52 (+2) / 47 (+1) / 55 (-6) | 53 (+2) / 47 (+1) / 55 (-6) |

Pairings won or lost outright, of 56 at each stage: 0 / 2 / 0 before, 0 / 3 / 0 after.

The quick battle's column of the report did not move, as it should not. Of the four troops the report's typical Ork armies field the Gretchin at every stage and the Deff Dread at Apocalypse; the Stormboyz and the Killa Kans are in none of them, so their rules move none of these numbers.

How often the two rules come up in the report's battles (the Ork classes' own fights, 70 a stage, counted with a scratch tool):

| | Border clash | Warzone | Apocalypse |
|---|---|---|---|
| rounds a battle begun with Gretchin scavenging | 0.8 to 1.1 | 1.2 to 1.4 | 1.0 to 1.3 |
| finds a battle | 0.3 to 0.4 | 0.5 to 0.6 | 0.5 |
| points a battle | 1.0 to 1.2 | 1.5 to 1.8 | 1.5 to 1.6 |
| Deff Dread charges with the pistons, a battle | . | . | 1.2 |
| what the pistons dealt, a battle | . | . | 34 |

A Warboss of the report ends a Border clash with 1 point of 7 left and an Apocalypse with 6 of 36, so the points are spent when they come. Half a find a battle is little: the Gretchin die early, and the battle AI does not keep them alive for it.

How the numbers were chosen. Rows of `tools/dev/pairings.gd`, Border clash / Warzone / Apocalypse:

| variant | Warboss | Weirdboy | Captain | Hospitaller |
|---|---|---|---|---|
| main (decision 0078) | 49 / 52 / 41 | 49 / 55 / 49 | 56 / 53 / 41 | 46 / 36 / 54 |
| pistons 10 to 20, finds of 2 points, no nudge for the AI | 50 / 53 / 44 | 46 / 54 / 55 | 57 / 51 / 36 | 46 / 36 / 53 |
| pistons 6 to 12, finds of 3 points, a nudge of 0.25 | 48 / 54 / 45 | 48 / 57 / 54 | 58 / 54 / 36 | 44 / 32 / 53 |
| pistons 6 to 12, finds of 3 points, a nudge of 0.1 (built) | 48 / 53 / 43 | 46 / 56 / 54 | 57 / 50 / 36 | 46 / 36 / 53 |

The Captain's row at Apocalypse alone, by what the Orks have:

| the Orks have | Captain at Apocalypse |
|---|---|
| neither rule | 41 |
| the Gretchin's finds, no pistons | 39 |
| pistons 3 to 6, with the finds | 39 |
| pistons 4 to 8, with the finds | 36 |
| pistons 6 to 12, with the finds or without (built) | 36 |
| pistons 10 to 20, with the finds | 36 |

- **The pistons cost the Captain his gain of decision 0078 at Apocalypse** (41 back to 36), at 4 to 8 as much as at 10 to 20. All of it is one pairing: against the Warboss he wins 17 of 20 without the pistons and 12 with them, with a margin of 6 to 8 points either way. That pairing is close enough to turn on a few dozen damage; the size of the number does not steer it. So the number is the one the datasheet's shares give, not the one that moved a row least.
- **A stronger nudge for the Gretchin cost the Hospitaller four points at Warzone** (36 to 32), again one pairing: against the Weirdboy 19 of 20 became 14. At 0.1 the Gretchin still stand by the ground more often than without it (1.2 to 1.4 rounds a battle at Warzone against 0.8 to 1.1) and her row is where it was.
- Finds of 2 or of 3 points give the same rows.

The Stormboyz and the Killa Kans, in armies without heroes (40 fights each, sides swapped every fight; such fights go nearly the same way every time, so most are won or lost outright):

| Ork army | against | with the rule | without it |
|---|---|---|---|
| 24 Boyz, 40 Stormboyz, 50 Gretchin | 50 Battle Sisters, 12 Seraphim | 25 of 40 (margin +5) | 15 of 40 (margin -12) |
| the same | 16 Tactical Marines, 30 Scouts | 0 of 40 (-46) | 0 of 40 (-46) |
| the same | 16 Chaos Space Marines, 40 Cultists | 40 of 40 (+21) | 40 of 40 (+21) |
| 30 Boyz, 6 Killa Kans, 50 Gretchin | 22 Chaos Space Marines, 60 Cultists | 26 of 40 (-1) | 22 of 40 (-4) |
| the same | 70 Battle Sisters, 16 Seraphim | 36 of 40 (+9) | 35 of 40 (+8) |
| the same | 22 Tactical Marines, 40 Scouts | 0 of 40 (-38) | 1 of 40 (-40) |

Full Throttle matters where the Stormboyz live to strike a second time, and then it can turn a fight; where they die on the first charge it changes nothing. The Killa Kans' die is worth 1 to 3 points of margin.

What moved, and why (whole tables of `tools/dev/pairings.gd`, main after decision 0078 against the build as it is; a row is a class's own 20 fights against each other class):

- No pairing without an Ork in it moved at any stage: every number below is a fight against the Warboss or the Weirdboy, or one of their own.
- Captain, Apocalypse 41 to 36: against the Warboss 17 to 12 of 20 and against the Weirdboy 11 to 9 (the Deff Dread stands in the Orks' army only at this stage; see the table above).
- Captain, Warzone 53 to 50: against the Warboss 19 to 15 (margin -1 to -2: he won those narrowly). No Deff Dread stands there, so this is the Gretchin: the points they bring the Warboss and where they now fire from.
- Weirdboy, Apocalypse 49 to 54: against the Hospitaller 7 to 9, the Warboss 6 to 8, the Chaos Lord 11 to 13, the Captain 13 to 14. Border clash 49 to 46: against the Chaos Lord 13 to 10 and the Sorcerer 9 to 7 (Gretchin that stand by the ground are nearer the enemy's blades).
- Warboss: Border clash 49 to 48 (Hospitaller 17 to 14, Librarian 18 to 16, Captain 8 to 10), Warzone 52 to 53 (Chaos Lord 13 to 16, Canoness 10 to 8), Apocalypse 41 to 43 (Captain 3 to 5, Canoness 1 to 2, Sorcerer 13 to 14, Hospitaller 12 to 11).
- Canoness, Warzone 64 to 62: against the Warboss 11 to 6 (margin -2 to -6), against the Weirdboy 6 to 8.
- Hospitaller, Warzone 36 as before: against the Warboss 8 to 6, against the Weirdboy 18 to 19. Librarian, Apocalypse 56 to 57: against the Warboss 8 to 10.
- Chaos: Sorcerer, Border clash 54 to 56 (Weirdboy 4 to 6); Chaos Lord, Warzone 42 to 41 (Warboss 10 to 8, Weirdboy 5 to 6).

## Tests

`tests/tactical_tests.gd` `test_full_throttle` (each stack's run, a leap of one hex forecast, struck and told as a charge, a hop beside the enemy a charge again, a blow from where they stand none), `test_piston_brutality` (the span for two machines, the forecast and the blow with it, the same against armour that turns most of the blow, no ramming without a charge), `test_shooty_power_trip` (the forecast's span, each of the three faces forced in turn, 3,000 dice against the data's faces, no die for the fire they answer with) and `test_thievin_scavengers` (who scavenges and who does not, the points and the event, a pool never overfilled, a round's beginning, 2,000 rounds against the data's chance, a side with no hero). `tests/ui_runts.gd`, run by `ui_tactical.gd` (alone: `-- only=runts`): the plates for the hop, the pistons and the die, the blows as forecast, the Gretchin's card, the Warboss's pool after the round begins. `tests/showcase_tests.gd` `_runts`, and `tests/ui_explain.gd` for the codex page.

## Still wrong

- Every class wins 32 to 62% of played battles (33 to 64 before). The lowest are the Librarian at Warzone (32) and the Captain at Apocalypse (36, where decision 0078 had lifted him to 41): the Space Marines are the lowest faction at Warzone (41) and, with the Orks' gain, at Apocalypse again (47).
- The Gretchin find something in about half the report's battles. A person who keeps them alive beside the ground gets more of it than the battle AI does, which neither guards them nor walks them there when they have no shot.
- The battle AI does not hop the Stormboyz on purpose: it takes the hop when its forecast is the best blow on offer, and weighs nothing else for it.
- The Deff Dread and the Killa Kans still do not carry the Waaagh! (decision 0070).
- These troops still carry only rules they share with others: Battle Sisters, Novitiates, Retributors, Celestian Sacresants; Dreadnought; Cultists, Raptors, Helbrute, Defiler.
