# 0080: Sisters of the line: Defenders of the Faith, Impetuous Fervour, Storm of Retribution and Sworn Protectors

Date: 2026-12-21. Played battles only: the quick battle has no ground and no record of who destroyed whom, and nothing in it changes.

## Why

Decision 0079 left nine troops with only rules they share with others. Four of them are the Sororitas' own: the Battle Sisters, who stand in every one of their armies, the Novitiates, the Retributors and the Celestian Sacresants. On the field each was a stack with the faction's Miracle dice and the martyr's last blow and nothing that told one from another. This piece gives each of the four the rule of its datasheet.

## What changes

Each rule is a trait in `data/tactics.json`.

- **Battle Sisters: Defenders of the Faith** (`defenders_of_the_faith`). Ground worth holding that their side holds stays theirs while a living stack of them stands next to it (`"reach"`, 1 hex; `TacticalBattle.defenders_at`, `defending_ground`, `can_take`). An enemy that ends its move on it takes nothing and is told so (the event `defended`); it takes the ground when a round begins with it still standing there and nobody defending any longer (`_contest_ground`, before the ground is counted). Free ground, and ground the enemy holds, they defend no more than anyone.
- **Novitiates: Impetuous Fervour and Infiltrators** (`impetuous_fervour`, `infiltrate`). Every attack of theirs deals 10% more damage, and 30% more instead to an enemy that stands on an objective or next to one, the blows they answer with too (`"pct"`, `"near_pct"`; `TacticalBattle.fervour_pct`, `fervour_mult`; the forecast's `"fervour"` and `"fervour_near"`, the hit's `"fervour"`, true at the ground). They are Infiltrators as the Scouts are (decision 0068): in the open and before a lair they begin 2 columns before their front rank.
- **Retributors: Storm of Retribution** (`storm_of_retribution`). They deal 30% more damage to an enemy that has destroyed a stack of Sisters or their hero in this battle (`"pct"`; the unit's `"storm_pct"`, counted by `AutoResolver.special_pct` like the Oath of Moment; `TacticalBattle.storm_pct`, `marked_for_retribution`). Whoever destroys a stack with a shot, a blow, an answer or a power carries that stack's faction on its `"felled"` list from then on (`_note_kill`); a wreck that blows apart, a burn and a toll destroy for nobody. Only the destroyers of their own faction's troops are marked: Sisters do not avenge other troops who march with them. The forecast and the hit say `"storm"`.
- **Celestian Sacresants: Sworn Protectors** (`sworn_protectors`). While their Canoness or their Hospitaller lives, wherever she stands, they take 20% less of any damage (`"ward_pct"`, `"leaders"`). It is the Nobz' kind of ward (decision 0077) and runs through the same code, which now reads a list of such traits (`TacticalBattle.LEAD_WARDS`, `lead_trait`, `lead_ward`; the unit's `"lead_ward_pct"`).

**The battle AI** reads the fervour, the storm and the ward from the forecasts it already asks for. One thing is new: ground the enemy's Battle Sisters stand beside is worth nothing to it (`BattleAI._ground_worth`), so it does not walk troops onto ground it cannot take. It does not stand its own Battle Sisters beside the ground on purpose.

**The screen.** Over ground that cannot be taken the plate says "Defenders of the Faith: The Battle Sisters stand beside this ground: it stays theirs while they do"; when an enemy steps onto it "Defenders of the Faith!" rises over the Sisters and "Ground defended" over the hex; their card says "Defends the ground". The plate says "Impetuous Fervour: +30% at the objective" (or "+10%") and "Storm of Retribution: +30% at those who destroyed Sisters"; "Impetuous Fervour!" and "Storm of Retribution!" rise over the stacks; a destroyer's card says "Marked for retribution" while Retributors live. The Sacresants' card says "Warded 20%" and its tooltip names the rule and the hero. The cards name all the traits.

**Words.** The codex page "Specialists of the line" has the four rules with the data's numbers; showcase "Sisters of the line" (build 2026-12-21: a Canoness with all four troops and Seraphim against a Warboss). The Infiltrators' flavour line no longer speaks of drop pods, since Novitiates carry the trait too. The showcase "Chance for Glory" fields other Sisters against the Chaos Lord (Battle Sisters, Dominions, Retributors and Celestian Sacresants): against the army it had, with the Novitiates' fervour and the Retributors' storm in it, the battle AI's Lord took his chance in only two of the test's four battles, and the showcase is there to show it taken.

## Sources

The tabletop's 10th edition, on Wahapedia, through a tool that sums up a page and marks what it quotes (https://wahapedia.ru/wh40k10ed/factions/adepta-sororitas/Battle-Sisters-Squad, .../Sisters-Novitiate-Squad, .../Retributor-Squad, .../Celestian-Sacresants; read 2026-12-21, the Novitiates' page from the tool's stored copy of 2026-12-14). The lines in quotation marks are the ones the tool gave as quoted; the rest is its summary.

