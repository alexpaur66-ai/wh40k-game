# 0039: The computer finishes its wars

Date: 2026-12-11

Harden night, piece 2 (no new features). On the large maps the computer did not end its games: on the Sundered Bastions 3 of 8 games between two Normal computers were still going at day 150, each side holding three strongholds.

## Why the march on a home stronghold never came

Four unfinished games were watched turn by turn, with every goal each main hero weighed (days 44 to 66 of one, 100 to 103 of two others, 90 to 92 of a Four Spires game). The main heroes did march on strongholds when nothing else called, but something called every few hexes, and most days it was the same false call. A stronghold that an enemy hero in sight could take within two days gets a defender, and the order to defend (`defend`, 50,000) beats everything else. That order lived only while the enemy hero was in sight. The defender's first step home took the enemy out of its sight, so it planned again without the order, turned back to its earlier goal, saw the enemy again with that step, and so on until its march was spent. A Space Marine captain with an army worth 135,000 paced like that for days, while the Ork warboss he feared (36,000) paced the same way in front of him. One unfinished game had 912 such back-and-forth steps in 81 turns; every game on The Ember Reach had 52 to 143.

So the garrisons that grow each week were not what held the wars up, and neither were the scout or the home watch of decision 0033. The armies were large enough and the far strongholds were known; the main heroes lost their days.

A second, smaller fault showed in the same games: a defender walked home even when it could catch and beat the threatening hero in the field the same day, because the attack (worth the enemy's army and hero) counted for far less than the walls.

## Decision

Two rules in `scripts/core/ai_player.gd`, no new setting:

1. **It remembers what it saw this turn.** Nobody else moves during a player's turn, so an enemy hero seen earlier in the turn is still where it stood when a step takes it out of sight (`_known_foe`). It counts as seen for threats, danger, targets and paths until the turn ends, as a person would remember it. A hero that is no longer where it was seen (it retreated from a fight) is forgotten, and nothing is kept from one turn to the next: the memory of enemies between turns that decision 0033 tried and removed stays out.
2. **The hero told to hold a stronghold may strike the hero that threatens it**, when it can catch and beat it (the enemy-hero targets, with the usual `min_safe` forecast). That attack is then worth as much as the walls (`defend`), and the nearer of the two wins.

## Measured

`tools/map_report.gd`, Normal against Normal, 8 games per line-up, stopped at day 150, the same games before and after:

| Map, line-up | Before (main 385867a) | After |
|---|---|---|
| The Ash Crossing, one against one | 8 of 8, day 18 on average (15 to 22) | 8 of 8, day 17 (15 to 21) |
| The Ember Reach, one against one | 8 of 8, day 18 (15 to 22) | 8 of 8, day 20 (16 to 27) |
| The Sundered Bastions, one against one | 5 of 8, day 44 (19 to 64), 3 still going at day 150 | 8 of 8, day 49 (29 to 80) |
| The Four Spires, two against two | 7 of 8, day 37 (17 to 84), 1 still going | 8 of 8, day 24 (19 to 34) |
| The Four Spires, everyone alone | 8 of 8, day 62 (35 to 103) | 8 of 8, day 49 (24 to 118) |

The tool now clears the forecast cache before each game, so these rows no longer depend on the games played before them in the same process; both columns were made that way. On The Ember Reach `tools/ai_report.gd` (32 games, Normal against Normal) went from day 29 on average to day 19, and the first player's wins from 25 of 32 to 19; the 8 games above are 2 days slower on average, within what 8 games can tell.

Back-and-forth steps (a hero stepping A, B, A, B in one turn): one Sundered Bastions game 912 before, 0 after; four Ember Reach games 52, 52, 79 and 143 before, 0 after; a Four Spires game 373 before, 1 after (a hero stepped out of the gate to make room, back in from danger, and out again).

`tools/ai_duel.gd` on The Ember Reach, the new rules against the old (the old kept as a level in a scratch copy), same dice, both seats:

| | Wins |
|---|---|
| New Normal against old Normal, 128 games | 91 to 37 |
| New Hard against old Hard, 128 games | 78 to 50 |

The pacing cost every game, not only the long ones: a hero that loses a day is a hero that arrives late.

`tools/campaign/computer_report.gd` (12 campaigns, 84 chapters, two Normal computers): every chapter still ends by day 120, half of them by day 18 (19 before), the longest on day 74 (54 before). The story objective was completed in 22 of 72 chapters (26 before), because chapters end sooner; the guards' relics taken fell from 178 of 384 to 150.

To watch: in `docs/ai-report.md` the Orks won 2 of their 12 games against other factions (6 before). In the duels the new rules won as the Orks about as often as with any other faction, so this is about how the Orks fare against computers that no longer lose their days, and it is for the balance work to measure, not something changed here.

## Tried and dropped

- **Rule 1 alone:** 7 of 8 Sundered Bastions games decided, on days 32 to 133.
- **A far stronghold worth more to a large army:** the march over for a look at a stronghold out of sight was worth `scout_town` (6,000), less than a grown lair or an enemy-held site late in a game. Worth a tenth of the army when that is more: with both rules above, 8 of 8 decided as well, but two games took 91 and 110 days instead of 74 and 80. Not kept.

## The scout and the home watch

Decision 0033 asked to measure them again on a map with two strongholds a side. Watching the games pointed at the lost days, not at finding the enemy or guarding home, so they were not built again.

## The 120 Gretchin

`tests/ai_smoke.gd` once staged a computer Ork hero with 120 Gretchin beside a person's Canoness, and about one run in four the Ork fought a refinery's guards instead (PR 50 has staged it beyond doubt since). The old staging was played headless over 40 seeds: the Canoness's army (18 Battle Sisters, 3 Seraphim) is worth 2,190 and the Gretchin 1,800, and the forecast gave the Orks a win in 67 to 100 percent of fights, with a living hero in 44 to 100 percent and the loss of 55 to 82 percent of the Gretchin. The Ork attacked her in 38 of 40 games. In the other 2 its forecast was 44 and 56 percent, under the Orks' bar of 60 (`min_safe` with their temper), so it took the manufactorum three hexes away and then cleared the refinery's guards, a fight its forecast allowed. That is a sound choice, so nothing changed.

## Tests

`tests/ai_tests.gd`: `test_remembers_what_it_saw_this_turn`, `test_strikes_the_threat`, and every whole game the tests play now fails if a hero walks back and forth between two hexes more than twice. On main 385867a these fail 11 checks (13 to 464 such steps per game); with the rules all pass.
