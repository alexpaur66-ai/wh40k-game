# 0082: Powers that work the ground: gates, smoke, cursed earth and a vortex that stays

Date: 2026-12-22. Played battles only: the quick battle has no ground, and nothing in it changes.

## Why

The complaint this rebuild began with was that every spell is the same: something flies, deals damage, and perhaps leaves a number on a unit. Decisions 0048 and 0058 gave the powers their own looks; the troops then got rules of their own (0067 to 0081). The powers themselves still did only three things: strike, bless, curse. None of the 170 did anything to the battlefield, which since decisions 0060 to 0064 has reach, cover, lines of sight and ground worth holding. Asked what the rebuild should go on with, Saša picked new spells on the battlefield.

This piece adds the first three things a power can do to the field itself: move troops across it, hide a part of it, and leave something on it that stays. Four powers the game already had are given what their names promise, and one is new.

## What changes

Two new keys of a power's `"effect"` in `data/powers.json`, both described in `_effects` there. A power whose effect is a `buff` with nothing but one of them works the battlefield alone (`Powers.field_only`).

- **`"gate": {"keep", "hero"}`: Gate of Infinity (Librarian, level 3) and Da Jump (Weirdboy, level 2).** Both were map powers only; they are now `"use": "both"`, with what they do on the map kept as `"map_effect"`. In a played battle the hero picks one stack of its own troops on foot and a free hex at least `keep` hexes from every living enemy (2 for the Gate of Infinity, 3 for Da Jump), and the stack is set down there: the order is `{"type": "cast", "power", "target": uid, "to": cell}` (`TacticalBattle.gate_of`, `gate_cells`, `_gate`; told as the `power` event and then a `move` marked `"teleport"` and `"gate"`). Vehicles and monsters cannot be taken (`Powers.is_big`), nor troops an enemy stands next to. With `"hero"` the caster may step through itself (the Librarian; the Weirdboy sends only his mobs). It costs the hero its points and its turn, and it does not take the stack's turn: troops who have not acted yet walk and strike from where they land in the same round. Troops set down on an objective take it.
- **`"ground": {"kind": "smoke", "radius", "rounds"}`: Smokescreen (Captain, Rites of Battle, level 1, new).** Smoke lies on the aimed unit's hex and the six around it for 2 rounds (`TacticalBattle.zones`, `_lay_ground`, `smoke_at`). Nobody on a hex under smoke shoots or is shot at, and no shot, answering fire or free warp blast flies through it: `TacticalBattle.blocker`, which decides every line of sight since decision 0063, now names a hex of smoke as it names a wreck. Hexes next to each other always see each other, so blows are struck as ever and guns in the smoke still answer a charge (decision 0064: that fire is at one hex); troops walk through smoke freely. Weapons that fire indirectly (the Exorcist, decision 0067) fire into it and over it as they fire past a ruin, at half strength.
- **`"ground": {"kind": "cursed", "rounds"}`: Cursed Earth (Sorcerer, level 3).** It curses the enemy it is aimed at and those beside it as before, and the ground under them stays cursed for 3 rounds: an enemy of the caster that ends its move on one of those hexes takes the same curse, with the same chance to turn it aside (`_step_on_ground`, `cursed_for`; the event `ground` with `"what": "takes"`). The caster's own side crosses it unharmed.
- **`"ground": {"kind": "vortex", "rounds", "pct"}`: Vortex of Doom (Librarian, level 4).** It strikes as before, and the vortex stays on the hex it opened on for 2 rounds. When each round ends it strikes everyone on its hex and beside it, friend and foe, for 50% of what the blast would deal them (`vortex_damage`, `_ground_round_end`; the event's `"what": "strikes"`), then drifts one hex in a direction the battle's dice choose (`"drifts"`), and closes when its rounds are over (`"ends"`).

`TacticalBattle.hazard_at(u, cell)` says what ending a turn on a hex would cost a unit (the curse's burn, the vortex's strike), for the battle AI and the screen.

**The quick battle** has no hexes. `Powers.targets` gives a field-only power no targets there and `Powers.auto_pick` passes them over, so a gate and smoke are never cast in it; Cursed Earth and Vortex of Doom do there exactly what they did. The quick column of the tactical report is unchanged, and so the skirmish report was not run again.

**The battle AI** (`BattleAI._field_power`, tried before the powers the spell rules weigh, and only when it is worth more than the hero's own blow):

- A gate sets down a stack of blades that cannot land a blow on foot this turn and has no teleporters of its own, on the hex `_landing` picks (the weighing decision 0067 wrote for the Terminators' teleport strike: the blow they strike from there with their next walk, less the fire they stand under first, which counts `GATE_SOON`, half, for a stack still to act this round). The blow must be worth `GATE_WORTH`, a tenth, of the whole enemy's strength: the gate costs the hero a turn and points that a blast or a blessing would have had.
- Smoke is popped over a stack of blades, never over guns or a psyker, where it spares that stack `SMOKE_WORTH`, a tenth, of its strength in fire from the enemy's guns and psykers still to act this round, and costs none of its own side's guns a shot (`_smoke_worth`, `_fire_of`).
- Everyone counts what lies on the ground: a hex of cursed earth or beside a vortex costs what `hazard_at` says (`_hazard`), walks avoid such hexes while others are in reach (`_safe_reach`), and a unit with nothing better to do on harmful ground walks off it (`_leave_ground`).

**The screen.** Picking a gate asks for the stack, then marks every hex it may be set down on with the teleport strike's small blue mark; the plate over one says who steps out of the warp there, and the arrival is the teleport strike's (`TacticalScene._pick_for_gate`, `_gating`, `_gate`). Smoke is drawn as grey banks that drift under and over the troops in it, cursed earth as violet cracked hexes, the vortex as a dark heart with turning arms; each is outlined and says how many rounds it stays (`_zones`, `_paint_zones`, `_anim_ground`). Aiming Smokescreen lights the hexes it would cover. An enemy hidden by smoke is "Out of sight: Smoke hides it from here", with the red dashed line of decision 0063 stopped at the smoke. A move that would end on cursed earth or beside a vortex says what waits there, and a card says "In smoke". In the spellbook and the codex the gates are named Teleport and Smokescreen Smoke (`Spellbook.kind_name`).

**Words.** The codex page "Powers that work the ground" (`data/codex.json` `"rules"` `"groundwork"`) has the rules with the data's numbers; showcase "Powers that work the ground" (build 2026-12-22: a Librarian, a Captain, a Weirdboy or a Sorcerer of level 12 with every power of their lists, each against an army their power is good against).

## Sources

The names are the tabletop's; what each does on this game's hexes is the game's own reading, as for every power since decision 0008. Pages read through a tool that sums up a page and marks what it quotes; the lines in quotation marks are the ones the tool gave as quoted, the rest is its summary.

- **Da Jump**: the 10th edition Weirdboy datasheet on Wahapedia (https://wahapedia.ru/wh40k10ed/factions/orks/Weirdboy, read 2026-12-21). "Once per turn, at the end of your Movement phase, one WEIRDBOY from your army can use this ability." "If it does, roll one D6: on a 1, that WEIRDBOY's unit suffers D6 mortal wounds;" "on a 2+, remove this WEIRDBOY's unit from the battlefield and set it up again anywhere on the battlefield", more than 9" from all enemy models. The game's Da Jump moves one mob and never the Weirdboy, and has no roll of 1.
- **Smokescreen** (`"source": "C10"`): Wargamer's list of the 10th edition's core stratagems (https://www.wargamer.com/warhammer-40k/stratagems, a stored copy of 2026-12-21). "1CP - One unit with the Smoke keyword targeted by enemy shooting attacks gets the Benefit of Cover and the Stealth ability." On the tabletop it makes one unit harder to hit for one phase. Smoke that lies on seven hexes for two rounds and stops every line of sight is the game's own reading; any of the Captain's units may pop it, not only those with the Smoke keyword.
- **The Gate of Infinity**: the Warhammer Compendium wiki's list of Space Marine psychic powers (https://warhammercompendium.fandom.com/wiki/Space_Marine_Psychic_Powers, read 2026-12-21; the page names no edition). "The Librarian is removed from the tabletop and immediately placed back anywhere within 24\" using the Deep Strike rules." "If the Librarian is in a unit, he may take the unit with him". The game's gate carries one stack or the Librarian, not both.
- **Vortex of Doom**: the same page. "This power is a psychic shooting attack with the following profile:" range 12", Strength 10, AP 1, a blast; "If when using this power the Librarian fails his Psychic test, place the blast maker on the Librarian." A vortex that stays for two rounds and drifts is the game's own reading.
- **Cursed Earth** has been in the game since decision 0046 (`"source": "B7, CSM9"`, listed there). Ground that stays cursed is the game's own reading.

## What was measured

Read the margins as decision 0061 says: two battle AIs play the same armies nearly the same way every time.

The tactical report, played win % of each class at Border clash / Warzone / Apocalypse, with its margin in brackets (before: main after decision 0081):

| class | before | after |
|---|---|---|
| Canoness | 59 (-9) / 64 (-6) / 51 (-8) | 59 (-10) / 64 (-7) / 51 (-7) |
| Hospitaller | 46 (+9) / 40 (+3) / 54 (+14) | 49 (+11) / 36 (+1) / 52 (+13) |
| Captain | 58 (+7) / 50 (-6) / 37 (-6) | 58 (+7) / 55 (-3) / 36 (-8) |
| Librarian | 36 (-4) / 33 (-3) / 55 (+8) | 36 (-4) / 32 (-1) / 54 (+10) |
| Warboss | 47 (-7) / 51 (-4) / 41 (-1) | 47 (-7) / 51 (-4) / 39 (-1) |
| Weirdboy | 46 (+0) / 56 (+10) / 52 (+9) | 55 (+2) / 54 (+7) / 51 (+8) |
| Chaos Lord | 51 (-5) / 41 (-8) / 55 (-10) | 46 (-8) / 42 (-7) / 56 (-10) |
| Sorcerer | 55 (+9) / 51 (+8) / 57 (-1) | 53 (+8) / 50 (+7) / 57 (-1) |

By faction:

| faction | before | after |
|---|---|---|
| Adepta Sororitas | 53 (+0) / 52 (-2) / 53 (+3) | 54 (+1) / 50 (-3) / 52 (+3) |
| Space Marines | 47 (+2) / 42 (-5) / 46 (+1) | 47 (+2) / 44 (-2) / 45 (+1) |
| Orks | 47 (-4) / 54 (+3) / 47 (+4) | 51 (-3) / 53 (+2) / 45 (+4) |
| Chaos Space Marines | 53 (+2) / 46 (+0) / 56 (-6) | 50 (+0) / 46 (+0) / 57 (-6) |

Pairings won or lost outright, of 56 at each stage: 2 / 2 / 1 before, 2 / 2 / 1 after. The quick battle's column is the same number for number.

Every class stays where it was against the band of 35 to 65%: the Librarian at Warzone was under it before (33) and is under it now (32); nobody else is outside it.

**How often the computer casts them** (`tools/dev/pairings.gd -- count=...`, each hero's own 140 fights at a stage):

| power | Border clash | Warzone | Apocalypse |
|---|---|---|---|
| Da Jump (Weirdboy) | 46 | 18 | 5 |
| Smokescreen (Captain) | 11 | 43 | 24 |
| Gate of Infinity (Librarian) | 0 | 2 | 1 |
| Vortex of Doom (Librarian) | 0 | 110 | 62 |
| Cursed Earth (Sorcerer) | 0 | 5 | 4 |

The counts of a row include the few casts of the same power by an enemy hero in those fights. The spell rules chose Vortex of Doom and Cursed Earth as often as before: only what they leave behind is new.

**What moved, and why.**

- The Weirdboy at Border clash, 46 to 55: Da Jump puts the Boyz into the enemy's line a round early (against the Chaos Lord 10 of 20 became 16, against the Sorcerer 7 became 12). The Chaos Lord's 51 to 46 at that stage is that one pairing (12 of 20 against the Weirdboy became 4).
- The Captain at Warzone, 50 to 55: smoke over his Terminators and Assault Intercessors while the enemy's guns and psykers still have their turns (against the Weirdboy 4 of 20 became 6, against the Sorcerer 4 became 8).
- The Hospitaller at Warzone, 40 to 36: the Librarian's vortex stays among her Sisters (8 of 20 against the Librarian became 2; with a vortex that does not stay her row is 40 and that pairing 8 of 20 again, and the Librarian's own row is 32 either way). She stays inside the band, so the vortex was left as it is.
- The Warboss at Apocalypse, 41 to 39: two fights against the Librarian (11 of 20 became 9).

**What the review found.** As first pushed, the gate asked whether a stack "gets there on foot" with `BattleAI._lands_a_blow`, the helper the Waaagh! is called by: it puts the Waaagh!'s longer walk and harder blow on a stack, looks, and takes them off again. With the Waaagh! already on it took the real one off, so in the round of their Waaagh! the Weirdboy's Boyz lost its harder blow as soon as he weighed Da Jump; and with the Waaagh! not on it counted a walk the Boyz did not have. With that the Weirdboy read 54 / 50 / 52, and his Warzone row looked like a loss to the Captain's smoke (15 of 20 against the Captain became 9). The gate now asks `_blow_on_foot`, which changes nothing on the stack: 55 / 54 / 51, 15 of 20 against the Captain again, and a few more jumps (46 / 18 / 5 where it was 41 / 14 / 3). The tables above are the fixed code's; `test_gates_through_the_warp` checks that the Boyz keep their Waaagh!.

**What the first version of the battle AI did, and what was changed.** Both findings came from `hold=`, the same table with one power held back.

- Smoke weighed as "the enemy's fire it stops less our own fire it stops", over any stack: the computer's Captain popped it over his Scouts at the opening, 50 times in 140 fights at Border clash, and fell from 58 to 50 there (19 of 20 against the Hospitaller became 11). Two enemy stacks lost a shot and one of his own did, which the sum called a gain; but the Sisters walked up unhurt while his guns were blind for two rounds, and the three points were his Oath's. Now smoke goes over blades only, counts only enemies still to act this round, and is never laid where it would cost one of its own side's guns a shot: 58 at Border clash.
- A gate for any stack of blades whose landing was worth anything: the computer's Librarian sent three Terminators across the field alone, 70 times in 140 fights at Warzone, for eight points and his turn, and fell from 33 to 25 there (with the gate held back, 32). Now the blow a gate sets up must be worth a tenth of the whole enemy's strength, and Terminators, who have teleporters of their own, are not sent. A bar of a twentieth gave the same rows: what keeps the Librarian's gate shut is that his blades are Terminators, not the bar.

## Tests

`tests/tactical_tests.gd`: `test_gates_through_the_warp` (the hexes a gate offers, who may be taken, the order with its hex, the events, an objective taken on landing, Da Jump's mobs, the AI's Weirdboy who sends his Boyz across and keeps his points when they get there on foot, the AI's Librarian who opens no gate for Terminators, nothing to work on in a quick battle), `test_smokescreen` (the seven hexes, sight both ways, the forecast, the refused shot, indirect fire, troops at one hex, the AI that pops it over blades under the guns and never across its own guns' lines, the smoke gone after its rounds), `test_cursed_earth_stays` (the zone, what an enemy has to fear there, the AI's walks around it, the curse taking hold of the Boyz who walk onto it, the Sorcerer's own unharmed, the ground clean again), `test_vortex_stays_and_drifts` (the strike on friend and foe when the round ends, the drift, the rounds, the AI's Gretchin who do not brace beside it). `tests/run_tests.gd`: Gate of Infinity is now a power of both the battle and the map. `tests/ui_groundwork.gd`, run by `ui_tactical.gd` (alone: `-- only=groundwork`): the gate's two clicks, the vortex on the screen as in the rules, the smoke's plan and "Out of sight", the cursed earth's plate and the curse taking hold. `tests/showcase_tests.gd` `_groundwork`; `tests/ui_explain.gd` for the codex page.

`tools/dev/pairings.gd` takes `hold=<power>,<power>` (no hero casts them) and `count=<power>,<power>` (how often they were cast in a row's fights), which is how the tables above were made.

## Still wrong

- The computer's Librarian almost never opens the Gate of Infinity: his blades in the report's armies are Terminators, who teleport on their own. A person will use it far more than the computer does.
- Nothing new here for the Canoness, the Hospitaller, the Warboss or the Chaos Lord. Kunnin' Fog, Miasma of Pestilence and Shrouding are still blessings and curses on units; as smoke on the ground they would need a power that does one thing in a quick battle and another in a played one.
- Summoned troops wait for painted daemons, as Saša chose for the spells thread.
- The vortex drifts by the battle's dice alone; it does not drift toward the nearest troops, as some editions had it.
- Smoke has no painted effect yet: it is drawn in code. The Smokescreen's icon is an engraved badge.
