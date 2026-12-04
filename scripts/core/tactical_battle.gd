class_name TacticalBattle
extends RefCounted
## Rules for a battle played by hand on a hex battlefield, in the manner of Heroes 4:
## every stack and hero stands on the field and acts in speed order. No UI here. The
## battle screen (scripts/ui/tactical_scene.gd), the battle AI (battle_ai.gd) and the
## tests all drive a battle through the same few calls:
##
##   var tb := TacticalBattle.new(battle)   # deploys both sides and starts round 1
##   tb.active()                            # the unit whose turn it is ({} once over)
##   tb.reach(u), tb.melee_cells(u, foe)    # where it can go and strike from
##   tb.act({"type": "move", "to": cell})   # "" if done, else why not
##   tb.take_events()                       # what happened since the last call
##   tb.result()                            # the docs/battle-interface.md result
##
## Combat math is the quick battle's (AutoResolver): the same combatant dictionaries,
## damage rolls and results, so heroes, skills and powers count the same in both. The
## battlefield adds position: movement, reach, range, return fire, wait and defend.
## Numbers live in data/tactics.json. See docs/decisions/0012.
##
## Actions:
##   {"type": "move", "to": Vector2i}
##   {"type": "attack", "target": uid, "from": Vector2i}   melee from that hex (own hex or one in reach)
##   {"type": "shoot", "target": uid}
##   {"type": "cast", "power": String, "target": uid}
##   {"type": "wait"}      act later this round, after everyone else
##   {"type": "defend"}    hold: extra defence until its next turn

const CFG_PATH := "res://data/tactics.json"

static var _cfg_cache: Dictionary = {}

var battle: Dictionary
var cols := 13
var rows := 9
var units: Array = []                             # every combatant; "uid" is its index here
var sides := {"attacker": [], "defender": []}     # the same dictionaries, per side, in AutoResolver order
var obstacles := {}                               # Vector2i -> kind ("rubble", "wall", ...)
var round_no := 0
var over := false
var winner := ""
var events: Array = []
var log_lines: Array = []

var _rng := RandomNumberGenerator.new()
var _auto := AutoResolver.new()
var _queue: Array = []        # uids still to act this round, in order
var _waiting: Array = []      # uids that chose to wait
var _active := -1
var _taken := 0
var _occ := {}                # Vector2i -> uid of the living unit standing there
var _rules: Dictionary = {}


static func cfg() -> Dictionary:
	if _cfg_cache.is_empty():
		var parsed = JSON.parse_string(FileAccess.get_file_as_string(CFG_PATH))
		if typeof(parsed) == TYPE_DICTIONARY:
			_cfg_cache = parsed
		else:
			push_error("TacticalBattle: could not read %s" % CFG_PATH)
			_cfg_cache = {"field": {}, "rules": {}, "traits": {}, "units": {}, "obstacles": {}}
	return _cfg_cache


## Traits of a unit type from data/tactics.json, e.g. ["jump"].
static func unit_traits(unit_id: String) -> Array:
	return cfg().get("units", {}).get(unit_id, [])


static func trait_info(trait_id: String) -> Dictionary:
	return cfg().get("traits", {}).get(trait_id, {"name": trait_id, "text": ""})


func _init(b: Dictionary) -> void:
	GameData.ensure_loaded()
	battle = b
	var c := cfg()
	_rules = c.get("rules", {})
	cols = int(c.get("field", {}).get("cols", 13))
	rows = int(c.get("field", {}).get("rows", 9))
	_rng.seed = int(b.get("seed", 1))
	for side_key in ["attacker", "defender"]:
		var list: Array = _auto._build_side(b[side_key], side_key)
		sides[side_key] = list
		for u in list:
			u["uid"] = units.size()
			u["move"] = maxi(1, int(u["speed"]))
			u["traits"] = [] if u["is_hero"] else unit_traits(String(u["unit"]))
			u["acted"] = false
			u["waited"] = false
			u["defending"] = false
			u["retaliated"] = false
			u["cell"] = Vector2i(-1, -1)
			units.append(u)
	_scatter_obstacles()
	_deploy("attacker")
	_deploy("defender")
	var placed: Array = []
	for u in units:
		placed.append({"side": u["side"], "slot": u["index"], "cell": u["cell"]})
	var obs: Array = []
	for cell in obstacles:
		obs.append({"cell": cell, "kind": obstacles[cell]})
	events.append({"t": "deploy", "cols": cols, "rows": rows, "obstacles": obs, "units": placed})
	if not _alive("attacker") or not _alive("defender"):
		_finish("defender" if not _alive("attacker") else "attacker")
		return
	_begin_round()
	_advance()


