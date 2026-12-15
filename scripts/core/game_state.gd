class_name GameState
extends RefCounted
## All rules of the strategy map. No UI code lives here, so it runs headless in tests.
##
## Everything is kept in `data`, a tree of plain Dictionaries and Arrays, so a save
## file is just var_to_str(data). Heroes, towns and map objects are Dictionaries and
## are referenced by their "id".

const SAVE_VERSION := 9
const NOWHERE := Vector2i(-1, -1)
## Battles kept per player for the "watch the battle" replay at turn start.
const MAX_REPLAYS := 3

var data: Dictionary = {}
## Forecasts for the map's threat badges, keyed by the preview battle. Not saved.
var _threat_cache: Dictionary = {}


# --- Setup -------------------------------------------------------------------

## setups: one Dictionary per player:
## {"name": String, "faction": String, "hero_class": String (optional), "subfaction": String (optional),
##  "ai": String (optional: "" for a person, or a difficulty id from data/ai.json for a computer player),
##  "seat": int (optional: which of the map's seats, data/maps "seats"; the player's place in the list by default),
##  "team": int (optional: players of one team are allies; everyone alone by default),
##  "income_pct": int (optional handicap: daily income in percent, 100 by default),
##  "army_pct": int (optional handicap: the starting army in percent, 100 by default)}
## A seat nobody takes leaves its strongholds to neutral garrisons (decision 0029).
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
		# Lair guards grow every week on maps that say so (data/neutrals.json "growth").
		"guards_grow": bool(map.get("guards_grow", false)),
		# Bands roam out of the lairs and new guards come each month (decision 0049), on
		# maps that say so; a map that does not say follows "guards_grow" (the skirmish maps).
		"monsters_roam": bool(map.get("monsters_roam", map.get("guards_grow", false))),
		"bands": [],
	}
	var seat_of := {}   # map seat -> player index
	for i in setups.size():
		var s: Dictionary = setups[i]
		seat_of[int(s.get("seat", i))] = i
		gs.data["players"].append({
			"name": s.get("name", "Player %d" % (i + 1)),
			"faction": s["faction"],
			"subfaction": s.get("subfaction", GameData.subfaction_ids(s["faction"])[0]),
			"res": _int_dict(GameData.world["start_resources"]),
			"alive": true,
			"explored": {},
			"news": [],
			# Optional key, absent in older saves: always read it with .get("ai", "").
			"ai": String(s.get("ai", "")),
			"seat": int(s.get("seat", i)),
			"team": int(s.get("team", i)),
			"income_pct": clampi(int(s.get("income_pct", 100)), 25, 400),
		})
	var homes := {}     # player index -> the town its first hero starts in
	for o in map["objects"]:
		var pos := Vector2i(int(o["pos"][0]), int(o["pos"][1]))
		if o["type"] == "town":
			var seat := int(o.get("player", -1))
			var owner: int = seat_of.get(seat, -1)
			if owner < 0:
				gs._add_neutral_town(pos, o)
				continue
			var town := gs._add_town(pos, owner, setups[owner]["faction"])
			if o.has("place"):
				town["place"] = String(o["place"])
				town["name"] = "%s of %s" % [town["name"], o["place"]]
			if not homes.has(owner):
				homes[owner] = town
			else:
				# A second stronghold of a side starts with a week of its first troops on the walls.
				var t1: String = GameData.factions[town["faction"]]["units"][0]
				town["garrison"] = [{"unit": t1, "count": int(GameData.unit(t1)["growth"])}]
		else:
			var obj := {"id": gs._new_id(), "type": o["type"], "pos": pos, "owner": -1, "cleared": false, "visited": []}
			if o.has("guards"):
				obj["guards"] = []
				for g in o["guards"]:
					obj["guards"].append({"unit": g[0], "count": int(g[1])})
			if o.has("loot"):
				obj["loot"] = _int_dict(o["loot"])
			if o.has("boss_pct"):
				obj["boss_pct"] = int(o["boss_pct"])   # how strong this map's boss is (boss_strength_pct)
			# The guards a lair began with come back each month once it is purged (Bands).
			if gs.data["monsters_roam"] and obj.has("guards") and Bands.breeds(obj):
				obj["origin"] = obj["guards"].duplicate(true)
			# A relic waits here: a rarity pool (data/artifacts.json) or one artifact id.
			var odef: Dictionary = GameData.object_def(o["type"])
			var relic: String = o.get("artifact", odef.get("artifact", odef.get("pool", "")))
			if relic != "":
				obj["artifact"] = relic
				if bool(odef.get("boss", false)):
					obj["boss_relic"] = relic   # a new one of this kind waits when the boss rises again
			gs.data["objects"].append(obj)
	for town in gs.data["towns"]:
		gs._weekly_growth(town)
	for owner in homes:
		var town: Dictionary = homes[owner]
		var faction: Dictionary = GameData.factions[town["faction"]]
		var cls: String = setups[owner].get("hero_class", faction["hero_classes"][0])
		var hero := gs._create_hero(owner, cls, town["pos"])
		# The handicap's larger starting army (army_pct) grows both stacks alike.
		var pct := float(clampi(int(setups[owner].get("army_pct", 100)), 25, 400)) / 100.0
		hero["army"] = starting_army(town["faction"], pct)
	gs.begin_turn()
	WarRecord.sample(gs)
	return gs


## A new game's starting army for a faction (decision 0045): a week and a half of its
## first tier's growth and three of its second tier, both scaled alike so that the army is
## worth about "start_army_worth" in data/world.json (Requisition, Balance.value), then by
## `pct` (the handicap). Counted by growth alone, cheap troops made a far poorer start:
## the Orks' was worth 915 against 2,220 for the Space Marines.
static func starting_army(faction_id: String, pct := 1.0) -> Array:
	var units: Array = GameData.factions[faction_id]["units"]
	var t1: String = units[0]
	var t2: String = units[1]
	var n1 := float(int(GameData.unit(t1)["growth"] * 1.5))
	var n2 := 3.0
	var worth := n1 * Balance.unit_value(t1) + n2 * Balance.unit_value(t2)
	var target := float(GameData.world.get("start_army_worth", 0))
	if target > 0.0 and worth > 0.0:
		n1 = maxf(1.0, roundf(n1 * target / worth))
		n2 = maxf(1.0, roundf(n2 * target / worth))
	return [
		{"unit": t1, "count": maxi(1, int(round(n1 * pct)))},
		{"unit": t2, "count": maxi(1, int(round(n2 * pct)))},
	]


func _add_town(pos: Vector2i, owner: int, faction: String) -> Dictionary:
	var town := {
		"id": _new_id(), "pos": pos, "owner": owner, "faction": faction,
		"name": GameData.factions[faction]["town_name"],
		"buildings": ["dwelling_1"], "built_today": false, "hired_today": false,
		"available": {}, "garrison": [],
	}
	data["towns"].append(town)
	return town


## A stronghold whose seat nobody took, or one the map leaves to nobody: a garrison of its
## faction holds it until a hero storms it (decision 0029). The map entry may name the
## "faction" ("random" or absent: one rolled from the game's seed), the "place", the
## "buildings" it starts with and "garrison_weeks", how many weeks of tier 1 and 2
## troops stand on its walls (2 by default).
func _add_neutral_town(pos: Vector2i, o: Dictionary) -> Dictionary:
	var faction := String(o.get("faction", "random"))
	if not GameData.factions.has(faction):
		var ids := GameData.faction_ids()
		faction = String(ids[_rng().randi_range(0, ids.size() - 1)])
	var town := _add_town(pos, -1, faction)
	if o.has("place"):
		town["place"] = String(o["place"])
		town["name"] = "%s of %s" % [town["name"], o["place"]]
	for b in o.get("buildings", []):
		if not town["buildings"].has(b):
			town["buildings"].append(String(b))
	var weeks := float(o.get("garrison_weeks", 2))
	var fd: Dictionary = GameData.factions[faction]
	for i in 2:
		var u: String = fd["units"][i]
		var n := int(round(int(GameData.unit(u)["growth"]) * weeks))
		if n > 0:
			town["garrison"].append({"unit": u, "count": n})
	return town


func _create_hero(owner: int, class_id: String, pos: Vector2i) -> Dictionary:
	var cls: Dictionary = GameData.hero_classes[class_id]
	var name: String = cls["names"][0]
	var pool := _free_hero_names(cls)
	if not pool.is_empty():
		name = pool[_rng().randi_range(0, pool.size() - 1)]
	var hero := {
		"id": _new_id(), "owner": owner, "class_id": class_id, "name": cls["name"] + " " + name,
		"pos": pos, "level": 1, "xp": 0, "move_left": 0, "skills": {cls["starting_skill"]: 1},
		"army": [], "alive": true, "bonus": {"attack": 0, "defense": 0}, "visited": [],
		"pending_levels": 0, "offer": [], "boons": [], "blessings": [],
		"subfaction": data["players"][owner]["subfaction"],
		# Powers: ids known, ids held back in battle, points left, best hall studied in,
		# map powers used today. Artifacts: worn by slot, and carried in the pack.
		"powers": [], "powers_off": [], "pp": 0, "studied": 0, "cast_today": [],
		"artifacts": {}, "pack": [],
	}
	hero["move_left"] = HeroStats.compute(hero)["move"]
	Powers.sync(hero)
	hero["pp"] = Powers.max_points(hero)
	data["heroes"].append(hero)
	return hero


## The names of a hero class that no hero bears. A Chaos Spawn still bears the name it
## had as a hero of that class, so nobody new is given it.
func _free_hero_names(cls: Dictionary) -> Array:
	var used := {}
	for h in data["heroes"]:
		used[h["name"]] = true
		if String(h["class_id"]) == "chaos_spawn":
			used[cls["name"] + " " + String(h["name"]).trim_prefix("Spawn of ")] = true
	return cls["names"].filter(func(n): return not used.has(cls["name"] + " " + n))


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


## Objects that still matter on the map (see is_gone).
func object_at(p: Vector2i) -> Variant:
	for o in data["objects"]:
		if o["pos"] == p and not is_gone(o):
			return o
	return null


## Caches and relics vanish once taken; everything else stays on the map.
static func is_gone(obj: Dictionary) -> bool:
	return obj["cleared"] and GameData.object_def(obj["type"])["kind"] in ["cache", "artifact"]


## True while guards stand on `obj` and a hero who steps there must fight them first: an
## unpurged lair, or a site, cache or relic find whose guards are not beaten yet.
static func is_guarded(obj) -> bool:
	if obj == null:
		return false
	if GameData.object_def(obj["type"])["kind"] == "lair":
		return not obj["cleared"]
	return not obj["cleared"] and not obj.get("guards", []).is_empty()


func heroes_of(player_index: int) -> Array:
	return data["heroes"].filter(func(h): return h["alive"] and h["owner"] == player_index)


func towns_of(player_index: int) -> Array:
	return data["towns"].filter(func(t): return t["owner"] == player_index)


func is_game_over() -> bool:
	return data["winner"] >= 0


# --- Teams -------------------------------------------------------------------
# Players of one team are allies (decision 0029): they share their sight, never fight
# one another, cannot walk into each other's heroes or strongholds, and win together.
# A player alone is a team of one; the neutral side (-1) is nobody's ally.

