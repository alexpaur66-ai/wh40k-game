class_name Powers
## Hero powers, the game's spells (data/powers.json).
##
## Two halves. The first works on hero Dictionaries: which discipline a hero has, how
## many points, which powers it knows. The second works on battle combatants (the
## Dictionaries AutoResolver._build_side makes) and is shared by the quick battle and a
## played battle: can_cast, targets, apply and auto_pick. Everything is static and
## headless.
##
## Effects of battle powers last until the battle ends. Attack, defence and speed are
## changed on the combatant itself; the percentage keys ("dmg_pct", "ward_pct",
## "vulnerable_pct", "resist_pct") are read by AutoResolver._roll_damage and by
## power_damage below. A power never stacks on a unit that already has it.

## Rounds a lasting effect is assumed to matter for when an automatic caster weighs it.
const HORIZON := 2.5
## An automatic caster skips a power that is worth less health than this per point spent.
const MIN_VALUE_PER_POINT := 4.0
const MAX_WARD := 75
const MAX_RESIST := 75


# --- Heroes ------------------------------------------------------------------

static func discipline_id(hero: Dictionary) -> String:
	GameData.ensure_loaded()
	return GameData.class_discipline(hero["class_id"])


static func discipline(hero: Dictionary) -> Dictionary:
	return GameData.disciplines.get(discipline_id(hero), {})


## Rank (0-4) in the skill that drives the hero's discipline.
static func rank(hero: Dictionary) -> int:
	var d := discipline(hero)
	if d.is_empty():
		return 0
	return int(hero["skills"].get(d["skill"], 0))


## Highest power level the hero can use: the rank, but level 1 needs no rank.
static func max_level(hero: Dictionary) -> int:
	return 0 if discipline_id(hero) == "" else maxi(1, rank(hero))


static func max_points(hero: Dictionary) -> int:
	if discipline_id(hero) == "":
		return 0
	var pool: Dictionary = GameData.power_rules["pool"]
	var r := rank(hero)
	var base: int = int(pool["base"]) if r <= 0 else int(pool["by_rank"][mini(r, pool["by_rank"].size()) - 1])
	return maxi(0, base + int(pool["per_level"]) * int(hero["level"]) + int(HeroStats.compute(hero)["power_points"]))


## Points the hero has now. A hero without the "pp" key (tests, staged battles) is full.
static func points(hero: Dictionary) -> int:
	var top := max_points(hero)
	return clampi(int(hero.get("pp", top)), 0, top)


## Points returned at the start of a day in the field.
static func daily_regen(hero: Dictionary) -> int:
	var pool: Dictionary = GameData.power_rules["pool"]
	return maxi(int(pool["regen_min"]), int(ceil(max_points(hero) * float(pool["regen_pct"]) / 100.0)))


static func points_name(hero: Dictionary) -> String:
	return discipline(hero).get("points", "Points")


static func cost(power_id: String) -> int:
	var costs: Array = GameData.power_rules["costs"]
	return int(costs[clampi(int(GameData.powers[power_id]["level"]), 1, costs.size()) - 1])


## Every power this hero could ever hold: its discipline's, without other sub-factions'
## signature powers. Sorted by level, then data order.
static func discipline_powers(hero: Dictionary) -> Array:
	var d := discipline_id(hero)
	var out: Array = []
	if d == "":
		return out
	for level in range(1, 5):
		for id in GameData.powers:
			var p: Dictionary = GameData.powers[id]
			if p["discipline"] != d or int(p["level"]) != level:
				continue
			if p.has("subfaction") and p["subfaction"] != hero.get("subfaction", ""):
				continue
			out.append(id)
	return out


## Teaches the hero whatever it is due and returns the ids newly learned. `hall_level`
## is the highest power level taught where the hero stands (0 in the field); the hero
## remembers the best hall it has studied in, so powers above its rank come later, when
## the rank does, without another visit.
static func sync(hero: Dictionary, hall_level := 0) -> Array:
	if not hero.has("powers"):
		hero["powers"] = []
	if not hero.has("powers_off"):
		hero["powers_off"] = []
	var d := discipline(hero)
	if d.is_empty():
		return []
	hero["studied"] = maxi(int(hero.get("studied", 0)), hall_level)
	var top := max_level(hero)
	var learned: Array = []
	for id in discipline_powers(hero):
		if hero["powers"].has(id):
			continue
		var p: Dictionary = GameData.powers[id]
		var level := int(p["level"])
		if id == d["starter"] or (level <= top and (p.has("subfaction") or level <= int(hero["studied"]))):
			hero["powers"].append(id)
			learned.append(id)
	return learned


