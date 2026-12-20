
# Played battles report

Win % of each hero class (row) against the other seven in the Skirmish stages, typical build, each side attacking in half of 20 fights per pair. "Played" is the hex battlefield with the battle AI commanding both sides; "quick" is the quick battle on the same armies. Regenerate with tools/tactical_report.gd.

Read "margin" beside "played". Two battle AIs play the same armies nearly the same way every time, whatever the dice, so one pairing is mostly won or lost outright over its 20 fights, and a class's played win % moves in steps of about 14 points (one of its seven pairings). The margin is the share of its troops' health the winner had left, counted for the class when it won and against it when it lost, averaged over the class's fights: near 0 means its battles are close whoever wins them, far from 0 that they are one-sided (decision 0061).

## Border clash
| class | played | margin | quick |
|---|---|---|---|
| canoness | 69 | -2 | 54 |
| hospitaller | 54 | +16 | 51 |
| captain | 19 | -17 | 46 |
| librarian | 34 | -10 | 54 |
| warboss | 58 | -2 | 37 |
| weirdboy | 66 | +9 | 56 |
| chaos_lord | 41 | -9 | 34 |
| sorcerer | 56 | +12 | 64 |

Played, by faction: Adepta Sororitas 62 (margin +7), Space Marines 27 (margin -14), Orks 62 (margin +4), Chaos Space Marines 49 (margin +2). Pairings won or lost outright: 3 of 56 (each pairing is counted from both sides).

## Warzone
| class | played | margin | quick |
|---|---|---|---|
| canoness | 82 | -4 | 58 |
| hospitaller | 49 | +11 | 37 |
| captain | 36 | -15 | 41 |
| librarian | 36 | +0 | 49 |
| warboss | 66 | +4 | 49 |
| weirdboy | 40 | -3 | 69 |
| chaos_lord | 34 | -15 | 44 |
| sorcerer | 61 | +20 | 68 |

Played, by faction: Adepta Sororitas 66 (margin +4), Space Marines 36 (margin -8), Orks 53 (margin +1), Chaos Space Marines 48 (margin +3). Pairings won or lost outright: 8 of 56 (each pairing is counted from both sides).

## Apocalypse
| class | played | margin | quick |
|---|---|---|---|
| canoness | 45 | -13 | 51 |
| hospitaller | 58 | +12 | 54 |
| captain | 31 | -12 | 50 |
| librarian | 45 | +9 | 56 |
| warboss | 58 | +4 | 41 |
| weirdboy | 64 | +14 | 71 |
| chaos_lord | 51 | -15 | 36 |
| sorcerer | 64 | +1 | 46 |

Played, by faction: Adepta Sororitas 52 (margin -1), Space Marines 38 (margin -2), Orks 61 (margin +9), Chaos Space Marines 58 (margin -7). Pairings won or lost outright: 3 of 56 (each pairing is counted from both sides).

Average length: 9.2 rounds. Average time to resolve one played battle: 129 ms.
