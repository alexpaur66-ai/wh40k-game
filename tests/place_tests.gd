extends RefCounted
## Tests of decision 0050: Heroes 4's map places stand on every skirmish map, as near to every
## seat as to any other, and each faction's own building has its plot and its picture in the
## stronghold town. Run by tests/run_tests.gd as test_places_everywhere.

var t  # the test runner; t.check(cond, what)

const TESTS := [
	"every_map_has_the_places",
	"every_seat_walks_the_same_to_each_place",
	"the_places_work_on_the_new_maps",
	"each_faction_building_has_its_plot",
]

## The kinds of rule a map place has (data/world.json "kind"), each wanted on every map.
const KINDS := ["school", "blessing", "camp", "trade", "watchtower", "font"]


func run(runner) -> void:
	t = runner
	GameData.ensure_loaded()
	for name in TESTS:
		t.check(call(name) == true, "place test %s ran to its end" % name)


func _game(map_id: String) -> GameState:
	var m := GameData.load_map(map_id)
	var setups: Array = []
	for i in GameData.map_seats(m):
		setups.append({"name": "P%d" % i, "faction": GameData.faction_ids()[i % 4], "seat": i})
	return GameState.new_game(map_id, setups, 7)


func every_map_has_the_places() -> bool:
	for id in GameData.SKIRMISH_MAPS:
		var gs := _game(id)
		var seats: int = gs.data["players"].size()
		var count := {}
		for o in gs.data["objects"]:
			var kind := String(GameData.world["objects"].get(o["type"], {}).get("kind", ""))
			count[kind] = int(count.get(kind, 0)) + 1
		for kind in KINDS:
			t.check(int(count.get(kind, 0)) >= seats, "%s: a place of the kind %s for each of its %d seats (%d)" % [id, kind, seats, int(count.get(kind, 0))])
			t.check(int(count.get(kind, 0)) % seats == 0, "%s: as many %s places for one seat as for another" % [id, kind])
	return true


## The cost of the cheapest march from `from` to every cell, with the game's own move costs; a
## march ends on a place or a stronghold, never walks through one (as GameState's paths do).
func _walks(gs: GameState, from: Vector2i) -> Dictionary:
	var dist := {from: 0}
	var open: Array = [from]
	while not open.is_empty():
		var best := 0
		for i in open.size():
			if int(dist[open[i]]) < int(dist[open[best]]):
				best = i
		var cur: Vector2i = open[best]
		open.remove_at(best)
		if cur != from and (gs.object_at(cur) != null or gs.town_at(cur) != null):
			continue
		for n: Vector2i in Hex.neighbors(cur):
			var c := gs.move_cost(n)
			if c <= 0:
				continue
			var d := int(dist[cur]) + c
			if d < int(dist.get(n, 1 << 30)):
				if not dist.has(n):
					open.append(n)
				dist[n] = d
	return dist


func every_seat_walks_the_same_to_each_place() -> bool:
	for id in GameData.SKIRMISH_MAPS:
		var gs := _game(id)
		var walks: Array = []
		for p in gs.data["players"].size():
			walks.append(_walks(gs, gs.towns_of(p)[0]["pos"]))
		var types := {}
		for o in gs.data["objects"]:
			if KINDS.has(String(GameData.world["objects"].get(o["type"], {}).get("kind", ""))) or o["type"] == "proving_ground":
				types[o["type"]] = true
		for type in types:
			var nearest: Array = []
			for w: Dictionary in walks:
				var best := 1 << 30
				for o in gs.data["objects"]:
					if o["type"] == type and w.has(o["pos"]):
						best = mini(best, int(w[o["pos"]]))
				nearest.append(best)
			t.check(nearest.max() < (1 << 30), "%s: every seat can reach a %s" % [id, type])
			t.check(nearest.max() == nearest.min(), "%s: every seat walks the same to its nearest %s %s" % [id, type, str(nearest)])
	return true


## The places do on the new maps what they do on The Ember Reach (tested there in run_tests'
## test_map_places): a quick look at the relay and the nexus on the Four Spires.
func the_places_work_on_the_new_maps() -> bool:
	var gs := _game("four_spires")
	var h: Dictionary = gs.heroes_of(0)[0]
	var relay = null
	var nexus = null
	var best := 1 << 30
	var w := _walks(gs, gs.towns_of(0)[0]["pos"])
	for o in gs.data["objects"]:
		if o["type"] == "auspex_relay" and int(w.get(o["pos"], 1 << 30)) < best:
			best = int(w[o["pos"]])
			relay = o
		if o["type"] == "warp_nexus" and nexus == null:
			nexus = o
	t.check(relay != null and nexus != null, "the Four Spires have a relay and a nexus")
	if relay == null or nexus == null:
		return true
	var far: Vector2i = relay["pos"] + Vector2i(8, 0)
	gs._visit(h, relay)
	t.check(gs.data["players"][0]["explored"].has(far), "the seat's own relay uncovers the land around it")
	h["pp"] = 0
	gs._visit(h, nexus)
	t.check(Powers.max_points(h) > 0 and Powers.points(h) == Powers.max_points(h), "the warp nexus refills a hero's power")
	return true


func each_faction_building_has_its_plot() -> bool:
	var layout = load("res://scripts/ui/town_layout.gd")
	t.check(layout != null, "the town layout loads")
	if layout == null:
		return true
	var consts: Dictionary = layout.get_script_constant_map()
	var plots: Dictionary = consts.get("PLOTS", {})
	var towns: Dictionary = consts.get("TOWNS", {})
	for bid in GameData.world["buildings"]:
		var f := String(GameData.building(bid).get("faction", ""))
		if f == "":
			continue
		var plot := ""
		for pid in plots:
			if plots[pid]["buildings"].has(bid):
				plot = pid
		t.check(plot == "faction_building", "%s stands on the faction building plot (%s)" % [bid, plot])
		var info: Dictionary = towns.get(f, {}).get("buildings", {}).get(bid, {})
		var r: Rect2 = info.get("rect", Rect2())
		t.check(r.size.x > 50.0 and Rect2(0, 0, 1600, 900).encloses(r), "%s has its place on the %s town screen (%s)" % [bid, f, str(r)])
		t.check(ResourceLoader.exists("res://assets/gen/town/%s_%s.webp" % [f, bid]), "%s has its rendered picture" % bid)
		# Only its own faction's town has it: no other town draws it.
		for other in towns:
			if other != f:
				t.check(not towns[other].get("buildings", {}).has(bid), "the %s town has no %s" % [other, bid])
	return true