# --- Reading the battle ----------------------------------------------------------------

func rule(key: String, fallback: float) -> float:
	return float(_rules.get(key, fallback))


func unit(uid: int) -> Dictionary:
	return units[uid] if uid >= 0 and uid < units.size() else {}


## The unit whose turn it is, or {} when the battle is over.
func active() -> Dictionary:
	return units[_active] if _active >= 0 and not over else {}


static func other(side_key: String) -> String:
	return "defender" if side_key == "attacker" else "attacker"


func living(side_key: String) -> Array:
	return sides[side_key].filter(func(u): return u["total_hp"] > 0)


func in_field(c: Vector2i) -> bool:
	return c.x >= 0 and c.y >= 0 and c.x < cols and c.y < rows


func unit_at(c: Vector2i) -> Dictionary:
	return units[_occ[c]] if _occ.has(c) else {}


func is_free(c: Vector2i) -> bool:
	return in_field(c) and not obstacles.has(c) and not _occ.has(c)


func has_trait(u: Dictionary, trait_id: String) -> bool:
	return trait_id in u.get("traits", [])


## Hexes the unit can end a move on this turn: cell -> the hex it steps from.
func reach(u: Dictionary) -> Dictionary:
	var out := {}
	var start: Vector2i = u["cell"]
	var mv: int = u["move"]
	if has_trait(u, "jump"):
		for x in cols:
			for y in rows:
				var c := Vector2i(x, y)
				if c != start and Hex.distance(start, c) <= mv and is_free(c):
					out[c] = start
		return out
	var dist := {start: 0}
	var frontier: Array = [start]
	var head := 0
	while head < frontier.size():
		var cur: Vector2i = frontier[head]
		head += 1
		if int(dist[cur]) >= mv:
			continue
		for nb in Hex.neighbors(cur):
			if dist.has(nb) or not is_free(nb):
				continue
			dist[nb] = int(dist[cur]) + 1
			out[nb] = cur
			frontier.append(nb)
	return out


## The hexes walked to get to `cell` (start not included), from a reach() result.
func path_to(u: Dictionary, cell: Vector2i, r: Dictionary) -> Array:
	if has_trait(u, "jump"):
		return [cell]
	var out: Array = []
	var cur := cell
	var start: Vector2i = u["cell"]
	var guard := 0
	while cur != start and r.has(cur) and guard < 200:
		out.push_front(cur)
		cur = r[cur]
		guard += 1
	return out


## Steps from `from` to every hex that can be walked to, with no limit on distance.
## Used by the battle AI to plan an approach over several turns. Units block the way,
## except for jump troops, who only need a free hex to land on.
func flood(from: Vector2i, jumper := false) -> Dictionary:
	var dist := {from: 0}
	if jumper:
		for x in cols:
			for y in rows:
				var c := Vector2i(x, y)
				if c == from or is_free(c):
					dist[c] = Hex.distance(from, c)
		return dist
	var frontier: Array = [from]
	var head := 0
	while head < frontier.size():
		var cur: Vector2i = frontier[head]
		head += 1
		for nb in Hex.neighbors(cur):
			if dist.has(nb) or not is_free(nb):
				continue
			dist[nb] = int(dist[cur]) + 1
			frontier.append(nb)
	return dist


## True while a living enemy stands next to the unit. An engaged shooter cannot shoot.
func engaged(u: Dictionary) -> bool:
	for nb in Hex.neighbors(u["cell"]):
		if _occ.has(nb):
			var o: Dictionary = units[_occ[nb]]
			if o["side"] != u["side"] and o["total_hp"] > 0:
				return true
	return false


func can_shoot(u: Dictionary) -> bool:
	return bool(u["ranged"]) and u["total_hp"] > 0 and not engaged(u)


