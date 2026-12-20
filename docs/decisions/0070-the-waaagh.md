# 0070: The Waaagh!, and the Paragon Warsuits

Date: 2026-12-20. Played battles only: the quick battle is unchanged.

## Why

After decision 0069 four units still had no rule of their own on the battlefield: Boyz, Nobz, Meganobz and Paragon Warsuits. Three of them are Orks, and on the tabletop every Ork on that list has one rule in common that no other faction has: once a battle the whole army surges. Like the dark pact it is a thing to decide, here once and for the whole side: when to spend it (Saša, 2026-12-14: every fight feels the same).

The Orks were also the strongest faction at Apocalypse (60), so the rule was built small and weighed at every stage.

## What changes

**The Waaagh!** (trait `waaagh` in `data/tactics.json`: Gretchin, Boyz, Nobz, Stormboyz, Burna Boyz, Meganobz; and the Warboss and the Weirdboy through `"hero_traits"`). Once a battle, on the turn of any of its stacks that carry the trait, a side may call the Waaagh!: the order `{"type": "waaagh"}`. The stack that raised the shout keeps its turn. Until the round ends every living stack of that side with the trait walks 2 hexes farther (`"move"`) and strikes 10% harder hand to hand (`"pct"`), its blows back too. `TacticalBattle.waaagh_on`, `waaagh_called`, `waaagh_problem`, `waaagh_gift`, `waaagh_mult`, `_call_waaagh`, `_end_waaagh`; the event `{"t": "waaagh", "side", "from", "slots"}`; a melee forecast says `"waaagh"`, the `hit` carries `"waaagh"`.

**Krumpin' Time** (trait `krumpin_time`: Meganobz). While the Waaagh! is on they take 25% less damage (`"ward_pct"`; the unit's `"field_ward_pct"`, which `Powers.taken_multiplier` adds to a power's ward).

**Da Biggest and da Best** (trait `da_biggest`: the Warboss). While the Waaagh! is on his blows hand to hand deal 25% more instead of 10% (`"pct"`).

**Righteous Paragons** (trait `righteous_paragons`: Paragon Warsuits). Their blows deal 50% more damage to a vehicle or a monster (`"pct"`; `Powers.is_big`: `"vehicle"` or, new, `"monster"` in `data/units.json`, set on the Carnifex, the Hive Tyrant and the Great Unclean One; the unit's `"big_game_pct"`, counted by `AutoResolver.special_pct`; the forecast's `"big_game"`).

**The battle AI** calls the Waaagh! in the round in which at least half of its side's blades, by health, can still land a blow worth striking with it (`BattleAI._calls_waaagh`, `_lands_a_blow`, `WAAAGH_SHARE`): it weighs each blade's best blow with the Waaagh!'s longer walk and harder blow as that blade's own turn would weigh it, and counts the stacks that have had their turn as lost to it.

**The screen.** G, or the button "Waaagh!" among the orders, calls it on the turn of a stack that carries it; the line under the field offers it with what it gives and, once called, says that it is on. The shout rises over the field, the ground shakes, and until the round ends a green ring lies under every stack it carries. Their cards show the longer walk ("6+2"). The plate over an enemy says "Waaagh!: +10% hand to hand", "The Waaagh! is on it: it takes 25% less" over the Meganobz, and "Righteous Paragons: +50% against vehicles and monsters". The cards name the traits. G is in the settings' list of keys.

**Words.** Codex rules page "The Waaagh!" (twelve pages now), a paragraph for the Paragon Warsuits on "Specialists of the line", a sentence in the battlefield hint, showcase "The Waaagh!" (build 2026-12-21: a Warboss against the Space Marines, Paragon Warsuits against the engines of Chaos).

## Sources