## The team of a player (its own seat when it has none, as in saves from before teams).
func team_of(player_index: int) -> int:
	if player_index < 0 or player_index >= data["players"].size():
		return -1
	return int(data["players"][player_index].get("team", player_index))


## True when `a` and `b` are the same player or allies. Neutral guards (-1) are nobody's.
func allied(a: int, b: int) -> bool:
	if a < 0 or b < 0:
		return false
	return a == b or team_of(a) == team_of(b)


## True when `owner` is someone `player_index` fights: another team's player or neutral.
func is_foe(player_index: int, owner: int) -> bool:
	return not allied(player_index, owner)


## The living players of `player_index`'s team, itself included.
func team_members(player_index: int) -> Array:
	var out: Array = []
	for i in data["players"].size():
		if data["players"][i]["alive"] and allied(i, player_index):
			out.append(i)
	return out


## True when some players of the game share a team.
func has_teams() -> bool:
	var seen := {}
	for i in data["players"].size():
		var t := team_of(i)
		if seen.has(t):
			return true
		seen[t] = true
	return false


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
		_expire_blessings(h)
		h["move_left"] = HeroStats.compute(h)["move"]
		h["cast_today"] = []
		# Power points: a share comes back each day, all of them in an own stronghold.
		var home = town_at(h["pos"])
		if home != null and home["owner"] == pi:
			h["pp"] = Powers.max_points(h)
			for e in study(h, home):
				_news(pi, e["text"])
		else:
			h["pp"] = mini(Powers.max_points(h), Powers.points(h) + Powers.daily_regen(h))
	for t in towns_of(pi):
		t["built_today"] = false
		t["hired_today"] = false
	update_explored(pi)
	Campaign.sighted(self, pi, false)   # a place first seen in a campaign chapter: a card for the handover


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
		var hs := HeroStats.compute(h)
		inc["req"] += hs["income_req"]
		inc["prom"] += hs["income_prom"]
		inc["relics"] += hs["income_relics"]
	# The handicap chosen at setup (decision 0029): a share more or less of all of it.
	var pct := int(data["players"][player_index].get("income_pct", 100))
	if pct != 100:
		for k in inc:
			inc[k] = int(round(float(inc[k]) * pct / 100.0))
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
				t.erase("blessed_pct")
			for p in data["players"]:
				p["wins_week"] = 0   # the Waaagh! Banner counts the battles of one week
			# Blessings end with their week for every hero, not only at its owner's turn:
			# a hero attacked before its own turn, or a fallen one, keeps none (decision 0034).
			for h in data["heroes"]:
				_expire_blessings(h)
			_guards_grow()
			_bosses_rise()
			Bands.week_begins(self)
		# Every morning the roaming bands march (decision 0049).
		Bands.day_begins(self)
	data["current"] = next
	begin_turn()
	if new_day:
		WarRecord.sample(self)
	return {"new_day": new_day, "new_week": new_week}


## Every week the guards of each unpurged lair and guarded place grow by a share
## (data/neutrals.json "growth", at least one model a stack), on maps that say
## "guards_grow", for a limited number of weeks. Bosses do not grow.
func _guards_grow() -> void:
	if not bool(data.get("guards_grow", false)):
		return
	var g: Dictionary = GameData.neutrals.get("growth", {})
	var pct := int(g.get("pct", 0))
	var weeks := int(g.get("weeks", 0))
	if pct <= 0:
		return
	for o in data["objects"]:
		if not is_guarded(o) or int(o.get("grown", 0)) >= weeks:
			continue
		o["grown"] = int(o.get("grown", 0)) + 1
		for st in o["guards"]:
			if GameData.is_boss(String(st["unit"])):
				continue
			st["count"] = int(st["count"]) + maxi(1, int(round(int(st["count"]) * pct / 100.0)))


## A beaten neutral boss rises again in its lair (data/neutrals.json "rise", decision
## 0023): at the start of the week it was told, with the host that fell beside it a
## share larger, itself stronger, and a new relic. A hero standing in the lair holds it
## back until the hero leaves.
func _bosses_rise() -> void:
	var cfg: Dictionary = GameData.neutrals.get("rise", {})
	for o in data["objects"]:
		if not o.has("rises_week") or week() < int(o["rises_week"]) or hero_at(o["pos"]) != null:
			continue
		var def := GameData.object_def(o["type"])
		var guards: Array = []
		var boss := ""
		for st in o.get("host", []):
			var n := int(st["count"])
			if GameData.is_boss(String(st["unit"])):
				boss = String(st["unit"])
			else:
				n = maxi(n + 1, int(round(n * (100 + int(cfg.get("host_pct", 0))) / 100.0)))
			guards.append({"unit": st["unit"], "count": n})
		o["guards"] = guards
		o["cleared"] = false
		o["risen"] = int(o.get("risen", 0)) + 1
		if o.has("boss_relic"):
			o["artifact"] = o["boss_relic"]
		o.erase("rises_week")
		o.erase("host")
		var who := String(GameData.unit(boss)["name"]) if boss != "" else "Its master"
		for pi in data["players"].size():
			if data["players"][pi]["alive"]:
				_news(pi, "The %s has risen again in the %s, stronger than before. A new relic waits there." % [who, def["name"]])


## How much stronger (or, below 0, weaker) a lair's boss is than its unit, in percent of
## its health and damage: the map's "boss_pct" (a campaign chapter sets its bosses to the
## heroes' levels there) plus a share for every time it has risen again.
static func boss_strength_pct(obj: Dictionary) -> int:
	return int(obj.get("boss_pct", 0)) + int(obj.get("risen", 0)) * int(GameData.neutrals.get("rise", {}).get("boss_pct", 0))


func week() -> int:
	return (data["day"] - 1) / 7 + 1


func _weekly_growth(town: Dictionary) -> void:
	for b in town["buildings"]:
		_grow(town, b)
	if has_vault(town):
		_stock_vault(town)


## Adds a week's growth for one building. The owner's sub-faction may favour some
## troops ("growth" in data/subfactions.json, in percent).
func _grow(town: Dictionary, building_id: String) -> void:
	for u in GameData.dwelling_units(town["faction"], building_id):
		town["available"][u] = town["available"].get(u, 0) + weekly_growth(town, u)


## How many of a unit muster in this stronghold each week, with the owner's sub-faction
## (data/subfactions.json "growth") and the owner's best recruiter (the Recruitment
## skill's "growth_pct") counted in.
func weekly_growth(town: Dictionary, unit_id: String) -> int:
	var sub: Dictionary = {}
	var pct := 0
	if town["owner"] >= 0:
		sub = GameData.subfaction(town["faction"], data["players"][town["owner"]].get("subfaction", ""))
		pct = recruiting_pct(int(town["owner"]))
		pct += banner_pct(town)
	pct += int(town.get("blessed_pct", 0))  # a hero's blessing, for this week
	var growth := float(GameData.unit(unit_id)["growth"])
	growth *= (100 + int(sub.get("growth", {}).get(unit_id, 0)) + pct) / 100.0
	return int(round(growth))


## The Waaagh! Banner's share of next week's muster in this stronghold, in percent: so
## much for every battle its owner has won this week, up to its limit (decision 0034).
func banner_pct(town: Dictionary) -> int:
	if int(town["owner"]) < 0:
		return 0
	for b in town["buildings"]:
		var def := GameData.building(b)
		if def.has("win_growth_pct"):
			var wins := int(data["players"][town["owner"]].get("wins_week", 0))
			return mini(int(def.get("win_growth_max", 0)), wins * int(def["win_growth_pct"]))
	return 0


## The Recruitment skill's bonus to a side's weekly muster, in percent: its best
## recruiter's, not the sum of them.
func recruiting_pct(player_index: int) -> int:
	var best := 0
	for h in heroes_of(player_index):
		best = maxi(best, int(HeroStats.compute(h)["growth_pct"]))
	return best


## Units this town can recruit, lowest tier first.
func recruitable_units(town: Dictionary) -> Array:
	var out: Array = []
	for tier in range(1, 5):
		for b in town["buildings"]:
			if int(GameData.building(b).get("tier", 0)) == tier:
				out.append_array(GameData.dwelling_units(town["faction"], b))
	return out


# --- Fog of war --------------------------------------------------------------

## What a player sees now: around its own heroes and strongholds and its allies'.
func visible_cells(player_index: int) -> Dictionary:
	var out := {}
	for pi in _sight_sharers(player_index):
		for h in heroes_of(pi):
			_reveal(out, h["pos"], HeroStats.compute(h)["sight"])
		for t in towns_of(pi):
			_reveal(out, t["pos"], int(GameData.world["town_sight"]))
	return out


## Marks what a player and its allies see now as explored, on every one of their maps.
func update_explored(player_index: int) -> void:
	var seen := visible_cells(player_index)
	for pi in _sight_sharers(player_index):
		var explored: Dictionary = data["players"][pi]["explored"]
		for c in seen:
			explored[c] = true


## The players whose sight `player_index` shares: itself and its living allies.
func _sight_sharers(player_index: int) -> Array:
	if player_index < 0 or player_index >= data["players"].size():
		return []
	var out: Array = [player_index]
	for i in data["players"].size():
		if i != player_index and data["players"][i]["alive"] and allied(i, player_index):
			out.append(i)
	return out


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
	if blocker != null and allied(blocker["owner"], hero["owner"]):
		return {}
	if _ally_town(hero, target):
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
			if other != null and allied(other["owner"], hero["owner"]):
				continue
			if _ally_town(hero, n):
				continue
			if not dist.has(n) or nd < dist[n]:
				dist[n] = nd
				frontier.append(n)
	dist.erase(start)
	return dist


## True if a march has to end on this cell. A purged lair is only ruins and stops nobody:
## once the guards of a pass are beaten, armies walk straight through it. One that still
## holds a relic (its purger fell in the fight) is the end of a march until a hero takes it.
func _is_stop(p: Vector2i) -> bool:
	if hero_at(p) != null or town_at(p) != null or Bands.at(self, p) != null:
		return true
	var obj = object_at(p)
	return obj != null and not _is_ruin(obj)


## True if an ally's stronghold stands at `p`: allies do not walk into each other's walls.
func _ally_town(hero: Dictionary, p: Vector2i) -> bool:
	var town = town_at(p)
	return town != null and int(town["owner"]) != int(hero["owner"]) and allied(int(town["owner"]), int(hero["owner"]))


func _is_ruin(obj: Dictionary) -> bool:
	return GameData.object_def(obj["type"])["kind"] == "lair" and obj["cleared"] and not obj.has("artifact")


## Walks `hero` along `path` (from find_path) as far as movement allows.
## Returns {"events": Array, "battle": Dictionary or null}. If "battle" is set, the
## caller must resolve it and then call finish_battle(battle, result).
func move_hero(hero: Dictionary, path: Array) -> Dictionary:
	var out := _march(hero, path)
	# In a campaign chapter, a place first seen on the way may have a story (Campaign.sighted).
	if out["battle"] == null:
		out["events"].append_array(Campaign.sighted(self, int(hero["owner"])))
	return out


## The roaming band standing at `p` (decision 0049), or null.
func band_at(p: Vector2i) -> Variant:
	return Bands.at(self, p)


