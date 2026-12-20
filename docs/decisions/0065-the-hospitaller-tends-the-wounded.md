# 0065: The Hospitaller tends the wounded

Date: 2026-12-20. Played battles only: the quick battle has no ground and is unchanged.

## Why

After decision 0064 the Hospitaller won 27 / 19 / 30% of her played battles (Border clash / Warzone / Apocalypse, margins -13 / -13 / -15), where the quick battle gives her 51 / 37 / 54%. She is the Sisters' support hero: attack 7 and one more a level against the Canoness's 12 and three. What she brings is Acts of Faith, which mend a capped share of every stack's wounds each round wherever it stands, and her hymns. On the battlefield that left a player nothing to do with her but cast, or walk her into a fight she loses.

Decision 0064 said that more healing of the kind she has was not the answer: before guns answered a charge, a trial of a free heal each round (10 health and 20 a level, to the most wounded stack within two hexes) left her at 10 / 12 / 29% in a probe of six fights a pairing, because her line was cut down before any healing counted. With Overwatch the line stands longer, and the same probe on the rules of 0064 said otherwise: from 31 / 19 / 24% to 43 / 33 / 50% with that heal, and to 60 / 45 / 62% with 20 and 30 a level within three hexes. So healing by hand, which asks where she stands and whom she picks, is built now.

## What changes

**Tending.** A hero whose class is listed in `"tenders"` in `data/tactics.json` (the Hospitaller) tends the wounded on the battlefield (`TacticalBattle.TEND`, `tend_of`, `tend_targets`, `tend_amount`).
- Once a round she gives one wounded stack of her own troops within `tend_reach` hexes (3) its health back: `tend_base` (10) and `tend_per_level` (20) more for each of her levels, never more than the stack is missing.
- Troops of that stack who fell stand up again as far as the health reaches, as with every healing in the game. A stack that is destroyed is not tended, nor is a hero, nor a stack that nothing can heal (`no_heal`).
- It is free and leaves the hero its turn, like a psyker's warp blast: tend first, then move, strike or cast. A move ends the turn, so she cannot walk first and tend after.
- It is on the hero's list of powers (`abilities`: "Tend the wounded", kind `heal`, aimed at one of her own), is ordered as `{"type": "cast", "power": "tend", "target": uid}`, and is told as a `heal` event marked `"tend"` with `"from"`, `"slot"` and `"raised"`, so replays that know Acts of Faith's heal know it.
- A Canoness, who may learn Acts of Faith too, tends nobody: it belongs to the class, not to the skill.

