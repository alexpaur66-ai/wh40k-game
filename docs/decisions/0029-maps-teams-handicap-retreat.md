# 0029: More maps, two to four players, teams, handicap and retreat

Date: 2026-12-11

## Decision
- **Four skirmish maps and a map picker.** The new-game window (`scripts/ui/new_game_setup.gd`) opens with a Map list. `GameData.SKIRMISH_MAPS` holds what it offers; a map says its `"seats"`, `"size"` and suggested `"teams"`.

  | Map | Size | Seats | What it is for |
  |---|---|---|---|
  | The Ash Crossing | small, 22x16 | 2 | a quick evening: one crossing between the strongholds, two boss lairs at the edges |
  | The Ember Reach | medium, 28x20 | 2 | the map the game had, unchanged |
  | The Sundered Bastions | large, 40x28 | 2 | a long game: two strongholds a side, two neutral strongholds and four boss lairs on the ridge between them |
  | The Four Spires | large, 36x32 | 4 | four corners, for two against two or everyone alone; bosses between the sides, spore craters in the middle |

  `tools/make_skirmish_maps.py` makes the three new maps from a drawn part copied around the map (turned half a circle for two seats; for four, mirrored across and turned), so the land is the same for every seat. It refuses a map where a seat lacks a stronghold, two objects share a hex or the land is not symmetric, and prints for every seat how far its nearest site, lair, boss and stronghold lie. On the two-seat maps every kind is at the same distance for both seats; on The Four Spires the largest gap between seats is two hexes, because mirroring a hex grid across shifts odd rows by half a hex.
- **Neutral strongholds.** A town on a map with `"player": -1`, or whose seat nobody takes, belongs to nobody and is held by a garrison of its faction (`"faction"`, rolled when absent): two weeks of its first two tiers (`"garrison_weeks"`, three in the middle of Sundered Bastions). It is stormed like any stronghold and then belongs to the victor, with the faction's dwellings. Its garrison does not grow.
- **Two strongholds a side** (Sundered Bastions): only the first gets the starting hero; the second starts with a week of its first troops on the walls. A second stronghold, and every neutral one, carries a place name ("Ork Fort of Vael's Rest").
- **Two to four players.** Each seat is played by a person (Human), the computer at a level, or, on seats three and four, Nobody. The first two seats start as people, the others as the computer at the default level. At least one person and two players are needed.
- **Teams** (four-seat maps only): Team 1, 2, 3 or Alone, with the map's suggested teams preselected (The Four Spires: players 1 and 2 against 3 and 4). Players of one team are allies (`GameState.allied`): they share their sight, never fight, cannot walk into each other's heroes or strongholds or take a site an ally holds, and win together. The game is won when only one team stands; an ally who fell on the way shares the victory (`data["winners"]`, the `game_over` event's `"winners"`). When all the people in the game are allies, they share one open map while the computers move, and the handover card between them says "Your ally hands you the field." instead of hiding the map.
- **Handicap** per player: daily income 75, 100, 125 or 150 percent (`player["income_pct"]`, all income), and a starting army as usual, half as large again or double.
- **Retreat** (the review's pick A): a hero escapes into the nearest stronghold of its side that has no other hero in it, and lives; the army it led is lost and nothing is paid for it. A hero must be in the battle and a stronghold of its side must have room. The defenders of a stronghold never retreat: they stand or fall with its walls. Both sides of a field battle and the attacker of a siege or a lair may. When the defender of a field battle retreats, the attacker gets back the movement it had before the battle and may march on.
  - On the battlefield: a **Retreat** order beside Automate and Finish now. The first press says what it costs and arms the button ("Sound retreat!"); the second sounds it. The army leaves the field, the hero runs, a RETREAT banner closes the battle, and the report says "Retreated" and "Escaped".
  - Before a battle: a person who is attacked is asked "Take command", "Quick battle", "Let the officers fight" or **Retreat**. When the attacker chose a quick battle the defender is now asked too ("Stand and fight" or Retreat), which was not the case before.
  - The victor of a retreat earns experience only for what it had slain before it; a retreat before a blow is struck gives nobody experience.
  - The computer retreats when the fight is lost beyond saving and its hero has reached level 2 (`retreat_min_level` in `data/ai.json`): before a field battle when the forecast gives the attacker at least 90 percent (`retreat_odds`), and on the battlefield when what is left of its side weighs less than a quarter of the enemy (`retreat_below`). It never retreats for a person; Automate on a person's side fights to the end.
- `SAVE_VERSION` is 6: an older save loads with every player alone in its own seat at full income.

## Why
- Saša answered the whole-project review (2026-12-11, "hard yes to all"): G1 longer skirmish games on a larger map with two strongholds a side, G2 three more maps and a picker (option C; a map generator later), G4 teams and three to four seats so two people can play together against the computer, G5 a handicap, G6 retreat (option A). G3, balancing played battles, waits for Saša's play evening.
- The game had one map for exactly two players, so every game was the same length: computer games on The Ember Reach end around day 20 with heroes at level 3 to 7, and the late game (tier 4, bosses from week 5, level 10 heroes) was rarely reached.
- Only inside walls: a first version also let a hero run to the free hex beside a full stronghold. The computer games found the flaw at once: a level 2 hero with no army stood beside its walls, the enemy's main hero attacked it every day, it retreated every day at no cost and the enemy never moved on (111 retreats in a 118-day game on Ash Crossing). Giving the attacker its march back closes the same trap for a person.
- Retreat as in the Heroes games: a hero who has grown powerful is worth more than one army, so a player should not have to lose both to a battle that went wrong. Heroes 3 and 4 let a hero flee to be hired again; here the free revival in a stronghold already exists, so the retreat puts the hero straight home instead.
- Siege defenders cannot retreat because the stronghold would then fall without a fight to a single hero walking in; the walls are what the defender chose to hold.
- The defender is now asked before a quick battle because it must be able to retreat from any battle, not only from a played one.

## How long games last
`tools/map_report.gd` writes `docs/map-report.md`: computer players at Normal, four games per map and line-up, stopped at day 150. In the committed run:

| Map | Decided | Ended on day (average, range) |
|---|---|---|
| The Ash Crossing | 4 of 4 | 21 (16 to 29) |
| The Ember Reach | 4 of 4 | 25 (16 to 40) |
| The Sundered Bastions | 2 of 4 | 81 (60 to 101); 2 still going at day 150 |
| The Four Spires, two against two | 4 of 4 | 26 (22 to 30) |
| The Four Spires, everyone alone | 4 of 4 | 44 (28 to 54) |

On Sundered Bastions heroes reach level 17 to 21 and every dwelling tier is built, which is what a large map is for. But about one game in four between two computers is still going at day 150 (other seeds: 4 of 4, 3 of 4, 2 of 4 decided). The stalled games are not retreats: the two main heroes take each other's outlying strongholds back and forth, and the stronger one never marches on the far home. Changing when the computer retreats (`ai.retreat_min_level=5`, or no retreat before battle with `ai.retreat_odds=2.0`) moved the count of stalled games by chance only.

## Left for later
- A map generator (G2's second step), maps for three seats and more than four.
- Player colours are still the faction's: two players of one faction look alike on the map.
- A neutral stronghold's garrison does not grow and has no hero.
- Retreat to a stronghold that is besieged, surrender for gold, and a person's choice of which stronghold to run to.
- The computer trading strongholds on Sundered Bastions (above): for the work on the computer opponent.