## Hexes the unit can strike `target` from this turn: its own hex if they already stand
## next to each other, plus every free neighbour of the target within reach.
func melee_cells(u: Dictionary, target: Dictionary, r: Dictionary) -> Array:
	var out: Array = []
	for nb in Hex.neighbors(target["cell"]):
		if nb == u["cell"] or r.has(nb):
			out.append(nb)
	return out


## Share of damage a shot from `from_cell` keeps at that distance.
func range_mult(u: Dictionary, from_cell: Vector2i, target: Dictionary) -> float:
	if has_trait(u, "long_range") or Hex.distance(from_cell, target["cell"]) <= int(rule("range_full", 6)):
		return 1.0
	return rule("long_range_pct", 50) / 100.0


## Share of damage the unit deals hand to hand: shooters are worse at it, and a
## charge (a blow struck after moving at least charge_min hexes) hits harder.
func melee_mult(u: Dictionary, moved := 0) -> float:
	var m := 1.0
	if bool(u["ranged"]) and not has_trait(u, "normal_melee"):
		m = rule("shooter_melee_pct", 50) / 100.0
	if moved >= int(rule("charge_min", 3)) and rule("charge_pct", 0) > 0.0:
		m *= 1.0 + rule("charge_pct", 0) / 100.0
	return m


## Would `target` strike back at `u` for this attack? Melee draws a blow from anyone;
## a shot only draws return fire from a shooter free to shoot. Once per round.
func will_retaliate(_u: Dictionary, target: Dictionary, ranged: bool) -> bool:
	if target["retaliated"] or target["total_hp"] <= 0:
		return false
	return can_shoot(target) if ranged else true


## What an attack is expected to do, for tooltips and the AI:
## {"min", "max", "slain_min", "slain_max", "mult", "back": bool, "back_min", "back_max"}.
## `from_cell` is where the attacker would stand.
func forecast(u: Dictionary, target: Dictionary, ranged: bool, from_cell: Vector2i) -> Dictionary:
	var mult := range_mult(u, from_cell, target) if ranged else melee_mult(u, _steps(u, from_cell))
	var out := _span(u, target, mult)
	out["mult"] = mult
	out["back"] = will_retaliate(u, target, ranged)
	out["back_min"] = 0
	out["back_max"] = 0
	if out["back"]:
		var bm := melee_mult(target)
		if ranged:
			var near := Hex.distance(from_cell, target["cell"]) <= int(rule("range_full", 6))
			bm = 1.0 if near or has_trait(target, "long_range") else rule("long_range_pct", 50) / 100.0
		var b := _span(target, u, bm)
		out["back_min"] = b["min"]
		out["back_max"] = b["max"]
	return out


func _span(u: Dictionary, target: Dictionary, mult: float) -> Dictionary:
	# The same factors as AutoResolver._roll_damage, without the dice.
	var ratio := AutoResolver.damage_multiplier(int(u["attack"]), _defense_of(target))
	ratio *= maxf(0.1, (100 + int(u.get("dmg_pct", 0))) / 100.0) * Powers.taken_multiplier(target)
	var lo := maxi(1, int(round(float(u["damage"][0]) * int(u["count"]) * ratio * mult)))
	var hi := maxi(1, int(round(float(u["damage"][1]) * int(u["count"]) * ratio * mult)))
	return {"min": lo, "max": hi, "slain_min": _slain_by(target, lo), "slain_max": _slain_by(target, hi)}


## Hexes the unit would cover to strike from `cell` (0 when it stays put).
func _steps(u: Dictionary, cell: Vector2i) -> int:
	if cell == u["cell"]:
		return 0
	if has_trait(u, "jump"):
		return Hex.distance(u["cell"], cell)
	return path_to(u, cell, reach(u)).size()


func _slain_by(target: Dictionary, dmg: int) -> int:
	var left := maxi(0, int(target["total_hp"]) - dmg)
	return int(target["count"]) - int(ceil(float(left) / float(target["hp_each"])))


func _defense_of(target: Dictionary) -> int:
	var d: int = target["defense"]
	if target.get("defending", false):
		d += maxi(1, int(ceil(d * rule("defend_pct", 30) / 100.0)))
	return d


