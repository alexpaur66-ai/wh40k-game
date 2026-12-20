
# Played battles report

Win % of each hero class (row) against the other seven in the Skirmish stages, typical build, each side attacking in half of 20 fights per pair. "Played" is the hex battlefield with the battle AI commanding both sides; "quick" is the quick battle on the same armies. Regenerate with tools/tactical_report.gd.

Read "margin" beside "played". Two battle AIs play the same armies nearly the same way every time, whatever the dice, so one pairing is mostly won or lost outright over its 20 fights, and a class's played win % moves in steps of about 14 points (one of its seven pairings). The margin is the share of its troops' health the winner had left, counted for the class when it won and against it when it lost, averaged over the class's fights: near 0 means its battles are close whoever wins them, far from 0 that they are one-sided (decision 0061).

## Border clash
| class | played | margin | quick |
|---|---|---|---|
| canoness | 64 | -9 | 54 |
| hospitaller | 52 | +13 | 51 |
| captain | 59 | +6 | 46 |
| librarian | 39 | -3 | 54 |
| warboss | 47 | -7 | 37 |
| weirdboy | 53 | +2 | 56 |
| chaos_lord | 42 | -10 | 34 |
| sorcerer | 49 | +5 | 64 |

Played, by faction: Adepta Sororitas 58 (margin +2), Space Marines 49 (margin +2), Orks 50 (margin -3), Chaos Space Marines 46 (margin -3). Pairings won or lost outright: 0 of 56 (each pairing is counted from both sides).

## Warzone
| class | played | margin | quick |
|---|---|---|---|
| canoness | 69 | -5 | 58 |
| hospitaller | 45 | +3 | 37 |
| captain | 54 | -4 | 41 |
| librarian | 41 | +4 | 49 |
| warboss | 46 | -3 | 49 |
| weirdboy | 49 | +6 | 69 |
| chaos_lord | 26 | -14 | 44 |
| sorcerer | 54 | +9 | 68 |

Played, by faction: Adepta Sororitas 57 (margin -1), Space Marines 48 (margin +0), Orks 48 (margin +2), Chaos Space Marines 40 (margin -3). Pairings won or lost outright: 3 of 56 (each pairing is counted from both sides).

## Apocalypse
| class | played | margin | quick |
|---|---|---|---|
| canoness | 31 | -16 | 51 |
| hospitaller | 56 | +13 | 54 |
| captain | 41 | -7 | 50 |
| librarian | 56 | +10 | 56 |
| warboss | 46 | -2 | 41 |
| weirdboy | 63 | +13 | 71 |
| chaos_lord | 44 | -15 | 36 |
| sorcerer | 64 | +2 | 46 |

Played, by faction: Adepta Sororitas 44 (margin -2), Space Marines 49 (margin +2), Orks 55 (margin +6), Chaos Space Marines 54 (margin -7). Pairings won or lost outright: 0 of 56 (each pairing is counted from both sides).

Average length: 8.4 rounds. Average time to resolve one played battle: 154 ms.
