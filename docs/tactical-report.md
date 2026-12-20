
# Played battles report

Win % of each hero class (row) against the other seven in the Skirmish stages, typical build, each side attacking in half of 20 fights per pair. "Played" is the hex battlefield with the battle AI commanding both sides; "quick" is the quick battle on the same armies. Regenerate with tools/tactical_report.gd.

Read "margin" beside "played". Two battle AIs play the same armies nearly the same way every time, whatever the dice, so one pairing is mostly won or lost outright over its 20 fights, and a class's played win % moves in steps of about 14 points (one of its seven pairings). The margin is the share of its troops' health the winner had left, counted for the class when it won and against it when it lost, averaged over the class's fights: near 0 means its battles are close whoever wins them, far from 0 that they are one-sided (decision 0061).

## Border clash
| class | played | margin | quick |
|---|---|---|---|
| canoness | 66 | -4 | 54 |
| hospitaller | 39 | +0 | 51 |
| captain | 55 | +3 | 46 |
| librarian | 36 | -4 | 54 |
| warboss | 46 | -7 | 37 |
| weirdboy | 64 | +6 | 56 |
| chaos_lord | 47 | -7 | 34 |
| sorcerer | 56 | +13 | 64 |

Played, by faction: Adepta Sororitas 53 (margin -2), Space Marines 46 (margin -1), Orks 55 (margin -1), Chaos Space Marines 52 (margin +3). Pairings won or lost outright: 1 of 56 (each pairing is counted from both sides).

## Warzone
| class | played | margin | quick |
|---|---|---|---|
| canoness | 84 | -2 | 58 |
| hospitaller | 36 | -1 | 37 |
| captain | 51 | -7 | 41 |
| librarian | 26 | -6 | 49 |
| warboss | 64 | +4 | 49 |
| weirdboy | 38 | -4 | 69 |
| chaos_lord | 39 | -10 | 44 |
| sorcerer | 61 | +22 | 68 |

Played, by faction: Adepta Sororitas 60 (margin -2), Space Marines 39 (margin -7), Orks 51 (margin +0), Chaos Space Marines 50 (margin +6). Pairings won or lost outright: 5 of 56 (each pairing is counted from both sides).

## Apocalypse
| class | played | margin | quick |
|---|---|---|---|
| canoness | 41 | -14 | 51 |
| hospitaller | 53 | +10 | 54 |
| captain | 34 | -8 | 50 |
| librarian | 46 | +8 | 56 |
| warboss | 59 | +2 | 41 |
| weirdboy | 61 | +14 | 71 |
| chaos_lord | 54 | -14 | 36 |
| sorcerer | 56 | -3 | 46 |

Played, by faction: Adepta Sororitas 47 (margin -2), Space Marines 40 (margin +0), Orks 60 (margin +8), Chaos Space Marines 55 (margin -9). Pairings won or lost outright: 1 of 56 (each pairing is counted from both sides).

Average length: 8.6 rounds. Average time to resolve one played battle: 132 ms.
