# 0074: A Canoness among her Sisters: the Rod of Office and the Null Rod

Date: 2026-12-20. Played battles only: the quick battle has no ground, and nothing in it changes.

## Why

After decision 0073 the Canoness won 59 / 66 / 29% of played battles (Border clash / Warzone / Apocalypse): the lowest class at Apocalypse and the highest at Warzone. Her margin was below zero at every stage (-10 / -5 / -17), so the 66 at Warzone was made of battles won by a hair.

`tools/dev/pairings.gd`, her own row at Apocalypse (wins of 20 fights, in half of which she attacks, with the margin): Hospitaller 7 (-27), Captain 15 (+1), Librarian 3 (-26), Warboss 6 (-12), Weirdboy 4 (-32), Chaos Lord 1 (-4), Sorcerer 4 (-19). She fell in 72% of those battles. At Warzone the same row reads 12 (-19), 10 (+0), 20 (+1), 13 (-2), 11 (-12), 12 (+2), 14 (-8), and she fell in 34%.

So at Apocalypse she loses to all three psykers, heavily. One battle against the Librarian was read blow by blow. His warp blast took 272 and 288 from her troops in the first two rounds and 178 from her in each of the last three; his Scouts, Terminators and Dreadnought, with the Oath of Moment, destroyed her Seraphim in the first round; her Exorcists did not get a shot off; and her own first blow fell in round 4, when two of her four stacks were gone. A Hospitaller with the same Sisters wins 54% there: she gives one wounded stack up to 300 health back every round. The Canoness gave her army nothing on the battlefield but a Miracle die for each stack it lost.

## What changes

The Canoness's presence on the battlefield is an aura, as the Captain's and the Librarian's are (`"auras"` `"canoness"` in `data/tactics.json`), within 3 hexes of her while she lives:

- **Rod of Office.** Every stack of her own troops inside it deals 2% more damage for each of her levels, with shot and blade: 4% at level 2, 12% at level 6, 24% at level 12 (`"per_level"`; the aura has no `"pct"` to begin from). It is the Captain's kind of aura, counted the same way (`aura_at`, the unit's `"aura_pct"`, `AutoResolver.special_pct`; the forecast's `"aura"`, `"aura_lost"`, `"aura_name"`). She gains nothing by it herself.
- **Null Rod.** Powers and warp blasts take 40% less from those troops, and from her while one of her stacks stands that near (`"null"`, `"null_name"`, `"self"`; `TacticalBattle.aura_ward(u, cell, "null")`, the unit's `"aura_null_pct"`). `Powers.power_damage` adds it to what the side's faith already turns aside (`"resist_pct"`: the heroes' skill Acts of Faith, 25% at its higher ranks), up to the cap `Powers.MAX_RESIST` (75%). It does nothing against a shot or a blow.

**The battle AI** is unchanged. It weighs a blow from inside an aura above one from beyond it, as since decision 0066, and it weighs a power by `power_damage`, which now counts the Null Rod. It does not keep troops near her on purpose.

**The screen.** The gilt line and rings of an aura that adds damage are hers too. On her turn the line under the field names both rods and their numbers; her card and the cards of the stacks inside her reach say "Rod of Office +12%" and "Null Rod 40%"; the plate over an enemy says what the Rod adds to a shot or a blow, or that it goes without; the plate of a power aimed at a stack near her says "Null Rod: powers take 40% less from it". A card's notes now take two rows when one cannot hold them (`TacticalScene._note_rows`): they had been running off the card since decision 0071.

**Words.** The codex page "A Captain among his men" has her rules with the data's numbers, and her class page says both; showcase "A Canoness among her Sisters" (build 2026-12-21: against a Weirdboy, and against a Librarian).

## Sources

On the tabletop, in the 10th edition (Wahapedia, read 2026-12-20, https://wahapedia.ru/wh40k10ed/factions/adepta-sororitas/Canoness; the page was read through a tool that sums up, which marked these two lines as quoted):

- Rod of Office: "Each time a model in the bearer's unit makes an attack, re-roll a Hit roll of 1."
- Null Rod: "Models in the bearer's unit have the Feel No Pain 4+ ability against mortal wounds and Psychic Attacks."

What the game takes from them and what it does not. Both are wargear that works on the unit she leads; the game has no attached units, so both work within 3 hexes of her, as the Captain's Rites of Battle does. A Feel No Pain of 4+ turns aside half; the game's 40% comes on top of the 25% her Acts of Faith already turn aside. A re-roll of 1s is worth about a sixth more hits at any level; the game's Rod grows with her level because the numbers needed it (below). **On the tabletop a Canoness carries one rod or the other**: the Null Rod is an option with the chainsword, the Rod of Office with a plasma pistol and a power weapon. The game's Canoness carries both. Her other datasheet abilities are not built: The Emperor's Grace (once a battle, a 2+ invulnerable save for a phase) and Sacred Command (a Stratagem for 1 CP less).

## What was measured

Played win % of each class, Border clash / Warzone / Apocalypse, 20 fights a pairing (`docs/tactical-report.md`), with the margin in brackets:

| class | before (0073) | now |
|---|---|---|
| **Canoness** | 59 (-10) / 66 (-5) / 29 (-17) | 60 (-7) / 66 (-6) / 53 (-8) |
| Hospitaller | 49 (+10) / 39 (+0) / 54 (+14) | 49 (+11) / 37 (-1) / 55 (+15) |
| Captain | 57 (+5) / 50 (-6) / 38 (-6) | 59 (+6) / 50 (-6) / 38 (-6) |
| Librarian | 35 (-5) / 40 (+3) / 55 (+10) | 35 (-5) / 40 (+3) / 53 (+9) |
| Warboss | 46 (-7) / 43 (-7) / 46 (-2) | 46 (-7) / 41 (-7) / 39 (-4) |
| Weirdboy | 52 (+1) / 50 (+5) / 63 (+12) | 50 (+0) / 54 (+7) / 57 (+10) |
| Chaos Lord | 49 (-7) / 44 (-7) / 54 (-11) | 49 (-7) / 44 (-7) / 53 (-11) |
| Sorcerer | 49 (+5) / 53 (+8) / 63 (+1) | 49 (+5) / 51 (+7) / 56 (-1) |

By faction:

| faction | before (0073) | now |
|---|---|---|
| Adepta Sororitas | 54 (+0) / 53 (-3) / 42 (-2) | 55 (+2) / 52 (-4) / 54 (+4) |
| Space Marines | 46 (+0) / 45 (-2) / 47 (+2) | 47 (+1) / 45 (-2) / 46 (+2) |
| Orks | 49 (-3) / 47 (-1) / 55 (+5) | 48 (-4) / 48 (+0) / 48 (+3) |
| Chaos Space Marines | 49 (-1) / 49 (+1) / 59 (-5) | 49 (-1) / 48 (+0) / 55 (-6) |

Pairings won or lost outright, of 56 a stage: 0 / 2 / 1 before, 0 / 2 / 1 now.

The quick battle's column of the report did not move by a point, as it should not. At Apocalypse the three psykers come down with her rise (Weirdboy 63 to 57, Sorcerer 63 to 56, Librarian 55 to 53), and the four factions stand at 54 / 46 / 48 / 55 there, where they stood at 42 / 47 / 55 / 59.

How the numbers were chosen. `tools/dev/pairings.gd`, the Canoness's own row, Border clash / Warzone / Apocalypse:

| variant | Canoness |
|---|---|
| main (decision 0073) | 59 / 66 / 29 |
| a ward of 20% against every kind of damage, 3 hexes, she too | 78 / 70 / 46 |
| Null Rod 50%, 3 hexes, nothing else | 63 / 67 / 39 |
| Null Rod 50%, 5 hexes, nothing else | 64 / 66 / 43 |
| Rod of Office 17% at every level, nothing else | 61 / 60 / 39 |
| Rod of Office 2% a level, nothing else | 57 / 67 / 44 |
| Rod of Office 3% a level, nothing else | 59 / 64 / 42 |
| Rod of Office 2% a level and Null Rod 50% | 60 / 67 / 59 |
| Rod of Office 1.5% a level and Null Rod 40% | 59 / 64 / 49 |
| Rod of Office 2% a level and Null Rod 40% (built) | 60 / 66 / 53 |

- A ward against every kind of damage, the Librarian's kind, lifts her most at Border clash, where she needed nothing (78).
- Each rod alone lifts Apocalypse by 10 to 15 points and no further. The Rod of Office wins her the fights against the Warboss and the Captain and none against the psykers (Librarian 4, Weirdboy 6, Sorcerer 4 of 20 at 3% a level); the Null Rod wins her fights against the psykers and none of the others.
- A Rod of the tabletop's size at every level (17%) gives the least at Apocalypse, so the Rod grows with her level: her troops are 1.5 times her own health at Border clash and Warzone and 2.2 times at Apocalypse, and what she adds to them should grow with them.
- Together at 2% a level and 50% she won 59% at Apocalypse; 40% was kept (53). The row moves by about 4 from one changed pairing alone, so the numbers between were not searched further.
- Border clash and Warzone hardly move in any variant with both (59 to 60, 64 to 67). Her 66 at Warzone is still there. It is made of close battles: the report's margin says how close.

## Still wrong

- The Warboss falls to 39 at Apocalypse (was 46): of the 20 fights of her row against him there he used to win 14 and now wins none. He and the Captain (38) are the lowest classes of that stage now; the Hospitaller at Warzone (37) and the Librarian at Border clash (35) are the lowest of theirs. A class's share still moves by about 4 from one changed pairing alone.
- The Canoness's 66 at Warzone is untouched, with a margin of -6: close battles that she wins more often than not. Nothing tried here lowered it, and nothing was tried that takes from her.
- The battle AI does not keep troops inside any aura, hers included: her Seraphim still fly out of her reach in the first round and are shot down there. The numbers above are with that AI.
- The plate of a power that strikes several stacks (a line, an area, a chain) gives its sum and does not name the Null Rod; only the plate of a power aimed at one stack does.
- The Emperor's Grace and Sacred Command are not built. Neither is a choice between the two rods, which the tabletop makes her take.
- From earlier decisions, unchanged: a hero who still has troops declines a duel he would win on health; the battle AI swears the oath by what could be dealt, not by what it then aims at; `_standing_risk` credits blades with answering fire; the other side's AI ignores a Waaagh! not yet called; the Nobz have no rule of their own; armies of second dwellings are not in the report.
