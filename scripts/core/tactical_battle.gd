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
##   {"type": "shoot", "target": uid}                       add "from": Vector2i for a unit that fires on the move: walk there, then fire
##   {"type": "cast", "power": String, "target": uid}      a hero power; "target" only for powers aimed at one unit;
##                                                          "to": Vector2i for a power that sets a stack down elsewhere (decision 0082)
##   {"type": "wait"}      act later this round, after everyone else
##   {"type": "defend"}    hold: extra defence until its next turn
##   {"type": "retreat"}   the side of the unit whose turn it is quits the field: its hero
##                         escapes, its troops are lost (decision 0029; can_retreat says when)

const CFG_PATH := "res://data/tactics.json"
## A psyker's own weapon: any enemy on the field, no blow in return. It is free once a
## round and does not use up the hero's turn, as in the quick battle, where the warp
## blast comes before the blows and the hero still casts a power or strikes.
const WARP_BLAST := "warp_blast"
## The free act of a hero who tends the wounded (decision 0065): data/tactics.json "tenders".
const TEND := "tend"
## Traits that ward a stack while a hero among their "leaders" lives on its side (lead_trait).
const LEAD_WARDS := ["da_boss_ladz", "sworn_protectors"]
const NOWHERE := Vector2i(-999, -999)             # "no hex given", for a cell that is optional

static var _cfg_cache: Dictionary = {}

var battle: Dictionary
var cols := 13
var rows := 9
var units: Array = []                             # every combatant; "uid" is its index here
var sides := {"attacker": [], "defender": []}     # the same dictionaries, per side, in AutoResolver order
var obstacles := {}                               # Vector2i -> kind ("rubble", "wall", ...)
var objectives := {}                              # Vector2i -> the side that holds it ("" while nobody has stood on it)
var _hold_pct := {"attacker": 0, "defender": 0}   # the damage each side's troops now carry for the ground they hold
var ground_pct := {}                              # Vector2i -> the damage in percent that objective gives the side that holds it
var ground_sworn := {}                            # Vector2i -> the side whose Cultists swore that objective to the Dark Gods (decision 0081)
var zones: Array = []                             # what powers have left on the ground (decision 0082): see _lay_ground
var _dark := {}                                   # Vector2i -> how near a shooter must be, for every hex under a power's darkness
var _smoke := {}                                  # Vector2i -> true for every hex under a power's smoke
var _zone_seq := 0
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
var _retreated := ""          # the side that quit the field, if one did
var _retreat_xp := 0          # experience the other side had earned when it did
var _martyred := {}           # side -> true once its Martyr's Last Blow is spent (decision 0052)
var _round_hp: Array = []     # [attacker's health, defender's] as each round began (quiet_rounds)
var _waaagh := {"attacker": 0, "defender": 0}   # the round each side called its Waaagh! in (0: not yet; decision 0070)
var _oath := {"attacker": 0, "defender": 0}     # the round each side last swore its Oath of Moment in (decision 0071)
var _miracles := {"attacker": 0, "defender": 0} # the Miracle dice each side holds (decision 0072)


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


## Traits of a hero, by its class, from data/tactics.json "hero_traits" (decision 0069:
## the lords of Chaos make dark pacts as their troops do).
static func hero_traits(hero) -> Array:
	if hero == null:
		return []
	return (cfg().get("hero_traits", {}) as Dictionary).get(String(hero.get("class_id", "")), [])


static func trait_info(trait_id: String) -> Dictionary:
	return cfg().get("traits", {}).get(trait_id, {"name": trait_id, "text": ""})


## Hexes a unit type's shots travel at full damage (decision 0060): its weapon's reach in
## data/tactics.json "ranges", else the rule range_full. Beyond it a shot deals long_range_pct.
static func unit_range(unit_id: String) -> int:
	var c := cfg()
	return int(c.get("ranges", {}).get(unit_id, c.get("rules", {}).get("range_full", 5)))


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
			u["traits"] = hero_traits(b[side_key].get("hero")) if u["is_hero"] else unit_traits(String(u["unit"]))
			if bool(u["ranged"]) and not u["is_hero"]:
				u["range"] = unit_range(String(u["unit"]))
			u["acted"] = false
			u["waited"] = false
			u["defending"] = false
			u["retaliated"] = false
			u["blasted"] = false
			u["overwatched"] = false
			u["tended"] = false
			u["teleported"] = false
			u["cell"] = Vector2i(-1, -1)
			if has_trait(u, "righteous_paragons"):
				# Read by AutoResolver.special_pct, like the other damage a unit carries.
				u["big_game_pct"] = int(trait_info("righteous_paragons").get("pct", 0))
			if has_trait(u, "oath_of_moment"):
				u["oath_pct"] = int(trait_info("oath_of_moment").get("pct", 0))   # counted against a sworn enemy only
			if has_trait(u, "storm_of_retribution"):
				# Storm of Retribution (decision 0080): counted by AutoResolver.special_pct
				# against an enemy that has destroyed a stack of this unit's faction.
				u["storm_pct"] = int(trait_info("storm_of_retribution").get("pct", 0))
			if has_trait(u, "combat_squads"):
				# Combat Squads (decision 0078): its two squads each answer an attack in a round.
				u["counters"] = int(u.get("counters", 0)) + int(trait_info("combat_squads").get("answers", 1))
			if u["is_hero"]:
				u["tend"] = tend_of(b[side_key].get("hero"))
				u["aura"] = aura_of(b[side_key].get("hero"))
				_bring_held_back(u, b[side_key].get("hero"))
			units.append(u)
	log_lines.append_array(Monsters.begin(sides))  # the neutral bosses' rules (decision 0023)
	_mark_objectives()
	_scatter_obstacles()
	_deploy("attacker")
	_deploy("defender")
	_refresh_auras()
	var placed: Array = []
	for u in units:
		placed.append({"side": u["side"], "slot": u["index"], "cell": u["cell"]})
	var obs: Array = []
	for cell in obstacles:
		obs.append({"cell": cell, "kind": obstacles[cell]})
	events.append({"t": "deploy", "cols": cols, "rows": rows, "obstacles": obs, "objectives": objectives.keys(), "units": placed})
	if not _alive("attacker") or not _alive("defender"):
		_finish(_survivor())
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
	# Levitation (decision 0057) lets any unit leap like jump troops while it lasts.
	# The Defiler (decision 0081, "scuttling_walker") walks over troops and wreckage the same way.
	return trait_id in u.get("traits", []) or (trait_id == "jump" and (int(u.get("flight", 0)) > 0 or "scuttling_walker" in u.get("traits", [])))


## Hexes the unit can end a move on this turn: cell -> the hex it steps from.
func reach(u: Dictionary) -> Dictionary:
	var out := {}
	var start: Vector2i = u["cell"]
	var mv: int = int(u["move"]) + ramp_move(u)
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


## The same, once `mover` has walked to `to`: the Chosen who walk out of a fight to fire
## no longer pin the troops they stood beside (decision 0068).
func engaged_after(u: Dictionary, mover: Dictionary, to: Vector2i) -> bool:
	if to == mover["cell"]:
		return engaged(u)
	var foe: bool = mover["side"] != u["side"] and mover["total_hp"] > 0
	for nb in Hex.neighbors(u["cell"]):
		if nb == to:
			if foe:
				return true
		elif _occ.has(nb) and int(_occ[nb]) != int(mover["uid"]):
			var o: Dictionary = units[_occ[nb]]
			if o["side"] != u["side"] and o["total_hp"] > 0:
				return true
	return false


func can_shoot(u: Dictionary) -> bool:
	return bool(u["ranged"]) and u["total_hp"] > 0 and not engaged(u)


## Rounds in a row, up to this one, through which neither side lost anything on balance:
## each side's health was no lower when the round began than a round before (what was
## harmed was healed again, or nobody struck). The battle AI stops bracing in a battle
## gone quiet (decision 0060).
func quiet_rounds() -> int:
	var n := 0
	var i := _round_hp.size() - 1
	while i > 0 and int(_round_hp[i][0]) >= int(_round_hp[i - 1][0]) and int(_round_hp[i][1]) >= int(_round_hp[i - 1][1]):
		n += 1
		i -= 1
	return n


## The share of its health a side lost over the `back` rounds before this one, from
## round's beginning to round's beginning, so that what was healed in between counts
## (0 when it stands no worse), or -1 while the battle is younger than that. The battle
## AI holds a line only while its guns wear the enemy down (decision 0061).
func worn(side_key: String, back: int) -> float:
	var last := _round_hp.size() - 1
	if last - back < 0:
		return -1.0
	var k := 0 if side_key == "attacker" else 1
	var then := float(_round_hp[last - back][k])
	return maxf(0.0, then - float(_round_hp[last][k])) / maxf(1.0, then)


func _health(side_key: String) -> int:
	var total := 0
	for u in sides[side_key]:
		total += maxi(0, int(u["total_hp"]))
	return total


## May the unit walk and fire in the same turn (decision 0060)? Troops with pistols and
## flamers ("assault" in data/tactics.json) that no enemy has pinned, and the Chosen
## ("marauders", decision 0068), who walk out of a fight and fire as well.
func fires_on_the_move(u: Dictionary) -> bool:
	if has_trait(u, "marauders"):
		return bool(u["ranged"]) and u["total_hp"] > 0
	return can_shoot(u) and has_trait(u, "assault")


## Hexes a unit that fires on the move can walk to this turn (`r` is its reach()) and
## shoot `target` from at full strength: within its weapon's reach of it, and next to
## no enemy, where it could not shoot. Empty for anyone else.
func fire_cells(u: Dictionary, target: Dictionary, r: Dictionary) -> Array:
	var out: Array = []
	if not fires_on_the_move(u):
		return out
	for c in r:
		if Hex.distance(c, target["cell"]) <= range_of(u) and not _foe_beside(c, String(u["side"])) and aims(u, c, target["cell"]):
			out.append(c)
	return out


func _foe_beside(c: Vector2i, side_key: String) -> bool:
	for nb in Hex.neighbors(c):
		if _occ.has(nb):
			var o: Dictionary = units[_occ[nb]]
			if o["side"] != side_key and o["total_hp"] > 0:
				return true
	return false


# --- Powers that work the ground (decision 0082) ----------------------------------------
# A power's effect may carry "gate" ({"keep": hexes from every enemy, "hero": the caster
# may go himself}): the stack it is aimed at is set down on a hex of the player's choice.
# Or "ground" ({"kind", "rounds", ...}): something stays on the hexes it was aimed at.
# "smoke": nobody in it shoots or is shot at and nothing is seen through it (blocker).
# "cursed": an enemy of the caster's side that ends its move there catches the power's
# curse. "vortex": when a round ends it strikes everyone on its hex and beside it for
# "pct" of the power's damage, then drifts one hex. Decision 0084 adds "fire" (an enemy
# of the caster that ends its move there catches the power's burn), "hallowed" (when a
# round ends every unit of the caster's side standing there is healed for "pct" of the
# power's heal and cleansed) and "dark" (troops standing there are shot at only from
# "within" hexes or nearer, and fire out freely), and a gate that says "big" takes
# vehicles and monsters too. The quick battle has no ground: there these powers do what
# their other numbers say, or are never cast (Powers.field_only).

static func gate_of(power_id: String) -> Dictionary:
	if not GameData.powers.has(power_id):
		return {}
	return GameData.powers[power_id]["effect"].get("gate", {})


static func ground_of(power_id: String) -> Dictionary:
	if not GameData.powers.has(power_id):
		return {}
	return GameData.powers[power_id]["effect"].get("ground", {})


## The hexes a power with a gate may set the stack `c` down on: any free hex at least the
## gate's "keep" hexes from every living enemy. Only the caster's own troops on foot (no
## vehicle, no monster, unless the gate says "big": the Tellyporta), the caster himself
## where the gate says "hero", and nobody with an enemy next to it.
func gate_cells(u: Dictionary, power_id: String, c: Dictionary) -> Array:
	var out: Array = []
	var gate := gate_of(power_id)
	if gate.is_empty() or c.is_empty() or c["total_hp"] <= 0 or c["side"] != u["side"] or engaged(c):
		return out
	if Powers.is_big(c) and not gate.get("big", false):
		return out
	if c["is_hero"] and (c != u or not gate.get("hero", false)):
		return out
	var keep := int(gate.get("keep", 3))
	var foes := living(other(String(u["side"])))
	for x in cols:
		for y in rows:
			var cell := Vector2i(x, y)
			if not is_free(cell):
				continue
			var ok := true
			for f in foes:
				if Hex.distance(cell, f["cell"]) < keep:
					ok = false
					break
			if ok:
				out.append(cell)
	return out


## The hexes a zone lies on now: a vortex its own hex and the six around it.
func zone_cells(z: Dictionary) -> Array:
	if String(z["kind"]) == "vortex":
		return Hex.within(z["centre"], 1).filter(func(c): return in_field(c))
	return z["cells"]


## The zones that lie on a hex.
func zones_at(c: Vector2i) -> Array:
	return zones.filter(func(z): return zone_cells(z).has(c))


## The cursed ground on `cell` that would take hold of `u` if it ended its move there ({}
## if none): an enemy's, and only while the unit does not carry that curse already.
func cursed_for(u: Dictionary, cell: Vector2i) -> Dictionary:
	for z in zones:
		if String(z["kind"]) == "cursed" and String(z["side"]) != String(u["side"]) and (z["cells"] as Array).has(cell) and not u["effects"].has(String(z["power"])):
			return z
	return {}


## The burning ground on `cell` that would set `u` alight if it ended its move there ({}
## if none): an enemy's, and only while the unit does not burn with that fire already.
func fire_for(u: Dictionary, cell: Vector2i) -> Dictionary:
	for z in zones:
		if String(z["kind"]) == "fire" and String(z["side"]) != String(u["side"]) and (z["cells"] as Array).has(cell) and not (u.get("burns", {}) as Dictionary).has(String(z["power"])):
			return z
	return {}


## The hallowed ground on `cell` that would mend `u` when the round ends ({} if none):
## its own side's.
func hallowed_for(u: Dictionary, cell: Vector2i) -> Dictionary:
	for z in zones:
		if String(z["kind"]) == "hallowed" and String(z["side"]) == String(u["side"]) and (z["cells"] as Array).has(cell):
			return z
	return {}


## What hallowed ground gives `c` back when a round ends: the zone's "pct" of the power's
## heal, no more than it lacks; nothing for a unit that cannot be healed.
func hallow_amount(z: Dictionary, c: Dictionary) -> int:
	if int(c["total_hp"]) <= 0 or int(c.get("no_heal", 0)) > 0:
		return 0
	var pct := float(ground_of(String(z["power"])).get("pct", 50))
	return mini(int(c["start_hp"]) - int(c["total_hp"]), int(Powers.strength(String(z["power"]), units[int(z["caster"])]) * pct / 100.0))


## How near a shooter must stand to fire at troops on this hex: the "within" of the
## darkness a power laid there, 0 where none lies.
func dark_at(c: Vector2i) -> int:
	return int(_dark.get(c, 0))


## What ending its turn on `cell` would cost `u` in health, as far as the ground tells:
## the burn of cursed earth or of burning ground that would take hold of it, over its
## rounds, and what a vortex beside that hex strikes for when the round ends. For the
## battle AI and the screen.
func hazard_at(u: Dictionary, cell: Vector2i) -> int:
	var total := 0
	for z in zones:
		var caster: Dictionary = units[int(z["caster"])]
		var fx: Dictionary = GameData.powers[String(z["power"])]["effect"]
		match String(z["kind"]):
			"cursed":
				if not cursed_for(u, cell).is_empty() and (z["cells"] as Array).has(cell):
					total += Powers.burn_strength(String(z["power"]), caster) * int(fx.get("burn_rounds", Powers.BURN_ROUNDS))
			"fire":
				if not fire_for(u, cell).is_empty() and (z["cells"] as Array).has(cell):
					total += Powers.burn_strength(String(z["power"]), caster) * int(fx.get("burn_rounds", Powers.BURN_ROUNDS))
			"vortex":
				if Hex.distance(cell, z["centre"]) <= 1:
					total += vortex_damage(z, u)
	return total


