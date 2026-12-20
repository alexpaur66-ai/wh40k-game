# 0067: Teleport strike and indirect fire

Date: 2026-12-20. Played battles only: the quick battle has no ground and is unchanged.

## Why

The complaint the battlefield rebuild answers was two things: every fight looked the same because everyone shot, and the units were hard to tell apart. Decisions 0060 to 0066 gave the ground and the guns rules; they did little for the second half. Of the 32 units the four factions field, 12 had no rule of their own on the battlefield (Scouts, Terminators, Boyz, Nobz, Chaos Space Marines, Possessed, Paragon Warsuits, Assault Intercessors, Hellblasters, Meganobz, Havocs, Chosen), and 10 more had only the one their whole faction shares (the Sisters' last blow, a vehicle's wreck). A stack of Terminators was a slower, tougher stack of Boyz.

This is the first piece of a pass that gives such units what the setting gives them, two or three at a time, each one a new thing to do on the field rather than a number. It begins with two that use the ground of decisions 0062 and 0063.

## What changes

**Teleport strike** (trait `teleport`: Terminators). Once a battle, instead of walking, the stack vanishes and appears on any free hex at least `"keep"` hexes (3) from every living enemy (`TacticalBattle.teleport_cells(u)`; the order `{"type": "teleport", "to": cell}`).
- It takes the stack's turn. The enemy has a round to answer before it strikes.
- A stack an enemy stands next to cannot teleport away.
- A stack that lands on an objective takes it.
- It is told as a `move` event marked `"teleport": true` whose path is the one hex it appears on, so replays and the tests that follow events need no new kind of event.

**Indirect fire** (trait `indirect`: the Exorcist). The stack may fire at an enemy that a wreck or a ruin hides from it (`TacticalBattle.aims(u, from, to)`; `sees` is unchanged for everybody else).
- Such a shot keeps `"pct"` percent (50) of its strength, and what its weapon's reach leaves of that (`shot_at`). The cover of the obstacle is not counted a second time.
- Troops that cannot see the Exorcist cannot fire back at it. In the open it fires and is answered like any gun.
- The forecast says `"indirect": true`, and so does the `hit` event.