## The next band to fall upon one of `player_index`'s heroes as their turn begins: a battle
## to fight (the struck hero is its attacker) and hand to finish_battle, or {} when none
## waits. Ask again until it returns {}.
func next_ambush(player_index: int) -> Dictionary:
	return Bands.next_ambush(self, player_index)


## The answer to a band's offer (a "choice" event with "band_id" from move_hero): "join",
## "go" or "fight". Returns {"events": Array, "battle": Dictionary or null} like move_hero.
func answer_band(hero: Dictionary, band_id: int, choice: String) -> Dictionary:
	return Bands.answer(self, hero, band_id, choice)


func _march(hero: Dictionary, path: Array) -> Dictionary:
	var events: Array = []
	for next in path:
		var cost := move_cost(next)
		if cost < 0 or hero["move_left"] < cost:
			break
		var other = hero_at(next)
		var town = town_at(next)
		var obj = object_at(next)
		if other != null:
			if allied(other["owner"], hero["owner"]):
				break
			var left: int = hero["move_left"]
			hero["move_left"] = 0
			if town != null and town["owner"] == other["owner"]:
				return {"events": events, "battle": _siege_battle(hero, town)}
			var fb := _field_battle(hero, other)
			fb["attacker_move"] = left   # given back if the defender quits the field (decision 0029)
			return {"events": events, "battle": fb}
		if _ally_town(hero, next):
			break
		if town != null and town["owner"] != hero["owner"]:
			if _army_size(town["garrison"]) > 0:
				hero["move_left"] = 0
				return {"events": events, "battle": _siege_battle(hero, town)}
			_step(hero, next, cost)
			hero["move_left"] = 0
			events.append_array(_capture_town(town, hero["owner"]))
			events.append_array(Epithets.note_capture(hero))
			break
		var band = Bands.at(self, next)
		if band != null:
			# A band far weaker than the army flees or offers to join instead (decision 0049).
			var offer := Bands.offer_event(self, hero, band)
			if not offer.is_empty():
				events.append(offer)
				return {"events": events, "battle": null}
			hero["move_left"] = 0
			return {"events": events, "battle": Bands.battle(self, hero, band)}
		if is_guarded(obj):
			hero["move_left"] = 0
			return {"events": events, "battle": _lair_battle(hero, obj)}
		_step(hero, next, cost)
		if obj != null and not _is_ruin(obj):
			events.append_array(_visit(hero, obj))
			# What a visit gives can widen sight at once (a relic that sees further, a held
			# place that spares its holder a chapter's gloom), so look again.
			update_explored(int(hero["owner"]))
			break
		if town != null:
			events.append_array(study(hero, town))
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
			if obj["owner"] != hero["owner"] and allied(int(obj["owner"]), int(hero["owner"])):
				events.append(_msg(def["name"], "The %s flies the banner of %s, your ally." % [def["name"], player(obj["owner"])["name"]]))
			elif obj["owner"] != hero["owner"]:
				obj["owner"] = hero["owner"]
				var taken := _msg(def["name"], "%s raises your banner over the %s. %s" % [hero["name"], def["name"], def["text"]])
				if not def.get("income", {}).is_empty():
					taken["income"] = _int_dict(def["income"])
				events.append(taken)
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
					var gains: Array = []
					for k in def["bonus"]:
						hero["bonus"][k] = hero["bonus"].get(k, 0) + int(def["bonus"][k])
						gains.append("+%d %s" % [int(def["bonus"][k]), "defence" if k == "defense" else k])
					var deed := "touches the ancient stone" if obj["type"] == "waystone" else "proves their worth here"
					events.append(_msg(def["name"], "%s %s: %s for good." % [hero["name"], deed, " and ".join(gains)]))
		"cache":
			if not obj["cleared"]:
				obj["cleared"] = true
				var loot: Dictionary = _spoils(hero, obj.get("loot", {"req": 1000}))
				_give(hero["owner"], loot)
				var found := _msg(def["name"], "%s finds supplies: %s." % [hero["name"], res_text(loot, String(player(hero["owner"])["faction"]))])
				found["loot"] = loot
				events.append(found)
		"artifact":
			if not obj["cleared"]:
				obj["cleared"] = true
				events.append(_award_artifact(hero, obj, "%s searches the old battlefield and" % hero["name"]))
		"lair":
			# A relic left behind when the hero who purged the lair fell in the fight.
			if obj["cleared"] and obj.has("artifact"):
				events.append(_award_artifact(hero, obj, "%s searches the purged lair and" % hero["name"]))
		"blessing":
			events.append(_bless(hero, obj))
		"watchtower":
			var cells := {}
			_reveal(cells, obj["pos"], int(def.get("reveal", 10)))
			var explored: Dictionary = data["players"][hero["owner"]]["explored"]
			var fresh := 0
			for c in cells:
				if not explored.has(c):
					fresh += 1
				explored[c] = true
			events.append(_msg(def["name"], "%s wakes the relay. Its auspex sweeps the land for %d hexes around%s." % [hero["name"], int(def.get("reveal", 10)), "" if fresh > 0 else ", but shows nothing new"]))
		"font":
			var used: Dictionary = obj.get("used", {})
			var full := Powers.max_points(hero)
			if int(used.get(hero["id"], 0)) == int(data["day"]):
				events.append(_msg(def["name"], "%s has already drawn on the nexus today." % hero["name"]))
			elif full <= 0:
				events.append(_msg(def["name"], "%s has no power to draw on here." % hero["name"]))
			else:
				var before := Powers.points(hero)
				hero["pp"] = full
				used[hero["id"]] = int(data["day"])
				obj["used"] = used
				events.append(_msg(def["name"], "%s draws on the nexus: power points %d of %d." % [hero["name"], full, full] if before < full else "%s's power is already full." % hero["name"]))
		"school", "camp", "trade":
			events.append(place_choice(hero, obj))
	return events


# --- Heroes 4's map places (decision 0034) -------------------------------------

## A shrine's blessing (or, for the factions that smash it, its desecration) on the hero
## until the week ends: effects summed by HeroStats like a skill's, gone at the first turn
## of the next week. Movement counts at once.
func _bless(hero: Dictionary, obj: Dictionary) -> Dictionary:
	var def := GameData.object_def(obj["type"])
	var faction := String(GameData.hero_classes[hero["class_id"]].get("faction", ""))
	var b: Dictionary = def.get("blessing", {})
	var desecrate: Dictionary = def.get("desecration", {})
	if not desecrate.is_empty() and desecrate.get("factions", []).has(faction):
		b = desecrate
	if b.is_empty():
		return _msg(def["name"], "Nothing here answers %s." % hero["name"])
	var until := week() * 7
	if not hero.has("blessings"):
		hero["blessings"] = []
	for old in hero["blessings"]:
		if old["from"] == obj["type"] and int(old["until"]) >= int(data["day"]):
			return _msg(def["name"], "%s already carries the %s this week." % [hero["name"], b["name"]])
	hero["blessings"].append({"from": obj["type"], "name": b["name"], "effects": b["effects"].duplicate(), "until": until})
	var move := int(b["effects"].get("move", 0))
	if move != 0:
		hero["move_left"] = maxi(0, int(hero["move_left"]) + move)
	var words: Array = []
	for k in b["effects"]:
		var desc := String(HeroStats.EFFECT_KEYS.get(k, k))
		words.append(("%d%s" if desc.begins_with("%") else "%+d %s") % [int(b["effects"][k]), desc])
	var deed := "smashes the shrine and howls over its ruin" if b == desecrate else "kneels and prays"
	if obj["type"] == "motor_pool":
		deed = "fires up the old transports"
	var army := "%s's army" % hero["name"]
	return _msg(def["name"], "%s %s. %s until the week ends (day %d): %s." % [army, deed, b["name"], until, ", ".join(words)])


## Drops the blessings whose week is over. Called at the start of each turn.
func _expire_blessings(hero: Dictionary) -> void:
	if hero.get("blessings", []).is_empty():
		return
	hero["blessings"] = hero["blessings"].filter(func(b): return int(b["until"]) >= int(data["day"]))


## What the hero can do at a place that offers a choice (a scholam, a muster camp, a
## trade post), possible now and in this order: [{"id", "label"}]. Empty if nothing.
func place_options(hero: Dictionary, obj: Dictionary) -> Array:
	var def := GameData.object_def(obj["type"])
	var out: Array = []
	match String(def["kind"]):
		"school":
			if not obj["visited"].has(hero["id"]) and _can_buy_level(hero) and can_afford(hero["owner"], def["level_cost"]):
				out.append({"id": "level", "label": "Pay for a level"})
		"camp":
			var stock := camp_stock(obj, hero)
			for uid in stock:
				var n := _camp_affordable(hero, uid, int(stock[uid]))
				if n > 0:
					out.append({"id": "hire:" + String(uid), "label": "Hire %d %s" % [n, GameData.unit(uid)["name"]]})
		"trade":
			for t in def.get("trades", []):
				if can_afford(hero["owner"], t["give"]):
					out.append({"id": "trade:" + String(t["id"]), "label": String(t["label"])})
	return out


## The event that offers a place's choice to the hero, or a message saying why there is
## nothing to do. The screen shows the choice and calls place_action with the pick.
func place_choice(hero: Dictionary, obj: Dictionary) -> Dictionary:
	var def := GameData.object_def(obj["type"])
	var faction := String(player(hero["owner"])["faction"])
	var options := place_options(hero, obj)
	var text := ""
	match String(def["kind"]):
		"school":
			if obj["visited"].has(hero["id"]):
				return _msg(def["name"], "%s has already learned all the Scholam can teach." % hero["name"])
			if not _can_buy_level(hero):
				return _msg(def["name"], "The cogitators have nothing left to teach %s here." % hero["name"])
			text = "The cogitators offer %s one level of learning (to level %d) for %s." % [hero["name"], int(hero["level"]) + 1, res_text(def["level_cost"], faction)]
			if options.is_empty():
				text += " You cannot pay it yet."
		"camp":
			var stock := camp_stock(obj, hero)
			var rows: Array = []
			for uid in stock:
				rows.append("%d %s at %s each" % [int(stock[uid]), GameData.unit(uid)["name"], res_text(GameData.unit(uid)["cost"], faction)])
			if rows.is_empty():
				return _msg(def["name"], "Nobody is left to hire this week. The camp fills again next week.")
			text = "Waiting to be hired this week: %s." % "; ".join(rows)
			if options.is_empty():
				text += " %s cannot pay for any of them, or the army has no room." % hero["name"]
		"trade":
			var rows: Array = []
			for t in def.get("trades", []):
				rows.append("%s: %s for %s" % [t["label"], res_text(t["get"], faction), res_text(t["give"], faction)])
			text = "The factor's prices: %s." % "; ".join(rows)
			if options.is_empty():
				text += " You have nothing to trade."
	if options.is_empty():
		return _msg(def["name"], text)
	return {"type": "choice", "title": def["name"], "text": text, "hero_id": hero["id"], "object_id": obj["id"], "options": options}