## What a vortex strikes `c` for when a round ends: the zone's "pct" of the power's blast.
func vortex_damage(z: Dictionary, c: Dictionary) -> int:
	var pct := float(ground_of(String(z["power"])).get("pct", 50))
	return int(Powers.blast_damage(String(z["power"]), units[int(z["caster"])], c) * pct / 100.0)


## A power's gate sets the stack down on `to`: told as a "move" marked "teleport", with
## the power's id under "gate" and no path walked.
func _gate(c: Dictionary, to: Vector2i, power_id: String) -> void:
	_occ.erase(c["cell"])
	var from: Vector2i = c["cell"]
	c["cell"] = to
	_occ[to] = c["uid"]
	log_lines.append("  %s step%s out of the warp across the field." % [_label(c), "s" if c["is_hero"] or int(c["count"]) == 1 else ""])
	events.append({"t": "move", "side": c["side"], "slot": c["index"], "from": from, "path": [to], "jump": false, "teleport": true, "gate": power_id})
	_take_ground(c)
	_refresh_auras()


## A power leaves something on the ground around `centre`: a zone {"id", "kind", "power",
## "side" and "caster" (uid) of whoever cast it, "centre", "cells", "rounds" left}. The
## event "ground" says "what": "laid" here, "takes" (cursed earth takes hold of a unit),
## "strikes" and "drifts" (a vortex), "ends".
func _lay_ground(u: Dictionary, power_id: String, centre: Vector2i) -> void:
	var g := ground_of(power_id)
	var kind := String(g.get("kind", ""))
	var cells: Array = [centre]
	match kind:
		"cursed", "fire":
			cells = Powers.area_cells(power_id, u, centre)
		"smoke", "hallowed", "dark":
			cells = Hex.within(centre, int(g.get("radius", 1)))
	cells = cells.filter(func(c): return in_field(c))
	_zone_seq += 1
	var z := {"id": _zone_seq, "kind": kind, "power": power_id, "side": String(u["side"]), "caster": int(u["uid"]), "centre": centre, "cells": cells, "rounds": int(g.get("rounds", 2))}
	zones.append(z)
	_refresh_smoke()
	var name := String(GameData.powers[power_id]["name"])
	match kind:
		"smoke":
			log_lines.append("  Smoke rolls over %d hexes: nothing is seen through it for %d rounds." % [cells.size(), int(z["rounds"])])
		"cursed":
			log_lines.append("  The ground stays cursed for %d rounds." % int(z["rounds"]))
		"vortex":
			log_lines.append("  The %s stays on the field." % name)
		"fire":
			log_lines.append("  The ground burns on for %d rounds." % int(z["rounds"]))
		"hallowed":
			log_lines.append("  The ground stays hallowed for %d rounds." % int(z["rounds"]))
		"dark":
			log_lines.append("  Darkness gathers over %d hexes for %d rounds: troops in it are shot at only from %d hexes or nearer." % [cells.size(), int(z["rounds"]), int(g.get("within", 2))])
	events.append({"t": "ground", "what": "laid", "id": z["id"], "kind": kind, "power": power_id, "name": name, "side": z["side"], "centre": centre, "cells": zone_cells(z), "rounds": z["rounds"]})


func _refresh_smoke() -> void:
	_smoke = {}
	_dark = {}
	for z in zones:
		if String(z["kind"]) == "smoke":
			for c in z["cells"]:
				_smoke[c] = true
		elif String(z["kind"]) == "dark":
			var within := int(ground_of(String(z["power"])).get("within", 2))
			for c in z["cells"]:
				_dark[c] = mini(within, int(_dark.get(c, within)))


## A unit has come to stand on a hex: burning ground an enemy laid there sets it alight,
## and cursed earth takes hold of it, unless it turns the power aside as it would have
## when it was cast.
func _step_on_ground(u: Dictionary) -> void:
	if zones.is_empty() or u["total_hp"] <= 0:
		return
	var f := fire_for(u, u["cell"])
	if not f.is_empty():
		var fire_id := String(f["power"])
		var lit: Dictionary = units[int(f["caster"])]
		Powers._set_burn(u, fire_id, Powers.burn_strength(fire_id, lit), int(GameData.powers[fire_id]["effect"].get("burn_rounds", Powers.BURN_ROUNDS)), String(lit["side"]))
		log_lines.append("  %s catch%s fire on the burning ground." % [_label(u), "es" if u["is_hero"] or int(u["count"]) == 1 else ""])
		events.append({"t": "ground", "what": "takes", "id": f["id"], "kind": "fire", "power": fire_id, "name": String(GameData.powers[fire_id]["name"]), "side": u["side"], "slot": u["index"], "cell": u["cell"], "status": ["burn"]})
	var z := cursed_for(u, u["cell"])
	if z.is_empty():
		return
	var power_id := String(z["power"])
	var caster: Dictionary = units[int(z["caster"])]
	var fx: Dictionary = GameData.powers[power_id]["effect"]
	var ev := {"t": "ground", "what": "takes", "id": z["id"], "kind": "cursed", "power": power_id, "name": String(GameData.powers[power_id]["name"]), "side": u["side"], "slot": u["index"], "cell": u["cell"]}
	if Powers._denies(u, caster, _rng) or Powers._steadfast_against(fx, u):
		log_lines.append("  %s turn%s the cursed earth aside." % [_label(u), "s" if u["is_hero"] or int(u["count"]) == 1 else ""])
		ev["status"] = ["denied"]
		events.append(ev)
		return
	ev["status"] = Powers._add_effect(u, power_id, fx, caster, _rng, false)
	u["move"] = maxi(1, int(u["speed"])) + int((u.get("waaagh", {}) as Dictionary).get("move", 0))
	log_lines.append("  The cursed earth takes hold of %s." % _label(u))
	events.append(ev)


## The round ends for what lies on the ground: a vortex strikes everyone on its hex and
## beside it, friend and foe, and drifts one hex; every zone has a round less, and goes
## when it has none.
func _ground_round_end() -> void:
	if zones.is_empty():
		return
	for z in zones.duplicate():
		if String(z["kind"]) == "vortex":
			var caster: Dictionary = units[int(z["caster"])]
			var entries: Array = []
			for c in units:
				if c["total_hp"] <= 0 or Hex.distance(c["cell"], z["centre"]) > 1:
					continue
				var dmg := vortex_damage(z, c)
				var slain := Powers.take(c, dmg)
				entries.append(Powers._target_entry(c, dmg, 0, slain, 0))
				log_lines.append("  The vortex tears at %s: %d damage%s" % [_label(c), dmg, _slain_text(slain, c)])
				_note_kill(caster, c)
			events.append({"t": "ground", "what": "strikes", "id": z["id"], "kind": "vortex", "power": z["power"], "cell": z["centre"], "targets": entries})
		elif String(z["kind"]) == "hallowed":
			var mended: Array = []
			for c in sides[String(z["side"])]:
				if c["total_hp"] <= 0 or not (z["cells"] as Array).has(c["cell"]):
					continue
				var status: Array = []
				if Powers._cleanse(c, true):
					status.append("cleansed")
				var amount := hallow_amount(z, c)
				if amount <= 0 and status.is_empty():
					continue
				if amount > 0:
					c["total_hp"] = int(c["total_hp"]) + amount
					c["count"] = int(ceil(float(c["total_hp"]) / c["hp_each"]))
				var entry := Powers._target_entry(c, 0, amount, 0, 0)
				if not status.is_empty():
					entry["status"] = status
				mended.append(entry)
				log_lines.append("  The hallowed ground mends %s: %d health." % [_label(c), amount])
			if not mended.is_empty():
				events.append({"t": "ground", "what": "mends", "id": z["id"], "kind": "hallowed", "power": z["power"], "cell": z["centre"], "targets": mended})
		z["rounds"] = int(z["rounds"]) - 1
		if int(z["rounds"]) <= 0:
			zones.erase(z)
			events.append({"t": "ground", "what": "ends", "id": z["id"], "kind": z["kind"], "cells": zone_cells(z)})
		elif String(z["kind"]) == "vortex":
			var around: Array = Hex.neighbors(z["centre"]).filter(func(c): return in_field(c))
			var from: Vector2i = z["centre"]
			z["centre"] = around[_rng.randi_range(0, around.size() - 1)]
			events.append({"t": "ground", "what": "drifts", "id": z["id"], "kind": "vortex", "from": from, "to": z["centre"], "cells": zone_cells(z)})
	_refresh_smoke()


## Teleport strike (decision 0067): the hexes a stack with teleporters ("teleport" in
## data/tactics.json: Terminators) may appear on instead of walking, once a battle: any
## free hex at least the trait's "keep" hexes from every living enemy. Empty once it has
## teleported, while an enemy stands next to it, and for everyone else.
func teleport_cells(u: Dictionary) -> Array:
	var out: Array = []
	if not has_trait(u, "teleport") or u.get("teleported", false) or u["total_hp"] <= 0 or engaged(u):
		return out
	var keep := int(trait_info("teleport").get("keep", 3))
	var foes := living(other(String(u["side"])))
	for x in cols:
		for y in rows:
			var c := Vector2i(x, y)
			if not is_free(c):
				continue
			var ok := true
			for f in foes:
				if Hex.distance(c, f["cell"]) < keep:
					ok = false
					break
			if ok:
				out.append(c)
	return out


## Hexes the unit can strike `target` from this turn: its own hex if they already stand
## next to each other, plus every free neighbour of the target within reach.
func melee_cells(u: Dictionary, target: Dictionary, r: Dictionary) -> Array:
	var out: Array = []
	for nb in Hex.neighbors(target["cell"]):
		if nb == u["cell"] or r.has(nb):
			out.append(nb)
	return out


## Hexes this unit's shots travel at full damage: its weapon's reach (unit_range).
func range_of(u: Dictionary) -> int:
	return int(u.get("range", rule("range_full", 5)))


## Share of damage the unit's shot keeps over `dist` hexes: all of it within its weapon's
## reach, long_range_pct beyond.
func shot_mult(u: Dictionary, dist: int) -> float:
	if has_trait(u, "long_range") or int(u.get("sure_shot", 0)) > 0 or dist <= range_of(u):
		return 1.0 + rapid_pct(u, dist) / 100.0
	return rule("long_range_pct", 40) / 100.0


## Assault Ramp (decision 0078): hexes a stack on foot walks farther in a turn it begins
## next to a living machine of its side that carries the trait (the Land Raider): the
## trait's "move". Vehicles and monsters ride in nothing, and neither do troops of another
## faction who march in the same army.
func ramp_move(u: Dictionary) -> int:
	if Powers.is_big(u) or has_trait(u, "assault_ramp"):
		return 0
	for c in sides[String(u["side"])]:
		if int(c["total_hp"]) > 0 and has_trait(c, "assault_ramp") and Hex.distance(c["cell"], u["cell"]) == 1 \
				and String(u.get("faction", "")) == String(c.get("faction", "")):
			return int(trait_info("assault_ramp").get("move", 0))
	return 0


## Target Elimination (decision 0078): what a shot of the stack's own turn gains, in
## percent, at the enemy it fired at with its last shot (the unit's "focus", that enemy's
## uid): the trait's "pct". Its answering fire and its fire at a charge neither gain it
## nor change whom it has marked.
func focus_pct(u: Dictionary, target: Dictionary, ranged := true) -> int:
	if not ranged or not has_trait(u, "target_elimination") or int(u.get("focus", -1)) != int(target["uid"]):
		return 0
	return int(trait_info("target_elimination").get("pct", 0))


## Rapid fire (decision 0078): what a boltgun's shot gains at close range, in percent: the
## trait's "pct" at an enemy no farther than its "within" hexes, 0 beyond.
func rapid_pct(u: Dictionary, dist: int) -> int:
	if not has_trait(u, "rapid_fire") or dist > int(trait_info("rapid_fire").get("within", 2)):
		return 0
	return int(trait_info("rapid_fire").get("pct", 0))


## Share of damage a shot from `from_cell` keeps on its way to `target`: its weapon's
## reach, and whatever stands in the way (shot_at).
func range_mult(u: Dictionary, from_cell: Vector2i, target: Dictionary) -> float:
	return shot_at(u, from_cell, target["cell"])


## Share of damage the unit's shot keeps from one hex to another: shot_mult over the
## distance, less what the ground between them takes (cover_mult); nothing where it
## cannot see the other hex (sees), unless its weapon fires indirectly (decision 0067):
## then the shot it cannot see falls blind, at the trait's "pct" of its strength.
func shot_at(u: Dictionary, from_cell: Vector2i, to_cell: Vector2i) -> float:
	if not sees(from_cell, to_cell):
		if not has_trait(u, "indirect"):
			return 0.0
		return shot_mult(u, Hex.distance(from_cell, to_cell)) * float(trait_info("indirect").get("pct", 50)) / 100.0
	return shot_mult(u, Hex.distance(from_cell, to_cell)) * cover_mult(u, from_cell, to_cell)


## May the unit fire from one hex at another? At what it sees, and, with a weapon that
## fires indirectly ("indirect" in data/tactics.json: the Exorcist's missiles), at what
## a wreck or a ruin hides from it as well.
func aims(u: Dictionary, from_cell: Vector2i, to_cell: Vector2i) -> bool:
	return has_trait(u, "indirect") or sees(from_cell, to_cell)


## Can troops on one hex see troops on another? Not past a tall obstacle ("tall" in
## data/tactics.json: a wreck, a ruin) on the straight line between them: no shot, no
## answering fire and no warp blast flies there. Hexes next to each other always see.
func sees(from_cell: Vector2i, to_cell: Vector2i) -> bool:
	return blocker(from_cell, to_cell).x < 0


## The hex of the tall obstacle that hides one hex from the other, (-1, -1) if they see
## each other.
func blocker(from_cell: Vector2i, to_cell: Vector2i) -> Vector2i:
	if Hex.distance(from_cell, to_cell) < 2:
		return Vector2i(-1, -1)
	if not _smoke.is_empty():
		# A power's smoke (decision 0082): nobody in it shoots or is shot at, and nothing
		# is seen through it.
		if _smoke.has(from_cell):
			return from_cell
		for c in Hex.line(from_cell, to_cell):
			if _smoke.has(c):
				return c
	# A power's darkness (decision 0084): troops in it are shot at only from near.
	if not _dark.is_empty() and _dark.has(to_cell) and Hex.distance(from_cell, to_cell) > int(_dark[to_cell]):
		return to_cell
	if obstacles.is_empty():
		return Vector2i(-1, -1)
	var tall: Array = cfg().get("tall", [])
	if tall.is_empty():
		return Vector2i(-1, -1)
	var cells := Hex.line(from_cell, to_cell)
	for i in cells.size() - 1:
		if obstacles.has(cells[i]) and tall.has(obstacles[cells[i]]):
			return cells[i]
	return Vector2i(-1, -1)


## Is this hex under a power's smoke (decision 0082)?
func smoke_at(c: Vector2i) -> bool:
	return _smoke.has(c)


## The living enemies a unit sees from a hex (for one that fires indirectly: every one).
func seen_from(u: Dictionary, cell: Vector2i) -> Array:
	return living(other(String(u["side"]))).filter(func(f): return aims(u, cell, f["cell"]))


## Is there an obstacle on the straight line between two hexes (their own hexes left out)?
## Troops behind it are in cover from there.
func in_cover(from_cell: Vector2i, to_cell: Vector2i) -> bool:
	if obstacles.is_empty() or Hex.distance(from_cell, to_cell) < 2:
		return false
	var cells := Hex.line(from_cell, to_cell)
	for i in cells.size() - 1:
		if obstacles.has(cells[i]):
			return true
	return false