## Gives the hero every power its rank allows, as if it had studied everywhere, and a
## full pool. For staged battles, balance runs and tests.
static func learn_all(hero: Dictionary) -> void:
	sync(hero, 4)
	hero["pp"] = max_points(hero)


static func knows(hero: Dictionary, power_id: String) -> bool:
	return hero.get("powers", []).has(power_id)


static func is_on(hero: Dictionary, power_id: String) -> bool:
	return not hero.get("powers_off", []).has(power_id)


## Known powers of one use ("battle" or "map") the hero's rank allows, in level order.
static func usable(hero: Dictionary, use: String) -> Array:
	var top := max_level(hero)
	var out: Array = []
	for id in hero.get("powers", []):
		if not GameData.powers.has(id):
			continue
		var p: Dictionary = GameData.powers[id]
		if p["use"] == use and int(p["level"]) <= top:
			out.append(id)
	out.sort_custom(func(a, b): return int(GameData.powers[a]["level"]) < int(GameData.powers[b]["level"]))
	return out


## Battle powers the hero brings to a fight: known, allowed by rank and not held back.
static func battle_powers(hero: Dictionary) -> Array:
	return usable(hero, "battle").filter(func(id): return is_on(hero, id))


static func map_powers(hero: Dictionary) -> Array:
	return usable(hero, "map")


## One line for tooltips and cards: "Level 2 · 5 Faith".
static func cost_text(hero: Dictionary, power_id: String) -> String:
	return "Level %d · %d %s" % [int(GameData.powers[power_id]["level"]), cost(power_id), points_name(hero)]


# --- Battle: combatants ------------------------------------------------------

## Fills in the power fields of a hero combatant. Called by AutoResolver._build_side.
static func arm(combatant: Dictionary, hero: Dictionary) -> void:
	combatant["discipline"] = discipline_id(hero)
	combatant["pp_max"] = max_points(hero)
	combatant["pp"] = points(hero)
	combatant["powers"] = battle_powers(hero)
	combatant["power_pct"] = int(HeroStats.compute(hero)["power_pct"])
	combatant["cast"] = {}


## "enemy" (one), "enemies" (all), "ally" (one), "allies" (all) or "self".
static func target_kind(power_id: String) -> String:
	return GameData.powers[power_id]["effect"].get("target", "allies")


## "" if the caster can use the power now, otherwise the reason.
static func can_cast(caster: Dictionary, power_id: String) -> String:
	if caster["total_hp"] <= 0:
		return "The hero has fallen."
	if not caster.get("powers", []).has(power_id):
		return "The hero cannot use this power here."
	var p: Dictionary = GameData.powers[power_id]
	if p.get("once", false) and caster["cast"].has(power_id):
		return "Already used in this battle."
	if int(caster["pp"]) < cost(power_id):
		return "Not enough %s." % GameData.disciplines[p["discipline"]]["points"]
	return ""


## Combatants the power can be aimed at (kinds "enemy" and "ally"), or everyone it
## would affect (the other kinds). Empty means casting it now would do nothing.
static func targets(power_id: String, caster: Dictionary, own: Array, foes: Array) -> Array:
	var fx: Dictionary = GameData.powers[power_id]["effect"]
	var type: String = fx["type"]
	var out: Array = []
	match target_kind(power_id):
		"enemy", "enemies":
			for c in foes:
				if c["total_hp"] <= 0:
					continue
				if type == "curse" and (c["effects"].has(power_id) or (fx.get("ranged_only", false) and not c["ranged"])):
					continue
				out.append(c)
		"self":
			if not caster["effects"].has(power_id):
				out.append(caster)
		_:
			for c in own:
				if type == "heal":
					if c["total_hp"] > 0 and c["total_hp"] < c["start_hp"]:
						out.append(c)
					elif c["total_hp"] <= 0 and fx.get("raise", false) and not c["is_hero"]:
						out.append(c)
				elif c["total_hp"] > 0 and not c["effects"].has(power_id):
					out.append(c)
	return out


## Damage a power or warp blast of strength `raw` does to `target`: a hero takes only
## hero_pct of it, then the target's protection against powers and its wards apply.
static func power_damage(target: Dictionary, raw: int, hero_pct := 50) -> int:
	var d := raw
	if target["is_hero"]:
		d = int(d * hero_pct / 100)
	# Curses can strip protection away, but never below none.
	d = int(d * (100 - clampi(int(target.get("resist_pct", 0)), 0, MAX_RESIST)) / 100)
	var taken := taken_multiplier(target)
	if taken != 1.0:
		d = int(round(d * taken))
	return maxi(0, d)


