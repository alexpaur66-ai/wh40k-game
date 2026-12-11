class_name AutoResolver
extends BattleResolver
## Simulates a battle in rounds without player input.
##
## Each round: psykers unleash warp power, then every hero and stack acts in speed
## order and hits a random enemy, then Acts of Faith heals. The neutral bosses' rules
## (Monsters) work at the start and the end of each round. On its turn a hero casts a
## power instead of striking when Powers.auto_pick finds one worth the points. The fight
## goes on until one side is destroyed. Heroes fight as their own unit and can die.
##
## A played battle (see docs/battle-interface.md) builds its units with _build_side and
## uses _roll_damage, _apply_damage and _side_result from here, and Powers for casting,
## so both kinds of battle share one set of numbers.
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
const HERO_CAUTION_PCT := 20  # a hero among its troops strikes only where the return blow costs it at most this share of its health


## The round being fought, for the rules that change with it (Codex Tactics). The
## played battle sets it when it starts a round, since it rolls damage through here.
var round_no := 0


## The faction specials' share of a stack's damage in percent (decision 0034): Martyrdom
## grows as the army falls (refresh_specials), Codex Tactics follow the round
## (shooting in rounds 1-2, close combat from round 3), Da Big Mob grows with the
## stack's size up to its limit, Veterans of the Long War strike the Imperium harder.
static func special_pct(c: Dictionary, rnd: int, target: Dictionary = {}) -> int:
	var pct := int(c.get("martyr_now", 0))
	var hate := int(c.get("long_war_pct", 0))
	if hate > 0 and bool(GameData.factions.get(String(target.get("faction", "")), {}).get("imperium", false)):
		pct += hate
	var doctrine := int(c.get("doctrine_pct", 0))
	if doctrine > 0:
		if bool(c["ranged"]) and rnd <= 2:
			pct += doctrine
		elif not bool(c["ranged"]) and rnd >= 3:
			pct += doctrine
	var mob := int(c.get("mob_pct", 0))
	if mob > 0:
		pct += mini(mob, int(c["count"]) / 2)
	return pct


## Martyrdom counts the whole army's fallen: after every turn each stack's "martyr_now"
## becomes its Martyrdom times the share of its side's troops' health that is lost.
## Both kinds of battle call it beside Monsters.refresh.
static func refresh_specials(sides: Dictionary) -> void:
	for side_key in sides:
		var start := 0.0
		var now := 0.0
		var martyrs := false
		for c in sides[side_key]:
			if c["is_hero"]:
				continue
			start += float(c["start_hp"])
			now += float(maxi(0, int(c["total_hp"])))
			martyrs = martyrs or int(c.get("martyr_pct", 0)) > 0
		if not martyrs or start <= 0.0:
			continue
		var lost := clampf(1.0 - now / start, 0.0, 1.0)
		for c in sides[side_key]:
			if c.has("martyr_pct"):
				c["martyr_now"] = int(round(float(c["martyr_pct"]) * lost))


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
	log.append_array(Monsters.begin(sides))  # the neutral bosses' rules (decision 0023)

	var rounds := 0
	while rounds < MAX_ROUNDS and _alive(sides["attacker"]) and _alive(sides["defender"]):
		rounds += 1
		round_no = rounds
		log.append("— Round %d —" % rounds)
		events.append({"t": "round", "n": rounds})
		Monsters.refresh(sides)
		refresh_specials(sides)
		for side_key in ["attacker", "defender"]:
			var foe_key := _other(side_key)
			for c in sides[side_key]:
				if c["is_hero"] and c["total_hp"] > 0 and c["psy"] > 0 and _alive(sides[foe_key]):
					var target: Dictionary = pick_target(sides[foe_key], rng)
					# A hero's will turns aside part of the warp (PSY_VS_HERO_PCT).
					# Shield of Faith and the like ("resist_pct") turn aside part of it.
					var psy := Powers.power_damage(target, int(c["psy"]), PSY_VS_HERO_PCT)
					var slain := _apply_damage(target, psy)
					log.append("%s unleashes the warp on %s: %d damage%s." % [c["name"], target["name"], psy, _slain_text(slain, target)])
					events.append(_event("psy", c, target, psy, slain))

		var order: Array = []
		for side_key in ["attacker", "defender"]:
			for c in sides[side_key]:
				c["retaliated"] = false
				c["waited"] = false
				if c["total_hp"] > 0:
					order.append(c)
		order.sort_custom(func(a, b): return a["speed"] > b["speed"] or (a["speed"] == b["speed"] and a["tiebreak"] < b["tiebreak"]))
		var turn := 0
		while turn < order.size():  # a hero that waits joins the end of the order
			var c: Dictionary = order[turn]
			turn += 1
			Monsters.refresh(sides)  # a fallen Patriarch's Brood mind ends at once
			refresh_specials(sides)
			if c["total_hp"] <= 0:
				continue
			var own: Array = sides[c["side"]]
			var foes: Array = sides[_other(c["side"])]
			if not _alive(foes):
				break
			var target: Dictionary
			if c["is_hero"]:
				# A hero among its troops does not stake its life on one blow (decision 0014).
				var safe := _safe_targets(c, own, foes)
				var pick := {} if c["waited"] else Powers.auto_pick(c, own, foes, rng)
				if pick.is_empty() and safe.is_empty():
					if not c["waited"]:
						c["waited"] = true
						order.append(c)  # let the troops draw the return blows first
						continue
					# No blow to give this round: any power worth its points is better.
					pick = Powers.auto_pick(c, own, foes, rng, false)
					if pick.is_empty():
						log.append("%s holds back." % c["name"])
						continue
				if not pick.is_empty():
					var cast := Powers.apply(pick["power"], c, own, foes, pick["target"], rng)
					log.append(cast["text"])
					events.append(cast)
					continue  # casting takes the hero's turn
				target = pick_target(safe, rng)
			else:
				target = pick_target(foes, rng)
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
		events.append_array(Monsters.round_end(sides, log))

	var attacker_alive := _alive(sides["attacker"])
	var defender_alive := _alive(sides["defender"])
	var winner := "attacker"
	if defender_alive and not attacker_alive:
		winner = "defender"
	elif attacker_alive and defender_alive:
		# Stalemate after MAX_ROUNDS: the side with more health left holds the field.
		winner = "attacker" if _hp_fraction(sides["attacker"]) > _hp_fraction(sides["defender"]) else "defender"
		_wipe(sides[_other(winner)])
	log.append("%s wins after %d round%s." % [winner.capitalize(), rounds, "" if rounds == 1 else "s"])
	# Mark the final blow so the presentation can slow it down.
	for i in range(events.size() - 1, -1, -1):
		if events[i]["t"] in ["hit", "back", "psy"] or (events[i]["t"] == "power" and events[i]["kind"] == "blast"):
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
## then scales, so huge stacks stay cheap to simulate. Powers and relics add the
## attacker's "dmg_pct" and the target's wards and curses on top.
func _roll_damage(c: Dictionary, target: Dictionary, rng: RandomNumberGenerator) -> int:
	var raw := 0.0
	for i in mini(c["count"], 50):
		raw += rng.randf_range(c["damage"][0], c["damage"][1])
	if c["count"] > 50:
		raw *= c["count"] / 50.0
	raw *= damage_multiplier(c["attack"], target["defense"])
	var bonus: int = int(c.get("dmg_pct", 0)) + special_pct(c, round_no, target)
	if bonus != 0:
		raw *= maxf(0.1, (100 + bonus) / 100.0)
	raw *= Powers.taken_multiplier(target)
	return int(maxf(1.0, round(raw)))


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


