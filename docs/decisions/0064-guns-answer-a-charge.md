# 0064: Guns answer a charge

Date: 2026-12-20. Played battles only: the quick battle has no ground and is unchanged.

## Why

Decisions 0060 to 0063 gave weapons a reach, cover, line of sight and ground worth holding. Each made the field more worth reading, and each took something from the guns. After 0063 the tactical report had the Orks at 76% of played battles at Apocalypse and the Sororitas, whose line is all guns, at 31%; the Hospitaller, who has no blade of her own to make up for it, won 4-18%.

A new probe, `tools/dev/gun_worth.gd`, says where the damage comes from. On main before this decision (two battles a pairing):

| Sororitas' shooters | turns with an enemy beside them | turns spent shooting | turns spent striking hand to hand | damage from shots, a battle | damage from blows hand to hand |
| --- | --- | --- | --- | --- | --- |
| Border clash | 39% | 32% | 40% | 84 | 203 |
| Warzone | 29% | 41% | 34% | 301 | 409 |
| Apocalypse | 32% | 39% | 27% | 1605 | 1715 |

The first blow hand to hand falls in round 1.3 to 1.9, so a gun line fires once or twice, mostly from beyond its reach or through cover, and is then locked in a fight where it may not shoot and strikes at 75%. Battle Sisters did more harm with their fists than with their bolters. A faction that pays for guns got little for them, and the horde that walks across won: Ork fighters dealt 1.85 damage for each point of health they began with at Border clash, Sororitas shooters 0.84.

The hero pass that 0063 named as the next piece would have treated a symptom. In a probe of six fights a pairing, where she won 2 / 0 / 17%, the Canoness's attack and damage brought the Hospitaller to only 24 / 5 / 36%, and a free heal each round on top of what she has (10 health and 20 a level, to the most wounded stack within two hexes) to 10 / 12 / 29%: her troops lose the fight for the line whoever leads them.

## What changes

**Overwatch.** When an enemy runs in to strike a stack of troops who shoot, the stack fires at it first, before the blow lands (`TacticalBattle.overwatch(u, target, from_cell)`, the share of a shot it fires; 0 when it does not).
- It fires `overwatch_pct` (50%) of its shot; flame weapons, the trait `ignores_cover` (Seraphim, Dominions, Burna Boyz), `overwatch_flame_pct` (100%). The shot is point blank: no reach, cover or sight to count.
- Once a round for each stack (`"overwatched"`, cleared when a round begins).
- Only while no enemy stands next to it when the charger sets off, and not at an enemy that strikes without taking a step: troops locked in a fight have no guns to answer with, as they have none to shoot with.
- Whoever falls on the way in strikes no blow: the charger's blow is rolled from what is left of it. A charger the fire destroys strikes nothing and draws no blow back.
- Then the fight goes on as before: the blow, and the blow back hand to hand at the shooters' 75%. Overwatch does not use up the blow back.
- Heroes have no guns and answer nobody. A hero who guards a stack takes the blow; the stack still fires.
- Blessed shots that set their target burning do so here too. Wards against shooting count against it.
- The event is a `back` marked `"overwatch"` and `"ranged"`, before the `hit`.

