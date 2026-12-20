# 0077: Three troops with a rule of their own: the Boyz, the Nobz and the Chaos Space Marines

Date: 2026-12-20. Played battles only: the quick battle has no ground, no pacts and no leader's ward, and nothing in it changes.

## Why

The rebuild of the battlefield began with a complaint that the troops are all alike. Since decision 0064 most of them fight in a way their datasheet gives them. Three that stand in nearly every army of their faction still carried nothing but their faction's rule: the Boyz and the Nobz the Waaagh!, the Chaos Space Marines the dark pact. `data/tactics.json` `"units"` listed nothing else for them.

## What changes

Each of the three has one rule from its datasheet, a trait in `data/tactics.json`.

- **Boyz: Get Da Good Bitz** (`good_bitz`). Ground worth holding that the Boyz take gives the Orks 12% more damage a round, where ground taken by anyone else gives its side 8% (`"pct"` against the rule `hold_pct`). It stays worth that after they walk off, and when other Orks stand on it, until an enemy takes it; for the enemy it is worth 8% again. Boyz who step onto ground their side already holds for 8% raise it to 12%. `TacticalBattle.ground_worth(u)` is what a unit would make an objective worth, `ground_pct` what each objective is worth now, `held_pct(side)` what a side has for all it holds; the `objective` event carries `"pct"`, `"bitz"` and `"again"` (its side's already).
- **Nobz: Da Boss' Ladz** (`da_boss_ladz`). While their side's Warboss lives, wherever he stands, the Nobz take 20% less of any damage: shots, blows, powers and warp blasts (`"ward_pct"`, `"leaders"`; `TacticalBattle.lead_ward(u)`, the unit's `"lead_ward_pct"`, set again in `_refresh_auras` whenever anyone moves or falls, and added to a power's ward in `Powers.taken_multiplier`). Under a Weirdboy, without a hero, and from the moment the Warboss falls, they have no ward.
- **Chaos Space Marines: Chaos Icon** (`chaos_icon`). When the warp would take its toll for their dark pact, the pact is tested again, and the toll is taken only if that fails as well: 28 in 100 twice, so 8 times in 100 (`"reroll"`; `TacticalBattle.pact_fail(u)`, which `_make_pact`, the forecast's `"pact_fail"`, the battle AI and the screen now read). What the pact adds and what the warp takes are unchanged.

**The battle AI.** `BattleAI._ground_worth` weighs an objective by what the unit would make it worth, less what its side already has from it, and by what the enemy would lose: free ground is worth half again as much to the Boyz as to other Orks, and ground the Orks hold for 8% is still worth walking the Boyz onto (`_ground_to_take` no longer skips it). `_with_pact` reads the stack's own chance from the forecast, so the Chaos Space Marines swear pacts the others would leave. Nothing in the AI knows of the Nobz' ward: it does not keep the Warboss out of a fight to keep it.

**The screen.** "Da good bitz!" rises over ground the Boyz take, where "Ground taken" rises for the others. The plan over the standard says what the acting unit would make it worth, and over ground their side holds already the Boyz are told "Your side holds this ground for 8%. With the Boyz on it: 12% from the next round". The plate over the Warboss's Nobz, of a shot, a blow or a power, says "Da Boss' Ladz: it takes 20% less", and their card says "Warded 20%" while he lives. The line under the field and the plate name the Chaos Space Marines' own chance, 8 times in 100, where the Havocs beside them are told 28. The cards name all three traits.

**Words.** The codex page "Specialists of the line" has the three rules with the data's numbers; showcase "Boyz, Nobz and the Chaos Icon" (build 2026-12-21: a Warboss against a Captain, and a Chaos Lord against a Warboss and his Nobz).

## Sources

The tabletop's 10th edition, on Wahapedia, read 2026-12-20 through a tool that sums up a page and marks what it quotes (https://wahapedia.ru/wh40k10ed/factions/orks/Boyz, .../orks/Nobz, .../chaos-space-marines/Legionaries). The lines in quotation marks are the ones the tool gave as quoted.

- Boyz, Get Da Good Bitz: "At the end of your Command phase, if this unit is within range of an objective marker you control," that marker stays under the player's control, with no models near it too, until the opponent controls it (the second half is the tool's summary).
- Nobz, Da Boss' Ladz: "While a WARBOSS model is leading this unit, each time an attack targets this unit," "if the Strength characteristic of that attack is greater than the Toughness characteristic of this unit," "subtract 1 from the Wound roll."
- Legionaries, Chaos Icon: "Each time the bearer's unit takes a Leadership test for the Dark Pacts ability, you can re-roll that test."
- Legionaries, Veterans of the Long War: "Each time a model in this unit targets an enemy unit with a melee attack, re-roll a Wound roll of 1." "If that enemy unit is within range of an objective marker, you can re-roll the Wound roll instead." Not built: the game's Chaos Space Marines are bolter troops, and Shock Assault (decision 0068) is already a blow that is heavier at an objective.

What the game takes from them and what it does not:

- **The Boyz' rule is the game's own reading.** On the tabletop it keeps an objective theirs after they leave it. In the game ground has stayed with whoever took it since decision 0062, for every unit, so that rule would give the Boyz nothing. The name and the idea (the Boyz are the troops who make ground pay) are the datasheet's; "worth half again as much" is invented for the game.
- **The Nobz' ward.** The game has no units a hero is attached to, so the Warboss "leads" the Nobz while he lives, anywhere on the field. The tabletop's rule tells only against weapons stronger than the Nobz are tough; the game has no such comparison, so the ward is against all damage and is set low.
- **The icon** is the tabletop's rule as it stands: a test taken again fails as often as two tests fail.

## What was measured

Played win % of each class at Border clash / Warzone / Apocalypse, 20 fights a pairing (`docs/tactical-report.md`), with the margin in brackets:

| class | before | after |
|---|---|---|
| Canoness | 60 (-7) / 66 (-6) / 53 (-8) | 59 (-8) / 64 (-6) / 51 (-8) |
| Hospitaller | 49 (+11) / 37 (-1) / 55 (+15) | 46 (+10) / 35 (-1) / 56 (+15) |
| Captain | 59 (+6) / 50 (-6) / 38 (-6) | 56 (+6) / 52 (-6) / 36 (-8) |
| Librarian | 35 (-5) / 40 (+3) / 53 (+9) | 32 (-6) / 36 (+0) / 54 (+9) |
| Warboss | 46 (-7) / 41 (-7) / 39 (-4) | 49 (-6) / 53 (-4) / 45 (-1) |
| Weirdboy | 50 (+0) / 54 (+7) / 57 (+10) | 50 (+1) / 55 (+10) / 51 (+7) |
| Chaos Lord | 49 (-7) / 44 (-7) / 53 (-11) | 49 (-5) / 41 (-7) / 55 (-10) |
| Sorcerer | 49 (+5) / 51 (+7) / 56 (-1) | 54 (+9) / 50 (+7) / 54 (-1) |

By faction:

| faction | before | after |
|---|---|---|
| Adepta Sororitas | 55 (+2) / 52 (-4) / 54 (+4) | 53 (+1) / 50 (-4) / 54 (+4) |
| Space Marines | 47 (+1) / 45 (-2) / 46 (+2) | 44 (+0) / 44 (-3) / 45 (+1) |
| Orks | 48 (-4) / 48 (+0) / 48 (+3) | 50 (-3) / 54 (+3) / 48 (+3) |
| Chaos Space Marines | 49 (-1) / 48 (+0) / 55 (-6) | 52 (+2) / 46 (+0) / 55 (-6) |

Pairings won or lost outright, of 56 at each stage: 0 / 2 / 1 before, 0 / 2 / 0 after.

The quick battle's column of the report did not move, as it should not.

What moved, and why. The rows are `tools/dev/pairings.gd`'s, the same build with the three rules switched off (`tr.good_bitz.pct=8 tr.da_boss_ladz.ward_pct=0 tr.chaos_icon.reroll=false`) against the build as it is; a row is a class's own 20 fights against each other class, so a row and the column across from it are different fights and need not add up to 20.

- **The Warboss** was the lowest class at Warzone and the second lowest at Apocalypse. At Warzone the Nobz' ward turns his fights with the Canoness (2 of 20 to 10) and the Librarian (7 to 16). At Apocalypse he gains against the Hospitaller (8 to 12), the Librarian (12 to 14) and the Chaos Lord (6 to 8). At Border clash his army has no Nobz, and the Boyz' ground gives him 3 points (Librarian 16 to 18, Weirdboy 10 to 12, Hospitaller 16 to 17, Sorcerer 10 to 11, and 10 to 8 against the Captain).
- **The Captain** loses to the Warboss at Border clash (9 of 20 to 5: 59 to 56) and at Apocalypse (17 to 16; with the Weirdboy 11 to 10 and the Sorcerer 3 to 2 his row goes from 38 to 36). His other low pairings at Apocalypse, 1 of 20 against the Chaos Lord and 4 against the Canoness, are untouched (decision 0075). At Warzone he gains (16 to 19 against the Warboss, 50 to 52), which the rules do not explain: one or two fights of 20 either way is what these tables do by themselves.
- **The Librarian** loses three fights of 140 at Border clash (Chaos Lord 13 to 12, Sorcerer 9 to 7, Warboss 4 to 3) and his fights with the Warboss at Warzone (10 of 20 to 5: his warp blast and his Marines' bolters no longer bring the Nobz down in time).
- **The Sorcerer at Border clash** gains 5 points, a fight or two in five pairings whose other side has no new rule; his army there is Cultists and Chaos Space Marines, so the icon is the only one of the three rules that plays in those fights.
- **The Chaos Lord at Warzone** loses three fights to the Warboss (13 of 20 to 10) and gains nothing from the icon that shows in a win.
- **The Weirdboy at Apocalypse** falls from 57 to 51, most of it against the Warboss (10 of 20 to 6), whose Nobz are warded where the Weirdboy's are not. At Warzone the same pairing went the other way (14 to 18).

How the numbers were chosen. Rows of `tools/dev/pairings.gd`, Border clash / Warzone / Apocalypse where three numbers stand:

| variant | Warboss | Captain, Apocalypse | Librarian, Border clash / Warzone |
|---|---|---|---|
| main (decision 0074) | 46 / 41 / 39 | 38 | 35 / 40 |
| the Boyz' ground 16%, alone | | 35 | |
| the Nobz' ward 20%, alone | | 37 | |
| the icon, alone | | 37 | 33 / 39 |
| ground 16%, ward 20%, icon | 53 / 52 / 46 | 33 | 32 / 35 |
| ground 16%, ward 15%, icon | | 34 | |
| ground 12%, ward 15%, icon | 49 / 49 / 42 | 36 | 32 / 34 |
| ground 12%, ward 20%, icon (built) | 49 / 53 / 45 | 36 | 32 / 36 |

- Ground worth twice as much in the Boyz' hands (16%) was the plainest rule to say and took the Captain's best pairing at Apocalypse from 17 of 20 to 14, and with the Nobz' ward to 12: his whole row fell to 33. At 12% it stays at 16.
- A ward of 15% for the Nobz gives the Warboss 8 points at Warzone where 20% gives 12, and costs the Captain and the Librarian the same fights. 20% is what the Librarian's Mental Fortress wards off.
- The icon alone took 1 point from the Captain at Apocalypse and 2 and 1 from the Librarian at Border clash and Warzone, the only rows measured with it alone.

**Tried and dropped: the Dreadnought's Wisdom of the Ancients.** On its datasheet it is an aura: Space Marine infantry within 6" re-roll hit rolls of 1 (Wahapedia, read 2026-12-20, summed up by the tool). It was built as 10% more damage for the Space Marines' troops on foot within 2 hexes of a living Dreadnought, to give the Captain back at Apocalypse what the Orks' rules take. Measured on top of ground 16% and ward 20%: Captain at Apocalypse 33 to 34; at 15% 33; within 3 hexes 30; the Librarian, who needs nothing there, 52 to 57. It is not in the game.

## Tests

`tests/tactical_tests.gd` `test_get_da_good_bitz` (what ground is worth in whose hands, the Boyz raising ground the Nobz took, the bonus from the next round, the enemy taking it back for 8%, the AI's weights and its Boyz going for ground their side holds), `test_da_boss_ladz` (the ward under a Warboss wherever he stands, none under a Weirdboy or without a hero, a shot and a power warded, the ward gone when he falls) and `test_chaos_icon` (who carries it, the forecast's chance, the toll over 2,000 pacts, a test that cannot be passed or failed). `test_objectives` now takes its ground with the Nobz. `tests/ui_ladz.gd`, run by `ui_tactical.gd` (alone: `-- only=ladz`): the line under the field for the Havocs and for the Chaos Space Marines, the plate and the card of the Warboss's Nobz, the shot as forecast, the card after the Warboss falls, the Boyz' plan over free ground and over ground the Nobz took, and the click that takes it. `tests/ui_pacts.gd` reads the Chaos Space Marines' own chance. `tests/showcase_tests.gd` `_ladz`, and `tests/ui_explain.gd` for the codex page.

## Still wrong

- The Librarian wins 32% of played battles at Border clash, where the lowest class stood at 35 before; the Captain 36 at Apocalypse, where he stood at 38. The Space Marines are the lowest faction at every stage now (44 / 44 / 45). Their troops in the typical armies that have no rule of their own yet are the Tactical Marines and the Dreadnought (both fight at close quarters at full strength, as the Intercessors do); the Dreadnought's own rule was measured above and did not help.
- The Nobz' ward works only under a Warboss, and the battle AI does not weigh his life by it.
- The battle AI's Boyz walk to ground other Orks hold when they have no blow worth striking; they do not give up a good blow for it.
- These troops still carry only rules they share with others (a martyr's last blow, a wreck's deadly demise, close quarters, a jump pack, fire on the move): Battle Sisters, Novitiates, Retributors, Celestian Sacresants; Tactical Marines, Intercessors, Dreadnought, Land Raider; Gretchin, Stormboyz, Deff Dread, Killa Kans; Cultists, Raptors, Helbrute, Defiler.
