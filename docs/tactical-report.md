
# Played battles report

Win % of each hero class (row) against the other seven in the Skirmish stages, typical build, each side attacking in half of 20 fights per pair. "Played" is the hex battlefield with the battle AI commanding both sides; "quick" is the quick battle on the same armies. Regenerate with tools/tactical_report.gd.

Read "margin" beside "played". Two battle AIs play the same armies nearly the same way every time, whatever the dice, so one pairing is mostly won or lost outright over its 20 fights, and a class's played win % moves in steps of about 14 points (one of its seven pairings). The margin is the share of its troops' health the winner had left, counted for the class when it won and against it when it lost, averaged over the class's fights: near 0 means its battles are close whoever wins them, far from 0 that they are one-sided (decision 0061).

## Border clash
| class | played | margin | quick |
|---|---|---|---|
| canoness | 64 | -6 | 54 |
| hospitaller | 39 | +1 | 51 |
| captain | 49 | +1 | 46 |
| librarian | 34 | -5 | 54 |
| warboss | 54 | -4 | 37 |
| weirdboy | 62 | +7 | 56 |
| chaos_lord | 46 | -9 | 34 |
| sorcerer | 54 | +11 | 64 |

Played, by faction: Adepta Sororitas 52 (margin -3), Space Marines 42 (margin -2), Orks 58 (margin +2), Chaos Space Marines 50 (margin +1). Pairings won or lost outright: 0 of 56 (each pairing is counted from both sides).

## Warzone
| class | played | margin | quick |
|---|---|---|---|
| canoness | 78 | -4 | 58 |
| hospitaller | 35 | -1 | 37 |
| captain | 51 | -8 | 41 |
| librarian | 23 | -9 | 49 |
| warboss | 61 | +0 | 49 |
| weirdboy | 53 | +10 | 69 |
| chaos_lord | 36 | -13 | 44 |
| sorcerer | 62 | +19 | 68 |

Played, by faction: Adepta Sororitas 57 (margin -3), Space Marines 37 (margin -9), Orks 57 (margin +5), Chaos Space Marines 49 (margin +3). Pairings won or lost outright: 3 of 56 (each pairing is counted from both sides).

## Apocalypse
| class | played | margin | quick |
|---|---|---|---|
| canoness | 34 | -16 | 51 |
| hospitaller | 51 | +11 | 54 |
| captain | 35 | -8 | 50 |
| librarian | 41 | +5 | 56 |
| warboss | 53 | +3 | 41 |
| weirdboy | 61 | +15 | 71 |
| chaos_lord | 54 | -12 | 36 |
| sorcerer | 60 | +0 | 46 |

Played, by faction: Adepta Sororitas 43 (margin -3), Space Marines 38 (margin -2), Orks 57 (margin +9), Chaos Space Marines 57 (margin -6). Pairings won or lost outright: 1 of 56 (each pairing is counted from both sides).

Average length: 8.6 rounds. Average time to resolve one played battle: 173 ms.