## Does one of place_options' choices. Returns the events to show: what happened, and
## the place's choice again while there is more to do (a trade post trades as often as
## the coffers allow). An option that is no longer possible does nothing.
func place_action(hero: Dictionary, obj: Dictionary, option_id: String) -> Array:
	if hero["pos"] != obj["pos"] or not place_options(hero, obj).any(func(o): return o["id"] == option_id):
		return []
	var def := GameData.object_def(obj["type"])
	var faction := String(player(hero["owner"])["faction"])
	var events: Array = []
	if option_id == "level":
		_pay(hero["owner"], def["level_cost"])
		obj["visited"].append(hero["id"])
		var need := HeroStats.xp_for_level(int(hero["level"]) + 1) - int(hero["xp"])
		var pct := int(HeroStats.compute(hero)["xp_pct"])
		# grant_xp adds the hero's bonus to experience; ask for just enough with it.
		var raw := int(ceil(float(need) * 100.0 / float(100 + pct)))
		while int(round(raw * (100 + pct) / 100.0)) < need:
			raw += 1
		events.append(_msg(def["name"], "%s spends long nights with the cogitators and rises to level %d." % [hero["name"], int(hero["level"]) + 1]))
		events.append_array(grant_xp(hero, raw))
		return events
	if option_id.begins_with("hire:"):
		var uid := option_id.substr(5)
		var stock := camp_stock(obj, hero)
		var n := _camp_affordable(hero, uid, int(stock.get(uid, 0)))
		var cost: Dictionary = GameData.unit(uid)["cost"]
		var total := {}
		for k in cost:
			total[k] = int(cost[k]) * n
		_pay(hero["owner"], total)
		add_stack(hero["army"], uid, n)
		stock[uid] = int(stock[uid]) - n
		events.append(_msg(def["name"], "%d %s join %s's army for %s." % [n, GameData.unit(uid)["name"], hero["name"], res_text(total, faction)]))
	elif option_id.begins_with("trade:"):
		for t in def.get("trades", []):
			if "trade:" + String(t["id"]) == option_id:
				_pay(hero["owner"], t["give"])
				_give(hero["owner"], t["get"])
				var m := _msg(def["name"], "The factor takes %s and hands over %s." % [res_text(t["give"], faction), res_text(t["get"], faction)])
				m["loot"] = t["get"].duplicate()
				events.append(m)
	if not place_options(hero, obj).is_empty():
		events.append(place_choice(hero, obj))
	return events


## A hero may buy a level at a scholam unless a campaign chapter caps levels there.
func _can_buy_level(hero: Dictionary) -> bool:
	var cap := int(data.get("level_cap", 0))
	return cap <= 0 or int(hero["level"]) < cap


## Troops waiting at a muster camp for this hero's faction this week: {unit: count}. The
## camp keeps a muster for each faction and fills it at the first visit of each week with
## a week's growth of the faction's units of the first "hire_tiers" tiers.
func camp_stock(obj: Dictionary, hero: Dictionary) -> Dictionary:
	var faction := String(GameData.hero_classes[hero["class_id"]].get("faction", ""))
	if not GameData.factions.has(faction):
		return {}
	if not obj.has("stock"):
		obj["stock"] = {}
	var st: Dictionary = obj["stock"]
	if not st.has(faction) or int(st[faction].get("week", 0)) != week():
		var units := {}
		var f: Dictionary = GameData.factions[faction]
		for t in int(GameData.object_def(obj["type"]).get("hire_tiers", 2)):
			var uid: String = f["units"][t]
			units[uid] = int(GameData.unit(uid)["growth"])
		st[faction] = {"week": week(), "units": units}
	return st[faction]["units"]


## How many of a camp's troops the hero can take: what waits, what the coffers pay for,
## and only if the army has a place for them.
func _camp_affordable(hero: Dictionary, uid: String, waiting: int) -> int:
	if waiting <= 0:
		return 0
	if not hero["army"].any(func(s): return s["unit"] == uid) and hero["army"].size() >= int(GameData.world["max_stacks"]):
		return 0
	var n := waiting
	var res: Dictionary = player(hero["owner"])["res"]
	var cost: Dictionary = GameData.unit(uid)["cost"]
	for k in cost:
		if int(cost[k]) > 0:
			n = mini(n, int(res.get(k, 0)) / int(cost[k]))
	return maxi(n, 0)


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
		if allied(other["owner"], hero["owner"]):
			return {}
		if town != null and town["owner"] == other["owner"]:
			return _siege_battle(hero, town, true)
		return _field_battle(hero, other, true)
	if _ally_town(hero, cell):
		return {}
	if town != null and town["owner"] != hero["owner"]:
		return _siege_battle(hero, town, true) if _army_size(town["garrison"]) > 0 else {}
	var band = Bands.at(self, cell)
	if band != null:
		return {} if Bands.offer_kind(self, hero, band) != "" else Bands.battle(self, hero, band, true)
	if is_guarded(obj):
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
## {"word": threat word, "odds": share won with the hero alive, "losses": share of the
## troops expected to fall, "context": "lair" |
## "field" | "siege"}, or {} when that step starts no battle. Enemy heroes and
## stronghold garrisons are rated only while the hero's owner can see the cell, so the
## rating never gives away a hidden hero. The forecast is cached until the armies or
## hero stats change; each call still builds a preview, so ask once per redraw, not
## once per frame.
func threat_at(hero: Dictionary, cell: Vector2i) -> Dictionary:
	var pv := battle_preview(hero, cell)
	if pv.is_empty():
		return {}
	if (pv["context"] != "lair" or pv.get("band", false)) and not visible_cells(int(hero["owner"])).has(cell):
		return {}
	# Key on what decides the fight, not on where the hero stands or how far it can still go.
	var foe = pv["defender"]["hero"]
	var key := hash([pv["context"], pv["attacker"]["stacks"], HeroStats.compute(hero), pv["defender"]["stacks"],
		HeroStats.compute(foe) if foe != null else null, pv["defender"]["defense_bonus"],
		_power_state(hero), _power_state(foe) if foe != null else null,
		pv["attacker"].get("subfaction", ""), pv["defender"].get("subfaction", "")])
	if not _threat_cache.has(key):
		if _threat_cache.size() > 256:
			_threat_cache.clear()
		var fc := battle_forecast(pv)
		var odds: float = fc["safe"]
		_threat_cache[key] = {"word": threat_word(odds, fc["losses"]), "odds": odds, "losses": fc["losses"], "context": pv["context"]}
	return _threat_cache[key]


const THREAT_WORDS := ["Deadly", "Risky", "Even", "Favourable", "Easy"]


## The threat word for a fight won with the hero alive in `odds` of the simulated battles,
## costing on average `losses` of the troops (a share, 0..1). A strong hero wins almost any
## fight, so the troops it costs count too: never "Easy" when more than a quarter of the army
## is expected to fall, never better than "Even" when more than half is.
static func threat_word(odds: float, losses := 0.0) -> String:
	var rank := 0
	if odds >= 0.95:
		rank = 4
	elif odds >= 0.7:
		rank = 3
	elif odds >= 0.4:
		rank = 2
	elif odds >= 0.1:
		rank = 1
	if losses > 0.5:
		rank = mini(rank, 2)
	elif losses > 0.25:
		rank = mini(rank, 3)
	return THREAT_WORDS[rank]


func _battle_base(context: String, attacker: Dictionary, preview := false) -> Dictionary:
	if not preview:
		data["battles"] += 1
	return {
		"context": context,
		"seed": hash([data["seed"], data["battles"] + (1 if preview else 0)]),
		"attacker_hero_id": attacker["id"],
		"attacker": {"player": attacker["owner"], "hero": attacker.duplicate(true), "stacks": attacker["army"].duplicate(true), "defense_bonus": 0,
			"subfaction": attacker.get("subfaction", "")},
	}


func _field_battle(attacker: Dictionary, defender: Dictionary, preview := false) -> Dictionary:
	var b := _battle_base("field", attacker, preview)
	b["defender_hero_id"] = defender["id"]
	b["target_pos"] = defender["pos"]
	b["title"] = "%s against %s" % [attacker["name"], defender["name"]]
	b["defender"] = {"player": defender["owner"], "hero": defender.duplicate(true), "stacks": defender["army"].duplicate(true), "defense_bonus": 0,
		"subfaction": defender.get("subfaction", "")}
	if not preview:
		_offer_retreat(b["attacker"], attacker)
		_offer_retreat(b["defender"], defender)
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
	b["defender"] = {"player": town["owner"], "hero": defender.duplicate(true) if defender != null else null, "stacks": stacks, "defense_bonus": walls,
		"subfaction": player(town["owner"]).get("subfaction", "") if town["owner"] >= 0 else ""}
	if town["owner"] < 0:
		b["defender"]["name"] = "Garrison of %s" % town["place"] if town.has("place") else "The garrison"
	# Those who hold the walls stand or fall with them: only the attacker may retreat.
	if not preview:
		_offer_retreat(b["attacker"], attacker)
	return b


func _lair_battle(attacker: Dictionary, obj: Dictionary, preview := false) -> Dictionary:
	var b := _battle_base("lair", attacker, preview)
	b["object_id"] = obj["id"]
	b["target_pos"] = obj["pos"]
	b["lair_type"] = obj["type"]
	var def := GameData.object_def(obj["type"])
	b["title"] = ("Assault on the %s" if def["kind"] == "lair" else "The guards of the %s") % def["name"]
	b["defender"] = {"player": -1, "hero": null, "stacks": obj["guards"].duplicate(true), "defense_bonus": 0}
	# A boss set to its chapter, or risen again (_bosses_rise), is stronger or weaker.
	var strength := boss_strength_pct(obj)
	if strength != 0:
		for st in b["defender"]["stacks"]:
			if GameData.is_boss(String(st["unit"])):
				st["hp_pct"] = strength
				st["dmg_pct"] = strength
	var fam := guard_family(obj["guards"])
	if fam != "":
		b["defender"]["name"] = String(GameData.family(fam)["name"])  # shown as the side's name
	if not preview:
		_offer_retreat(b["attacker"], attacker)
	return b


## The neutral family (data/neutrals.json) most of these guards belong to, by health,
## or "" when none of them has one (the campaign's guards).
static func guard_family(stacks: Array) -> String:
	var weight := {}
	for st in stacks:
		var u := GameData.unit(String(st["unit"]))
		var fam := String(u.get("family", ""))
		if fam != "":
			weight[fam] = float(weight.get(fam, 0.0)) + float(u["hp"]) * int(st["count"])
	var best := ""
	for fam in weight:
		if best == "" or float(weight[fam]) > float(weight[best]):
			best = fam
	return best


# --- Retreat (decision 0029) ---------------------------------------------------
# A hero may quit a battle it is losing: it escapes to its nearest stronghold and the
# army it led is lost. A side may retreat when it has a hero and a stronghold to run
# to; the defenders of a stronghold never do. The battle dictionary says so on the side
# ("retreat": the stronghold's name, "retreat_auto": true when a computer commands it),
# and a result in which a side retreated carries "retreat": "attacker" or "defender".

## Where `hero` would run to: {"pos": Vector2i, "town": Dictionary}, or {} when no
## stronghold of its owner has room: the nearest one with no other hero in it. Only
## inside walls is a hero safe; one left outside them could be caught again at once.
func retreat_refuge(hero: Dictionary) -> Dictionary:
	var towns := towns_of(int(hero["owner"]))
	var from: Vector2i = hero["pos"]
	towns.sort_custom(func(a, b): return Hex.distance(from, a["pos"]) < Hex.distance(from, b["pos"]))
	for t in towns:
		var there = hero_at(t["pos"])
		if there == null or int(there["id"]) == int(hero["id"]):
			return {"pos": t["pos"], "town": t}
	return {}


