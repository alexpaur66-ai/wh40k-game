# 0010: Computer opponent

Date: 2026-12-03

## Decision
A computer can play any side on the adventure map. One brain for all factions, driven by the same data the game reads, with three difficulty levels. It is picked per player on the new-game screen. `docs/ai-opponent.md` explains how it thinks and every setting.

- **Headless brain.** `scripts/core/ai_player.gd` (`AIPlayer`) plays a turn through GameState's public rules: it builds, recruits, hires, marches, picks skills. It hands out its turn one step at a time (a hex of marching, or a battle to fight), so tests run it without a screen and the UI can show each step.
- **It does not cheat on knowledge.** It plans over explored land only, sees enemy heroes and garrisons only inside its own sight, and judges fights with `GameState.battle_forecast`, the forecast behind the player's "attack or withdraw" window. It has to march to a stronghold and look before it storms it.
- **Difficulty is data.** `data/ai.json` holds the levels (Easy, Normal, Hard) and a small "temper" per faction (Orks dare more, Sororitas less). Normal plays with a person's income. Easy gets 75% and Hard 125% of the daily income; that is the only help outside the rules, and the setup screen says so.
- **Battles stay with the battle resolver.** The computer walks into a fight; how it is fought is not its business (see `docs/battle-interface.md`). When it attacks a person, the fight goes through `main._run_battle` like any other.
- **No new save version.** A player is a computer when its dictionary has `"ai"` set to a level id. The key is optional and read with `.get`, so older saves load as games between people. What the computer remembers between turns (`"ai_mem"`) is saved with the player.
- **Against one person the map stays open.** No look-away screen between turns; the computer's heroes are seen wherever the person has sight; a banner says who is moving. With several people at the PC the computer's turn is hidden and its attacks arrive as news and replays, as a person's do.
- **A game needs at least one person.** Computer against computer is for tests and `tools/ai_report.gd` only.

## Why this shape
- One generic brain rather than a script per faction: the four factions share all rules, and content keeps arriving (alternate dwellings, spells, artifacts). It values units by their cost, buildings by what they give, skills by their effects, and gives things it has no name for a flat worth, so new content is used without new code.
- Worth divided by marching time, rather than a fixed script ("day 1 build X, go to Y"): it works on any map and reacts to what it finds.

## Result
`docs/ai-report.md`: Normal against Normal, two games for each of the 16 faction pairings. All 32 games were decided, on day 24 on average; the side that moves first won 18. Wins by faction: Sororitas 8, Space Marines 9, Orks 6, Chaos Space Marines 9. The slowest single turn took 180 ms.

Levels against each other (16 games each way, one per pairing):

| | Stronger side wins |
|---|---|
| Normal against Easy | 31 of 32 (1 undecided at day 120) |
| Hard against Easy | 31 of 32 (1 undecided) |
| Hard against Normal | 18 of 32 |

So Easy is clearly easier. Hard is only a little stronger than Normal so far.

## Found on the way
- **Whoever strikes first tends to win.** With one stronghold each, two days' march apart, an early march on the enemy's home with the whole army decides the game. When the computer was allowed to attack from week 2, most games ended the day that became possible. The levels therefore hold back by rule (`no_assault_before_day`: Easy day 29, Normal day 15, Hard day 8) and keep the lowest unit tier on the walls. This is a property of the map and the rules more than of the computer; a second stronghold, neutral guards on the road between the homes, or stronger starting walls would address it.
- **Requisition piles up.** From week 3 both sides often sit on 10,000 to 20,000 Requisition: recruits are capped by weekly growth and the top dwelling needs relics. There is little to spend on late in a game.

## Still open
- Hard should be clearly stronger than Normal without more income. (Done in decision 0033: Hard earns what a person earns and wins 7 games of 10 against Normal; the income bonus moved to a fourth level.)
- Heroes level slowly in computer games (level 3 to 6 by the end); it could hunt lairs and weak enemy heroes more.
- It does not know spells, artifacts or any map action added after this record; `docs/ai-opponent.md` says where to teach it. (Relics, the vault and map powers: decision 0033.)
- A computer ally for a co-op campaign needs a notion of teams in GameState first; the brain itself only needs "who is my enemy".

## Added 2026-12-07: ruins end no march, and a search for the stronghold
- **The computer marches through a purged lair.** The campaign changed a rule of the whole game after this record was written: the ruins of a purged lair no longer end a march (`GameState._is_stop`, decision 0013, "Added with chapter 2"). The computer's own map of the land (`AIPlayer._look`) still counted them as a stop. On Ember Reach that cost it a detour at most. On the campaign's maps, where guards stand in single-hex passes, it could never plan a march through a pass it had cleared, and two computers left most chapters undecided (decision 0013, "The computer in a seat"). Its map now follows the rule, and `test_marches_through_a_purged_pass` compares the two hex for hex.
- **The report made again.** `docs/ai-report.md` had not been made since this record, and the game has changed around the computer since (powers, relics, played battles, the campaign's rule above). On today's main, before the mending: all 32 games decided, on day 25 on average, the side that moves first won 19, and the wins by faction were Sororitas 12, Space Marines 10, Orks 4, Chaos Space Marines 6. After it: all 32 decided, day 25, 21 for the side that moves first, and Sororitas 11, Space Marines 11, Orks 3, Chaos Space Marines 7. Against the other three factions the Orks won 2 of 12 games before the mending and 1 after; in the report of this record they won 4. That is a question for the balance of ordinary games and was not looked into.
- **It searches for a stronghold it has not found.** The campaign's large maps showed a second gap. The computer marches on a stronghold only once it has seen where it stands, and nothing made it look: an unexplored edge counted for far less than a site the other side had just taken. Two computers there took each other's sites back for 120 days without either finding the other's walls (decision 0013, "The computer in a seat"). From the day it may attack a stronghold, a main hero with an army worth the march now searches while it knows of none: an edge of the known land is worth `find_town` more to it (`data/ai.json`), and the leash does not hold it. On Ember Reach, with the search: all 32 games decided, on day 21 on average, 20 for the side that moves first, and Sororitas 11, Space Marines 9, Orks 5, Chaos Space Marines 7; the Orks won 3 of their 12 games against the other three factions. `test_searches_for_a_stronghold` checks the rule part by part.
- **In the campaign** one of the two players can now be the computer: `docs/ai-opponent.md`, "In the campaign".

