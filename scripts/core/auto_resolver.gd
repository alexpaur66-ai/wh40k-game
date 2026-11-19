class_name AutoResolver
extends BattleResolver
## Simulates a battle in rounds without player input.
##
## Each round: psykers unleash warp power, then every hero and stack acts in speed
## order and hits a random enemy, then Acts of Faith heals. The fight goes on until
## one side is destroyed. Heroes fight as their own unit and can die.
##
## Combat math follows Heroes 4 as documented by its community (see
## /mnt/project-files/research/heroes4, section 7): damage = rolled base damage x stack
## size x (attack / defence), clamped, and the target strikes back at the same time,
## once per round. Melee attackers draw return fire from anyone; shooters only from
## other shooters.

const MAX_ROUNDS := 60
const MIN_RATIO := 0.25
const MAX_RATIO := 4.0
const HERO_KILL_XP_PER_LEVEL := 250
const PSY_VS_HERO_PCT := 50       # warp blasts deal this share of their damage to a hero
const HEAL_CAP_BASE := 90 # most health Acts of Faith restore per round:
const HEAL_CAP_PER_LEVEL := 1 # HEAL_CAP_BASE + HEAL_CAP_PER_LEVEL x the hero's level


static func damage_multiplier(attack: int, defense: int) -> float:
	return clampf(float(maxi(attack, 1)) / float(maxi(defense, 1)), MIN_RATIO, MAX_RATIO)


