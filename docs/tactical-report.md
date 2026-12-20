
# Played battles report

Win % of each hero class (row) against the other seven in the Skirmish stages, typical build, each side attacking in half of 20 fights per pair. "Played" is the hex battlefield with the battle AI commanding both sides; "quick" is the quick battle on the same armies. Regenerate with tools/tactical_report.gd.

Read "margin" beside "played". Two battle AIs play the same armies nearly the same way every time, whatever the dice, so one pairing is mostly won or lost outright over its 20 fights, and a class's played win % moves in steps of about 14 points (one of its seven pairings). The margin is the share of its troops' health the winner had left, counted for the class when it won and against it when it lost, averaged over the class's fights: near 0 means its battles are close whoever wins them, far from 0 that they are one-sided (decision 0061).

## Border clash
| class | played | margin | quick |
|---|---|---|---|
| canoness | 76 | +1 | 54 |
| hospitaller | 27 | -13 | 51 |
| captain | 27 | -10 | 46 |
| librarian | 39 | -4 | 54 |
| warboss | 57 | -1 | 37 |
| weirdboy | 69 | +13 | 56 |
| chaos_lord | 46 | -5 | 34 |
| sorcerer | 57 | +16 | 64 |

Played, by faction: Adepta Sororitas 52 (margin -6), Space Marines 33 (margin -7), Orks 63 (margin +6), Chaos Space Marines 52 (margin +6). Pairings won or lost outright: 3 of 56 (each pairing is counted from both sides).

## Warzone
| class | played | margin | quick |
|---|---|---|---|
| canoness | 86 | -2 | 58 |
| hospitaller | 19 | -13 | 37 |
| captain | 46 | -9 | 41 |
| librarian | 40 | +7 | 49 |
| warboss | 65 | +4 | 49 |
| weirdboy | 41 | +1 | 69 |
| chaos_lord | 39 | -14 | 44 |
| sorcerer | 61 | +21 | 68 |

Played, by faction: Adepta Sororitas 53 (margin -8), Space Marines 43 (margin -1), Orks 53 (margin +3), Chaos Space Marines 50 (margin +4). Pairings won or lost outright: 13 of 56 (each pairing is counted from both sides).

## Apocalypse
| class | played | margin | quick |
|---|---|---|---|
| canoness | 54 | -8 | 51 |
| hospitaller | 30 | -15 | 54 |
| captain | 33 | -10 | 50 |
| librarian | 51 | +13 | 56 |
| warboss | 61 | +5 | 41 |
| weirdboy | 69 | +19 | 71 |
| chaos_lord | 54 | -12 | 36 |
| sorcerer | 64 | +5 | 46 |

Played, by faction: Adepta Sororitas 42 (margin -12), Space Marines 42 (margin +2), Orks 65 (margin +12), Chaos Space Marines 59 (margin -4). Pairings won or lost outright: 6 of 56 (each pairing is counted from both sides).

Average length: 8.8 rounds. Average time to resolve one played battle: 137 ms.
