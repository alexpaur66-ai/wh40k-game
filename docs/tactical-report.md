
# Played battles report

Win % of each hero class (row) against the other seven in the Skirmish stages, typical build, each side attacking in half of 20 fights per pair. "Played" is the hex battlefield with the battle AI commanding both sides; "quick" is the quick battle on the same armies. Regenerate with tools/tactical_report.gd.

Read "margin" beside "played". Two battle AIs play the same armies nearly the same way every time, whatever the dice, so one pairing is mostly won or lost outright over its 20 fights, and a class's played win % moves in steps of about 14 points (one of its seven pairings). The margin is the share of its troops' health the winner had left, counted for the class when it won and against it when it lost, averaged over the class's fights: near 0 means its battles are close whoever wins them, far from 0 that they are one-sided (decision 0061).

## Border clash
| class | played | margin | quick |
|---|---|---|---|
| canoness | 59 | -8 | 56 |
| hospitaller | 46 | +10 | 48 |
| captain | 56 | +6 | 44 |
| librarian | 32 | -6 | 53 |
| warboss | 49 | -6 | 36 |
| weirdboy | 50 | +1 | 56 |
| chaos_lord | 49 | -5 | 46 |
| sorcerer | 54 | +9 | 62 |

Played, by faction: Adepta Sororitas 53 (margin +1), Space Marines 44 (margin +0), Orks 50 (margin -3), Chaos Space Marines 52 (margin +2). Pairings won or lost outright: 0 of 56 (each pairing is counted from both sides).

## Warzone
| class | played | margin | quick |
|---|---|---|---|
| canoness | 64 | -6 | 52 |
| hospitaller | 35 | -1 | 34 |
| captain | 52 | -6 | 40 |
| librarian | 36 | +0 | 47 |
| warboss | 53 | -4 | 46 |
| weirdboy | 55 | +10 | 69 |
| chaos_lord | 41 | -7 | 55 |
| sorcerer | 50 | +7 | 65 |

Played, by faction: Adepta Sororitas 50 (margin -4), Space Marines 44 (margin -3), Orks 54 (margin +3), Chaos Space Marines 46 (margin +0). Pairings won or lost outright: 2 of 56 (each pairing is counted from both sides).

## Apocalypse
| class | played | margin | quick |
|---|---|---|---|
| canoness | 49 | -7 | 49 |
| hospitaller | 58 | +14 | 50 |
| captain | 35 | -8 | 47 |
| librarian | 55 | +9 | 56 |
| warboss | 42 | -2 | 41 |
| weirdboy | 51 | +7 | 70 |
| chaos_lord | 55 | -10 | 46 |
| sorcerer | 54 | -1 | 44 |

Played, by faction: Adepta Sororitas 54 (margin +4), Space Marines 45 (margin +1), Orks 47 (margin +3), Chaos Space Marines 55 (margin -6). Pairings won or lost outright: 0 of 56 (each pairing is counted from both sides).

Average length: 8.4 rounds. Average time to resolve one played battle: 148 ms.