## Share of any damage the target takes after wards and curses (1.0 = all of it).
static func taken_multiplier(target: Dictionary) -> float:
	var ward := clampi(int(target.get("ward_pct", 0)), 0, MAX_WARD)
	var vuln := maxi(0, int(target.get("vulnerable_pct", 0)))
	if ward == 0 and vuln == 0:
		return 1.0
	return (100 - ward) / 100.0 * (100 + vuln) / 100.0


## Strength of the caster's power: (damage or amount + per_level x level) x power strength.
static func strength(power_id: String, caster: Dictionary) -> int:
	var fx: Dictionary = GameData.powers[power_id]["effect"]
	var base: float = float(fx.get("damage", fx.get("amount", 0))) + float(fx.get("per_level", 0)) * int(caster.get("level", 1))
	return int(round(base * (100 + int(caster.get("power_pct", 0))) / 100.0))


## Casts the power: spends the points, changes the combatants and returns the event
## {"t": "power", "side", "from", "power", "name", "kind", "cost", "pp", "targets": [...],
## "text"} (plus "backfire" when a Weirdboy's head takes the strain). Each target entry
## is {"side", "slot", "dmg", "healed", "slain", "raised", "left", "hp", "hp_max"}.
## `target` is the chosen combatant for kinds "enemy" and "ally"; null lets the power's
## own habit choose. Check can_cast first.
static func apply(power_id: String, caster: Dictionary, own: Array, foes: Array, target, rng: RandomNumberGenerator) -> Dictionary:
	var p: Dictionary = GameData.powers[power_id]
	var fx: Dictionary = p["effect"]
	var type: String = fx["type"]
	var kind := target_kind(power_id)
	var price := cost(power_id)
	caster["pp"] = maxi(0, int(caster["pp"]) - price)
	caster["cast"][power_id] = int(caster["cast"].get(power_id, 0)) + 1
	var hit: Array = targets(power_id, caster, own, foes)
	if kind == "enemy" or kind == "ally":
		if target == null or not hit.has(target):
			target = auto_target(power_id, hit, rng)
		hit = [target] if target != null else []
	var event := {
		"t": "power", "side": caster["side"], "from": caster["index"], "power": power_id, "name": p["name"],
		"kind": type, "cost": price, "pp": caster["pp"], "targets": [],
	}
	var total := 0
	var slain_total := 0
	match type:
		"blast":
			var raw := strength(power_id, caster)
			for c in hit:
				var dmg := power_damage(c, raw, int(fx.get("hero_pct", 50)))
				var slain := _damage(c, dmg)
				total += dmg
				slain_total += slain
				event["targets"].append(_target_entry(c, dmg, 0, slain, 0))
		"heal":
			var pool := float(strength(power_id, caster))
			var want := 0.0
			for c in hit:
				want += c["start_hp"] - c["total_hp"]
			var share := minf(1.0, pool / want) if want > 0.0 else 0.0
			for c in hit:
				var before_count: int = c["count"] if c["total_hp"] > 0 else 0
				var was_dead: bool = c["total_hp"] <= 0
				var amount := int(ceil((c["start_hp"] - c["total_hp"]) * share))
				if amount <= 0:
					continue
				c["total_hp"] = mini(c["start_hp"], maxi(0, c["total_hp"]) + amount)
				c["count"] = int(ceil(float(c["total_hp"]) / c["hp_each"]))
				total += amount
				event["targets"].append(_target_entry(c, 0, amount, 0, c["count"] - before_count if was_dead else 0))
		_:
			for c in hit:
				_add_effect(c, power_id, fx)
				var dmg := 0
				var slain := 0
				if fx.has("self_damage_pct") and not c["is_hero"]:
					dmg = int(ceil(c["total_hp"] * float(fx["self_damage_pct"]) / 100.0))
					# The price never takes a unit's last model.
					dmg = mini(dmg, c["total_hp"] - 1)
					slain = _damage(c, dmg) if dmg > 0 else 0
				event["targets"].append(_target_entry(c, maxi(dmg, 0), 0, slain, 0))
	event["text"] = _log_line(caster, p, type, hit, total, slain_total)
	var backfire: Dictionary = GameData.disciplines[p["discipline"]].get("backfire", {})
	if not backfire.is_empty() and rng.randf() * 100.0 < float(backfire["chance_pct"]):
		# The strain never kills: the caster is left with at least 1 health.
		var hurt := mini(int(ceil(caster["start_hp"] * float(backfire["hp_pct"]) / 100.0)), caster["total_hp"] - 1)
		if hurt > 0:
			caster["total_hp"] -= hurt
			event["backfire"] = hurt
			event["caster_hp"] = caster["total_hp"]
			event["caster_hp_max"] = caster["start_hp"]
			event["text"] += " The power kicks back for %d." % hurt
	return event