## Share of a shot's damage that gets past the ground between two hexes: cover_pct is
## taken off when an obstacle stands on the line. Flame weapons ("ignores_cover" in
## data/tactics.json) and a sure shot ignore it.
func cover_mult(u: Dictionary, from_cell: Vector2i, to_cell: Vector2i) -> float:
	if has_trait(u, "ignores_cover") or int(u.get("sure_shot", 0)) > 0 or not in_cover(from_cell, to_cell):
		return 1.0
	return 1.0 - rule("cover_pct", 0) / 100.0


## Share of damage the unit deals hand to hand: shooters are worse at it, and a
## charge (a blow struck after moving at least charge_min hexes) hits harder.
## Guns answer a charge (decision 0064): the share of its shot a stack of shooters fires
## at `u` as it comes in from `from_cell` to strike it hand to hand, before the blow
## lands; 0 when it does not fire. Once a round, and only troops free to shoot when the
## charger sets off: not ones an enemy already stands next to, nor ones `u` strikes
## without taking a step.
func overwatch(u: Dictionary, target: Dictionary, from_cell: Vector2i) -> float:
	var pct := rule("overwatch_pct", 0)
	if pct <= 0.0 or from_cell == u["cell"] or target["is_hero"] or not bool(target["ranged"]):
		return 0.0
	if target["total_hp"] <= 0 or target.get("overwatched", false) or engaged(target) or not Powers.may_strike_back(target):
		return 0.0
	if has_trait(target, "ignores_cover"):
		pct = maxf(pct, rule("overwatch_flame_pct", pct))
	return pct / 100.0


## Shock Assault (decision 0068): what a blow gains against an enemy that stands on an
## objective or next to one, for troops with the trait "shock_assault" (1.0 for the rest).
func shock_mult(u: Dictionary, struck_cell: Vector2i) -> float:
	if not has_trait(u, "shock_assault") or not near_objective(struck_cell):
		return 1.0
	return 1.0 + float(trait_info("shock_assault").get("pct", 0)) / 100.0


func near_objective(cell: Vector2i) -> bool:
	if objectives.has(cell):
		return true
	for nb in Hex.neighbors(cell):
		if objectives.has(nb):
			return true
	return false


## Impetuous Fervour (decision 0080): what every attack of troops with the trait (the
## Novitiates) gains, in percent: the trait's "pct" always, its "near_pct" instead
## against an enemy that stands on an objective or next to one. Their blows back too.
func fervour_pct(u: Dictionary, struck_cell: Vector2i) -> int:
	if u["is_hero"] or not has_trait(u, "impetuous_fervour"):
		return 0
	var info := trait_info("impetuous_fervour")
	return int(info.get("near_pct", 0)) if near_objective(struck_cell) else int(info.get("pct", 0))


func fervour_mult(u: Dictionary, struck_cell: Vector2i) -> float:
	return 1.0 + fervour_pct(u, struck_cell) / 100.0


## Storm of Retribution (decision 0080): what the stack's shots and blows gain, in
## percent, against `target`: the unit's "storm_pct" where the target has destroyed a
## stack or the hero of this unit's faction in this battle (the target's "felled").
func storm_pct(u: Dictionary, target: Dictionary) -> int:
	if int(u.get("storm_pct", 0)) <= 0 or target["side"] == u["side"]:
		return 0
	return int(u["storm_pct"]) if (target.get("felled", []) as Array).has(String(u.get("faction", ""))) else 0


## Has `c` destroyed a stack that living troops of the other side would avenge with a
## Storm of Retribution? For the screen's mark.
func marked_for_retribution(c: Dictionary) -> bool:
	if c["total_hp"] <= 0 or (c.get("felled", []) as Array).is_empty():
		return false
	for u in sides[other(String(c["side"]))]:
		if u["total_hp"] > 0 and storm_pct(u, c) > 0:
			return true
	return false


## Who destroyed whom: a stack or a hero that falls to an enemy's shot, blow or power
## leaves its faction on its destroyer's "felled" list, once.
func _note_kill(killer: Dictionary, victim: Dictionary) -> void:
	if victim["total_hp"] > 0 or killer["side"] == victim["side"] or victim.get("avenged", false):
		return
	victim["avenged"] = true
	var who := String(victim.get("faction", ""))
	if who == "":
		return
	var list: Array = killer.get("felled", [])
	if not list.has(who):
		list.append(who)
	killer["felled"] = list


## For the Chapter! (decision 0068): the share of a shot that the troops of `t` felled
## by a shot would fire at `at_cell` as they fall ("last_shot" in data/tactics.json);
## 0.0 for everyone else, for a stack that may not strike back, and at what it cannot see.
func fallen_shot(t: Dictionary, from_cell: Vector2i, at_cell: Vector2i) -> float:
	if not has_trait(t, "last_shot") or not bool(t["ranged"]) or not Powers.may_strike_back(t):
		return 0.0
	return shot_at(t, from_cell, at_cell)


## The felled troops who fire: the trait's "pct" of them, as a stack of their own.
func _fallen_of(t: Dictionary, slain: int) -> Dictionary:
	var g := t.duplicate()
	g["count"] = maxi(1, int(round(slain * float(trait_info("last_shot").get("pct", 0)) / 100.0)))
	return g


func _fallen_span(t: Dictionary, u: Dictionary, slain: int, mult: float) -> Dictionary:
	if slain <= 0 or mult <= 0.0:
		return {"min": 0, "max": 0}
	return _span(_fallen_of(t, slain), u, mult, true)


## Dark pacts (decision 0069): the percent a pact adds to a blow of the stack's own turn
## ("dark_pact" in data/tactics.json: the troops of Chaos); 0 for everyone else. The
## Possessed's first pact of a battle is worth their "unholy_bloodshed" instead.
## A Defiler's is worth its "daemonforge" (decision 0081), and a pact made within reach
## of a Helbrute adds its Dark Ascension on top (ascension_pct); `cell` is the hex the
## blow is struck from, the unit's own when none is given.
func pact_pct(u: Dictionary, cell := NOWHERE) -> int:
	if u["total_hp"] <= 0 or not has_trait(u, "dark_pact"):
		return 0
	var pct := int(trait_info("dark_pact").get("pct", 0))
	if has_trait(u, "unholy_bloodshed") and not u.get("bloodshed", false):
		pct = maxi(pct, int(trait_info("unholy_bloodshed").get("pct", 0)))
	if has_trait(u, "daemonforge"):
		pct = maxi(pct, int(trait_info("daemonforge").get("pct", 0)))
	return pct + ascension_pct(u, cell)


## Dark Ascension (decision 0081): the percent a dark pact adds on top when it is made
## within the trait's "reach" hexes of a living stack of the same side with the trait
## "dark_ascension" (the Helbrute, its own pacts too); `cell` is where the pact's maker
## would stand, its own hex when none is given. 0 for a unit that makes no pacts.
func ascension_pct(u: Dictionary, cell := NOWHERE) -> int:
	if u["total_hp"] <= 0 or not has_trait(u, "dark_pact"):
		return 0
	var at: Vector2i = u["cell"] if cell == NOWHERE else cell
	var info := trait_info("dark_ascension")
	for h in sides[u["side"]]:
		if h["total_hp"] <= 0 or h["is_hero"] or not has_trait(h, "dark_ascension"):
			continue
		if h == u or Hex.distance(at, h["cell"]) <= int(info.get("reach", 0)):
			return int(info.get("pct", 0))
	return 0


## Terrifying Assault (decision 0081): what the blow back of an enemy is multiplied by
## when a stack with the trait (the Raptors) strikes it hand to hand: the trait's "pct"
## less. 1 for a shot and for everyone else.
func terror_mult(u: Dictionary, ranged: bool) -> float:
	if ranged or u["is_hero"] or not has_trait(u, "terrifying_assault"):
		return 1.0
	return maxf(0.0, 1.0 - float(trait_info("terrifying_assault").get("pct", 0)) / 100.0)


## Wisdom of the Ancients (decision 0081): the damage in percent a unit standing on
## `cell` would deal more for a living stack of its side and its faction with the trait
## "wisdom_of_the_ancients" (the Dreadnought) within the trait's "reach" hexes: troops on
## foot and their hero, never a vehicle or a monster. Kept on the unit as "wisdom_pct"
## (_refresh_auras), which AutoResolver.special_pct counts.
func wisdom_at(u: Dictionary, cell: Vector2i) -> int:
	if Powers.is_big(u):
		return 0
	var info := trait_info("wisdom_of_the_ancients")
	for h in sides[u["side"]]:
		if h == u or h["total_hp"] <= 0 or h["is_hero"] or not has_trait(h, "wisdom_of_the_ancients"):
			continue
		if String(h.get("faction", "")) == String(u.get("faction", "")) and Hex.distance(cell, h["cell"]) <= int(info.get("reach", 0)):
			return int(info.get("pct", 0))
	return 0


## Chance for Glory (decisions 0069 and 0073): once a battle the Chaos Lord may take his
## chance on his own turn ("chance_for_glory" in data/tactics.json "hero_traits"; the
## order {"type": "glory"}, which keeps his turn). Until the round ends every blow he
## strikes hand to hand, the ones he answers with too, deals the trait's "pct" more (the
## unit's "glory_pct"). "" if the unit whose turn it is may take it now, else why not.
func glory_problem(u: Dictionary) -> String:
	if u.is_empty() or not has_trait(u, "chance_for_glory"):
		return "Only a Chaos Lord takes a Chance for Glory."
	if u.get("gloried", false):
		return "The chance has been taken in this battle."
	return ""


## What a blow hand to hand of this unit is multiplied by while its Chance for Glory is on.
func glory_mult(u: Dictionary) -> float:
	return 1.0 + int(u.get("glory_pct", 0)) / 100.0


func _take_glory(u: Dictionary) -> void:
	u["gloried"] = true
	u["glory_pct"] = int(trait_info("chance_for_glory").get("pct", 0))
	log_lines.append("%s takes the chance for glory." % u["name"])
	events.append({"t": "glory", "side": u["side"], "from": u["index"], "pct": int(u["glory_pct"])})


## The round is over, and the chance with it.
func _end_glory() -> void:
	for c in units:
		c.erase("glory_pct")


## How often in 100 the warp takes its toll when this stack makes a dark pact: the
## trait's "fail_pct". Troops with the trait "chaos_icon" (decision 0077: the Chaos Space
## Marines) take the pact's test again when it fails, as on the tabletop, so the warp
## takes its toll only when both fail: fail_pct times fail_pct in 100 times 100.
func pact_fail(u: Dictionary) -> int:
	var fail := int(trait_info("dark_pact").get("fail_pct", 0))
	if has_trait(u, "chaos_icon") and bool(trait_info("chaos_icon").get("reroll", false)):
		fail = int(round(fail * fail / 100.0))
	return fail


## The health the warp takes from the stack when the pact's test fails: the trait's
## "toll_pct" of what it has, never the last of it.
func pact_toll(u: Dictionary) -> int:
	var hp := int(u["total_hp"])
	var toll := int(round(hp * float(trait_info("dark_pact").get("toll_pct", 0)) / 100.0))
	return clampi(toll, mini(1, maxi(0, hp - 1)), maxi(0, hp - 1))


## The stack makes its pact before it shoots or strikes: the warp may take its toll
## first (a "tick" event marked "pact"); returns what the blow is multiplied by.
func _make_pact(u: Dictionary) -> float:
	var pct := pact_pct(u)
	if pct <= 0:
		return 1.0
	var info := trait_info("dark_pact")
	if has_trait(u, "unholy_bloodshed") and not u.get("bloodshed", false):
		u["bloodshed"] = true
		if pct > int(info.get("pct", 0)):
			log_lines.append("Unholy Bloodshed: the %s give themselves to the pact." % u["name"])
	var toll := pact_toll(u)
	if toll > 0 and _rng.randi_range(1, 100) <= pact_fail(u):
		var slain := _auto._apply_damage(u, toll)
		var text := "The %s make a dark pact, and the warp takes its due: %d%s" % [u["name"], toll, _slain_text(slain, u)]
		log_lines.append(text)
		events.append({"t": "tick", "text": text, "pact": {"side": u["side"], "slot": u["index"]}, "targets": [
			{"side": u["side"], "slot": u["index"], "dmg": toll, "healed": 0, "slain": slain, "raised": 0,
			"left": u["count"] if u["total_hp"] > 0 else 0, "hp": maxi(0, u["total_hp"]), "hp_max": u["start_hp"], "why": "pact"}]})
	else:
		log_lines.append("The %s make a dark pact." % u["name"])
	return 1.0 + pct / 100.0


## Hexes a stack has to cover before its blow is a charge: the rule "charge_min", or the
## trait's "run" for troops with "full_throttle" (decision 0079: the Stormboyz, whose
## every leap ends in one).
func charge_run(u: Dictionary) -> int:
	var need := int(rule("charge_min", 3))
	if has_trait(u, "full_throttle"):
		need = mini(need, int(trait_info("full_throttle").get("run", need)))
	return need


## Is a blow after `moved` hexes a charge only because the stack goes full throttle: too
## short a run for anyone else?
func throttle(u: Dictionary, moved: int) -> bool:
	return has_trait(u, "full_throttle") and moved >= charge_run(u) and moved < int(rule("charge_min", 3))


## Piston-driven Brutality (decision 0079): what the machines of a stack with the trait
## "piston_brutality" (the Deff Dread) ram home on a charge, before the blow and whatever
## the armour: [least, most], the trait's "damage" for each machine. [0, 0] without a
## charge of `moved` hexes.
func pistons(u: Dictionary, moved: int) -> Array:
	if not has_trait(u, "piston_brutality") or moved < charge_run(u) or int(u["total_hp"]) <= 0:
		return [0, 0]
	var d: Array = trait_info("piston_brutality").get("damage", [0, 0])
	return [int(d[0]) * int(u["count"]), int(d[1]) * int(u["count"])]


## Shooty Power Trip (decision 0079): the health the Killa Kans' own guns take from the
## stack when the die falls badly: the trait's "toll_pct" of what it has, never the
## last of it.
func trip_toll(u: Dictionary) -> int:
	var hp := int(u["total_hp"])
	var toll := int(round(hp * float(trait_info("shooty_power_trip").get("toll_pct", 0)) / 100.0))
	return clampi(toll, mini(1, maxi(0, hp - 1)), maxi(0, hp - 1))


## The die of a Shooty Power Trip, rolled as the stack fires on its own turn: of six
## faces the trait's "harm" wound the stack (a "tick" event marked "trip"), its "more"
## give the shot "more_pct" and the rest "pct". Returns what the shot is multiplied by.
func _power_trip(u: Dictionary) -> float:
	var info := trait_info("shooty_power_trip")
	var face := _rng.randi_range(1, 6)
	if face <= int(info.get("harm", 0)):
		var toll := trip_toll(u)
		var slain := _auto._apply_damage(u, toll) if toll > 0 else 0
		var text := "The %s' guns kick back at them: %d%s" % [u["name"], toll, _slain_text(slain, u)]
		log_lines.append(text)
		events.append({"t": "tick", "text": text, "trip": {"side": u["side"], "slot": u["index"]}, "targets": [
			{"side": u["side"], "slot": u["index"], "dmg": toll, "healed": 0, "slain": slain, "raised": 0,
			"left": u["count"] if u["total_hp"] > 0 else 0, "hp": maxi(0, u["total_hp"]), "hp_max": u["start_hp"], "why": "trip"}]})
		return 1.0
	if face > 6 - int(info.get("more", 0)):
		return 1.0 + int(info.get("more_pct", 0)) / 100.0
	return 1.0 + int(info.get("pct", 0)) / 100.0


