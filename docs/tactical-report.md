
# Played battles report

Win % of each hero class (row) against the other seven in the Skirmish stages, typical build, each side attacking in half of 20 fights per pair. "Played" is the hex battlefield with the battle AI commanding both sides; "quick" is the quick battle on the same armies. Regenerate with tools/tactical_report.gd.

Read "margin" beside "played". Two battle AIs play the same armies nearly the same way every time, whatever the dice, so one pairing is mostly won or lost outright over its 20 fights, and a class's played win % moves in steps of about 14 points (one of its seven pairings). The margin is the share of its troops' health the winner had left, counted for the class when it won and against it when it lost, averaged over the class's fights: near 0 means its battles are close whoever wins them, far from 0 that they are one-sided (decision 0061).

## Border clash
| class | played | margin | quick |
|---|---|---|---|
| canoness | 64 | -6 | 54 |
| hospitaller | 41 | +2 | 51 |
| captain | 49 | +1 | 46 |
| librarian | 34 | -5 | 54 |
| warboss | 51 | -2 | 37 |
| weirdboy | 59 | +7 | 56 |
| chaos_lord | 46 | -7 | 34 |
| sorcerer | 58 | +13 | 64 |

Played, by faction: Adepta Sororitas 53 (margin -2), Space Marines 42 (margin -2), Orks 55 (margin +3), Chaos Space Marines 52 (margin +3). Pairings won or lost outright: 1 of 56 (each pairing is counted from both sides).

## Warzone
| class | played | margin | quick |
|---|---|---|---|
| canoness | 80 | -3 | 58 |
| hospitaller | 33 | -3 | 37 |
| captain | 54 | -7 | 41 |
| librarian | 27 | -7 | 49 |
| warboss | 51 | -2 | 49 |
| weirdboy | 44 | +0 | 69 |
| chaos_lord | 39 | -10 | 44 |
| sorcerer | 68 | +23 | 68 |

Played, by faction: Adepta Sororitas 57 (margin -3), Space Marines 41 (margin -7), Orks 48 (margin -1), Chaos Space Marines 54 (margin +7). Pairings won or lost outright: 4 of 56 (each pairing is counted from both sides).

## Apocalypse
| class | played | margin | quick |
|---|---|---|---|
| canoness | 37 | -16 | 51 |
| hospitaller | 51 | +11 | 54 |
| captain | 36 | -9 | 50 |
| librarian | 43 | +6 | 56 |
| warboss | 59 | +3 | 41 |
| weirdboy | 61 | +14 | 71 |
| chaos_lord | 53 | -14 | 36 |
| sorcerer | 56 | -3 | 46 |

Played, by faction: Adepta Sororitas 44 (margin -3), Space Marines 40 (margin -2), Orks 60 (margin +9), Chaos Space Marines 55 (margin -9). Pairings won or lost outright: 1 of 56 (each pairing is counted from both sides).

Average length: 8.7 rounds. Average time to resolve one played battle: 172 ms.
