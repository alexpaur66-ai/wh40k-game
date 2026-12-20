# 0075: The Captain and the Warboss at Apocalypse: measured, and nothing built

Date: 2026-12-20. No rule, number or screen of the game changes. This records what was measured, so that it is not measured again, and adds the two tools that measured it.

## Why

After decision 0074 every hero class wins between 35% and 66% of played battles at every Skirmish stage (`docs/tactical-report.md`), and every faction between 45% and 55%. The lowest classes were the Librarian at Border clash (35), the Hospitaller at Warzone (37), and the Captain (38) and the Warboss (39) at Apocalypse. This piece set out to lift the last two.

`tools/dev/pairings.gd`, at Apocalypse (wins of 20 fights, in half of which the row's class attacks, with the margin):

| row | Canoness | Hospitaller | Captain | Librarian | Warboss | Weirdboy | Chaos Lord | Sorcerer | all |
|---|---|---|---|---|---|---|---|---|---|
| Captain | 4 (+0) | 9 (-24) | . | 8 (-12) | 17 (+10) | 11 (-14) | 1 (+1) | 3 (-4) | 38% |
| Warboss | 1 (-6) | 8 (-16) | 6 (-6) | 12 (-10) | . | 10 (-2) | 6 (+9) | 12 (+3) | 39% |

The Captain's worst pairings (Canoness, Chaos Lord, Sorcerer) end at a margin near zero: both armies spent, and the last blows between the heroes decide. One battle against the Canoness was read blow by blow: he cast powers in rounds 1 to 3, struck first in round 4, and lost the duel in round 13 with her on 122 health of 1285. At level 12 the Warboss has defence 31 where the Captain, the Canoness and the Chaos Lord have 55 or 56 (he gains 1 a level, they gain 3), and health 1212 against the Captain's 1305; his troops have 5674 health where the Captain's have 3032.

## What was tried

Each line is the class's share of played battles won at Border clash / Warzone / Apocalypse, from its own row of `tools/dev/pairings.gd` on main as it stands after decision 0074. Before: Captain 59 / 50 / 38, Warboss 46 / 41 / 39, Librarian 35 / 40 / 53.

**Rules from the datasheets.**

- *Finest Hour* for the Captain, built as the Chaos Lord's Chance for Glory is (once a battle, on his turn, his blows hand to hand deal more until the round ends): at +50% 70 / 69 / 38, at +75% 68 / 68 / 41. One strong round is worth most in a small battle, where he was strong already, and nothing at Apocalypse. The same was found of a Miracle die every round in decision 0072.
- *Might is Right* for the Warboss, as an aura on his troops within 3 hexes: 20% more damage 51 / 45 / 41, 2% for each of his levels 49 / 44 / 43. Small, because his troops seldom stand near him (the table below).

**The battle AI.**

- A hero who joins the fight sooner (`BattleAI.HERO_GUARD` 1.5, 2.5, and never held back; Apocalypse only, whole table): no class moved by more than 3. The blade heroes' late first blow at Apocalypse is not caution: they spend the first rounds casting.
- A Librarian who walks to where his Mental Fortress covers most of his troops, as the Hospitaller keeps with hers (whole tables): 30 / 24 / 46, and he fell in 95% and 86% of his battles at the first two stages. With his line he is within reach of everything. Decision 0066 found the same of walking the Captain back to his.

**Numbers of the classes** (`data/heroes.json`, which both kinds of battle share).

| what a level gives | Border clash | Warzone | Apocalypse |
|---|---|---|---|
| Warboss, defence 1.5 (is 1) | 46 | 50 | 45 |
| Warboss, defence 2 | 47 | 63 | 53 |
| Warboss, defence 3 | 54 | 84 | 61 |
| Warboss, health 32 (is 28) | 44 | 47 | 44 |
| Warboss, health 36 | 44 | 59 | 54 |
| Captain, attack 4 (is 3) | 60 | 62 | 52 |
| Captain, health 36 (is 30) | 60 | 67 | 48 |
| Captain, damage 2.5 (is 2) | 61 | 68 | 49 |

A step of one point of defence a level moves the Warboss by 22 points at Warzone: many of his battles there end in a duel at a margin near zero, and a small number decides all twenty fights of a pairing at once.

The two mildest together (Warboss defence 1.5 a level, Captain attack 4 a level), every class, whole tables:

| class | before | with both |
|---|---|---|
| Canoness | 60 / 66 / 53 | 61 / 60 / 45 |
| Hospitaller | 49 / 37 / 55 | 49 / 33 / 52 |
| Captain | 59 / 50 / 38 | 60 / 63 / 51 |
| Librarian | 35 / 40 / 53 | 35 / 38 / 50 |
| Warboss | 46 / 41 / 39 | 47 / 50 / 41 |
| Weirdboy | 50 / 54 / 57 | 51 / 52 / 57 |
| Chaos Lord | 49 / 44 / 53 | 49 / 38 / 50 |
| Sorcerer | 49 / 51 / 56 | 49 / 49 / 56 |

What the two gain the others lose: the Hospitaller falls out of the band at Warzone (33) and the Chaos Lord to 38 there. The lowest class of each stage goes from 35 / 37 / 38 to 35 / 33 / 41 and the highest from 60 / 66 / 57 to 61 / 63 / 57. That is a different table, not a better one.

## What it means

- Played battles are balanced as closely as this way of measuring can tell. A class's share moves by about 4 from one changed pairing alone (decision 0074), and by far more where its battles end in duels at a margin near zero. Another change of a few points to one class would be chasing that.
- So nothing is changed. The next pieces of the rebuild should be chosen for what they add to play, not for these numbers; the tactical report is read after each, as before, to see that nothing leaves the band.

## What was found on the way

**Where the heroes stand** (`tools/dev/hero_place.gd`, new): the share of a class's troops' shots and blows struck within reach of their hero (its aura's reach, 3 hexes), and the round in which the hero first chose to strike hand to hand on its own turn, in the battles in which it did (a blow it only answers with is not counted), over 28 battles a stage.

| class | strikes near the hero | hero's first blow of its own |
|---|---|---|
| Canoness | 58 / 50 / 50% | round 2.6 / 2.0 / 3.6 |
| Hospitaller | 59 / 56 / 67% | round 5.4 / 7.8 / 9.3 |
| Captain | 59 / 61 / 51% | round 2.2 / 2.0 / 4.5 |
| Librarian | 8 / 20 / 38% | in 2, 4 and 5 battles of 28 |
| Warboss | 18 / 28 / 19% | round 3.7 / 4.0 / 5.0 |
| Weirdboy | 5 / 5 / 10% | in 3, 0 and 3 battles of 28 |
| Chaos Lord | 50 / 51 / 63% | round 2.4 / 2.3 / 4.9 |
| Sorcerer | 41 / 27 / 59% | in 1, 2 and 13 battles of 28 |

The Captain's and the Canoness's auras reach about half of what their troops strike. The Librarian's Mental Fortress covers 8% of his troops' strikes at Border clash and 20% at Warzone: he stands behind and they walk away from him. Keeping him with them costs more than the ward gives (above), so an aura for a psyker is worth little unless it reaches far. The Orks leave their Warboss behind in the same way.

**What the powers are worth in played battles** (`tools/dev/pairings.gd -- only=<class> nopow=<class>`, new option: the class without its powers). The Captain without his stratagems wins 54 / 54 / 34, with them 59 / 50 / 38: they add almost nothing on the battlefield. The Warboss without his wins 25 / 21 / 25, with them 46 / 41 / 39. A throwaway probe over 14 battles a stage counted what the Captain casts: at Border clash and Warzone only Armour of Contempt, Scions of Guilliman and his Oath of Moment (he cast no higher power there); at Apocalypse Combat Doctrines, Orbital Bombardment (397 damage a cast over everything it hits, where one of his blows deals 193), Combat Revival and Armour of Contempt. His powers are the first place to look when the Captain is next worked on; they belong to both kinds of battle, so the skirmish report must be read with them.

## Sources

Wahapedia, Warhammer 40,000 10th edition, read 2026-12-20 through a tool that quotes short passages and paraphrases the rest (the Warboss page from a copy stored on 2026-12-19).

- Warboss: "While this model is leading a unit, each time a model in that unit makes a melee attack, add 1 to the Hit roll." (Might is Right, quoted). Da Biggest and da Best (paraphrased): while the Waaagh! is active his melee weapons have 4 more attacks; built in decision 0070. Invulnerable save 5+.
- Captain: Finest Hour (paraphrased): once per battle, at the start of the Fight phase, 3 more attacks for his melee weapons, which gain Devastating Wounds until the phase ends. Rites of Battle (paraphrased): once a battle round a Stratagem aimed at his unit costs 1 CP less. Invulnerable save 4+.

Neither Finest Hour nor Might is Right is in the game.

## Tools

- `tools/dev/hero_place.gd`: the table above; `only=<class>`, `stage=N`, `seeds=N`.
- `tools/dev/pairings.gd` takes `lvl.<class>.<stat>=N` (what a class gains a level), `base.<class>.<stat>=N` (what it begins with; for `damage`, the low end of its range) and `nopow=<class>` (that class without its powers).

## Still wrong

- The Captain's powers add almost nothing in played battles.
- The Librarian's Mental Fortress seldom covers his troops at the first two stages; the battle AI keeps no troops inside any aura.
- A pairing that ends in a duel at a margin near zero is decided twenty times over by one small number. The tactical report's margin shows it; nothing damps it.
- From earlier decisions, unchanged: the Canoness's 66 at Warzone; a hero who still has troops declines a duel he would win on health; the battle AI swears the oath by what could be dealt, not by what it then aims at; `_standing_risk` credits blades with answering fire; the other side's AI ignores a Waaagh! not yet called; fifteen troops have no rule of their own beyond their faction's (among them Nobz, Boyz, Battle Sisters, Retributors, Chaos Space Marines, Helbrute, Deff Dread, Land Raider); armies of second dwellings are not in the report.
