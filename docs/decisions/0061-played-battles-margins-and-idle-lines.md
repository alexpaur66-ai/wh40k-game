# 0061: Reading played battles by their margin, and lines that no longer stand idle

Follows decision 0060 (weapons' reach). Played battles only; the quick battle is untouched (`docs/balance-report.md` is byte-identical).

## What was found

Decision 0060 left three things named as wrong: the Hospitaller and the Captain lose most played battles, the Orks win 70% of theirs at Apocalypse, and a few battles run to the round limit. Looking for the cause showed something about the measure itself.

**Two battle AIs play the same armies nearly the same way every time.** The dice change little: in `docs/tactical-report.md` a pairing of two classes is mostly won or lost outright over its 20 fights (25, 31 and 19 of the 56 class-against-class rows in the three stages). A class meets seven others, so its played win % moves in steps of about 14 points, and a change to the battle AI that flips one pairing reads like a class growing a seventh stronger. Decisions 0046, 0047 and 0060 all read such steps as balance.

**The margin says more.** For every fight the report now also counts the share of their health the winner's troops had left (what they have against what they began with, a wounded last figure counted as wounded), for the class when it won and against it when it lost. Read that way (20 fights a pairing, this branch):

| | Border clash | Warzone | Apocalypse |
|---|---|---|---|
| Sorcerer | +28 | +44 | +3 |
| Weirdboy | +25 | +13 | +20 |
| Librarian | +12 | +17 | +19 |
| Warboss | +3 | +17 | +8 |
| Canoness | -1 | -11 | -6 |
| Chaos Lord | -18 | -26 | -16 |
| Captain | -22 | -25 | -11 |
| Hospitaller | -23 | -30 | -19 |

- The three psykers have a margin above zero in every stage; the Hospitaller, the Captain and the Chaos Lord are below it in every stage. Part of that is the warp blast, which is free every round, picks its target, draws no blow back and reaches the whole field: with a reach of 5 hexes the Librarian's margin at Border clash fell from +17 to -8 (10 fights a pairing, see "Tried and dropped").
- The Canoness wins 87% at Border clash with a margin of -1: her wins leave her almost no troops. The Hospitaller leads the same troops, and in the battles traced her own blow did between 9 and 23 damage once they were gone.
- The Sisters' troops fare worst (faction margin -12, -21, -13): all four troops of their default line shoot, the Seraphim at three hexes.

**Why battles ran to the round limit.** Of the six at Apocalypse (432 battles, seeds 7 to 9), three were the battle AI standing still on the stronger side. Twice Nobz and Deff Dreads held their line beside their Weirdboy for forty rounds: a side "holds while its guns have a shot worth taking", and a psyker always counted as such a gun, while his blast took from a lone Hospitaller what she healed each round. Once a Helbrute locked with the Hospitaller braced every turn beside its Sorcerer, because each blow cost it more than it gained. The other three are a Hospitaller's army against a lone Captain: with Suffering and Sacrifice she takes the blows aimed at her troops and heals them away, and her troops wear him down slowly (some 30 health a round out of 600 in the one traced).

## What changes

- **A line is held only while its guns tell** (`BattleAI._holds`, `HOLD_ROUNDS`, `HOLD_WEAR`): besides a shot worth taking, the enemy must have lost at least 4% of its health over the last two rounds, healing counted (`TacticalBattle.worn(side, rounds)`, measured from round's beginning to round's beginning). Otherwise the blades close in.
- **The stronger side presses** (`PRESS_RATIO`): troops locked in a fight, with only blows on offer that cost more than they gain, used to brace every turn. When their side outweighs the enemy by half they now strike, as long as the loss is one they would accept for a charge (`ACCEPT_LOSS`).
- **The report shows the margin** (`tools/tactical_report.gd`): a column beside the wins, the factions' margins, and how many pairings were won or lost outright, with a paragraph on how to read them.

Measured with `tools/dev/battle_shape.gd` (seeds 7 to 9, 144 battles a stage), decision 0060 then this:

| | Border clash | Warzone | Apocalypse |
|---|---|---|---|
| battles at the round limit | 0, 0 | 0, 0 | 6, 4 |
| troops' turns spent holding or waiting | 13%, 10% | 21%, 20% | 24%, 19% |
| troops' turns spent on charges and blows | 23%, 25% | 20%, 21% | 23%, 26% |
| rounds a battle | 8.3, 8.0 | 8.4, 8.3 | 13.4, 12.7 |

Of the four still at the limit, three are the Hospitaller's army against the lone Captain, and one is the Helbrute's battle: it now strikes, falls, and leaves a duel of two heroes. The two battles of Nobz and Deff Dreads both end in round 10. The share of shots (53, 49, 42%) and the round of the first blow hand to hand (2.9, 2.1, 1.4) stay where decision 0060 put them. The wins by faction move by no more than four points (Sororitas 49, 44, 36; Space Marines 40, 44, 37; Orks 63, 56, 70; Chaos 54, 56, 52), which is less than one pairing.

## Tried and dropped

Each was measured with every class against the other seven, 10 fights a pairing, and with `battle_shape.gd`. "Spread" is the mean of the eight classes' margins without their sign, per stage; it was 17.8, 23.4 and 14.8 before. These trials counted the margin from the figures left times a figure's full health, the same way for the baseline and for each variant; the report's margin, corrected in review to the troops' real health, reads one to three points nearer zero.

- **A reach for the warp blast** (5 hexes, 40% beyond, like a weapon): the spread fell to 13.5, 17.5 and 7.6, but the Librarian's wins fell from 57, 47, 54 to 21, 29, 30, the Space Marines' from 39, 45, 34 to 25, 37, 28, and the mean distance between played and quick wins rose from 16 to 22 points. One measure better, the other worse: not a rule to add on that evidence. It stays the first thing to try with a hero pass, together with a psyker that walks into its reach.
- **Shooters aim at whoever can hurt their side most next turn**: spread 15.6, 22.1, 12.9 and the Orks 54, 49, 70, but the troops' turns spent on shots rose from 53, 49, 41% to 61, 53, 45% and the first blow hand to hand came later (3.1, 2.3, 1.7). It gives back what decision 0060 won.
- **Shooters that weigh where a charge leaves them** (the Seraphim who fly into the enemy's middle for one blow): the Sisters fell to 29% at Apocalypse; the dive is right more often than it looks.
- **The press rule alone**, without the first change: no fewer battles at the limit (9 of 280 at Apocalypse, 8 before; with both, 6).

## What is still wrong, plainly

- The Hospitaller (11, 8, 21% played) and the Captain (22, 41, 21%), and the psykers' margins above. This is the heroes' worth on a battlefield, not the troops' orders: it needs a pass over what each hero does there (a healer who can finish, a blast with a reach), with the margin as its measure.
- The Orks at Apocalypse (70%, margin +14).
- Four battles in 144 at Apocalypse still run forty rounds: healing against harm that is too slow, ended by the rule that gives the field to the side with more health left.
- `TacticalBattle.forecast` does not know a guard: for a unit under Suffering and Sacrifice it shows the return blow as falling on the unit, while the Hospitaller takes it. The battle AI and the player's forecast both read that number.
- The report still plays every pairing with one typical army each. Armies that differ from fight to fight would make its win % mean more than the dice do now.

## Tests

`tests/tactical_tests.gd` `test_a_line_holds_only_while_its_guns_tell`: `worn` in a young battle, after a volley and after two rounds without one; Hospitaller against Weirdboy at Apocalypse (seeds 7 and 8) is fought out in 10 rounds instead of forty; Battle Sisters locked with Nobz brace when their side is outweighed and press when Retributors make it half again as heavy as the Orks.