func melee_mult(u: Dictionary, moved := 0) -> float:
	var m := 1.0
	if bool(u["ranged"]) and not has_trait(u, "normal_melee"):
		m = rule("shooter_melee_pct", 50) / 100.0
	var charge := rule("charge_pct", 0) + float(u.get("charge_pct", 0))
	if moved >= charge_run(u) and charge > 0.0:
		m *= 1.0 + charge / 100.0
	return m * waaagh_mult(u) * glory_mult(u)


## The Waaagh! (decision 0070): once a battle a side may call it on the turn of one of
## its stacks that carry the trait "waaagh" (the Orks). Until the round ends every such
## stack moves the trait's "move" hexes farther, strikes "pct" harder hand to hand (its
## blows back too); troops with "krumpin_time" also take that trait's "ward_pct" less
## damage. Is the side's on this round?
func waaagh_on(side_key: String) -> bool:
	return round_no > 0 and int(_waaagh[side_key]) == round_no


## Has the side called its Waaagh! in this battle?
func waaagh_called(side_key: String) -> bool:
	return int(_waaagh[side_key]) > 0


## "" if the unit whose turn it is may call its side's Waaagh! now, else why not.
func waaagh_problem(u: Dictionary) -> String:
	if u.is_empty() or not has_trait(u, "waaagh"):
		return "Only the Orks call a Waaagh!"
	if waaagh_called(String(u["side"])):
		return "The Waaagh! has been called in this battle."
	return ""


## What the Waaagh! gives this unit while it is on: {"move", "pct", "ward"}. The Warboss
## strikes by "da_biggest" (Da Biggest and da Best), Meganobz are warded by
## "krumpin_time". Zeros for a unit without the trait.
func waaagh_gift(u: Dictionary) -> Dictionary:
	if not has_trait(u, "waaagh"):
		return {"move": 0, "pct": 0, "ward": 0}
	var info := trait_info("waaagh")
	var pct := int(info.get("pct", 0))
	if has_trait(u, "da_biggest"):
		pct = maxi(pct, int(trait_info("da_biggest").get("pct", 0)))
	var ward := int(info.get("ward_pct", 0))
	if has_trait(u, "krumpin_time"):
		ward = maxi(ward, int(trait_info("krumpin_time").get("ward_pct", 0)))
	return {"move": int(info.get("move", 0)), "pct": pct, "ward": ward}


## What a blow hand to hand of this unit is multiplied by while its Waaagh! is on.
func waaagh_mult(u: Dictionary) -> float:
	return 1.0 + int(u.get("waaagh_pct", 0)) / 100.0


func _call_waaagh(u: Dictionary) -> void:
	var side := String(u["side"])
	_waaagh[side] = round_no
	var slots: Array = []
	for c in sides[side]:
		if c["total_hp"] <= 0 or not has_trait(c, "waaagh"):
			continue
		var gift := waaagh_gift(c)
		c["waaagh"] = gift
		c["waaagh_pct"] = int(gift["pct"])
		c["move"] = int(c["move"]) + int(gift["move"])
		c["field_ward_pct"] = int(c.get("field_ward_pct", 0)) + int(gift["ward"])
		slots.append(c["index"])
	log_lines.append("%s %s the Waaagh!" % [_label(u), "calls" if u["is_hero"] or int(u["count"]) == 1 else "call"])
	events.append({"t": "waaagh", "side": side, "from": u["index"], "slots": slots})


## The round is over, and the Waaagh! with it.
func _end_waaagh() -> void:
	for c in units:
		if not c.has("waaagh"):
			continue
		var gift: Dictionary = c["waaagh"]
		c["move"] = maxi(1, int(c["move"]) - int(gift["move"]))
		c["field_ward_pct"] = int(c.get("field_ward_pct", 0)) - int(gift["ward"])
		c.erase("waaagh")
		c.erase("waaagh_pct")


## The Oath of Moment (decision 0071): once a round, on the turn of one of its stacks
## that carry the trait "oath_of_moment" (the Space Marines and their heroes), a side may
## swear it against one living enemy unit. Until the round ends every such stack deals
## the trait's "pct" more damage to that enemy with its shots and its blows, the ones it
## answers with too (the unit's "oath_pct", the enemy's "sworn", AutoResolver.special_pct).
## Has the side sworn its oath this round?
func oath_sworn(side_key: String) -> bool:
	return round_no > 0 and int(_oath[side_key]) == round_no


## The living enemy the side's oath is sworn against this round, {} if none.
func oath_target(side_key: String) -> Dictionary:
	if not oath_sworn(side_key):
		return {}
	for c in sides[other(side_key)]:
		if c["total_hp"] > 0 and c.get("sworn", false):
			return c
	return {}


## "" if the unit whose turn it is may swear its side's Oath of Moment now (against
## `target`, when one is given), else why not.
func oath_problem(u: Dictionary, target: Dictionary = {}) -> String:
	if u.is_empty() or not has_trait(u, "oath_of_moment"):
		return "Only the Space Marines swear an Oath of Moment."
	if oath_sworn(String(u["side"])):
		return "The Oath of Moment has been sworn this round."
	if not target.is_empty() and (target["side"] == u["side"] or target["total_hp"] <= 0):
		return "An oath is sworn against a living enemy."
	return ""


## What a shot or a blow of `u` at `target` gains from its side's oath, in percent.
func oath_pct(u: Dictionary, target: Dictionary) -> int:
	if target.get("sworn", false) and target["side"] != u["side"]:
		return int(u.get("oath_pct", 0))
	return 0


func _swear_oath(u: Dictionary, target: Dictionary) -> void:
	var side := String(u["side"])
	_oath[side] = round_no
	target["sworn"] = true
	log_lines.append("%s %s an Oath of Moment against %s." % [_label(u), "swears" if u["is_hero"] or int(u["count"]) == 1 else "swear", _label(target)])
	events.append({"t": "oath", "side": side, "from": u["index"], "to_side": target["side"], "to": target["index"]})


## The round is over, and its oaths with it.
func _end_oaths() -> void:
	for c in units:
		c.erase("sworn")


## Miracle dice (decision 0072; "miracle_dice" in data/tactics.json: the troops of the
## Adepta Sororitas and, through "hero_traits", their heroes): how many `side_key` holds.
func miracle_dice(side_key: String) -> int:
	return int(_miracles.get(side_key, 0))


## "" if the unit whose turn it is may spend one of its side's Miracle dice on its shot
## or its blow now, else why not.
func miracle_problem(u: Dictionary) -> String:
	if u.is_empty() or u["total_hp"] <= 0 or not has_trait(u, "miracle_dice"):
		return "Only the Adepta Sororitas are granted miracles."
	if miracle_dice(String(u["side"])) <= 0:
		return "No Miracle die is left."
	return ""


## The unit as it strikes with a Miracle die: no roll is made, every one of its troops
## deals the most its weapon can, and the trait's "pct" more.
func _blessed(u: Dictionary) -> Dictionary:
	var sure := u.duplicate()
	var top: float = float(u["damage"][1])
	sure["damage"] = [top, top]
	sure["dmg_pct"] = int(u.get("dmg_pct", 0)) + int(trait_info("miracle_dice").get("pct", 0))
	return sure


## A side that carries the trait gains Miracle dice ("why" says for what: "round" as a
## round begins, "fallen" for a stack of its own that was destroyed), up to the trait's
## "keep"; told as a "miracle" event.
func _grant_miracles(side_key: String, n: int, why: String, slot := -2) -> void:
	var keep := int(trait_info("miracle_dice").get("keep", 6))
	var got := mini(n, keep - miracle_dice(side_key))
	if got <= 0:
		return
	_miracles[side_key] = miracle_dice(side_key) + got
	if why == "fallen":
		log_lines.append("  A Miracle die for the fallen: the %s holds %d." % [side_key, miracle_dice(side_key)])
	var e := {"t": "miracle", "side": side_key, "got": got, "dice": miracle_dice(side_key), "why": why}
	if slot != -2:
		e["slot"] = slot
	events.append(e)


## Whether a living unit of `side_key` could still spend a Miracle die.
func _keeps_faith(side_key: String) -> bool:
	for c in sides[side_key]:
		if c["total_hp"] > 0 and has_trait(c, "miracle_dice"):
			return true
	return false


## A round begins: each side that still has someone to be granted a miracle gains the
## trait's "per_round" dice (none as the data stands: decision 0072 says what was measured).
func _miracles_of_the_round() -> void:
	var n := int(trait_info("miracle_dice").get("per_round", 0))
	for side_key in ["attacker", "defender"]:
		if n > 0 and _keeps_faith(side_key):
			_grant_miracles(side_key, n, "round")


## The fallen are counted: a stack of troops that carried the trait and was destroyed
## leaves its side the trait's "per_fallen" dice, once, while someone lives to spend them.
func _miracles_for_the_fallen() -> void:
	var n := int(trait_info("miracle_dice").get("per_fallen", 0))
	for c in units:
		if c["total_hp"] > 0 or c["is_hero"] or c.get("mourned", false) or not has_trait(c, "miracle_dice"):
			continue
		c["mourned"] = true
		if n > 0 and _keeps_faith(String(c["side"])):
			_grant_miracles(String(c["side"]), n, "fallen", int(c["index"]))


## Could `target` strike back at `u` for this attack? Melee draws a blow from anyone;
## a shot only draws return fire from a shooter free to shoot. Once per round. Only a
## stack the blow leaves standing strikes back (decision 0052): one it destroys does
## not, unless its lore says so (martyr_ready). `from_cell` is where `u` would fire from
## (a forecast's): a shooter is pinned or free as the field stands once `u` is there.
func will_retaliate(u: Dictionary, target: Dictionary, ranged: bool, from_cell := NOWHERE) -> bool:
	if target["retaliated"] or target["total_hp"] <= 0 or not Powers.may_strike_back(target):
		return false
	if not ranged:
		return true
	if from_cell == NOWHERE:
		return can_shoot(target)
	return bool(target["ranged"]) and not engaged_after(target, u, from_cell)


## Will a Sister's stack destroyed now still strike its last blow? Once a battle for each
## side ("martyr" in data/tactics.json; the tabletop's Spirit of the Martyr, decision 0052).
func martyr_ready(target: Dictionary) -> bool:
	return has_trait(target, "martyr") and not _martyred.get(String(target["side"]), false)


## What an attack is expected to do, for tooltips and the AI:
## {"min", "max", "slain_min", "slain_max", "mult", "cover": bool (a shot through cover),
## "hidden": bool (a shot at an enemy out of sight, which does nothing),
## "aura": the percent its hero's aura adds where it would strike from, "aura_lost": bool
## (it stands in the aura now and would strike from beyond it), "aura_name",
## "back": bool, "back_min", "back_max", "shock": the percent Shock Assault adds to the blow,
## "fallen": bool, "fallen_min", "fallen_max" (For the Chapter!: what the troops the shot
## fells fire as they fall, where no ordinary answer comes), "rapid": the percent Rapid
## fire adds to a shot at close range (it is inside "mult"), "focus": the percent Target
## Elimination adds at the enemy the stack fired at last, "pact": the percent a dark
## pact adds (0 without one), "pact_fail": the chance in 100 that the warp takes its toll
## first, "pact_toll", "pact_slain": the health and the troops it would take; "min" is
## then the blow of the stack the toll has thinned, "miracle": bool (a Miracle die is
## spent on it: no roll, so "min" equals "max"), "trip", "trip_more", "trip_toll" (a
## Shooty Power Trip: what the die may add to the shot in percent and the health it may
## take first; "min" is the shot of the stack it wounded, "max" the luckiest die),
## "pistons": [least, most] that Piston-driven Brutality rams home on a charge (inside
## "min" and "max"), "throttle": bool (the blow is a charge only by Full Throttle)}.
## `from_cell` is where the attacker would stand; `pact` forecasts the blow with a dark
## pact (decision 0069), `miracle` with a Miracle die if its side holds one (decision 0072).
func forecast(u: Dictionary, target: Dictionary, ranged: bool, from_cell: Vector2i, pact := false, miracle := false) -> Dictionary:
	var mult := range_mult(u, from_cell, target) if ranged else melee_mult(u, _steps(u, from_cell))
	# Guns answer a charge: what the charger loses on the way in strikes no blow.
	var ow := 0.0 if ranged else overwatch(u, target, from_cell)
	var ow_span := {"min": 0, "max": 0}
	var striker := u
	var aura := aura_at(u, from_cell)
	var ward := aura_ward(u, from_cell)
	var wisdom := wisdom_at(u, from_cell)
	if aura != int(u.get("aura_pct", 0)) or ward != int(u.get("aura_ward_pct", 0)) or wisdom != int(u.get("wisdom_pct", 0)):
		# It would strike from where its hero's aura reaches it, or from beyond it, and
		# takes what comes back there: with the aura's ward or without it.
		striker = u.duplicate()
		striker["aura_pct"] = aura
		striker["aura_ward_pct"] = ward
		striker["wisdom_pct"] = wisdom
	var struck := striker   # the unit as it would stand on from_cell, for what it takes there
	if ow > 0.0:
		ow_span = _span(target, struck, ow, true)
		# A copy takes the middle of that fire as the charger would: a shield soaks it
		# first and a reprieve keeps a hero standing (Powers.take).
		striker = striker.duplicate()
		Powers.take(striker, (int(ow_span["min"]) + int(ow_span["max"])) / 2)
	var shock := 1.0 if ranged else shock_mult(u, target["cell"])
	# A Miracle die: the blow is forecast without a roll, at the most the weapon can deal.
	var blessed: bool = miracle and miracle_problem(u) == "" and int(striker["total_hp"]) > 0
	if blessed:
		striker = _blessed(striker)
	var sworn := pact_pct(u, from_cell) if pact and striker["total_hp"] > 0 else 0
	var pm := 1.0 + sworn / 100.0
	var focus := focus_pct(u, target, ranged)
	pm *= 1.0 + focus / 100.0
	var fervour := fervour_pct(u, target["cell"])
	pm *= 1.0 + fervour / 100.0
	var out := _span(striker, target, mult * shock * pm, ranged) if striker["total_hp"] > 0 else {"min": 0, "max": 0, "slain_min": 0, "slain_max": 0}
	out["focus"] = focus
	out["fervour"] = fervour
	out["fervour_near"] = fervour > 0 and near_objective(target["cell"])
	out["storm"] = storm_pct(u, target)
	out["rapid"] = rapid_pct(u, Hex.distance(from_cell, target["cell"])) if ranged and mult > 0.0 else 0
	out["pact"] = sworn
	out["ascension"] = ascension_pct(u, from_cell) if sworn > 0 else 0
	out["pact_fail"] = pact_fail(u) if sworn > 0 else 0
	out["pact_toll"] = pact_toll(striker) if sworn > 0 else 0
	out["pact_slain"] = 0
	out["glory"] = 0 if ranged else int(u.get("glory_pct", 0))
	out["waaagh"] = 0 if ranged else int(u.get("waaagh_pct", 0))
	out["big_game"] = int(u.get("big_game_pct", 0)) if Powers.is_big(target) else 0
	out["oath"] = oath_pct(u, target)
	out["miracle"] = blessed
	if int(out["pact_toll"]) > 0:
		# At the worst the warp takes its toll first, and the thinned stack strikes.
		var paid := striker.duplicate()
		out["pact_slain"] = Powers.take(paid, int(out["pact_toll"]))
		var low := _span(paid, target, mult * shock * pm, ranged)
		out["min"] = low["min"]
		out["slain_min"] = low["slain_min"]
	# A Shooty Power Trip (decision 0079): at the worst the guns wound the stack first and
	# the shot gains nothing, at the best it gains the trait's "more_pct".
	out["trip"] = 0
	out["trip_more"] = 0
	out["trip_toll"] = 0
	if ranged and has_trait(u, "shooty_power_trip") and striker["total_hp"] > 0 and mult > 0.0:
		var ti := trait_info("shooty_power_trip")
		out["trip"] = int(ti.get("pct", 0))
		out["trip_more"] = int(ti.get("more_pct", 0))
		if int(ti.get("more", 0)) > 0 or int(ti.get("harm", 0)) < 6:
			var top := maxi(int(out["trip_more"]) if int(ti.get("more", 0)) > 0 else 0, int(out["trip"]) if int(ti.get("harm", 0)) + int(ti.get("more", 0)) < 6 else 0)
			var high := _span(striker, target, mult * shock * pm * (1.0 + top / 100.0), true)
			out["max"] = high["max"]
			out["slain_max"] = high["slain_max"]
		if int(ti.get("harm", 0)) > 0:
			out["trip_toll"] = trip_toll(striker)
			var hurt := striker.duplicate()
			Powers.take(hurt, int(out["trip_toll"]))
			var least := _span(hurt, target, mult * shock * pm, true)
			out["min"] = least["min"]
			out["slain_min"] = least["slain_min"]
		else:
			var base_pct := int(out["trip"]) if int(ti.get("harm", 0)) + int(ti.get("more", 0)) < 6 else int(out["trip_more"])
			var least2 := _span(striker, target, mult * shock * pm * (1.0 + base_pct / 100.0), true)
			out["min"] = least2["min"]
			out["slain_min"] = least2["slain_min"]
	# Piston-driven Brutality (decision 0079): what the machines ram home on a charge.
	var ram: Array = [0, 0] if ranged or striker["total_hp"] <= 0 else pistons(striker, _steps(u, from_cell))
	out["pistons"] = ram
	out["throttle"] = not ranged and throttle(u, _steps(u, from_cell))
	if int(ram[1]) > 0:
		out["min"] = int(out["min"]) + int(ram[0])
		out["max"] = int(out["max"]) + int(ram[1])
		out["slain_min"] = _slain_by(target, int(out["min"]))
		out["slain_max"] = _slain_by(target, int(out["max"]))
	out["mult"] = mult
	out["shock"] = int(round((shock - 1.0) * 100.0))
	out["aura"] = aura
	out["aura_lost"] = aura == 0 and int(u.get("aura_pct", 0)) > 0
	out["ward"] = ward
	out["ward_lost"] = ward == 0 and int(u.get("aura_ward_pct", 0)) > 0
	out["wisdom"] = wisdom
	out["wisdom_lost"] = wisdom == 0 and int(u.get("wisdom_pct", 0)) > 0
	out["terror"] = 0
	out["aura_name"] = String(aura_hero(String(u["side"])).get("aura", {}).get("name", ""))
	out["overwatch"] = ow > 0.0
	out["ow_min"] = int(ow_span["min"])
	out["ow_max"] = int(ow_span["max"])
	out["cover"] = ranged and cover_mult(u, from_cell, target["cell"]) < 1.0
	out["hidden"] = ranged and not aims(u, from_cell, target["cell"])
	out["indirect"] = ranged and not out["hidden"] and not sees(from_cell, target["cell"])
	out["back"] = will_retaliate(u, target, ranged, from_cell)
	out["back_min"] = 0
	out["back_max"] = 0
	if out["back"]:
		var bm := melee_mult(target) * shock_mult(target, from_cell)
		if ranged:
			bm = shot_at(target, target["cell"], from_cell)   # the answer flies by its own weapon's reach, through the same cover
		bm *= fervour_mult(target, from_cell)
		var terror := terror_mult(u, ranged)
		bm *= terror
		out["terror"] = int(round((1.0 - terror) * 100.0))
		var b := _span(target, struck, bm, ranged)
		# Only a stack the blow leaves standing strikes back, with its strength from before
		# the blow; one it destroys strikes nothing, unless it strikes its martyr's last blow.
		var last := martyr_ready(target) or (not ranged and int(target.get("last_blow", 0)) > 0)
		var stands_min := not _fells(target, int(out["max"]))
		var stands_max := not _fells(target, int(out["min"]))
		# A first strike in close combat lands before the blow, whatever the blow does.
		var first := not ranged and int(target.get("first_strike", 0)) > 0
		out["back_max"] = int(b["max"]) if stands_max or last or first else 0
		out["back_min"] = int(b["min"]) if stands_min or last or first else 0
		out["back"] = int(out["back_max"]) > 0
		out["martyr"] = last and not stands_min and not first
	# For the Chapter!: where no ordinary answer comes, the troops the shot fells fire.
	out["fallen_min"] = 0
	out["fallen_max"] = 0
	if ranged and not out["hidden"]:
		var fm := fallen_shot(target, target["cell"], from_cell)
		if fm > 0.0:
			var answers := will_retaliate(u, target, true, from_cell)
			if not answers or _fells(target, int(out["max"])):
				out["fallen_max"] = int(_fallen_span(target, struck, int(out["slain_max"]), fm)["max"])
			if not answers or _fells(target, int(out["min"])):
				out["fallen_min"] = int(_fallen_span(target, struck, int(out["slain_min"]), fm)["min"])
	out["fallen"] = int(out["fallen_max"]) > 0
	return out


