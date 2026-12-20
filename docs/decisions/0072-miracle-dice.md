# 0072: Miracle dice, and a Hospitaller who mends more

Date: 2026-12-20. Played battles only: the quick battle is unchanged.

## Why

Decision 0071 left two things about the Adepta Sororitas. They alone had got no new rule of their army in this rebuild, where Chaos has its dark pacts, the Orks their Waaagh! and the Space Marines their oath. And their two heroes stood where no others did: the Hospitaller at 34 at Border clash and 36 at Warzone, the Canoness the strongest class at Warzone (73) and the weakest at Apocalypse (29).

A scratch tool counted, per battle, what each side is made of at each stage. The troops' health: Sororitas 342 / 996 / 2868, Space Marines 356 / 1092 / 3032, Chaos 456 / 1295 / 3860, Orks 722 / 1992 / 5674. What a hero deals with its own hands in a battle: the Canoness 350 / 1410 / 2099, the Captain 259 / 1091 / about 2000, the Hospitaller 90 / 81 / 143 (and she heals 36 / 161 / 431 with her powers). So:

- The Hospitaller adds almost no damage, and at Border clash and Warzone she gives too little back for it. Her tending (decision 0065) was 10 health and 20 for each of her levels: 50 at level 2, where a stack of 16 Battle Sisters has 192.
- The Canoness at Warzone deals more than a whole army of troops has; at Apocalypse the armies are three times as large and her blows half as large again, and the three psykers, who deal from the first round, are the three strongest classes there. That is not the Sororitas' alone to mend (see Still wrong).

## What changes

**Miracle dice** (trait `miracle_dice` in `data/tactics.json`: Battle Sisters, Novitiates, Seraphim, Dominions, Retributors, Celestian Sacresants, Exorcist, Paragon Warsuits; and the Canoness and the Hospitaller through `"hero_traits"`). Whenever a stack of troops that carries the trait is destroyed, its side is granted a Miracle die (`"per_fallen"` 1), 6 at most (`"keep"`), while someone of it lives to spend one. On its own turn a stack, or the hero, may spend a die on its shot or its blow: the order `attack` or `shoot` with `"miracle": true`. No roll is made: every one of the stack deals the top of its weapon's damage (Battle Sisters 4 where they roll 2 to 4, Retributors 20 where they roll 14 to 20). It is spent on a stack's own shot or blow, never on what it answers with. `TacticalBattle.miracle_dice(side)`, `miracle_problem(u)`, `_blessed`, `_grant_miracles`, `_miracles_for_the_fallen`; the event `miracle`; the hit says `"miracle"` and `"dice"`, the dice left; `forecast(u, target, ranged, from, pact, true)` says `"miracle"` and gives one number as its least and its most.

**The Hospitaller's tending** begins at 60 health instead of 10 (`tend_base`), with 20 more for each of her levels as before: 100 at level 2 (was 50), 180 at level 6 (was 130), 300 at level 12 (was 250). A flat rise is worth most where stacks are small.

**The battle AI** spends a die on a shot or a blow of its own whenever the sure blow is worth more than the rolled one; with a single die left it keeps it while another stack of its side that has not had its turn has more to gain from it (`BattleAI._with_miracle`, `_die_worth`, `MIRACLE_KEEP`).

**The screen.** E, or the button "Miracle" among the orders, spends a die for the stack whose turn it is; E again keeps it. The line under the field says how many dice the side holds, or how one comes when it holds none. The plate over an enemy then shows one number and "Miracle die: no roll, every one deals its most"; without it the plate offers the die. "Miracle!" rises over the stack that spends one, and "A Miracle die" where a stack fell. (M is the key that mutes the music, so the key is E.)

**Words.** Codex rules page "Miracle dice" (fourteen pages now), which tells the dice apart from the heroes' skill Acts of Faith; a sentence in the battlefield hint; the key in the settings' list; showcase "Miracle dice" (build 2026-12-21: a Canoness against the Orks, a Hospitaller against Chaos). The tending showcase's note has the new number.

## Sources

