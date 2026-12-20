
# Played battles report

Win % of each hero class (row) against the other seven in the Skirmish stages, typical build, each side attacking in half of 20 fights per pair. "Played" is the hex battlefield with the battle AI commanding both sides; "quick" is the quick battle on the same armies. Regenerate with tools/tactical_report.gd.

Read "margin" beside "played". Two battle AIs play the same armies nearly the same way every time, whatever the dice, so one pairing is mostly won or lost outright over its 20 fights, and a class's played win % moves in steps of about 14 points (one of its seven pairings). The margin is the share of its troops' health the winner had left, counted for the class when it won and against it when it lost, averaged over the class's fights: near 0 means its battles are close whoever wins them, far from 0 that they are one-sided (decision 0061).

## Border clash
| class | played | margin | quick |
|---|---|---|---|
| canoness | 60 | -8 | 54 |
| hospitaller | 34 | -5 | 51 |
| captain | 61 | +9 | 46 |
| librarian | 49 | +3 | 54 |
| warboss | 49 | -6 | 37 |
| weirdboy | 56 | +5 | 56 |
| chaos_lord | 42 | -9 | 34 |
| sorcerer | 51 | +8 | 64 |

Played, by faction: Adepta Sororitas 47 (margin -7), Space Marines 55 (margin +6), Orks 53 (margin -1), Chaos Space Marines 47 (margin -1). Pairings won or lost outright: 0 of 56 (each pairing is counted from both sides).

## Warzone
| class | played | margin | quick |
|---|---|---|---|
| canoness | 73 | -4 | 58 |
| hospitaller | 36 | -3 | 37 |
| captain | 56 | -3 | 41 |
| librarian | 42 | +5 | 49 |
| warboss | 50 | -2 | 49 |
| weirdboy | 49 | +7 | 69 |
| chaos_lord | 31 | -13 | 44 |
| sorcerer | 56 | +11 | 68 |

Played, by faction: Adepta Sororitas 55 (margin -4), Space Marines 49 (margin +1), Orks 50 (margin +3), Chaos Space Marines 44 (margin -1). Pairings won or lost outright: 2 of 56 (each pairing is counted from both sides).

## Apocalypse
| class | played | margin | quick |
|---|---|---|---|
| canoness | 29 | -16 | 51 |
| hospitaller | 48 | +8 | 54 |
| captain | 43 | -6 | 50 |
| librarian | 58 | +10 | 56 |
| warboss | 51 | +1 | 41 |
| weirdboy | 65 | +15 | 71 |
| chaos_lord | 45 | -13 | 36 |
| sorcerer | 64 | +2 | 46 |

Played, by faction: Adepta Sororitas 39 (margin -4), Space Marines 51 (margin +2), Orks 58 (margin +8), Chaos Space Marines 55 (margin -6). Pairings won or lost outright: 1 of 56 (each pairing is counted from both sides).

Average length: 8.3 rounds. Average time to resolve one played battle: 178 ms.