func _span(u: Dictionary, target: Dictionary, mult: float, mult_is_shot := false) -> Dictionary:
	if mult <= 0.0:
		return {"min": 0, "max": 0, "slain_min": 0, "slain_max": 0}   # a shot at troops out of sight
	# The same factors as AutoResolver._roll_damage, without the dice.
	var ratio := AutoResolver.damage_multiplier(int(u["attack"]), AutoResolver.defense_against(u, _defense_of(target)))
	ratio *= maxf(0.1, (100 + int(u.get("dmg_pct", 0)) + AutoResolver.special_pct(u, round_no, target)) / 100.0) * Powers.taken_multiplier(target, 1 if mult_is_shot else 0)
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


## How many of `target` a blow of `dmg` fells: its shield soaks the blow first, as
## Powers.take does.
func _slain_by(target: Dictionary, dmg: int) -> int:
	var left := maxi(0, int(target["total_hp"]) - _past_shield(target, dmg))
	return int(target["count"]) - int(ceil(float(left) / float(target["hp_each"])))


func _past_shield(target: Dictionary, dmg: int) -> int:
	return maxi(0, dmg - maxi(0, int(target.get("shield", 0))))


## Would a blow of `dmg` destroy the stack, shield and all?
func _fells(target: Dictionary, dmg: int) -> bool:
	return _past_shield(target, dmg) >= int(target["total_hp"])


func _defense_of(target: Dictionary) -> int:
	var d: int = target["defense"]
	if target.get("defending", false):
		d += maxi(1, int(ceil(d * rule("defend_pct", 30) / 100.0)))
	return d


## A power switched off on the hero screen is held back "in battles that are fought out
## for you", not from the player: on the battlefield the hero has every power, and the
## battle AI leaves the held ones alone (BattleAI._paid_power).
func _bring_held_back(u: Dictionary, hero) -> void:
	u["held_back"] = []
	if hero == null or not u.has("powers"):
		return
	var all: Array = Powers.usable(hero, "battle")
	u["held_back"] = all.filter(func(id): return not u["powers"].has(id))
	u["powers"] = all


## Hero powers the unit could use on its turn, the free warp blast first:
## [{"id", "name", "text", "kind": "blast" | "buff" | "curse" | "heal",
##   "target": "enemy" | "enemies" | "ally" | "allies" | "self",
##   "cost": int, "points": String (what the cost is paid in), "why": String, "held": bool}].
## "why" is "" if it can be cast now, else the reason (no points left, used up,
## nothing to work on). "held": the player holds it back from the officers. The powers
## themselves are the spell rules' (Powers).
func abilities(u: Dictionary) -> Array:
	var out: Array = []
	if not u.get("is_hero", false) or u["total_hp"] <= 0:
		return out
	if int(u.get("psy", 0)) > 0:
		out.append({"id": WARP_BLAST, "name": "Warp blast", "kind": "blast", "target": "enemy", "cost": 0, "points": "", "held": false,
			"why": "Already unleashed this round." if u["blasted"] else ("" if not seen_from(u, u["cell"]).is_empty() else "No enemy in sight."),
			"text": "Unleash the warp on one enemy: %d damage that ignores armour and draws no blow in return. Heroes take half. Free once a round, and the hero still has its turn." % int(u["psy"])})
	if int(u.get("tend", 0)) > 0:
		var hexes := int(rule("tend_reach", 0))
		out.append({"id": TEND, "name": "Tend the wounded", "kind": "heal", "target": "ally", "cost": 0, "points": "", "held": false,
			"why": "Already tended this round." if u["tended"] else ("" if not tend_targets(u, u["cell"]).is_empty() else "No wounded troops within %d hexes." % hexes),
			"text": "Tend one stack of your troops within %d hexes: up to %d health back, and its fallen stand up again as far as that reaches. Free once a round, and the hero still has its turn." % [hexes, int(u["tend"])]})
	var own: Array = sides[u["side"]]
	var foes: Array = sides[other(String(u["side"]))]
	for id in u.get("powers", []):
		var p: Dictionary = GameData.powers[id]
		var why := Powers.can_cast(u, id)
		if why == "" and (power_targets(u, id) if Powers.field_only(id) else Powers.targets(id, u, own, foes)).is_empty():
			why = "Nothing here for it to work on."
		out.append({"id": id, "name": p["name"], "kind": p["effect"]["type"], "target": Powers.target_kind(id), "cost": Powers.cost(id),
			"points": String(GameData.disciplines[Powers.home_discipline(p, u)]["points"]), "why": why, "held": u.get("held_back", []).has(id),
			"text": String(p.get("text", ""))})
	return out


## Units a power can be aimed at or would affect right now (see Powers.targets).
func power_targets(u: Dictionary, power_id: String) -> Array:
	var foes: Array = sides[other(String(u["side"]))]
	if power_id == WARP_BLAST:
		# The free blast flies in a straight line like a shot: only at an enemy in sight.
		return foes.filter(func(c): return c["total_hp"] > 0 and sees(u["cell"], c["cell"]))
	if power_id == TEND:
		return tend_targets(u, u["cell"])
	if not GameData.powers.has(power_id):
		return []
	var pool := Powers.targets(power_id, u, sides[u["side"]], foes)
	if not gate_of(power_id).is_empty():
		# A power that sets a stack down elsewhere (decision 0082): only one it can move.
		return pool.filter(func(c): return not gate_cells(u, power_id, c).is_empty())
	return pool


## Health a hero gives back to one stack of its troops with its free act each round
## (decision 0065): only the classes in data/tactics.json "tenders", more with every level.
func tend_of(hero) -> int:
	if hero == null or not (cfg().get("tenders", []) as Array).has(String(hero.get("class_id", ""))):
		return 0
	return int(rule("tend_base", 0) + rule("tend_per_level", 0) * int(hero.get("level", 1)))


## The stacks a hero who tends the wounded could tend from `cell` right now: its own
## living troops that carry wounds, within tend_reach hexes.
func tend_targets(u: Dictionary, cell: Vector2i) -> Array:
	var hexes := int(rule("tend_reach", 0))
	var out: Array = []
	for c in sides[u["side"]]:
		if not c["is_hero"] and c["total_hp"] > 0 and c["total_hp"] < c["start_hp"] and int(c.get("no_heal", 0)) <= 0 and Hex.distance(cell, c["cell"]) <= hexes:
			out.append(c)
	return out


## The aura a hero's presence lays on its troops (decision 0066): data/tactics.json
## "auras" by hero class. {"name", "pct": more damage in percent ("pct" and "per_level"
## for each of the hero's levels), "reach": hexes, "ward": the percent of any damage it
## wards off them (decision 0071), "null": the percent of the harm of powers and warp
## blasts it turns aside from them, and "null_name" what that is called (decision 0074:
## the Canoness's Null Rod), "self": the hero is warded too while one of its stacks
## stands within the reach}; {} for a hero without one.
func aura_of(hero) -> Dictionary:
	if hero == null:
		return {}
	var a: Dictionary = (cfg().get("auras", {}) as Dictionary).get(String(hero.get("class_id", "")), {})
	if a.is_empty():
		return {}
	return {"name": String(a.get("name", "")), "reach": int(a.get("reach", 0)),
		"pct": int(float(a.get("pct", 0)) + float(a.get("per_level", 0)) * int(hero.get("level", 1))),
		"ward": int(a.get("ward", 0)), "null": int(a.get("null", 0)), "null_name": String(a.get("null_name", a.get("name", ""))),
		"self": bool(a.get("self", false))}


## The damage in percent a stack of troops standing on `cell` would deal more for its
## hero's aura: only troops, never the hero, within the aura's reach of the living hero.
func aura_at(u: Dictionary, cell: Vector2i) -> int:
	if u["is_hero"]:
		return 0
	var best := 0
	for h in sides[u["side"]]:
		if h["is_hero"] and h["total_hp"] > 0 and not (h.get("aura", {}) as Dictionary).is_empty():
			if Hex.distance(cell, h["cell"]) <= int(h["aura"].get("reach", 0)):
				best = maxi(best, int(h["aura"].get("pct", 0)))
	return best


## The share of any damage, in percent, that a hero's aura wards off a unit of its side
## that would stand on `cell` (decision 0071: the Librarian's Mental Fortress): for its
## troops within the aura's reach of the living hero, and for a hero whose aura says
## "self" while one of its own stacks stands within that reach of it. With the key
## "null" it is the share of the harm of powers and warp blasts alone (decision 0074:
## the Canoness's Null Rod).
func aura_ward(u: Dictionary, cell: Vector2i, key := "ward") -> int:
	var best := 0
	for h in sides[u["side"]]:
		if not h["is_hero"] or h["total_hp"] <= 0 or int((h.get("aura", {}) as Dictionary).get(key, 0)) <= 0:
			continue
		var hexes := int(h["aura"].get("reach", 0))
		if h == u:
			if not bool(h["aura"].get("self", false)):
				continue
			for c in sides[u["side"]]:
				if not c["is_hero"] and c["total_hp"] > 0 and in_field(c["cell"]) and Hex.distance(cell, c["cell"]) <= hexes:
					best = maxi(best, int(h["aura"][key]))
					break
		elif not u["is_hero"] and Hex.distance(cell, h["cell"]) <= hexes:
			best = maxi(best, int(h["aura"][key]))
	return best


## Da Boss' Ladz (decision 0077) and Sworn Protectors (decision 0080): the share of any
## damage, in percent, that troops with such a trait take less while a hero whose class
## is among the trait's "leaders" lives on their side, wherever the hero stands. 0 for
## everyone else, and once the hero has fallen.
func lead_ward(u: Dictionary) -> int:
	var t := lead_trait(u)
	return int(trait_info(t).get("ward_pct", 0)) if t != "" else 0


## The trait that wards the stack while its leader lives (LEAD_WARDS: Da Boss' Ladz for
## the Nobz, decision 0077; Sworn Protectors for the Celestian Sacresants, decision
## 0080), "" when it has none or no hero among the trait's "leaders" lives on its side.
func lead_trait(u: Dictionary) -> String:
	if u["is_hero"]:
		return ""
	var leader = battle[String(u["side"])].get("hero")
	if leader == null:
		return ""
	for t in LEAD_WARDS:
		if not has_trait(u, t) or not (trait_info(t).get("leaders", []) as Array).has(String(leader.get("class_id", ""))):
			continue
		for h in sides[u["side"]]:
			if h["is_hero"] and h["total_hp"] > 0:
				return t
	return ""


## The living hero of `side_key` whose presence is an aura, {} if it has none.
func aura_hero(side_key: String) -> Dictionary:
	for h in sides[side_key]:
		if h["is_hero"] and h["total_hp"] > 0 and not (h.get("aura", {}) as Dictionary).is_empty():
			return h
	return {}