On the tabletop, in the 10th edition: the Exorcist missile launcher and the Exorcist conflagration rockets carry the ability Indirect Fire (Wahapedia, Adepta Sororitas, Exorcist: https://wahapedia.ru/wh40k10ed/factions/adepta-sororitas/Exorcist). The Terminator Squad has the core ability Deep Strike and the Teleport Homer, with which it is set up once a battle near a token placed before the battle and away from the enemy's models (https://www.40k.app/factions/space-marines/units/terminator-squad). The game's distances and percentages are its own.

**The battle AI.** Troops with teleporters and no good blow from where they stand look for the hex from which their best blow next turn is worth most: a charge where the walk is long enough, less the blow back and the fire that answers a charge (`BattleAI._teleport_in`). They go only where the enemy could take less than `TELEPORT_RISK` (a fifth) of their strength before they strike, and only for a blow that takes at least `TELEPORT_BITE` (a quarter) of its target's health; otherwise they walk and keep the teleport. A side that holds its line does not send them. An Exorcist needs no new rule: it reads the forecast, fires blind when that is the best shot it has, and steps to a clear line when a full shot is worth the walk (`_step_to_reach`, decision 0060).

**The screen.** On the turn of a stack that may teleport, every hex it may appear on beyond its walk carries a small blue mark. Hovering one plans "Teleport strike: they vanish and appear here; once a battle, it takes their turn", lights the hex and draws a dashed line to it; a click sends them, in a crack of cold light at both ends, with the map powers' teleport sound. The line under the field says so on their turn. Over an enemy the Exorcist cannot see, the plate says "50%: indirect fire at troops it cannot see" and "No fire in return: it does not see them", and "Indirect fire" rises over the Exorcist as it shoots. Both traits are named on the units' cards and on their codex pages.

**A bug in the picture of the field, found on the way.** The cut-out wrecks, craters and ruins on the right half of the field are drawn mirrored (decision 0027), and the mirrored ones were drawn one picture's width to the right of their hex: a wreck that blocked the view stood, on the screen, on the hex beside the one that blocked. The rules were right and the picture was wrong, since the cut-outs were introduced. They now stand on their hexes (`TacticalScene._paint_obstacle`).

**Words.** The codex has a ninth page of the rules of war, "Teleporters and indirect fire", with both rules and the data's numbers. The battlefield's hint has a sentence. The showcase "Teleport strike and indirect fire" (build 2026-12-21) stages a Captain with twelve Terminators against a Chaos line with Havocs at its back, or a Canoness with three Exorcists against Space Marines whose Terminators will teleport at her.

`tests/run_tests.gd` `test_core_assets_load` now looks for a sound as `Audio` does, as a WAV and then as an OGG: the teleport's sound is one of the power sounds, which are OGG (decision 0048).

## What was measured

Played win % with the margin in brackets (tactical report, 20 fights a pairing), Border clash / Warzone / Apocalypse. Border clash has no Terminators and no Exorcists and does not move.

| | before (decision 0066) | now |
|---|---|---|
| Captain | 45 (-1) / 41 (-14) / 35 (-6) | 45 (-1) / 42 (-15) / 36 (-6) |
| Librarian | 37 (-8) / 32 (-1) / 51 (+12) | 37 (-8) / 32 (-1) / 49 (+12) |
| Canoness | 64 (-5) / 82 (-4) / 42 (-14) | 64 (-5) / 82 (-4) / 46 (-13) |
| Hospitaller | 44 (+7) / 49 (+10) / 50 (+7) | 44 (+7) / 51 (+11) / 49 (+5) |
| Space Marines | 41 / 37 / 43 | 41 / 37 / 43 |
| Adepta Sororitas | 54 / 66 / 46 | 54 / 67 / 48 |
| Orks | 55 / 51 / 61 | 55 / 51 / 61 |
| Chaos Space Marines | 45 / 47 / 56 | 45 / 47 / 55 |
| pairings won or lost outright, of 56 | 0 / 7 / 3 | 0 / 7 / 3 |
| average length | 8.9 rounds | 8.9 rounds |

Nothing moves by as much as one pairing (14 points of a class's row). The Canoness's four points at Apocalypse and the Librarian's two are the Exorcists: with indirect fire alone (20 fights a pairing) they win two or three fights more against him.

Probes of ten fights a pairing, the Captain's and the Librarian's rows at Warzone and Apocalypse (36 and 44, 30 and 46 before). In all of them the landing's danger was still counted with the mistake described below:

| trial | Captain | Librarian |
|---|---|---|
| indirect fire alone | - / 41 | - / 43 |
| teleport alone, the AI lands wherever the next blow is best | 41 / 41 | 30 / 37 |
| the same, landing at least 2 hexes away instead of 3 | 41 / 41 | 30 / 37 |
| teleport alone, only where the enemy takes less than 35% of them first | 41 / 41 | 30 / 39 |
| teleport alone, less than 20% | 40 / 44 | 30 / 40 |
| **both rules, less than 20% and a blow worth a quarter of its target (built)** | 43 / 41 | 30 / 40 |

**The landing's danger, counted rightly.** The trials above weighed a landing hex with `BattleAI._standing_risk`, which takes off an enemy gun's fire what the unit's own answering fire does to that gun. Terminators have no guns, so the fire they would stand under was counted too low and they passed the limit on hexes where the guns took far more than a fifth of them (found in review of the pull request). `_teleport_in` now counts that fire in full for troops without guns. The tactical report with the mistake had the Librarian at 46 at Apocalypse and the Space Marines at 40; without it they stand at 49 and 43, where the teleport costs the Librarian nothing, and the Captain at 42 and 36. The same answering fire is still counted for blades that step onto an objective (decision 0062): with it left out there as well (a second run of the whole report) the Space Marines stood at 36 and 40 against 37 and 43, so that is left as it was measured.

So in the computer's hands the teleport is worth a point or two to the Captain, whose Terminators are a third of his army at Warzone, and nothing either way to the Librarian. Without the limits it cost him a pairing's worth of fights: the stack landed alone in front of the whole enemy line, which had a round at it. Indirect fire is worth two to four points to the Sisters at Apocalypse, the only stage with Exorcists. The rules are here for what a person does with them; the computer uses them so that a person meets them from the other side, and it was held to using them where they do not lose it battles.

## Still wrong

- The Space Marines are still the weakest faction at Warzone and Apocalypse (37 and 43) and this piece does not help them: the Exorcist's new shot is paid by whoever faces the Sisters, and the computer gains almost nothing from its Terminators' teleport.
- `BattleAI._standing_risk` still credits blades with answering fire when they weigh a step onto an objective. It is wrong in the same way the teleport's landing was; putting it right is a small retune of decision 0062's ground and wants its own measuring.
- The computer uses the teleport cautiously and seldom late in a battle, where a person will use it best: onto guns left alone when the enemy's blades have come forward, or onto the objective.
- Teleporting next to nobody is all the rule allows. Landing beside a friendly stack, or being pulled back out of a fight, is not in it.
- Twenty units still have nothing of their own. Next candidates, to be checked against their datasheets first: Hellblasters (supercharged plasma that harms the firer), Scouts (deployed forward), Havocs and Retributors (heavy weapons), Nobz and Meganobz, Possessed, Chosen.
- Lairs and sieges were not replayed by hand with either rule. In a siege the wall is cover, not something tall, so indirect fire changes nothing there.

## Tests

`tests/tactical_tests.gd` `test_teleport_strike` (the hexes, the refusals, once a battle, not out of a fight, an objective taken, the AI's teleport and the lawful order after it, and the AI's Terminators walking where every landing lies under too many guns) and `test_indirect_fire` (in the open, behind a ruin, the forecast, no fire back, the other guns still blind, the event, the AI's lawful order). `tests/ui_teleport.gd`, run by `ui_tactical.gd` (alone: `-- only=teleport`), plays both on the real screen. `tests/showcase_tests.gd` `_teleport`; `tests/ui_explain.gd` reads the codex page.
