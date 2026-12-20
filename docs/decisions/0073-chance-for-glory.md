# 0073: The Chaos Lord's Chance for Glory, taken by choice, and his defence

Date: 2026-12-20. The Chance for Glory is of played battles only. The Chaos Lord's defence is a number of the hero class and counts in both kinds of battle.

## Why

Decision 0072 left the Chaos Lord at 26% of played battles at Warzone, the lowest any class stood at any stage (42 / 26 / 44 over the three stages). In the quick battle he was the lowest class as well, or the second lowest: 38 / 40 / 40 in `docs/skirmish-report.md`.

`tools/dev/pairings.gd` showed where the 26 came from. At Warzone he won 0 fights of 20 against the Canoness (margin -1), 1 against the Captain (-3), 3 against the Warboss (-19), 4 against the Weirdboy (-28) and 2 against the Sorcerer (-36). The first two are duels of the two heroes, lost by a hair every time.

A scratch tool printed the heroes as the report builds them:

| level 6 (Warzone) | damage | attack | defence | health |
|---|---|---|---|---|
| Chaos Lord | 46-58 | 40 | 18 | 504 |
| Captain | 36-44 | 44 | 28 | 648 |
| Canoness | 38-46 | 47 | 28 | 660 |

The typical Chaos Lord of level 6 holds Close Combat and two ranks of Marks of Chaos (damage for him, attack for his army); the Captain and the Canoness hold Close Combat and two ranks of Fortitude (defence and health). His defence also grew by 2 a level where theirs grows by 3. Damage is multiplied by attack over defence, so in a played battle between them his blow took about 83 from the Captain and the Captain's about 105 from him: he needed eight blows, the Captain five. At level 2 the three stand alike (defence 10 each), and at level 12 he has caught up (defence 45 against 55, damage 88-103 against 59-67), which is why Border clash and Apocalypse looked better than Warzone.

Two more things were seen in played battles. His Chance for Glory (decision 0069) fell on the first blow he struck, whatever it was: in one battle 364 damage at a stack of Tactical Marines that had 126 health left. And his powers are not the cause: with every power taken from him he won 24 / 39 / 25.

## What changes