## Hero powers the unit can use this turn: [{"id", "name", "text", "target": "enemy"}].
## Until the spell rules land (scripts/core/powers.gd) this is the psyker's warp blast.
func abilities(u: Dictionary) -> Array:
	var out: Array = []
	if u.get("is_hero", false) and int(u.get("psy", 0)) > 0:
		out.append({"id": "warp_blast", "name": "Warp blast", "target": "enemy",
			"text": "Unleash the warp on one enemy: %d damage that ignores armour and draws no blow in return. Heroes take half." % int(u["psy"])})
	return out


## Damage a power would do to `target` right now (0 for powers that do no damage).
func power_damage(u: Dictionary, power_id: String, target: Dictionary) -> int:
	if power_id != "warp_blast":
		return 0
	# As in the quick battle (Powers.power_damage): a hero takes part of it, and the
	# target's protection from powers and its ward each turn aside their share.
	var raw := int(int(u["psy"]) * rule("warp_blast_pct", 100) / 100.0)
	return Powers.power_damage(target, raw, AutoResolver.PSY_VS_HERO_PCT)


## Who acts next, as uids: the unit acting now, the rest of this round, then the next
## round after a -1 marker. For the initiative strip.
func turn_order(n: int) -> Array:
	var out: Array = []
	if over:
		return out
	if _active >= 0:
		out.append(_active)
	for id in _queue:
		if units[id]["total_hp"] > 0 and not units[id]["acted"]:
			out.append(id)
	for id in _wait_order():
		if id != _active:
			out.append(id)
	if out.size() < n:
		out.append(-1)
		out.append_array(_round_order())
	return out.slice(0, n)


## "" if the action is allowed for the unit whose turn it is, else the reason.
func can(a: Dictionary) -> String:
	if over:
		return "The battle is over."
	var u := active()
	if u.is_empty():
		return "Nobody is ready to act."
	match String(a.get("type", "")):
		"move":
			if not reach(u).has(a.get("to")):
				return "It cannot get there this turn."
		"attack":
			var t := _enemy_target(u, a)
			if t.is_empty():
				return "Pick a living enemy."
			var from = a.get("from", u["cell"])
			if typeof(from) != TYPE_VECTOR2I or Hex.distance(from, t["cell"]) != 1:
				return "It has to stand next to its target."
			if from != u["cell"] and not reach(u).has(from):
				return "It cannot get there this turn."
		"shoot":
			if not u["ranged"]:
				return "It has no ranged weapon."
			if engaged(u):
				return "The enemy is too close to shoot."
			if _enemy_target(u, a).is_empty():
				return "Pick a living enemy."
		"cast":
			var ab := _ability(u, String(a.get("power", "")))
			if ab.is_empty():
				return "It does not know that power."
			if String(ab["target"]) == "enemy" and _enemy_target(u, a).is_empty():
				return "Pick a living enemy."
		"wait":
			if u["waited"]:
				return "It has already waited this round."
		"defend":
			pass
		_:
			return "Unknown action."
	return ""


## Carries out an action for the unit whose turn it is. Returns "" or why not.
func act(a: Dictionary) -> String:
	var why := can(a)
	if why != "":
		return why
	var u := active()
	match String(a["type"]):
		"move":
			_move(u, a["to"])
		"attack":
			var from: Vector2i = a.get("from", u["cell"])
			var moved := _steps(u, from)
			if from != u["cell"]:
				_move(u, from)
			_strike(u, units[int(a["target"])], false, moved)
		"shoot":
			_strike(u, units[int(a["target"])], true)
		"cast":
			_cast(u, String(a["power"]), units[int(a["target"])])
		"wait":
			u["waited"] = true
			_waiting.append(u["uid"])
			events.append({"t": "wait", "side": u["side"], "slot": u["index"]})
		"defend":
			u["defending"] = true
			events.append({"t": "defend", "side": u["side"], "slot": u["index"]})
	if String(a["type"]) != "wait":
		u["acted"] = true
	if not _alive("attacker") or not _alive("defender"):
		_finish("defender" if not _alive("attacker") else "attacker")
	else:
		_advance()
	return ""


## Lets the battle AI play every remaining turn for both sides.
func auto_finish() -> void:
	var guard := 0
	while not over and guard < 20000:
		guard += 1
		var a := BattleAI.choose(self, active())
		if act(a) != "":
			act({"type": "defend"})


## Events added since the last call. The battle screen animates these.
func take_events() -> Array:
	var out := events.slice(_taken)
	_taken = events.size()
	return out


