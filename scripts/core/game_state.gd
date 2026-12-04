class_name GameState
extends RefCounted
## All rules of the strategy map. No UI code lives here, so it runs headless in tests.
##
## Everything is kept in `data`, a tree of plain Dictionaries and Arrays, so a save
## file is just var_to_str(data). Heroes, towns and map objects are Dictionaries and
## are referenced by their "id".

const SAVE_VERSION := 3
const NOWHERE := Vector2i(-1, -1)
## Battles kept per player for the "watch the battle" replay at turn start.
const MAX_REPLAYS := 3

var data: Dictionary = {}
## Forecasts for the map's threat badges, keyed by the preview battle. Not saved.
var _threat_cache: Dictionary = {}


# --- Setup -------------------------------------------------------------------

## setups: one Dictionary per player:
## {"name": String, "faction": String, "hero_class": String (optional), "subfaction": String (optional)}
static func new_game(map_id: String, setups: Array, seed: int = 0) -> GameState:
	GameData.ensure_loaded()
	var gs := GameState.new()
	var map := GameData.load_map(map_id)
	gs.data = {
		"version": SAVE_VERSION,
		"map_id": map_id,
		"map_name": map["name"],
		"width": int(map["width"]),
		"height": int(map["height"]),
		"rows": map["rows"],
		"day": 1,
		"current": 0,
		"players": [],
		"heroes": [],
		"towns": [],
		"objects": [],
		"next_id": 1,
		"seed": seed if seed != 0 else randi(),
		"rng_calls": 0,
		"battles": 0,
		"winner": -1,
	}
	for i in setups.size():
		var s: Dictionary = setups[i]
		gs.data["players"].append({
			"name": s.get("name", "Player %d" % (i + 1)),
			"faction": s["faction"],
			"subfaction": s.get("subfaction", GameData.subfaction_ids(s["faction"])[0]),
			"res": _int_dict(GameData.world["start_resources"]),
			"alive": true,
			"explored": {},
			"news": [],
		})
	for o in map["objects"]:
		var pos := Vector2i(int(o["pos"][0]), int(o["pos"][1]))
		if o["type"] == "town":
			var owner := int(o["player"])
			if owner >= setups.size():
				continue
			gs._add_town(pos, owner, setups[owner]["faction"])
		else:
			var obj := {"id": gs._new_id(), "type": o["type"], "pos": pos, "owner": -1, "cleared": false, "visited": []}
			if o.has("guards"):
				obj["guards"] = []
				for g in o["guards"]:
					obj["guards"].append({"unit": g[0], "count": int(g[1])})
			if o.has("loot"):
				obj["loot"] = _int_dict(o["loot"])
			gs.data["objects"].append(obj)
	for town in gs.data["towns"]:
		gs._weekly_growth(town)
		var faction: Dictionary = GameData.factions[town["faction"]]
		var cls: String = setups[town["owner"]].get("hero_class", faction["hero_classes"][0])
		var hero := gs._create_hero(town["owner"], cls, town["pos"])
		var t1: String = faction["units"][0]
		var t2: String = faction["units"][1]
		hero["army"] = [
			{"unit": t1, "count": int(GameData.unit(t1)["growth"] * 1.5)},
			{"unit": t2, "count": 3},
		]
	gs.begin_turn()
	return gs


func _add_town(pos: Vector2i, owner: int, faction: String) -> Dictionary:
	var town := {
		"id": _new_id(), "pos": pos, "owner": owner, "faction": faction,
		"name": GameData.factions[faction]["town_name"],
		"buildings": ["dwelling_1"], "built_today": false, "hired_today": false,
		"available": {}, "garrison": [],
	}
	data["towns"].append(town)
	return town


func _create_hero(owner: int, class_id: String, pos: Vector2i) -> Dictionary:
	var cls: Dictionary = GameData.hero_classes[class_id]
	var used := {}
	for h in data["heroes"]:
		used[h["name"]] = true
	var name: String = cls["names"][0]
	var pool: Array = cls["names"].filter(func(n): return not used.has(cls["name"] + " " + n))
	if not pool.is_empty():
		name = pool[_rng().randi_range(0, pool.size() - 1)]
	var hero := {
		"id": _new_id(), "owner": owner, "class_id": class_id, "name": cls["name"] + " " + name,
		"pos": pos, "level": 1, "xp": 0, "move_left": 0, "skills": {cls["starting_skill"]: 1},
		"army": [], "alive": true, "bonus": {"attack": 0, "defense": 0}, "visited": [],
		"pending_levels": 0, "offer": [], "boons": [],
		"subfaction": data["players"][owner]["subfaction"],
	}
	hero["move_left"] = HeroStats.compute(hero)["move"]
	data["heroes"].append(hero)
	return hero


# --- Lookups -----------------------------------------------------------------

func width() -> int:
	return data["width"]


func height() -> int:
	return data["height"]


func in_bounds(p: Vector2i) -> bool:
	return p.x >= 0 and p.y >= 0 and p.x < data["width"] and p.y < data["height"]


func terrain_at(p: Vector2i) -> String:
	return data["rows"][p.y][p.x]


func move_cost(p: Vector2i) -> int:
	if not in_bounds(p):
		return -1
	return int(GameData.terrain(terrain_at(p))["cost"])