func _offer_retreat(side: Dictionary, hero: Dictionary) -> void:
	var refuge := retreat_refuge(hero)
	if refuge.is_empty():
		return
	side["retreat"] = String(refuge["town"]["name"])
	side["retreat_auto"] = String(player(int(hero["owner"])).get("ai", "")) != ""


## True when `side_key` ("attacker" or "defender") may retreat from `battle`.
static func can_retreat(battle: Dictionary, side_key: String) -> bool:
	var side: Dictionary = battle.get(side_key, {})
	return side.get("hero") != null and String(side.get("retreat", "")) != ""


## The result of a battle that `side_key` quits before a blow is struck: its hero escapes
## with its power points, its troops are lost, and the other side holds the field
## untouched. Nobody earns experience: nothing was slain.
static func retreat_result(battle: Dictionary, side_key: String) -> Dictionary:
	var res := {"winner": "defender" if side_key == "attacker" else "attacker", "rounds": 0, "retreat": side_key,
		"log": ["%s retreats before battle is joined." % String(battle[side_key]["hero"]["name"])]}
	for k in ["attacker", "defender"]:
		var b: Dictionary = battle[k]
		var stacks: Array = []
		for st in b["stacks"]:
			stacks.append({"unit": st["unit"], "count": 0 if k == side_key else int(st["count"])})
		var hero = b.get("hero")
		res[k] = {"stacks": stacks, "hero_alive": hero != null, "kills_xp": 0,
			"hero_pp": Powers.points(hero) if hero != null else 0}
	return res


## Puts a hero who retreated in its refuge, with no march left today.
func _retreat_hero(hero: Dictionary) -> Array:
	var refuge := retreat_refuge(hero)
	if refuge.is_empty():
		return []
	hero["pos"] = refuge["pos"]
	hero["move_left"] = 0
	update_explored(int(hero["owner"]))
	var text := "%s escapes to the %s. The army that followed them is lost." % [hero["name"], String(refuge["town"]["name"])]
	return [_msg("Retreat", text)]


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
	var obj = null
	if context == "lair":
		obj = Bands.by_id(self, int(battle["object_id"])) if battle.get("band", false) else object_by_id(battle["object_id"])
	var defender = null
	if battle.get("defender_hero_id", -1) >= 0:
		defender = hero_by_id(battle["defender_hero_id"])
	WarRecord.note_battle(self, battle, result)
	var named := Epithets.note_battle(self, battle, result)   # words only (decision 0035)

	# Power points spent in the fight stay spent.
	attacker["pp"] = clampi(int(a_res.get("hero_pp", Powers.points(attacker))), 0, Powers.max_points(attacker))
	if defender != null:
		defender["pp"] = clampi(int(d_res.get("hero_pp", Powers.points(defender))), 0, Powers.max_points(defender))

	# A victorious hero with a Narthecium or the like gets part of the losses back.
	var a_stacks: Array = a_res["stacks"]
	var d_stacks: Array = d_res["stacks"]
	var returned := 0
	if att_won and a_res["hero_alive"]:
		var back := _return_losses(battle["attacker"]["stacks"], a_stacks, raise_pct(attacker))
		a_stacks = back["stacks"]
		returned = back["returned"]
	elif not att_won and defender != null and d_res["hero_alive"]:
		var back := _return_losses(battle["defender"]["stacks"], d_stacks, raise_pct(defender))
		d_stacks = back["stacks"]
		if back["returned"] > 0:
			_news(defender["owner"], "%d of %s's fallen return to the ranks after the battle." % [back["returned"], defender["name"]])

	# A preparation lasts for one battle, won or lost (Rites of Restoration and the like).
	attacker.erase("prepared")
	if defender != null:
		defender.erase("prepared")

	attacker["army"] = _survivors(a_stacks)
	match context:
		"field":
			defender["army"] = _survivors(d_stacks)
		"siege":
			var split: int = battle["defender_hero_stacks"]
			var all_stacks: Array = d_stacks
			if defender != null:
				defender["army"] = _survivors(all_stacks.slice(0, split))
			town["garrison"] = _survivors(all_stacks.slice(split))
		"lair":
			obj["guards"] = _survivors(d_stacks)

	var title := "Victory!" if att_won else "Defeat"
	events.append({"type": "battle_report", "title": title, "battle": battle, "result": result, "epithets": named})
	if returned > 0:
		events.append(_msg("The wounded return", "%d of the fallen are brought back to the ranks after the battle." % returned))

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
			# The fallen hero's troops join the garrison they fought beside. Those it has no
			# place for wait with the hero and march again when the hero is revived.
			var waiting: Array = []
			for s in def_left:
				if not add_stack(town["garrison"], s["unit"], s["count"]):
					waiting.append({"unit": s["unit"], "count": int(s["count"])})
			if not waiting.is_empty():
				defender["waiting"] = waiting
				_news(defender["owner"], "The %s has no place for %d of %s's troops. They wait for their commander and march again when %s is revived." % [
					town["name"], _army_size(waiting), defender["name"], defender["name"]])
		events.append(_msg("Hero slain", "%s has fallen. They can be revived for free in a stronghold." % defender["name"]))
	# The victor's hero takes the fallen hero's finest relic as a trophy.
	if defender != null and att_won and a_res["hero_alive"] and not d_res["hero_alive"]:
		var trophy := _take_trophy(attacker, defender)
		if trophy != "":
			events.append({"type": "message", "title": "Trophy", "artifact": trophy, "hero_id": attacker["id"],
				"text": "%s takes the %s from the fallen %s." % [attacker["name"], GameData.artifact(trophy)["name"], defender["name"]]})
			_news(defender["owner"], "%s lost the %s to %s." % [defender["name"], GameData.artifact(trophy)["name"], attacker["name"]])
	elif defender != null and not att_won and d_res["hero_alive"] and not a_res["hero_alive"]:
		var trophy := _take_trophy(defender, attacker)
		if trophy != "":
			events.append(_msg("Relic lost", "%s takes the %s from the fallen %s." % [defender["name"], GameData.artifact(trophy)["name"], attacker["name"]]))
			_news(defender["owner"], "%s took the %s from the fallen %s." % [defender["name"], GameData.artifact(trophy)["name"], attacker["name"]])

	if att_won:
		if attacker["alive"]:
			events.append_array(grant_xp(attacker, a_res["kills_xp"]))
			events.append_array(_blood_offering(attacker, int(a_res["kills_xp"])))
		match context:
			"siege":
				events.append_array(_capture_town(town, attacker["owner"]))
				if attacker["alive"]:
					attacker["pos"] = town["pos"]
				else:
					town["garrison"] = att_left
			"lair":
				if battle.get("band", false):
					events.append_array(Bands.beaten(self, attacker, obj, battle))
				elif GameData.object_def(obj["type"])["kind"] == "lair":
					events.append_array(_purge_lair(attacker, obj, battle["defender"]["stacks"]))
				else:
					# The guards of a site, cache or relic find are beaten: the place is open,
					# and a victor who stands takes it at once.
					var odef := GameData.object_def(obj["type"])
					obj["guards"] = []
					events.append(_msg(odef["name"], "The guards of the %s are destroyed." % odef["name"]))
					if attacker["alive"]:
						attacker["pos"] = obj["pos"]
						events.append_array(_visit(attacker, obj))
		update_explored(attacker["owner"])
	elif defender != null and defender["alive"]:
		for e in grant_xp(defender, d_res["kills_xp"]) + _blood_offering(defender, int(d_res["kills_xp"])):
			# Gifts of the Dark Gods and the like concern the defending player, not the attacker.
			if e["type"] == "message":
				_news(defender["owner"], e["text"])
			else:
				events.append(e)
	events.append_array(_buildings_after_battle(battle, result, a_stacks, d_stacks))
	# A hero who retreated runs for its stronghold; its army was lost on the field.
	match String(result.get("retreat", "")):
		"attacker":
			if attacker["alive"]:
				events.append_array(_retreat_hero(attacker))
		"defender":
			if defender != null and defender["alive"]:
				for e in _retreat_hero(defender):
					_news(defender["owner"], e["text"])
				events.append(_msg("The enemy flees", "%s retreats from the field and escapes. The army they led is lost." % defender["name"]))
			# The way is open: the attacker marches on with what it had left today.
			if attacker["alive"]:
				attacker["move_left"] = maxi(int(attacker["move_left"]), int(battle.get("attacker_move", 0)))
	events.append_array(Campaign.battle_finished(self, battle, result))
	_report_to_defender(battle, result, defender, town)
	_check_elimination(events)
	return events


## A lair whose guards are beaten: purged, its spoils paid, its relic taken by the
## victor (or left for the next hero to enter when the victor fell). A boss lair is told
## when its boss will rise again; `host` is the guards as the battle began.
func _purge_lair(attacker: Dictionary, obj: Dictionary, host: Array = []) -> Array:
	var events: Array = []
	obj["cleared"] = true
	if attacker["alive"]:
		attacker["pos"] = obj["pos"]
	var loot: Dictionary = _spoils(attacker, obj.get("loot", {}))
	_give(attacker["owner"], loot)
	var purged := _msg(GameData.object_def(obj["type"])["name"], "The lair is purged. Spoils: %s." % res_text(loot, String(player(attacker["owner"])["faction"])))
	if loot.values().any(func(n): return int(n) != 0):
		purged["loot"] = loot
	events.append(purged)
	if obj.has("artifact"):
		if attacker["alive"]:
			events.append(_award_artifact(attacker, obj, "Among the dead, %s" % attacker["name"]))
		else:
			events.append(_msg(GameData.object_def(obj["type"])["name"], "A relic still lies inside. The next hero to enter may take it."))
	var weeks := int(GameData.neutrals.get("rise", {}).get("weeks", 0))
	if bool(GameData.object_def(obj["type"]).get("boss", false)) and weeks > 0:
		obj["rises_week"] = week() + weeks
		obj["host"] = host.map(func(s): return {"unit": s["unit"], "count": int(s["count"])})
		var fam := GameData.family(guard_family(host))
		# A boss slain in an earlier, failed assault rises with its host all the same.
		if not obj["host"].any(func(s): return GameData.is_boss(String(s["unit"]))) and String(fam.get("boss", "")) != "":
			obj["host"].push_front({"unit": fam["boss"], "count": 1})
		events.append(_msg(GameData.object_def(obj["type"])["name"], ("%s It will rise again in week %d, stronger, with a new relic." % [String(fam.get("rise_text", "")), int(obj["rises_week"])]).strip_edges()))
	return events


