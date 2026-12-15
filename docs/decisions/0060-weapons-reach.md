# 0060: Weapons with a reach, troops that fire on the move, lines that close

Date: 2026-12-15

Saša, after playing the builds of 13 and 14 December (translated): "the fights are weird because everyone is ranged." Decision 0058 answered the looks. This is the first rules stage of the answer, for battles played on the battlefield. The quick battle has no ground and no positions, and nothing in it changes: `docs/balance-report.md` regenerates byte for byte, and `docs/skirmish-report.md` stands.

## What was wrong, measured

On main ef0ef6d, `tools/dev/battle_shape.gd` (new) played 144 battles with the battle AI on both sides (every pairing of hero classes of two factions, three Skirmish stages, seed 7):

| | Border clash | Warzone | Apocalypse |
|---|---|---|---|
| troops' turns spent shooting | 75% | 67% | 62% |
| charges and blows | 10% | 10% | 13% |
| moves | 4% | 6% | 7% |
| first blow hand to hand, round | 3.4 | 3.2 | 2.3 |
| shots at full strength | 5% | 10% | 14% |
| damage dealt by shots / hand to hand | 53% / 39% | 43% / 41% | 44% / 38% |

19 of the 32 faction units shoot. A shot had no limit: full damage within `range_full` 4 hexes, half beyond, from anywhere on a field 13 hexes wide. A move ends the turn, so a shooter that walked gave up a shot it already had, and the battle AI fired from where it stood. The lines began on the field's edges, 10 to 12 hexes apart: nine shots in ten were fired at half strength, from the edge, until the blades arrived in round two or three.

## What changes

**Every weapon has a reach.** `data/tactics.json` `"ranges"`, read by `TacticalBattle.unit_range(unit_id)`; a shooter not listed has the rule `range_full`, now 5.

| Reach | Who |
|---|---|
| 3: pistols, flamers, meltas | Seraphim, Dominions, Burna Boyz, Gretchin, Cultists |
| 4 | Termagants, the Necron Overlord |
| 5: the guns of the line | Battle Sisters, Scouts, Intercessors, Tactical Marines, Hellblasters, Killa Kans, Chaos Space Marines, Chosen, Necron Warriors, Neophyte Hybrids, Tyranid Warriors |
| 7: heavy weapons | Retributors, Exorcist, Dreadnought, Land Raider, Havocs, Defiler |

Within its reach a shot deals full damage; beyond it `long_range_pct`, now 40% (was 50% beyond 4 hexes). A shot is still never forbidden: a hard limit would leave a shooter with nothing to do on a field where a move ends the turn. Return fire flies by the answering weapon's own reach (`shot_mult(u, distance)`), so heavy weapons can fire on pistols from where the pistols barely answer.

The three classes are this game's own numbers. Which troop got which is a design choice, and two are knowingly simple: Gretchin and Cultists count as pistol troops whatever they carry on the tabletop, so that the cheap hordes close in instead of standing at the back.