func current_index() -> int:
	return data["current"]


func current_player() -> Dictionary:
	return data["players"][data["current"]]


func player(i: int) -> Dictionary:
	return data["players"][i]


func hero_by_id(id: int) -> Variant:
	for h in data["heroes"]:
		if h["id"] == id:
			return h
	return null


func town_by_id(id: int) -> Variant:
	for t in data["towns"]:
		if t["id"] == id:
			return t
	return null


func object_by_id(id: int) -> Variant:
	for o in data["objects"]:
		if o["id"] == id:
			return o
	return null


func hero_at(p: Vector2i) -> Variant:
	for h in data["heroes"]:
		if h["alive"] and h["pos"] == p:
			return h
	return null


func town_at(p: Vector2i) -> Variant:
	for t in data["towns"]:
		if t["pos"] == p:
			return t
	return null


## Objects that still matter on the map (cleared caches are gone).
func object_at(p: Vector2i) -> Variant:
	for o in data["objects"]:
		if o["pos"] == p and not (o["type"] == "cache" and o["cleared"]):
			return o
	return null


func heroes_of(player_index: int) -> Array:
	return data["heroes"].filter(func(h): return h["alive"] and h["owner"] == player_index)


func towns_of(player_index: int) -> Array:
	return data["towns"].filter(func(t): return t["owner"] == player_index)


func is_game_over() -> bool:
	return data["winner"] >= 0


# --- Turns -------------------------------------------------------------------

## Starts the current player's turn: income, fresh movement, and fog update.
func begin_turn() -> void:
	Campaign.turn_beginning(self)
	var pi := current_index()
	var p := current_player()
	var income := daily_income(pi)
	for k in income:
		p["res"][k] = p["res"].get(k, 0) + income[k]
	for h in heroes_of(pi):
		h["move_left"] = HeroStats.compute(h)["move"]
	for t in towns_of(pi):
		t["built_today"] = false
		t["hired_today"] = false
	update_explored(pi)


func daily_income(player_index: int) -> Dictionary:
	var inc: Dictionary = Campaign.daily_gifts(self, player_index)  # all 0 outside a campaign
	for t in towns_of(player_index):
		inc["req"] += int(GameData.world["town_income"])
		for b in t["buildings"]:
			inc["req"] += int(GameData.building(b).get("income_req", 0))
	for o in data["objects"]:
		if o["owner"] == player_index:
			var def := GameData.object_def(o["type"])
			for k in def.get("income", {}):
				inc[k] += int(def["income"][k])
	for h in heroes_of(player_index):
		inc["req"] += HeroStats.compute(h)["income_req"]
	return inc


## Passes play to the next living player. Returns {"new_day": bool, "new_week": bool}.
func end_turn() -> Dictionary:
	var n: int = data["players"].size()
	var new_day := false
	var new_week := false
	var next: int = data["current"]
	for _i in n:
		next = (next + 1) % n
		if next == 0:
			new_day = true
		if data["players"][next]["alive"]:
			break
	if new_day:
		data["day"] += 1
		if (data["day"] - 1) % 7 == 0:
			new_week = true
			for t in data["towns"]:
				_weekly_growth(t)
	data["current"] = next
	begin_turn()
	return {"new_day": new_day, "new_week": new_week}


func week() -> int:
	return (data["day"] - 1) / 7 + 1


func _weekly_growth(town: Dictionary) -> void:
	for b in town["buildings"]:
		_grow(town, b)


func _grow(town: Dictionary, building_id: String) -> void:
	for u in GameData.dwelling_units(town["faction"], building_id):
		town["available"][u] = town["available"].get(u, 0) + int(GameData.unit(u)["growth"])


## Units this town can recruit, lowest tier first.
func recruitable_units(town: Dictionary) -> Array:
	var out: Array = []
	for tier in range(1, 5):
		for b in town["buildings"]:
			if int(GameData.building(b).get("tier", 0)) == tier:
				out.append_array(GameData.dwelling_units(town["faction"], b))
	return out


# --- Fog of war --------------------------------------------------------------

func visible_cells(player_index: int) -> Dictionary:
	var out := {}
	for h in heroes_of(player_index):
		_reveal(out, h["pos"], HeroStats.compute(h)["sight"])
	for t in towns_of(player_index):
		_reveal(out, t["pos"], int(GameData.world["town_sight"]))
	return out


func update_explored(player_index: int) -> void:
	var explored: Dictionary = data["players"][player_index]["explored"]
	for c in visible_cells(player_index):
		explored[c] = true


func _reveal(out: Dictionary, center: Vector2i, radius: int) -> void:
	for y in range(center.y - radius, center.y + radius + 1):
		for x in range(center.x - radius - 1, center.x + radius + 2):
			var c := Vector2i(x, y)
			if in_bounds(c) and Hex.distance(center, c) <= radius:
				out[c] = true


# --- Movement ----------------------------------------------------------------

