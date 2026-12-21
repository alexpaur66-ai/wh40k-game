# 0081: The last troops without a rule of their own: Dreadnought, Cultists, Raptors, Helbrute and Defiler

Date: 2026-12-21. Played battles only: the quick battle has no ground and no places, and nothing in it changes.

## Why

Decision 0080 left five troops with only rules they share with others: the Space Marines' Dreadnought and four of Chaos (Cultists, Raptors, Helbrute, Defiler). With this piece every troop of the four factions has a rule from its own datasheet on the battlefield.

## What changes

Each rule is a trait in `data/tactics.json`.

- **Dreadnought: Wisdom of the Ancients** (`wisdom_of_the_ancients`). Space Marines on foot and their hero within 2 hexes of a living Dreadnought deal 10% more damage (`"reach"`, `"pct"`; `TacticalBattle.wisdom_at`, the unit's `"wisdom_pct"`, set again by `_refresh_auras` whenever anyone moves or falls and counted by `AutoResolver.special_pct`). Vehicles and monsters gain nothing, nor troops of another faction who march with it, nor the Dreadnought itself. A forecast says `"wisdom"`, and `"wisdom_lost"` when the blow would be struck from beyond its reach; the hit says `"wisdom"`.
- **Cultists: For the Dark Gods** (`for_the_dark_gods`). When a round begins with them on an objective their side holds or next to it (`"reach"`, 1 hex), that ground is sworn to the Dark Gods (`TacticalBattle.ground_sworn`, `sworn_ground`, `zealots_at`, `_swear_ground`, after `_contest_ground` and before the ground is counted; the event `sworn`). Sworn ground stays sworn after the Cultists have left it or fallen. An enemy that ends its move on it takes nothing at once (the event `defended` marked `"sworn"`); it takes it when a round begins with it still standing there, and the oath ends with that (`can_take`, `takes_later`).
- **Raptors: Terrifying Assault** (`terrifying_assault`). An enemy they strike hand to hand strikes back 30% weaker (`"pct"`; `TacticalBattle.terror_mult`; the forecast's `"terror"`, the hit's and the answer's `"terror"`). Their own answers, and their enemies' blows on their own turns, are ordinary.
- **Helbrute: Dark Ascension** (`dark_ascension`). A dark pact made within 2 hexes of a living Helbrute, the Helbrute's own too, adds 15% more damage on top of what the pact gives (`"reach"`, `"pct"`; `TacticalBattle.ascension_pct`, counted inside `pact_pct(u, cell)`, which now takes the hex the blow is struck from; the forecast's and the hit's `"ascension"`). The Chaos Lord and the Sorcerer gain it as their troops do.
- **Defiler: Scuttling Walker and Daemonforge** (`scuttling_walker`, `daemonforge`). It moves over troops and wreckage as jump troops leap over them (`TacticalBattle.has_trait(u, "jump")` is true for it, so `reach`, `path_to`, the battle AI's `flood` and the screen need nothing more; its `move` event says `"scuttle"` and the screen plays it low, without jets). Its dark pacts add 30% damage where others' add 15% (`"pct"`).

**The battle AI** reads the wisdom, the terror, the ascension and the Defiler's pact from the forecasts it already asks for, and the Defiler's walk from `reach`. One thing is new: ground sworn to the Dark Gods is worth half of taking it at once to a stack that would stand on it (`BattleAI._ground_worth`, `SWORN_LATER`), where ground the Battle Sisters defend is worth nothing. It does not walk troops to the Dreadnought or the Helbrute on purpose, nor its Cultists to the ground.

**The screen.** The plate says "Wisdom of the Ancients: +10% beside the Dreadnought" (or "Beyond the Dreadnought's reach: no Wisdom of the Ancients"), "Terrifying Assault: its blow back is 30% weaker" under the blow back, and "Dark Ascension: 15% of that beside the Helbrute" under the pact's line. Cards say "Wisdom +10%", "Ascension +15%" and, for Cultists by ground their side holds, "For the Dark Gods". When the ground is sworn "For the Dark Gods!" rises over the Cultists and "Ground sworn" over the hex, which is ringed in violet from then on; the plan over it says "This ground is sworn to the Dark Gods: it is yours when a round begins with them on it", and "Sworn to the Dark Gods" rises when an enemy steps onto it. "Terrifying Assault!" and "Dark Ascension!" rise over the stacks. The cards name all the traits.

**Words.** The codex page "Specialists of the line" has the rules with the data's numbers; showcase "Ancients, zealots and daemon engines" (build 2026-12-21: a Chaos Lord with Cultists, Raptors, Chaos Space Marines, Helbrutes and Defilers against a Captain, or a Captain beside his Dreadnoughts against a Chaos Lord).

## Sources

The tabletop's 10th edition, on Wahapedia, through a tool that sums up a page and marks what it quotes (https://wahapedia.ru/wh40k10ed/factions/space-marines/Dreadnought, .../chaos-space-marines/Cultist-Mob, .../Raptors, .../Helbrute, .../Defiler; read 2026-12-21). The lines in quotation marks are the ones the tool gave as quoted; the rest is its summary.

- Dreadnought, Wisdom of the Ancients (Aura): "While a friendly ADEPTUS ASTARTES INFANTRY unit is within 6" of this model," "each time a model in that unit makes an attack, re-roll a Hit roll of 1."
- Cultist Mob, For the Dark Gods: "At the end of your Command phase, if this unit is within range of an objective marker you control," that marker stays under the player's control even with no models within range of it, until the opponent controls it at the start or end of any turn.
- Raptors, Fearsome (Aura): "While an enemy unit is within 6" of this unit, each time that enemy unit takes a Battle-shock or Leadership test," "subtract 1 from the result." Terrifying Assault: "At the start of the Fight phase, each enemy unit within Engagement Range of one or more units with this ability" "must take a Battle-shock test."
- Helbrute, Dark Ascension (Aura): "While a friendly HERETIC ASTARTES unit is within 6" of this model, each time that unit makes a Dark Pact," "until the end of the phase, weapons equipped by models in that unit gain both abilities conferred by that pact" "(instead of only one)." Devoted to Destruction: "If this model is equipped with two melee weapons in addition to its close combat weapon," "add 2 to the Attacks characteristic of those two weapons."
- Defiler, Scuttling Walker: "Each time this unit makes a Normal, Advance or Fall Back move, it can move through models (excluding TITANIC models)" "and terrain features." Daemonforge: "Each time this unit makes a Dark Pact, until the end of the phase, each time this model makes an attack," "re-roll a Wound roll of 1." "In addition, once per battle, when this unit makes a Dark Pact, before making the resulting Leadership test," "you can declare it will overcharge its daemonforge." "If the resulting Leadership test is failed, this model suffers 3 mortal wounds instead of D3 mortal wounds." "Until the end of the phase, each time this model makes an attack, you can re-roll the Wound roll."

What the game takes from them and what it does not:

- **Wisdom of the Ancients.** A re-roll of ones is a little more damage; 10% and 2 hexes for the 6" are the game's, the same that decision 0077 tried. That decision built this aura to lift the Captain at Apocalypse, saw that it did not, and left it out. It is in now for another reason, the one this piece has: it is the Dreadnought's only rule of its own, and without it the Dreadnought would be the one troop left with none. What it does to the numbers is below.
- **For the Dark Gods.** The datasheet's words are the Battle Sisters' Defenders of the Faith word for word, and decision 0080 gave those to the Sisters as ground that cannot be taken while they stand beside it. Ground has stayed with whoever took it since decision 0062, so the first half of the rule is every troop's here; the game takes the second half for the Cultists: the enemy has it only when it "controls it at the start or end of any turn", so sworn ground falls when a round begins with the enemy on it, a round later than other ground, and stays sworn after the Cultists are dead.
- **Terrifying Assault.** The game has no Battle-shock and no Leadership. A shaken unit on the tabletop does not fight worse; it holds no objective and takes no orders. The game's own reading: the enemy the Raptors fall upon answers weaker. The number is the game's. Fearsome is not built.
- **Dark Ascension.** A pact on the tabletop gives one of two abilities, near a Helbrute both. Here a pact is a percent of damage, so near a Helbrute it is worth as much again: 15% on 15%. Devoted to Destruction is in the Helbrute's numbers already and is not built.
- **Scuttling Walker and Daemonforge.** The walk through models and terrain is the game's jump troops' move, on its legs. The Daemonforge's re-roll with every pact is a pact worth more (30% for 15%); its overcharge once a battle is not built.

## What was measured

Played win % of each class at Border clash / Warzone / Apocalypse, 20 fights a pairing (`docs/tactical-report.md`), with the margin in brackets:

| class | before | after |
|---|---|---|
| Canoness | 59 (-9) / 64 (-6) / 50 (-8) | 59 (-9) / 64 (-6) / 51 (-8) |
| Hospitaller | 46 (+10) / 40 (+3) / 52 (+13) | 46 (+9) / 40 (+3) / 54 (+14) |
| Captain | 57 (+7) / 50 (-6) / 33 (-7) | 58 (+7) / 50 (-6) / 37 (-6) |
| Librarian | 36 (-4) / 33 (-3) / 56 (+9) | 36 (-4) / 33 (-3) / 55 (+8) |
| Warboss | 48 (-7) / 51 (-4) / 43 (+0) | 47 (-7) / 51 (-4) / 41 (-1) |
| Weirdboy | 46 (+0) / 56 (+10) / 54 (+9) | 46 (+0) / 56 (+10) / 52 (+9) |
| Chaos Lord | 50 (-5) / 41 (-8) / 54 (-9) | 51 (-5) / 41 (-8) / 55 (-10) |
| Sorcerer | 56 (+9) / 51 (+9) / 56 (-1) | 55 (+9) / 51 (+8) / 57 (-1) |

By faction:

| faction | before | after |
|---|---|---|
| Adepta Sororitas | 53 (+1) / 52 (-2) / 51 (+3) | 53 (+0) / 52 (-2) / 53 (+3) |
| Space Marines | 47 (+2) / 42 (-5) / 45 (+1) | 47 (+2) / 42 (-5) / 46 (+1) |
| Orks | 47 (-4) / 54 (+3) / 49 (+5) | 47 (-4) / 54 (+3) / 47 (+4) |
| Chaos Space Marines | 53 (+2) / 46 (+1) / 55 (-5) | 53 (+2) / 46 (+0) / 56 (-6) |

Pairings won or lost outright, of 56 at each stage: 0 / 2 / 0 before, 2 / 2 / 1 after.

The quick battle's column of the report did not move, as it should not. Of the five troops the report's typical armies field the Cultists at every stage and the Dreadnought and the Helbrute at Apocalypse; the Raptors and the Defiler are in none of them, so their rules move none of these numbers.

What moved, and why (whole tables of `tools/dev/pairings.gd`, the build as it is against the same build with the three traits dropped; a row is a class's own 20 fights against each other class):

- **Border clash and Warzone.** Only the Cultists' rule is on these fields: no typical army has a Dreadnought or a Helbrute yet. At Border clash eight pairings with a Chaos hero in them move, each by one fight of 20 or by a point of margin (the Chaos Lord against the Canoness 8 to 9 and against the Warboss 19 to 20; against the Chaos Lord the Captain 19 to 20, the Librarian 14 to 13, the Warboss 3 to 2; the Sorcerer against the Hospitaller 10 to 9), and no class moves by more than a point. At Warzone no pairing changes its count.
- **Apocalypse, the Captain 33 to 37.** With a Dreadnought in his army he wins more of the fights that were close: against the Canoness 3 to 6 (margin +0 before and after), the Hospitaller 9 to 10, the Librarian 6 to 7, the Chaos Lord 2 to 3, the Sorcerer 5 to 6; against the Warboss 12 to 11. The Captain's row with the Dreadnought's rule alone is 36 (the first four of those pairings), and with the two rules of Chaos alone 35 (against the Chaos Lord 2 to 3, the Sorcerer 5 to 7): the Chaos line plays those fights differently, and he wins a fight or two more of them. Decision 0077 measured the same aura on another base at 33 to 34.
- **Apocalypse, the Librarian 56 to 55.** Against the Canoness 17 to 18 and the Warboss 10 to 12; against the Captain 16 to 14 (both sides have the Dreadnought) and the Weirdboy 10 to 8.
- **Apocalypse, Chaos.** The Chaos Lord 54 to 55: against the Canoness 18 to 20, the Weirdboy 7 to 9, the Warboss 8 to 9; against the Hospitaller 10 to 8 and the Captain 18 to 17. The Sorcerer 56 to 57: against the Canoness 5 to 7 and the Hospitaller 5 to 6; against the Weirdboy 8 to 7.
- **Apocalypse, the others.** They move as the columns across from the rows above: the Warboss 43 to 41 (against the Sorcerer 14 to 11), the Weirdboy 54 to 52 (against the Sorcerer 13 to 11, the Chaos Lord 13 to 12), the Canoness 50 to 51, the Hospitaller 52 to 54 (against the Librarian 4 to 6).

The Raptors and the Defiler, in armies without heroes played by two battle AIs on the open field, 40 battles with the sides swapped every other one (a scratch script, not kept; wins of 40, and in brackets the share of its health the winner had left, counted against the first army when it lost):

| 100 Raptors against | with Terrifying Assault | without |
|---|---|---|
| 55 Boyz | 0 (-35) | 0 (-51) |
| 14 Nobz | 0 (-50) | 0 (-59) |
| 32 Assault Intercessors | 0 (-60) | 0 (-73) |
| 106 Battle Sisters | 32 (+21) | 13 (+1) |

Each of those armies costs about 8,500 requisition. One stack of Raptors alone loses to blades of its price with the rule or without, by less with it; against a line of guns, which answers their blow hand to hand at 75% already, the weaker answer turns the fight.

| 3 Defilers and 60 Cultists against | both rules | no Daemonforge | no Scuttling Walker |
|---|---|---|---|
| 26 Tactical Marines | 39 (+18) | 31 (+11) | 37 (+15) |
| 60 Boyz | 37 (+35) | 36 (+32) | 37 (+37) |

The pact worth 30% is most of what the Defiler gains in these duels; the walk moves them little either way.

## Tests

`tests/tactical_tests.gd` `test_wisdom_of_the_ancients` (Tactical Marines 2 hexes from it have it and one hex farther not; not a Land Raider, Sisters in the same army, the Dreadnought or a Captain far off; the forecast from within and from beyond; the shot as forecast; gone when it walks off or is destroyed), `test_for_the_dark_gods` (nothing is sworn before a round begins; the round begins with the Cultists next to the ground and it is sworn, with the event; the battle AI weighs it at half; it stays sworn when they have fallen; the Boyz who step onto it take nothing and are told; the next round gives it to them and ends the oath; free ground and the enemy's are not sworn), `test_terrifying_assault` (the forecast with the trait and without; the blow back as forecast; the Nobz' own blow at them is ordinary), `test_dark_ascension` (2 hexes and one more; the Helbrute's own pact; the Chaos Lord beside it; the forecast and the hit; a pact after walking out of reach; gone with the Helbrute) and `test_the_defiler` (it ends its move beyond a wall of wreckage and its own Cultists where a Helbrute is shut in; the move event; its pact's worth, alone and beside a Helbrute). `tests/ui_walkers.gd`, run by `ui_tactical.gd` (alone: `-- only=walkers`): the Tactical Marines' card beside their Dreadnought, the Raptors' plate and blow, the Chaos Space Marines' card and pact beside the Helbrute, the Defiler's card and its walk over its Lord, the ground sworn when the next round begins, the plan over it and the Scouts' step onto it. `tests/showcase_tests.gd` `_walkers`, and `tests/ui_explain.gd` for the codex page.

## Still wrong

- The lowest rows are the Librarian at Warzone (33) and at Border clash (36), and the Captain at Apocalypse (37, from 33); the Hospitaller at Warzone stands at 40 and the Chaos Lord there at 41. This piece gave troops their rules and was not a balance pass (decision 0075 says what was tried for the Captain and why it was left).
- The battle AI does not keep Space Marines beside their Dreadnought or Chaos troops beside their Helbrute, and does not walk its Cultists to ground its side holds: a person gets more of all three rules than it does.
- A Defiler's walk is drawn as a low leap, with the walker's own figure and no legs moving over anyone.
- Not built from these datasheets: the Raptors' Fearsome, the Helbrute's Devoted to Destruction, the Daemonforge's overcharge.
- Ideas noted earlier and still not done: rapid fire for the Battle Sisters' and the Chaos Space Marines' bolters; the Waaagh! for the Deff Dread and the Killa Kans.
