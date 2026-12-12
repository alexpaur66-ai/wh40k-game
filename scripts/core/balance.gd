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
## raised as far as the level allows (one rank per level, Master at most), knowing every
## power that build's rank opens.
## Reports set this to try a build that takes another skill third, in place of the class's
## third (a level 12 hero has it at Master): "special" for the faction's special skill
## (decision 0034), or a skill id. "" keeps the class's order.
static var typical_third := ""
## With a faction id, only that faction's classes take typical_third (the rest keep their order).
static var typical_third_faction := ""
## With a skill id, typical_third takes that skill's place in the build instead of the third's.
static var typical_swap := ""


static func typical_hero(class_id: String, level: int) -> Dictionary:
	var cls: Dictionary = GameData.hero_classes[class_id]
	var skills := {}
	var points := level
	var pool: Array = cls["skills"].duplicate()
	var third := GameData.faction_skill(String(cls.get("faction", ""))) if typical_third == "special" else typical_third
	if typical_third_faction != "" and typical_third_faction != String(cls.get("faction", "")):
		third = ""
	if third != "" and not pool.is_empty() and GameData.skills.has(third):
		pool.erase(third)
		var at := pool.find(typical_swap) if typical_swap != "" else -1
		if at >= 0:
			pool[at] = third
		else:
			pool.insert(mini(2, pool.size()), third)
	var i := 0
	while points > 0 and i < pool.size():
		var take := mini(4, points)
		skills[pool[i]] = take
		points -= take
		i += 1
	var hero := {
		"id": 0, "owner": 0, "class_id": class_id, "name": cls["name"], "pos": Vector2i.ZERO,
		"level": level, "xp": HeroStats.xp_for_level(level), "move_left": 0, "skills": skills,
		"army": [], "alive": true, "bonus": {"attack": 0, "defense": 0}, "visited": [],
		"pending_levels": 0, "offer": [], "boons": [], "subfaction": "",
		"powers": [], "powers_off": [], "studied": 0, "cast_today": [], "artifacts": {}, "pack": [],
	}
	# Every power the build's rank allows, as if studied at home, and a full pool.
	Powers.learn_all(hero)
	return hero


## The rank a hero holds a skill at when it took it as its second skill, by Skirmish
## stage: Basic at level 2, Advanced at level 6, Master at level 12 (decision 0041).
const TAKE_RANK := [1, 2, 4]


## Gives a built hero (typical_hero) `skill_id` at `rank` ("special" = its faction's
## special), paid for with Fortitude's ranks first, then the last ranks of its build in
## the class's order, and learns its powers again. At level 12 that is Fortitude's place.
## For reports and tests that weigh one skill (tools/skirmish_report.gd, decision 0041).
static func take_skill(hero: Dictionary, skill_id: String, rank: int) -> void:
	var cls: Dictionary = GameData.hero_classes[hero["class_id"]]
	var sid := GameData.faction_skill(String(cls.get("faction", ""))) if skill_id == "special" else skill_id
	var skills: Dictionary = hero["skills"].duplicate()
	if sid == "" or skills.has(sid):
		return
	rank = mini(rank, int(hero["level"]))
	var need := rank
	var order: Array = cls["skills"].duplicate()
	order.reverse()
	order.push_front("fortitude")
	for s in order:
		if need <= 0:
			break
		if not skills.has(s):
			continue
		var t := mini(need, int(skills[s]))
		skills[s] = int(skills[s]) - t
		need -= t
		if int(skills[s]) <= 0:
			skills.erase(s)
	skills[sid] = rank
	hero["skills"] = skills
	hero["powers"] = []
	hero["powers_off"] = []
	Powers.learn_all(hero)


## Share of Skirmish fights class `a` wins against class `b` in `stage`, each attacking
## in half of `n`. take_a and take_b: a skill that side's hero took (take_skill at the
## stage's TAKE_RANK), "" for the typical build. Uses each faction's first sub-faction.
static func class_duel(a: String, b: String, stage: int, n: int, take_a := "", take_b := "") -> float:
	var fa := String(GameData.hero_classes[a]["faction"])
	var fb := String(GameData.hero_classes[b]["faction"])
	var sa := {"faction": fa, "hero_class": a, "subfaction": GameData.subfaction_ids(fa)[0]}
	var sb := {"faction": fb, "hero_class": b, "subfaction": GameData.subfaction_ids(fb)[0]}
	var wins := 0
	for i in n:
		var first := i % 2 == 0
		var battle := skirmish([sa, sb] if first else [sb, sa], stage, i)
		var rank := int(TAKE_RANK[clampi(stage, 0, TAKE_RANK.size() - 1)])
		for k in ["attacker", "defender"]:
			var mine: bool = (k == "attacker") == first
			var take: String = take_a if mine else take_b
			if take != "":
				take_skill(battle[k]["hero"], take, rank)
		if AutoResolver.new().resolve_now(battle)["winner"] == ("attacker" if first else "defender"):
			wins += 1
	return float(wins) / n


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


## Staged battles for the title screen's Skirmish button, so fights can be tried
## without playing up to them. Budgets are Requisition per side; heroes get a
## typical build for their level.
const SKIRMISH_STAGES := [
	{"name": "Border clash", "text": "Week 1: level 2 heroes with their first troops.", "level": 2, "budget": 2500.0, "tiers": [1, 2]},
	{"name": "Warzone", "text": "Week 3: level 6 heroes leading three kinds of troops.", "level": 6, "budget": 9000.0, "tiers": [1, 2, 3]},
	{"name": "Apocalypse", "text": "Late game: level 12 heroes and every tier of their faction.", "level": 12, "budget": 30000.0, "tiers": [1, 2, 3, 4]},
]


## A field battle between two players' heroes and armies for one of SKIRMISH_STAGES.
## sides: two {"name", "faction", "hero_class", "subfaction"}; the first attacks.
## Each side carries a "name" for the report, since there is no game to look it up in.
static func skirmish(sides: Array, stage: int, seed: int) -> Dictionary:
	var st: Dictionary = SKIRMISH_STAGES[clampi(stage, 0, SKIRMISH_STAGES.size() - 1)]
	var battle := {"context": "field", "seed": seed, "skirmish": true, "title": String(st["name"])}
	for i in 2:
		var s: Dictionary = sides[i]
		var hero := typical_hero(String(s["hero_class"]), int(st["level"]))
		hero["id"] = i + 1
		hero["owner"] = i
		hero["subfaction"] = s.get("subfaction", "")
		Powers.learn_all(hero)  # again, now that the sub-faction's signature power applies
		hero["name"] = "%s %s" % [GameData.hero_classes[s["hero_class"]]["name"], GameData.hero_classes[s["hero_class"]]["names"][i]]
		var stacks := army(String(s["faction"]), float(st["budget"]), st["tiers"])
		hero["army"] = stacks.duplicate(true)
		battle["attacker" if i == 0 else "defender"] = {
			"player": i, "name": s.get("name", "Player %d" % (i + 1)), "hero": hero,
			"stacks": stacks, "defense_bonus": 0,
		}
	battle["attacker_hero_id"] = 1
	battle["defender_hero_id"] = 2
	return battle
