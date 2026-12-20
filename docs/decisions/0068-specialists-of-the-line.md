# 0068: Specialists of the line

Date: 2026-12-20. Played battles only: the quick battle has no ground and is unchanged.

## Why

Decision 0067 began a pass that gives troops what the setting gives them. After it, eleven of the 32 units the four factions field still had no rule of their own on the battlefield. This piece gives five of them theirs, each taken from the unit's datasheet in the 10th edition, for the two factions whose troops had the fewest: the Space Marines and the Chaos Space Marines.

## What changes

Each is a trait in `data/tactics.json`, named on the unit's card on the battlefield and on its codex page.

**Infiltrators** (`infiltrate`: Scouts). In the open and before a lair they are deployed the trait's `"ahead"` columns (2) before their side's front rank, short of the middle column, so they stand four columns in where the line stands one and two (`TacticalBattle._deploy`). A siege keeps them in line. Nothing else is different about them: they can reach the objective in the first round, and the enemy's blades can reach them.

**For the Chapter!** (`last_shot`: Hellblasters). When a shot aimed at the stack fells some of its troops and no ordinary answer comes, because the stack has already answered a shot this round or because the shot destroys it, the trait's `"pct"` (67) percent of the fallen fire once more at whoever shot them (`fallen_shot`, `_fallen_of`).
- It is rolled as a shot of that many Hellblasters: their weapon's reach, cover and sight count as for any shot.
- A stack that may not strike back (stunned) fires nothing, and a blow hand to hand fells them without it.
- It is told as a `back` event marked `"last_shot": true` (and `"fell": true` when the whole stack fell, which then stands for the shot before it falls, as a martyr does). The `hit` before it carries `"last_shot"` too.
- The forecast says `"fallen"`, `"fallen_min"`, `"fallen_max"`, and `BattleAI._exchange` counts that fire with the fire back.
- Fire that answers the Hellblasters' own shot, a charge's overwatch and a psyker's blast do not draw it.

**Shock Assault** (`shock_assault`: Assault Intercessors). Their blows deal the trait's `"pct"` (25) percent more damage to an enemy that stands on an objective or on a hex next to one (`shock_mult`, `near_objective`), and so does their blow back at an enemy who strikes them from such a hex. The forecast says `"shock"` (the percent); its `"mult"` stays the blow's own share, so the plate tells a charge and a shock assault apart. The `hit` event carries `"shock": true`.

