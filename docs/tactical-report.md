
# Played battles report

Win % of each hero class (row) against the other seven in the Skirmish stages, typical build, each side attacking in half of 20 fights per pair. "Played" is the hex battlefield with the battle AI commanding both sides; "quick" is the quick battle on the same armies. Regenerate with tools/tactical_report.gd.

Read "margin" beside "played". Two battle AIs play the same armies nearly the same way every time, whatever the dice, so one pairing is mostly won or lost outright over its 20 fights, and a class's played win % moves in steps of about 14 points (one of its seven pairings). The margin is the share of its troops' health the winner had left, counted for the class when it won and against it when it lost, averaged over the class's fights: near 0 means its battles are close whoever wins them, far from 0 that they are one-sided (decision 0061).

## Border clash
| class | played | margin | quick |
|---|---|---|---|
| canoness | 75 | -1 | 54 |
| hospitaller | 6 | -25 | 51 |
| captain | 35 | -5 | 46 |
| librarian | 31 | -2 | 54 |
| warboss | 65 | +7 | 37 |
| weirdboy | 62 | +10 | 56 |
| chaos_lord | 65 | -1 | 34 |
| sorcerer | 67 | +24 | 64 |

Played, by faction: Adepta Sororitas 41 (margin -13), Space Marines 33 (margin -4), Orks 64 (margin +9), Chaos Space Marines 66 (margin +12). Pairings won or lost outright: 15 of 56 (each pairing is counted from both sides).

## Warzone
| class | played | margin | quick |
|---|---|---|---|
| canoness | 76 | -10 | 58 |
| hospitaller | 5 | -30 | 37 |
| captain | 54 | -6 | 41 |
| librarian | 37 | +5 | 49 |
| warboss | 65 | +10 | 49 |
| weirdboy | 56 | +18 | 69 |
| chaos_lord | 36 | -20 | 44 |
| sorcerer | 75 | +34 | 68 |

Played, by faction: Adepta Sororitas 41 (margin -20), Space Marines 46 (margin -1), Orks 61 (margin +14), Chaos Space Marines 56 (margin +7). Pairings won or lost outright: 18 of 56 (each pairing is counted from both sides).

## Apocalypse
| class | played | margin | quick |
|---|---|---|---|
| canoness | 44 | -10 | 51 |
| hospitaller | 24 | -18 | 54 |
| captain | 31 | -8 | 50 |
| librarian | 49 | +14 | 56 |
| warboss | 69 | +6 | 41 |
| weirdboy | 76 | +22 | 71 |
| chaos_lord | 52 | -12 | 36 |
| sorcerer | 58 | +2 | 46 |

Played, by faction: Adepta Sororitas 34 (margin -14), Space Marines 40 (margin +3), Orks 73 (margin +14), Chaos Space Marines 55 (margin -5). Pairings won or lost outright: 9 of 56 (each pairing is counted from both sides).

Average length: 9.0 rounds. Average time to resolve one played battle: 114 ms.