On the tabletop, in the 10th edition (Wahapedia, read 2026-12-20):
- Acts of Faith is the faction ability on every Adepta Sororitas datasheet the game has: Canoness, Hospitaller, Battle Sisters Squad, Sisters Novitiate Squad, Seraphim Squad, Dominion Squad, Retributor Squad, Celestian Sacresants, Exorcist, Paragon Warsuits. Miracle dice are gained at the start of each battle round and each time an Adepta Sororitas unit from your army is destroyed; each is rolled when it is gained and kept in a pool; a unit can perform one Act of Faith a phase, putting a Miracle die in place of a roll it would make (an Advance, Battle-shock, Charge, Damage, Hit or Wound roll, or a saving throw) (https://wahapedia.ru/wh40k10ed/factions/adepta-sororitas/Canoness and the other datasheets under that address).
- Hospitaller: Medicus Ministorum (while she leads a unit, its models have Feel No Pain 5+) and Sacred Healing (https://wahapedia.ru/wh40k10ed/factions/adepta-sororitas/Hospitaller).

What the game takes from it and what it does not. A die for a destroyed unit is the tabletop's; a die at the start of every round is the tabletop's too and is left out (see below). On the tabletop a die has the value it was rolled with and stands in for one roll; here a die always stands for the best roll of the weapon's damage, and for nothing else. The numbers 1, 6 and 60 are the game's. The name is "Miracle dice" and not "Acts of Faith" because the game already has Acts of Faith: the Sororitas heroes' skill, and the Canoness's discipline, by which wounded Sisters get health back each round in both kinds of battle. Not built: the Hospitaller's Medicus Ministorum (measured, see below), the Canoness's Emperor's Grace and Rod of Office, the Battle Sisters' Simulacrum Imperialis.

## What was measured

Played win % of each class, Border clash / Warzone / Apocalypse, 20 fights a pairing (`docs/tactical-report.md`):

| | before (decision 0071) | now |
|---|---|---|
| Canoness | 60 (-8) / 73 (-4) / 29 (-16) | 64 (-9) / 69 (-5) / 31 (-16) |
| Hospitaller | 34 (-5) / 36 (-3) / 48 (+8) | 52 (+13) / 45 (+3) / 57 (+16) |
| Captain | 61 (+9) / 56 (-3) / 43 (-6) | 59 (+6) / 54 (-4) / 41 (-6) |
| Librarian | 49 (+3) / 42 (+5) / 58 (+10) | 39 (-3) / 41 (+4) / 56 (+10) |
| Warboss | 49 (-6) / 50 (-2) / 51 (+1) | 47 (-7) / 46 (-3) / 48 (-2) |
| Weirdboy | 56 (+5) / 49 (+7) / 65 (+15) | 53 (+2) / 49 (+6) / 63 (+13) |
| Chaos Lord | 42 (-9) / 31 (-13) / 45 (-13) | 42 (-10) / 26 (-14) / 44 (-15) |
| Sorcerer | 51 (+8) / 56 (+11) / 64 (+2) | 49 (+5) / 54 (+9) / 64 (+2) |
| **Adepta Sororitas** | 47 (-7) / 55 (-4) / 39 (-4) | 58 (+2) / 57 (-1) / 44 (+0) |
| **Space Marines** | 55 (+6) / 49 (+1) / 51 (+2) | 49 (+2) / 48 (+0) / 49 (+2) |
| **Orks** | 53 (-1) / 50 (+3) / 58 (+8) | 50 (-3) / 48 (+2) / 56 (+6) |
| **Chaos Space Marines** | 47 (-1) / 44 (-1) / 55 (-6) | 46 (-3) / 40 (-3) / 54 (-7) |
| Pairings won or lost outright, of 56 | 0 / 2 / 1 | 0 / 3 / 0 |

(The margin is in brackets: the share of its troops' health the winner had left, for the class when it won and against it when it lost.)

The Hospitaller is inside the band at every stage (52 / 45 / 57, from 34 / 36 / 48), and her margins turn from -5 / -3 / +8 to +13 / +3 / +16. The Canoness moves little and the right way at two stages of three: 64 / 69 / 31, from 60 / 73 / 29. The Miracle dice alone account for about four points either way for her (64 / 69 / 32 on her own row): they are a small rule, at most one die for each stack a side loses (two to four stacks in the report's armies), and that is what the measurements left room for.

What the Sororitas gain the others lose, and not evenly. With the Hospitaller mended and the Canoness still where she was, the Adepta Sororitas are now the first faction at Border clash (58, the others 46 to 50) and at Warzone (57, the others 40 to 48), where the four stood within eight and eleven points of each other before; at Apocalypse the four stand closer than they did (44 to 56, from 39 to 58). The Librarian goes from 49 to 39 at Border clash, where on his own attack he used to beat the Hospitaller 17 times in 20 and now does 7 times, and the Chaos Lord from 31 to 26 at Warzone: on his own attack he beat her 16 times in 20 and now does 11 times. Both are under Still wrong.

How the numbers were chosen. `tools/dev/pairings.gd`, played win % at Border clash / Warzone / Apocalypse; rows marked "her row" were run for that class as the attacker alone, which on main gives the same 60 / 73 / 29 and 34 / 36 / 48:

| | Canoness | Hospitaller |
|---|---|---|
| main (decision 0071) | 60 / 73 / 29 | 34 / 36 / 48 |
| a die every round and for each fallen stack, ward 15% within 3 hexes | 72 / 78 / 40 | 59 / 61 / 61 |
| a die every round and for each fallen stack, no ward (Border clash and Warzone) | 70 / 78 | 44 / 48 |
| no dice, ward 15% within 3 hexes (Border clash) | | 48 |
| a die for each fallen stack and each round for a held objective, ward 10% | 71 / 71 / 29 | 55 / 47 / 67 |
| a die for each fallen stack, ward 10% (Border clash and Warzone) | 69 / 69 | 55 / 44 |
| a die for each fallen stack, no ward (her row) | 64 / 69 / 32 | 36 / 39 / 55 |
| two dice for each fallen stack (her row) | 66 / 76 / 34 | |
| no dice, ward 10% within 3 hexes (her row) | | 48 / 37 / 57 |
| no dice, ward 30% or 20% within 1 hex (her row, Border clash and Warzone) | | 37 / 36 and 35 / 35 |
| no dice, ward 20% within 2 hexes (her row, Border clash and Warzone) | | 37 / 41 |
| no dice, tending from 60 (her row) | | 49 / 45 / 54 |
| no dice, tending from 80 (her row) | | 51 / 41 / 57 |
| no dice, tending from 40 and ward 8% (her row) | | 59 / 46 / 61 |
| a die for each fallen stack, tending from 80 (her row) | | 55 / 45 / 58 |
| a die for each fallen stack, tending from 60 (her row) | | 52 / 45 / 57 |
| a die for each fallen stack, tending from 60 (built; every pairing) | 64 / 69 / 31 | 52 / 45 / 57 |

What is left out, and why:
- **A die at the start of every round**, as on the tabletop. One die a round is worth more the smaller the battle: at Border clash a side has two stacks and seven rounds, so half its volleys would be sure ones, and at Apocalypse four stacks and twelve rounds. It lifted the Canoness where she is already strong (70 at Border clash, 78 at Warzone). The trait keeps `"per_round"` at 0 so the trial can be run again (`tr.miracle_dice.per_round=1`).
- **A die each round for a held objective** (the Battle Sisters' Simulacrum Imperialis gives one on a 4+): the same fault, since ground once taken is held for many rounds.
- **Two dice for a fallen stack**: the Canoness at 76 at Warzone.
- **Medicus Ministorum as a warding aura** (her troops near her take less damage, as the Librarian's Mental Fortress does for his). Within 3 hexes it does nothing for her at Warzone and most at Apocalypse, where she needs it least, because a ward is worth more the longer a battle lasts (her fights at Apocalypse run 16 rounds); within 1 or 2 hexes, nearer to the tabletop's one unit, it does almost nothing, because the battle AI keeps her within reach of her tending, not beside a stack. A larger tending base has the shape that was wanted: most at Border clash, least at Apocalypse.

Checked besides: the rules tests of played battles, the rules tests (showcases among them), the battlefield's UI tests, the UI smoke test, the computer player's tests and 20 random whole games through the rules all pass with the change.

## Still wrong

- The Chaos Lord is at 26 at Warzone, the lowest class of any stage, and what he loses to the Canoness and the Captain there he loses by a hair (0 and 1 wins of 20 on his own attack, at margins of -1 and -3): the heroes' duel at the end, as decision 0071 found. He is the next thing to mend.
- The Canoness is still the strongest class at Border clash (64) and Warzone (69) and the weakest at Apocalypse (31). With the Hospitaller in the band that makes the Sororitas the first faction at the two smaller stages. Her blows there outweigh a whole army of troops; at Apocalypse the psykers, who deal from the first round, are three of the four strongest classes (Sorcerer 64, Weirdboy 63, Librarian 56) and the heroes built for the blade strike their first blow in round three to five. Neither is a matter of the Sororitas' rules.
- The Librarian fell to 39 at Border clash.
- A side holds few dice: one for each stack it loses, and none in a battle it wins without losing a stack. The tabletop's die every round would make them a thing of every turn, and was too strong as measured here; a weaker die (one that does not always stand for the best roll, as on the tabletop) was not tried.
- The battle AI spends a die as soon as it adds anything, and holds a lone one back only for a stack of its own that has not had its turn. It does not save one for the heroes' duel at the end.
- The Hospitaller's fights at Apocalypse last 16 rounds on average, the longest of any class.
- From decision 0071, untouched: the battle AI swears the Oath of Moment by what could be dealt, not by what it then aims at; it keeps no troops inside a hero's aura; a hero built for the blade is nearly proof against the last troops of an army.
