# 0041: How the class band applies to skills, and three skills lowered

Date: 2026-12-11

Piece 5 of the harden night of 11 December (Saša chose "Harden night": no new features, no balance change that a measurement did not ask for). The class report (`docs/skirmish-report.md`) played one typical build per class, so it never saw the nine skills of decision 0034. It now has a section that does, this decision says how the 35-65% band of decision 0007 applies to it, and three skills that the section put outside the band were lowered.

## How a skill is weighed
`tools/skirmish_report.gd` ends with **The new skills**: each class's average against all eight, 100 fights per pair, with one skill in the build.
- **The rank** is the one a hero's second skill has in the typical build at that stage's level: Basic at level 2, Advanced at level 6, Master at level 12 (`Balance.TAKE_RANK`).
- **The price**: the ranks come out of Fortitude first, the one skill all eight classes have, then out of the build's last ranks (`Balance.take_skill`). At level 12 the skill always takes Fortitude's place, as decision 0034's `swap=fortitude` did.
- **Takes**: the row's hero took the skill (its faction's special, Fire Discipline, Shock Assault or Warding) and every foe keeps the typical build.
- **All take**: every hero at the table took it, the row's too, so each pays the same price. **All take Supply Lines** is that price alone, because Supply Lines (like Recruitment) does nothing in a battle. The skill's own effect is "all take it" less "all take Supply Lines", shown in brackets.

## The band for skills
1. **The typical build** keeps 35-65% in every stage (decision 0007, unchanged).
2. **A pick**: a skill that one hero takes must not lift that class above 65% against typical builds. Below 35% is not a breach. It says the class's usual build is the better pick, which is the player's choice. At level 2 every second skill costs the main skill's second rank and loses: in a run with 20 fights per pair, Fortitude taken that way left five classes between 16 and 29%, as the new skills do.
3. **A counter**: when every hero took a skill, the skill's own effect added to a class's typical average must not take that class below **30%**. The floor is five points under the band because this is the worst case: every foe holds a skill that is outside all eight classes' six, so it is offered on only 30% of new-skill offers (`offer_other_pct`), and holds it at the stage's rank. The price of the rank is left out because it is not the skill's doing: at level 6 a Hospitaller without her two ranks of Command wins 27% whatever she took in their place, Supply Lines included, and at level 2 a table where everyone split their two ranks puts the Librarian at 72%.
4. A class that a skill lifts in the "all take" view is the mirror of the classes it counters and is not a breach of its own. How strong a skill makes the hero who holds it is the "takes" view.

## What was outside (before, 100 fights per pair)
| Where | View | Average | Why |
|---|---|---|---|
| Apocalypse, Hospitaller | takes Fire Discipline | 85 | +9 attack for an army that shoots entirely; with Supply Lines in the same place she wins 32 |
| Border clash, Captain | all take Fire Discipline | 32, effect -21, so 27 on a typical 48 | +2 attack doubles the Gretchin's 2 and adds two thirds to the Cultists' 3 |
| Apocalypse, Hospitaller | takes Martyrdom | 66 (65 with 200 fights per pair) | on the edge |
| Apocalypse, Sorcerer | all take Warding | 21, effect -20, so 22 on a typical 42 | mostly the hero ward: without it 29 |

Damage follows the ratio of attack to defence (`AutoResolver.damage_multiplier`), so a flat bonus to attack counts for most on troops with little attack. That is why Fire Discipline needed lowering at every rank and not only at Master.

## Changes in `data/skills.json`
| Skill | Before | After |
|---|---|---|
| Fire Discipline, attack of shooting stacks | +2 / 4 / 6 / 9 | +1 / 2 / 3 / 4 |
| Warding, psychic resistance and hero ward | 5 / 10 / 15 / 20% each | 3 / 5 / 8 / 10% each |
| Martyrdom, at Master | 60% | 57% (its text says "almost 6%" for each tenth of the army lost) |

Values tried, same measure:
- Fire Discipline at Master, Hospitaller taking it: 9 gives 85, 7 gives 80, 6 gives 77, 5 gives 70, 4 gives 62. At Basic, 2 leaves the Captain at 27 at level 2 and 1 at 38.
- Warding, Sorcerer when all take it at Master (price alone 41): resistance 15 and ward 20 gives 22; resistance 20 and no ward 29; resistance 20 and ward 10, 25; resistance 15 and ward 10, 30; 12 and 12, 30; 10 and 10, 33.
- Martyrdom at Master with 200 fights per pair: 57 gives 62, 55 gives 63.

## After (100 fights per pair)
Nothing outside in any stage. The Hospitaller with Fire Discipline wins 62, with Martyrdom 62; the Sorcerer when every hero took Warding 33 (effect -8, so 34); the Captain at level 2 when all take Fire Discipline 43 (effect -10, so 38). Warding still costs a psyker: the Weirdboy falls 6 points and the Sorcerer 8 when everyone holds it. The full tables are in `docs/skirmish-report.md`.

`tests/skill_balance_tests.gd` (called from `test_new_skills` in `tests/run_tests.gd`) checks the three with 40 fights per pair. It failed before the change (Hospitaller 86 and 66, Sorcerer 23) and passes after. The class tables above the section are unchanged: typical builds hold none of these skills.

## Seen, not changed
- At level 12 a faction special in Fortitude's place is a weaker pick than Fortitude for most classes (Canoness 40, Warboss 29, Chaos Lord 30, Sorcerer 40). Only the Hospitaller gains from Martyrdom. Raising them is balance work for after the play evening.
- Shock Assault breaks no band, but when every hero takes it the Warboss gains 20 points at level 12 and 12 at level 6.
- An old skill in a control run (20 fights per pair, level 2): a Warboss who takes Command at his first level-up wins 89% and a Weirdboy 78%. The typical build puts Command fourth for the Warboss, and the Weirdboy is offered it only as a shared skill, so the class table does not see it. Worth a look with the computer's skill weights (`data/ai.json`) after the play evening.

## The other reports, regenerated on main 385867a
They play typical builds only, so this change does not move them.
- `docs/power-report.md`: identical to the stored one. It has no band of its own. The Librarian's powers are worth an army 26 to 48% larger, the Canoness's 0 to 10%.
- `docs/tactical-report.md` (30 fights per pair): identical but for the time per battle (37 ms, stored 33). Played battles outside 35-65%: Border clash Canoness 75, Warboss 81, Captain 31, Chaos Lord 18; Warzone Canoness 83, Sorcerer 80, Weirdboy 23; Apocalypse Hospitaller 30, Librarian 67. The quick battle on the same armies: Warzone Weirdboy 66. Played battles wait for the play evening (G3).
- `docs/neutral-report.md` (`-- late`): identical, and decision 0023's account of when each guard and boss falls still holds.
- `docs/balance-report.md`: identical to the stored one. The one faction pair outside 90-110% is still Chaos Space Marines against Orks in the early game (112%), outside since before decision 0007.
- `docs/skirmish-report.md`: the class tables regenerate exactly as stored; the new section follows them.