**Chosen Marauders** (`marauders`: Chosen). They walk and fire in the same turn like troops with pistols and flamers, and they alone do it out of a fight: `fires_on_the_move` is true for them while an enemy stands next to them, and the order `{"type": "shoot", "target": uid, "from": cell}` is lawful for a hex of `fire_cells` (free, in their walk, with no enemy beside it, the target within their weapon's reach and in sight). A shot from inside the fight is still refused.

**Braced guns** (`long_range`: Havocs). The trait was in the rules since decision 0012 and no faction's troops had it: their shots deal full damage at any distance.

On the tabletop, in the 10th edition (Wahapedia, read 2026-12-20):
- Scout Squad: core abilities Infiltrators and Scouts 6" (https://wahapedia.ru/wh40k10ed/factions/space-marines/Scout-Squad).
- Hellblaster Squad: For the Chapter!, each time a model is destroyed, on a 3+ it shoots before it is removed (https://wahapedia.ru/wh40k10ed/factions/space-marines/Hellblaster-Squad). A 3+ is two in three: the 67%.
- Assault Intercessor Squad: Shock Assault, re-roll a wound roll of 1 in melee, and the whole wound roll against a target within range of an objective marker (https://wahapedia.ru/wh40k10ed/factions/space-marines/Assault-Intercessor-Squad). Here only the second half is kept, as a number.
- Chosen: Chosen Marauders, eligible to shoot and declare a charge in a turn in which they Advanced or Fell Back (https://wahapedia.ru/wh40k10ed/factions/chaos-space-marines/Chosen). Here: the shot after a walk, and after a walk out of a fight.
- Havocs: Stabilisation Talons, ignore any or all modifiers to the hit roll and to Ballistic Skill of a ranged attack (https://wahapedia.ru/wh40k10ed/factions/chaos-space-marines/Havocs). The game's only modifier to a shot that is not the target's cover is distance.

**The battle AI** needed two lines. A shot's worth now counts the fallen's fire with the fire back. And the branch that weighs a walk and a shot no longer sits behind "may shoot from here", so the Chosen in a fight weigh a walk out and a shot beside a blow hand to hand.

**The screen.** The Scouts stand before their line when the battle opens. Over an enemy the Hellblasters' last shot would answer, the plate says "For the Chapter!: its fallen fire as they drop, A-B", and the words rise over them when they do. The plate of a blow at an objective says "Shock Assault: +25% at the objective" and "Shock Assault!" rises. On the Chosen's turn in a fight the line under the field tells of the walk out; a click on an enemy plans "Walks out of the fight, then fires", and F plans a blow hand to hand instead. The Havocs' card says "Reach: the whole field", no dashed line is drawn around them and the line under the field says their guns fire at full strength at any distance.

**Words.** The codex has a tenth page of the rules of war, "Specialists of the line". The battlefield's hint has a sentence for the Chosen. The showcase "Specialists of the line" (build 2026-12-21) stages a Captain with Scouts, Assault Intercessors and Hellblasters against Orks with Killa Kans, or a Chaos Lord with Chosen and Havocs against Sisters with Novitiates.

**A forecast that keeps its word (found in review).** Two things the first push forecast wrongly, both fixed. A shield soaks a blow before anyone falls (`Powers.take`), but the forecast counted the fallen from the bare damage, so behind a shield it promised a last shot from troops who would not die, and called a stack destroyed that would stand: `_slain_by` and the forecast's "is it destroyed" (`_fells`) now take the shield off first, for every forecast, not only the Hellblasters'. And guns the Chosen walk away from are no longer pinned by them: the forecast asked whether the target could fire back as the field stood before the walk, said "No blow in return" and the battle AI weighed the walk out without the volley that then came. `will_retaliate` takes the hex the shot is fired from and `engaged_after` reads the field with the Chosen on it. The tactical report does not move by a point.

## What was measured

Only the Scouts stand in the armies of the tactical report (each faction's first dwellings), so they alone move it. Played win % with the margin in brackets, Border clash / Warzone / Apocalypse, 20 fights a pairing:

| | before (decision 0067) | now |
|---|---|---|
| Captain | 45 (-1) / 42 (-15) / 36 (-6) | 57 (+4) / 54 (-5) / 33 (-10) |
| Librarian | 37 (-8) / 32 (-1) / 49 (+12) | 36 (-4) / 26 (-5) / 47 (+7) |
| Hospitaller | 44 (+7) / 51 (+11) / 49 (+5) | 45 (+6) / 39 (+3) / 52 (+10) |
| Warboss | 47 (-6) / 62 (+3) / 56 (-1) | 49 (-5) / 66 (+5) / 61 (+2) |
| Space Marines | 41 / 37 / 43 | 47 / 40 / 40 |
| Adepta Sororitas | 54 / 67 / 48 | 56 / 61 / 48 |
| Orks | 55 / 51 / 61 | 57 / 56 / 62 |
| Chaos Space Marines | 45 / 47 / 55 | 44 / 43 / 51 |
| pairings won or lost outright, of 56 | 0 / 7 / 3 | 0 / 8 / 0 |
| average length | 8.9 rounds | 8.8 rounds |

Scouts before the line are a gamble, and the report shows both sides of it. Under a Captain they stand inside his Rites of Battle from the first round and fire two rounds sooner: he gains twelve points at Border clash and at Warzone, where he was weak. Under a Librarian nothing covers them, and fast blades reach them in the first round: at Warzone his pairing with the Chaos Lord, whose Possessed walk seven hexes, went from 10 of 20 won to 1 of 20 (probes with the trait on and off). At Apocalypse the Captain's pairings swing both ways (Hospitaller 10 to 3 of 20, Warboss 20 to 14, Librarian 7 to 13, Weirdboy 3 to 10) and the faction ends three points lower. One and three columns ahead were tried on ten fights a pairing (Captain 47 / 53 / 31 and 53 / 57 / 39, Librarian 21 / 27 / 51 and 30 / 33 / 36): neither is clearly better than two.

The other four rules belong to troops of the second dwellings, which the report's armies do not hold. Probes of ten fights a pairing, the hero leading his faction's second dwellings' troops, Border clash / Warzone / Apocalypse:

| hero and army | without the rules | with them |
|---|---|---|
| Captain: Intercessors, Assault Intercessors, Hellblasters, Land Raider | 50 / 27 / 30 | 53 / 23 / 34 |
| Chaos Lord: Raptors, Havocs, Chosen, Defiler | 14 / 10 / 9 | 33 / 19 / 20 |
| the same, the Chosen's rule alone | | 14 / 13 / 14 |

For the Chapter! and Shock Assault move the Captain's battles by a few fights either way: they are things to see and to play around, not strength. The Havocs' braced guns are strength, and the army that gets them needed it: the Chaos Lord with his second dwellings' troops won a tenth of his played battles. In six battles of Chosen, Havocs and Cultists against Orks the battle AI's Chosen were caught in a fight on 13 turns and walked out and fired on 6 of them.

## Still wrong

- A person cannot decline the Scouts' place: the game has no deployment to choose. Against an enemy with fast blades it costs them the Scouts in the first round.
- The Orks gain five points at Warzone (51 to 56) from Scouts that stand where the Boyz reach them. The Orks are already the strongest faction at Apocalypse.
- The Librarian is the weakest class at Warzone (26). A hero pass by margin is still open.
- Armies of the second dwellings were never measured on the battlefield before this piece. Both probed here are weak (the Chaos Lord's wins a fifth to a third of its battles even with the Havocs' rule, the Captain's a quarter at Warzone): a pass over the second dwellings' troops in played battles is owed.
- For the Chapter! answers only a shot aimed at the stack. On the tabletop any destroyed model may fire: one felled by answering fire, by overwatch or by a psyker's power too.
- The Chosen's charge after a walk out of a fight is not built, and of Shock Assault only the half about objectives.
- Six units still have no rule of their own: Boyz, Nobz, Meganobz, Chaos Space Marines, Possessed and Paragon Warsuits. Read on their datasheets on 2026-12-20 for the next piece: the Orks' Waaagh! (once a battle: a charge after an advance, stronger blows, a 5+ invulnerable save for a round; the Meganobz' Krumpin' Time gives them Feel No Pain 5+ while it lasts) and the Chaos Space Marines' Dark Pacts (before shooting or fighting a unit may make a pact for Lethal Hits or Sustained Hits, and takes mortal wounds if it fails a Leadership test; the Possessed's Unholy Bloodshed adds Devastating Wounds once a battle).
- Lairs and sieges were not replayed by hand with these rules.

## Tests

`tests/tactical_tests.gd`: `test_infiltrators` (both sides, the event, a siege, a lair), `test_for_the_chapter` (an ordinary answer draws none, a second shot is answered by the fallen as forecast, a destroyed stack fires once, a shield that soaks the shot leaves nobody to fire, a blow hand to hand and other troops draw none), `test_shock_assault` (on an objective, next to one, elsewhere, the event, the blow back), `test_chosen_marauders` (pinned, the hexes, the refused shot, the AI's lawful order, the walk and the shot, guns they walk away from answer as forecast and guns another stack pins do not, Havocs stay pinned), `test_braced_guns`; `test_deployment` leaves the Infiltrators to their own test. `tests/ui_specialists.gd`, run by `ui_tactical.gd` (alone: `-- only=specialists`), plays them on the real screen. `tests/showcase_tests.gd` `_specialists`; `tests/ui_explain.gd` reads the codex page.