On the tabletop the Hospitaller does this for the unit she leads: in the 10th edition datasheet as Wahapedia gives it, "Sacred Healing" returns destroyed models to that unit in her Command phase, and "Medicus Ministorum" gives its models Feel No Pain 5+ (https://wahapedia.ru/wh40k10ed/factions/adepta-sororitas/Hospitaller). Here "the unit she leads" is whichever stack stands within three hexes of her.

**The battle AI.** A hero who tends does that first, for the stack the health is worth most to (`BattleAI._mend_worth`: the share of its strength that returns, shooters a little more). It keeps up with its line: when a hex it may walk to has half as much again of its troops within its reach (`_tend_post`, `_tend_near`, `TEND_KEEP_UP`; the wounded count up to twice), it walks there before it casts or strikes, and with nothing better to do it stands where most of its troops are within reach rather than walk at the enemy. It still strikes when the exchange is good.

**The screen.** On the Hospitaller's turn the wounded she can reach are ringed in green and the line under the field says to click one. Over one, the plate says "Tend the wounded", how much health it restores, how many of the fallen stand up and that the hero keeps her turn; a click tends it. A wounded stack too far away says so, and after she has tended, that she has. "Tends the wounded" rises over her, a thread of light runs to the stack and it glows as with any healing. Her card says "Tends N", and the list of powers offers it for free.

**Words.** The codex has a new page of the rules of war, "Tending the wounded", with the data's numbers, and the Hospitaller's own page says what she does on the battlefield. The battlefield's hint has a sentence. The showcase "The Hospitaller tends the wounded" (build 2026-12-21) stages her behind a line against the Orks' charge or the Marines' guns.

## What was measured

The Hospitaller's played win % with her margin in brackets (tactical report, 20 fights a pairing):

| | Border clash | Warzone | Apocalypse |
| --- | --- | --- | --- |
| decision 0064 | 27 (-13) | 19 (-13) | 30 (-15) |
| 20 and 30 a level, the AI walking to the wounded only when none is in reach | 63 (+22) | 50 (+12) | 70 (+24) |
| 10 and 20 a level, the same AI | 56 (+14) | 41 (+5) | 61 (+16) |
| 15 and 25 a level, the AI keeping up with the line and keeping her out of harm, as it keeps a hero whose troops can win without it | 51 (+16) | 41 (+7) | 61 (+18) |
| 10 and 20 a level, the same AI | 49 (+13) | 38 (+3) | 55 (+12) |
| as built: 10 and 20 a level, keeping up with the line, free to strike | 54 (+16) | 48 (+10) | 55 (+13) |
| her quick battles | 51 | 37 | 54 |

20 and 30 a level made her the strongest class at Apocalypse and took the Sororitas to 66 / 65 / 57% as a faction. 10 and 20 a level puts her played battles where her quick battles are. Keeping her out of harm, as the AI keeps a hero whose troops can win without it, cost her 5 and 10 points at Border clash and Warzone (49 / 38 / 55% against 54 / 48 / 55%): her blows are still wanted, so she is only kept with her line.

Played win % by faction with the margin in brackets (Sororitas, Space Marines, Orks, Chaos):

| | Border clash | Warzone | Apocalypse |
| --- | --- | --- | --- |
| decision 0064 | 52 (-6), 33 (-7), 63 (+6), 52 (+6) | 53 (-8), 43 (-1), 54 (+3), 50 (+4) | 42 (-12), 42 (+2), 65 (+12), 59 (-4) |
| now | 62 (+7), 27 (-14), 62 (+4), 49 (+2) | 65 (+3), 36 (-8), 53 (+1), 48 (+3) | 51 (+0), 39 (-2), 61 (+9), 58 (-7) |

The Sororitas gain 10 / 12 / 9 points as a faction: the Hospitaller gains 27 / 29 / 25 and the Canoness loses 7 / 4 / 8. The Space Marines, who were the weakest already, lose 6 / 7 / 3. Pairings won or lost outright: 3 / 8 / 3 of 56 (3 / 13 / 6). A played battle lasts 9.1 rounds on average (8.8) and takes 163 ms to resolve (148). `tools/dev/battle_shape.gd -- seeds=3` (144 battles a stage) counts 0 / 1 / 3 battles at the round limit where it counted 0 / 0 / 2; the share of shots in the troops' turns barely moves (40 / 40 / 41%, from 40 / 38 / 39%).

`tests/rules_fuzz.gd -- games=20` passes. The quick battle, and so the skirmish, balance and computer reports, are untouched: computer players resolve their battles there.

## What is still wrong

- The Sororitas are now the strongest faction at Border clash and Warzone (62 and 65%), because the Canoness was too strong already (69 / 82 / 46%) and the Hospitaller no longer pulls the faction down. The widest gap between two factions is 35 / 29 / 22 points (30 / 11 / 23 after decision 0064).
- The Space Marines win 27 / 36 / 39% and the Captain 19 / 36 / 31%. Every piece that helped a gun line helped the Sisters more than them. They and the Canoness are the next piece.
- Four battles of 432 reach the round limit (two before): a line that is tended lasts longer.
- The AI's Hospitaller tends the stack the health is worth most to now. It does not look ahead to the stack the enemy is about to charge, and it does not hold a hymn back to walk first.
- A person cannot walk and then tend: tending comes before the move. It reads as a rule, but nobody has played it by hand yet.
- Only the Sororitas have such a hero. An Apothecary or a Painboy is not a hero class in this game.
- Lairs and sieges were not replayed by hand with the rule.

## Tests

`tests/tactical_tests.gd` `test_tending`: the data's numbers, who tends and who does not, the reach, what is refused, the health and the fallen who stand up, the event, the turn she keeps, once a round and again with the next, a scratch and a whole stack, a stack nothing can heal, the AI tending first where the health is worth most, walking to the wounded and keeping with her troops, a Hospitaller alone. `tests/ui_tend.gd` (run by `ui_tactical.gd`, alone with `-- only=tend`): the plate's words over a wounded stack, the stack too far away, the list of powers, one click, the turn she keeps, the second click. `tests/showcase_tests.gd` `_tending`: the note's numbers are the data's, she tends in every battle the officers play and wins. `tests/ui_explain.gd`: the rules page and the Hospitaller's own page say it with the data's numbers, the Canoness's page does not.
