class_name Balance
## Simulation helpers for balancing. Used by tools/balance_report.gd and the tests.
## Everything runs through AutoResolver, so results match real games.

## How much Requisition one unit of each resource is worth when comparing armies.
const RESOURCE_VALUE := {"req": 1.0, "prom": 150.0, "relics": 500.0}


static func value(cost: Dictionary) -> float:
	var v := 0.0
	for k in cost:
		v += float(cost[k]) * RESOURCE_VALUE.get(k, 0.0)
	return v


static func unit_value(unit_id: String) -> float:
	return value(GameData.unit(unit_id)["cost"])


## Army of a faction worth about `budget`, split evenly across the given tiers.
## `alt` uses the alternate dwelling units instead of the first-choice ones.
static func army(faction: String, budget: float, tiers: Array, alt := false) -> Array:
	var units: Array = GameData.factions[faction]["alt_units" if alt else "units"]
	var stacks: Array = []
	for t in tiers:
		var uid: String = units[t - 1]
		var n := int(round(budget / tiers.size() / unit_value(uid)))
		if n > 0:
			stacks.append({"unit": uid, "count": n})
	return stacks


## One stack of a single unit type worth about `budget`.
static func unit_army(unit_id: String, budget: float) -> Array:
	return [{"unit": unit_id, "count": maxi(1, int(round(budget / unit_value(unit_id))))}]


## Army of neutral guards of one unit type worth about `budget`, valued like a tier-2 unit.
static func neutral_army(unit_id: String, budget: float) -> Array:
	var per := float(GameData.unit(unit_id)["xp"]) * 8.0
	return [{"unit": unit_id, "count": maxi(1, int(round(budget / per)))}]


static func fight(att_hero, att: Array, def_hero, def: Array, seed: int) -> Dictionary:
	return AutoResolver.new().resolve_now({
		"context": "field", "seed": seed,
		"attacker": {"player": 0, "hero": att_hero, "stacks": att.duplicate(true), "defense_bonus": 0},
		"defender": {"player": 1, "hero": def_hero, "stacks": def.duplicate(true), "defense_bonus": 0},
	})


## Share of battles faction `a` wins against faction `b` with equal budgets, no heroes.
## Each side attacks in half the fights.
static func duel(a: String, b: String, budget: float, tiers: Array, n: int, seed := 1) -> float:
	var wins := 0
	var army_a := army(a, budget, tiers)
	var army_b := army(b, budget, tiers)
	for i in n:
		if i % 2 == 0:
			if fight(null, army_a, null, army_b, seed + i)["winner"] == "attacker":
				wins += 1
		else:
			if fight(null, army_b, null, army_a, seed + i)["winner"] == "defender":
				wins += 1
	return float(wins) / n


## Budget multiplier faction `a` needs for its mixed army to beat faction `b`'s in half
## the fights (1.0 = perfectly fair, 1.1 = a is 10% weaker for its cost). Bisection in
## log space; each side attacks in half the fights.
static func tie_multiplier(a: String, b: String, budget: float, tiers: Array, n: int, a_alt := false) -> float:
	var lo := log(0.25)
	var hi := log(4.0)
	var ref := army(b, budget, tiers)
	for _i in 12:
		var mid := (lo + hi) / 2.0
		var mine := army(a, budget * exp(mid), tiers, a_alt)
		var wins := 0
		for i in n:
			var r := fight(null, mine, null, ref, 50 + i) if i % 2 == 0 else fight(null, ref, null, mine, 50 + i)
			if (i % 2 == 0) == (r["winner"] == "attacker"):
				wins += 1
		if wins * 2 >= n:
			hi = mid
		else:
			lo = mid
	return exp((lo + hi) / 2.0)


## A hero of `class_id` at `level` with a typical build: the class's first two skills
## raised as far as the level allows (one rank per level, Master at most).
static func typical_hero(class_id: String, level: int) -> Dictionary:
	var cls: Dictionary = GameData.hero_classes[class_id]
	var skills := {}
	var points := level
	var pool: Array = cls["skills"]
	var i := 0
	while points > 0 and i < pool.size():
		var take := mini(4, points)
		skills[pool[i]] = take
		points -= take
		i += 1
	return {
		"id": 0, "owner": 0, "class_id": class_id, "name": cls["name"], "pos": Vector2i.ZERO,
		"level": level, "xp": HeroStats.xp_for_level(level), "move_left": 0, "skills": skills,
		"army": [], "alive": true, "bonus": {"attack": 0, "defense": 0}, "visited": [],
		"pending_levels": 0, "offer": [], "boons": [], "subfaction": "",
	}


## Largest neutral army (in Requisition value) the hero beats alone in at least half the fights.
static func hero_solo_value(hero: Dictionary, neutral_unit: String, n: int) -> float:
	var lo := 0.0
	var hi := 200000.0
	for _step in 14:
		var mid := (lo + hi) / 2.0
		var wins := 0
		for i in n:
			if fight(hero, [], null, neutral_army(neutral_unit, mid), 100 + i)["winner"] == "attacker":
				wins += 1
		if wins * 2 >= n:
			lo = mid
		else:
			hi = mid
	return lo