## Tells the defending player, at the start of their next turn, what happened while
## they were away. Only the attacker sees the battle itself in hotseat play.
func _report_to_defender(battle: Dictionary, result: Dictionary, defender, town) -> void:
	var who: int = battle["defender"]["player"]
	if who < 0 or bool(battle.get("defender_watched", false)):
		return   # nobody to tell, or the defender commanded the battle and saw it all
	var att_name: String = battle["attacker"]["hero"]["name"]
	var att_player: String = player(battle["attacker"]["player"])["name"]
	var att_won: bool = result["winner"] == "attacker"
	var retreat := String(result.get("retreat", ""))
	var text := ""
	if battle["context"] == "siege":
		text = "%s of %s stormed the %s" % [att_name, att_player, town["name"]]
		text += " and took it." if att_won else (", and fell back before the walls." if retreat == "attacker" else ", and the garrison held.")
	else:
		text = "%s of %s attacked %s" % [att_name, att_player, defender["name"]]
		if retreat == "defender":
			text += ", who retreated and lost their army."
		elif retreat == "attacker":
			text += ", and retreated."
		else:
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
	# Which stronghold, and whose banners come down and go up (shown by the fall scene,
	# decision 0037; the old owner is -1 for a neutral stronghold).
	events[0]["town_id"] = town["id"]
	events[0]["from"] = old
	events[0]["to"] = new_owner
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
	# The game is won when everyone left standing is on one team.
	var alive: Array = []
	var teams := {}
	for i in data["players"].size():
		if data["players"][i]["alive"]:
			alive.append(i)
			teams[team_of(i)] = true
	if teams.size() == 1 and data["winner"] < 0:
		# An ally who fell on the way shares the victory.
		var winners: Array = []
		for i in data["players"].size():
			if allied(i, alive[0]):
				winners.append(i)
		data["winner"] = alive[0]
		data["winners"] = winners
		WarRecord.sample(self)
		events.append({"type": "game_over", "winner": alive[0], "winners": winners})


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
	var pool_before := Powers.max_points(hero)
	hero["xp"] += int(round(xp * (100 + int(HeroStats.compute(hero)["xp_pct"])) / 100.0))
	var after := HeroStats.level_for_xp(hero["xp"])
	# The cap is on what the hero ends with. Whatever was added to the award on its way
	# here (a bonus to experience, say), the hero stops one point short of the next level.
	if cap > 0 and after > cap:
		hero["xp"] = HeroStats.xp_for_level(cap + 1) - 1
		after = cap
	var events: Array = []
	if after > before:
		hero["level"] = after
		_grow_pool(hero, pool_before)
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
		# A Spawn has no mind for powers or wargear; what it wore stays in its pack.
		hero["powers"] = []
		hero["powers_off"] = []
		hero["pp"] = 0
		if not hero.has("pack"):
			hero["pack"] = []
		for slot in hero.get("artifacts", {}):
			hero["pack"].append(hero["artifacts"][slot])
		hero["artifacts"] = {}
		return _msg("Spawndom!", "The gifts of the Dark Gods overwhelm %s. Mind and body dissolve into a raging Chaos Spawn: monstrously strong, but it will never learn another skill." % old_name)
	var ids: Array = GameData.chaos_boons["boons"].keys()
	var boon: String = ids[rng.randi_range(0, ids.size() - 1)]
	hero["boons"].append(boon)
	return _msg("Gift of the Dark Gods", "%s is granted %s." % [hero["name"], GameData.chaos_boons["boons"][boon]["name"]])


## Two skills to choose from: one the hero knows, to raise, and one new. The new one is
## a favoured skill of the class (its six and its faction's special), or now and then
## (data/skills.json "offer_other_pct") a shared skill from outside them, so that two
## heroes of one class grow apart (decision 0034).
func _make_offer(hero: Dictionary) -> void:
	var favoured := GameData.favoured_skills(hero["class_id"])
	if favoured.is_empty():
		hero["offer"] = []
		return
	var top: int = GameData.skill_ranks.size()
	var upgrades: Array = hero["skills"].keys().filter(func(s): return int(hero["skills"][s]) < top)
	var fresh: Array = favoured.filter(func(s): return not hero["skills"].has(s))
	var others: Array = GameData.other_skills(hero["class_id"]).filter(func(s): return not hero["skills"].has(s))
	var rng := _rng()
	var offer: Array = []
	if not upgrades.is_empty():
		offer.append(upgrades[rng.randi_range(0, upgrades.size() - 1)])
	var pool := fresh
	if not others.is_empty() and (fresh.is_empty() or rng.randf() * 100.0 < GameData.skill_offer_other_pct):
		pool = others
	if not pool.is_empty():
		offer.append(pool[rng.randi_range(0, pool.size() - 1)])
	while offer.size() < 2:
		var left: Array = upgrades.filter(func(s): return not offer.has(s))
		if left.is_empty():
			left = (fresh + others).filter(func(s): return not offer.has(s))
		if left.is_empty():
			break
		offer.append(left[rng.randi_range(0, left.size() - 1)])
	hero["offer"] = offer


## Spends one pending level on offer[index]. Returns true if another choice is waiting.
func choose_skill(hero: Dictionary, index: int) -> bool:
	if hero["offer"].is_empty() or hero["pending_levels"] <= 0:
		return false
	var skill: String = hero["offer"][clampi(index, 0, hero["offer"].size() - 1)]
	var pool_before := Powers.max_points(hero)
	hero["skills"][skill] = hero["skills"].get(skill, 0) + 1
	# A higher rank may open powers the hero has already studied, and a bigger pool.
	Powers.sync(hero)
	_grow_pool(hero, pool_before)
	if hero["alive"]:
		update_explored(int(hero["owner"]))   # Scouting sees further at once
	hero["pending_levels"] -= 1
	hero["offer"] = []
	if hero["pending_levels"] > 0:
		_make_offer(hero)
		if hero["offer"].is_empty():
			hero["pending_levels"] = 0
	return not hero["offer"].is_empty()


# --- Powers ------------------------------------------------------------------

## Highest power level this stronghold teaches `hero` (0 = none). Only the owner's
## heroes of the stronghold's own faction can study there.
func hall_level(town: Dictionary, hero: Dictionary) -> int:
	if town["owner"] != hero["owner"] or GameData.hero_classes[hero["class_id"]].get("faction", "") != town["faction"]:
		return 0
	var top := 0
	for b in town["buildings"]:
		top = maxi(top, int(GameData.building(b).get("teaches", 0)))
	return top


## The hero studies in the stronghold it stands in. Returns message events that name
## the powers it learned (none if there was nothing new).
func study(hero: Dictionary, town: Dictionary) -> Array:
	var level := hall_level(town, hero)
	var out: Array = []
	if Powers.school_due(hero, level):
		# A Librarian or Sorcerer at his first Great Shrine takes a psychic school for good
		# (decision 0057): the computer takes its class's pick, a person is asked.
		if String(player(int(hero["owner"])).get("ai", "")) != "":
			Powers.set_school(hero, Powers.default_school(hero))
		else:
			out.append(school_event(hero))
	var learned := Powers.sync(hero, level)
	if learned.is_empty():
		return out
	var hall := ""
	for b in town["buildings"]:
		if level > 0 and int(GameData.building(b).get("teaches", 0)) == level:
			hall = GameData.building_name(b, town["faction"])
	var names: Array = learned.map(func(id): return GameData.powers[id]["name"])
	var where := " studies in the %s and" % hall if hall != "" else ""
	out.push_front({"type": "message", "title": "New powers", "hero_id": hero["id"], "powers": learned,
		"text": "%s%s masters %s." % [hero["name"], where, _and_list(names)]})
	return out


## The event that asks a person to pick the hero's psychic school (decision 0057).
func school_event(hero: Dictionary) -> Dictionary:
	return {"type": "school", "hero_id": hero["id"], "title": "A psychic school",
		"text": "%s may now take one of the five psychic schools, for good. Open the spellbook to choose." % hero["name"]}


## True while the hero may still pick its psychic school: it has studied at a Great Shrine
## and not chosen yet (the spellbook then offers the choice).
func school_waiting(hero: Dictionary) -> bool:
	return Powers.school_due(hero, int(hero.get("studied", 0)))


## The hero takes `school_id` for good and learns at once what of it its rank and its
## studies allow. Returns {"error": "" or why not, "events": the "New powers" message}.
func choose_school(hero: Dictionary, school_id: String) -> Dictionary:
	if Powers.takes_school(hero) and Powers.school_of(hero) == "" and not school_waiting(hero):
		return {"error": "The hero must first study at a Great Shrine.", "events": []}
	var err := Powers.set_school(hero, school_id)
	if err != "":
		return {"error": err, "events": []}
	var learned := Powers.sync(hero, int(hero.get("studied", 0)))
	var school: Dictionary = GameData.disciplines[school_id]
	var names: Array = learned.map(func(id): return GameData.powers[id]["name"])
	var text := "%s takes the school of %s." % [hero["name"], school["name"]]
	if not names.is_empty():
		text = "%s takes the school of %s and masters %s." % [hero["name"], school["name"], _and_list(names)]
	return {"error": "", "events": [{"type": "message", "title": "The school of %s" % school["name"],
		"hero_id": hero["id"], "powers": learned, "school": school_id, "text": text}]}


## Lets the hero use a known battle power or holds it back (the quick battle then never
## casts it). Returns "" on success or a reason.
func set_power_enabled(hero: Dictionary, power_id: String, on: bool) -> String:
	if not Powers.knows(hero, power_id):
		return "The hero does not know this power."
	if not hero.has("powers_off"):
		hero["powers_off"] = []
	hero["powers_off"].erase(power_id)
	if not on:
		hero["powers_off"].append(power_id)
	return ""


## "" if the hero can cast this map power now, otherwise the reason.
func can_cast_map_power(hero: Dictionary, power_id: String) -> String:
	if not hero["alive"]:
		return "The hero has fallen."
	if not Powers.map_powers(hero).has(power_id):
		return "The hero cannot use this power on the map."
	if hero.get("cast_today", []).has(power_id):
		return "Already used today."
	if Powers.points(hero) < Powers.cost(power_id):
		return "Not enough %s." % Powers.points_name(hero)
	var fx := Powers.map_fx(power_id)
	match String(fx["type"]):
		"bless":
			var town = blessable_town(hero)
			if town == null:
				return "Stand in one of your own strongholds to bless it."
			if int(town.get("blessed_pct", 0)) >= int(fx.get("growth_pct", 0)):
				return "This stronghold is already blessed this week."
		"prepare":
			if not hero.get("prepared", {}).is_empty():
				return "The hero is already prepared for the next battle."
	return ""


## The stronghold a hero standing in it can bless: its owner's, else null.
func blessable_town(hero: Dictionary) -> Variant:
	var town = town_at(hero["pos"])
	if town == null or int(town["owner"]) != int(hero["owner"]):
		return null
	return town


## Hexes a teleport power can take the hero to now: explored open ground within range,
## with nothing standing on it. Empty for other powers.
func map_power_cells(hero: Dictionary, power_id: String) -> Array:
	var fx := Powers.map_fx(power_id)
	var out: Array = []
	if fx["type"] != "teleport":
		return out
	var explored: Dictionary = data["players"][hero["owner"]]["explored"]
	var reach := int(fx["range"])
	var center: Vector2i = hero["pos"]
	for y in range(center.y - reach, center.y + reach + 1):
		for x in range(center.x - reach - 1, center.x + reach + 2):
			var c := Vector2i(x, y)
			if c == center or not in_bounds(c) or Hex.distance(center, c) > reach:
				continue
			if move_cost(c) < 0 or not explored.has(c) or _is_stop(c):
				continue
			out.append(c)
	return out