## The units of one side as combatant Dictionaries: the hero first (index -1), then the
## stacks in input order. Fields: "side", "is_hero", "index", "unit", "name", "attack",
## "defense", "hp_each", "count", "start_count", "total_hp", "start_hp", "damage",
## "speed", "psy", "ranged", "level" (hero) or "xp" (stack), "tiebreak"; from powers and
## relics "dmg_pct", "ward_pct", "vulnerable_pct", "resist_pct" and "effects" (ids of the
## powers on the unit); and on a hero the fields Powers.arm adds ("pp", "pp_max",
## "powers", "power_pct", "cast", "discipline").
func _build_side(side: Dictionary, side_key: String) -> Array:
	var out: Array = []
	var hero = side.get("hero")
	var army_atk := 0
	var army_def: int = side.get("defense_bonus", 0)
	var army_spd := 0
	var army_dmg := 0
	var army_ward := 0
	var army_hp := 0
	var ranged_atk := 0
	var melee_atk := 0
	var resist := 0
	var specials := {}   # the faction specials' keys, carried by every stack (special_pct)
	var sub_id: String = side.get("subfaction", "")
	side["_heal_pct"] = 0
	side["_psy_resist"] = 0
	if hero != null:
		var hs := HeroStats.compute(hero)
		army_atk += hs["army_attack"]
		army_def += hs["army_defense"]
		army_spd += hs["army_speed"]
		army_dmg = hs["army_damage_pct"]
		army_ward = hs["army_ward_pct"]
		army_hp = hs["army_hp_pct"]
		ranged_atk = hs["ranged_attack"]
		melee_atk = hs["melee_attack"]
		resist = hs["psy_resist_pct"]
		for k in ["martyr_pct", "doctrine_pct", "mob_pct", "long_war_pct"]:
			if int(hs[k]) != 0:
				specials[k] = int(hs[k])
		if sub_id == "":
			sub_id = hero.get("subfaction", "")
		side["_heal_pct"] = hs["heal_pct"]
		side["_psy_resist"] = resist
		var h := {
			"side": side_key, "is_hero": true, "index": -1, "unit": "",
			"name": hero["name"], "attack": hs["attack"], "defense": hs["defense"] + side.get("defense_bonus", 0),
			"hp_each": hs["hp"], "count": 1, "start_count": 1, "total_hp": hs["hp"], "start_hp": hs["hp"],
			"damage": hs["damage"], "speed": hs["speed"], "psy": hs["psy_damage"], "ranged": false, "level": int(hero["level"]), "tiebreak": out.size(),
			"faction": String(GameData.hero_classes[hero["class_id"]].get("faction", "")),
			"dmg_pct": 0, "ward_pct": hs["ward_pct"], "vulnerable_pct": 0, "resist_pct": resist, "effects": [],
		}
		Powers.arm(h, hero)
		out.append(h)
	var i := 0
	for s in side["stacks"]:
		var u: Dictionary = GameData.unit(s["unit"])
		var count: int = s["count"]
		# Favoured troops of the side's sub-faction ("units" in data/subfactions.json).
		var fav: Dictionary = GameData.subfaction(u["faction"], sub_id).get("units", {}).get(s["unit"], {})
		var hp_each := int(u["hp"])
		# A stack may carry its own "hp_pct" and "dmg_pct" (a risen neutral boss).
		var hp_pct: int = army_hp + int(fav.get("hp_pct", 0)) + int(s.get("hp_pct", 0))
		if hp_pct != 0:
			hp_each = maxi(1, int(round(hp_each * (100 + hp_pct) / 100.0)))
		var is_ranged := bool(u["ranged"])
		var c := {
			"side": side_key, "is_hero": false, "index": i, "unit": s["unit"],
			"name": u["name"], "attack": int(u["attack"]) + army_atk + (ranged_atk if is_ranged else melee_atk) + int(fav.get("attack", 0)),
			"defense": int(u["defense"]) + army_def + int(fav.get("defense", 0)),
			"hp_each": hp_each, "count": count, "start_count": count, "total_hp": count * hp_each,
			"start_hp": count * hp_each, "damage": u["damage"], "speed": int(u["speed"]) + army_spd + int(fav.get("speed", 0)), "ranged": is_ranged,
			"psy": 0, "xp": int(u["xp"]), "tiebreak": out.size(), "faction": String(u.get("faction", "")),
			"dmg_pct": army_dmg + int(fav.get("damage_pct", 0)) + int(s.get("dmg_pct", 0)), "ward_pct": army_ward, "vulnerable_pct": 0, "resist_pct": resist, "effects": [],
		}
		c.merge(specials)
		out.append(c)
		i += 1
	return out


