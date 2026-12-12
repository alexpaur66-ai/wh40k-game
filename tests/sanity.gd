extends RefCounted
## The rules that hold in every state of every game (decision 0038), checked by
## tests/rules_fuzz.gd after each order and by tests/seam_tests.gd on old saves: nobody
## owes resources, no two heroes share a hex, no army is over its places, a fallen hero
## holds nothing, the game is won once one team is left and by that whole team, allies
## see what each other sees, a stronghold belongs to a living player or to nobody.
##
##   var san := preload("res://tests/sanity.gd").new()
##   san.check(gs, "what was just done")
##   san.fails   # {what: {"n", "first", "trail"}}; san.count is their total

var fails := {}
var count := 0
## The orders that led here, newest last; the last twelve are kept with each new fault.
var trail: Array = []


func fail(what: String, detail: String = "") -> void:
	count += 1
	if not fails.has(what):
		fails[what] = {"n": 0, "first": detail, "trail": trail.slice(maxi(0, trail.size() - 12))}
	fails[what]["n"] += 1


## Prints every fault with its first detail and the orders before it.
func report() -> void:
	for k in fails:
		print("%s x%d\n   first: %s\n   trail: %s" % [k, fails[k]["n"], fails[k]["first"], fails[k]["trail"]])


func check(gs: GameState, after: String) -> void:
	var d: Dictionary = gs.data
	var max_stacks := int(GameData.world["max_stacks"])
	for i in d["players"].size():
		var p: Dictionary = d["players"][i]
		for k in p["res"]:
			if int(p["res"][k]) < 0:
				fail("negative resource %s" % k, "%s after %s" % [p["res"], after])
		if not p["alive"]:
			if not gs.heroes_of(i).is_empty():
				fail("dead player has living heroes", after)
			if not gs.towns_of(i).is_empty():
				fail("dead player has towns", after)
		elif gs.towns_of(i).is_empty():
			fail("living player without towns", after)
		var pct := int(p.get("income_pct", 100))
		if pct < 25 or pct > 400:
			fail("income handicap out of range", "%d" % pct)
	var seen := {}
	for h in d["heroes"]:
		if h["alive"]:
			var pos: Vector2i = h["pos"]
			if not gs.in_bounds(pos):
				fail("living hero out of bounds", "%s after %s" % [pos, after])
				continue
			if gs.move_cost(pos) < 0:
				fail("living hero on impassable ground", after)
			if seen.has(pos):
				fail("two living heroes on one hex", "%s: %s and %s after %s" % [pos, h["name"], seen[pos], after])
			seen[pos] = h["name"]
			var t = gs.town_at(pos)
			if t != null and t["owner"] != h["owner"]:
				fail("hero stands in a stronghold of another owner", "%s owner %d town owner %d after %s" % [h["name"], h["owner"], t["owner"], after])
			var o = gs.object_at(pos)
			if o != null and GameState.is_guarded(o):
				fail("hero stands on a guarded place", after)
			elif o != null and GameData.object_def(o["type"])["kind"] == "lair" and not o["cleared"]:
				fail("hero stands on an unpurged lair", after)
			if h["army"].size() > max_stacks:
				fail("hero army over max stacks", "%d after %s" % [h["army"].size(), after])
			var units := {}
			for s in h["army"]:
				if int(s["count"]) <= 0:
					fail("hero stack with count <= 0", after)
				if units.has(s["unit"]):
					fail("hero has two stacks of one unit", after)
				units[s["unit"]] = true
				if typeof(s["count"]) != TYPE_INT:
					fail("hero stack count not an int", after)
			if int(h["move_left"]) < 0:
				fail("negative move_left", after)
			if int(h["pp"]) < 0 or int(h["pp"]) > Powers.max_points(h):
				fail("power points out of range", "%d of %d (%s) after %s" % [h["pp"], Powers.max_points(h), h["class_id"], after])
			if int(h["pending_levels"]) > 0 and h["offer"].is_empty():
				fail("pending level with no offer", "%s after %s" % [h["class_id"], after])
			if int(h["pending_levels"]) < 0:
				fail("negative pending levels", after)
			if int(h["level"]) != HeroStats.level_for_xp(int(h["xp"])):
				fail("hero level does not match its xp", "L%d xp %d after %s" % [h["level"], h["xp"], after])
			if not d["players"][h["owner"]]["alive"]:
				fail("living hero of a dead player", after)
			for id in h.get("powers", []):
				if not GameData.powers.has(id):
					fail("hero knows an unknown power", id)
			var worn: Array = h.get("artifacts", {}).values()
			for a in worn:
				if GameState.artifact_problem(h, a) != "":
					fail("hero wears a relic it may not", "%s: %s after %s" % [h["class_id"], a, after])
				if worn.count(a) > 1:
					fail("hero wears the same relic twice", after)
			for slot in h.get("artifacts", {}):
				if not GameState.artifact_slots(h["artifacts"][slot]).has(slot):
					fail("relic in the wrong slot", "%s in %s" % [h["artifacts"][slot], slot])
			for sk in h["skills"]:
				if int(h["skills"][sk]) < 1 or int(h["skills"][sk]) > 4:
					fail("skill rank out of range", "%s %d" % [sk, h["skills"][sk]])
			for b in h.get("blessings", []):
				if int(b["until"]) < int(d["day"]) and int(h["owner"]) == gs.current_index():
					fail("a blessing outlives its week", "%s until day %d, day %d" % [b["name"], b["until"], d["day"]])
		else:
			if h["pos"] != GameState.NOWHERE:
				fail("dead hero has a position", after)
			if not h["army"].is_empty():
				fail("dead hero has an army", after)
			if h.has("pp") and (int(h["pp"]) < 0 or int(h["pp"]) > Powers.max_points(h)):
				fail("a fallen hero's power points out of range", "%d of %d (%s) after %s" % [h["pp"], Powers.max_points(h), h["class_id"], after])
	for t in d["towns"]:
		if t["garrison"].size() > max_stacks:
			fail("garrison over max stacks", "%d after %s" % [t["garrison"].size(), after])
		var units := {}
		for s in t["garrison"]:
			if int(s["count"]) <= 0:
				fail("garrison stack with count <= 0", after)
			if units.has(s["unit"]):
				fail("garrison has two stacks of one unit", after)
			units[s["unit"]] = true
		for u in t["available"]:
			if int(t["available"][u]) < 0:
				fail("negative recruits available", after)
		if int(t["owner"]) >= d["players"].size():
			fail("town owned by a player who does not exist", after)
		elif int(t["owner"]) >= 0 and not d["players"][t["owner"]]["alive"]:
			fail("town owned by a dead player", after)
		if t["buildings"].size() != unique(t["buildings"]).size():
			fail("building built twice", after)
		for b in t["buildings"]:
			var bd: Dictionary = GameData.building(b)
			if bd.has("blocks") and t["buildings"].has(bd["blocks"]):
				fail("both exclusive buildings built", after)
	for o in d["objects"]:
		for s in o.get("guards", []):
			if int(s["count"]) <= 0:
				fail("guard stack with count <= 0", after)
	# Roaming bands (decision 0049): each on open ground of its own, within its leash.
	var band_cells := {}
	var leash := int(GameData.neutrals.get("bands", {}).get("leash", 4))
	for b in d.get("bands", []):
		var bp: Vector2i = b["pos"]
		if gs.move_cost(bp) < 0:
			fail("band on impassable ground", after)
		if band_cells.has(bp):
			fail("two bands on one hex", after)
		band_cells[bp] = true
		if gs.object_at(bp) != null or gs.town_at(bp) != null or gs.hero_at(bp) != null:
			fail("band shares a hex with a place, stronghold or hero", "%s after %s" % [bp, after])
		if Hex.distance(bp, b["home_pos"]) > leash:
			fail("band strayed past its leash", "%s from %s after %s" % [bp, b["home_pos"], after])
		if b["guards"].is_empty() or b["guards"].size() > max_stacks:
			fail("band with no stacks or too many", after)
		for s in b["guards"]:
			if int(s["count"]) <= 0:
				fail("band stack with count <= 0", after)
	if not d.get("monsters_roam", false) and not d.get("bands", []).is_empty():
		fail("bands in a game whose monsters do not roam", after)
	_check_winner(gs, after)
	_check_sight(gs, after)