## Casts a map power (each once a day). `target` is the hex for a teleport. Returns ""
## on success or a reason.
func cast_map_power(hero: Dictionary, power_id: String, target := NOWHERE) -> String:
	var err := can_cast_map_power(hero, power_id)
	if err != "":
		return err
	var fx := Powers.map_fx(power_id)
	match fx["type"]:
		"march":
			hero["move_left"] += int(fx["move"])
		"prepare":
			# Kept until the hero's next battle (see finish_battle).
			hero["prepared"] = {"power": power_id, "restore_pct": int(fx.get("restore_pct", 0))}
		"bless":
			var town: Dictionary = blessable_town(hero)
			town["blessed_pct"] = maxi(int(town.get("blessed_pct", 0)), int(fx.get("growth_pct", 0)))
		"teleport":
			if not map_power_cells(hero, power_id).has(target):
				return "The power cannot reach that hex."
			hero["pos"] = target
			update_explored(hero["owner"])
		"scry":
			# Scrier's Gaze (decision 0057): the land around the hero is revealed.
			var cells := {}
			_reveal(cells, hero["pos"], int(fx.get("radius", 12)))
			var explored: Dictionary = data["players"][hero["owner"]]["explored"]
			for c in cells:
				explored[c] = true
		_:
			return "This power is for battles."
	hero["pp"] = Powers.points(hero) - Powers.cost(power_id)
	if not hero.has("cast_today"):
		hero["cast_today"] = []
	hero["cast_today"].append(power_id)
	return ""


## After the pool grew (level, rank), the new points arrive full.
func _grow_pool(hero: Dictionary, pool_before: int) -> void:
	var top := Powers.max_points(hero)
	hero["pp"] = clampi(int(hero.get("pp", top)) + maxi(0, top - pool_before), 0, top)


func _power_state(hero: Dictionary) -> Array:
	return [Powers.points(hero), hero.get("powers", []), hero.get("powers_off", [])]


# --- Artifacts ---------------------------------------------------------------

## "" if the hero can wear the artifact, otherwise the reason.
static func artifact_problem(hero: Dictionary, artifact_id: String) -> String:
	var a: Dictionary = GameData.artifact(artifact_id)
	var cls: Dictionary = GameData.hero_classes[hero["class_id"]]
	if cls["skills"].is_empty():
		return "A %s cannot use wargear." % cls["name"]
	var who: Array = a["who"]
	if not who.has("any") and not who.has(cls.get("faction", "")):
		var names: Array = who.map(func(f): return GameData.factions[f]["name"])
		return "Only %s can use the %s." % [" and ".join(names), a["name"]]
	if a.get("psyker", false) and not Powers.discipline(hero).get("psychic", false):
		return "Only a psyker can use the %s." % a["name"]
	return ""


## Hero slots an artifact fits ("wargear" fits either wargear slot).
static func artifact_slots(artifact_id: String) -> Array:
	var slot: String = GameData.artifact(artifact_id)["slot"]
	return ["wargear_1", "wargear_2"] if slot == "wargear" else [slot]


## Every artifact the hero has, worn or packed.
static func artifacts_of(hero: Dictionary) -> Array:
	var out: Array = hero.get("artifacts", {}).values()
	out.append_array(hero.get("pack", []))
	return out


## Hands the hero an artifact: worn at once if it can use it and has a free slot,
## otherwise into the pack. Returns true if it is now worn.
func give_artifact(hero: Dictionary, artifact_id: String) -> bool:
	if not hero.has("pack"):
		hero["pack"] = []
	if not hero.has("artifacts"):
		hero["artifacts"] = {}
	hero["pack"].append(artifact_id)
	if artifact_problem(hero, artifact_id) != "" or hero["artifacts"].values().has(artifact_id):
		return false
	for slot in artifact_slots(artifact_id):
		if not hero["artifacts"].has(slot):
			return equip_artifact(hero, artifact_id, slot) == ""
	return false


## Puts on an artifact from the pack. `slot` chooses between the two wargear slots;
## "" takes a free slot, or swaps with what is worn. Returns "" on success or a reason.
func equip_artifact(hero: Dictionary, artifact_id: String, slot := "") -> String:
	if not hero.get("pack", []).has(artifact_id):
		return "The hero does not carry that."
	var err := artifact_problem(hero, artifact_id)
	if err != "":
		return err
	if hero["artifacts"].values().has(artifact_id):
		return "The hero already wears one. A second gives nothing."
	var slots := artifact_slots(artifact_id)
	if not slots.has(slot):
		slot = slots[0]
		for sl in slots:
			if not hero["artifacts"].has(sl):
				slot = sl
				break
	hero["pack"].erase(artifact_id)
	if hero["artifacts"].has(slot):
		hero["pack"].append(hero["artifacts"][slot])
	hero["artifacts"][slot] = artifact_id
	hero["pp"] = Powers.points(hero)
	# A relic can widen the hero's sight: show the new ground at once.
	var owner := int(hero.get("owner", -1))
	if owner >= 0 and owner < data["players"].size():
		update_explored(owner)
	return ""


## Takes off what is worn in `slot` and puts it in the pack. Returns "" or a reason.
func unequip_artifact(hero: Dictionary, slot: String) -> String:
	if not hero.get("artifacts", {}).has(slot):
		return "Nothing is worn there."
	hero["pack"].append(hero["artifacts"][slot])
	hero["artifacts"].erase(slot)
	hero["pp"] = Powers.points(hero)
	return ""


func has_vault(town: Dictionary) -> bool:
	for b in town["buildings"]:
		if GameData.building(b).get("market", false):
			return true
	return false


## Relics the stronghold's vault offers this week (artifact ids).
func vault_stock(town: Dictionary) -> Array:
	if not has_vault(town):
		return []
	if not town.has("relic_stock"):
		town["relic_stock"] = []
	return town["relic_stock"]


static func artifact_price(artifact_id: String) -> int:
	return int(GameData.artifact(artifact_id)["value"])


static func artifact_sale_value(artifact_id: String) -> int:
	return int(artifact_price(artifact_id) * int(GameData.artifact_rules["sell_pct"]) / 100)


func _vault_problem(town: Dictionary, hero: Dictionary) -> String:
	if not has_vault(town):
		return "This stronghold has no %s." % GameData.building_name("relic_vault", town["faction"])
	if hero["owner"] != town["owner"] or not hero["alive"] or hero["pos"] != town["pos"]:
		return "A hero must stand in the stronghold."
	return ""


## Buys relic number `index` of the vault's stock for the hero standing in the
## stronghold. Returns "" on success or a reason.
func buy_artifact(town: Dictionary, hero: Dictionary, index: int) -> String:
	var err := _vault_problem(town, hero)
	if err != "":
		return err
	var stock: Array = vault_stock(town)
	if index < 0 or index >= stock.size():
		return "No such relic."
	var id: String = stock[index]
	var cost := {"req": artifact_price(id)}
	if not can_afford(town["owner"], cost):
		return "Not enough %s." % GameData.currency(player(town["owner"])["faction"])
	_pay(town["owner"], cost)
	stock.remove_at(index)
	give_artifact(hero, id)
	return ""


## Sells a relic from the hero's pack to the vault. Returns "" on success or a reason.
func sell_artifact(town: Dictionary, hero: Dictionary, artifact_id: String) -> String:
	var err := _vault_problem(town, hero)
	if err != "":
		return err
	if not hero.get("pack", []).has(artifact_id):
		return "The hero does not carry that in the pack."
	hero["pack"].erase(artifact_id)
	_give(town["owner"], {"req": artifact_sale_value(artifact_id)})
	return ""


func _stock_vault(town: Dictionary) -> void:
	var rng := _rng()
	var stock: Array = []
	for _i in int(GameData.artifact_rules["market_size"]):
		stock.append(_pick_artifact(rng, GameData.artifact_rules["market_weights"], town["faction"], stock))
	town["relic_stock"] = stock


## An artifact id for a pool name (data/artifacts.json "pools") that `faction` can use,
## or `pool` itself when it already is an artifact id. With a `finder`, the hero who
## takes it, the relic is one that this hero can wear.
func _roll_artifact(pool: String, faction: String, avoid: Array = [], finder: Dictionary = {}) -> String:
	if GameData.artifacts.has(pool):
		return pool
	var pools: Dictionary = GameData.artifact_rules["pools"]
	return _pick_artifact(_rng(), pools.get(pool, pools["common"]), faction, avoid, finder)


## A relic of a rarity drawn by `weights`, from those `faction` can use, and not one of
## `avoid` while another is left. With a `finder` it comes from those this hero can wear,
## so that a relic for psykers alone waits for a psyker; a hero who can wear nothing (a
## Chaos Spawn) finds what its faction can use.
func _pick_artifact(rng: RandomNumberGenerator, weights: Dictionary, faction: String, avoid: Array, finder: Dictionary = {}) -> String:
	var total := 0.0
	for r in weights:
		total += float(weights[r])
	var roll := rng.randf() * total
	var rarity := ""
	for r in weights:
		rarity = r
		roll -= float(weights[r])
		if roll < 0.0:
			break
	var usable: Array = []
	for id in GameData.artifacts:
		var who: Array = GameData.artifacts[id]["who"]
		if who.has("any") or who.has(faction):
			usable.append(id)
	if not finder.is_empty():
		var wearable: Array = usable.filter(func(id): return artifact_problem(finder, id) == "")
		if not wearable.is_empty():
			usable = wearable
	var fits: Array = usable.filter(func(id): return GameData.artifacts[id]["rarity"] == rarity and not avoid.has(id))
	if fits.is_empty():
		fits = usable.filter(func(id): return GameData.artifacts[id]["rarity"] == rarity)
	if fits.is_empty():
		fits = usable
	return fits[rng.randi_range(0, fits.size() - 1)]


## What waits in a place that holds a relic, in words for the map: "a rare relic" for a
## pool (data/artifacts.json "pool_names"), "the Iron Halo" for one named relic, "" when
## the place holds none.
static func relic_words(obj: Dictionary) -> String:
	if not obj.has("artifact"):
		return ""
	var what := String(obj["artifact"])
	if GameData.artifacts.has(what):
		return "the %s" % GameData.artifact(what)["name"]
	var names: Dictionary = GameData.artifact_rules.get("pool_names", {})
	return String(names.get(what, "a relic"))


## The hero takes the relic waiting in `obj`. Returns the message event (with
## "artifact" and "hero_id" so the UI can show the relic).
func _award_artifact(hero: Dictionary, obj: Dictionary, lead: String) -> Dictionary:
	var faction: String = GameData.hero_classes[hero["class_id"]].get("faction", "")
	var id := _roll_artifact(obj["artifact"], faction, artifacts_of(hero), hero)
	obj.erase("artifact")
	var worn := give_artifact(hero, id)
	WarRecord.add(self, int(hero["owner"]), "relics_found")
	var a: Dictionary = GameData.artifact(id)
	var fate := "It is put to use at once." if worn else "It goes into the pack."
	return {"type": "message", "title": "Relic found", "artifact": id, "hero_id": hero["id"],
		"text": "%s finds the %s. %s %s" % [lead, a["name"], a["text"], fate]}