func resolve_now(battle: Dictionary) -> Dictionary:
	GameData.ensure_loaded()
	var rng := RandomNumberGenerator.new()
	rng.seed = int(battle.get("seed", 1))
	var log: Array = []
	var events: Array = []  # structured copy of the log for the battle presentation
	var sides := {
		"attacker": _build_side(battle["attacker"], "attacker"),
		"defender": _build_side(battle["defender"], "defender"),
	}

	var rounds := 0
	while rounds < MAX_ROUNDS and _alive(sides["attacker"]) and _alive(sides["defender"]):
		rounds += 1
		log.append("— Round %d —" % rounds)
		events.append({"t": "round", "n": rounds})
		for side_key in ["attacker", "defender"]:
			var foe_key := _other(side_key)
			for c in sides[side_key]:
				if c["is_hero"] and c["total_hp"] > 0 and c["psy"] > 0 and _alive(sides[foe_key]):
					var target: Dictionary = _pick_target(sides[foe_key], rng)
					# A hero's will turns aside part of the warp (PSY_VS_HERO_PCT).
					var psy: int = c["psy"] if not target["is_hero"] else int(c["psy"] * PSY_VS_HERO_PCT / 100)
					# Shield of Faith: the target side's hero may turn aside part of it.
					psy = int(psy * (100 - int(battle[foe_key].get("_psy_resist", 0))) / 100)
					var slain := _apply_damage(target, psy)
					log.append("%s unleashes the warp on %s: %d damage%s." % [c["name"], target["name"], psy, _slain_text(slain, target)])
					events.append(_event("psy", c, target, psy, slain))

		var order: Array = []
		for side_key in ["attacker", "defender"]:
			for c in sides[side_key]:
				c["retaliated"] = false
				if c["total_hp"] > 0:
					order.append(c)
		order.sort_custom(func(a, b): return a["speed"] > b["speed"] or (a["speed"] == b["speed"] and a["tiebreak"] < b["tiebreak"]))
		for c in order:
			if c["total_hp"] <= 0:
				continue
			var foes: Array = sides[_other(c["side"])]
			if not _alive(foes):
				break
			var target: Dictionary = _pick_target(foes, rng)
			var dmg := _roll_damage(c, target, rng)
			var back := 0
			if not target["retaliated"] and (not c["ranged"] or target["ranged"]):
				target["retaliated"] = true
				back = _roll_damage(target, c, rng)
			var label := _label(c)
			var slain := _apply_damage(target, dmg)
			log.append("%s hit %s for %d%s." % [label, target["name"], dmg, _slain_text(slain, target)])
			var hit := _event("hit", c, target, dmg, slain)
			hit["ranged"] = c["ranged"]
			events.append(hit)
			if back > 0:
				var lost := _apply_damage(c, back)
				log.append("  %s strike back for %d%s." % [target["name"], back, _slain_text(lost, c)])
				var ev := _event("back", target, c, back, lost)
				ev["ranged"] = target["ranged"]
				events.append(ev)

		for side_key in ["attacker", "defender"]:
			var heal: int = battle[side_key].get("_heal_pct", 0)
			if heal <= 0 or not _alive(sides[side_key]) or not _hero_alive(sides[side_key]):
				continue  # Acts of Faith need the hero who leads them
			var healed := 0
			# Heal a share of each living stack's wounds, at most the cap in total per round,
			# so healing cannot outlast any damage late on.
			var want := 0.0
			for c in sides[side_key]:
				if c["total_hp"] > 0:
					want += (c["start_hp"] - c["total_hp"]) * heal / 100.0
			var cap := float(heal_cap(_hero_level(sides[side_key])))
			var share := minf(1.0, cap / want) if want > 0.0 else 1.0
			for c in sides[side_key]:
				if c["total_hp"] <= 0:
					continue  # healing tends the wounded; it does not raise a destroyed stack
				var missing: int = c["start_hp"] - c["total_hp"]
				if missing <= 0:
					continue
				var amount := int(ceil(missing * heal / 100.0 * share))
				c["total_hp"] = mini(c["start_hp"], c["total_hp"] + amount)
				c["count"] = int(ceil(float(c["total_hp"]) / c["hp_each"]))
				healed += amount
			if healed > 0:
				log.append("Acts of Faith restore %d health to the %s." % [healed, side_key])
				# Health after healing goes along with the counts: a wounded hero or a stack
				# that regains no whole model still gets better, and the scene must show it.
				var left := {}
				var hp := {}
				var hp_max := {}
				for c in sides[side_key]:
					left[c["index"]] = c["count"] if c["total_hp"] > 0 else 0
					hp[c["index"]] = maxi(0, c["total_hp"])
					hp_max[c["index"]] = c["start_hp"]
				events.append({"t": "heal", "side": side_key, "amount": healed, "left": left, "hp": hp, "hp_max": hp_max})

	var attacker_alive := _alive(sides["attacker"])
	var defender_alive := _alive(sides["defender"])
	var winner := "attacker"
	if defender_alive and not attacker_alive:
		winner = "defender"
	elif attacker_alive and defender_alive:
		# Stalemate after MAX_ROUNDS: the side with more health left holds the field.
		winner = "attacker" if _hp_fraction(sides["attacker"]) > _hp_fraction(sides["defender"]) else "defender"
		_wipe(sides[_other(winner)])
	log.append("%s wins after %d rounds." % [winner.capitalize(), rounds])
	# Mark the final blow so the presentation can slow it down.
	for i in range(events.size() - 1, -1, -1):
		if events[i]["t"] in ["hit", "back", "psy"]:
			events[i]["last"] = true
			break
	events.append({"t": "end", "winner": winner})

	return {
		"winner": winner,
		"rounds": rounds,
		"attacker": _side_result(sides["attacker"], sides["defender"]),
		"defender": _side_result(sides["defender"], sides["attacker"]),
		"log": log,
		"events": events,
	}


## One structured battle event. Combatants are named by side and slot: slot -1 is the
## hero, 0.. are stacks in input order. "left" is the target's count after the blow.
func _event(kind: String, from: Dictionary, to: Dictionary, dmg: int, slain: int) -> Dictionary:
	return {
		"t": kind, "side": from["side"], "from": from["index"], "to_side": to["side"], "to": to["index"],
		"dmg": dmg, "slain": slain, "left": to["count"] if to["total_hp"] > 0 else 0,
		"hp": to["total_hp"], "hp_max": to["start_hp"],
	}


## Rolled base damage x stack size x attack/defence ratio. Rolls up to 50 models,
## then scales, so huge stacks stay cheap to simulate.
func _roll_damage(c: Dictionary, target: Dictionary, rng: RandomNumberGenerator) -> int:
	var raw := 0.0
	for i in mini(c["count"], 50):
		raw += rng.randf_range(c["damage"][0], c["damage"][1])
	if c["count"] > 50:
		raw *= c["count"] / 50.0
	return int(maxf(1.0, round(raw * damage_multiplier(c["attack"], target["defense"]))))


static func heal_cap(level: int) -> int:
	return HEAL_CAP_BASE + HEAL_CAP_PER_LEVEL * level


func _hero_level(side: Array) -> int:
	for c in side:
		if c["is_hero"]:
			return int(c["level"])
	return 0


