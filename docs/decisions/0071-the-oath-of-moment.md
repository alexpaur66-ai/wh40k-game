# 0071: The Oath of Moment, and the Librarian's Mental Fortress

Date: 2026-12-20. Played battles only: the quick battle is unchanged.

## Why

After decision 0070 every unit had a rule of its own on the battlefield, and the report said who had paid for it: the Space Marines were the weakest faction at every stage (42 / 37 / 38 at Border clash, Warzone and Apocalypse), the Librarian the weakest class at Warzone (23), and the faction rules built so far, the dark pacts of Chaos (0069) and the Orks' Waaagh! (0070), had gone to two of the other three.

Before changing anything the battles were taken apart pairing by pairing with a new tool, `tools/dev/pairings.gd` (who beats whom, with the margin, and how often each hero falls). What it showed on main:

- A hero falls in most of its battles: the Librarian in 83 / 85 / 75% of his, the Hospitaller in 70 / 78 / 49%, the Sorcerer in 82 / 61 / 41%, the Captain in 70 / 49 / 68%; the Canoness in 22% of hers at Warzone and 67% at Apocalypse.
- Many pairings end with a margin near zero: both armies are spent and the two heroes fight it out. There a hero built for the blade (about 650 health and 28 defence at Warzone) beats a psyker (155 to 256 health), and the last troops of an army hardly scratch him: 7 Tactical Marines shoot a Canoness for 5. The Librarian lost 20 of 20 to the Canoness at Warzone with a margin of 0.
- The Space Marines' army is the smallest in health (1092 at Warzone against 1992 for the Orks and 1295 for Chaos), and of every faction its shooters spend the fewest turns shooting (`tools/dev/gun_worth.gd`).

So the Space Marines needed something of their own, and the tabletop has it: the army rule every one of their datasheets carries, and two rules of the Librarian's.

## What changes

**The Oath of Moment** (trait `oath_of_moment` in `data/tactics.json`: Scouts, Tactical Marines, Terminators, Dreadnought, Intercessors, Assault Intercessors, Hellblasters, Land Raider; and the Captain and the Librarian through `"hero_traits"`). Once a round, on the turn of any of its stacks that carry the trait, a side may swear the oath against one living enemy: the order `{"type": "oath", "target": uid}`. The stack that swore it keeps its turn. Until the round ends every unit of that side with the trait deals 25% more damage (`"pct"`) to that enemy with its shots and its blows, the fire and the blows it answers with too. `TacticalBattle.oath_sworn`, `oath_target`, `oath_problem`, `oath_pct`, `_swear_oath`, `_end_oaths`; the unit's `"oath_pct"`, the enemy's `"sworn"`, counted by `AutoResolver.special_pct` like the other damage a unit carries; the event `{"t": "oath", "side", "from", "to_side", "to"}`; the forecast's `"oath"`; the hit's `"oath": true`. A warp blast and a power are not shots or blows, and gain nothing.