## Every stack carries what its hero's aura gives it where it stands now ("aura_pct",
## counted by AutoResolver.special_pct; "aura_ward_pct", counted by
## Powers.taken_multiplier; "aura_null_pct", counted by Powers.power_damage), and what
## its leader's life gives it ("lead_ward_pct": Da Boss' Ladz); set again whenever anyone
## moves or falls.
func _refresh_auras() -> void:
	for u in units:
		var stands: bool = u["total_hp"] > 0 and in_field(u["cell"])
		var now := aura_at(u, u["cell"]) if stands else 0
		if now > 0 or u.has("aura_pct"):
			u["aura_pct"] = now
		var ward := aura_ward(u, u["cell"]) if stands else 0
		if ward > 0 or u.has("aura_ward_pct"):
			u["aura_ward_pct"] = ward
		var nulled := aura_ward(u, u["cell"], "null") if stands else 0
		if nulled > 0 or u.has("aura_null_pct"):
			u["aura_null_pct"] = nulled
		var lead := lead_ward(u) if stands else 0
		if lead > 0 or u.has("lead_ward_pct"):
			u["lead_ward_pct"] = lead
		var wisdom := wisdom_at(u, u["cell"]) if stands else 0
		if wisdom > 0 or u.has("wisdom_pct"):
			u["wisdom_pct"] = wisdom


## Health the hero's tending would give `target` back right now.
func tend_amount(u: Dictionary, target: Dictionary) -> int:
	return maxi(0, mini(int(u.get("tend", 0)), int(target["start_hp"]) - int(target["total_hp"])))


## Share of a warp blast that gets past the ground between the hero and `target`.
func blast_cover(u: Dictionary, target: Dictionary) -> float:
	return 1.0 - rule("cover_pct", 0) / 100.0 if in_cover(u["cell"], target["cell"]) else 1.0


## Damage a power would do to `target` right now (0 for powers that do no damage).
func power_damage(u: Dictionary, power_id: String, target: Dictionary) -> int:
	if power_id == WARP_BLAST:
		# The free blast flies in a straight line like a shot: cover takes its share.
		var raw := int(int(u["psy"]) * rule("warp_blast_pct", 100) / 100.0 * blast_cover(u, target))
		return Powers.power_damage(target, raw, AutoResolver.PSY_VS_HERO_PCT)
	if not GameData.powers.has(power_id):
		return 0
	var fx: Dictionary = GameData.powers[power_id]["effect"]
	if fx["type"] != "blast":
		return 0
	return Powers.blast_damage(power_id, u, target)


## Health a healing power would give back in all right now (0 for other powers).
func power_healing(u: Dictionary, power_id: String) -> int:
	if power_id == TEND:
		var most := 0
		for c in tend_targets(u, u["cell"]):
			most = maxi(most, tend_amount(u, c))
		return most
	if not GameData.powers.has(power_id) or GameData.powers[power_id]["effect"]["type"] != "heal":
		return 0
	var missing := 0
	for c in power_targets(u, power_id):
		missing += int(c["start_hp"]) - maxi(0, int(c["total_hp"]))
	return mini(missing, Powers.strength(power_id, u))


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
			if a.get("pact", false) and pact_pct(u) <= 0:
				return "It makes no dark pacts."
			if a.get("miracle", false) and miracle_problem(u) != "":
				return miracle_problem(u)
		"shoot":
			if not u["ranged"]:
				return "It has no ranged weapon."
			var from = a.get("from", u["cell"])
			# Only the Chosen walk out of a fight and fire (decision 0068).
			if engaged(u) and not (has_trait(u, "marauders") and typeof(from) == TYPE_VECTOR2I and from != u["cell"]):
				return "The enemy is too close to shoot."
			var t := _enemy_target(u, a)
			if t.is_empty():
				return "Pick a living enemy."
			if typeof(from) != TYPE_VECTOR2I:
				return "It cannot fire from there."
			if not aims(u, from, t["cell"]):
				return "It cannot see that enemy from there."
			if from != u["cell"]:
				# Walk, then fire (decision 0060).
				if not fires_on_the_move(u):
					return "Only troops with pistols and flamers fire on the move."
				if not fire_cells(u, t, reach(u)).has(from):
					return "It cannot fire on that enemy from there."
			if a.get("pact", false) and pact_pct(u) <= 0:
				return "It makes no dark pacts."
			if a.get("miracle", false) and miracle_problem(u) != "":
				return miracle_problem(u)
		"cast":
			var ab := _ability(u, String(a.get("power", "")))
			if ab.is_empty():
				return "It does not know that power."
			if String(ab["why"]) != "":
				return String(ab["why"])
			var kind := String(ab["target"])
			if kind in Powers.AIM_ENEMY:
				var t := _enemy_target(u, a)
				if t.is_empty():
					return "Pick a living enemy."
				if not power_targets(u, String(ab["id"])).has(t):
					return "The power would do nothing to it."
			elif kind == "ally":
				var id := int(a.get("target", -1))
				if id < 0 or id >= units.size() or not power_targets(u, String(ab["id"])).has(units[id]):
					return "Pick one of your own units the power can help."
				if not gate_of(String(ab["id"])).is_empty() and not gate_cells(u, String(ab["id"]), units[id]).has(a.get("to")):
					return "The power cannot set them down there."
		"teleport":
			if not has_trait(u, "teleport"):
				return "It has no teleporters."
			if u.get("teleported", false):
				return "It has already teleported in this battle."
			if engaged(u):
				return "The enemy is too close to teleport away."
			if not teleport_cells(u).has(a.get("to")):
				return "It cannot appear there."
		"waaagh":
			return waaagh_problem(u)
		"glory":
			return glory_problem(u)
		"oath":
			var sworn_at := int(a.get("target", -1))
			if sworn_at < 0 or sworn_at >= units.size():
				return "No enemy there."
			return oath_problem(u, units[sworn_at])
		"wait":
			if u["waited"]:
				return "It has already waited this round."
		"defend":
			pass
		"retreat":
			return retreat_problem(String(u["side"]))
		_:
			return "Unknown action."
	return ""


## "" if `side_key` may retreat now, else why not.
func retreat_problem(side_key: String) -> String:
	if over:
		return "The battle is over."
	if not GameState.can_retreat(battle, side_key):
		var b: Dictionary = battle.get(side_key, {})
		if b.get("hero") == null:
			return "Only a hero can lead a retreat."
		if battle.get("context", "") == "siege" and side_key == "defender":
			return "The defenders of a stronghold stand or fall with its walls."
		return "No stronghold of this side has room to take the hero in."
	var hero := _hero(side_key)
	if hero.is_empty() or hero["total_hp"] <= 0:
		return "The hero has fallen; nobody can call the retreat."
	return ""


## The side that retreated ("" if none did).
func retreated() -> String:
	return _retreated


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
			# Guns answer a charge: decided before the charger sets off (decision 0064).
			var ow := overwatch(u, units[int(a["target"])], from)
			if from != u["cell"]:
				_move(u, from)
			_strike(u, units[int(a["target"])], false, moved, ow, bool(a.get("pact", false)), bool(a.get("miracle", false)))
		"shoot":
			var fire_from: Vector2i = a.get("from", u["cell"])
			if fire_from != u["cell"]:
				_move(u, fire_from)
			_strike(u, units[int(a["target"])], true, 0, 0.0, bool(a.get("pact", false)), bool(a.get("miracle", false)))
		"cast":
			_cast(u, String(a["power"]), int(a.get("target", -1)), a.get("to", NOWHERE))
		"teleport":
			_teleport(u, a["to"])
		"waaagh":
			_call_waaagh(u)
		"glory":
			_take_glory(u)
		"oath":
			_swear_oath(u, units[int(a["target"])])
		"wait":
			u["waited"] = true
			_waiting.append(u["uid"])
			events.append({"t": "wait", "side": u["side"], "slot": u["index"]})
		"defend":
			u["defending"] = true
			events.append({"t": "defend", "side": u["side"], "slot": u["index"]})
		"retreat":
			_retreat(String(u["side"]))
			return ""
	_demise()
	_refresh_auras()  # a fallen hero's aura ends at once
	_miracles_for_the_fallen()
	Monsters.refresh(sides)  # a fallen Patriarch's Brood mind ends at once
	AutoResolver.refresh_specials(sides)
	log_lines.append_array(Powers.refresh(sides, events))
	# The warp blast and tending the wounded leave the hero its turn; so does waiting,
	# until later in the round.
	# So do calling the Waaagh!, swearing the Oath of Moment and taking the Chance for
	# Glory: the stack still acts.
	var keeps_turn: bool = String(a["type"]) in ["waaagh", "oath", "glory"] or (String(a["type"]) == "cast" and String(a["power"]) in [WARP_BLAST, TEND])
	if String(a["type"]) != "wait" and not keeps_turn:
		u["acted"] = true
		# A unit with an action to spare ("again") takes it at once.
		if int(u.get("again", 0)) > 0 and u["total_hp"] > 0:
			u["again"] = int(u["again"]) - 1
			u["acted"] = false
			u["waited"] = false  # a unit that waited takes its extra action all the same
			_queue.push_front(u["uid"])
	if not _alive("attacker") or not _alive("defender"):
		_finish(_survivor())
	elif not keeps_turn:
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
	if _retreated != "":
		# The troops who left with the retreat were not slain by the victor.
		res["retreat"] = _retreated
		res[other(_retreated)]["kills_xp"] = _retreat_xp
	return res  # each side's "hero_pp" (power points left) comes from _side_result


# --- Setting up ------------------------------------------------------------------------

## Shooters and the hero form the rear rank on the side's own edge, troops who fight
## hand to hand stand one hex in front of them. Each rank is spread over the rows.
## Infiltrators ("infiltrate" in data/tactics.json: Scouts) begin the trait's "ahead"
## columns before that front rank, short of the middle; a siege keeps everyone in line.
func _deploy(side_key: String) -> void:
	var left := side_key == "attacker"
	var inward := deploy_in()
	var back_col := inward if left else cols - 1 - inward
	var front_col := inward + 1 if left else cols - 2 - inward
	var back: Array = []
	var front: Array = []
	var ahead: Array = []
	var hero := {}
	var siege := String(battle.get("context", "field")) == "siege"
	for u in sides[side_key]:
		if u["is_hero"]:
			hero = u
		elif not siege and has_trait(u, "infiltrate"):
			ahead.append(u)   # Infiltrators (decision 0068): before the line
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
	if not ahead.is_empty():
		var by := int(trait_info("infiltrate").get("ahead", 2))
		var col := clampi(front_col + by, front_col, cols / 2 - 1) if left else clampi(front_col - by, cols / 2 + 1, front_col)
		while ahead.size() > rows:
			ahead.pop_back()
		_place_rank(ahead, col)


## Columns both sides stand in from their own edge (data/tactics.json "field" "deploy_in", by the
## battle's context): in the open the lines begin closer than the field is wide; a siege keeps its wall.
func deploy_in() -> int:
	var by: Dictionary = cfg().get("field", {}).get("deploy_in", {})
	return clampi(int(by.get(String(battle.get("context", "field")), 0)), 0, maxi(0, cols / 2 - 3))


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
	var first_col := 4 if ctx == "siege" else 3 + deploy_in()
	var tries := 0
	while want > 0 and tries < 60:
		tries += 1
		var c := Vector2i(_rng.randi_range(first_col, mid), _rng.randi_range(0, rows - 1))
		var m := Vector2i(cols - 1 - c.x, c.y)
		if obstacles.has(c) or objectives.has(c) or _touches_obstacle(c) or _touches_obstacle(m):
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


## Ground worth holding (the battlefield rebuild): marked hexes down the middle column,
## as far from one line as from the other. `"objectives"` in data/tactics.json says how
## many a battle of each context has: one stands in the centre, two more a third of the
## way in from the top and bottom edges.
func _mark_objectives() -> void:
	var n := int(cfg().get("objectives", {}).get(String(battle.get("context", "field")), 0))
	var mid := cols / 2
	var spots := [Vector2i(mid, rows / 2), Vector2i(mid, 1), Vector2i(mid, rows - 2)]
	for i in mini(n, spots.size()):
		objectives[spots[i]] = ""


## How many objectives the side holds.
func held(side_key: String) -> int:
	var n := 0
	for c in objectives:
		if objectives[c] == side_key:
			n += 1
	return n


## A unit that ends its move on an objective takes it for its side, and the side keeps
## it until an enemy stands there: one a power hurls onto it or raises from the dead
## on it takes it as well. An event "objective" for the screen.
func _take_ground(u: Dictionary, again := false) -> void:
	if not again:
		_step_on_ground(u)   # whoever arrives anywhere arrives on whatever a power left there
	var c: Vector2i = u["cell"]
	if not objectives.has(c) or u["total_hp"] <= 0:
		return
	if objectives[c] != "" and objectives[c] != u["side"]:
		var guards := defenders_at(c, String(objectives[c]))
		if not guards.is_empty():
			# Defenders of the Faith: the ground stays theirs while they stand beside it.
			if not again:
				log_lines.append("  The %s defend the ground at the %s: it stays the %s's." % [guards[0]["name"], _objective_name(c), objectives[c]])
				events.append({"t": "defended", "cell": c, "side": String(objectives[c]), "slot": guards[0]["index"], "by_side": u["side"], "by": u["index"]})
			return
		if not again and sworn_ground(c):
			# For the Dark Gods (decision 0081): sworn ground falls only to whoever still
			# stands on it when a round begins.
			log_lines.append("  The ground at the %s is sworn to the Dark Gods: it stays the %s's until a round begins with the %s on it." % [_objective_name(c), objectives[c], u["name"]])
			events.append({"t": "defended", "cell": c, "side": String(objectives[c]), "slot": -2, "sworn": true, "by_side": u["side"], "by": u["index"]})
			return
	var worth := ground_worth(u)
	if objectives[c] == u["side"] and worth <= int(ground_pct.get(c, 0)):
		return
	var theirs: bool = objectives[c] == u["side"]   # its side's already: the Boyz come for the good bitz
	if not theirs:
		ground_sworn.erase(c)   # whatever it was sworn to, it is taken
	objectives[c] = String(u["side"])
	ground_pct[c] = worth
	var bitz := worth > int(rule("hold_pct", 0))
	if bitz:
		log_lines.append("  The %s get da good bitz at the %s." % [u["name"], _objective_name(c)])
	else:
		log_lines.append("  The %s takes the ground at the %s." % [u["side"], _objective_name(c)])
	events.append({"t": "objective", "cell": c, "side": u["side"], "pct": worth, "bitz": bitz, "again": theirs})


## Defenders of the Faith (decision 0080): the living stacks of `side_key` with the trait
## (the Battle Sisters) that stand next to the objective at `c`, within the trait's
## "reach" hexes. While one does, an enemy that steps onto ground their side holds does
## not take it.
func defenders_at(c: Vector2i, side_key: String) -> Array:
	var out: Array = []
	var near := int(trait_info("defenders_of_the_faith").get("reach", 1))
	for u in sides[side_key]:
		if u["total_hp"] > 0 and not u["is_hero"] and has_trait(u, "defenders_of_the_faith") and Hex.distance(u["cell"], c) <= near:
			out.append(u)
	return out


## Is this stack defending ground now: next to an objective its side holds?
func defending_ground(u: Dictionary) -> bool:
	for c in objectives:
		if objectives[c] == u["side"] and defenders_at(c, String(u["side"])).has(u):
			return true
	return false


## Could `u` take the objective at `c` by standing on it now? Not ground its own side
## holds, not ground the enemy's Defenders of the Faith stand beside, and not ground
## sworn to the Dark Gods (takes_later).
func can_take(u: Dictionary, c: Vector2i) -> bool:
	if not objectives.has(c) or objectives[c] == u["side"]:
		return false
	return objectives[c] == "" or (defenders_at(c, String(objectives[c])).is_empty() and not sworn_ground(c))


