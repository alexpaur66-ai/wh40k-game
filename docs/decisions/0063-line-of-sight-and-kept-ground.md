# 0063: Line of sight, and troops that keep their ground

Date: 2026-12-20. Played battles only: the quick battle has no ground and is unchanged.

## Why

Decision 0062 built the first part of the battlefield rebuild: cover and one objective. The pick behind it named three things at once, cover, line of sight and objectives. Sight was left out until the battle AI could be shown to cope with it, and 0062 listed two gaps in how the AI used the objective: shooters with a clear shot never gave it up for the ground, and nobody stayed on ground it held.

## What changes

**Line of sight.** `"tall"` in `data/tactics.json` lists the obstacles too tall to see past: a wreck and a ruin. One of them on the straight line between two hexes (the end hexes left out, as for cover) hides each from the other (`TacticalBattle.sees`, `blocker` for the hex in the way, `seen_from` for the enemies a unit sees).
- No shot flies past it: `shot_at` is 0, the `shoot` order is refused ("It cannot see that enemy from there."), `fire_cells` leaves out hexes without a line, and a forecast says `"hidden"`. Nothing answers a shot that cannot be fired. A sure shot and flame weapons need the line too.
- A psyker's free warp blast can only be aimed at an enemy in sight (`power_targets`); with nobody in sight the power says "No enemy in sight.". Powers that cost points and blows hand to hand do not need a line, as with cover.
- Hexes next to each other always see each other.
- Rubble, craters and bones stay cover. A siege's wall stays cover as well: its defenders fire from the battlements. That last choice was not measured.
- `_span` and `_roll` give no damage at all for a multiplier of 0 (they used to give at least 1), so the AI counts nothing for a gun that cannot see.
- A hero who guards a stack steps in front of it where it stands: a shot aimed at the stack is resolved by the stack's hex (reach, cover, sight), as the forecast says, and the guard's answering fire flies from there. Before, the shot was measured to wherever the hero stood, so a guard behind a wreck would have turned a full shot into a scratch.

**The battle AI.**
- It aims shots and the free blast only at what it sees, so it gives no order the rules refuse.
- A shooter or a psyker that sees no enemy walks toward the hex it can reach soonest from which it sees one, never next to an enemy (`_step_to_sight`); a hero its troops can win without only steps where it is safe to stand.
- Troops give up a blow or a shot worth less than free ground for the ground (`_ground_worth` against the best exchange, less what standing there costs over here), and a blow or a shot delivered from an objective counts the ground beside it.
- Troops on an objective their side holds, with no good blow to give, stay on it while an enemy could walk onto it next turn (`_ground_at_stake`), unless the battle has gone quiet.

**The screen.** Hovering an enemy the acting unit cannot see draws a red dashed line that stops at the obstacle in the way, rings that hex, and shows a plate "Out of sight" with what hides it; a click says the same in the log and gives no order. Hovering a wreck or a ruin says it blocks the way and the view. A psyker's blast rings only the enemies it sees. The codex page "Cover and ground worth holding" has a paragraph on what is too tall to see past (named from the data), the battlefield's first hint mentions it, and the showcase `ground` has a line on it.

## What was measured

`tools/dev/battle_shape.gd -- brief seeds=3` (144 battles a stage, Border clash / Warzone / Apocalypse):

| | decision 0062 | now |
| --- | --- | --- |
| shots, share of troops' turns | 37 / 37 / 33% | 30 / 31 / 30% |
| charges and blows | 36 / 31 / 33% | 39 / 36 / 35% |
| first blow hand to hand, round | 2.1 / 1.5 / 1.4 | 1.9 / 1.5 / 1.3 |
| battles at the round limit | 0 / 0 / 3 | 0 / 0 / 5 |
| shots within the weapon's reach | 51 / 51 / 67% | 54 / 56 / 68% |

Played win % by faction with the margin in brackets (tactical report, 20 fights a pairing; Sororitas, Space Marines, Orks, Chaos):

| | Border clash | Warzone | Apocalypse |
| --- | --- | --- | --- |
| decision 0062 | 41 (-13), 33 (-4), 64 (+9), 66 (+12) | 41 (-20), 46 (-1), 61 (+14), 56 (+7) | 34 (-14), 40 (+3), 73 (+14), 55 (-5) |
| sight alone, before the AI's new use of ground | 38 (-15), 38 (-1), 65 (+9), 63 (+10) | 39 (-20), 47 (+0), 62 (+13), 56 (+7) | 29 (-17), 39 (+4), 72 (+15), 60 (-3) |
| as built | 41 (-15), 36 (-3), 64 (+9), 64 (+10) | 40 (-19), 43 (-2), 64 (+14), 56 (+3) | 31 (-14), 43 (+5), 76 (+14), 58 (-4) |

Sight by itself cost the Sororitas, whose line is all guns, three to five points; guns that go for the ground give most of that back. The factions end within three points of where 0062 left them, and pairings won or lost outright fall from 15 / 18 / 9 of 56 to 8 / 16 / 6. A played battle takes as long to resolve as before (113 ms). `docs/tactical-report.md` has the full table.

The five battles at the round limit at Apocalypse are four of a Hospitaller's host against a lone Captain (its Battle Sisters, locked hand to hand with him, brace every round) and one duel of two heroes. None is a line of guns waiting behind a wreck: the three of 0062 were of the same two kinds.

## What is still wrong

- Orks win 76% of played battles at Apocalypse and Sororitas 31%. Ground that rewards walking forward and wrecks that stop bullets both favour blades; the margins say the Orks win by +14 as before.
- The Hospitaller (4-18%) and the Captain remain weak in played battles and the psykers strong: the hero pass by margin is still open, and the stalls above belong to it.
- A person tells a tall obstacle from a low one by its picture and by hovering it; nothing marks it otherwise.
- The AI's heroes never take an objective, though the rules let a hero do it.
- Lairs, whose obstacles include ruins, were not replayed by hand with line of sight.

## Tests

`tests/tactical_tests.gd`: `test_line_of_sight` (the data's tall kinds, a wreck against rubble and a wall, the refused order, the forecast, flamers on the move, a guarded stack whose guard stands behind a wreck, the warp blast, the AI's lawful orders and its step to sight) and `test_ai_and_the_ground` (a shot given up for free ground, ground at stake). `tests/ui_ground.gd` (run by `ui_tactical.gd`, alone with `-- only=ground`): cover behind rubble, then the same enemy behind a wreck. `tests/showcase_tests.gd` `_ground`: the note names the obstacles the data calls tall.
