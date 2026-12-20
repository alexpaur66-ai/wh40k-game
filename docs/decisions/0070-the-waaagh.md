# 0070: The Waaagh!, and the Paragon Warsuits

Date: 2026-12-20. Played battles only: the quick battle is unchanged.

## Why

After decision 0069 four units still had no rule of their own on the battlefield: Boyz, Nobz, Meganobz and Paragon Warsuits. Three of them are Orks, and on the tabletop every Ork on that list has one rule in common that no other faction has: once a battle the whole army surges. Like the dark pact it is a thing to decide, here once and for the whole side: when to spend it (Saša, 2026-12-14: every fight feels the same).

The Orks were also the strongest faction at Apocalypse (60), so the rule had to be built without lifting them further.

## What changes

**The Waaagh!** (trait `waaagh` in `data/tactics.json`: Gretchin, Boyz, Nobz, Stormboyz, Burna Boyz, Meganobz; and the Warboss and the Weirdboy through `"hero_traits"`). Once a battle, on the turn of any of its stacks that carry the trait, a side may call the Waaagh!: the order `{"type": "waaagh"}`. The stack that raised the shout keeps its turn. Until the round ends every living stack of that side with the trait walks 2 hexes farther (`"move"`) and strikes 15% harder hand to hand (`"pct"`), its blows back too. `TacticalBattle.waaagh_on`, `waaagh_called`, `waaagh_problem`, `waaagh_gift`, `waaagh_mult`, `_call_waaagh`, `_end_waaagh`; the event `{"t": "waaagh", "side", "from", "slots"}`; a melee forecast says `"waaagh"`, the `hit` carries `"waaagh"`.

**Krumpin' Time** (trait `krumpin_time`: Meganobz). While the Waaagh! is on they take 25% less damage (`"ward_pct"`; the unit's `"field_ward_pct"`, which `Powers.taken_multiplier` adds to a power's ward).

**Da Biggest and da Best** (trait `da_biggest`: the Warboss). While the Waaagh! is on his blows hand to hand deal 30% more instead of 15% (`"pct"`).

**Righteous Paragons** (trait `righteous_paragons`: Paragon Warsuits). Their blows deal 50% more damage to a vehicle or a monster (`"pct"`; `Powers.is_big`: `"vehicle"` or, new, `"monster"` in `data/units.json`, set on the Carnifex, the Hive Tyrant and the Great Unclean One; the unit's `"big_game_pct"`, counted by `AutoResolver.special_pct`; the forecast's `"big_game"`).

**The battle AI** calls the Waaagh! in the round in which at least half of its side's blades, by health, can still land a blow worth striking with it (`BattleAI._calls_waaagh`, `_lands_a_blow`, `WAAAGH_SHARE`): it weighs each blade's best blow with the Waaagh!'s longer walk and harder blow as that blade's own turn would weigh it, and counts the stacks that have had their turn as lost to it.

**The screen.** G, or the button "Waaagh!" among the orders, calls it on the turn of a stack that carries it; the line under the field offers it with what it gives and, once called, says that it is on. The shout rises over the field, the ground shakes, and until the round ends a green ring lies under every stack it carries. The plate over an enemy says "Waaagh!: +15% hand to hand", "The Waaagh! is on it: it takes 25% less" over the Meganobz, and "Righteous Paragons: +50% against vehicles and monsters". The cards name the traits. G is in the settings' list of keys.

**Words.** Codex rules page "The Waaagh!" (twelve pages now), a paragraph for the Paragon Warsuits on "Specialists of the line", a sentence in the battlefield hint, showcase "The Waaagh!" (build 2026-12-21: a Warboss against the Space Marines, Paragon Warsuits against the engines of Chaos).

## Sources