## The target a power picks by itself among `candidates` (see "auto" in powers.json).
## "biggest" and "strongest" go for troops before the hero, who shrugs off half a blast.
static func auto_target(power_id: String, candidates: Array, rng: RandomNumberGenerator) -> Variant:
	if candidates.is_empty():
		return null
	var habit: String = GameData.powers[power_id]["effect"].get("auto", "random")
	var troops: Array = candidates.filter(func(c): return not c["is_hero"])
	var heroes: Array = candidates.filter(func(c): return c["is_hero"])
	match habit:
		"biggest":
			return _most(troops if not troops.is_empty() else candidates, func(c): return float(c["total_hp"]))
		"strongest":
			return _most(troops if not troops.is_empty() else candidates, func(c): return float(c["hp_each"]))
		"best":
			return _most(candidates, func(c): return (float(c["damage"][0]) + float(c["damage"][1])) * c["count"])
		"hero":
			if not heroes.is_empty():
				return heroes[0]
			return _most(candidates, func(c): return float(c["hp_each"]))
	return AutoResolver.pick_target(candidates, rng)  # like a blow: troops screen their hero


static func _most(list: Array, score: Callable) -> Dictionary:
	var best: Dictionary = list[0]
	var best_score: float = score.call(best)
	for c in list:
		var s: float = score.call(c)
		if s > best_score:
			best = c
			best_score = s
	return best


## What an automatic caster would do now: {} (nothing worth the points; fight with
## weapons instead) or {"power": id, "target": combatant or null}. It weighs each power
## it can cast in health: damage done, health restored, or the damage a lasting effect
## adds and saves over the next few rounds, and casts the best one if that beats the
## hero's own blow. In a fight that is as good as won it saves its points.
## `own_blow` false means the hero has no blow to give this turn, so any power that is
## worth its points is better than nothing.
static func auto_pick(caster: Dictionary, own: Array, foes: Array, rng: RandomNumberGenerator, own_blow := true) -> Dictionary:
	var known: Array = caster.get("powers", [])
	if known.is_empty() or caster["total_hp"] <= 0:
		return {}
	var foe_hp := 0.0
	for c in foes:
		foe_hp += maxi(0, c["total_hp"])
	if foe_hp <= 0.0:
		return {}
	var out_now := _output(own, foes)
	if out_now >= foe_hp:
		return {}  # the enemy falls this round anyway
	var in_now := _output(foes, own)
	var blow := _output([caster], foes) if own_blow else 0.0
	var best := {}
	var best_value := blow
	for id in known:
		if can_cast(caster, id) != "":
			continue
		var hit: Array = targets(id, caster, own, foes)
		if hit.is_empty():
			continue
		var kind := target_kind(id)
		var target = null
		if kind == "enemy" or kind == "ally":
			target = auto_target(id, hit, rng)
			hit = [target]
		var value := _value(id, caster, own, foes, hit, out_now, in_now)
		if value < MIN_VALUE_PER_POINT * cost(id):
			continue
		if value > best_value:
			best_value = value
			best = {"power": id, "target": target}
	return best


# --- internals ---------------------------------------------------------------

