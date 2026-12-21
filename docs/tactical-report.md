
# Played battles report

Win % of each hero class (row) against the other seven in the Skirmish stages, typical build, each side attacking in half of 20 fights per pair. "Played" is the hex battlefield with the battle AI commanding both sides; "quick" is the quick battle on the same armies. Regenerate with tools/tactical_report.gd.

Read "margin" beside "played". Two battle AIs play the same armies nearly the same way every time, whatever the dice, so one pairing is mostly won or lost outright over its 20 fights, and a class's played win % moves in steps of about 14 points (one of its seven pairings). The margin is the share of its troops' health the winner had left, counted for the class when it won and against it when it lost, averaged over the class's fights: near 0 means its battles are close whoever wins them, far from 0 that they are one-sided (decision 0061).

## Border clash
| class | played | margin | quick |
|---|---|---|---|
| canoness | 59 | -9 | 56 |
| hospitaller | 46 | +10 | 48 |
| captain | 57 | +7 | 44 |
| librarian | 36 | -4 | 53 |
| warboss | 48 | -7 | 36 |
| weirdboy | 46 | +0 | 56 |
| chaos_lord | 50 | -5 | 46 |
| sorcerer | 56 | +9 | 62 |

Played, by faction: Adepta Sororitas 53 (margin +1), Space Marines 47 (margin +2), Orks 47 (margin -4), Chaos Space Marines 53 (margin +2). Pairings won or lost outright: 0 of 56 (each pairing is counted from both sides).

## Warzone
| class | played | margin | quick |
|---|---|---|---|
| canoness | 64 | -6 | 52 |
| hospitaller | 40 | +3 | 34 |
| captain | 50 | -6 | 40 |
| librarian | 33 | -3 | 47 |
| warboss | 51 | -4 | 46 |
| weirdboy | 56 | +10 | 69 |
| chaos_lord | 41 | -8 | 55 |
| sorcerer | 51 | +9 | 65 |

Played, by faction: Adepta Sororitas 52 (margin -2), Space Marines 42 (margin -5), Orks 54 (margin +3), Chaos Space Marines 46 (margin +1). Pairings won or lost outright: 2 of 56 (each pairing is counted from both sides).

## Apocalypse
| class | played | margin | quick |
|---|---|---|---|
| canoness | 50 | -8 | 49 |
| hospitaller | 52 | +13 | 50 |
| captain | 33 | -7 | 47 |
| librarian | 56 | +9 | 56 |
| warboss | 43 | +0 | 41 |
| weirdboy | 54 | +9 | 70 |
| chaos_lord | 54 | -9 | 46 |
| sorcerer | 56 | -1 | 44 |

Played, by faction: Adepta Sororitas 51 (margin +3), Space Marines 45 (margin +1), Orks 49 (margin +5), Chaos Space Marines 55 (margin -5). Pairings won or lost outright: 0 of 56 (each pairing is counted from both sides).

Average length: 8.3 rounds. Average time to resolve one played battle: 213 ms.
