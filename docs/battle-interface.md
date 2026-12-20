# Battle interface

The strategy map and battles meet in one place, so a tactical battle mode can be built separately and dropped in without touching map rules.

## Flow
1. A hero moves into an enemy hero, an enemy stronghold, or a guarded lair. `GameState.move_hero()` stops and returns a **battle** Dictionary.
2. The UI (`scripts/ui/main.gd`, `_run_battle`) fights it one of two ways and gets a **result** Dictionary:
   - **Played battle** (decision 0012): `TacticalScene` opens the hex battlefield and people or the battle AI give the orders. Rules in `scripts/core/tactical_battle.gd`.
   - **Quick battle**: the active `BattleResolver` gets `start(battle)` and answers with the `finished(battle, result)` signal; `BattleScene` plays its events back.
3. The UI calls `GameState.finish_battle(battle, result)`, which updates armies, kills or levels heroes, captures towns, clears lairs, queues a report for the defending player's next turn, and checks for victory. A won battle counts even if the winner's hero died in it: the stronghold or lair falls, the fallen hero's survivors garrison a stronghold they fought in and scatter anywhere else (decision 0005).

The quick resolver is `AutoResolver` (`scripts/core/auto_resolver.gd`), which emits `finished` immediately. It also feeds the forecasts and threat words. `TacticalResolver` fights the played rules with the battle AI on both sides and nothing on screen (tests, balance tools). Both give the same result shape, so `finish_battle` does not care how a battle was fought.

`_run_battle(battle, show := true) -> Array` returns `finish_battle`'s events; with `show == false` the caller shows them. Who commands a played battle: the attacking player picks Attack! or Quick battle in `_confirm_battle`; a person who is attacked is asked to take command (or, after a Quick battle, to stand and fight) and may retreat instead when the side offers it. A computer who is attacked may retreat before battle is joined (`AIPlayer.pre_battle_retreat`). A player is a person when `gs.player(i).get("ai", "")` is empty.

**Retreat** (decision 0029): a side may quit a battle when `GameState.can_retreat(battle, side_key)` is true: it has a hero and `"retreat"` names the stronghold it would run to. `GameState` sets it for both sides of a field battle and for the attacker of a siege or a lair; the defenders of a stronghold never retreat. Before battle is joined, `GameState.retreat_result(battle, side_key)` is the whole result; on the battlefield the order is `{"type": "retreat"}`. Either way the retreating side's stacks end at 0, its hero lives, and `finish_battle` puts the hero in the refuge (`GameState.retreat_refuge`) with no movement left.

## Battle (input)
```
{
  "context": "field" | "siege" | "lair",
  "seed": int,                         # use for any randomness, so replays match
  "attacker": Side,
  "defender": Side,
  "title": String,                     # for the presentation: "Assault on the Plague Pit", "Siege of the ...", "<hero> against <hero>"
  "lair_type": String,                 # lair battles only: map object type, for the backdrop
  ...                                  # map bookkeeping (hero ids, town/object id); pass through untouched
}
Side = {
  "player": int,                       # -1 for neutral guards
  "name": String,                      # optional (Skirmish): who to name in the report when there is no game
  "hero": Dictionary or null,          # a copy of the hero; use HeroStats.compute(hero) for its numbers
  "stacks": [{"unit": String, "count": int}, ...],   # a stack may add "hp_pct" and "dmg_pct" (a risen neutral boss, decision 0023)
  "defense_bonus": int,                # e.g. stronghold walls; add to every defender's defence
  "subfaction": String,                # optional: the side's sub-faction id (favoured troops, decision 0011); without it the hero's own is used
  "retreat": String,                   # optional: the stronghold the hero would escape to; absent when the side may not retreat
  "retreat_auto": bool                 # optional: a computer commands the side, so the battle AI may sound the retreat itself
}
```
Unit stats come from `GameData.unit(id)`. Hero numbers (attack, defence, hp, damage, speed, warp blast, healing, army bonuses) come from `HeroStats.compute(hero)`.

