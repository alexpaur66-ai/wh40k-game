# 0066: A Captain among his men

Date: 2026-12-20. Played battles only: the quick battle has no ground and is unchanged.

## Why

After decision 0065 the Space Marines won 27 / 36 / 39% of their played battles (Border clash / Warzone / Apocalypse) and the Captain 19 / 36 / 31%, where the quick battle gives him 46 / 41 / 50%. Three probes of ten fights a pairing said where that comes from.

- **The troops.** With both heroes taken off the field, the four factions' default lines won 63 / 43 / 53% (Sisters), 23 / 60 / 30% (Marines), 100 / 87 / 97% (Orks) and 13 / 3 / 30% (Chaos). An army is bought by price, and the prices were set by the quick battle, where a shooter is never struck back by a blade. On the battlefield the Orks' cheap bodies reach the guns in two rounds, and a shooter with an enemy beside it deals three quarters of its damage. The Marines pay most for each body and lose most by that.
- **The heroes even it out, unevenly.** A Captain leading the Orks' troops won 73 / 53 / 100%, a Warboss leading the Marines' 6 / 9 / 3%. So the factions' totals hide two errors that cancel: strong troops under weak heroes (Orks) and the reverse (Marines, Chaos).
- **The end of a battle.** Most played battles end with the winner's troops dead and two heroes facing each other. The Captain and the Canoness have the same build and nearly the same numbers at level 6, but she casts Divine Guidance (50% more damage) on herself and he casts Armour of Contempt (a shield): in one such duel she dealt 113 to 149 a blow to his 60 to 85, and at Warzone she won every battle against him.

What the Marines have on the tabletop and lacked here is a line that fights as one around its Captain, and Marines who are no easier to kill with an axe in their face than at range.

## What changes

**Rites of Battle.** A hero whose class is listed in `"auras"` in `data/tactics.json` (the Captain) lays an aura on his own troops (`TacticalBattle.aura_of`, `aura_at`, `aura_hero`).
- While he lives, every stack of his troops standing within `"reach"` hexes of him (3) deals more damage with shot and blade, with fire back and blows back too: `"pct"` percent (30) and `"per_level"` (3) more for each of his levels. That is 36% at level 2, 48% at level 6 and 66% at level 12.
- The hero gains nothing by it himself, and it ends the moment he falls.
- It follows him: each stack carries `"aura_pct"`, set again whenever anyone moves, is hurled or falls (`_refresh_auras`), and counted with the other percentages of a blow (`AutoResolver.special_pct`; the quick battle never sets it).
- A forecast says `"aura"` (what it adds where the blow would be struck from), `"aura_lost"` (the stack stands in the aura now and would strike from beyond it) and `"aura_name"`.

On the tabletop this was the Captain's aura of the same name: in the 9th edition, friendly Core units of his Chapter near him re-roll hit rolls of 1, and the Captain himself does not gain by it (Warhammer Community, "Core Units and Characters", 16 September 2020, https://warhammer-community.com/2020/09/16/core-units-and-characters). In the 10th edition datasheet as Wahapedia gives it, Rites of Battle lowers the cost of a Stratagem instead (https://wahapedia.ru/wh40k10ed/factions/space-marines/Captain.html). Here it is the older aura, and far stronger than a re-roll of ones so that it is seen and worth standing in. His powers' discipline bears the same name; the aura is not a power and costs nothing.

**Close quarters.** The Space Marines' Tactical Marines, Intercessors and Dreadnought carry the trait `normal_melee`: hand to hand they deal their full damage, where other shooters deal `shooter_melee_pct` (75%). The trait was in the rules since decision 0012, which gave it to no faction unit because it tilted that battlefield toward the Marines; on the battlefield of decisions 0060 to 0065 they are the ones who need it. Scouts, Hellblasters and the Land Raider stay ordinary shooters.

**The battle AI** is unchanged. It reads the forecast, so it already weighs a blow struck inside the aura above one from beyond it. It does not walk the Captain after his line as it walks the Hospitaller (see below).

**The screen.** On the turns of the Captain's side a gilt line runs around the hexes he reaches and a gilt ring lies under each stack inside it. The plate over an enemy says "Rites of Battle: +48%", or "Beyond its hero's reach: no Rites of Battle" for a blow that would leave it. The Captain's card and the cards of the stacks inside say "Rites of Battle +48%", and on his own turn the line under the field says what his presence does. Close quarters is on the cards of the troops who have it.

**Words.** The codex has a new page of the rules of war, "A Captain among his men", with both rules and the data's numbers, and the Captain's own page says what he does on the battlefield. The battlefield's hint has a sentence. The showcase "A Captain among his men" (build 2026-12-21) stages a Captain of level 8 inside a gun line against the Orks' charge or Chaos's guns.

