# 0078: The Space Marines' line: Combat Squads, rapid fire, Target Elimination and the Assault Ramp

Date: 2026-12-21. Played battles only: the quick battle has no distances, no marked enemy and no walk, and nothing in it changes.

## Why

Decision 0077 gave three troops a rule of their own and left sixteen with only rules they share. The Space Marines were the lowest faction in played battles after it (44 / 44 / 45% at Border clash / Warzone / Apocalypse), and their Tactical Marines, who stand in every one of their armies, carried nothing but Close quarters and the Oath of Moment. This piece takes the Space Marines' troops of that list: the Tactical Marines, the Intercessors and the Land Raider. The Dreadnought's own rule was measured in decision 0077 and dropped.

## What changes

Each rule is a trait in `data/tactics.json`.

- **Tactical Marines: Combat Squads** (`combat_squads`). They fight as two squads: in a round they answer two attacks, not one, with a blow hand to hand or with fire (`"answers"`; the unit's `"counters"`, which `Powers.used_strike_back` has counted since the powers Wrath of the Righteous and Foreboding). The card says "Struck back once" while an answer is left.
- **Tactical Marines: Rapid fire** (`rapid_fire`). A boltgun's shot at an enemy within 2 hexes deals 50% more (`"within"`, `"pct"`; `TacticalBattle.rapid_pct`, inside `shot_mult`, so the fire they answer with from that near gains it too). The forecast and the hit carry `"rapid"`: the screen names it on its own line and does not call the shot a charge.
- **Intercessors: Target Elimination** (`target_elimination`). A shot of their own turn at the enemy they fired at with their last shot deals 30% more (`"pct"`; the unit's `"focus"`, that enemy's uid; `TacticalBattle.focus_pct`; the forecast's and the hit's `"focus"`). A shot at another enemy marks that one instead. The fire they answer with gains nothing and marks nobody.
- **Land Raider: Assault Ramp** (`assault_ramp`). Space Marines on foot, and their hero, who begin their turn next to a living Land Raider of their side walk 2 hexes farther that turn (`"move"`; `TacticalBattle.ramp_move`, added in `reach`). Vehicles and monsters gain nothing, nor does the Land Raider itself, nor troops of another faction who march in the same army (recruited in a taken stronghold).

**The battle AI** reads all four from what it already asks: `will_retaliate` knows the second answer, the forecasts carry rapid fire and the marked enemy, and `reach` the longer walk. Nothing new is weighed: it does not walk the Tactical Marines closer for rapid fire (they cannot walk and fire in one turn), and it does not keep troops beside a Land Raider.

**The screen.** The plate says "Rapid fire: +50% within 2 hexes" and "Target Elimination: +30% at the enemy they fired at last"; "Rapid fire!" and "Target Elimination!" rise over the stack that fired. The Intercessors' card says "Marked: Nobz". A card beside a Land Raider shows its speed as "4+2", and the lit hexes reach that far. The cards name all four traits.

**Words.** The codex page "Specialists of the line" has the four rules with the data's numbers; showcase "The Space Marines' line" (build 2026-12-21: a Captain with Tactical Marines, Intercessors, Terminators and a Land Raider against a Warboss).

## Sources

The tabletop's 10th edition, on Wahapedia, read 2026-12-20 through a tool that sums up a page and marks what it quotes (https://wahapedia.ru/wh40k10ed/factions/space-marines/Tactical-Squad, .../Intercessor-Squad, .../Land-Raider). The lines in quotation marks are the ones the tool gave as quoted.

- Tactical Squad, Combat Squads: "At the start of the Declare Battle Formations step, before any units have been set up," "this unit can be split into two units, each containing five models."
- Tactical Squad, weapons: the tool listed RAPID FIRE among the keywords of the squad's weapons and gave no rules text for it.
- Intercessor Squad, Target Elimination: "Each time this unit is selected to shoot, it can use this ability." "If it does, until the end of the phase, add 2 to the Attacks characteristic of bolt rifles equipped by models in this unit" "and you can only select one enemy unit as the target of all of this unit's attacks."
- Intercessor Squad, Objective Secured: "If you control an objective marker at the end of your Command phase and this unit is within range of that objective marker," the marker stays under the player's control until the opponent controls it (the second half is the tool's summary). Not built: ground stays with whoever took it for every unit since decision 0062, and the Boyz have the game's reading of the same rule (decision 0077).
- Land Raider, Assault Ramp: "Each time a unit disembarks from this model after it has made a Normal move," "that unit is still eligible to declare a charge this turn." Transport capacity: "This model has a transport capacity of 12 ADEPTUS ASTARTES INFANTRY models."

