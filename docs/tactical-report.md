
# Played battles report

Win % of each hero class (row) against the other seven in the Skirmish stages, typical build, each side attacking in half of 20 fights per pair. "Played" is the hex battlefield with the battle AI commanding both sides; "quick" is the quick battle on the same armies. Regenerate with tools/tactical_report.gd.

Read "margin" beside "played". Two battle AIs play the same armies nearly the same way every time, whatever the dice, so one pairing is mostly won or lost outright over its 20 fights, and a class's played win % moves in steps of about 14 points (one of its seven pairings). The margin is the share of its troops' health the winner had left, counted for the class when it won and against it when it lost, averaged over the class's fights: near 0 means its battles are close whoever wins them, far from 0 that they are one-sided (decision 0061).

## Border clash
| class | played | margin | quick |
|---|---|---|---|
| canoness | 59 | -10 | 56 |
| hospitaller | 49 | +11 | 48 |
| captain | 58 | +7 | 44 |
| librarian | 36 | -4 | 53 |
| warboss | 47 | -7 | 36 |
| weirdboy | 55 | +2 | 56 |
| chaos_lord | 46 | -8 | 46 |
| sorcerer | 53 | +8 | 62 |

Played, by faction: Adepta Sororitas 54 (margin +1), Space Marines 47 (margin +2), Orks 51 (margin -3), Chaos Space Marines 50 (margin +0). Pairings won or lost outright: 2 of 56 (each pairing is counted from both sides).

## Warzone
| class | played | margin | quick |
|---|---|---|---|
| canoness | 64 | -7 | 52 |
| hospitaller | 36 | +1 | 34 |
| captain | 55 | -3 | 40 |
| librarian | 32 | -1 | 47 |
| warboss | 51 | -4 | 46 |
| weirdboy | 54 | +7 | 69 |
| chaos_lord | 42 | -7 | 55 |
| sorcerer | 50 | +7 | 65 |

Played, by faction: Adepta Sororitas 50 (margin -3), Space Marines 44 (margin -2), Orks 53 (margin +2), Chaos Space Marines 46 (margin +0). Pairings won or lost outright: 2 of 56 (each pairing is counted from both sides).

## Apocalypse
| class | played | margin | quick |
|---|---|---|---|
| canoness | 51 | -7 | 49 |
| hospitaller | 52 | +13 | 50 |
| captain | 36 | -8 | 47 |
| librarian | 54 | +10 | 56 |
| warboss | 39 | -1 | 41 |
| weirdboy | 51 | +8 | 70 |
| chaos_lord | 56 | -10 | 46 |
| sorcerer | 57 | -1 | 44 |

Played, by faction: Adepta Sororitas 52 (margin +3), Space Marines 45 (margin +1), Orks 45 (margin +4), Chaos Space Marines 57 (margin -6). Pairings won or lost outright: 1 of 56 (each pairing is counted from both sides).

Average length: 8.3 rounds. Average time to resolve one played battle: 280 ms.