On the tabletop, in the 10th edition (Wahapedia, read 2026-12-20):
- Waaagh!, the army's rule: once per battle, at the start of your Command phase, you can call a Waaagh!; until the start of your next Command phase units with this ability can charge in a turn in which they Advanced, their melee weapons have 1 more Strength and Attacks, and their models have a 5+ invulnerable save. Listed as the faction ability on the datasheets of the Gretchin, Boyz, Nobz, Stormboyz, Burna Boyz, Meganobz, Deff Dread, Killa Kans, Warboss and Weirdboy (https://wahapedia.ru/wh40k10ed/factions/orks/Nobz and the others beside it).
- Meganobz: Krumpin' Time, while the Waaagh! is active for your army, models in this unit have the Feel No Pain 5+ ability (https://wahapedia.ru/wh40k10ed/factions/orks/Meganobz).
- Warboss: Da Biggest and da Best, while the Waaagh! is active for your army, add 4 to the Attacks characteristic of this model's melee weapons (https://wahapedia.ru/wh40k10ed/factions/orks/Warboss).
- Paragon Warsuits: Righteous Paragons, each time a model in this unit makes an attack that targets a MONSTER or VEHICLE unit, add 1 to the Hit roll and add 1 to the Wound roll (https://wahapedia.ru/wh40k10ed/factions/adepta-sororitas/Paragon-Warsuits).
- The keyword MONSTER on the Carnifexes, the Hive Tyrant and the Great Unclean One (https://wahapedia.ru/wh40k10ed/factions/tyranids/Carnifexes, https://wahapedia.ru/wh40k10ed/factions/tyranids/Hive-Tyrant, https://wahapedia.ru/wh40k10ed/factions/chaos-daemons/Great-Unclean-One).

What the game does not take from them, on purpose (see "What was measured"): the 5+ invulnerable save, and the Waaagh! of the Deff Dread and the Killa Kans. The numbers 2, 15, 25, 30 and 50 are the game's. Not built: the Nobz' Da Boss' Ladz (it needs a Warboss leading the unit, which this game does not have), the Boyz' Get Da Good Bitz (an objective stays held after its holder leaves: already the rule for everyone here, decision 0062), the Warboss's Might is Right, the Weirdboy's Waaagh! Energy and Da Jump.

## What was measured

Tactical report, played win % with the margin in brackets, Border clash / Warzone / Apocalypse, 20 fights a pairing:

| | before (decision 0069) | now |
|---|---|---|
| Warboss | 46 (-7) / 64 (+4) / 59 (+2) | 51 (-2) / 51 (-2) / 59 (+3) |
| Weirdboy | 64 (+6) / 38 (-4) / 61 (+14) | 59 (+7) / 44 (+0) / 61 (+14) |
| Orks | 55 / 51 / 60 | 55 / 48 / 60 |
| Adepta Sororitas | 53 / 60 / 47 | 53 / 57 / 44 |
| Space Marines | 46 / 39 / 40 | 42 / 41 / 40 |
| Chaos Space Marines | 52 / 50 / 55 | 52 / 54 / 55 |
| pairings won or lost outright, of 56 | 1 / 5 / 1 | 1 / 4 / 1 |

The Orks as a faction stand where they stood, and their two heroes stand closer to each other and to the middle than before. The other classes: Canoness 66 / 84 / 42 to 64 / 80 / 37, Hospitaller 39 / 36 / 51 to 41 / 33 / 51, Captain 55 / 51 / 34 to 49 / 54 / 36, Librarian 36 / 26 / 45 to 34 / 27 / 43, Chaos Lord 47 / 39 / 54 to 46 / 39 / 53, Sorcerer 56 / 61 / 56 to 58 / 68 / 56. The report's armies are each faction's first dwellings, so the Paragon Warsuits, the Meganobz, the Stormboyz and the Burna Boyz are not in it.

How the numbers were chosen. Whole reports, the Orks' played win % and what else moved:

| walk, blow, less damage taken (all), Warboss, Meganobz; who carries it | Orks | beside it |
|---|---|---|
| none (decision 0069) | 55 / 51 / 60 | Space Marines 46 / 39 / 40 |
| +2, +25%, 15%, +50%, 30%; every Ork unit | 61 / 58 / 64 | Space Marines 40 / 41 / 38 |
| +2, +15%, 10%, +30%, 25%; every Ork unit | 60 / 56 / 64 | |
| +2, +10%, 10%, +30%, 25%; every Ork unit | 61 / 58 / 63 | |
| the row above it with the charge's own bonus at 15% for everyone | 58 / 53 / 61 | Captain 39 at Border clash, Sorcerer 71 at Warzone: dropped |
| +2, +25%, none, +50%, 30%; every Ork unit | 59 / 50 / 65 | |
| +2, +15%, none, +30%, 25%; every Ork unit | 55 / 48 / 64 | Space Marines 42 / 41 / 37 |
| +1, +25%, none, +50%, 30%; every Ork unit | 60 / 53 / 63 | |
| +2, +15%, none, +30%, 25%; the Orks on foot (built) | 55 / 48 / 60 | Space Marines 42 / 41 / 40 |

Probes of the Warboss and the Weirdboy against all the others at Apocalypse (20 fights a pairing), from the last row but one: built 62 and 65; the Warboss at the troops' +15% 62 and 65; without the Deff Dread and the Killa Kans 59 and 61, the same as with no Waaagh! at all (59 and 61); the blow at +10% 59 and 64; the walk at +1 60 and 63; the heroes without it 62 and 60.

What they say:
- The less damage taken is what lifts the Orks. With the longer walk and the harder blow alone they stay near where they were at Border clash and Warzone; with a tenth less damage taken for everyone they gain five points at every stage. So the tabletop's 5+ invulnerable save is not built, and only the Meganobz' own Krumpin' Time takes damage off.
- At Apocalypse the whole of the Orks' gain came from the walkers. A Deff Dread that walks 2 hexes farther reaches the enemy's line in the first round, and the report's Ork armies end on Deff Dreads. Without them the Waaagh! leaves the Orks at Apocalypse where they were. So the Deff Dread and the Killa Kans do not carry it here, though they do on the tabletop.
- The Warboss's own number hardly matters to who wins; it is there to be seen on the plate.

One existing test stood at an edge that the Waaagh! moved: "a level 1 Captain lives through the fights his army wins" (`test_ai_keeps_a_hero_with_troops_out_of_harm`) played 20 battles against 14 Boyz, in which the Captain fell once before this decision and the test allows two. With the first numbers above he fell in 17, with the built ones in 3: Boyz who call the Waaagh! in the first round reach him a turn sooner. The test now sends 13 Boyz, against which he falls in none of 20 with the Waaagh! and without it, and says so. Teaching the other side's battle AI to count the hexes of a Waaagh! not yet called (`_stride`) was tried: it did not save the Captain and it kept the Hospitaller from walking to her wounded, so it was dropped.

## Still wrong

- The Waaagh! here is less than the tabletop's: no invulnerable save, and the Orks' walkers do not join it. Both were measured out, not forgotten. A player who knows the tabletop will miss them.
- A level 1 Captain falls more often to Orks who call the Waaagh! in the first round (3 of 20 where it was 1 of 20, in the scenario the test used to play). The battle AI of the other side does not reckon with a Waaagh! that has not been called yet.
- The Warboss falls from 64 to 51 at Warzone and the Sorcerer rises from 61 to 68 there; why was not looked into. The Canoness falls to 37 at Apocalypse, where she was already below the middle, and stays the strongest class at Warzone (80). The Librarian is still the weakest class at Warzone (27) and the Hospitaller is at 33 there.
- The Space Marines are the weakest faction at every stage (42 / 41 / 40), and the Orks are still the strongest at Apocalypse (60).
- The battle AI calls the Waaagh! by one rule of thumb, half of its blades by health. It does not keep it for a round in which it would decide more, and it does not call it to get away.
- A side calls the Waaagh! on the turn of one of its own stacks that carry it. Once the last such stack has had its turn in a round, it waits for the next round.
- The Paragon Warsuits, the Meganobz, the Stormboyz and the Burna Boyz are second dwellings, which the tactical report does not field: their rules are tested and shown, not weighed in whole battles. Second-dwelling armies are weak on the battlefield as a whole (decision 0068).
- Nobz have the Waaagh! and nothing of their own.
- Lairs and sieges were not replayed by hand with these rules; of the monsters only the three with the tabletop's MONSTER keyword count as monsters.

## Tests

`tests/tactical_tests.gd` `test_waaagh`: the data's numbers and who carries the trait (the six Orks on foot, the Warboss and the Weirdboy; not the walkers, not the Marines); only a stack that carries it may call it, once a battle; the stack keeps its turn; every carrier walks farther, and its forecast and its blow are harder by the trait's percent; the Meganobz take less while it is on, the Warboss strikes by his own number; when the round ends the walk, the blow and the ward are back where they were and it cannot be called again; the battle AI calls it when its blades can land a blow worth striking and not when they cannot. `test_righteous_paragons`: the three monsters; the forecast names it against a Helbrute and not against Chaos Space Marines, the blow at the engine is that much heavier and the blow at men as it was, their blow back at the engine is as heavy, and a quick battle counts nothing.

`tests/ui_waaagh.gd` (run by `tests/ui_tactical.gd`, alone with `-- only=waaagh`): the line under the field and the button offer the Waaagh!, G calls it, the Boyz keep their turn, the stacks are ringed, the plate names what it adds, the charge lands as forecast, a second G is refused; and the Paragon Warsuits' plate over a vehicle.

`tests/showcase_tests.gd` `_waaagh`, `tests/ui_explain.gd` (twelve rules pages, the Waaagh!'s page and the Paragon Warsuits' paragraph with the data's numbers). `test_ai_gathers_blades_beyond_the_guns` and `test_ai_does_not_hold_still_under_fire` ask the battle AI for one order of the Boyz and now set the Waaagh! aside first.
