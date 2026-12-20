
# Played battles report

Win % of each hero class (row) against the other seven in the Skirmish stages, typical build, each side attacking in half of 20 fights per pair. "Played" is the hex battlefield with the battle AI commanding both sides; "quick" is the quick battle on the same armies. Regenerate with tools/tactical_report.gd.

Read "margin" beside "played". Two battle AIs play the same armies nearly the same way every time, whatever the dice, so one pairing is mostly won or lost outright over its 20 fights, and a class's played win % moves in steps of about 14 points (one of its seven pairings). The margin is the share of its troops' health the winner had left, counted for the class when it won and against it when it lost, averaged over the class's fights: near 0 means its battles are close whoever wins them, far from 0 that they are one-sided (decision 0061).

## Border clash
| class | played | margin | quick |
|---|---|---|---|
| canoness | 59 | -10 | 56 |
| hospitaller | 49 | +10 | 48 |
| captain | 57 | +5 | 44 |
| librarian | 35 | -5 | 53 |
| warboss | 46 | -7 | 36 |
| weirdboy | 52 | +1 | 56 |
| chaos_lord | 49 | -7 | 46 |
| sorcerer | 49 | +5 | 62 |

Played, by faction: Adepta Sororitas 54 (margin +0), Space Marines 46 (margin +0), Orks 49 (margin -3), Chaos Space Marines 49 (margin -1). Pairings won or lost outright: 0 of 56 (each pairing is counted from both sides).

## Warzone
| class | played | margin | quick |
|---|---|---|---|
| canoness | 66 | -5 | 52 |
| hospitaller | 39 | +0 | 34 |
| captain | 50 | -6 | 40 |
| librarian | 40 | +3 | 47 |
| warboss | 43 | -7 | 46 |
| weirdboy | 50 | +5 | 69 |
| chaos_lord | 44 | -7 | 55 |
| sorcerer | 53 | +8 | 65 |

Played, by faction: Adepta Sororitas 53 (margin -3), Space Marines 45 (margin -2), Orks 47 (margin -1), Chaos Space Marines 49 (margin +1). Pairings won or lost outright: 2 of 56 (each pairing is counted from both sides).

## Apocalypse
| class | played | margin | quick |
|---|---|---|---|
| canoness | 29 | -17 | 49 |
| hospitaller | 54 | +14 | 50 |
| captain | 38 | -6 | 47 |
| librarian | 55 | +10 | 56 |
| warboss | 46 | -2 | 41 |
| weirdboy | 63 | +12 | 70 |
| chaos_lord | 54 | -11 | 46 |
| sorcerer | 63 | +1 | 44 |

Played, by faction: Adepta Sororitas 42 (margin -2), Space Marines 47 (margin +2), Orks 55 (margin +5), Chaos Space Marines 59 (margin -5). Pairings won or lost outright: 1 of 56 (each pairing is counted from both sides).

Average length: 8.5 rounds. Average time to resolve one played battle: 186 ms.