## Would `u` take the enemy's objective at `c` when the next round begins, if it stood
## there until then? Ground sworn to the Dark Gods that nobody defends (decision 0081).
func takes_later(u: Dictionary, c: Vector2i) -> bool:
	if not objectives.has(c) or objectives[c] == "" or objectives[c] == u["side"]:
		return false
	return sworn_ground(c) and defenders_at(c, String(objectives[c])).is_empty()


## For the Dark Gods (decision 0081): is the objective at `c` sworn to the Dark Gods by
## the side that holds it? An enemy that ends its move on such ground does not take it
## at once: it takes it when a round begins with it still standing there.
func sworn_ground(c: Vector2i) -> bool:
	return objectives.has(c) and objectives[c] != "" and ground_sworn.get(c, "") == objectives[c]


## The living stacks of `side_key` with the trait "for_the_dark_gods" (the Cultists) that
## stand on the objective at `c` or within the trait's "reach" hexes of it.
func zealots_at(c: Vector2i, side_key: String) -> Array:
	var out: Array = []
	var near := int(trait_info("for_the_dark_gods").get("reach", 1))
	for u in sides[side_key]:
		if u["total_hp"] > 0 and not u["is_hero"] and has_trait(u, "for_the_dark_gods") and Hex.distance(u["cell"], c) <= near:
			out.append(u)
	return out


## When a round begins, ground a side holds with its Cultists on it or next to it is
## sworn to the Dark Gods, and stays sworn until an enemy takes it. An event "sworn".
func _swear_ground() -> void:
	for c in objectives:
		var side_key := String(objectives[c])
		if side_key == "" or ground_sworn.get(c, "") == side_key:
			continue
		var zealots := zealots_at(c, side_key)
		if zealots.is_empty():
			continue
		ground_sworn[c] = side_key
		log_lines.append("  For the Dark Gods! The %s swear the ground at the %s to them." % [zealots[0]["name"], _objective_name(c)])
		events.append({"t": "sworn", "cell": c, "side": side_key, "slot": zealots[0]["index"]})


## When a round begins, whoever stands on ground the enemy holds takes it once nobody
## defends it any longer.
func _contest_ground() -> void:
	for c in objectives:
		var u: Dictionary = unit(int(_occ.get(c, -1)))
		if not u.is_empty() and u["total_hp"] > 0 and objectives[c] != "" and objectives[c] != u["side"]:
			_take_ground(u, true)


## What an objective this unit takes gives its side, in percent of damage: the rule
## "hold_pct", or more for troops with the trait "good_bitz" (decision 0077: the Boyz,
## Get Da Good Bitz), the trait's "pct". Ground stays worth what its taker made it until
## an enemy takes it.
func ground_worth(u: Dictionary) -> int:
	var per := int(rule("hold_pct", 0))
	if not u["is_hero"] and has_trait(u, "good_bitz"):
		per = maxi(per, int(trait_info("good_bitz").get("pct", 0)))
	return per


## The damage in percent the side has for all the ground it holds.
func held_pct(side_key: String) -> int:
	var n := 0
	for c in objectives:
		if objectives[c] == side_key:
			n += int(ground_pct.get(c, int(rule("hold_pct", 0))))
	return n


func _objective_name(c: Vector2i) -> String:
	return "centre" if c.y == rows / 2 else ("upper flank" if c.y < rows / 2 else "lower flank")


## At the start of a round each side's troops and hero deal hold_pct more damage for
## every objective their side holds (more for one the Boyz took: ground_worth). Kept on the units as "dmg_pct", which both the
## forecasts and the dice read.
func _hold_ground() -> void:
	if objectives.is_empty():
		return
	for side_key in ["attacker", "defender"]:
		var now := held_pct(side_key)
		var delta := now - int(_hold_pct[side_key])
		if delta == 0:
			continue
		_hold_pct[side_key] = now
		for u in sides[side_key]:
			u["dmg_pct"] = int(u.get("dmg_pct", 0)) + delta
			u["hold_pct"] = now
		events.append({"t": "hold", "side": side_key, "pct": now, "held": held(side_key)})


## Thievin' Scavengers (decision 0079): the living stacks of `side_key` with the trait
## (the Gretchin) that stand on or next to the objective at `c`.
func scavengers_at(c: Vector2i, side_key: String) -> Array:
	var out: Array = []
	for u in sides[side_key]:
		if u["total_hp"] > 0 and not u["is_hero"] and has_trait(u, "thievin_scavengers") and Hex.distance(u["cell"], c) <= 1:
			out.append(u)
	return out


## Is this stack scavenging now: on or next to ground its side holds?
func scavenging(u: Dictionary) -> bool:
	for c in objectives:
		if objectives[c] == u["side"] and scavengers_at(c, String(u["side"])).has(u):
			return true
	return false


## When a round begins, for each objective a side holds with its scavengers on or next
## to it, the trait's "chance" in 100 gives the side's living hero "points" of its
## powers' points back, never past its pool. An event "scavenge" for the screen.
func _scavenge() -> void:
	var info := trait_info("thievin_scavengers")
	for c in objectives:
		var side_key := String(objectives[c])
		if side_key == "":
			continue
		var grots := scavengers_at(c, side_key)
		var boss := _hero(side_key)
		if grots.is_empty() or boss.is_empty() or boss["total_hp"] <= 0 or int(boss.get("pp", 0)) >= int(boss.get("pp_max", 0)):
			continue
		if _rng.randi_range(1, 100) > int(info.get("chance", 0)):
			continue
		var got := mini(int(info.get("points", 0)), int(boss["pp_max"]) - int(boss["pp"]))
		if got <= 0:
			continue
		boss["pp"] = int(boss["pp"]) + got
		log_lines.append("  The %s bring %s what they stole at the %s: %d points for its powers." % [grots[0]["name"], boss["name"], _objective_name(c), got])
		events.append({"t": "scavenge", "side": side_key, "slot": grots[0]["index"], "cell": c, "points": got, "pp": int(boss["pp"])})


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
	_round_hp.append([_health("attacker"), _health("defender")])
	_auto.round_no = round_no   # damage is rolled there, and Codex Tactics follow the round
	_end_waaagh()
	_end_oaths()
	_end_glory()
	_miracles_for_the_fallen()   # whoever the last round's end took
	_miracles_of_the_round()
	for u in units:
		u["acted"] = false
		u["waited"] = false
		u["blasted"] = false
		u["overwatched"] = false
		u["tended"] = false
	_contest_ground()
	_swear_ground()
	_hold_ground()
	_scavenge()
	Powers.new_round(sides)
	Monsters.refresh(sides)
	AutoResolver.refresh_specials(sides)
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
			var u: Dictionary = units[_active]
			u["defending"] = false
			if int(u.get("stunned", 0)) > 0:
				# Stunned: the unit loses this turn.
				u["stunned"] = int(u["stunned"]) - 1
				u["acted"] = true
				log_lines.append("%s %s stunned and lose%s the turn." % [_label(u), "is" if u["is_hero"] or int(u["count"]) == 1 else "are", "s" if u["is_hero"] or int(u["count"]) == 1 else ""])
				events.append({"t": "stunned", "side": u["side"], "slot": u["index"]})
				continue
			if int(u.get("controlled", 0)) > 0:
				# Turned by a power (decision 0057): the turn plays itself.
				_controlled_turn(u)
				_demise()
				_refresh_auras()  # a hero its own troops struck down leads nobody
				_miracles_for_the_fallen()  # a stack a turned unit destroyed leaves its die at once
				Monsters.refresh(sides)
				AutoResolver.refresh_specials(sides)
				log_lines.append_array(Powers.refresh(sides, events))
				u["acted"] = true
				if not _alive("attacker") or not _alive("defender"):
					_finish(_survivor())
					return
				continue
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
	_ground_round_end()   # a vortex strikes and drifts, smoke thins, cursed earth wears off (decision 0082)
	# Burns, regeneration and effects that run out, as in a quick battle.
	events.append_array(Powers.round_end(sides, log_lines))
	log_lines.append_array(Powers.refresh(sides, events))
	# Regeneration and reanimation of the neutral bosses, as in a quick battle.
	events.append_array(Monsters.round_end(sides, log_lines))
	for u in units:
		_bury(u)
	_demise()
	_refresh_auras()  # a hero the round's end took (a burn) leaves no aura for the next
	if not _alive("attacker") or not _alive("defender"):
		_finish(_survivor())


## The side quits the field: the hero escapes, every stack still standing is lost.
func _retreat(side_key: String) -> void:
	_retreat_xp = int(_auto._side_result(sides[other(side_key)], sides[side_key])["kills_xp"])
	_retreated = side_key
	var gone: Array = []
	for u in sides[side_key]:
		_occ.erase(u["cell"])
		if u["is_hero"]:
			continue
		if u["total_hp"] > 0:
			gone.append(u["index"])
		u["total_hp"] = 0
		u["count"] = 0
	var hero := _hero(side_key)
	hero["fled"] = true
	log_lines.append("%s sounds the retreat and escapes to the %s. The army is lost." % [hero["name"], String(battle[side_key].get("retreat", "stronghold"))])
	events.append({"t": "retreat", "side": side_key, "slots": gone, "to": String(battle[side_key].get("retreat", ""))})
	_finish(other(side_key))


func _finish(w: String) -> void:
	over = true
	winner = w
	_active = -1
	log_lines.append("%s wins after %d round%s." % [w.capitalize(), round_no, "" if round_no == 1 else "s"])
	for i in range(events.size() - 1, -1, -1):
		if events[i]["t"] in ["hit", "back", "psy"] or (events[i]["t"] == "power" and events[i].get("kind", "") == "blast"):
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
	var ev := {"t": "move", "side": u["side"], "slot": u["index"], "from": from, "path": path, "jump": has_trait(u, "jump")}
	if ev["jump"] and not "jump" in u.get("traits", []):
		if int(u.get("flight", 0)) > 0:
			ev["flight"] = true   # borne up by a power (Levitation), not by jump packs
		else:
			ev["scuttle"] = true  # a Scuttling Walker (decision 0081): over them on its own legs
	events.append(ev)
	_take_ground(u)
	_refresh_auras()


## Teleport strike (decision 0067): the stack leaves its hex and appears on `to`. Told
## as a "move" marked "teleport", with no path walked.
func _teleport(u: Dictionary, to: Vector2i) -> void:
	_occ.erase(u["cell"])
	var from: Vector2i = u["cell"]
	u["cell"] = to
	_occ[to] = u["uid"]
	u["teleported"] = true
	log_lines.append("%s teleport into the enemy's ground." % _label(u))
	events.append({"t": "move", "side": u["side"], "slot": u["index"], "from": from, "path": [to], "jump": false, "teleport": true})
	_take_ground(u)
	_refresh_auras()


## One attack and the blow struck back, both rolled from the strengths before either
## lands. Only a target the attack leaves standing strikes back (decision 0052), so a
## stack it destroys strikes no blow, unless it is a Sister's stack whose side still has
## its Martyr's Last Blow: that one strikes back too, and then falls.
func _strike(u: Dictionary, aimed: Dictionary, ranged: bool, moved := 0, ow := 0.0, pact := false, miracle := false) -> void:
	# A hero who guards a stack takes the blows meant for it.
	var t := Powers.guard_for(aimed, sides[aimed["side"]])
	if t != aimed:
		log_lines.append("%s steps in front of the %s." % [t["name"], aimed["name"]])
	if ow > 0.0:
		# The charged stack fires as the enemy runs in, before any blow lands.
		aimed["overwatched"] = true
		var shot := _roll(aimed, u, ow, true)
		var lost_ow := _auto._apply_damage(u, shot)
		log_lines.append("  %s fire as the %s charge: %d%s" % [aimed["name"], u["name"], shot, _slain_text(lost_ow, u)])
		var evo := _event("back", aimed, u, shot, lost_ow)
		evo["ranged"] = true
		evo["overwatch"] = true
		if Powers.ignite_from_shot(aimed, u):
			evo["burn"] = true
		events.append(evo)
		_bury(u)
		if u["total_hp"] <= 0:
			_note_kill(aimed, u)
			return
	# A dark pact (decision 0069): made as the stack is about to shoot or strike; the warp
	# may take its toll before the blow.
	var pm := _make_pact(u) if pact else 1.0
	# A Shooty Power Trip (decision 0079): the Killa Kans' die, rolled as they fire.
	var trip := _power_trip(u) if ranged and has_trait(u, "shooty_power_trip") else 1.0
	# The shot flies to the hex it was aimed at, where the guard steps in front: reach,
	# cover and sight are the aimed stack's, as the forecast said, wherever the hero stood.
	var mult := shot_at(u, u["cell"], aimed["cell"]) if ranged else melee_mult(u, moved)
	# Shock Assault: a blow at whoever stands at an objective, and the blow back from there.
	var shock := 1.0 if ranged else shock_mult(u, aimed["cell"])
	var back_shock := 1.0 if ranged else shock_mult(t, u["cell"])
	# Impetuous Fervour (decision 0080): the Novitiates' every attack, the ones they answer with too.
	var fervour := fervour_mult(u, aimed["cell"])
	back_shock *= fervour_mult(t, u["cell"])
	# Terrifying Assault (decision 0081): whoever the Raptors fall upon answers weaker.
	var terror := terror_mult(u, ranged)
	back_shock *= terror
	var back_ok := will_retaliate(u, t, ranged)
	if back_ok and not ranged and int(t.get("first_strike", 0)) > 0:
		# It strikes first: its blow lands before the attacker's is rolled.
		Powers.used_strike_back(t)
		back_ok = false
		var first := _roll(t, u, melee_mult(t) * back_shock, false)
		var lost0 := _auto._apply_damage(u, first)
		log_lines.append("  %s strike first for %d%s" % [t["name"], first, _slain_text(lost0, u)])
		var ev0 := _event("back", t, u, first, lost0)
		ev0["ranged"] = false
		ev0["first"] = true
		events.append(ev0)
		_bury(u)
		if u["total_hp"] <= 0:
			_note_kill(t, u)
			_carnage_back(t, u)
			return
	# A Miracle die (decision 0072) is spent as the blow is struck: no roll is made.
	var blessed: bool = miracle and miracle_problem(u) == ""
	if blessed:
		_miracles[String(u["side"])] = miracle_dice(String(u["side"])) - 1
		log_lines.append("A miracle guides %s." % (u["name"] if u["is_hero"] else "the %s" % u["name"]))
	# Target Elimination (decision 0078): a shot at the enemy the stack fired at last.
	var focus := 1.0 + focus_pct(u, aimed, ranged) / 100.0
	if ranged and has_trait(u, "target_elimination"):
		u["focus"] = int(aimed["uid"])
	var dmg := _roll(_blessed(u) if blessed else u, t, mult * shock * pm * focus * trip * fervour, ranged)
	# Piston-driven Brutality (decision 0079): on a charge the machines ram their klaws
	# home first, whatever the armour.
	var ram: Array = [0, 0] if ranged else pistons(u, moved)
	var rammed := _rng.randi_range(int(ram[0]), int(ram[1])) if int(ram[1]) > 0 else 0
	dmg += rammed
	var back_mult := shot_at(t, aimed["cell"], u["cell"]) * back_shock if ranged else melee_mult(t) * back_shock
	# The blow back is rolled from the strength the target had before the attack.
	var back_roll := _roll(t, u, back_mult, ranged) if back_ok else 0
	# A unit that strikes as it falls ("last_blow", decision 0047) answers a blow in close
	# combat that destroys it, even with no return blow left; rolled before the blow lands.
	var last_roll := 0
	if not ranged and int(t.get("last_blow", 0)) > 0 and t["total_hp"] > 0:
		last_roll = back_roll if back_ok else _roll(t, u, melee_mult(t) * back_shock, false)
	var label := _label(u)
	var slain := _auto._apply_damage(t, dmg)
	log_lines.append("%s %s %s for %d%s" % [label, "shoot" if ranged else "hit", t["name"], dmg, _slain_text(slain, t)])
	var hit := _event("hit", u, t, dmg, slain)
	hit["ranged"] = ranged
	if ranged and Powers.ignite_from_shot(u, t):
		hit["burn"] = true
	# Rapid fire (decision 0078) is named by itself: it is neither a charge nor a weak shot.
	var rapid := rapid_pct(u, Hex.distance(u["cell"], aimed["cell"])) if ranged and mult > 0.0 else 0
	var surge := 1.0 + rapid / 100.0 if ranged else waaagh_mult(u) * glory_mult(u)
	if mult < surge - 0.0001:
		hit["weak"] = true
	elif mult > surge + 0.0001:
		hit["charge"] = true
	if rapid > 0:
		hit["rapid"] = true
	if not ranged and waaagh_mult(u) > 1.0:
		hit["waaagh"] = true
	if oath_pct(u, t) > 0:
		hit["oath"] = true
	if ranged and not sees(u["cell"], aimed["cell"]):
		hit["indirect"] = true   # it fell on troops the gun could not see (decision 0067)
	if shock > 1.0:
		hit["shock"] = true
	if focus > 1.0:
		hit["focus"] = true
	if fervour > 1.0:
		hit["fervour"] = near_objective(aimed["cell"])   # true where the ground makes it the greater one
	if storm_pct(u, t) > 0:
		hit["storm"] = true
	if trip > 1.0:
		hit["trip"] = int(round((trip - 1.0) * 100.0))
	if rammed > 0:
		hit["pistons"] = rammed
	if not ranged and throttle(u, moved):
		hit["throttle"] = true   # a charge after a leap too short for anyone else
	if pm > 1.0:
		hit["pact"] = true
		if ascension_pct(u) > 0:
			hit["ascension"] = true
	if terror < 1.0:
		hit["terror"] = true
	if int(u.get("wisdom_pct", 0)) > 0:
		hit["wisdom"] = true
	if not ranged and int(u.get("glory_pct", 0)) > 0:
		hit["glory"] = true
	if blessed:
		hit["miracle"] = true
		hit["dice"] = miracle_dice(String(u["side"]))
	var back := 0
	var martyr := false
	if back_ok:
		if t["total_hp"] > 0:
			back = back_roll
		elif martyr_ready(t) and back_roll > 0:
			back = back_roll
			martyr = true
			_martyred[String(t["side"])] = true
			hit["martyr"] = true   # the screen lets it stand for its last blow before it falls
	var last := 0
	if back == 0 and last_roll > 0 and t["total_hp"] <= 0:
		last = last_roll
		hit["last_blow"] = true   # it stands for this blow too
	# For the Chapter! (decision 0068): where no ordinary answer comes, the troops this
	# shot felled fire once more as they fall.
	var fallen := 0
	if ranged and back == 0 and slain > 0 and not t["is_hero"]:
		var fm := fallen_shot(t, aimed["cell"], u["cell"])
		if fm > 0.0:
			fallen = _roll(_fallen_of(t, slain), u, fm, true)
			hit["last_shot"] = true   # the screen lets the fallen stand for it
	events.append(hit)
	if back > 0:
		Powers.used_strike_back(t)
		var lost := _auto._apply_damage(u, back)
		if martyr:
			log_lines.append("  As they fall, the %s strike a martyr's last blow for %d%s" % [t["name"], back, _slain_text(lost, u)])
		else:
			log_lines.append("  %s %s back for %d%s" % [t["name"], "fire" if ranged else "strike", back, _slain_text(lost, u)])
		var ev := _event("back", t, u, back, lost)
		ev["ranged"] = ranged
		if terror < 1.0:
			ev["terror"] = true
		if martyr:
			ev["martyr"] = true
		events.append(ev)
	if fallen > 0:
		var lost3 := _auto._apply_damage(u, fallen)
		log_lines.append("  For the Chapter! The fallen %s fire as they drop, for %d%s" % [t["name"], fallen, _slain_text(lost3, u)])
		var ev3 := _event("back", t, u, fallen, lost3)
		ev3["ranged"] = true
		ev3["last_shot"] = true
		ev3["fell"] = t["total_hp"] <= 0   # the whole stack fell: it stands for this shot, then falls
		events.append(ev3)
	if last > 0 and t["total_hp"] <= 0:
		var lost2 := _auto._apply_damage(u, last)
		log_lines.append("  %s strike as they fall, for %d%s" % [t["name"], last, _slain_text(lost2, u)])
		var ev2 := _event("back", t, u, last, lost2)
		ev2["ranged"] = false
		ev2["last_blow"] = true
		events.append(ev2)
	if Powers.burn_back(u, t, not ranged):
		hit["burn_back"] = true
		log_lines.append("  The flames around %s catch the %s." % [t["name"], u["name"]])
	Powers.after_kill(u, t, not ranged)
	if back > 0 and t["total_hp"] > 0 and not ranged:
		_carnage_back(t, u)
	_note_kill(u, t)
	_note_kill(t, u)
	_bury(t)
	_bury(u)


