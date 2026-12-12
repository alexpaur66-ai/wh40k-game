# The computer player

A computer can play any side on the adventure map: it explores, takes sites and caches, builds and recruits in its strongholds, levels its heroes, wears and buys relics, casts map powers, fights, defends its home and storms yours. Pick it per player on the new-game screen ("Human", or "Computer: Easy / Normal / Hard / Merciless").

- Brain: `scripts/core/ai_player.gd` (`AIPlayer`). Rules only, no screen, so it runs in tests.
- Settings: `data/ai.json`. Every number below lives there.
- On screen: `scripts/ui/ai_turn.gd` (`AITurn`).
- Tests: `tests/ai_tests.gd` (rules and whole games), `tests/ai_smoke.gd` (through the UI).
- Report: `tools/ai_report.gd` plays every faction pairing and writes `docs/ai-report.md`. `tools/ai_duel.gd` measures one level against another (`-- a=hard b=normal`): every pairing with the same dice twice, once with each level in each seat. `tools/map_report.gd` plays whole games on every skirmish map and says how many are decided by day 150 (`docs/map-report.md`); on the large maps that is where a fault in how the computer ends a war shows.
- In the campaign: one of the two players can be the computer (see "In the campaign" below). `tools/campaign/computer_report.gd` lets two computers play every chapter and writes `docs/campaign/computer-report.md`.

Battles are not its business. It asks `GameState.battle_forecast` how a fight would go and walks into it; how the fight is fought belongs to the battle resolver (see `docs/battle-interface.md`).

## What it is allowed to know

It plays by the player's rules and with the player's knowledge:

- It knows only the land it has explored, and plans marches over that land only. What ends a march for it is what ends one for a person (`GameState._is_stop`): a stronghold, a hero in its sight, a place on the map. The ruins of a purged lair stop nobody, so a pass whose guards are beaten is a way through.
- It sees enemy heroes and garrisons only inside its own sight. Before it storms a stronghold it has to march there and look.
- It remembers, for the rest of its own turn, where it saw an enemy hero, as a person would: nobody else moves during its turn, so a hero that one step took out of sight is still there (decision 0039). Nothing is remembered from one turn to the next.
- It judges every fight with the same forecast the "attack or withdraw" window shows a person.
- It pays for everything. The one thing a level changes outside the rules is income (`income_pct`): Easy gets 75%, Merciless 125%, Normal and Hard exactly what a person gets.

Two things it knows that a person has to remember or guess: what a cache or a lair holds (it reads the loot), and the exact forecast numbers rather than the word shown to the player.

## How it thinks

Each turn, in this order:

1. **Strongholds.** Revive a fallen hero (free). If an enemy is at the gate: recruit everything and build walls. Otherwise follow the level's `build_order`, saving up to `save_days` for the next entry, and spend the rest on troops, best tier first.
2. **Main hero.** The hero with the strongest army is the main hero. In its own stronghold it takes the field army and leaves the low tiers on the walls (`field_min_tier`).
3. **Defence.** If an enemy hero in sight can reach a stronghold within `threat_days` and would take it, one hero is told to hold it: the main hero when it can be there in time, else the strongest that can. That hero may strike the threatening enemy instead, when it can catch it today or tomorrow and beat it (`min_safe`): the attack is then worth as much as the walls (`defend`), and the nearer of the two wins (decision 0039).
4. **Every hero, one at a time.** List everything worth doing, give each a worth in Requisition, divide by the march (`worth / (1 + march cost / a day's march)`) and go for the best. After every hex it checks whether something new came into view and thinks again if so.

What goes on the list:

| Target | Worth |
|---|---|
| Site (manufactorum, refinery, reliquary) | its income over `horizon_days`; doubled for a resource it has no source of (`scarce_factor`); more if an enemy holds it (`enemy_site_factor`); less the deeper it lies in enemy land (`hold_min`) |
| Cache | its loot |
| Shrine | `xp` per point of experience, `stat_point` per point of attack or defence, once per hero |
| Lair | loot plus experience, minus expected losses; only if the forecast is at least `min_safe_lair` and losses at most `max_losses` |
| Enemy hero in sight | its army plus `kill_hero` plus `kill_hero_per_level` per level, minus expected losses; only if the forecast is at least `min_safe` |
| Enemy stronghold | see below |
| Own stronghold | the troops waiting there (`reinforce_weight`), when they are worth the trip (`reinforce_min`, `reinforce_min_share`) |
| Edge of the known land | `explore_cell` per hex a step would uncover, `explore_road_bonus` on a road; `find_town` more while the hero searches for a stronghold (see below) |
| Scholam (Heroes 4's map places, decision 0034) | `xp` per point of experience to the next level, minus the price; once per hero, when it can pay. On arrival it buys the level |
| Shrine or motor pool with a blessing | `blessing_day` per day left in the week, unless the hero carries that blessing already |
| Muster camp | `camp_share` of the troops of its faction it could hire there and pay for. On arrival it hires them |
| Auspex relay | `reveal_cell` per unexplored hex the relay would show |
| Warp nexus | `pp_point` per power point the hero is missing, once a day |
| Rogue Trader outpost | nothing; passing through, it buys a Relic when it has fewer than 2 and at least 6,000 Requisition, and Promethium when it has fewer than 4 and at least 4,000 |
| Something it has no name for | `unknown_object`, once per hero |

Caution (`caution`, off on Easy): a hero that an enemy in sight could catch and beat next turn falls back to a stronghold, and targets inside that enemy's reach count for a quarter (`danger_factor`). The main hero prefers targets within `leash_days` of home (`leash_factor`) until it marches on the enemy.

### Storming a stronghold

- Not before `no_assault_before_day`.
- An undefended stronghold in sight is simply walked into. A defended one is stormed when the forecast says it wins at least `min_win_assault` of the time. That bar drops by `boldness_per_week` each week after the third, down to `min_win_floor`, so two careful sides do not wait forever.
- A stronghold out of sight: the main hero marches over for a look once its army is worth `assault_min_value`, and again when the army has grown by a quarter or a week has passed.
- A stronghold it has never seen: while no stronghold of another player lies in the land it knows, the main hero searches for one, from the same day and with the same army as it would march over for a look. The edge of the known land is then worth `find_town` more to it, and the leash does not hold it back. Without this, retaking nearby sites can outweigh the last unknown land for a whole game: on the campaign's large maps two computers traded sites for 120 days and never saw each other's walls.
- If the look says "not with this army, but with everything at home it would work", it goes "all in": back home, buy everything, take every stack, march. If that is still not enough when it arrives, it calls the assault off.

### Allies, neutral strongholds and retreat (decision 0029)

- **Allies** (players of one team, `GameState.allied`) are never targets: their heroes and strongholds are walked around like its own, a site an ally holds is worth nothing to take, and only foes count as threats (`GameState.is_foe`). It shares its allies' sight, as a person does.
- **A neutral stronghold** (one nobody holds, `owner` -1) is a stronghold like any other, with its garrison as the defence, and it may be stormed before `no_assault_before_day`: nobody's home is at stake.
- **Retreat.** Attacked by a far stronger army, a computer whose hero has reached `retreat_min_level` runs home before battle is joined when the forecast gives the attacker at least `retreat_odds` of the field (`AIPlayer.pre_battle_retreat`). On the battlefield the battle AI sounds the retreat for a computer's side when what it has left weighs less than `retreat_below` of the enemy (`BattleAI.should_retreat`). The hero lives; the army is lost.

### Roaming bands (decision 0049)

- **A band that falls upon a hero** is fought before anything else at the start of the turn (`next_step` takes `GameState.next_ambush`). The hero is the battle's attacker; a hero of `retreat_min_level` or more runs home on the same terms as a defender would, judged by the band's odds (`_ambush_retreat`).
- **A band in sight** ends a march as a hero does. One that would fight is a target weighed like a lair with no spoils: its experience times `xp`, plus `band_nuisance` for each of this player's sites within its reach (it tears their banners down), less the troops the forecast says it costs; it needs `min_safe_lair` like a lair. One that offers to join is worth `band_join_share` of its troops' worth. One that would flee is not worth the walk; walked into anyway, it is let go.
- **A band that would beat a hero** is a predator: the cells next to where it can march in a morning count as danger, so a weak hero keeps away from it or waits in its stronghold.
- **Bands it has seen** are remembered (`bands_seen` in its player's data), as a person would remember them. A hero other than the main hero that such a band would beat keeps out of where it can be fallen upon (`_band_zone`): next to where the band can march in a morning when it is in sight, or anywhere within the leash and one hex of its lair when it is not. It picks no goal there and stops at the edge rather than end a day's march inside (it crosses when it can do so in one day). The main hero is never held back by a band: it carries the war.
- **Once at war** (a foe's stronghold known and day `no_assault_before_day` passed, `_at_war`), the main hero leaves alone the lairs that a new month has filled again (`retaken`) and the bands that threaten none of its sites, so the monsters do not keep it from the enemy.

### Relics, the vault and map powers

What a level does is set by `relics` and `map_powers` (decision 0033):

- `relics` 0 (Easy): a relic it finds is worn if a slot is free, as the rules do by themselves.
- `relics` 1 (Normal): after every move, battle and purchase a hero puts on the best pieces it carries that it can use, slot by slot, by their worth (`_wear_best`).
- `relics` 2 (Hard, Merciless): a hero that stands in its own stronghold with a Relic Vault also sells what it carries and does not wear, and buys the piece that improves most on what it wears, as long as `vault_keep` Requisition and the price of the next building it saves for stay in the coffers (`_visit_vault`).
- `map_powers` (Hard, Merciless): when a hero has picked its goal it may cast a map power first (`_cast_for`). A march power, when the goal lies beyond today's march and within it after the cast. A teleport, to the explored free hex nearest the goal, when that makes the way shorter by `teleport_min_gain` points. The hero that leads the army keeps `pp_keep` of its points for battle. The hero then plans again from where it stands.

Powers in battle are the battle's business, as before. A hero learns its powers when it stands in a stronghold with a power hall, which the build order reaches under `other`.

### Its voice

A computer speaks to the people it plays against, in its faction's voice: when it takes a site of theirs, when it beats them in battle, and when one of its heroes sets out for their stronghold (once a week for each stronghold). The line reaches the person with the news at their next turn; with one person in the game the banner of the computer's turn shows it at once (a step's `say`). Lines are in `taunts` in `data/ai.json`, by faction and by event (`site`, `battle`, `march`), with `{site}`, `{foe}` and `{town}` filled in. Which line is spoken depends on the game's seed and how many it has spoken, never on the dice its play uses, so the lines change nothing in a game. Nothing is said to another computer.

### Hero skills

A skill offer is scored by what one more rank adds: each effect times its weight in `skill_weights` (`default`, overridden per hero role: `warrior`, `support`, `psyker`). On Easy, half the choices are random (`random_skill_pct`).

## In the campaign

One of the two campaign players can be the computer; the setup screen of the campaign offers it, and the other player has to be a person. The choice is kept with the campaign and given to every chapter's game, so nothing here is different from an ordinary game: the same brain, the same levels, the same rules.

- **It plays a chapter as a map.** It knows nothing of the story objective, the Legend, the warden of chapter 4, the stair of chapter 5 that mends, or the dark days of chapters 2 and 6. It completes an objective only where the place is worth something to it as a place: a site for its income, a camp for its loot.
- **Nothing is told to it.** The campaign keeps no card, chronicle or ending for a computer (`Campaign.is_computer`), and the screen shows the person's side of the story throughout (`Campaign.reader_seat`).
- **The passes.** The campaign's maps put guards in single-hex passes between the two strongholds. The computer purges such a guard like any lair, when the forecast is at least `min_safe_lair` and the losses at most `max_losses`, and then marches through the ruins.
- **How it does** is in `docs/campaign/computer-report.md`: two computers at Normal, the whole campaign, once for every two factions in each order. `docs/decisions/0013-campaign.md` ("The computer in a seat") says what was found.

A chapter's story would be taught where sites and lairs get their worth (`_object_worth`, `_add_object_targets`): an objective's place is one more thing worth marching to. None of that is built.

## Settings (`data/ai.json`)

`defaults` is where every level starts, `levels.<id>` what a level changes (a level with `"like": "<id>"` starts from that level instead: Merciless is Hard with more income), `tempers.<faction>` what a faction adds on top of the level's numbers. `order` lists the levels for the setup screen, `default` is used for an unknown level id.

| Key | Meaning |
|---|---|
| `name`, `text` | shown on the setup screen |
| `income_pct` | share of the normal daily income it gets |
| `max_heroes` | most heroes it will own |
| `forecast_sims` | simulated battles per forecast; more is steadier and slower |
| `min_safe` | forecast needed to attack a hero in the field or to step into any fight on the way |
| `min_safe_lair`, `max_losses` | forecast needed and share of the army it may lose when clearing a lair |
| `min_win_assault`, `boldness_per_week` | win share needed to storm a stronghold, and how much that drops per week after the third |
| `no_assault_before_day` | first day it may move against a stronghold |
| `assault_min_value` | army worth (Requisition) before it marches over for a look |
| `rest_pct` | chance per hero per day to do nothing |
| `random_skill_pct` | chance to pick a skill at random |
| `caution` | whether it flees from stronger heroes in sight |
| `save_days` | how many days of income it will wait for the next building |
| `build_order` | what to build, first match first: `tier:N` (a dwelling of that tier), `income`, `defense`, `other` (any building it has no name for), `hero:N` (own N heroes) |
| `leash_days` | how far (days of marching) the main hero likes to stray from home; 0 = no leash |
| `field_min_tier` | lowest unit tier the main hero takes along; lower tiers hold the walls |
| `retreat_min_level` | lowest hero level that retreats; a newer hero fights to the end |
| `retreat_below` | on the battlefield: retreat when its side weighs less than this share of the enemy's |
| `retreat_odds` | before battle: retreat when the attacker's forecast win share is at least this |
| `relics` | 0 = wears what falls into a free slot, 1 = wears the best it carries, 2 = also sells and buys in the Relic Vault |
| `vault_keep` | Requisition it keeps in the coffers when it buys a relic, on top of what the next building costs |
| `map_powers` | whether it casts march and teleport powers on the map |
| `pp_keep` | share of its power points the army's hero keeps for battle when it casts on the map |

`values` are the worths in the table above, plus: `loss_weight` (how much a lost soldier counts against a fight), `min_fight_value` (fights worth less are skipped), `kill_army` (share of an enemy army's worth counted as gain), `town`, `last_town` (prize for a stronghold, and for a player's last one), `scout_town` (worth of marching over for a look), `find_town` (worth added to an edge of the known land while the main hero searches for a stronghold; 0 switches the search off), `defend`, `retreat` (worth of holding a threatened stronghold and of falling back), `predator_safe` (forecast at which an enemy counts as a danger), `threat_min_win` (win share at which an enemy counts as a threat to a stronghold), `guard_max_share` (largest share of the army left behind as a home guard when no tier rule applies), `hero_level_value` (worth of a hero level when picking the main hero), `unknown_loot` (worth of a loot entry it cannot price), `teleport_min_gain` (march points a teleport must save to be cast), `band_join_share` (share of a joining band's worth counted as gain), `band_nuisance` (worth of beating a band for each of its own sites in the band's reach).

After changing anything here or in `ai_player.gd`, run `tests/ai_tests.gd` and regenerate `docs/ai-report.md`, `docs/map-report.md` and `docs/campaign/computer-report.md`. To know whether a change makes a level stronger, play it against another with `tools/ai_duel.gd`; 64 games tell differences of ten games or more, 128 (`games=4`) of about seven. `set=hard.KEY=VALUE` tries a setting without editing the file.

## Teaching it new content

It reads `data/`, so most new content needs nothing:

- **New units, factions, sub-factions, hero classes:** nothing. Unit worth comes from the unit's cost.
- **New buildings:** dwellings (`tier`), income (`income_req`) and walls (`siege_defense`) are recognised. Anything else is built when the build order reaches `other`. A building the rules refuse for a reason it does not know is set aside for the day.
- **New skills or effects:** add the effect key to `skill_weights`. Until then each unknown effect counts as `unknown_key`.
- **New map objects:** a new `kind` is visited once per hero for `unknown_object`. To have it valued properly, add a case to `_object_worth`.
- **New relics and map powers:** nothing. Relics are ranked by their `value`; march and teleport powers are cast by their effect type. A map power with a new effect type needs a case in `_cast_for`.
- **New things a hero can do:** add them where the hero acts, in `_advance` or `_after_move`, calling the GameState method a person's click would call.
- **New lines, or a new faction's voice:** add them to `taunts`. A faction without lines says nothing.
- **A new difficulty level:** add it to `levels` and `order`. The setup screen lists it by itself.

## For the screen and for other code

```gdscript
AIPlayer.is_ai(gs, player_index)     # is this player a computer?
AIPlayer.humans(gs)                  # the living players a person controls
AIPlayer.play_turn(gs)               # a whole turn, no screen; does not end the turn

var ai := AIPlayer.new(gs, gs.current_index())
ai.start_turn()
while true:
    var step := ai.next_step()       # one hex of marching, or a battle to fight
    if step.is_empty():
        break
    if step["kind"] == "battle":
        ai.battle_done(step["battle"], resolver.resolve_now(step["battle"]))
gs.end_turn()
```

A step is `"move"` (one hex), `"power"` (a map power was cast; `to` is where a teleport set the hero down) or `"battle"`. A move or battle step's `say` is a line the computer has just spoken to a person, or `""`.

A player is a computer when its dictionary has `"ai"` set to a level id (`""` or no key means a person; old saves load as people). What it remembers between turns is in the player's `"ai_mem"`, so it is saved with the game.

`AITurn.run(main)` plays the turn on the game screen. With one person in the game the map stays open on that person's side, the computer's heroes are shown wherever the person has sight, and an attack on the person is fought on screen through `main._run_battle`, watched from the defender's side. The bars at the top, the side panel and the line under the cursor stay the person's while the computer moves (`main._shown_player`). When the computer makes the first move of a game, before the person has had a turn, the map is opened on the person's side first (`main.open_on_side`). With several people at the PC the map stays hidden and the attack arrives as news and a replay, like another person's attack, unless all of them are allies: then they share one open map, kept on the first of them (`AIPlayer.watcher`), and an attack on any of them is fought on screen.
