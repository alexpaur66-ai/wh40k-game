
# Played battles report

Win % of each hero class (row) against the other seven in the Skirmish stages, typical build, each side attacking in half of 20 fights per pair. "Played" is the hex battlefield with the battle AI commanding both sides; "quick" is the quick battle on the same armies. Regenerate with tools/tactical_report.gd.

Read "margin" beside "played". Two battle AIs play the same armies nearly the same way every time, whatever the dice, so one pairing is mostly won or lost outright over its 20 fights, and a class's played win % moves in steps of about 14 points (one of its seven pairings). The margin is the share of its troops' health the winner had left, counted for the class when it won and against it when it lost, averaged over the class's fights: near 0 means its battles are close whoever wins them, far from 0 that they are one-sided (decision 0061).

## Border clash
| class | played | margin | quick |
|---|---|---|---|
| canoness | 91 | +0 | 54 |
| hospitaller | 6 | -26 | 51 |
| captain | 24 | -21 | 46 |
| librarian | 43 | +5 | 54 |
| warboss | 71 | +3 | 37 |
| weirdboy | 56 | +25 | 56 |
| chaos_lord | 33 | -15 | 34 |
| sorcerer | 85 | +35 | 64 |

Played, by faction: Adepta Sororitas 49 (margin -13), Space Marines 34 (margin -8), Orks 64 (margin +14), Chaos Space Marines 59 (margin +10). Pairings won or lost outright: 26 of 56 (each pairing is counted from both sides).

## Warzone
| class | played | margin | quick |
|---|---|---|---|
| canoness | 79 | -11 | 58 |
| hospitaller | 8 | -30 | 37 |
| captain | 41 | -25 | 41 |
| librarian | 49 | +21 | 49 |
| warboss | 64 | +16 | 49 |
| weirdboy | 46 | +13 | 69 |
| chaos_lord | 35 | -26 | 44 |
| sorcerer | 74 | +41 | 68 |

Played, by faction: Adepta Sororitas 44 (margin -21), Space Marines 45 (margin -2), Orks 55 (margin +15), Chaos Space Marines 55 (margin +8). Pairings won or lost outright: 31 of 56 (each pairing is counted from both sides).

## Apocalypse
| class | played | margin | quick |
|---|---|---|---|
| canoness | 50 | -7 | 51 |
| hospitaller | 33 | -13 | 54 |
| captain | 16 | -17 | 50 |
| librarian | 54 | +17 | 56 |
| warboss | 75 | +8 | 41 |
| weirdboy | 66 | +22 | 71 |
| chaos_lord | 41 | -17 | 36 |
| sorcerer | 60 | +6 | 46 |

Played, by faction: Adepta Sororitas 42 (margin -10), Space Marines 35 (margin +0), Orks 71 (margin +15), Chaos Space Marines 51 (margin -6). Pairings won or lost outright: 20 of 56 (each pairing is counted from both sides).

Average length: 9.4 rounds. Average time to resolve one played battle: 106 ms.