## The docs/battle-interface.md result. Valid once `over` is true.
func result() -> Dictionary:
	var res := {
		"winner": winner,
		"rounds": round_no,
		"attacker": _auto._side_result(sides["attacker"], sides["defender"]),
		"defender": _auto._side_result(sides["defender"], sides["attacker"]),
		"log": log_lines,
		"events": events,
		"tactical": true,
	}
	# Power points left (decision 0008). AutoResolver._side_result reports them once the
	# spell rules are in; until then a hero leaves with what it came with.
	for side_key in ["attacker", "defender"]:
		var hero = battle[side_key].get("hero")
		if not res[side_key].has("hero_pp") and hero != null and hero.has("pp"):
			res[side_key]["hero_pp"] = int(hero["pp"])
	return res


# --- Setting up ------------------------------------------------------------------------

## Shooters and the hero form the rear rank on the side's own edge, troops who fight
## hand to hand stand one hex in front of them. Each rank is spread over the rows.
func _deploy(side_key: String) -> void:
	var left := side_key == "attacker"
	var back_col := 0 if left else cols - 1
	var front_col := 1 if left else cols - 2
	var back: Array = []
	var front: Array = []
	var hero := {}
	for u in sides[side_key]:
		if u["is_hero"]:
			hero = u
		elif u["ranged"]:
			back.append(u)
		else:
			front.append(u)
	if not hero.is_empty():
		back.insert(back.size() / 2, hero)
	while back.size() > rows:
		front.append(back.pop_back())
	while front.size() > rows:
		back.append(front.pop_back())
	_place_rank(back, back_col)
	_place_rank(front, front_col)


func _place_rank(list: Array, col: int) -> void:
	var n := list.size()
	for i in n:
		var row := clampi(int(round((i + 0.5) * rows / float(n) - 0.5)), 0, rows - 1)
		var cell := Vector2i(col, row)
		while _occ.has(cell) or obstacles.has(cell):
			cell.y = (cell.y + 1) % rows
		list[i]["cell"] = cell
		_occ[cell] = list[i]["uid"]


## Blocked hexes in the middle of the field, mirrored left to right so the ground
## favours nobody. A siege adds a broken wall in front of the defenders.
func _scatter_obstacles() -> void:
	var ctx := String(battle.get("context", "field"))
	var oc: Dictionary = cfg().get("obstacles", {}).get(ctx, {})
	var pr: Array = oc.get("pairs", [0, 0])
	var kinds: Array = oc.get("kinds", ["rubble"])
	var want := _rng.randi_range(int(pr[0]), int(pr[1]))
	var mid := cols / 2
	var first_col := 4 if ctx == "siege" else 3
	var tries := 0
	while want > 0 and tries < 60:
		tries += 1
		var c := Vector2i(_rng.randi_range(first_col, mid), _rng.randi_range(0, rows - 1))
		var m := Vector2i(cols - 1 - c.x, c.y)
		if obstacles.has(c) or _touches_obstacle(c) or _touches_obstacle(m):
			continue
		var kind: String = kinds[_rng.randi_range(0, kinds.size() - 1)]
		obstacles[c] = kind
		obstacles[m] = kind
		want -= 1
	if ctx == "siege":
		var wall_col := cols - 1 - int(rule("siege_wall_col_from_right", 3))
		for row in cfg().get("siege_wall_rows", []):
			if int(row) < rows:
				obstacles[Vector2i(wall_col, int(row))] = "wall"


func _touches_obstacle(c: Vector2i) -> bool:
	for nb in Hex.neighbors(c):
		if obstacles.has(nb):
			return true
	return false


# --- Turn order ------------------------------------------------------------------------

func _begin_round() -> void:
	round_no += 1
	if round_no > int(rule("max_rounds", 40)):
		# Nobody can finish it: the side with more health left holds the field.
		round_no -= 1
		var w := "attacker" if _hp_fraction("attacker") > _hp_fraction("defender") else "defender"
		var gone: Array = []
		for u in sides[other(w)]:
			if u["total_hp"] > 0:
				gone.append(u["index"])
			u["total_hp"] = 0
			u["count"] = 0
			_occ.erase(u["cell"])
		log_lines.append("After %d rounds neither side can finish it: the %s holds the field and the %s is routed." % [round_no, w, other(w)])
		# Without this a replay would leave the beaten army standing.
		events.append({"t": "rout", "side": other(w), "slots": gone})
		_finish(w)
		return
	log_lines.append("— Round %d —" % round_no)
	events.append({"t": "round", "n": round_no})
	for u in units:
		u["acted"] = false
		u["waited"] = false
		u["retaliated"] = false
	_queue = _round_order()
	_waiting = []