- Battle Sisters Squad, Defenders of the Faith: "At the end of your Command phase, if this unit is within range of an objective marker you control", that marker stays under the player's control even with no models within range of it, until the opponent controls it at the start or end of a turn.
- Sisters Novitiate Squad, Impetuous Fervour: "Each time a model in this unit makes an attack, re-roll a Hit roll of 1." "If the target of that attack is an enemy unit within range of an objective marker, you can re-roll the Hit roll instead." The datasheet lists the core ability Infiltrators.
- Retributor Squad, Storm of Retribution: "Each time a model in this unit makes a ranged attack, re-roll a Hit roll of 1 and re-roll a Wound roll of 1." "If such an attack targets an enemy unit that has destroyed one or more ADEPTA SORORITAS units from your army during the battle, add 1 to the Hit roll and add 1 to the Wound roll as well."
- Celestian Sacresants, Sworn Protectors: while an Adepta Sororitas Character is leading the unit, "each time an attack targets this unit, subtract 1 from the Wound roll."

What the game takes from them and what it does not:

- **Defenders of the Faith.** On the tabletop the rule keeps an objective after the squad walks away. Here ground has stayed with whoever took it since decision 0062, so that would add nothing. The game's own reading keeps what the name says: ground the Sisters stand by is not taken from them by walking onto it. The enemy must destroy them or drive them off first.
- **Impetuous Fervour.** A re-roll of ones is a little more damage always, a full re-roll much more at the objective; the two numbers are the game's. "Within range" of a marker is on or next to it, as for Shock Assault (decision 0068). The Novitiates are fighters hand to hand in this game, so in practice it is their blows.
- **Storm of Retribution.** The game takes the second half, the one that tells the story: more damage to whoever destroyed Sisters. The re-rolls of ones against everybody are not built. The datasheet speaks of ranged attacks; here the storm is in the Retributors' blows too, which are three quarters of a shot and seldom struck, so that one mark means one thing on the plate.
- **Sworn Protectors.** The game has no hero who joins a stack; "leads" is read as for the Nobz: the hero lives. One less on the wound roll is 20% less damage, the Nobz' number.

## What was measured

Played win % of each class at Border clash / Warzone / Apocalypse, 20 fights a pairing (`docs/tactical-report.md`), with the margin in brackets:

| class | before | after |
|---|---|---|
| Canoness | 59 (-9) / 62 (-7) / 51 (-8) | 59 (-9) / 64 (-6) / 50 (-8) |
| Hospitaller | 46 (+8) / 36 (+0) / 53 (+14) | 46 (+10) / 40 (+3) / 52 (+13) |
| Captain | 57 (+7) / 50 (-6) / 36 (-5) | 57 (+7) / 50 (-6) / 33 (-7) |
| Librarian | 36 (-4) / 32 (-3) / 57 (+10) | 36 (-4) / 33 (-3) / 56 (+9) |
| Warboss | 48 (-7) / 53 (-3) / 43 (-1) | 48 (-7) / 51 (-4) / 43 (+0) |
| Weirdboy | 46 (+0) / 56 (+10) / 54 (+9) | 46 (+0) / 56 (+10) / 54 (+9) |
| Chaos Lord | 50 (-5) / 41 (-7) / 55 (-10) | 50 (-5) / 41 (-8) / 54 (-9) |
| Sorcerer | 56 (+9) / 52 (+9) / 55 (-2) | 56 (+9) / 51 (+9) / 56 (-1) |

By faction:

| faction | before | after |
|---|---|---|
| Adepta Sororitas | 53 (-1) / 49 (-4) / 52 (+3) | 53 (+1) / 52 (-2) / 51 (+3) |
| Space Marines | 47 (+2) / 41 (-5) / 47 (+3) | 47 (+2) / 42 (-5) / 45 (+1) |
| Orks | 47 (-4) / 55 (+4) / 49 (+4) | 47 (-4) / 54 (+3) / 49 (+5) |
| Chaos Space Marines | 53 (+2) / 47 (+1) / 55 (-6) | 53 (+2) / 46 (+1) / 55 (-5) |

Pairings won or lost outright, of 56 at each stage: 0 / 3 / 0 before, 0 / 2 / 0 after.

The quick battle's column of the report did not move, as it should not. Of the four troops the report's typical Sororitas armies field the Battle Sisters at every stage and the Retributors at Warzone and Apocalypse; the Novitiates and the Celestian Sacresants are in none of them, so their rules move none of these numbers.