func _side_result(own: Array, enemy: Array) -> Dictionary:
	var stacks: Array = []
	var hero_alive := true
	var has_hero := false
	var hero_pp := 0
	for c in own:
		if c["is_hero"]:
			has_hero = true
			hero_alive = c["total_hp"] > 0
			hero_pp = int(c.get("pp", 0))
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
	# "hero_pp": power points the hero has left; GameState.finish_battle writes it back.
	return {"stacks": stacks, "hero_alive": hero_alive if has_hero else false, "kills_xp": xp, "hero_pp": hero_pp}


## Whom a blow falls on. Stacks are picked evenly. A hero among its troops is one
## fighter among many: a blow finds it as often as its share of the health on its side,
## and never more often than one of the stacks. A hero alone is the only target.
static func pick_target(foes: Array, rng: RandomNumberGenerator) -> Dictionary:
	var living: Array = foes.filter(func(c): return c["total_hp"] > 0)
	var stacks: Array = living.filter(func(c): return not c["is_hero"])
	if stacks.is_empty() or stacks.size() == living.size():
		return living[rng.randi_range(0, living.size() - 1)]
	var hero: Dictionary = living.filter(func(c): return c["is_hero"])[0]
	var health := 0.0
	for c in living:
		health += float(c["total_hp"])
	if rng.randf() < minf(float(hero["total_hp"]) / health, 1.0 / living.size()):
		return hero
	return stacks[rng.randi_range(0, stacks.size() - 1)]


## The living foes a hero may strike. While its troops are the greater part of its
## force (they have more health left than the hero), only those whose return blow would
## cost it at most HERO_CAUTION_PCT of the health it has left; a return blow that is
## spent costs nothing. A hero who is the greater part of its force strikes anyone.
func _safe_targets(hero: Dictionary, own: Array, foes: Array) -> Array:
	var living: Array = foes.filter(func(x): return x["total_hp"] > 0)
	var troops := 0
	for c in own:
		if not c["is_hero"]:
			troops += maxi(0, c["total_hp"])
	if troops <= int(hero["total_hp"]):
		return living
	var limit := HERO_CAUTION_PCT / 100.0 * float(hero["total_hp"])
	return living.filter(func(x): return return_blow(x, hero) <= limit)


## The damage `target` deals on average when it strikes back at `c`: 0 if its return blow
## is spent this round or `c` shoots from beyond its reach.
static func return_blow(target: Dictionary, c: Dictionary) -> float:
	if target["retaliated"] or (c["ranged"] and not target["ranged"]):
		return 0.0
	var raw: float = (float(target["damage"][0]) + float(target["damage"][1])) / 2.0 * float(target["count"])
	raw *= damage_multiplier(target["attack"], c["defense"])
	raw *= maxf(0.1, (100 + int(target.get("dmg_pct", 0))) / 100.0)
	return raw * Powers.taken_multiplier(c)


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