## Cheapest path for `hero` to `target`. Returns {"path": [Vector2i...], "costs": [int...]}
## where costs are cumulative. Empty Dictionary if unreachable. Map objects, towns and
## other heroes can only be the final step, never passed through; a purged lair is the
## exception (see _is_stop).
func find_path(hero: Dictionary, target: Vector2i) -> Dictionary:
	var start: Vector2i = hero["pos"]
	if target == start or not in_bounds(target) or move_cost(target) < 0:
		return {}
	var blocker = hero_at(target)
	if blocker != null and blocker["owner"] == hero["owner"]:
		return {}
	var dist := {start: 0}
	var prev := {}
	var open := [start]
	while not open.is_empty():
		var best_i := 0
		for i in open.size():
			if dist[open[i]] < dist[open[best_i]]:
				best_i = i
		var cur: Vector2i = open[best_i]
		open.remove_at(best_i)
		if cur == target:
			break
		if cur != start and _is_stop(cur):
			continue
		for n in Hex.neighbors(cur):
			var c := move_cost(n)
			if c < 0:
				continue
			var nd: int = dist[cur] + c
			if not dist.has(n) or nd < dist[n]:
				dist[n] = nd
				prev[n] = cur
				if not open.has(n):
					open.append(n)
	if not dist.has(target):
		return {}
	var path: Array = []
	var cur2 := target
	while cur2 != start:
		path.push_front(cur2)
		cur2 = prev[cur2]
	var costs: Array = []
	var total := 0
	for p in path:
		total += move_cost(p)
		costs.append(total)
	return {"path": path, "costs": costs}


## Hexes `hero` can still reach this turn, as {Vector2i: cost}.
func reachable(hero: Dictionary) -> Dictionary:
	var start: Vector2i = hero["pos"]
	var budget: int = hero["move_left"]
	var dist := {start: 0}
	var frontier := [start]
	while not frontier.is_empty():
		var cur: Vector2i = frontier.pop_front()
		if cur != start and _is_stop(cur):
			continue
		for n in Hex.neighbors(cur):
			var c := move_cost(n)
			if c < 0:
				continue
			var nd: int = dist[cur] + c
			if nd > budget:
				continue
			var other = hero_at(n)
			if other != null and other["owner"] == hero["owner"]:
				continue
			if not dist.has(n) or nd < dist[n]:
				dist[n] = nd
				frontier.append(n)
	dist.erase(start)
	return dist


## True if a march has to end on this cell. A purged lair is only ruins and stops nobody:
## once the guards of a pass are beaten, armies walk straight through it.
func _is_stop(p: Vector2i) -> bool:
	if hero_at(p) != null or town_at(p) != null:
		return true
	var obj = object_at(p)
	return obj != null and not _is_ruin(obj)


func _is_ruin(obj: Dictionary) -> bool:
	return GameData.object_def(obj["type"])["kind"] == "lair" and obj["cleared"]


## Walks `hero` along `path` (from find_path) as far as movement allows.
## Returns {"events": Array, "battle": Dictionary or null}. If "battle" is set, the
## caller must resolve it and then call finish_battle(battle, result).
func move_hero(hero: Dictionary, path: Array) -> Dictionary:
	var events: Array = []
	for next in path:
		var cost := move_cost(next)
		if cost < 0 or hero["move_left"] < cost:
			break
		var other = hero_at(next)
		var town = town_at(next)
		var obj = object_at(next)
		if other != null:
			if other["owner"] == hero["owner"]:
				break
			hero["move_left"] = 0
			if town != null and town["owner"] == other["owner"]:
				return {"events": events, "battle": _siege_battle(hero, town)}
			return {"events": events, "battle": _field_battle(hero, other)}
		if town != null and town["owner"] != hero["owner"]:
			if _army_size(town["garrison"]) > 0:
				hero["move_left"] = 0
				return {"events": events, "battle": _siege_battle(hero, town)}
			_step(hero, next, cost)
			hero["move_left"] = 0
			events.append_array(_capture_town(town, hero["owner"]))
			break
		if obj != null and GameData.object_def(obj["type"])["kind"] == "lair" and not obj["cleared"]:
			hero["move_left"] = 0
			return {"events": events, "battle": _lair_battle(hero, obj)}
		_step(hero, next, cost)
		if obj != null and not _is_ruin(obj):
			events.append_array(_visit(hero, obj))
			break
		if town != null:
			break
	return {"events": events, "battle": null}


func _step(hero: Dictionary, p: Vector2i, cost: int) -> void:
	hero["pos"] = p
	hero["move_left"] -= cost
	update_explored(hero["owner"])


func _visit(hero: Dictionary, obj: Dictionary) -> Array:
	var def := GameData.object_def(obj["type"])
	var events: Array = []
	match def["kind"]:
		"site":
			if obj["owner"] != hero["owner"]:
				obj["owner"] = hero["owner"]
				events.append(_msg(def["name"], "%s raises your banner over the %s. %s" % [hero["name"], def["name"], def["text"]]))
				events.append_array(Campaign.site_captured(self, hero, obj))
		"shrine":
			if obj["visited"].has(hero["id"]):
				events.append(_msg(def["name"], "%s has already drawn strength here." % hero["name"]))
			else:
				obj["visited"].append(hero["id"])
				if def.has("xp"):
					events.append(_msg(def["name"], "%s honours the fallen and gains %d experience." % [hero["name"], def["xp"]]))
					events.append_array(grant_xp(hero, int(def["xp"])))
				if def.has("bonus"):
					for k in def["bonus"]:
						hero["bonus"][k] = hero["bonus"].get(k, 0) + int(def["bonus"][k])
					events.append(_msg(def["name"], "%s touches the ancient stone: +1 attack and +1 defence for good." % hero["name"]))
		"cache":
			if not obj["cleared"]:
				obj["cleared"] = true
				var loot: Dictionary = obj.get("loot", {"req": 1000})
				_give(hero["owner"], loot)
				events.append(_msg(def["name"], "%s finds supplies: %s." % [hero["name"], res_text(loot)]))
		"lair":
			pass
	return events