What the game takes from them and what it does not:

- **Combat Squads is the game's own reading.** A stack is one place of an army from the map to the battle's result, so it does not split in two on the field. What two squads would do that one cannot is kept in the smallest form: two answers a round.
- **Rapid fire.** That a rapid-fire weapon fires more shots at half its range is the tabletop's core rule as I know it; the page read here gave only the keyword, not its text, so the rule's wording is not quoted. The Tactical Marines' boltguns reach 5 hexes, half of that is 2. The tabletop doubles the shots; the game adds 50%.
- **Target Elimination.** On the tabletop it is more shots at the price of firing at one enemy only. A stack in the game always fires at one enemy, so the price would be nothing and the rule a plain bonus. The game's reading keeps the idea of one target: the bonus is for staying on it.
- **The Assault Ramp.** The game has no transports. Troops that begin their turn beside the Land Raider walk farther, as if they had ridden; the number is invented.

## What was measured

Played win % of each class at Border clash / Warzone / Apocalypse, 20 fights a pairing (`docs/tactical-report.md`), with the margin in brackets:

| class | before | after |
|---|---|---|
| Canoness | 59 (-8) / 64 (-6) / 51 (-8) | 59 (-8) / 64 (-6) / 52 (-7) |
| Hospitaller | 46 (+10) / 35 (-1) / 56 (+15) | 46 (+9) / 36 (-1) / 54 (+15) |
| Captain | 56 (+6) / 52 (-6) / 36 (-8) | 56 (+7) / 53 (-5) / 41 (-5) |
| Librarian | 32 (-6) / 36 (+0) / 54 (+9) | 36 (-4) / 33 (-3) / 56 (+10) |
| Warboss | 49 (-6) / 53 (-4) / 45 (-1) | 49 (-6) / 52 (-4) / 41 (-2) |
| Weirdboy | 50 (+1) / 55 (+10) / 51 (+7) | 49 (+1) / 55 (+10) / 49 (+7) |
| Chaos Lord | 49 (-5) / 41 (-7) / 55 (-10) | 49 (-5) / 42 (-7) / 55 (-10) |
| Sorcerer | 54 (+9) / 50 (+7) / 54 (-1) | 54 (+9) / 52 (+9) / 54 (-2) |

By faction:

| faction | before | after |
|---|---|---|
| Adepta Sororitas | 53 (+1) / 50 (-4) / 54 (+4) | 53 (+1) / 50 (-4) / 53 (+4) |
| Space Marines | 44 (+0) / 44 (-3) / 45 (+1) | 46 (+2) / 43 (-4) / 49 (+3) |
| Orks | 50 (-3) / 54 (+3) / 48 (+3) | 49 (-3) / 54 (+3) / 45 (+3) |
| Chaos Space Marines | 52 (+2) / 46 (+0) / 55 (-6) | 52 (+2) / 47 (+1) / 55 (-6) |

Pairings won or lost outright, of 56 at each stage: 0 / 2 / 0 before, 0 / 2 / 0 after.

The quick battle's column of the report did not move, as it should not. The Intercessors and the Land Raider are in none of the report's typical armies, so only the Tactical Marines' two rules move these numbers.

How the numbers were chosen. Rows of `tools/dev/pairings.gd` for the two Space Marine classes, Border clash / Warzone / Apocalypse:

| variant | Captain | Librarian |
|---|---|---|
| main (decision 0077) | 56 / 52 / 36 | 32 / 36 / 54 |
| Combat Squads alone | 55 / 51 / 36 | 33 / 36 / 56 |
| rapid fire 50% within 2 hexes, alone | 56 / 54 / 39 | 36 / 33 / 54 |
| both (built) | 56 / 53 / 41 | 36 / 33 / 56 |
| both, rapid fire within 3 hexes | 58 / 50 / 38 | 46 / 34 / 58 |

- The second answer alone moves no class by more than 2 points: in the battle AI's hands a stack of Tactical Marines is seldom struck twice in a round. It is a rule a player feels when two mobs set on one stack, and it costs the balance nothing.
- Rapid fire within 3 hexes lifted the Librarian at Border clash by 14 points, most of it against the Captain (6 of 20 to 15): at 3 hexes the two lines of Tactical Marines trade it from the first volley, and the side that fires first wins. Within 2 hexes it is the fire that meets an enemy who has come close.

What moved, and why (whole tables of `tools/dev/pairings.gd`, main after decision 0077 against the build as it is; a row is a class's own 20 fights against each other class):

- **The Captain at Apocalypse** rises from 36 to 41: Hospitaller 9 of 20 to 12, Sorcerer 2 to 5, and a fight each against the Warboss, the Weirdboy and the Chaos Lord. His 4 of 20 against the Canoness and 2 against the Chaos Lord remain (decision 0075). At Border clash and Warzone his row is where it was (56, and 52 to 53), with fights moving inside it: at Border clash he gains three against the Chaos Lord and loses three to the Librarian.
- **The Librarian** rises at Border clash from 32 to 36 (Hospitaller 7 to 9, Captain 6 to 8, Chaos Lord 12 to 14) and falls at Warzone from 36 to 33, all of it against the Sorcerer (13 of 20 to 9), whose army has no new rule. Why was not traced: rapid fire changes which enemy the Tactical Marines' forecasts favour, and those fights were close (margin +14 before, -9 after). At Apocalypse 54 to 56.
- **The Warboss at Apocalypse** falls from 45 to 41: Captain 5 of 20 to 3, Librarian 14 to 10. His mobs are the enemy that comes within 2 hexes of a line of boltguns. At Border clash and Warzone his row is unchanged (49, 53 to 52).
- No other class moves by more than 2 points at any stage.

## Tests

`tests/tactical_tests.gd` `test_combat_squads` (three Ork stacks strike one stack of Tactical Marines in one round: two are answered, the third is not, and the forecast says so each time; a new round gives both answers back), `test_rapid_fire` (the boltgun's share at every distance, the forecast and the shot at 2 and at 3 hexes, the hit told as rapid fire and neither a charge nor a weak shot, the answering fire), `test_target_elimination` (the first shot plain, the second at the same enemy forecast and dealt with the bonus, another enemy a new mark, a blow hand to hand and answering fire without it) and `test_assault_ramp` (who gains it and who does not, the reach, the walk, a wrecked Land Raider, an enemy beside it, Battle Sisters in the same army). `test_weapons_reach` now reads the line's reach from the Battle Sisters' bolters. `tests/ui_squads.gd`, run by `ui_tactical.gd` (alone: `-- only=squads`): the plate and the cards for each rule, the shots as forecast, the longer walk taken with one click. `tests/showcase_tests.gd` `_squads`, and `tests/ui_explain.gd` for the codex page.

## Still wrong

- Every class wins 33 to 64% of played battles (32 to 64 before). The Librarian is the lowest, 36 at Border clash and 33 at Warzone, where the Space Marines are still the lowest faction (43); at Apocalypse the Orks are now (45), with the Warboss back at 41.
- Rapid fire is the boltgun's only: the Battle Sisters' and the Chaos Space Marines' bolters fire as before. They are the same weapon in the lore.
- The battle AI does not use the Assault Ramp on purpose, and does not hold the Intercessors on one target beyond what the forecast is worth to it.
- These troops still carry only rules they share with others: Battle Sisters, Novitiates, Retributors, Celestian Sacresants; Dreadnought; Gretchin, Stormboyz, Deff Dread, Killa Kans; Cultists, Raptors, Helbrute, Defiler.