## The game is over exactly when everyone left standing is on one team, and then that
## whole team wins, the fallen among it too, and nobody else does.
func _check_winner(gs: GameState, after: String) -> void:
	var d: Dictionary = gs.data
	var teams := {}
	var alive := 0
	for i in d["players"].size():
		if d["players"][i]["alive"]:
			alive += 1
			teams[gs.team_of(i)] = true
	var w := int(d["winner"])
	if teams.size() <= 1 and w < 0:
		fail("one team left but no winner", after)
	if w >= 0:
		if not d["players"][w]["alive"]:
			fail("winner is dead", after)
		if teams.size() > 1:
			fail("a winner while two teams still fight", after)
		var winners: Array = d.get("winners", [w])
		for i in d["players"].size():
			if gs.allied(i, w) != winners.has(i):
				fail("the winners are not the winner's whole team", "%s, winner %d, after %s" % [winners, w, after])
				break
	elif not d["players"][d["current"]]["alive"]:
		fail("current player is dead", after)


## A player whose turn it is has seen everything it and its living allies see now.
func _check_sight(gs: GameState, after: String) -> void:
	if gs.is_game_over():
		return
	var pi := gs.current_index()
	var explored: Dictionary = gs.player(pi)["explored"]
	var seen := gs.visible_cells(pi)
	for i in gs.data["players"].size():
		if i == pi or not gs.data["players"][i]["alive"] or not gs.allied(i, pi):
			continue
		for t in gs.towns_of(i):
			if not seen.has(t["pos"]):
				fail("an ally's stronghold is out of shared sight", after)
	for c in seen:
		if not explored.has(c):
			var src := []
			for h in gs.data["heroes"]:
				if h["alive"] and gs.allied(int(h["owner"]), pi) and Hex.distance(h["pos"], c) <= int(HeroStats.compute(h)["sight"]):
					src.append("hero %d %s owner %d at %s sight %d level %d skills %s" % [h["id"], h["class_id"], h["owner"], h["pos"], HeroStats.compute(h)["sight"], h["level"], h["skills"]])
			for t in gs.data["towns"]:
				if t["owner"] >= 0 and gs.allied(int(t["owner"]), pi) and Hex.distance(t["pos"], c) <= int(GameData.world["town_sight"]):
					src.append("town %s" % t["pos"])
			fail("a hex the player or an ally sees is not on the player's map", "%s after %s: %s" % [c, after, src])
			return


static func unique(a: Array) -> Array:
	var out: Array = []
	for x in a:
		if not out.has(x):
			out.append(x)
	return out
