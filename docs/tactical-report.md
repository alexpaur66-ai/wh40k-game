
# Played battles report

Win % of each hero class (row) against the other seven in the Skirmish stages, typical build, each side attacking in half of 20 fights per pair. "Played" is the hex battlefield with the battle AI commanding both sides; "quick" is the quick battle on the same armies. Regenerate with tools/tactical_report.gd.

Read "margin" beside "played". Two battle AIs play the same armies nearly the same way every time, whatever the dice, so one pairing is mostly won or lost outright over its 20 fights, and a class's played win % moves in steps of about 14 points (one of its seven pairings). The margin is the share of its troops' health the winner had left, counted for the class when it won and against it when it lost, averaged over the class's fights: near 0 means its battles are close whoever wins them, far from 0 that they are one-sided (decision 0061).

## Border clash
| class | played | margin | quick |
|---|---|---|---|
| canoness | 87 | +0 | 54 |
| hospitaller | 11 | -25 | 47 |
| captain | 22 | -23 | 46 |
| librarian | 57 | +15 | 50 |
| warboss | 71 | +3 | 39 |
| weirdboy | 54 | +25 | 54 |
| chaos_lord | 33 | -19 | 36 |
| sorcerer | 74 | +31 | 62 |

Played, by faction: Adepta Sororitas 49 (margin -13), Space Marines 40 (margin -4), Orks 63 (margin +14), Chaos Space Marines 54 (margin +6). Pairings won or lost outright: 25 of 56 (each pairing is counted from both sides).

## Warzone
| class | played | margin | quick |
|---|---|---|---|
| canoness | 79 | -12 | 59 |
| hospitaller | 8 | -32 | 37 |
| captain | 41 | -26 | 40 |
| librarian | 47 | +19 | 49 |
| warboss | 66 | +17 | 49 |
| weirdboy | 46 | +13 | 69 |
| chaos_lord | 35 | -27 | 43 |
| sorcerer | 76 | +45 | 63 |

Played, by faction: Adepta Sororitas 44 (margin -22), Space Marines 44 (margin -4), Orks 56 (margin +15), Chaos Space Marines 56 (margin +9). Pairings won or lost outright: 31 of 56 (each pairing is counted from both sides).

## Apocalypse
| class | played | margin | quick |
|---|---|---|---|
| canoness | 51 | -6 | 50 |
| hospitaller | 21 | -21 | 54 |
| captain | 21 | -12 | 46 |
| librarian | 52 | +20 | 57 |
| warboss | 76 | +9 | 40 |
| weirdboy | 64 | +21 | 68 |
| chaos_lord | 42 | -16 | 39 |
| sorcerer | 62 | +3 | 46 |

Played, by faction: Adepta Sororitas 36 (margin -14), Space Marines 37 (margin +4), Orks 70 (margin +15), Chaos Space Marines 52 (margin -7). Pairings won or lost outright: 19 of 56 (each pairing is counted from both sides).

Average length: 9.4 rounds. Average time to resolve one played battle: 91 ms.