What moved, and why (whole tables of `tools/dev/pairings.gd`, main after decision 0079 against the build as it is; a row is a class's own 20 fights against each other class):

- No pairing without a Canoness or a Hospitaller in it moved at any stage.
- Border clash, where no Retributors stand: one fight in the whole table (Hospitaller against the Canoness 9 to 10 of 20). Defenders of the Faith alone moves next to nothing when two battle AIs play: their Battle Sisters stand where their guns reach, not beside the ground.
- Hospitaller, Warzone 36 to 40, the table's lowest row but one: against the Warboss 6 to 9, against the Chaos Lord 1 to 3, against the Captain 1 to 2. Her armies lose stacks before they win, and the Retributors then turn on whoever destroyed them.
- Canoness, Warzone 62 to 64 (where she stood before decision 0079): against the Warboss 6 to 9, the Weirdboy 8 to 9, the Hospitaller 11 to 10.
- Apocalypse: Canoness 51 to 50 (Hospitaller 8 to 6, Librarian 7 to 8, Weirdboy 15 to 14), Hospitaller 53 to 52 (Captain 13 to 12).
- Captain, Apocalypse 36 to 33: his row against the Hospitaller 12 to 9 and against the Canoness 4 to 3. With the storm at 20% the row is 33 as well; with no storm, or with no Defenders of the Faith, it is 34. It is the same close pairings tipping by a fight or two, not the size of a number.
- Warboss, Warzone 53 to 51 (Hospitaller 16 to 14); Chaos Lord, Apocalypse 55 to 54 (Hospitaller 12 to 10); Librarian 32 to 33 and 57 to 56; Sorcerer, Warzone 52 to 51 (Hospitaller 12 to 11) and Apocalypse 55 to 56.

The storm at 20% instead of 30%: the Hospitaller's Warzone row was 39 instead of 41. The number stays at 30.

The review of the pull request found that a stack raised from the dead and destroyed a second time did not mark its new destroyer; `_stand_up` now clears the stack's record. The single rows above (the storm at 20%, at none, without Defenders of the Faith) were measured before that; the tables and the pairings in the list are from after it. It moved two fights at Warzone: the Hospitaller against the Chaos Lord 4 to 3 (her row 41 to 40) and the Sorcerer against the Hospitaller 12 to 11 (his row 52 to 51).

Armies without heroes, 40 fights each (20 from each side of the field), wins with the margin in brackets:

| army | against | as built | without the fervour | not Infiltrators |
|---|---|---|---|---|
| 80 Novitiates, 40 Battle Sisters | 60 Cultists, 10 Chaos Space Marines | 40 of 40 (+24) | 28 of 40 (+12) | 40 of 40 (+24) |
| the same | 30 Boyz, 60 Gretchin | 0 of 40 (-28) | 0 of 40 (-32) | 3 of 40 (-23) |
| the same | 20 Boyz, 50 Gretchin | 40 of 40 (+38) | 40 of 40 (+37) | 40 of 40 (+37) |

The fervour can turn a fight. Beginning ahead of the line is no gift in the battle AI's hands against Orks, who reach the Novitiates a round sooner: it cost 5 points of margin there and nothing elsewhere. It stays, as the datasheet has it; a person chooses what to do with the two columns.

60 Battle Sisters and 12 Seraphim against 24 Boyz and 4 Nobz: 40 of 40 (+27) with Defenders of the Faith and without. The Sworn Protectors' ward was not measured in armies: it needs a hero, the report's armies do not field the Sacresants, and it is the Nobz' rule at the Nobz' number (decision 0077).

## Tests

`tests/tactical_tests.gd` `test_defenders_of_the_faith` (free ground is anyone's; ground the Seraphim took and the Battle Sisters stand beside is refused to the Nobz who step onto it, with the event; a new round changes nothing; the Sisters walk off and the next round gives it to the Nobz; the fallen defend nothing; the battle AI weighs such ground at nothing), `test_impetuous_fervour` (they begin ahead; the lesser and the greater fervour against the same blow without the trait; the blow as forecast; their blow back at a striker on the ground), `test_storm_of_retribution` (no storm before anyone falls; the Nobz who destroy Battle Sisters are marked and the Boyz who destroy Scouts in the same army are not; the shot as forecast; a stack raised from the dead and destroyed again marks its new destroyer; a Weirdboy whose warp blast destroys a Sister is marked; no mark once no Retributors live) and `test_sworn_protectors` (warded under a Canoness and under a Hospitaller, the shot and the power; not the Battle Sisters, the hero or Nobz in the same army; the ward falls with her; none under a Warboss, where the Nobz have theirs). `tests/ui_sisters.gd`, run by `ui_tactical.gd` (alone: `-- only=sisters`): the Sacresants' card, the plate over defended ground and the Nobz' step onto it, the Battle Sisters' card, the Novitiates' plate and blow, the Boyz marked after they destroy the Seraphim, the Retributors' plate and shot. `tests/showcase_tests.gd` `_sisters`, and `tests/ui_explain.gd` for the codex page.

## Still wrong

- Two rows of the played battles stand below 35%: the Librarian at Warzone (33, was 32) and the Captain at Apocalypse (33, was 36), both by a narrow margin (-3 and -7). The Space Marines are the lowest faction at Warzone and Apocalypse (42 and 45). This piece did not set out to mend that and took three points from the Captain where he was lowest; decision 0075 says what was tried for him.
- The battle AI does not stand its Battle Sisters beside ground its side holds; a person does, and gets more of the rule than the AI.
- The Novitiates' two columns ahead cost the battle AI a little against Orks (above). It neither holds them back nor sends them for the ground first.
- A wreck that blows apart and destroys Sisters is nobody's deed: the Retributors mark no one for it.
- These troops still carry only rules they share with others: Dreadnought; Cultists, Raptors, Helbrute, Defiler.