## What was measured

Played win % with the margin in brackets (tactical report, 20 fights a pairing), Border clash / Warzone / Apocalypse:

| | decision 0065 | now |
|---|---|---|
| Captain | 19 (-17) / 36 (-15) / 31 (-13) | 45 (-1) / 41 (-14) / 35 (-6) |
| Librarian | 34 (-10) / 36 (+0) / 46 (+9) | 37 (-8) / 32 (-1) / 51 (+12) |
| Space Marines | 27 (-14) / 36 (-8) / 39 (-2) | 41 (-5) / 37 (-8) / 43 (+3) |
| Adepta Sororitas | 62 (+7) / 65 (+3) / 51 (+0) | 54 (+1) / 66 (+3) / 46 (-4) |
| Orks | 62 (+4) / 53 (+1) / 61 (+9) | 55 (-1) / 51 (+0) / 61 (+8) |
| Chaos Space Marines | 49 (+2) / 48 (+3) / 58 (-7) | 45 (-1) / 47 (+2) / 56 (-7) |

At Border clash the four factions now stand between 41 and 55% (27 to 62 before) and no pairing is won or lost outright (3 of 56 before). Outright pairings at Warzone and Apocalypse: 7 and 3 of 56 (8 and 3). An average battle lasts 8.9 rounds (9.1) and resolves in 143 ms.

The Captain's row alone, in probes of ten fights a pairing (his row was 14 / 37 / 34% there before):

| trial | Captain |
|---|---|
| Close quarters alone (Tactical Marines, Dreadnought) | 23 / 31 / 31 |
| aura 30%, 3 hexes, alone | 30 / 34 / 36 |
| aura 30%, 2 hexes, alone | 21 / 36 / 34 |
| aura 30%, 3 hexes, with Close quarters | 36 / 40 / 40 |
| aura 45%, 3 hexes, with Close quarters | 43 / 40 / 37 |
| aura 60%, 3 hexes, with Close quarters | 57 / 46 / 41 |
| **aura 30% and 3% a level, 3 hexes, with Close quarters (built)** | 41 / 36 / 44 |
| aura 20% and 8% a level (116% at level 12) | 41 / 46 / 63 |

Tried and dropped:
- **The battle AI walking the Captain after his line**, as it walks the Hospitaller: 39 / 34 / 29% against 36 / 40 / 40% without (aura 30%, 3 hexes), and 36 / 24 / 21% with a reach of 2. A warrior who walks instead of striking gives more away than his aura brings.
- **A stronger Armour of Contempt** (a shield of 40% of a unit's health for 25%): with the aura and Close quarters the Captain came to 46 / 44 / 57%. It is a power, so it would move the quick battle and the Skirmish report too; it is left for a pass over the warriors' powers.
- **Three more attack for the Captain** (12, as the Canoness has): 29 / 40 / 34% alone. It does not touch what decides his battles.
- **Close quarters for Scouts** as well: no measurable difference (40 / 40 / 46 against 41 / 36 / 44).
- **Rules that would take the Orks' line down for everybody** (no charge bonus, shooters at full strength hand to hand, Overwatch at full strength, no loss beyond a weapon's reach): with any one of them the Orks' troops alone still won 61 to 89% of their battles.

## Still wrong

- Warzone has not moved: the Canoness wins 82% there (64 at Border clash) and the Captain loses every duel to her. Her Divine Guidance on herself, and what a hero's own blows are worth once the troops are gone, is the next piece; lowering Divine Guidance to 30% alone changed nothing (64 / 80 / 34 in a probe).
- The Librarian (37 / 32 / 51) and the Chaos Lord (33 / 31 / 48) are below the others at Warzone.
- Troops alone, the Orks' line still beats every other. The heroes hide it. A played battlefield that is fair without heroes needs either prices of its own or rules that give the guns what the quick battle gives them, and neither was tried here.
- The battle AI's troops do not seek the aura when they only move; a person will.
- Only the Captain has an aura. The data takes any class (`"auras"`), so the Chaos Lord's and the Warboss's can follow without new rules.
- Lairs and sieges were not replayed by hand with a Captain.

## Tests

`tests/tactical_tests.gd` `test_a_captain_among_his_men` (who has the aura, whom it reaches, what the forecast and the blow count, that it follows him and ends with him, Close quarters, and that the quick battle knows none of it); `tests/ui_rites.gd`, run by `tests/ui_tactical.gd` (alone: `-- only=rites`); `tests/showcase_tests.gd` `_rites`; `tests/ui_explain.gd` (eight pages of rules, the Captain's own page).