## Result (output)
```
{
  "winner": "attacker" | "defender",
  "rounds": int,
  "attacker": SideResult,
  "defender": SideResult,
  "log": [String, ...],                # shown in the battle report
  "events": [Event, ...],              # OPTIONAL: drives the animated battle scene
  "tactical": true,                    # played battles only: the events are battlefield events (below)
  "retreat": "attacker" | "defender"   # OPTIONAL: that side quit the field; its hero lives, its stacks are 0
}
Optional "last": true marks the final damaging event (hit, back or psy), for a slowed-down last blow.
Event = one of (combatants are named by side and slot: slot -1 is the hero, 0.. are input stacks)
  {"t": "round", "n": int}
  {"t": "hit" | "back", "side", "from", "to_side", "to", "dmg", "slain", "left", "hp", "hp_max", "ranged": bool}
  {"t": "psy", "side", "from", "to_side", "to", "dmg", "slain", "left", "hp", "hp_max"}
  {"t": "heal", "side", "amount", "left": {slot: count}, "hp": {slot: health}, "hp_max": {slot: starting health}}
      # "hp" and "hp_max" are the health after healing; replays saved before they existed lack them
      # on the battlefield a hero who tends the wounded (decision 0065) adds "tend": true, "from" (the hero's slot),
      # "slot" (the stack tended) and "raised" (troops of it that stand up again); "left", "hp" and "hp_max" then name that stack only
  {"t": "power", "side", "from", "power": id, "name", "kind": "blast" | "heal" | "buff" | "curse", "cost", "pp",
   "targets": [{"side", "slot", "dmg", "healed", "slain", "raised", "left", "hp", "hp_max"}, ...], "text",
   "backfire", "caster_hp", "caster_hp_max"}   # a hero's power (see Hero powers below); the last three only when it kicked back
  {"t": "end", "winner": "attacker" | "defender"}
SideResult = {
  "stacks": [{"unit": String, "count": int}, ...],   # SAME LENGTH AND ORDER as the input stacks; dead stacks have count 0
  "hero_alive": bool,                  # false if there was no hero
  "kills_xp": int,                     # experience earned by this side's hero
  "hero_pp": int                       # OPTIONAL: power points the hero has left; finish_battle writes it back to the hero
}
```
A played battle (`"tactical": true`) uses the same events plus these, and its replay opens the battlefield (`TacticalScene.setup_replay`):
```
  {"t": "deploy", "cols", "rows", "obstacles": [{"cell": Vector2i, "kind": String}], "units": [{"side", "slot", "cell": Vector2i}]}   # always first
  {"t": "move", "side", "slot", "from": Vector2i, "path": [Vector2i, ...], "jump": bool}
  {"t": "wait" | "defend", "side", "slot"}
  {"t": "rout", "side", "slots": [slot, ...]}   # round limit reached: these units of the beaten side quit the field (count 0)
  {"t": "retreat", "side", "slots": [slot, ...], "to": String}   # the side's hero sounded the retreat: these stacks are lost (count 0), the hero escapes to "to"
  "hit" may carry "weak": true (long range, or a shooter hand to hand) or "charge": true
  {"t": "power", ...}                  # a hero power, as above; the entry of a stack raised from the dead also carries "cell": Vector2i, where it stands again
```
`events` is optional. Without it the battle goes straight to the report. With it, replaying the events from the input counts must end at exactly the result counts (`tests/run_tests.gd` checks this). `left` is the target's count after the blow.

The losing side must end with every stack at 0 and its hero dead, unless it retreated: then its stacks are 0 and its hero lives, and the victor earns experience only for what it had slain before the retreat. When the last blow and the blow struck back leave nobody standing on either side, the attacker is the winner in both kinds of battle (decision 0024): the lair is purged or the stronghold falls, with nobody left to hold it. Keep stack order: siege defenders are the hero's stacks followed by the garrison, and `finish_battle` splits them by position.