**The Chance for Glory is his to take.** Once a battle, on his own turn, the Chaos Lord may take it: the order `{"type": "glory"}`, which leaves him his turn. Until the round ends every blow he strikes hand to hand, and every blow he answers with, deals 75% more (`chance_for_glory` `"pct"` in `data/tactics.json`; `TacticalBattle.glory_problem`, `glory_mult`, `_take_glory`, `_end_glory`; the unit's `"glory_pct"`, counted in `melee_mult`; the event `glory`, the forecast's `"glory"` and the hit's `"glory"`). Before, his first blow hand to hand of a battle on his own turn dealt 50% more, by itself.

**His defence grows by 3 a level** (`data/heroes.json` `chaos_lord` `per_level` `defense`, was 2), as the Captain's and the Canoness's does: 11 / 23 / 56 at levels 2 / 6 / 12 where it was 10 / 18 / 45. This is the one change of this decision outside played battles.

**The battle AI** takes the chance on the turn on which the blow it is about to strike uses it: at least six tenths of what the chance adds must land on the target's health, not on a stack that falls anyway (`BattleAI._takes_glory`, `GLORY_USE`). Once the Lord is down to four tenths of his health it takes it with any blow that uses some of it (`GLORY_LAST`).

**The screen.** G, or the button "Glory" among the orders, takes it (G calls the Waaagh! for the Orks; no unit has both). The line under the field offers it and says while it is on; the plate over an enemy offers it with "[G]" and, once taken, counts it in and names it; "Chance for Glory!" rises over the Lord and a gilt ring lies under him until the round ends.

**Words.** The codex page "Dark pacts" has the new rule with the data's number; the key in the settings' list; showcase "Chance for Glory" (build 2026-12-21: a Chaos Lord against a Captain, and against a Canoness); the showcase "Dark pacts" says what the chance is now.

## Sources

On the tabletop, in the 10th edition (Wahapedia, read 2026-12-20, https://wahapedia.ru/wh40k10ed/factions/chaos-space-marines/Chaos-Lord; the page was read through a tool that sums up, so this is its sense and not its wording): Chance for Glory is used once per battle, at the start of the Fight phase, and improves the Strength, Attacks, Armour Penetration and Damage of the model's melee weapons by 1 until the end of that phase. His other datasheet ability, Lord of Chaos, takes 1 CP off a Stratagem used on his unit once a battle round. He has a 4+ invulnerable save.

What the game takes from it and what it does not. "Once per battle, when its player chooses, for one phase of fighting" is the tabletop's; decision 0069 had made it automatic. A round is the game's nearest thing to a Fight phase: he strikes in it and is struck in it, so the chance covers the blows he answers with. The 75% is the game's number. Lord of Chaos is not built: the game has no Stratagems. The invulnerable save is not built for any hero. The rise in defence has no source on the tabletop: it is a correction of the game's own numbers.

## What was measured

Played win % of each class, Border clash / Warzone / Apocalypse, 20 fights a pairing (`docs/tactical-report.md`), with the margin in brackets:

| class | before (0072) | now |
|---|---|---|
| Canoness | 64 (-9) / 69 (-5) / 31 (-16) | 59 (-10) / 66 (-5) / 29 (-17) |
| Hospitaller | 52 (+13) / 45 (+3) / 57 (+16) | 49 (+10) / 39 (+0) / 54 (+14) |
| Captain | 59 (+6) / 54 (-4) / 41 (-6) | 57 (+5) / 50 (-6) / 38 (-6) |
| Librarian | 39 (-3) / 41 (+4) / 56 (+10) | 35 (-5) / 40 (+3) / 55 (+10) |
| Warboss | 47 (-7) / 46 (-3) / 48 (-2) | 46 (-7) / 43 (-7) / 46 (-2) |
| Weirdboy | 53 (+2) / 49 (+6) / 63 (+13) | 52 (+1) / 50 (+5) / 63 (+12) |
| **Chaos Lord** | 42 (-10) / 26 (-14) / 44 (-15) | 49 (-7) / 44 (-7) / 54 (-11) |
| Sorcerer | 49 (+5) / 54 (+9) / 64 (+2) | 49 (+5) / 53 (+8) / 63 (+1) |

By faction:

| faction | before (0072) | now |
|---|---|---|
| Adepta Sororitas | 58 (+2) / 57 (-1) / 44 (+0) | 54 (+0) / 53 (-3) / 42 (-2) |
| Space Marines | 49 (+2) / 48 (+0) / 49 (+2) | 46 (+0) / 45 (-2) / 47 (+2) |
| Orks | 50 (-3) / 48 (+2) / 56 (+6) | 49 (-3) / 47 (-1) / 55 (+5) |
| Chaos Space Marines | 46 (-3) / 40 (-3) / 54 (-7) | 49 (-1) / 49 (+1) / 59 (-5) |

Pairings won or lost outright, of 56 a stage: 0 / 3 / 0 before, 0 / 2 / 1 now.

How the numbers were chosen. `tools/dev/pairings.gd`, the Chaos Lord's own row (20 fights a pairing, he attacks in half of them), Border clash / Warzone / Apocalypse:

| variant | Chaos Lord |
|---|---|
| main (decision 0072) | 42 / 26 / 44 |
| every power taken from him | 24 / 39 / 25 |
| his power Daemonforge held back | 29 / 34 / 52 |
| the old chance (first blow) at +100% | 48 / 31 / 50 |
| defence 3 a level, nothing else | 46 / 35 / 50 |
| defence 3 a level and the Captain's health (120 and 30 a level) | 61 / 42 / 54 |
| defence 3 a level and the old chance at +100% | 54 / 41 / 54 |
| defence 3, the Captain's health and the old chance at +100% | 66 / 53 / 59 |
| the chance taken by choice at +50%, nothing else | 43 / 26 / 44 |
| the chance taken by choice at +100%, nothing else | 46 / 37 / 51 |
| defence 3 a level, the chance by choice at +100% | 53 / 46 / 54 |
| defence 3 a level, the chance by choice at +75% (built) | 49 / 44 / 54 |

- Choosing the moment is worth nothing by itself at +50% (43 / 26 / 44 against 42 / 26 / 44). It is built because it is the tabletop's rule and a decision for the player, not for the numbers. The numbers come from the defence and from the size of the chance.
- More health was the strongest lever and was left out: with the Captain's health he won 61% at Border clash, where he was not weak.
- +100% against +75% was decided on the whole table. At +100% the Librarian fell to 32 at Border clash (he lost the pairing with the Chaos Lord he used to win); at +75% he stands at 35 and the Chaos Lord at 49 / 44 / 54 instead of 53 / 46 / 54.
- An AI that keeps the chance for the enemy's champion while that champion lives was tried: 53 / 47 / 53 against 53 / 46 / 54 without it (both at +100%). It made the Lord pass over blows that were good with the chance, and is not built.

In the quick battle (`docs/skirmish-report.md`, the class tables' averages, Border clash / Warzone / Apocalypse):

| class | before | now |
|---|---|---|
| Canoness | 54 / 59 / 50 | 54 / 55 / 48 |
| Hospitaller | 47 / 42 / 49 | 46 / 39 / 48 |
| Captain | 49 / 38 / 50 | 47 / 37 / 47 |
| Librarian | 46 / 42 / 51 | 44 / 40 / 51 |
| Warboss | 47 / 47 / 49 | 46 / 45 / 48 |
| Weirdboy | 55 / 68 / 66 | 54 / 68 / 65 |
| **Chaos Lord** | 38 / 40 / 40 | 46 / 54 / 47 |
| Sorcerer | 55 / 62 / 42 | 55 / 62 / 42 |

The Chaos Lord was the lowest class of the quick battle at Border clash and at Apocalypse, and the second lowest at Warzone; he stands near the middle of the band now. Every other class moved by 4 points at most. The Captain stands at 37 at Warzone, two points above the band's floor (35): he was at 38. The Weirdboy at Warzone (68) is outside the band as before, and so is he with three of the new skills at Apocalypse; his typical build at Apocalypse came inside it (65, was 66). `docs/balance-report.md`: the largest army a Chaos Lord beats alone rose at levels 5 and 10 (5871 to 6591, 17395 to 20031 Requisition) and not at 15 and 20: Genestealers have attack 12, a blow deals a quarter of its damage at the least, and his defence was past four times 12 at those levels before.

## Still wrong

- The Canoness at Apocalypse (29) and the Captain at Apocalypse (38) lost a little more: each now loses the duel with the Chaos Lord there by a margin near 0, as he used to lose his at Warzone. The Canoness still wins 66% at Warzone. Her curve is the next thing to look at.
- By faction, Chaos now stands highest at Apocalypse (59, the Sororitas lowest at 42), where it stood at 54: the Sorcerer was strong there already and the Chaos Lord no longer drags the pair down.
- The Librarian at Border clash (35) and the Hospitaller and the Warboss at Warzone (39, 43) each stand a few points lower than before, from the pairing with the Chaos Lord they used to win. A class's share moves by about 4 from one changed pairing alone.
- At Warzone the Chaos Lord still loses to the psykers: he wins 5 of 20 against the Weirdboy and 2 of 20 against the Sorcerer. The psykers stand above the blade heroes at Warzone and Apocalypse in general; that is not this decision's.
- A hero who still has troops declines a duel he would win on health: `BattleAI._exchange` weighs what he risks by his own worth, and a Chaos Lord's is high. He defends instead. Found while writing the tests, not changed: it holds for every hero.
- In the quick battle the Captain stands at 37 at Warzone, two points above the band's floor (35), and the Hospitaller at 39. The Weirdboy at Warzone (68) was outside the band before this decision and still is.
- Lord of Chaos, the Legionaries' Veterans of the Long War and their Chaos Icon are not built.
- The campaign's reports (`docs/campaign/guard-report.md`, `computer-report.md`), `docs/ai-report.md` and `docs/power-report.md` were not regenerated, though a Chaos Lord's defence counts there too: they take from twenty minutes upwards together, and the change is one point of defence a level for one class.
- From earlier decisions, unchanged: the battle AI swears the oath by what could be dealt, not by what it then aims at; it does not keep troops inside an aura; `_standing_risk` credits blades with answering fire; the other side's AI ignores a Waaagh! not yet called; the Nobz have no rule of their own; armies of second dwellings are not in the report.
