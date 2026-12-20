
# Played battles report

Win % of each hero class (row) against the other seven in the Skirmish stages, typical build, each side attacking in half of 20 fights per pair. "Played" is the hex battlefield with the battle AI commanding both sides; "quick" is the quick battle on the same armies. Regenerate with tools/tactical_report.gd.

Read "margin" beside "played". Two battle AIs play the same armies nearly the same way every time, whatever the dice, so one pairing is mostly won or lost outright over its 20 fights, and a class's played win % moves in steps of about 14 points (one of its seven pairings). The margin is the share of its troops' health the winner had left, counted for the class when it won and against it when it lost, averaged over the class's fights: near 0 means its battles are close whoever wins them, far from 0 that they are one-sided (decision 0061).

## Border clash
| class | played | margin | quick |
|---|---|---|---|
| canoness | 64 | -5 | 54 |
| hospitaller | 44 | +7 | 51 |
| captain | 45 | -1 | 46 |
| librarian | 37 | -8 | 54 |
| warboss | 47 | -6 | 37 |
| weirdboy | 62 | +5 | 56 |
| chaos_lord | 33 | -12 | 34 |
| sorcerer | 56 | +10 | 64 |

Played, by faction: Adepta Sororitas 54 (margin +1), Space Marines 41 (margin -5), Orks 55 (margin -1), Chaos Space Marines 45 (margin -1). Pairings won or lost outright: 0 of 56 (each pairing is counted from both sides).

## Warzone
| class | played | margin | quick |
|---|---|---|---|
| canoness | 82 | -4 | 58 |
| hospitaller | 50 | +11 | 37 |
| captain | 43 | -15 | 41 |
| librarian | 31 | -2 | 49 |
| warboss | 62 | +3 | 49 |
| weirdboy | 39 | -3 | 69 |
| chaos_lord | 32 | -15 | 44 |
| sorcerer | 62 | +19 | 68 |

Played, by faction: Adepta Sororitas 66 (margin +4), Space Marines 37 (margin -9), Orks 51 (margin +0), Chaos Space Marines 47 (margin +2). Pairings won or lost outright: 7 of 56 (each pairing is counted from both sides).

## Apocalypse
| class | played | margin | quick |
|---|---|---|---|
| canoness | 45 | -13 | 51 |
| hospitaller | 51 | +6 | 54 |
| captain | 34 | -7 | 50 |
| librarian | 46 | +10 | 56 |
| warboss | 56 | -1 | 41 |
| weirdboy | 65 | +14 | 71 |
| chaos_lord | 47 | -15 | 36 |
| sorcerer | 63 | +0 | 46 |

Played, by faction: Adepta Sororitas 48 (margin -4), Space Marines 40 (margin +2), Orks 61 (margin +7), Chaos Space Marines 55 (margin -8). Pairings won or lost outright: 3 of 56 (each pairing is counted from both sides).

Average length: 9.0 rounds. Average time to resolve one played battle: 179 ms.