## Played battles
`TacticalBattle.new(battle)` deploys both sides; then `active()`, `reach(u)`, `melee_cells(u, target, reach)`, `forecast(...)`, `abilities(u)`, `act(action)`, `take_events()` and `result()` are all the screen, the battle AI (`BattleAI.choose(tb, unit)`) and the tests use. Actions: `move`, `attack` (from a hex next to the target), `shoot` (with `"from"`, a hex of `fire_cells(u, target, reach)`, for troops that fire on the move: walk there, then fire), `cast`, `wait`, `defend`, `retreat` (`retreat_problem(side)` says why a side may not). Troops with teleporters (decision 0067: the trait `teleport`) also take `{"type": "teleport", "to": cell}` once a battle, for a hex of `teleport_cells(u)` (free, at least the trait's `"keep"` hexes from every enemy; none while an enemy stands next to them): it ends their turn and is told as a `move` event marked `"teleport": true` whose `"path"` is the one hex they appear on. A weapon with the trait `indirect` may fire at a hex it does not see (`aims(u, from, to)`), at the trait's `"pct"` of its strength (`shot_at`); the forecast then says `"indirect": true` and no fire comes back from troops that cannot see it, and the `hit` event carries `"indirect": true`. Five more traits (decision 0068): troops with `infiltrate` are deployed the trait's `"ahead"` columns before their front rank (never in a siege); a stack with `last_shot` whose troops a shot fells, when it has no answering fire left or is destroyed, fires once more with the trait's `"pct"` of the fallen (a `back` event marked `"last_shot": true`, with `"fell": true` when the whole stack fell; the `hit` carries `"last_shot"` too, and the forecast says `"fallen"`, `"fallen_min"`, `"fallen_max"`); a blow by troops with `shock_assault` at a hex on or next to an objective deals the trait's `"pct"` more (`shock_mult`; the forecast says `"shock"`, the `hit` event `"shock": true`; `"mult"` stays the blow's own share); troops with `marauders` may give `{"type": "shoot", "target": uid, "from": cell}` while an enemy stands next to them, for a hex of `fire_cells` (`fires_on_the_move` is true for them in a fight); and `long_range` (full damage at any distance) now belongs to a faction's troops. Dark pacts (decision 0069): `attack` and `shoot` take `"pact": true` from troops with the trait `dark_pact` and from the Chaos heroes (`"hero_traits"` in `data/tactics.json`; `pact_pct(u)` is 0 for everyone else and the order is refused): the blow deals that much more, and before it the warp may take its toll, told as a `tick` event marked `"pact": {side, slot}` whose one target has `"why": "pact"`; the `hit` carries `"pact": true`. `forecast(u, target, ranged, from, true)` forecasts the sworn blow: `"pact"` (percent), `"pact_fail"` (chance in 100), `"pact_toll"`, `"pact_slain"`, with `"min"` the blow of the stack the toll has thinned. A hero with `chance_for_glory` deals the trait's `"pct"` more with the first blow hand to hand of its own turn in a battle (the forecast's `"glory"`, the `hit`'s `"glory": true`). The Waaagh! (decision 0070): `{"type": "waaagh"}` is given on the turn of a stack with the trait `waaagh` (the Orks on foot and, through `"hero_traits"`, the Warboss and the Weirdboy), once a battle for its side (`waaagh_problem(u)` says why not), and the stack keeps its turn, like a hero after its warp blast. Until the round ends every living stack of that side with the trait walks the trait's `"move"` hexes farther and strikes `"pct"` harder hand to hand, its blows back too (`waaagh_on(side)`, `waaagh_called(side)`, `waaagh_gift(u)`, `waaagh_mult(u)`; the unit's `"waaagh"`, `"waaagh_pct"` and, for what it takes off the damage done to it, `"field_ward_pct"`, which `Powers.taken_multiplier` adds to a power's ward): a hero with `da_biggest` strikes by that trait's `"pct"` instead, troops with `krumpin_time` take that trait's `"ward_pct"` less. It is told as the event `{"t": "waaagh", "side", "from", "slots"}`; a melee forecast says `"waaagh"` (the percent, already inside `"mult"`) and the `hit` carries `"waaagh": true`. Troops with `righteous_paragons` (Paragon Warsuits) deal the trait's `"pct"` more to a vehicle or a monster (`Powers.is_big`: `"vehicle"` or `"monster"` in `data/units.json`; the unit's `"big_game_pct"`, counted by `AutoResolver.special_pct`), and a forecast says `"big_game"`. The Oath of Moment (decision 0071): `{"type": "oath", "target": uid}` is given on the turn of a stack with the trait `oath_of_moment` (the Space Marines and, through `"hero_traits"`, the Captain and the Librarian), once a round for its side, against a living enemy (`oath_problem(u, target)` says why not), and the stack keeps its turn. Until the round ends every unit of that side with the trait deals the trait's `"pct"` more damage to that enemy with shots and blows, the ones it answers with too (`oath_sworn(side)`, `oath_target(side)`, `oath_pct(u, target)`; the unit's `"oath_pct"`, the enemy's `"sworn"`, counted by `AutoResolver.special_pct`). It is told as the event `{"t": "oath", "side", "from", "to_side", "to"}`; a forecast says `"oath"` (the percent, already inside `"min"` and `"max"`) and the `hit` carries `"oath": true`. A hero's aura (`"auras"`) may ward as well as strengthen: with `"ward"` its troops within the aura's `"reach"` take that percent less of any damage, and with `"self"` so does the hero while one of its own stacks stands within that reach (the Librarian's Mental Fortress; `aura_ward(u, cell)`, the unit's `"aura_ward_pct"`, which `Powers.taken_multiplier` adds to a power's ward; the forecast's `"ward"` and `"ward_lost"`, by the hex the blow is struck from). Every shooter's weapon has a reach (decision 0060: `TacticalBattle.unit_range(unit_id)`, `range_of(u)`; `data/tactics.json` `"ranges"`, else the rule `range_full`): within it a shot deals full damage, beyond it `long_range_pct` (`shot_mult(u, distance)`), and return fire flies by the answering weapon's own reach. In the open and at a lair both sides deploy `deploy_in()` columns in from their edges (`"field"` `"deploy_in"`, by the battle's context). Ground (decision 0062): an obstacle on the straight line between two hexes is cover (`in_cover(from, to)`), which takes `cover_pct` off a shot and off a free warp blast (`shot_at`, `cover_mult`, `blast_cover`; a forecast says `"cover"`; troops with the trait `ignores_cover` and a sure shot ignore it); `objectives` are the marked hexes down the middle column (`"objectives"` in `data/tactics.json`, by the battle's context), each held by the side whose unit last ended a move there (`held(side)`), and worth `hold_pct` more damage to all of that side's units in each round that begins while it holds it (events `objective` and `hold`; the `deploy` event lists them). Line of sight (decision 0063): an obstacle whose kind is in `"tall"` (a wreck, a ruin) on that line hides the two hexes from each other (`sees(from, to)`, `blocker(from, to)` the hex in the way, `seen_from(u, cell)` the enemies in sight): `shot_at` is 0, a `shoot` order at a hidden enemy is refused, `fire_cells` leaves out hexes without a line, a forecast says `"hidden"`, and the free warp blast's `power_targets` are the enemies in sight (its `"why"` says "No enemy in sight." when there is none). Guns answer a charge (decision 0064): `overwatch(u, target, from_cell)` is the share of its shot a stack of shooters fires at `u` as it comes in from `from_cell` to strike it hand to hand (`overwatch_pct`, `overwatch_flame_pct` for the trait `ignores_cover`; 0 for a stack that has answered this round, has an enemy next to it, or is struck by an enemy that takes no step); the shot lands before the blow as a `back` event marked `"overwatch"` and `"ranged"`, a charger it destroys strikes nothing, and a melee forecast says `"overwatch"`, `"ow_min"`, `"ow_max"` and counts the blow of those left standing. A hero's presence (decision 0066): a hero whose class is in `"auras"` in `data/tactics.json` carries `"aura"` (`{"name", "pct", "reach"}`, from `aura_of(hero)`: `"pct"` and `"per_level"` for each level); each of its own troops within `"reach"` hexes of it while it lives carries `"aura_pct"`, that much more damage with shot and blade (`aura_at(u, cell)`, `aura_hero(side)`; set again whenever anyone moves or falls), and a forecast says `"aura"` (what it adds where the blow would be struck from), `"aura_lost"` (the stack stands in the aura now and would strike from beyond it) and `"aura_name"`. Shooters with the trait `normal_melee` fight hand to hand at full strength (`melee_mult`), the others at `shooter_melee_pct`. `quiet_rounds()` and `worn(side, rounds)` say how the last rounds went (nobody lost anything; how much of its health a side lost, healing counted): the battle AI reads them to stop bracing in a quiet battle and to hold a line only while its guns tell (decisions 0060, 0061). Hero powers: `abilities(u)` lists the free warp blast and every battle power with its cost, its target kind and why it cannot be cast now, if it cannot; `power_targets`, `power_damage` and `power_healing` are the forecasts; `{"type": "cast", "power": id, "target": uid}` casts one ("target" only for a power aimed at one unit). Casting a power is the hero's turn; the warp blast is not: it is free once a round and the hero stays the active unit after it. The powers' rules are `Powers`' (see Hero powers below); the battlefield finds a hex for a raised stack and lets a change of speed count at once. Combat math is the quick battle's below; what the battlefield adds is listed in decision 0012, and its numbers are in `data/tactics.json`. `tests/tactical_tests.gd` checks the rules and the result contract, `tests/ui_tactical.gd` plays battles through the screen.

## Rules the auto-resolver uses (match them unless the design changes)
Based on the community-documented Heroes 4 rules in `/mnt/project-files/research/heroes4/towns-map-spells-combat.md` section 7.
- Damage = rolled base damage × stack size × (attack ÷ defence), with the ratio clamped to 0.25–4.
- The target strikes back once per round, computed from its strength before the hit, but only if the hit leaves it standing (decision 0052): a stack destroyed strikes nothing back, except a Sisters' stack with its side's Martyr's Last Blow (once a battle). A vehicle destroyed may blow apart over its neighbours ("deadly_demise"). Melee attacks draw return fire from anyone; shooters only draw it from other shooters.
- Heroes fight as their own unit (melee) and can die.
- Who is hit (decision 0014): stacks are picked evenly. A hero among its troops is picked as often as its share of the health on its side, and never more often than one stack (`AutoResolver.pick_target(foes, rng)`). A hero alone is the only target.
- A hero is careful (decision 0014): while its troops have more health left than the hero, it strikes only a target whose return blow costs it at most 20% of the health it has left (`AutoResolver.return_blow(target, hero)`; a spent return blow costs nothing). Otherwise it waits for the end of the round, then uses a power or holds back.
- Psychic heroes deal their warp blast to an enemy picked like the target of a blow each round, ignoring defence and return fire.
- Acts of Faith heals each stack by a percentage of its lost health each round.
- Experience: each killed unit gives its `xp` value; killing a hero gives 250 × their level.

## Hero powers
Powers are the game's spells (decision 0008, `data/powers.json`). Their rules live in `scripts/core/powers.gd` and are shared, so a played battle and the quick battle cannot drift apart. They work on the combatant Dictionaries `AutoResolver._build_side(side, side_key)` makes: one per hero (slot -1) and per stack, with `attack`, `defense`, `speed`, `damage`, `count`, `hp_each`, `total_hp`, `start_hp`, and the keys powers change: `dmg_pct` (damage dealt), `ward_pct` and `vulnerable_pct` (damage taken, read through `Powers.taken_multiplier`), `resist_pct` (harm from powers and warp blasts) and `effects` (ids of the powers on the unit). `Powers.arm` adds to a hero combatant its `discipline`, `pp`, `pp_max`, `powers` (battle powers it may cast), `power_pct` and `cast`.

- `Powers.can_cast(caster, power_id)` returns "" or the reason. `Powers.target_kind(power_id)` is `enemy`, `enemies`, `ally`, `allies` or `self`; `Powers.targets(power_id, caster, own, foes)` lists the legal targets.
- `Powers.apply(power_id, caster, own, foes, target, rng)` spends the points, changes the combatants and returns the `power` event above.
- `Powers.auto_pick(caster, own, foes, rng, own_blow := true)` is the automatic caster: `{}` or `{"power", "target"}`. Pass `own_blow` false when the hero has no blow to give this turn; any power worth its points is then cast.
- `Powers.power_damage(target, raw, hero_pct)` is the damage a blast or a warp blast does after the hero's half share, resistance and wards.

Rules a battle mode should keep: casting takes the hero's action for the round in place of its own blow; effects last until the battle ends and the same power never stacks on a unit; a power marked `once` is cast once per battle; the free warp blast and the healing of Acts of Faith are not powers and cost nothing. The hero's points go in as `hero["pp"]` and come out as `result[side]["hero_pp"]`.
