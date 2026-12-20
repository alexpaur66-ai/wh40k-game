
# Played battles report

Win % of each hero class (row) against the other seven in the Skirmish stages, typical build, each side attacking in half of 20 fights per pair. "Played" is the hex battlefield with the battle AI commanding both sides; "quick" is the quick battle on the same armies. Regenerate with tools/tactical_report.gd.

Read "margin" beside "played". Two battle AIs play the same armies nearly the same way every time, whatever the dice, so one pairing is mostly won or lost outright over its 20 fights, and a class's played win % moves in steps of about 14 points (one of its seven pairings). The margin is the share of its troops' health the winner had left, counted for the class when it won and against it when it lost, averaged over the class's fights: near 0 means its battles are close whoever wins them, far from 0 that they are one-sided (decision 0061).

## Border clash
| class | played | margin | quick |
|---|---|---|---|
| canoness | 66 | -3 | 54 |
| hospitaller | 45 | +6 | 51 |
| captain | 57 | +4 | 46 |
| librarian | 36 | -4 | 54 |
| warboss | 49 | -5 | 37 |
| weirdboy | 64 | +6 | 56 |
| chaos_lord | 31 | -12 | 34 |
| sorcerer | 56 | +11 | 64 |

Played, by faction: Adepta Sororitas 56 (margin +2), Space Marines 47 (margin +0), Orks 57 (margin +1), Chaos Space Marines 44 (margin -1). Pairings won or lost outright: 0 of 56 (each pairing is counted from both sides).

## Warzone
| class | played | margin | quick |
|---|---|---|---|
| canoness | 83 | -3 | 58 |
| hospitaller | 39 | +3 | 37 |
| captain | 54 | -5 | 41 |
| librarian | 26 | -5 | 49 |
| warboss | 66 | +5 | 49 |
| weirdboy | 45 | +2 | 69 |
| chaos_lord | 28 | -16 | 44 |
| sorcerer | 57 | +16 | 68 |

Played, by faction: Adepta Sororitas 61 (margin +0), Space Marines 40 (margin -5), Orks 56 (margin +4), Chaos Space Marines 43 (margin +0). Pairings won or lost outright: 8 of 56 (each pairing is counted from both sides).

## Apocalypse
| class | played | margin | quick |
|---|---|---|---|
| canoness | 44 | -14 | 51 |
| hospitaller | 52 | +10 | 54 |
| captain | 33 | -10 | 50 |
| librarian | 47 | +7 | 56 |
| warboss | 61 | +2 | 41 |
| weirdboy | 63 | +13 | 71 |
| chaos_lord | 44 | -16 | 36 |
| sorcerer | 57 | -4 | 46 |

Played, by faction: Adepta Sororitas 48 (margin -2), Space Marines 40 (margin -2), Orks 62 (margin +8), Chaos Space Marines 51 (margin -10). Pairings won or lost outright: 0 of 56 (each pairing is counted from both sides).

Average length: 8.8 rounds. Average time to resolve one played battle: 161 ms.