## Living units, fastest first. Equal speeds go by place in the army, attacker first,
## so the two sides take turns.
func _round_order() -> Array:
	var order: Array = units.filter(func(u): return u["total_hp"] > 0)
	order.sort_custom(_before)
	return order.map(func(u): return u["uid"])


func _before(a: Dictionary, b: Dictionary) -> bool:
	if a["speed"] != b["speed"]:
		return a["speed"] > b["speed"]
	if a["tiebreak"] != b["tiebreak"]:
		return a["tiebreak"] < b["tiebreak"]
	return a["side"] == "attacker" and b["side"] != "attacker"


## Units that waited act after everyone else, slowest first.
func _wait_order() -> Array:
	var list: Array = []
	for id in _waiting:
		if units[id]["total_hp"] > 0 and not units[id]["acted"]:
			list.append(units[id])
	list.sort_custom(func(a, b): return _before(b, a))
	return list.map(func(u): return u["uid"])


func _advance() -> void:
	while not over:
		_active = -1
		while not _queue.is_empty():
			var id: int = _queue.pop_front()
			if units[id]["total_hp"] > 0 and not units[id]["acted"] and not units[id]["waited"]:
				_active = id
				break
		if _active < 0:
			var w := _wait_order()
			if not w.is_empty():
				_active = w[0]
				_waiting.erase(_active)
		if _active >= 0:
			units[_active]["defending"] = false
			return
		_end_round()
		if not over:
			_begin_round()


func _end_round() -> void:
	# Acts of Faith, exactly as in a quick battle: a share of each living stack's wounds,
	# capped per round, and only while the hero who leads them stands.
	for side_key in ["attacker", "defender"]:
		var heal: int = battle[side_key].get("_heal_pct", 0)
		var hero := _hero(side_key)
		if heal <= 0 or hero.is_empty() or hero["total_hp"] <= 0:
			continue
		var want := 0.0
		for c in sides[side_key]:
			if c["total_hp"] > 0:
				want += (c["start_hp"] - c["total_hp"]) * heal / 100.0
		var cap := float(AutoResolver.heal_cap(int(hero["level"])))
		var share := minf(1.0, cap / want) if want > 0.0 else 1.0
		var healed := 0
		for c in sides[side_key]:
			if c["total_hp"] <= 0:
				continue
			var missing: int = c["start_hp"] - c["total_hp"]
			if missing <= 0:
				continue
			var amount := int(ceil(missing * heal / 100.0 * share))
			c["total_hp"] = mini(c["start_hp"], c["total_hp"] + amount)
			c["count"] = int(ceil(float(c["total_hp"]) / c["hp_each"]))
			healed += amount
		if healed > 0:
			log_lines.append("Acts of Faith restore %d health to the %s." % [healed, side_key])
			var left := {}
			var hp := {}
			var hp_max := {}
			for c in sides[side_key]:
				left[c["index"]] = c["count"] if c["total_hp"] > 0 else 0
				hp[c["index"]] = maxi(0, c["total_hp"])
				hp_max[c["index"]] = c["start_hp"]
			events.append({"t": "heal", "side": side_key, "amount": healed, "left": left, "hp": hp, "hp_max": hp_max})


func _finish(w: String) -> void:
	over = true
	winner = w
	_active = -1
	log_lines.append("%s wins after %d rounds." % [w.capitalize(), round_no])
	for i in range(events.size() - 1, -1, -1):
		if events[i]["t"] in ["hit", "back", "psy"]:
			events[i]["last"] = true
			break
	events.append({"t": "end", "winner": w})


# --- Carrying out actions --------------------------------------------------------------

func _move(u: Dictionary, to: Vector2i) -> void:
	var path := path_to(u, to, reach(u))
	_occ.erase(u["cell"])
	var from: Vector2i = u["cell"]
	u["cell"] = to
	_occ[to] = u["uid"]
	events.append({"t": "move", "side": u["side"], "slot": u["index"], "from": from, "path": path, "jump": has_trait(u, "jump")})


