# Battle interface

The strategy map and battles meet in one place, so a tactical battle mode can be built separately and dropped in without touching map rules.

## Flow
1. A hero moves into an enemy hero, an enemy stronghold, or a guarded lair. `GameState.move_hero()` stops and returns a **battle** Dictionary.
2. The UI (`scripts/ui/main.gd`, `_run_battle`) hands it to the active `BattleResolver` with `start(battle)` and waits for the `finished(battle, result)` signal.
3. The UI calls `GameState.finish_battle(battle, result)`, which updates armies, kills or levels heroes, captures towns, clears lairs and checks for victory.

The alpha resolver is `AutoResolver` (`scripts/core/auto_resolver.gd`), which emits `finished` immediately. A tactical battle resolver would open a battle scene in `start()` and emit `finished` when the fight ends. To switch, set `resolver` in `main.gd`.

## Battle (input)
```
{
  "context": "field" | "siege" | "lair",
  "seed": int,                         # use for any randomness, so replays match
  "attacker": Side,
  "defender": Side,
  ...                                  # map bookkeeping (hero ids, town/object id); pass through untouched
}
Side = {
  "player": int,                       # -1 for neutral guards
  "hero": Dictionary or null,          # a copy of the hero; use HeroStats.compute(hero) for its numbers
  "stacks": [{"unit": String, "count": int}, ...],
  "defense_bonus": int                 # e.g. stronghold walls; add to every defender's defence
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
  "log": [String, ...]                 # shown in the battle report
}
SideResult = {
  "stacks": [{"unit": String, "count": int}, ...],   # SAME LENGTH AND ORDER as the input stacks; dead stacks have count 0
  "hero_alive": bool,                  # false if there was no hero
  "kills_xp": int                      # experience earned by this side's hero
}
```
The losing side must end with every stack at 0 and its hero dead. Keep stack order: siege defenders are the hero's stacks followed by the garrison, and `finish_battle` splits them by position.

## Rules the auto-resolver uses (match them unless the design changes)
- Damage multiplier: +5% per point of attack over defence (max ×4), −2.5% per point of defence over attack (min ×0.3).
- Heroes fight as their own unit and can die.
- Psychic heroes deal their warp blast to a random enemy each round, ignoring defence.
- Acts of Faith heals each stack by a percentage of its lost health each round.
- Experience: each killed unit gives its `xp` value; killing a hero gives 250 × their level.