## A return blow in close combat that destroyed the attacker ("carnage", decision 0047):
## a unit that has had its turn goes next; one still to act takes it after its own.
func _carnage_back(t: Dictionary, u: Dictionary) -> void:
	Powers.after_kill(t, u, true)
	if int(t.get("again", 0)) > 0 and t["acted"] and t["total_hp"] > 0:
		t["again"] = int(t["again"]) - 1
		t["acted"] = false
		t["waited"] = false
		_waiting.erase(t["uid"])
		_queue.push_front(t["uid"])


func _cast(u: Dictionary, power_id: String, target_uid: int, to := NOWHERE) -> void:
	if power_id == WARP_BLAST:
		var t: Dictionary = units[target_uid]
		var psy := power_damage(u, power_id, t)
		var slain := _auto._apply_damage(t, psy)
		log_lines.append("%s unleashes the warp on %s: %d damage%s" % [u["name"], t["name"], psy, _slain_text(slain, t)])
		events.append(_event("psy", u, t, psy, slain))
		_note_kill(u, t)
		_bury(t)
		u["blasted"] = true
		return
	if power_id == TEND:
		var t: Dictionary = units[target_uid]
		var amount := tend_amount(u, t)
		var before: int = t["count"]
		t["total_hp"] = int(t["total_hp"]) + amount
		t["count"] = int(ceil(float(t["total_hp"]) / t["hp_each"]))
		var raised: int = int(t["count"]) - before
		log_lines.append("%s tends the %s: %d health back%s" % [u["name"], t["name"], amount, (", %d stand up again" % raised) if raised > 0 else ""])
		# A "heal" event like Acts of Faith's, so every replay knows it; "tend" says who gave it to whom.
		events.append({"t": "heal", "tend": true, "side": u["side"], "from": u["index"], "slot": t["index"], "amount": amount, "raised": raised,
			"left": {t["index"]: t["count"]}, "hp": {t["index"]: t["total_hp"]}, "hp_max": {t["index"]: t["start_hp"]}})
		u["tended"] = true
		return
	# A power from the spell rules. They change the combatants; the battlefield then
	# clears the hexes of the fallen and finds a hex for anyone raised from the dead.
	var own: Array = sides[u["side"]]
	var foes: Array = sides[other(String(u["side"]))]
	var kind := Powers.target_kind(power_id)
	var target = units[target_uid] if (kind in Powers.AIM_ENEMY or kind == "ally") and target_uid >= 0 else null
	var down := {}
	for c in units:
		if c["total_hp"] <= 0:
			down[c["uid"]] = true
	var ev := Powers.apply(power_id, u, own, foes, target, _rng)
	log_lines.append(String(ev["text"]))
	var risen: Array = []
	for c in units:
		if c["total_hp"] <= 0:
			if not down.has(c["uid"]):
				_note_kill(u, c)   # the power destroyed it: its caster did
			_bury(c)
		elif down.has(c["uid"]):
			_stand_up(c)
			risen.append(c)
			for entry in ev["targets"]:
				if entry["side"] == c["side"] and int(entry["slot"]) == int(c["index"]):
					entry["cell"] = c["cell"]  # where it stands again, for the screen and replays
		# Blessings and curses can change speed; the Waaagh!'s longer walk stays while it is on.
		c["move"] = maxi(1, int(c["speed"])) + int((c.get("waaagh", {}) as Dictionary).get("move", 0))
		# A unit the power sends into action again that has had its turn goes next.
		if c != u and int(c.get("again", 0)) > 0 and c["acted"] and c["total_hp"] > 0 and c["side"] == u["side"]:
			c["again"] = int(c["again"]) - 1
			c["acted"] = false
			c["waited"] = false
			_waiting.erase(c["uid"])
			_queue.push_front(c["uid"])
	events.append(ev)
	for c in risen:
		_take_ground(c)  # whoever comes to stand on an objective takes it, risen or hurled there
	# Telekinesis hurls the struck back from the caster (decision 0057).
	var fx: Dictionary = GameData.powers[power_id]["effect"]
	if fx.has("push"):
		for entry in ev["targets"]:
			if entry.get("status", []).has("denied") or String(entry["side"]) == String(u["side"]):
				continue
			for c in sides[String(entry["side"])]:
				if int(c["index"]) == int(entry["slot"]) and c["total_hp"] > 0:
					_push(c, u["cell"], int(fx["push"]))
	# Powers that work the ground (decision 0082): one sets a stack down elsewhere, one
	# leaves something on the hexes it was aimed at.
	if fx.has("gate") and target != null and target["total_hp"] > 0 and to != NOWHERE:
		_gate(target, to, power_id)
	if fx.has("ground"):
		var centre: Vector2i = u["cell"]
		if target != null:
			centre = target["cell"]
		if ev.has("anchor"):
			for c in sides[String(ev["anchor"]["side"])]:
				if int(c["index"]) == int(ev["anchor"]["slot"]):
					centre = c["cell"]   # the enemy the spell rules aimed it at
		_lay_ground(u, power_id, centre)


## Moves `t` up to `steps` hexes straight away from `from`, one free hex at a time; stops
## at the field's edge, an obstacle or another unit. An event "move" with "pushed".
func _push(t: Dictionary, from: Vector2i, steps: int) -> void:
	var start: Vector2i = t["cell"]
	var path: Array = []
	var cur := start
	for i in steps:
		var best := cur
		var far := Hex.distance(from, cur)
		for nb in Hex.neighbors(cur):
			var c: Vector2i = nb
			if is_free(c) and Hex.distance(from, c) > far:
				far = Hex.distance(from, c)
				best = c
		if best == cur:
			break
		cur = best
		path.append(cur)
	if path.is_empty():
		return
	_occ.erase(start)
	t["cell"] = cur
	_occ[cur] = t["uid"]
	log_lines.append("  %s %s hurled back." % [t["name"], "is" if t["is_hero"] or int(t["count"]) == 1 else "are"])
	events.append({"t": "move", "side": t["side"], "slot": t["index"], "from": start, "path": path, "jump": true, "pushed": true})
	_take_ground(t)


## The turn of a unit a power has turned (Dominate, Hallucination): it shoots or charges
## the unit Powers.controlled_target picks (the nearest one, for a confused unit), or
## stands if it can reach none.
func _controlled_turn(u: Dictionary) -> void:
	var own: Array = sides[u["side"]]
	var foes: Array = sides[other(String(u["side"]))]
	var mode := String(u.get("control_mode", "dominate"))
	var t := Powers.controlled_target(u, own, foes, _rng, func(o): return Hex.distance(u["cell"], o["cell"]))
	events.append({"t": "controlled", "side": u["side"], "slot": u["index"], "mode": mode})
	if t.is_empty():
		log_lines.append("%s stand bewildered." % _label(u))
		return
	log_lines.append("%s turn on %s!" % [_label(u), t["name"]])
	if u["ranged"] and not engaged(u) and aims(u, u["cell"], t["cell"]):
		_strike(u, t, true)
		return
	if Hex.distance(u["cell"], t["cell"]) == 1:
		_strike(u, t, false)
		return
	var r := reach(u)
	var cells := melee_cells(u, t, r)
	if cells.is_empty():
		log_lines.append("  It cannot reach them.")
		return
	cells.sort_custom(func(a, b): return _steps(u, a) < _steps(u, b))
	var moved := _steps(u, cells[0])
	_move(u, cells[0])
	_strike(u, t, false, moved)


## A machine destroyed may blow up ("deadly_demise" in data/tactics.json; the tabletop's
## Deadly Demise, decision 0052): on a roll under its "chance", every unit on the hexes
## around the wreck, friend or foe, takes "pct" percent of one of the machine's models'
## health, which no armour turns. A wreck that blows up can set off another. The event is
## a "tick" (its targets' "why" is "demise") with the wreck in "demise".
func _demise() -> void:
	var info := trait_info("deadly_demise")
	var again := true
	while again:
		again = false
		for w in units:
			if w["total_hp"] > 0 or w.get("demised", false) or not has_trait(w, "deadly_demise"):
				continue
			w["demised"] = true
			if _rng.randi_range(1, 100) > int(info.get("chance", 50)):
				continue
			var dmg := maxi(1, int(round(float(w["hp_each"]) * int(info.get("pct", 25)) / 100.0)))
			var entries: Array = []
			var words: Array = []
			for nb in Hex.neighbors(w["cell"]):
				var c: Dictionary = unit(int(_occ.get(nb, -1)))
				if c.is_empty() or c["total_hp"] <= 0:
					continue
				var slain := _auto._apply_damage(c, dmg)
				var e := {"side": c["side"], "slot": c["index"], "dmg": dmg, "healed": 0, "slain": slain, "raised": 0,
					"left": c["count"] if c["total_hp"] > 0 else 0, "hp": maxi(0, c["total_hp"]), "hp_max": c["start_hp"], "why": "demise"}
				entries.append(e)
				words.append("%s take %d%s" % [c["name"], dmg, _slain_text(slain, c).trim_suffix(".")])
				_bury(c)
				if c["total_hp"] <= 0:
					again = true
			var text := "The wreck of the %s blows apart%s." % [w["name"], (": " + "; ".join(words)) if not words.is_empty() else ""]
			log_lines.append(text)
			events.append({"t": "tick", "targets": entries, "text": text,
				"demise": {"side": w["side"], "slot": w["index"], "cell": w["cell"]}})


## Puts a unit raised from the dead back on the field: where it fell if that hex is
## still free, else the nearest free hex.
func _stand_up(u: Dictionary) -> void:
	var at: Vector2i = u["cell"]
	if not is_free(at):
		var best := Vector2i(-1, -1)
		var best_d := 9999
		for x in cols:
			for y in rows:
				var c := Vector2i(x, y)
				if is_free(c) and Hex.distance(at, c) < best_d:
					best_d = Hex.distance(at, c)
					best = c
		at = best
	u["cell"] = at
	if at.x >= 0:
		_occ[at] = u["uid"]
	u["acted"] = true  # it gathers itself this round and acts from the next
	u["retaliated"] = false
	u.erase("avenged")  # whoever destroys it again is its destroyer too (decision 0080)
	u["defending"] = false


func _roll(u: Dictionary, target: Dictionary, mult: float, ranged: bool) -> int:
	var seen := target
	if target.get("defending", false):
		seen = target.duplicate()
		seen["defense"] = _defense_of(target)
	if mult <= 0.0:
		return 0   # nothing flies past what hides the target (sees)
	return maxi(1, int(round(_auto._roll_damage(u, seen, _rng, 1 if ranged else 0) * mult)))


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


## The side left standing. When the last blow and the blow struck back empty the field
## together, the attacker has it, as in a quick battle (AutoResolver): the place it came
## for falls, though nobody is left to hold it.
func _survivor() -> String:
	return "defender" if _alive("defender") and not _alive("attacker") else "attacker"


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
