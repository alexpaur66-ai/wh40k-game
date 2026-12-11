# 0024: When both sides fall together, the attacker has the field

Date: 2026-12-10

## What was wrong
A blow and the blow struck back land together, so the last unit of each side can die in the same moment: most often a lone hero who kills the last enemy stack and falls to its return blow. The quick battle (`AutoResolver`) gave such a fight to the attacker. The played battle (`TacticalBattle`) gave it to the defender. The same fight ended differently depending on how it was fought, and a played lair fight left a lair that was not purged and had no guards: the next hero to walk in was asked to attack an empty army.

Found by `tests/rules_fuzz.gd`, which plays random whole games through the rules and checks every battle result: about one battle in 150 ended this way.

## Decision
The attacker wins in both kinds of battle. This is what the quick battle has always done, and what `GameState.finish_battle` is written for: a won battle counts even when the winning hero fell in it (decision 0005), so the lair is purged and pays its spoils, its relic waits for the next hero, and a stronghold whose last defender fell changes hands with nobody left to hold it.

`TacticalBattle._survivor()` names the winner; `tests/tactical_tests.gd` (`test_both_sides_falling_together`) holds the rule.

## Also in this pass
- The battlefield's orders column grew past the right edge of the window when a side was automated ("Take command [A]" was too long for it), and cut off the battle log. The button now reads "Take over [A]", the column's labels are a size smaller, and a label can no longer widen the column.
- A stronghold panel that was closed stayed in the window until the frame ended. Opening another panel in that same frame showed the old one's buttons again; pressing Recruit there raised a script error. Only the random-click test (`tests/ui_fuzz.gd`) is fast enough to do that, but it failed one game in six because of it.
- `docs/tactical-report.md` regenerated (30 fights per pair): class averages move by at most three points.