## The most valuable artifact of `fallen` passes to `victor`. Returns its id or "".
func _take_trophy(victor: Dictionary, fallen: Dictionary) -> String:
	var best := ""
	for id in artifacts_of(fallen):
		if best == "" or artifact_price(id) > artifact_price(best):
			best = id
	if best == "":
		return ""
	var worn: Dictionary = fallen.get("artifacts", {})
	var from_slot := ""
	for slot in worn:
		if worn[slot] == best:
			from_slot = slot
	if from_slot != "":
		worn.erase(from_slot)
		# A relic that widened the pool takes its points with it (else a save, which
		# clamps the pool on load, would not read back the game that was saved).
		if fallen.has("pp"):
			fallen["pp"] = Powers.points(fallen)
	else:
		fallen["pack"].erase(best)
	give_artifact(victor, best)
	WarRecord.add(self, int(victor["owner"]), "relics_found")
	return best


## Stacks after a share of each stack's losses returns: {"stacks": Array, "returned": int}.
## Share of a won battle's losses that come back to the hero's ranks: its relics and
## skills ("raise_pct") and a preparation made on the map before the battle.
func raise_pct(hero: Dictionary) -> int:
	return int(HeroStats.compute(hero)["raise_pct"]) + int(hero.get("prepared", {}).get("restore_pct", 0))


func _return_losses(start: Array, end: Array, pct: int) -> Dictionary:
	if pct <= 0:
		return {"stacks": end, "returned": 0}
	var out: Array = []
	var returned := 0
	for i in end.size():
		var lost: int = int(start[i]["count"]) - int(end[i]["count"]) if i < start.size() else 0
		var back := int(floor(maxi(lost, 0) * pct / 100.0))
		returned += back
		out.append({"unit": end[i]["unit"], "count": int(end[i]["count"]) + back})
	return {"stacks": out, "returned": returned}


## Spoils after the finder's "loot_pct" (Deathskulls and the like).
func _spoils(hero: Dictionary, loot: Dictionary) -> Dictionary:
	var pct: int = HeroStats.compute(hero)["loot_pct"]
	if pct == 0:
		return loot
	var out := {}
	for k in loot:
		out[k] = int(round(int(loot[k]) * (100 + pct) / 100.0))
	return out


static func _and_list(names: Array) -> String:
	if names.size() <= 1:
		return "".join(names)
	return ", ".join(names.slice(0, names.size() - 1)) + " and " + names[-1]


# --- Faction buildings (decision 0034) ----------------------------------------

## The first stronghold of this player with a building that has the rule `key` in
## data/world.json, as {"town": town, "def": building}, or {} if it has none.
func _building_rule(player_index: int, key: String) -> Dictionary:
	if player_index < 0:
		return {}
	for t in towns_of(player_index):
		for b in t["buildings"]:
			var def := GameData.building(b)
			if def.has(key):
				return {"town": t, "def": def}
	return {}


## What the faction buildings do once a battle is over, for each side a player leads:
## the Apothecarion saves a share of the fallen Space Marines into its garrison, the
## Ossuary of the Martyrs turns the worth of the fallen into Relics, and every victory
## counts for the Waaagh! Banner. `a_after` and `d_after` are the sides' stacks after
## the battle, index for index with the battle's. The attacker's news is shown at once,
## the defender's waits for their turn.
func _buildings_after_battle(battle: Dictionary, result: Dictionary, a_after: Array, d_after: Array) -> Array:
	var events: Array = []
	for side in ["attacker", "defender"]:
		var pi := int(battle[side].get("player", -1))
		if pi < 0 or pi >= data["players"].size():
			continue
		var p: Dictionary = data["players"][pi]
		if result["winner"] == side:
			p["wins_week"] = int(p.get("wins_week", 0)) + 1
		var before: Array = battle[side]["stacks"]
		var after: Array = a_after if side == "attacker" else d_after
		var lost := {}
		for i in before.size():
			var left := int(after[i]["count"]) if i < after.size() else 0
			var n := int(before[i]["count"]) - left
			if n > 0:
				lost[before[i]["unit"]] = int(lost.get(before[i]["unit"], 0)) + n
		var said: Array = []
		var apo := _building_rule(pi, "recover_pct")
		if not apo.is_empty():
			var town: Dictionary = apo["town"]
			var saved := 0
			var no_room := 0
			for uid in lost:
				if String(GameData.unit(uid).get("faction", "")) != String(town["faction"]):
					continue
				var share := float(lost[uid]) * float(apo["def"]["recover_pct"]) / 100.0
				var n := int(share)
				if _rng().randf() < share - float(n):
					n += 1   # the odd wounded warrior is saved by chance, so small losses count too
				if n <= 0:
					continue
				if add_stack(town["garrison"], uid, n):
					saved += n
				else:
					no_room += n
			if saved > 0:
				said.append(_msg(GameData.building_name("apothecarion", town["faction"]), "The Apothecaries of %s save %d of the fallen. They wait in the stronghold's garrison." % [town["name"], saved]))
			if no_room > 0:
				said.append(_msg(GameData.building_name("apothecarion", town["faction"]), "%d of the fallen could have been saved, but the garrison of %s has no room for them." % [no_room, town["name"]]))
		var oss := _building_rule(pi, "martyr_relic_worth")
		if not oss.is_empty() and not lost.is_empty():
			var worth := 0.0
			for uid in lost:
				worth += float(lost[uid]) * Balance.value(GameData.unit(uid).get("cost", {}))
			p["ossuary"] = int(p.get("ossuary", 0)) + int(worth)
			var need := maxi(1, int(oss["def"]["martyr_relic_worth"]))
			var relics := int(p["ossuary"]) / need
			if relics > 0:
				p["ossuary"] = int(p["ossuary"]) % need
				_give(pi, {"relics": relics})
				var m := _msg(GameData.building_name("martyrs_ossuary", oss["town"]["faction"]), "The bones of the fallen are laid in the Ossuary of the Martyrs as holy relics: +%d Relic%s." % [relics, "" if relics == 1 else "s"])
				m["loot"] = {"relics": relics}
				said.append(m)
		if side == "attacker":
			events.append_array(said)
		else:
			for m in said:
				_news(pi, m["text"])
	return events


## The Altar of Sacrifice: experience a hero of the Dark Gods wins in battle is offered
## there too, and every "blood_xp" of it brings one more Gift of the Dark Gods.
func _blood_offering(hero: Dictionary, xp: int) -> Array:
	if xp <= 0 or not hero["alive"] or not bool(GameData.hero_classes[hero["class_id"]].get("chaos_boons", false)):
		return []
	var altar := _building_rule(int(hero["owner"]), "blood_xp")
	if altar.is_empty():
		return []
	var need := maxi(1, int(altar["def"]["blood_xp"]))
	hero["blood"] = int(hero.get("blood", 0)) + xp
	var events: Array = []
	while int(hero["blood"]) >= need and bool(GameData.hero_classes[hero["class_id"]].get("chaos_boons", false)):
		hero["blood"] = int(hero["blood"]) - need
		var gift := _roll_chaos_gift(hero)
		gift["text"] = "The blood %s spilled is offered on the Altar of Sacrifice. %s" % [hero["name"] if hero["class_id"] != "chaos_spawn" else "the champion", gift["text"]]
		events.append(gift)
	return events


# --- Towns -------------------------------------------------------------------

func can_build(town: Dictionary, building_id: String) -> String:
	var b := GameData.building(building_id)
	if not GameData.building_allowed(building_id, town["faction"]):
		return "Only a %s stronghold can raise it." % GameData.factions[b["faction"]]["name"]
	if town["buildings"].has(building_id):
		return "Already built."
	if b.has("blocks") and town["buildings"].has(b["blocks"]):
		return "Ruled out: this stronghold built the %s instead." % GameData.building_name(b["blocks"], town["faction"])
	if town["built_today"]:
		return "Only one building per day."
	var reqs := GameData.building_requires(building_id)
	if not reqs.is_empty():
		var met := false
		var names: Array = []
		for r in reqs:
			met = met or town["buildings"].has(r)
			names.append(GameData.building_name(r, town["faction"]))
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
	var b := GameData.building(building_id)
	if b.get("market", false):
		_stock_vault(town)
	if b.has("teaches"):
		var visitor = hero_at(town["pos"])
		if visitor != null:
			study(visitor, town)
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
	WarRecord.add(self, int(town["owner"]), "recruited", count)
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
	study(hero, town)
	hero["pp"] = Powers.max_points(hero)
	update_explored(int(town["owner"]))   # a hero sees further than the walls do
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
	if hero.has("waiting"):
		hero["army"] = hero["waiting"]   # the troops who waited since the hero fell in a held siege
		hero.erase("waiting")
	hero["move_left"] = 0
	study(hero, town)
	hero["pp"] = Powers.max_points(hero)
	update_explored(int(town["owner"]))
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


## Resources in words ("1000 Requisition, 1 Relic"); `faction` names its Requisition
## (an Ork side counts Teef).
static func res_text(res: Dictionary, faction := "") -> String:
	var parts: Array = []
	for k in ["req", "prom", "relics"]:
		var n := int(res.get(k, 0))
		if n != 0:
			var word: String = GameData.currency(faction) if k == "req" else ("Promethium" if k == "prom" else ("Relic" if absi(n) == 1 else "Relics"))
			parts.append("%d %s" % [n, word])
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
	if int(d["version"]) < 4:
		# Version 4 added hero powers and artifacts. Heroes start with what their rank
		# gives them and a full pool; relics appear only in new games.
		for h in d["heroes"]:
			for key in ["powers", "powers_off", "cast_today", "pack"]:
				if not h.has(key):
					h[key] = []
			if not h.has("artifacts"):
				h["artifacts"] = {}
			if not h.has("studied"):
				h["studied"] = 0
			Powers.sync(h)
			if not h.has("pp"):
				h["pp"] = Powers.max_points(h)
	if int(d["version"]) < 5:
		# Version 5 added neutral guards that grow every week on some maps; a game begun
		# before keeps its guards as they are.
		if not d.has("guards_grow"):
			d["guards_grow"] = false
	if int(d["version"]) < 7:
		# Version 6 added seats, teams and the income handicap (decision 0029): every
		# player of an older game sits alone in its own seat at full income. Two test
		# branches both called their saves version 6, so version 7 runs both steps;
		# each is safe on a save that already has what it adds.
		for i in d["players"].size():
			var p: Dictionary = d["players"][i]
			for key in ["seat", "team"]:
				if not p.has(key):
					p[key] = i
			if not p.has("income_pct"):
				p["income_pct"] = 100
		# Version 6 also added the war record; a game begun before counts from here on.
		WarRecord.ensure(d)
	if int(d["version"]) < 8:
		# Version 8 added blessings from map places, the Altar's blood and the faction
		# buildings' counts (decision 0034); all start empty.
		for h in d["heroes"]:
			if not h.has("blessings"):
				h["blessings"] = []
	if int(d["version"]) < 9:
		# Version 9 added roaming bands and the new guards of each month (decision 0049); a
		# game begun before keeps its monsters in their lairs.
		d["monsters_roam"] = false
		if not d.has("bands"):
			d["bands"] = []
	# Every load: powers follow the data of this build. A power that moved to another
	# discipline (the Hospitaller's own list) or left the game is dropped, and powers a
	# hero is due by rank and study are learned. Safe on any save.
	for h in d.get("heroes", []):
		if h.has("powers") and h.has("class_id"):
			Powers.sync(h)
			if h.has("pp"):
				h["pp"] = clampi(int(h["pp"]), 0, Powers.max_points(h))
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