**Mental Fortress** (`"auras"` `"librarian"` in `data/tactics.json`: `"ward"` 20, `"reach"` 3, `"self"`). While the Librarian lives, every stack of his own troops within 3 hexes of him takes 20% less damage from anything, and so does he while one of them stands that near. An aura may now ward as well as strengthen: `TacticalBattle.aura_of` reads `"ward"` and `"self"`, `aura_ward(u, cell)` says what a unit is warded by where it stands, `_refresh_auras` keeps each unit's `"aura_ward_pct"`, and `Powers.taken_multiplier` adds it to a power's ward (under the same cap, `MAX_WARD`). A forecast weighs what comes back at the striker (overwatch, the blow or the fire back, the fallen Hellblasters' shot) by the ward on the hex the blow is struck from, not the one the stack stands on, and says `"ward"` and `"ward_lost"`; the plate says "Beyond its hero's reach: no Mental Fortress". The Captain's Rites of Battle (decision 0066) is as it was.

**The battle AI** swears the oath on the turn of the first stack for which it adds something: for each enemy it sums what its stacks that carry the oath and have not had their turn could deal this round (a shot from where they stand, a blow from a hex in their reach), and swears against the enemy for which the oath's share on top of that is worth most on the scale of the exchanges (`BattleAI._oath_target`). A forecast against the sworn enemy carries the oath's share, so its stacks then prefer that enemy by the same weighing as before. It does not keep its troops near the Librarian for the ward.

**The screen.** O, or the button "Oath" among the orders, asks for the enemy, and a click on one swears the oath; O again or Escape takes the aim back. The line under the field offers it and, once sworn, says against whom. "Oath of Moment!" rises over the sworn enemy, which carries a pale reticle over its ranks and on the ground until the round ends, and its card says "Sworn enemy". The plate over it says "Oath of Moment: +25% against the sworn enemy". A blue line runs around the hexes a Librarian wards, a blue ring lies under each stack inside it, the line under the field and his card name the Mental Fortress, a warded stack's card says "Warded 20%", and an enemy's plate over it says "Mental Fortress: it takes 20% less". O is in the settings' list of keys.

**Words.** Codex rules page "The Oath of Moment" (thirteen pages now), which has the Librarian's ward too; a sentence in the battlefield hint; showcase "The Oath of Moment" (build 2026-12-21: a Captain against the Orks, a Librarian against a Sorcerer of Chaos).

**The tool.** `tools/dev/pairings.gd`: for each Skirmish stage, every hero class against every other with the battle AI on both sides: the row's wins of 20 and the margin, its share of all its fights, how often its hero fell, how many rounds its fights lasted. It takes the tactical report's options to try a value, and `tr.<trait>.<key>=<json>`, `aura.<class>.<key>=<json>`, `cls.<class>.<key>=<json>`, `drop.<unit>=<trait>`.

## Sources

On the tabletop, in the 10th edition (Wahapedia, read 2026-12-20):
- Oath of Moment, the Space Marines' army rule, listed as the faction ability on the Captain's and the Librarian's datasheets: at the start of your Command phase, select one unit from your opponent's army; until the start of your next Command phase, each time a model with this ability makes an attack that targets that unit, you can re-roll the Hit roll (and, in a Codex: Space Marines detachment without the divergent Chapters, add 1 to the Wound roll) (https://wahapedia.ru/wh40k10ed/factions/space-marines/Captain.html).
- Librarian: Mental Fortress (Psychic), while this model is leading a unit, models in that unit have a 4+ invulnerable save; Psychic Hood, while this model is leading a unit, models in that unit have the Feel No Pain 4+ ability against Psychic Attacks (https://wahapedia.ru/wh40k10ed/factions/space-marines/Librarian.html).

The numbers 25, 20 and 3 are the game's. A hero here leads no single unit, so the Librarian's rule reaches his troops within 3 hexes, as the Captain's Rites of Battle does. Not built: the Psychic Hood (see below), the Captain's Finest Hour.

## What was measured

Played win % of each class, Border clash / Warzone / Apocalypse, 20 fights a pairing (`docs/tactical-report.md`):

| | before (decision 0070) | now |
|---|---|---|
| Canoness | 64 (-6) / 78 (-4) / 34 (-16) | 60 (-8) / 73 (-4) / 29 (-16) |
| Hospitaller | 39 (+1) / 35 (-1) / 51 (+11) | 34 (-5) / 36 (-3) / 48 (+8) |
| Captain | 49 (+1) / 51 (-8) / 35 (-8) | 61 (+9) / 56 (-3) / 43 (-6) |
| Librarian | 34 (-5) / 23 (-9) / 41 (+5) | 49 (+3) / 42 (+5) / 58 (+10) |
| Warboss | 54 (-4) / 61 (+0) / 53 (+3) | 49 (-6) / 50 (-2) / 51 (+1) |
| Weirdboy | 62 (+7) / 53 (+10) / 61 (+15) | 56 (+5) / 49 (+7) / 65 (+15) |
| Chaos Lord | 46 (-9) / 36 (-13) / 54 (-12) | 42 (-9) / 31 (-13) / 45 (-13) |
| Sorcerer | 54 (+11) / 62 (+19) / 60 (+0) | 51 (+8) / 56 (+11) / 64 (+2) |
| **Adepta Sororitas** | 52 (-3) / 57 (-3) / 43 (-3) | 47 (-7) / 55 (-4) / 39 (-4) |
| **Space Marines** | 42 (-2) / 37 (-9) / 38 (-2) | 55 (+6) / 49 (+1) / 51 (+2) |
| **Orks** | 58 (+2) / 57 (+5) / 57 (+9) | 53 (-1) / 50 (+3) / 58 (+8) |
| **Chaos Space Marines** | 50 (+1) / 49 (+3) / 57 (-6) | 47 (-1) / 44 (-1) / 55 (-6) |
| Pairings won or lost outright, of 56 | 0 / 3 / 1 | 0 / 2 / 1 |

(The margin is in brackets: the share of its troops' health the winner had left, for the class when it won and against it when it lost.)

The Space Marines go from the weakest faction at every stage to the first of the four at Border clash and the third at Warzone and Apocalypse, and the four factions stand closer together at Border clash (47 to 55, from 42 to 58) and Warzone (44 to 55, from 37 to 57); at Apocalypse the spread is as it was (39 to 58, from 38 to 57). What they gain the others lose: the Hospitaller goes from 39 to 34 at Border clash, the Chaos Lord from 36 to 31 at Warzone, the Canoness from 34 to 29 at Apocalypse (see Still wrong). The weakest class of a stage was at 34 / 23 / 34 and is at 34 / 31 / 29, the strongest at 64 / 78 / 61 and is at 61 / 73 / 65. The Librarian still loses every fight to the Canoness at Warzone (the one pairing there still lost outright: a duel of heroes at the end that no ward decides). His hero falls less often (83 / 85 / 75% to 76 / 69 / 54%), the Captain's too (70 / 49 / 68% to 55 / 44 / 59%).

How the numbers were chosen. `tools/dev/pairings.gd`, played win % of the Captain and the Librarian:

| | Captain | Librarian |
|---|---|---|
| main (decision 0070) | 49 / 51 / 35 | 34 / 23 / 41 |
| oath +25%, no ward | 62 / 63 / 45 | 47 / 31 / 52 |
| oath +25%, ward 20% (built) | 62 / 56 / 45 | 49 / 40 / 58 |
| oath +25%, ward 20% for his troops only | | 49 / 32 / 51 |
| oath +25%, ward 35% | | 51 / 41 / 61 |
| oath +25%, no ward, Psychic Hood 50% | | 48 / 40 / 61 |
| oath +25%, ward 20% and Psychic Hood 50% | 62 / 56 / 41 | 48 / 41 / 71 |
| oath +20%, ward 20% and Psychic Hood 50% | 59 / 56 / 38 | 49 / 40 / 71 |
| oath +25%, ward 15% and Psychic Hood 30% | | 51 / 41 / 66 |

(Rows with an empty Captain were run for the Librarian's row alone.) These rows were measured before the forecast weighed what comes back by the ward on the hex a blow is struck from (a fault the review of the pull request found); with that mended the built row reads 61 / 56 / 43 and 49 / 42 / 58, as in the report above. The oath does most of the work; five points more or less of it move little. The ward is worth nothing to the Librarian unless it covers him too. Any ward lifts him to about 40 at Warzone and no further: what he still loses there he loses in the heroes' duel at the end.

What is left out, and why:
- The Psychic Hood (his troops near him take half of a warp blast or a power). Alone it does what the Mental Fortress does; with it he stands at 66 to 71 at Apocalypse, above the band. One ward is also one thing less to learn.
- A lower worth, for the battle AI, of a wound that does not fell a hero (`BattleAI._gain`: the share of the hero's health, squared, or to the power of 1.5). The logs showed the last Scouts shooting a Sorcerer for 5 while Cultists shot them down, so it was tried before anything else. It moved the Captain up at Warzone (51 to 58) and the Librarian down everywhere (34 / 23 / 41 to 25 / 14 / 32): his troops' fire at the enemy hero is part of how he wins. Dropped.

## Still wrong

- The Canoness is still the strongest class at Warzone (73) and the weakest at Apocalypse (29); the Hospitaller stands at 34 at Border clash and 36 at Warzone, the Chaos Lord at 31 at Warzone. The Adepta Sororitas are the weakest faction at Apocalypse (39, from 43) and Chaos at Warzone (44, from 49); the Sororitas alone got no new army rule in this rebuild, as Chaos got its dark pacts, the Orks their Waaagh! and the Space Marines their oath (their Acts of Faith, the heroes' skill that heals at the end of each round, is older, counts in both kinds of battle and is capped at 90 health a round and one more for each of the hero's levels, which is little at Apocalypse). That is the next pass.
- The cause under several of these is not touched: a hero built for the blade is nearly proof against the last troops of an army (28 defence at Warzone against an attack of 5 to 15), so a battle of spent armies is his. Changing that means changing heroes' numbers, which the quick battle and its bands share.
- The Librarian's build at level 6 has no title (Chief Librarian needs Command, his third skill), so his warp blast is 160 where the Weirdboy's and the Sorcerer's is 200. That is the typical build's doing (`Balance.typical_hero`), not the battlefield's, and was left alone.
- The battle AI swears the oath by what could be dealt this round; it does not ask whether its stacks will then aim at that enemy, and a lone hero sometimes swears against one enemy and strikes another. It never keeps the oath back for a later stack's turn once it adds anything.
- The battle AI does not keep its troops inside the Mental Fortress, as it does not keep them inside the Captain's aura (decision 0066).
- The Captain already had a power named Oath of Moment (a Stratagem of his: one enemy takes 20% more damage from everything), so there are two things of that name now, as with the Waaagh!. They add up, and the report's numbers are with both. The codex page tells them apart.
- On the tabletop the oath lasts until the player's next Command phase and covers psychic attacks. Here it ends with the round and a warp blast gains nothing.
- A hero's card can hold more notes than fit on its line (the Librarian's now does: the last is cut short).
- The Space Marines' second dwellings (Intercessors, Assault Intercessors, Hellblasters, the Land Raider) carry the oath and are not in the report's armies.
- Lairs and sieges were not replayed by hand with these rules.

## Tests

`tests/tactical_tests.gd` `test_oath_of_moment`: the data's number and who carries the trait (the eight Space Marine troops, the Captain and the Librarian; not the other armies); only a stack that carries it may swear it, against a living enemy, once a round; the stack keeps its turn; an event tells against whom; a shot and a blow at the sworn enemy are forecast that much heavier, the answer to its blow too, and another enemy's are as they were; the hit is told as one of the oath; the next round it is over and may be sworn again; the battle AI swears it first and then gives the stack its order. `test_mental_fortress`: the data's numbers; troops within the reach are warded and troops beyond are not; the Librarian is warded while a stack stands near him and not when none does; a blow and a warp blast deal that much less to the warded; one hex farther the ward is gone; it ends the moment he falls. a forecast of a blow struck from beyond the ward has the blow back whole, and one struck from inside it by a stack that stands outside has it warded. `test_a_captain_among_his_men` now says that a Librarian's presence adds no damage.

`tests/ui_oath.gd` (run by `tests/ui_tactical.gd`, alone with `-- only=oath`): the line under the field and the button offer the oath, O asks for the enemy, the plate says what it would do, it cannot be sworn against one's own, Escape takes the aim back, a click swears it, the Marines keep their turn, the enemy is marked, the plate and the card name it, the shot lands, a second O in the round is refused; and the Librarian's line under the field, his card, a warded stack's card and an enemy's words over it; O and then C on his turn puts the oath's aim away, so that the click casts the power.

`tests/showcase_tests.gd` `_oath`, `tests/ui_explain.gd` (thirteen rules pages, the oath's page with the data's numbers). Four older tests ask the battle AI for one order of Space Marines and now set the round's oath aside first (`spend_oath`): `test_line_of_sight`, `test_ai_and_the_ground`, `test_ai_casts_when_the_hero_has_no_blow_to_give`, `test_ai_keeps_a_hero_with_troops_out_of_harm`; `test_dark_pacts` now expects the Captain's trait.

`tests/ui_tactical.gd`'s first battle, in which a person gives the orders the battle AI would, now swears the oath through the button and a click when the AI would. Three older showcases whose foe is a Space Marine army were no longer won three times in four by the two officers and were given a larger army for the player: the Warboss of "The Waaagh!" (worth 30000 to 34000), the Sorcerer of "Dark pacts" (28000 to 32000) and the Hospitaller against the Marines (24000 to 28000); each now wins four of four.