# --- Battles -----------------------------------------------------------------

## The battle `hero` would start by stepping onto `cell`, without starting it, or an
## empty Dictionary if that step starts no battle. Mirrors the checks in move_hero.
## Used by the UI for the "attack or withdraw" preview.
func battle_preview(hero: Dictionary, cell: Vector2i) -> Dictionary:
	if not in_bounds(cell) or move_cost(cell) < 0:
		return {}
	var other = hero_at(cell)
	var town = town_at(cell)
	var obj = object_at(cell)
	if other != null:
		if other["owner"] == hero["owner"]:
			return {}
		if town != null and town["owner"] == other["owner"]:
			return _siege_battle(hero, town, true)
		return _field_battle(hero, other, true)
	if town != null and town["owner"] != hero["owner"]:
		return _siege_battle(hero, town, true) if _army_size(town["garrison"]) > 0 else {}
	if obj != null and GameData.object_def(obj["type"])["kind"] == "lair" and not obj["cleared"]:
		return _lair_battle(hero, obj, true)
	return {}


## Forecast from `sims` seeded auto-resolve runs, without changing the game:
## {"win": share won, "safe": share won with the hero alive (or no hero),
##  "hero_falls": share where the attacking hero dies, "losses": average share of
##  attacking troops lost}. The preview turns "safe" into a threat word.
static func battle_forecast(battle: Dictionary, sims := 9) -> Dictionary:
	var resolver := AutoResolver.new()
	var win := 0
	var safe := 0
	var falls := 0
	var lost := 0.0
	var has_hero: bool = battle["attacker"]["hero"] != null
	var start := 0
	for st in battle["attacker"]["stacks"]:
		start += int(st["count"])
	for i in sims:
		var b := battle.duplicate(true)
		b["seed"] = hash([battle.get("seed", 0), i])
		var r := resolver.resolve_now(b)
		var won: bool = r["winner"] == "attacker"
		var alive: bool = r["attacker"]["hero_alive"] or not has_hero
		if won:
			win += 1
		if won and alive:
			safe += 1
		if has_hero and not r["attacker"]["hero_alive"]:
			falls += 1
		var left := 0
		for st in r["attacker"]["stacks"]:
			left += int(st["count"])
		lost += 1.0 - float(left) / float(maxi(start, 1)) if start > 0 else 0.0
	var n := float(maxi(sims, 1))
	return {"win": win / n, "safe": safe / n, "hero_falls": falls / n, "losses": lost / n}


## Threat rating for the battle `hero` would start by stepping onto `cell`:
## {"word": threat word, "odds": share won with the hero alive, "context": "lair" |
## "field" | "siege"}, or {} when that step starts no battle. Enemy heroes and
## stronghold garrisons are rated only while the hero's owner can see the cell, so the
## rating never gives away a hidden hero. The forecast is cached until the armies or
## hero stats change; each call still builds a preview, so ask once per redraw, not
## once per frame.
func threat_at(hero: Dictionary, cell: Vector2i) -> Dictionary:
	var pv := battle_preview(hero, cell)
	if pv.is_empty():
		return {}
	if pv["context"] != "lair" and not visible_cells(int(hero["owner"])).has(cell):
		return {}
	# Key on what decides the fight, not on where the hero stands or how far it can still go.
	var key := hash([pv["context"], pv["attacker"]["stacks"], HeroStats.compute(hero), pv["defender"]["stacks"],
		HeroStats.compute(pv["defender"]["hero"]) if pv["defender"]["hero"] != null else null, pv["defender"]["defense_bonus"]])
	if not _threat_cache.has(key):
		if _threat_cache.size() > 256:
			_threat_cache.clear()
		var odds: float = battle_forecast(pv)["safe"]
		_threat_cache[key] = {"word": threat_word(odds), "odds": odds, "context": pv["context"]}
	return _threat_cache[key]


static func threat_word(odds: float) -> String:
	if odds >= 0.95:
		return "Easy"
	if odds >= 0.7:
		return "Favourable"
	if odds >= 0.4:
		return "Even"
	if odds >= 0.1:
		return "Risky"
	return "Deadly"


func _battle_base(context: String, attacker: Dictionary, preview := false) -> Dictionary:
	if not preview:
		data["battles"] += 1
	return {
		"context": context,
		"seed": hash([data["seed"], data["battles"] + (1 if preview else 0)]),
		"attacker_hero_id": attacker["id"],
		"attacker": {"player": attacker["owner"], "hero": attacker.duplicate(true), "stacks": attacker["army"].duplicate(true), "defense_bonus": 0},
	}


