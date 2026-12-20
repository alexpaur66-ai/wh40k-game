# 0062: Cover and ground worth holding

Date: 2026-12-20. Played battles only: the quick battle has no ground and is unchanged (`docs/balance-report.md` is byte for byte the same).

## Why

The battle rethink was offered in three directions. The pick was the third: rebuild the battlefield with cover and objectives now, instead of in later stages. Decisions 0060 and 0061 gave weapons a reach and made lines close; the ground itself still did nothing but block the way, and nothing on the field was worth walking to. Lines of guns still traded fire for over half of the troops' turns.

## What changes

**Cover.** An obstacle on the straight line between a shooter and its target (`TacticalBattle.in_cover`, the two end hexes left out) takes `cover_pct` (50) off the shot, and off the fire that answers it (`cover_mult`, `shot_at`; `range_mult` and `forecast` use them, and a forecast says `"cover"`).
- Flame weapons ignore cover: the trait `ignores_cover` ("Flame weapons") on Seraphim, Dominions and Burna Boyz. So does a sure shot.
- A psyker's free warp blast flies straight like a shot and loses the same share (`blast_cover`). Powers that cost points and blows hand to hand know no cover.
- A field in the open has three to five mirrored pairs of obstacles (was one to three), so there is cover to use.

**Ground worth holding.** `"objectives"` in `data/tactics.json` says how many marked hexes a battle has down the middle column: one in the open, one before a lair, none in a siege (`TacticalBattle.objectives`, `held(side)`). A unit that ends its move on one takes it for its side; the side keeps it until an enemy stands there (a unit a power hurls onto it or raises from the dead on it takes it too, so the holder never keeps the bonus with an enemy on the hex). When a round begins, each objective a side holds gives all its units `hold_pct` (8) more damage for that round (kept on the units as `dmg_pct`, which forecasts and dice both read). Events `"objective"` and `"hold"`; the deploy event lists the objectives.

**The battle AI.**
- A shooter with no full shot from where it stands (nobody in reach, or only troops in cover) weighs a step to where it has one (`_in_reach` now means a clear shot within reach).
- It weighs an objective on the scale of its exchanges (`_ground_worth`: `hold_pct` of its side's strength for `GROUND_ROUNDS` 2 rounds, twice that when it takes it from the enemy): troops closing in stop on it when that costs them no turn, a line that holds still sends a unit onto it, and a shooter walking into reach counts it beside the shot it would have from there.
- A hero its troops can win without, standing where the enemy could take over half its life before its next turn, steps to the nearest safe hex before it spends its turn on a power (`_step_out`). Without it, blades gathering behind cover came within a charge of a Captain who stood casting.

**The screen.** The objective is a ringed hex with a standard in its holder's colour; hovering it says what holding it gives, and the round label's tooltip says who holds what. The forecast over an enemy says "the target is in cover" (also for a warp blast), alone or together with "beyond its weapon's reach". The codex has a page "Cover and ground worth holding" under Rules of war, the battlefield's first hint mentions both, and What's new has the showcase `ground`.

## What was measured

`tools/dev/battle_shape.gd -- brief seeds=3` (144 battles a stage, Border clash / Warzone / Apocalypse):

| | main (0061) | now |
| --- | --- | --- |
| shots, share of troops' turns | 53 / 49 / 42% | 37 / 37 / 33% |
| charges and blows | 25 / 21 / 26% | 36 / 31 / 33% |
| first blow hand to hand, round | 2.9 / 2.1 / 1.4 | 2.1 / 1.5 / 1.4 |
| battles at the round limit | 0 / 0 / 4 | 0 / 0 / 3 |
| shots within the weapon's reach | not recorded | 51 / 51 / 67% |

Played win % by faction with the margin in brackets (tactical report, 20 fights a pairing; Sororitas, Space Marines, Orks, Chaos):

| | Border clash | Warzone | Apocalypse |
| --- | --- | --- | --- |
| cover and holding switched off (measured part-way through the work) | 51 (-11), 31 (-10), 61 (+12), 55 (+9) | 44 (-23), 44 (-3), 59 (+16), 53 (+9) | 40 (-13), 42 (+5), 67 (+14), 51 (-6) |
| as built | 41 (-13), 33 (-4), 64 (+9), 66 (+12) | 41 (-20), 46 (-1), 61 (+14), 56 (+7) | 34 (-14), 40 (+3), 73 (+14), 55 (-5) |

The margins hardly move; pairings won or lost outright fall from 21 / 30 / 20 of 56 to 15 / 18 / 9, so fewer match-ups are decided before they begin. `docs/tactical-report.md` has the full table.

## Tried and dropped

- **Cover that spares the warp blast.** With troops' shots halved behind cover and the heroes' blasts not, the Weirdboy went from 51 to 77% at Border clash and the Sororitas from 51 to 37%.
- **Cover without the flamers' exception.** Sororitas 40% and Orks 71% at Border clash; with it 49% and 61% (measured with three objectives, before the AI contested them).
- **Cover of 33%.** Sororitas 44%, Orks 71% at Border clash (three objectives, no exception for flamers): the share was not the lever.
- **Three objectives in the open.** Orks 74 / 71% at Border clash and Warzone with the AI's guns contesting them, 67 / 70% without. Ground in the middle favours whoever walks forward; one objective keeps that pull and the factions near where they were. The code places up to three (centre, then one near each edge) if the data asks.
- **`hold_pct` 5 with three objectives.** No better (Orks 69 / 72%).
- **Four to seven pairs of obstacles.** Seven battles of 144 at the round limit at Apocalypse instead of two.

## What is still wrong

- Orks win 73% of played battles at Apocalypse (67% with the new rules off, 70% in decision 0061's report) and Sororitas 34%. The margin says the Orks win by +14 either way, but the Sororitas' default line is all guns and loses most from ground that favours closing in.
- The Hospitaller (5-24%) and the Captain remain weak in played battles, the psykers strong: the hero pass by margin that decision 0061 left open.
- Shooters that have a clear shot never give it up for the objective, and nobody defends an objective: a side holds it only until the enemy walks on.
- The AI does not use cover on purpose when it shoots, beyond stepping to a clear line; blades use it through `_fire_on`.
- Lairs and the campaign's guards were not replayed by hand with cover; `tests/rules_fuzz.gd` and the campaign tests pass.

## Tests

`tests/tactical_tests.gd`: `test_cover`, `test_objectives` (38 tests in all); `clear_obstacles` now clears the objectives too, for tests about something else. `tests/ui_ground.gd`, run by `ui_tactical.gd` (alone: `-- only=ground`). `tests/showcase_tests.gd`: `_ground`. `tests/ui_explain.gd`: six pages of rules.