static func _value(power_id: String, caster: Dictionary, own: Array, foes: Array, hit: Array, out_now: float, in_now: float) -> float:
	var fx: Dictionary = GameData.powers[power_id]["effect"]
	match fx["type"]:
		"blast":
			var raw := strength(power_id, caster)
			var total := 0.0
			for c in hit:
				total += minf(float(c["total_hp"]), float(power_damage(c, raw, int(fx.get("hero_pct", 50)))))
			return total
		"heal":
			var missing := 0.0
			for c in hit:
				missing += c["start_hp"] - maxi(0, c["total_hp"])
			return minf(missing, float(strength(power_id, caster)))
	# Lasting effect: try it on copies and see what it changes per round.
	var own2: Array = own.map(func(c): return c.duplicate())
	var foes2: Array = foes.map(func(c): return c.duplicate())
	var price := 0.0
	for c in hit:
		var i := own.find(c)
		var copy: Dictionary = own2[i] if i >= 0 else foes2[foes.find(c)]
		_add_mods(copy, fx)
		if fx.has("self_damage_pct") and not c["is_hero"]:
			price += c["total_hp"] * float(fx["self_damage_pct"]) / 100.0
	var value := (_output(own2, foes2) - out_now) * HORIZON + (in_now - _output(foes2, own2)) * HORIZON - price
	# Acting sooner and shrugging off powers are worth something the damage model misses.
	var speed := 0.0
	var resist := 0.0
	for c in hit:
		speed += absf(float(fx.get("speed", 0)))
		resist += absf(float(fx.get("resist_pct", 0)))
	if not hit.is_empty():
		value += out_now * 0.03 * speed / hit.size()
		var enemy_side: Array = foes if own.has(hit[0]) else own
		var warp := 0.0
		for c in enemy_side:
			if c["is_hero"] and c["total_hp"] > 0:
				warp += float(c.get("psy", 0)) + (20.0 + 6.0 * int(c.get("level", 1)) if not c.get("powers", []).is_empty() else 0.0)
		value += warp * HORIZON * (resist / hit.size()) / 100.0
	return value


## Damage per round the living `attackers` deal on average when each hits a random
## living defender. The same math as AutoResolver._roll_damage, without the dice.
static func _output(attackers: Array, defenders: Array) -> float:
	var living: Array = defenders.filter(func(c): return c["total_hp"] > 0)
	if living.is_empty():
		return 0.0
	var total := 0.0
	for a in attackers:
		if a["total_hp"] <= 0:
			continue
		var base: float = (float(a["damage"][0]) + float(a["damage"][1])) * 0.5 * a["count"] * (100 + int(a.get("dmg_pct", 0))) / 100.0
		var mult := 0.0
		for t in living:
			mult += AutoResolver.damage_multiplier(a["attack"], t["defense"]) * taken_multiplier(t)
		total += base * mult / living.size()
	return total


static func _add_effect(c: Dictionary, power_id: String, fx: Dictionary) -> void:
	c["effects"].append(power_id)
	_add_mods(c, fx)


static func _add_mods(c: Dictionary, fx: Dictionary) -> void:
	c["attack"] = maxi(0, int(c["attack"]) + int(fx.get("attack", 0)))
	c["defense"] = maxi(0, int(c["defense"]) + int(fx.get("defense", 0)))
	c["speed"] = maxi(1, int(c["speed"]) + int(fx.get("speed", 0)))
	c["dmg_pct"] = int(c.get("dmg_pct", 0)) + int(fx.get("damage_pct", 0))
	c["ward_pct"] = mini(MAX_WARD, int(c.get("ward_pct", 0)) + int(fx.get("ward_pct", 0)))
	c["vulnerable_pct"] = int(c.get("vulnerable_pct", 0)) + int(fx.get("vulnerable_pct", 0))
	c["resist_pct"] = clampi(int(c.get("resist_pct", 0)) + int(fx.get("resist_pct", 0)), -100, MAX_RESIST)


static func _damage(c: Dictionary, dmg: int) -> int:
	var before: int = c["count"]
	c["total_hp"] = maxi(0, c["total_hp"] - dmg)
	c["count"] = int(ceil(float(c["total_hp"]) / c["hp_each"]))
	return before - c["count"]


static func _target_entry(c: Dictionary, dmg: int, healed: int, slain: int, raised: int) -> Dictionary:
	return {
		"side": c["side"], "slot": c["index"], "dmg": dmg, "healed": healed, "slain": slain, "raised": raised,
		"left": c["count"] if c["total_hp"] > 0 else 0, "hp": maxi(0, c["total_hp"]), "hp_max": c["start_hp"],
	}


static func _log_line(caster: Dictionary, p: Dictionary, type: String, hit: Array, total: int, slain: int) -> String:
	var who := "nothing"
	if hit.size() == 1:
		who = hit[0]["name"]
	elif hit.size() > 1:
		who = "%d units" % hit.size()
	match type:
		"blast":
			return "%s casts %s on %s: %d damage%s." % [caster["name"], p["name"], who, total, " (%d slain)" % slain if slain > 0 else ""]
		"heal":
			return "%s casts %s: %d health restored." % [caster["name"], p["name"], total]
	return "%s casts %s on %s." % [caster["name"], p["name"], who]