func _field_battle(attacker: Dictionary, defender: Dictionary, preview := false) -> Dictionary:
	var b := _battle_base("field", attacker, preview)
	b["defender_hero_id"] = defender["id"]
	b["target_pos"] = defender["pos"]
	b["title"] = "%s against %s" % [attacker["name"], defender["name"]]
	b["defender"] = {"player": defender["owner"], "hero": defender.duplicate(true), "stacks": defender["army"].duplicate(true), "defense_bonus": 0}
	return b


func _siege_battle(attacker: Dictionary, town: Dictionary, preview := false) -> Dictionary:
	var b := _battle_base("siege", attacker, preview)
	var defender = hero_at(town["pos"])
	var stacks: Array = []
	b["defender_hero_id"] = -1
	b["defender_hero_stacks"] = 0
	if defender != null:
		b["defender_hero_id"] = defender["id"]
		b["defender_hero_stacks"] = defender["army"].size()
		stacks.append_array(defender["army"].duplicate(true))
	stacks.append_array(town["garrison"].duplicate(true))
	var walls := 0
	for bld in town["buildings"]:
		walls += int(GameData.building(bld).get("siege_defense", 0))
	b["town_id"] = town["id"]
	b["target_pos"] = town["pos"]
	b["title"] = "Siege of the %s" % town["name"]
	b["defender"] = {"player": town["owner"], "hero": defender.duplicate(true) if defender != null else null, "stacks": stacks, "defense_bonus": walls}
	return b


func _lair_battle(attacker: Dictionary, obj: Dictionary, preview := false) -> Dictionary:
	var b := _battle_base("lair", attacker, preview)
	b["object_id"] = obj["id"]
	b["target_pos"] = obj["pos"]
	b["lair_type"] = obj["type"]
	b["title"] = "Assault on the %s" % GameData.object_def(obj["type"])["name"]
	b["defender"] = {"player": -1, "hero": null, "stacks": obj["guards"].duplicate(true), "defense_bonus": 0}
	return b


## Applies a resolver result to the map. Returns events for the UI.
##
## A won battle always counts, even when the winning hero fell in it: a stormed
## stronghold changes hands and a purged lair gives up its loot. The fallen hero's
## surviving troops hold a stronghold they were fighting in, otherwise they scatter,
## because an army cannot travel without a hero.
func finish_battle(battle: Dictionary, result: Dictionary) -> Array:
	var events: Array = []
	var attacker = hero_by_id(battle["attacker_hero_id"])
	var att_won: bool = result["winner"] == "attacker"
	var a_res: Dictionary = result["attacker"]
	var d_res: Dictionary = result["defender"]
	var context: String = battle["context"]
	var town = town_by_id(battle["town_id"]) if context == "siege" else null
	var obj = object_by_id(battle["object_id"]) if context == "lair" else null
	var defender = null
	if battle.get("defender_hero_id", -1) >= 0:
		defender = hero_by_id(battle["defender_hero_id"])

	attacker["army"] = _survivors(a_res["stacks"])
	match context:
		"field":
			defender["army"] = _survivors(d_res["stacks"])
		"siege":
			var split: int = battle["defender_hero_stacks"]
			var all_stacks: Array = d_res["stacks"]
			if defender != null:
				defender["army"] = _survivors(all_stacks.slice(0, split))
			town["garrison"] = _survivors(all_stacks.slice(split))
		"lair":
			obj["guards"] = _survivors(d_res["stacks"])

	var title := "Victory!" if att_won else "Defeat"
	events.append({"type": "battle_report", "title": title, "battle": battle, "result": result})

	var att_left: Array = attacker["army"]
	if not a_res["hero_alive"]:
		_kill_hero(attacker)
		if att_won:
			events.append(_msg("Hero slain", "%s has fallen, but their warriors win the field. %s They can be revived for free in a stronghold." % [attacker["name"], "The survivors hold the stronghold." if context == "siege" else "Without a commander, the survivors scatter."]))
		else:
			events.append(_msg("Hero slain", "%s has fallen. They can be revived for free in a stronghold." % attacker["name"]))
	if defender != null and not d_res["hero_alive"]:
		var def_left: Array = defender["army"]
		_kill_hero(defender)
		if not att_won and context == "siege":
			for s in def_left:
				add_stack(town["garrison"], s["unit"], s["count"])
		events.append(_msg("Hero slain", "%s has fallen. They can be revived for free in a stronghold." % defender["name"]))

	if att_won:
		if attacker["alive"]:
			events.append_array(grant_xp(attacker, a_res["kills_xp"]))
		match context:
			"siege":
				events.append_array(_capture_town(town, attacker["owner"]))
				if attacker["alive"]:
					attacker["pos"] = town["pos"]
				else:
					town["garrison"] = att_left
			"lair":
				obj["cleared"] = true
				if attacker["alive"]:
					attacker["pos"] = obj["pos"]
				var loot: Dictionary = obj.get("loot", {})
				_give(attacker["owner"], loot)
				events.append(_msg(GameData.object_def(obj["type"])["name"], "The lair is purged. Spoils: %s." % res_text(loot)))
		update_explored(attacker["owner"])
	elif defender != null and defender["alive"]:
		for e in grant_xp(defender, d_res["kills_xp"]):
			# Gifts of the Dark Gods and the like concern the defending player, not the attacker.
			if e["type"] == "message":
				_news(defender["owner"], e["text"])
			else:
				events.append(e)
	events.append_array(Campaign.battle_finished(self, battle, result))
	_report_to_defender(battle, result, defender, town)
	_check_elimination(events)
	return events