On the tabletop, in the 10th edition (Wahapedia, read 2026-12-20):
- Waaagh!, the army's rule: once per battle, at the start of your Command phase, you can call a Waaagh!; until the start of your next Command phase units with this ability can charge in a turn in which they Advanced, their melee weapons have 1 more Strength and Attacks, and their models have a 5+ invulnerable save. Listed as the faction ability on the datasheets of the Gretchin, Boyz, Nobz, Stormboyz, Burna Boyz, Meganobz, Deff Dread, Killa Kans, Warboss and Weirdboy (https://wahapedia.ru/wh40k10ed/factions/orks/Nobz and the others beside it).
- Meganobz: Krumpin' Time, while the Waaagh! is active for your army, models in this unit have the Feel No Pain 5+ ability (https://wahapedia.ru/wh40k10ed/factions/orks/Meganobz).
- Warboss: Da Biggest and da Best, while the Waaagh! is active for your army, add 4 to the Attacks characteristic of this model's melee weapons (https://wahapedia.ru/wh40k10ed/factions/orks/Warboss).
- Paragon Warsuits: Righteous Paragons, each time a model in this unit makes an attack that targets a MONSTER or VEHICLE unit, add 1 to the Hit roll and add 1 to the Wound roll (https://wahapedia.ru/wh40k10ed/factions/adepta-sororitas/Paragon-Warsuits).
- The keyword MONSTER on the Carnifexes, the Hive Tyrant and the Great Unclean One (https://wahapedia.ru/wh40k10ed/factions/tyranids/Carnifexes, https://wahapedia.ru/wh40k10ed/factions/tyranids/Hive-Tyrant, https://wahapedia.ru/wh40k10ed/factions/chaos-daemons/Great-Unclean-One).

What the game does not take from them, on purpose (see "What was measured"): the 5+ invulnerable save, and the Waaagh! of the Deff Dread and the Killa Kans. The numbers 2, 10, 25, 25 and 50 are the game's. Not built: the Nobz' Da Boss' Ladz (it needs a Warboss leading the unit, which this game does not have), the Boyz' Get Da Good Bitz (an objective stays held after its holder leaves: already the rule for everyone here, decision 0062), the Warboss's Might is Right, the Weirdboy's Waaagh! Energy and Da Jump.

## What was measured

Tactical report, played win % with the margin in brackets, Border clash / Warzone / Apocalypse, 20 fights a pairing:

| | before (decision 0069) | now |
|---|---|---|
| Warboss | 46 (-7) / 64 (+4) / 59 (+2) | 54 (-4) / 61 (+0) / 53 (+3) |
| Weirdboy | 64 (+6) / 38 (-4) / 61 (+14) | 62 (+7) / 53 (+10) / 61 (+15) |
| Orks | 55 / 51 / 60 | 58 / 57 / 57 |
| Adepta Sororitas | 53 / 60 / 47 | 52 / 57 / 43 |
| Space Marines | 46 / 39 / 40 | 42 / 37 / 38 |
| Chaos Space Marines | 52 / 50 / 55 | 50 / 49 / 57 |
| pairings won or lost outright, of 56 | 1 / 5 / 1 | 0 / 3 / 1 |

The Orks gain three points at Border clash and six at Warzone and lose three at Apocalypse, where they were the strongest faction. Most of the gain at Warzone is the Weirdboy's, who was the Orks' weak hero there (38 to 53). The other classes: Canoness 66 / 84 / 42 to 64 / 78 / 34, Hospitaller 39 / 36 / 51 to 39 / 35 / 51, Captain 55 / 51 / 34 to 49 / 51 / 35, Librarian 36 / 26 / 45 to 34 / 23 / 41, Chaos Lord 47 / 39 / 54 to 46 / 36 / 54, Sorcerer 56 / 61 / 56 to 54 / 62 / 60. The report's armies are each faction's first dwellings, so the Paragon Warsuits, the Meganobz, the Stormboyz and the Burna Boyz are not in it.

How the numbers were chosen. Whole reports, the Orks' played win %:

| walk, blow, Warboss; Meganobz 25% in all | Orks | beside it |
|---|---|---|
| none (decision 0069) | 55 / 51 / 60 | Space Marines 46 / 39 / 40 |
| +2, +15%, +30% | 61 / 60 / 60 | Space Marines 41 / 37 / 39 |
| +1, +15%, +30% | 61 / 56 / 62 | Weirdboy 40 and Warboss 71 at Warzone |
| +2, +10%, +25% (built) | 58 / 57 / 57 | Space Marines 42 / 37 / 38 |
| +1, +10%, +25% | 59 / 55 / 61 | Weirdboy 39 and Warboss 71 at Warzone |
| +2, +5%, +20% | 57 / 59 / 53 | |
| built, and the Deff Dread and the Killa Kans carry it | 58 / 57 / 60 | Adepta Sororitas 48 at Apocalypse (43 as built) |
| built, and every carrier takes 10% less damage | 64 / 65 / 60 | Weirdboy 68 / 64 / 61 |

The shorter walk does not hold the Orks back and pulls their two heroes apart at Warzone; the smaller blow does a little. No setting leaves the Orks where they were at every stage: a faction that is given a thing to do is stronger for it. The built one is the most even across the three stages and takes the Orks down where they were strongest.

A first round of nine reports was measured before the automated review of the pull request found a fault in the rule: a power cast while the Waaagh! was on set every unit's walk back to its speed, so the longer walk was lost, and the round's end then took the 2 hexes off a second time. The battle AI calls the Waaagh! on the turn of the first stack that carries it, which is often the Warboss or the Weirdboy, who then cast: those reports weighed a Waaagh! that was mostly cut short (+15% then gave the Orks 55 / 48 / 60). They are not listed here. The two things left out below were first decided on them and were measured again with the fault mended, in the last two rows above.

What is left out, and why:
- The tabletop's 5+ invulnerable save. A tenth less damage for every carrier puts the Orks at 64 / 65 / 60, the strongest faction at every stage. Only the Meganobz' own Krumpin' Time takes damage off.
- The Waaagh! of the Deff Dread and the Killa Kans. The report's Ork armies field Deff Dreads only at Apocalypse, and there the walkers' Waaagh! puts the Orks back at 60, where they were the strongest faction before this decision. Without it they stand at 57, level with Chaos. It costs the Canoness, who stands at 44 at Apocalypse with the walkers' Waaagh! and at 34 without: two battle AIs play one pairing the same way every time, and one of hers turns on it (decision 0061).
- The Warboss's own number hardly moves who wins; it is there to be seen on the plate.

One existing test stood at an edge that the Waaagh! moved: "a level 1 Captain lives through the fights his army wins" (`test_ai_keeps_a_hero_with_troops_out_of_harm`) played 20 battles against 14 Boyz, in which the Captain fell once before this decision; the test allows one. With the Waaagh! he falls in two: Boyz who call it reach him a turn sooner. The test now sends 13 Boyz, against which he falls in none of 20 with the Waaagh! and without it, and says so. Teaching the other side's battle AI to count the hexes of a Waaagh! not yet called (`_stride`) was tried: it did not save the Captain and it kept the Hospitaller from walking to her wounded, so it was dropped.

## Still wrong

- The Orks are stronger than they were at Border clash (55 to 58) and at Warzone (51 to 57), and the Space Marines, the weakest faction at every stage, lose most of it (46 / 39 / 40 to 42 / 37 / 38). The Librarian is the weakest class at Warzone (23), the Canoness falls to 34 at Apocalypse and is still the strongest class at Warzone (78). A pass over the heroes by margin is still open.
- The Waaagh! here is less than the tabletop's: no invulnerable save, and the Orks' walkers do not join it. A player who knows the tabletop will miss them.
- The Warboss already had a power named WAAAGH! (`waaagh_call` in `data/powers.json`: an order cast with his Waaagh! energy, which gives every mob 10% more damage and 2 more speed). There are now two things of that name. The codex page tells them apart; the screen's button says "Waaagh!" and the power's tile "WAAAGH!".
- A level 1 Captain falls more often to Orks who call the Waaagh! (2 of 20 where it was 1 of 20, in the scenario the test used to play). The battle AI of the other side does not reckon with a Waaagh! that has not been called yet.
- The battle AI calls the Waaagh! by one rule of thumb, half of its blades by health. It does not keep it for a round in which it would decide more, and it does not call it to get away.
- A side calls the Waaagh! on the turn of one of its own stacks that carry it. Once the last such stack has had its turn in a round, it waits for the next round.
- A unit's walk follows its speed only when a power is cast (`_cast`); a blessing or curse of speed that runs out at a round's end leaves the walk as it was until the next cast. This is older than this decision and was not changed here.
- The Paragon Warsuits, the Meganobz, the Stormboyz and the Burna Boyz are second dwellings, which the tactical report does not field: their rules are tested and shown, not weighed in whole battles. Second-dwelling armies are weak on the battlefield as a whole (decision 0068).
- Nobz have the Waaagh! and nothing of their own.
- Lairs and sieges were not replayed by hand with these rules; of the monsters only the three with the tabletop's MONSTER keyword count as monsters.

## Tests

`tests/tactical_tests.gd` `test_waaagh`: the data's numbers and who carries the trait (the six Orks on foot, the Warboss and the Weirdboy; not the walkers, not the Marines); only a stack that carries it may call it, once a battle; the stack keeps its turn; every carrier walks farther, and its forecast and its blow are harder by the trait's percent; the Meganobz take less while it is on, the Warboss strikes by his own number; when the round ends the walk, the blow and the ward are back where they were and it cannot be called again; a power cast while it is on leaves the longer walk, and the round's end takes it off once; the battle AI calls it when its blades can land a blow worth striking and not when they cannot. `test_righteous_paragons`: the three monsters; the forecast names it against a Helbrute and not against Chaos Space Marines, the blow at the engine is that much heavier and the blow at men as it was, their blow back at the engine is as heavy, and a quick battle counts nothing.

`tests/ui_waaagh.gd` (run by `tests/ui_tactical.gd`, alone with `-- only=waaagh`): the line under the field and the button offer the Waaagh!, G calls it, the Boyz keep their turn, the stacks are ringed, the plate names what it adds, the charge lands as forecast, a second G is refused; and the Paragon Warsuits' plate over a vehicle.

`tests/showcase_tests.gd` `_waaagh`, `tests/ui_explain.gd` (twelve rules pages, the Waaagh!'s page and the Paragon Warsuits' paragraph with the data's numbers). `test_ai_gathers_blades_beyond_the_guns` and `test_ai_does_not_hold_still_under_fire` ask the battle AI for one order of the Boyz and now set the Waaagh! aside first.
