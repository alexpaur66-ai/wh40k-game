
# Played battles report

Win % of each hero class (row) against the other seven in the Skirmish stages, typical build, each side attacking in half of 20 fights per pair. "Played" is the hex battlefield with the battle AI commanding both sides; "quick" is the quick battle on the same armies. Regenerate with tools/tactical_report.gd.

Read "margin" beside "played". Two battle AIs play the same armies nearly the same way every time, whatever the dice, so one pairing is mostly won or lost outright over its 20 fights, and a class's played win % moves in steps of about 14 points (one of its seven pairings). The margin is the share of its troops' health the winner had left, counted for the class when it won and against it when it lost, averaged over the class's fights: near 0 means its battles are close whoever wins them, far from 0 that they are one-sided (decision 0061).

## Border clash
| class | played | margin | quick |
|---|---|---|---|
| canoness | 76 | -2 | 54 |
| hospitaller | 6 | -28 | 51 |
| captain | 40 | -2 | 46 |
| librarian | 31 | -3 | 54 |
| warboss | 64 | +6 | 37 |
| weirdboy | 64 | +12 | 56 |
| chaos_lord | 63 | +0 | 34 |
| sorcerer | 64 | +19 | 64 |

Played, by faction: Adepta Sororitas 41 (margin -15), Space Marines 36 (margin -3), Orks 64 (margin +9), Chaos Space Marines 64 (margin +10). Pairings won or lost outright: 8 of 56 (each pairing is counted from both sides).

## Warzone
| class | played | margin | quick |
|---|---|---|---|
| canoness | 76 | -9 | 58 |
| hospitaller | 4 | -28 | 37 |
| captain | 50 | -6 | 41 |
| librarian | 35 | +3 | 49 |
| warboss | 74 | +15 | 49 |
| weirdboy | 53 | +13 | 69 |
| chaos_lord | 46 | -14 | 44 |
| sorcerer | 65 | +20 | 68 |

Played, by faction: Adepta Sororitas 40 (margin -19), Space Marines 43 (margin -2), Orks 64 (margin +14), Chaos Space Marines 56 (margin +3). Pairings won or lost outright: 16 of 56 (each pairing is counted from both sides).

## Apocalypse
| class | played | margin | quick |
|---|---|---|---|
| canoness | 39 | -12 | 51 |
| hospitaller | 27 | -14 | 54 |
| captain | 34 | -7 | 50 |
| librarian | 48 | +14 | 56 |
| warboss | 74 | +7 | 41 |
| weirdboy | 76 | +21 | 71 |
| chaos_lord | 53 | -11 | 36 |
| sorcerer | 63 | +4 | 46 |

Played, by faction: Adepta Sororitas 33 (margin -13), Space Marines 41 (margin +4), Orks 75 (margin +14), Chaos Space Marines 58 (margin -4). Pairings won or lost outright: 6 of 56 (each pairing is counted from both sides).

Average length: 8.7 rounds. Average time to resolve one played battle: 105 ms.