## Tells the defending player, at the start of their next turn, what happened while
## they were away. Only the attacker sees the battle itself in hotseat play.
func _report_to_defender(battle: Dictionary, result: Dictionary, defender, town) -> void:
	var who: int = battle["defender"]["player"]
	if who < 0:
		return
	var att_name: String = battle["attacker"]["hero"]["name"]
	var att_player: String = player(battle["attacker"]["player"])["name"]
	var att_won: bool = result["winner"] == "attacker"
	var text := ""
	if battle["context"] == "siege":
		text = "%s of %s stormed the %s" % [att_name, att_player, town["name"]]
		text += " and took it." if att_won else ", and the garrison held."
	else:
		text = "%s of %s attacked %s" % [att_name, att_player, defender["name"]]
		text += ", who was defeated." if att_won else ", and was beaten back."
	if defender != null and not result["defender"]["hero_alive"]:
		text += " %s has fallen and can be revived for free in a stronghold." % defender["name"]
	if not att_won and not result["attacker"]["hero_alive"]:
		text += " %s was slain." % att_name
	_news(who, text)
	# Kept so the defender can watch the fight at the start of their turn.
	var p: Dictionary = data["players"][who]
	if not p.has("replays"):
		p["replays"] = []
	var title := "Victory!" if not att_won else "Defeat"
	p["replays"].append({"title": title, "text": text, "battle": battle, "result": result})
	while p["replays"].size() > MAX_REPLAYS:
		p["replays"].pop_front()


## Returns and clears the battles fought against a player since their last turn, oldest
## first: [{"title", "text", "battle", "result"}]. Older saves have none.
func take_replays(player_index: int) -> Array:
	var p: Dictionary = data["players"][player_index]
	var out: Array = p.get("replays", []).duplicate()
	p["replays"] = []
	return out


func _news(player_index: int, text: String) -> void:
	data["players"][player_index]["news"].append(text)


## Returns and clears the messages queued for a player since their last turn.
func take_news(player_index: int) -> Array:
	var p: Dictionary = data["players"][player_index]
	var out: Array = p["news"].duplicate()
	p["news"] = []
	return out


func _survivors(stacks: Array) -> Array:
	return stacks.filter(func(s): return s["count"] > 0).map(func(s): return {"unit": s["unit"], "count": int(s["count"])})


func _kill_hero(hero: Dictionary) -> void:
	hero["alive"] = false
	hero["pos"] = NOWHERE
	hero["army"] = []
	hero["move_left"] = 0


func _capture_town(town: Dictionary, new_owner: int) -> Array:
	var old: int = town["owner"]
	town["owner"] = new_owner
	town["garrison"] = []
	var events := [_msg("Stronghold taken", "The %s now flies the banner of %s." % [town["name"], player(new_owner)["name"]])]
	update_explored(new_owner)
	if old >= 0:
		_check_elimination(events)
	return events


func _check_elimination(events: Array) -> void:
	for i in data["players"].size():
		var p: Dictionary = data["players"][i]
		if p["alive"] and towns_of(i).is_empty():
			p["alive"] = false
			for h in heroes_of(i):
				_kill_hero(h)
			events.append(_msg("Eliminated", "%s has lost their last stronghold." % p["name"]))
	var alive: Array = []
	for i in data["players"].size():
		if data["players"][i]["alive"]:
			alive.append(i)
	if alive.size() == 1 and data["winner"] < 0:
		data["winner"] = alive[0]
		events.append({"type": "game_over", "winner": alive[0]})


# --- Heroes: experience and skills -------------------------------------------

## Adds experience, queues level-ups and prepares a skill offer. Returns events.
func grant_xp(hero: Dictionary, xp: int) -> Array:
	# A campaign chapter caps hero levels: experience stops just short of the next level.
	var cap: int = data.get("level_cap", 0)
	if cap > 0:
		xp = mini(xp, HeroStats.xp_for_level(cap + 1) - 1 - int(hero["xp"]))
	if xp <= 0:
		return []
	var before: int = HeroStats.level_for_xp(hero["xp"])
	hero["xp"] += xp
	var after := HeroStats.level_for_xp(hero["xp"])
	# The cap is on what the hero ends with. Whatever was added to the award on its way
	# here (a bonus to experience, say), the hero stops one point short of the next level.
	if cap > 0 and after > cap:
		hero["xp"] = HeroStats.xp_for_level(cap + 1) - 1
		after = cap
	var events: Array = []
	if after > before:
		hero["level"] = after
		if GameData.hero_classes[hero["class_id"]].get("chaos_boons", false):
			for _i in after - before:
				events.append(_roll_chaos_gift(hero))
				if hero["class_id"] == "chaos_spawn":
					return events
		if GameData.hero_classes[hero["class_id"]]["skills"].is_empty():
			return events
		hero["pending_levels"] += after - before
		if hero["offer"].is_empty():
			_make_offer(hero)
		events.append({"type": "level_up", "hero_id": hero["id"], "levels": after - before})
	return events