func _hero_alive(side: Array) -> bool:
	for c in side:
		if c["is_hero"]:
			return c["total_hp"] > 0
	return false


func _build_side(side: Dictionary, side_key: String) -> Array:
	var out: Array = []
	var hero = side.get("hero")
	var army_atk := 0
	var army_def: int = side.get("defense_bonus", 0)
	var army_spd := 0
	side["_heal_pct"] = 0
	side["_psy_resist"] = 0
	if hero != null:
		var hs := HeroStats.compute(hero)
		army_atk += hs["army_attack"]
		army_def += hs["army_defense"]
		army_spd += hs["army_speed"]
		side["_heal_pct"] = hs["heal_pct"]
		side["_psy_resist"] = hs["psy_resist_pct"]
		out.append({
			"side": side_key, "is_hero": true, "index": -1, "unit": "",
			"name": hero["name"], "attack": hs["attack"], "defense": hs["defense"] + side.get("defense_bonus", 0),
			"hp_each": hs["hp"], "count": 1, "start_count": 1, "total_hp": hs["hp"], "start_hp": hs["hp"],
			"damage": hs["damage"], "speed": hs["speed"], "psy": hs["psy_damage"], "ranged": false, "level": int(hero["level"]), "tiebreak": out.size(),
		})
	var i := 0
	for s in side["stacks"]:
		var u: Dictionary = GameData.unit(s["unit"])
		var count: int = s["count"]
		out.append({
			"side": side_key, "is_hero": false, "index": i, "unit": s["unit"],
			"name": u["name"], "attack": int(u["attack"]) + army_atk, "defense": int(u["defense"]) + army_def,
			"hp_each": int(u["hp"]), "count": count, "start_count": count, "total_hp": count * int(u["hp"]),
			"start_hp": count * int(u["hp"]), "damage": u["damage"], "speed": int(u["speed"]) + army_spd, "ranged": bool(u["ranged"]),
			"psy": 0, "xp": int(u["xp"]), "tiebreak": out.size(),
		})
		i += 1
	return out


func _side_result(own: Array, enemy: Array) -> Dictionary:
	var stacks: Array = []
	var hero_alive := true
	var has_hero := false
	for c in own:
		if c["is_hero"]:
			has_hero = true
			hero_alive = c["total_hp"] > 0
		else:
			stacks.append({"unit": c["unit"], "count": maxi(0, c["count"]) if c["total_hp"] > 0 else 0})
	var xp := 0
	for c in enemy:
		if c["is_hero"]:
			if c["total_hp"] <= 0:
				xp += HERO_KILL_XP_PER_LEVEL * c["level"]
		else:
			var alive: int = c["count"] if c["total_hp"] > 0 else 0
			xp += (c["start_count"] - alive) * c["xp"]
	return {"stacks": stacks, "hero_alive": hero_alive if has_hero else false, "kills_xp": xp}


func _pick_target(foes: Array, rng: RandomNumberGenerator) -> Dictionary:
	var living: Array = foes.filter(func(c): return c["total_hp"] > 0)
	return living[rng.randi_range(0, living.size() - 1)]


func _apply_damage(target: Dictionary, dmg: int) -> int:
	var before: int = target["count"]
	target["total_hp"] = maxi(0, target["total_hp"] - dmg)
	target["count"] = int(ceil(float(target["total_hp"]) / target["hp_each"]))
	return before - target["count"]


func _alive(side: Array) -> bool:
	for c in side:
		if c["total_hp"] > 0:
			return true
	return false


func _wipe(side: Array) -> void:
	for c in side:
		c["total_hp"] = 0
		c["count"] = 0


func _hp_fraction(side: Array) -> float:
	var now := 0.0
	var start := 0.0
	for c in side:
		now += c["total_hp"]
		start += c["start_hp"]
	return now / maxf(start, 1.0)


func _label(c: Dictionary) -> String:
	return c["name"] if c["is_hero"] else "%d %s" % [c["count"], c["name"]]


func _slain_text(slain: int, target: Dictionary) -> String:
	if target["is_hero"]:
		return ", and falls!" if target["total_hp"] <= 0 else ""
	return " (%d slain)" % slain if slain > 0 else ""


func _other(side_key: String) -> String:
	return "defender" if side_key == "attacker" else "attacker"
