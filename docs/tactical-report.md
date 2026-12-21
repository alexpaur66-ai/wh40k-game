
# Played battles report

Win % of each hero class (row) against the other seven in the Skirmish stages, typical build, each side attacking in half of 20 fights per pair. "Played" is the hex battlefield with the battle AI commanding both sides; "quick" is the quick battle on the same armies. Regenerate with tools/tactical_report.gd.

Read "margin" beside "played". Two battle AIs play the same armies nearly the same way every time, whatever the dice, so one pairing is mostly won or lost outright over its 20 fights, and a class's played win % moves in steps of about 14 points (one of its seven pairings). The margin is the share of its troops' health the winner had left, counted for the class when it won and against it when it lost, averaged over the class's fights: near 0 means its battles are close whoever wins them, far from 0 that they are one-sided (decision 0061).

## Border clash
| class | played | margin | quick |
|---|---|---|---|
| canoness | 59 | -9 | 56 |
| hospitaller | 46 | +9 | 48 |
| captain | 58 | +7 | 44 |
| librarian | 36 | -4 | 53 |
| warboss | 47 | -7 | 36 |
| weirdboy | 46 | +0 | 56 |
| chaos_lord | 51 | -5 | 46 |
| sorcerer | 55 | +9 | 62 |

Played, by faction: Adepta Sororitas 53 (margin +0), Space Marines 47 (margin +2), Orks 47 (margin -4), Chaos Space Marines 53 (margin +2). Pairings won or lost outright: 2 of 56 (each pairing is counted from both sides).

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
| sorcerer | 51 | +8 | 65 |

Played, by faction: Adepta Sororitas 52 (margin -2), Space Marines 42 (margin -5), Orks 54 (margin +3), Chaos Space Marines 46 (margin +0). Pairings won or lost outright: 2 of 56 (each pairing is counted from both sides).

## Apocalypse
| class | played | margin | quick |
|---|---|---|---|
| canoness | 51 | -8 | 49 |
| hospitaller | 54 | +14 | 50 |
| captain | 37 | -6 | 47 |
| librarian | 55 | +8 | 56 |
| warboss | 41 | -1 | 41 |
| weirdboy | 52 | +9 | 70 |
| chaos_lord | 55 | -10 | 46 |
| sorcerer | 57 | -1 | 44 |

Played, by faction: Adepta Sororitas 53 (margin +3), Space Marines 46 (margin +1), Orks 47 (margin +4), Chaos Space Marines 56 (margin -6). Pairings won or lost outright: 1 of 56 (each pairing is counted from both sides).

Average length: 8.3 rounds. Average time to resolve one played battle: 225 ms.