## Chaos heroes gain a random boon each level, but may be twisted into Chaos Spawn.
func _roll_chaos_gift(hero: Dictionary) -> Dictionary:
	var rng := _rng()
	if rng.randf() * 100.0 < float(GameData.chaos_boons["spawn_chance_pct"]):
		var old_name: String = hero["name"]
		var short: String = old_name.trim_prefix(GameData.hero_classes[hero["class_id"]]["name"] + " ")
		hero["class_id"] = "chaos_spawn"
		hero["name"] = "Spawn of " + short
		hero["skills"] = {}
		hero["boons"] = []
		hero["pending_levels"] = 0
		hero["offer"] = []
		return _msg("Spawndom!", "The gifts of the Dark Gods overwhelm %s. Mind and body dissolve into a raging Chaos Spawn: monstrously strong, but it will never learn another skill." % old_name)
	var ids: Array = GameData.chaos_boons["boons"].keys()
	var boon: String = ids[rng.randi_range(0, ids.size() - 1)]
	hero["boons"].append(boon)
	return _msg("Gift of the Dark Gods", "%s is granted %s." % [hero["name"], GameData.chaos_boons["boons"][boon]["name"]])


func _make_offer(hero: Dictionary) -> void:
	var pool: Array = GameData.hero_classes[hero["class_id"]]["skills"]
	var upgrades: Array = pool.filter(func(s): return hero["skills"].has(s) and hero["skills"][s] < 4)
	var fresh: Array = pool.filter(func(s): return not hero["skills"].has(s))
	var rng := _rng()
	var offer: Array = []
	if not upgrades.is_empty():
		offer.append(upgrades[rng.randi_range(0, upgrades.size() - 1)])
	if not fresh.is_empty():
		offer.append(fresh[rng.randi_range(0, fresh.size() - 1)])
	while offer.size() < 2:
		var left: Array = upgrades.filter(func(s): return not offer.has(s))
		if left.is_empty():
			break
		offer.append(left[rng.randi_range(0, left.size() - 1)])
	hero["offer"] = offer


## Spends one pending level on offer[index]. Returns true if another choice is waiting.
func choose_skill(hero: Dictionary, index: int) -> bool:
	if hero["offer"].is_empty() or hero["pending_levels"] <= 0:
		return false
	var skill: String = hero["offer"][clampi(index, 0, hero["offer"].size() - 1)]
	hero["skills"][skill] = hero["skills"].get(skill, 0) + 1
	hero["pending_levels"] -= 1
	hero["offer"] = []
	if hero["pending_levels"] > 0:
		_make_offer(hero)
		if hero["offer"].is_empty():
			hero["pending_levels"] = 0
	return not hero["offer"].is_empty()


# --- Towns -------------------------------------------------------------------

func can_build(town: Dictionary, building_id: String) -> String:
	var b := GameData.building(building_id)
	if town["buildings"].has(building_id):
		return "Already built."
	if b.has("blocks") and town["buildings"].has(b["blocks"]):
		return "Ruled out: this stronghold built %s instead." % GameData.building(b["blocks"])["name"]
	if town["built_today"]:
		return "Only one building per day."
	var reqs := GameData.building_requires(building_id)
	if not reqs.is_empty():
		var met := false
		var names: Array = []
		for r in reqs:
			met = met or town["buildings"].has(r)
			names.append(GameData.building(r)["name"])
		if not met:
			return "Requires %s." % " or ".join(names)
	if not can_afford(town["owner"], b["cost"]):
		return "Not enough resources."
	return ""


func build(town: Dictionary, building_id: String) -> String:
	var err := can_build(town, building_id)
	if err != "":
		return err
	_pay(town["owner"], GameData.building(building_id)["cost"])
	town["buildings"].append(building_id)
	town["built_today"] = true
	_grow(town, building_id)
	return ""


func max_recruit(town: Dictionary, unit_id: String) -> int:
	var avail: int = town["available"].get(unit_id, 0)
	var cost: Dictionary = GameData.unit(unit_id)["cost"]
	var res: Dictionary = player(town["owner"])["res"]
	var n := avail
	for k in cost:
		if cost[k] > 0:
			n = mini(n, int(res.get(k, 0) / cost[k]))
	return maxi(n, 0)


## Recruits into the garrison. Returns "" on success or a reason.
func recruit(town: Dictionary, unit_id: String, count: int) -> String:
	if count <= 0 or count > max_recruit(town, unit_id):
		return "Cannot recruit that many."
	if not add_stack(town["garrison"], unit_id, count):
		return "The garrison has no room for another unit type."
	var cost: Dictionary = GameData.unit(unit_id)["cost"]
	var total := {}
	for k in cost:
		total[k] = cost[k] * count
	_pay(town["owner"], total)
	town["available"][unit_id] -= count
	return ""


## Merges into an existing stack of the same unit or adds a new one. False if full.
func add_stack(army: Array, unit_id: String, count: int) -> bool:
	for s in army:
		if s["unit"] == unit_id:
			s["count"] += count
			return true
	if army.size() >= int(GameData.world["max_stacks"]):
		return false
	army.append({"unit": unit_id, "count": count})
	return true


