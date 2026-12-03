# Battle interface

The strategy map and battles meet in one place, so a tactical battle mode can be built separately and dropped in without touching map rules.

## Flow
1. A hero moves into an enemy hero, an enemy stronghold, or a guarded lair. `GameState.move_hero()` stops and returns a **battle** Dictionary.
2. The UI (`scripts/ui/main.gd`, `_run_battle`) hands it to the active `BattleResolver` with `start(battle)` and waits for the `finished(battle, result)` signal.
3. The UI calls `GameState.finish_battle(battle, result)`, which updates armies, kills or levels heroes, captures towns, clears lairs, queues a report for the defending player's next turn, and checks for victory. A won battle counts even if the winner's hero died in it: the stronghold or lair falls, the fallen hero's survivors garrison a stronghold they fought in and scatter anywhere else (decision 0005).

The alpha resolver is `AutoResolver` (`scripts/core/auto_resolver.gd`), which emits `finished` immediately. A tactical battle resolver would open a battle scene in `start()` and emit `finished` when the fight ends. To switch, set `resolver` in `main.gd`.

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
  "stacks": [{"unit": String, "count": int}, ...],
  "defense_bonus": int,                # e.g. stronghold walls; add to every defender's defence
  "subfaction": String                 # optional: the side's sub-faction id (favoured troops, decision 0011); without it the hero's own is used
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
  "events": [Event, ...]               # OPTIONAL: drives the animated battle scene
}
Optional "last": true marks the final damaging event (hit, back or psy), for a slowed-down last blow.
Event = one of (combatants are named by side and slot: slot -1 is the hero, 0.. are input stacks)
  {"t": "round", "n": int}
  {"t": "hit" | "back", "side", "from", "to_side", "to", "dmg", "slain", "left", "hp", "hp_max", "ranged": bool}
  {"t": "psy", "side", "from", "to_side", "to", "dmg", "slain", "left", "hp", "hp_max"}
  {"t": "heal", "side", "amount", "left": {slot: count}, "hp": {slot: health}, "hp_max": {slot: starting health}}
      # "hp" and "hp_max" are the health after healing; replays saved before they existed lack them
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
`events` is optional. Without it the battle goes straight to the report, so a future tactical battle can skip it or emit its own. With it, replaying the events from the input counts must end at exactly the result counts (`tests/run_tests.gd` checks this). `left` is the target's count after the blow.

The losing side must end with every stack at 0 and its hero dead. Keep stack order: siege defenders are the hero's stacks followed by the garrison, and `finish_battle` splits them by position.

## Rules the auto-resolver uses (match them unless the design changes)
Based on the community-documented Heroes 4 rules in `/mnt/project-files/research/heroes4/towns-map-spells-combat.md` section 7.
- Damage = rolled base damage × stack size × (attack ÷ defence), with the ratio clamped to 0.25–4.
- The target strikes back at the same time, once per round, computed from its strength before the hit. Melee attacks draw return fire from anyone; shooters only draw it from other shooters.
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