## One attack and the blow struck back, both worked out from the strengths before
## either lands, as in Heroes 4 and in quick battles.
func _strike(u: Dictionary, t: Dictionary, ranged: bool, moved := 0) -> void:
	var mult := range_mult(u, u["cell"], t) if ranged else melee_mult(u, moved)
	var dmg := _roll(u, t, mult)
	var back := 0
	if will_retaliate(u, t, ranged):
		t["retaliated"] = true
		back = _roll(t, u, range_mult(t, t["cell"], u) if ranged else melee_mult(t))
	var label := _label(u)
	var slain := _auto._apply_damage(t, dmg)
	log_lines.append("%s %s %s for %d%s" % [label, "shoot" if ranged else "hit", t["name"], dmg, _slain_text(slain, t)])
	var hit := _event("hit", u, t, dmg, slain)
	hit["ranged"] = ranged
	if mult < 1.0:
		hit["weak"] = true
	elif mult > 1.0:
		hit["charge"] = true
	events.append(hit)
	if back > 0:
		var lost := _auto._apply_damage(u, back)
		log_lines.append("  %s %s back for %d%s" % [t["name"], "fire" if ranged else "strike", back, _slain_text(lost, u)])
		var ev := _event("back", t, u, back, lost)
		ev["ranged"] = ranged
		events.append(ev)
	_bury(t)
	_bury(u)


func _cast(u: Dictionary, power_id: String, t: Dictionary) -> void:
	if power_id == "warp_blast":
		var psy := power_damage(u, power_id, t)
		var slain := _auto._apply_damage(t, psy)
		log_lines.append("%s unleashes the warp on %s: %d damage%s" % [u["name"], t["name"], psy, _slain_text(slain, t)])
		events.append(_event("psy", u, t, psy, slain))
		_bury(t)


func _roll(u: Dictionary, target: Dictionary, mult: float) -> int:
	var seen := target
	if target.get("defending", false):
		seen = target.duplicate()
		seen["defense"] = _defense_of(target)
	return maxi(1, int(round(_auto._roll_damage(u, seen, _rng) * mult)))


func _bury(u: Dictionary) -> void:
	if u["total_hp"] <= 0 and _occ.get(u["cell"], -1) == u["uid"]:
		_occ.erase(u["cell"])


## Same shape as the quick battle's events: slot -1 is the hero, 0.. are input stacks.
func _event(kind: String, from: Dictionary, to: Dictionary, dmg: int, slain: int) -> Dictionary:
	return {
		"t": kind, "side": from["side"], "from": from["index"], "to_side": to["side"], "to": to["index"],
		"dmg": dmg, "slain": slain, "left": to["count"] if to["total_hp"] > 0 else 0,
		"hp": to["total_hp"], "hp_max": to["start_hp"],
	}


func _enemy_target(u: Dictionary, a: Dictionary) -> Dictionary:
	var id := int(a.get("target", -1))
	if id < 0 or id >= units.size():
		return {}
	var t: Dictionary = units[id]
	if t["side"] == u["side"] or t["total_hp"] <= 0:
		return {}
	return t


func _ability(u: Dictionary, power_id: String) -> Dictionary:
	for ab in abilities(u):
		if ab["id"] == power_id:
			return ab
	return {}


func _hero(side_key: String) -> Dictionary:
	for c in sides[side_key]:
		if c["is_hero"]:
			return c
	return {}


func _alive(side_key: String) -> bool:
	for c in sides[side_key]:
		if c["total_hp"] > 0:
			return true
	return false


func _hp_fraction(side_key: String) -> float:
	var now := 0.0
	var start := 0.0
	for c in sides[side_key]:
		now += c["total_hp"]
		start += c["start_hp"]
	return now / maxf(start, 1.0)


func _label(c: Dictionary) -> String:
	return c["name"] if c["is_hero"] else "%d %s" % [c["count"], c["name"]]


func _slain_text(slain: int, target: Dictionary) -> String:
	if target["is_hero"]:
		return ", and falls!" if target["total_hp"] <= 0 else "."
	return " (%d slain)." % slain if slain > 0 else "."