## Moves a whole stack between a town garrison and the hero standing in it.
func transfer_stack(town: Dictionary, hero: Dictionary, from_garrison: bool, index: int) -> String:
	var src: Array = town["garrison"] if from_garrison else hero["army"]
	var dst: Array = hero["army"] if from_garrison else town["garrison"]
	if index < 0 or index >= src.size():
		return "No such unit."
	var s: Dictionary = src[index]
	if not add_stack(dst, s["unit"], s["count"]):
		return "No room for another unit type."
	src.remove_at(index)
	return ""


func can_hire(town: Dictionary) -> String:
	if town["hired_today"]:
		return "Only one hero per day."
	if hero_at(town["pos"]) != null:
		return "A hero is already in the stronghold. Move them out first."
	if not can_afford(town["owner"], {"req": GameData.world["hire_cost"]}):
		return "Not enough Requisition."
	return ""


func hire_hero(town: Dictionary, class_id: String) -> String:
	var err := can_hire(town)
	if err != "":
		return err
	_pay(town["owner"], {"req": GameData.world["hire_cost"]})
	town["hired_today"] = true
	var hero := _create_hero(town["owner"], class_id, town["pos"])
	hero["move_left"] = 0
	Campaign.hero_hired(self, hero)
	return ""


## Fallen heroes return for free in any of their owner's strongholds (one hero per stronghold per day).
func can_revive(town: Dictionary, hero: Dictionary) -> String:
	if hero["alive"] or hero["owner"] != town["owner"]:
		return "That hero cannot be revived here."
	if town["hired_today"]:
		return "Only one hero per day."
	if hero_at(town["pos"]) != null:
		return "A hero is already in the stronghold. Move them out first."
	return ""


func revive_hero(town: Dictionary, hero: Dictionary) -> String:
	var err := can_revive(town, hero)
	if err != "":
		return err
	town["hired_today"] = true
	hero["alive"] = true
	hero["pos"] = town["pos"]
	hero["move_left"] = 0
	return ""


func dead_heroes_of(player_index: int) -> Array:
	return data["heroes"].filter(func(h): return not h["alive"] and h["owner"] == player_index)


# --- Resources ---------------------------------------------------------------

func can_afford(player_index: int, cost: Dictionary) -> bool:
	var res: Dictionary = player(player_index)["res"]
	for k in cost:
		if res.get(k, 0) < cost[k]:
			return false
	return true


func _pay(player_index: int, cost: Dictionary) -> void:
	var res: Dictionary = player(player_index)["res"]
	for k in cost:
		res[k] = res.get(k, 0) - int(cost[k])


func _give(player_index: int, loot: Dictionary) -> void:
	var res: Dictionary = player(player_index)["res"]
	for k in loot:
		res[k] = res.get(k, 0) + int(loot[k])


static func res_text(res: Dictionary) -> String:
	var names := {"req": "Requisition", "prom": "Promethium", "relics": "Relics"}
	var parts: Array = []
	for k in ["req", "prom", "relics"]:
		if res.get(k, 0) != 0:
			parts.append("%d %s" % [res[k], names[k]])
	return ", ".join(parts) if not parts.is_empty() else "nothing"


# --- Save / load -------------------------------------------------------------

func save_to(path: String) -> Error:
	var f := FileAccess.open(path, FileAccess.WRITE)
	if f == null:
		return FileAccess.get_open_error()
	f.store_string(var_to_str(data))
	return OK


static func load_from(path: String) -> GameState:
	if save_problem(path) != "":
		return null
	var parsed: Dictionary = str_to_var(FileAccess.get_file_as_string(path))
	GameData.ensure_loaded()
	var gs := GameState.new()
	gs.data = _upgrade(parsed)
	return gs


## "" if the save at `path` can be loaded, otherwise the reason to show the player.
static func save_problem(path: String) -> String:
	if not FileAccess.file_exists(path):
		return "There is no saved game yet."
	var parsed = str_to_var(FileAccess.get_file_as_string(path))
	if typeof(parsed) != TYPE_DICTIONARY or not parsed.has("version"):
		return "The save file is damaged and cannot be loaded."
	var v := int(parsed["version"])
	if v < 2 or v > SAVE_VERSION:
		return "The saved game is from a%s version of the game and cannot be loaded." % ("n older" if v < SAVE_VERSION else " newer")
	return ""


## Brings a save from an older compatible version up to date.
static func _upgrade(d: Dictionary) -> Dictionary:
	if int(d["version"]) < 3:
		for p in d["players"]:
			if not p.has("news"):
				p["news"] = []
	d["version"] = SAVE_VERSION
	return d


# --- Helpers -----------------------------------------------------------------

func _new_id() -> int:
	var id: int = data["next_id"]
	data["next_id"] += 1
	return id


func _rng() -> RandomNumberGenerator:
	var rng := RandomNumberGenerator.new()
	data["rng_calls"] += 1
	rng.seed = hash([data["seed"], data["rng_calls"]])
	return rng


func _army_size(stacks: Array) -> int:
	var n := 0
	for s in stacks:
		n += s["count"]
	return n


static func _int_dict(d: Dictionary) -> Dictionary:
	var out := {}
	for k in d:
		out[k] = int(d[k])
	return out


static func _msg(title: String, text: String) -> Dictionary:
	return {"type": "message", "title": title, "text": text}