**Pistols and flamers fire on the move.** The trait `assault` ("Fires on the move") lets a unit walk and fire in one turn: the order `{"type": "shoot", "target": uid, "from": cell}`, where `cell` is one of `fire_cells(u, target, reach)`, a hex it can walk to that brings the target within its weapon's reach and stands beside no enemy. Seraphim, Dominions, Burna Boyz, Gretchin and Cultists have it. Without it the short weapons were a pure loss: three hexes of reach and a turn lost to get there. The trait is named after the tabletop's Assault weapons, which may be fired after the unit Advanced ([summary of the 10th edition weapon abilities](https://ageofminiatures.com/what-are-the-weapon-and-core-abilities-in-warhammer-40k-10th-edition/)); the rule here is this game's own.

**The lines begin closer.** `"field"` `"deploy_in"`: in the open and before a lair both sides stand one column in from their edges (`TacticalBattle.deploy_in()`), two hexes less between the lines. A siege keeps the edges, and the garrison its wall. Wreckage never lies in a line's own columns.

**The battle AI uses the ground** (`scripts/core/battle_ai.gd`):

- A shooter with no enemy in its reach weighs walking to where one is (`_step_to_reach`): the full shot it would have next turn from each hex, against what the enemy could do to it there before then (`_standing_risk`: every blade that could charge it in full; an enemy gun less what its own answering fire does to that gun). So it walks up to guns it can outshoot or outrange, and lets blades come to it.
- Troops that fire on the move weigh every hex they could fire from this turn, the same way.
- Troops who cannot charge this turn stop where the enemy's guns hurt them least, among the hexes that leave them no further turns from their target (`_approach`, `_fire_on`): beyond the guns' reach when the charge can still be made from there. A line of blades gathers and falls on the guns together instead of running into them one stack at a time.
- A battle gone quiet is fought out. `TacticalBattle.quiet_rounds()` counts the rounds through which neither side lost anything on balance; after two (`QUIET_ROUNDS`) nobody braces or holds a line: each takes the best blow there is, even at a loss. Without it two battles in 432 (Chaos Lord against Captain at Border clash) ended with two heroes each locked with the other's last three Marines, all four bracing to the round limit.

**The screen shows it.** The acting shooter's reach is a dashed line on the field (`TacticalScene._reach_outline`); aiming a unit that fires on the move beyond that line plans "Walks into reach, then fires" with the way there, and one click does both; a forecast beyond reach says "40%: beyond its weapon's reach of N hexes"; the unit's card names its reach, with the rule in its tooltip; the codex has a page "Weapons and their reach" whose numbers come from the data, and a troop's page says "Shoots: reach N hexes". The showcase `weapons_reach` puts three such battles in What's new.

## What it did

The same 144 battles after:

| | Border clash | Warzone | Apocalypse |
|---|---|---|---|
| troops' turns spent shooting | 52% | 51% | 41% |
| charges and blows | 23% | 19% | 24% |
| moves | 12% | 11% | 12% |
| first blow hand to hand, round | 2.9 | 2.1 | 1.4 |
| shots within the weapon's reach | 31% | 35% | 50% |
| shots fired on the move | 15% | 13% | 10% |
| damage dealt by shots / hand to hand | 38% / 53% | 32% / 53% | 33% / 52% |
| rounds a battle | 8.3 (was 10.2) | 8.3 (8.8) | 12.9 (14.5) |

The aim set beforehand was shots under half of the troops' turns and the first blow hand to hand by round 2. Apocalypse meets both. Warzone is a point over on shots (51%) and a tenth of a round late. Border clash meets neither (52%, round 2.9): its small armies are mostly shooters, who trade fire once they are in reach.

`docs/tactical-report.md` (20 fights a pair), played battles by faction, Sororitas / Space Marines / Orks / Chaos:

| | Border clash | Warzone | Apocalypse | played against quick, mean gap |
|---|---|---|---|---|
| main | 70 / 42 / 61 / 31 | 51 / 47 / 36 / 65 | 33 / 44 / 74 / 53 | 16.5 points |
| this decision | 50 / 42 / 59 / 57 | 44 / 44 / 55 / 55 | 38 / 35 / 70 / 53 | 15.8 points |

Factions span 35 to 70% where they spanned 31 to 74%, and the played battle is a little nearer the quick one. By class, 11 of 24 stage averages lie outside 35 to 65% where 13 did.

## What was tried and dropped

- **The AI always steps into reach.** Hand to hand then dealt 64 to 74% of the damage, Sororitas fell to 18 to 34% and the Hospitaller to 0: shooters walked into blades. Hence the weighing of risk.
- **Reaches of 4, 6 and 8.** The gap between played and quick battles grew to 19.2 points (8 fights a pair).
- **Close quarters for the short-weapon troops** (full damage hand to hand) instead of firing on the move: it did not lift the Hospitaller, whose line they are.
- **Other shares beyond reach, and lines on the edges.** 25% and 33% were weighed before the gathering of blades (25% at 20 fights a pair: factions 36 to 66%; 33% at 8 fights: a wider gap). At 20 fights a pair with the gathering: 50% gives factions 32 to 71%, 60% gives 27 to 72%, and lines on the edges 33 to 67% with a gap of 17.4 points. 40% and one column in was the best of them.
- **Without the gathering of blades** the factions were closer still (44 to 57%, gap 14.2), but for the wrong reason: the AI's blades ran into the guns' reach one stack at a time and were shot down. In the showcase's battle of Orks against a Marine gun line of seven tenths their worth, the Orks lost 20 of 20 played battles (main: won 20 of 20). With the gathering they win 20 of 20 again. A computer that plays its blades sensibly was chosen over the tidier table.

## What is still wrong, plainly

- **Orks at Apocalypse win 70%** of played battles (main: 74%), Space Marines 35%. The great mobs still decide the largest battles; cover and objectives (later stages) are the levers meant for it.
- **Single classes are far out in played battles, as on main:** the Captain 16 to 40% (main 24 to 34%), the Canoness 51 to 85% (41 to 89%), the Hospitaller 9 to 24% (18 to 50%; at Border clash it fell from 50% to 14%). The class bands of decisions 0007 and 0041 are kept in the quick battle, which this does not touch. A pass on how the battle AI plays each hero is its own piece of work.
- **A Hospitaller at Apocalypse can still take a battle to the round limit:** 6 of 432 battles over three seeds, every one with a Hospitaller on the field, healing as fast as a hero is harmed or facing a hero it cannot bring down (battles at the limit on seed 7 alone: main 4 of 144, this 2). `tests/tactical_tests.gd`'s contract test met one that had come down to the two heroes alone (Hospitaller against Sorcerer, Apocalypse, seed 3: Acts of Faith against a warp blast) and now tells such a duel from an army that will not fight (`_ends_as_a_duel`); it still fails for any other battle at the limit. A rule that calls a duel nobody is winning would be the fix.
- **A person's shooters with the guns of the line** must still choose between a weak shot and a lost turn. That is the rule working, but it is the first thing the unit card stage (a second weapon, Pistol, Torrent, Blast) should ease.
- The campaign's guards and the skirmish maps' lairs fight on the same battlefield with the new reaches and the closer lines; `docs/neutral-report.md` and the campaign's guard report measure quick battles and stand. Nobody has played them by hand since.

## Tests

`tests/tactical_tests.gd`: `test_deployment` (one column in, a siege on its edges), `test_shooting_and_range`, `test_weapons_reach` (the data, each weapon's damage by distance, return fire by its own reach), `test_fire_on_the_move` (the hexes, the order, every refusal, the events), `test_ai_walks_into_its_weapons_reach`, `test_ai_gathers_blades_beyond_the_guns`, `test_a_quiet_battle_is_fought_out`. `tests/ui_reach.gd` (run by `ui_tactical.gd`, alone with `-- only=reach`): a person's Seraphim plan a walk and a shot and one click does both; the prompt, card and forecast name the reach. `tests/ui_explain.gd`: the codex page with the data's numbers. `tests/showcase_tests.gd` `_weapons_reach`: weapons of all three reaches on the field, the note's numbers are the data's, and the officers of both sides, left to it, give the hero the win in at least 3 of 4 played battles.

## Tools

- `tools/dev/battle_shape.gd`: what played battles are made of; 144 battles in about 10 s.
- `tools/tactical_report.gd` and `battle_shape.gd` take `range.<unit>=N`, `deploy=N` and `trait.<unit>=<trait>` besides any rule as `key=value`, to try a value without editing the data.