On the tabletop a unit that is charged may fire Overwatch at the charger before the charge is made, hitting only on an unmodified 6, and a unit with an enemy in engagement range may not (Goonhammer's "Ruleshammer: The Charge Phase"). That flame weapons hit without a roll, and so are the ones to fear there, is the 8th and 9th edition weapon rule as remembered; it was not checked against a source for this decision. The numbers here are the game's own.

**The forecast and the battle AI.** A forecast of a blow hand to hand says `"overwatch"`, `"ow_min"` and `"ow_max"`, and its damage is that of the charger after a copy of it has taken the middle of that fire as the charger would (`Powers.take`: a shield soaks it first, a reprieve keeps a hero standing). `BattleAI._exchange` counts the fire with the blow back, and a hero will not charge where the fire and the blow back together could fell it. Nothing else in the AI changed: a charger that comes after another finds the stack already engaged, so the scale already prefers it.

**The screen.** The plate over an enemy the acting unit would charge says "Overwatch: it fires first as they come in" with the damage; "Overwatch!" rises over the stack as it fires, and the log says who fired at whom. The codex page "Weapons and their reach" has a paragraph with the data's numbers and the troops that carry flame weapons; the flame weapons' trait says they answer at full strength; the battlefield's first hint mentions it; the showcase `overwatch` ("Guns answer a charge") stages a gun line against a horde from either side.

## What was measured

`tools/dev/battle_shape.gd -- seeds=3` (144 battles a stage, Border clash / Warzone / Apocalypse):

| | decision 0063 | now |
| --- | --- | --- |
| shots, share of troops' turns | 30 / 31 / 30% | 40 / 38 / 39% |
| charges and blows | 39 / 36 / 35% | 30 / 27 / 26% |
| damage from shots (the answer to a charge counted) | 18 / 18 / 26% | 34 / 32 / 39% |
| damage hand to hand | 72 / 69 / 58% | 55 / 56 / 46% |
| first blow hand to hand, round | 1.9 / 1.5 / 1.3 | 2.4 / 1.7 / 1.4 |
| battles at the round limit | 0 / 0 / 5 | 0 / 0 / 2 |

Before decision 0060, 62-75% of the troops' turns were shots; the fight hand to hand is still where most of the damage is done.

`tools/dev/gun_worth.gd` now: Sororitas' shots 203 / 691 / 2506 a battle against 144 / 321 / 1185 for their blows hand to hand; their shooters have an enemy beside them in 23 / 19 / 24% of their turns.

Played win % by faction with the margin in brackets (tactical report, 20 fights a pairing; Sororitas, Space Marines, Orks, Chaos):

| | Border clash | Warzone | Apocalypse |
| --- | --- | --- | --- |
| decision 0063 | 41 (-15), 36 (-3), 64 (+9), 64 (+10) | 40 (-19), 43 (-2), 64 (+14), 56 (+3) | 31 (-14), 43 (+5), 76 (+14), 58 (-4) |
| 50%, flame weapons too | 46 (-12), 36 (-4), 64 (+8), 58 (+9) | 49 (-10), 43 (-1), 56 (+4), 51 (+5) | 39 (-14), 44 (+3), 67 (+13), 60 (-3) |
| 75%, flame weapons too | 47 (-11), 37 (-4), 62 (+6), 58 (+9) | 54 (-8), 46 (-1), 51 (+3), 53 (+4) | 39 (-12), 42 (+3), 66 (+12), 59 (-3) |
| as built: 50%, flame weapons 100% | 52 (-6), 33 (-7), 63 (+6), 52 (+6) | 53 (-8), 43 (-1), 54 (+3), 50 (+4) | 42 (-12), 42 (+2), 65 (+12), 59 (-4) |

The widest gap between two factions goes from 28 / 24 / 45 points to 30 / 11 / 23. Pairings won or lost outright: 3 / 13 / 6 of 56 (8 / 16 / 6). The Hospitaller wins 27 / 19 / 30% (6 / 4 / 18%). 75% bought little over 50%, and half a shot is the easier number to tell a player. A played battle takes 148 ms to resolve where it took 112: every forecast of a charge at a free gun line now counts the fire as well.

## What is still wrong

- The Space Marines win 33% at Border clash, where they have neither flame weapons nor blades, and the Captain 27 / 46 / 33%. The Orks still win 63-65% at Border clash and Apocalypse.
- The Hospitaller is still the weakest class by far. She needs something of her own on the field; the trials above say more healing of the kind she has is not it.
- The Canoness wins 76 / 86 / 54%: with guns that answer, a hero who also strikes hard is worth more.
- The AI does not send a lesser stack in first to draw the fire for a greater one; it only prefers a stack that is already engaged when its turn comes.
- A stack's card says "Struck back" but not that it has fired its answer this round.
- Lairs and sieges were not replayed by hand with the rule.

## Tests

`tests/tactical_tests.gd` `test_overwatch`: the data's numbers, who fires and at what share, the forecast (a shielded charger too) and the AI's scale, the order of the events and the damage inside the forecast, no fire at a second charger or once engaged or at an enemy that takes no step, a new round's answer, a charger destroyed on the way in, a hero. `tests/ui_overwatch.gd` (run by `ui_tactical.gd`, alone with `-- only=overwatch`): the plate's words, one click, the guns first. `tests/showcase_tests.gd` `_overwatch`: the note's numbers are the data's and guns answer a charge in every battle the officers play.
