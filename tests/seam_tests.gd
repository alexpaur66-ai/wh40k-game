extends RefCounted
## Rules tests that tests/run_tests.gd runs as test_seams (decision 0038): real saves of an
## older build loaded through the save slots and played on, and the checks that "test the
## tests" found missing, one rule of last night's features each. `t` is run_tests.gd,
## which counts the checks.

const Sanity := preload("res://tests/sanity.gd")
const TestEnv := preload("res://tests/test_env.gd")
## Saves written by main 4df76d2 (SAVE_VERSION 5) with tests/fixtures/make_fixtures.gd.
const FIXTURES := "res://tests/fixtures"

var t


func run(runner) -> void:
	t = runner
	_old_saves()
	_sight_follows_new_heroes()


# --- Found by the random test -------------------------------------------------

## A hero hired or revived in a stronghold sees further than its walls, and a hero who
## learns Scouting further than before: the land they see is on the map at once, not
## after their first step (rules_fuzz, seed 91008 with ai=1: a computer's new hero).
func _sight_follows_new_heroes() -> void:
	# Blood Axes heroes see two hexes further than others: further than the stronghold's walls.
	var gs := GameState.new_game("ember_reach", [{"name": "A", "faction": "orks", "subfaction": "blood_axes"}, {"name": "B", "faction": "sororitas"}], 9)
	var town: Dictionary = gs.towns_of(0)[0]
	var first: Dictionary = gs.heroes_of(0)[0]
	t.check(int(HeroStats.compute(first)["sight"]) > int(GameData.world["town_sight"]), "a Blood Axes hero sees further than a stronghold")
	gs.player(0)["res"]["req"] = 99999
	first["alive"] = false   # fallen: the stronghold is free to hire in
	first["pos"] = GameState.NOWHERE
	first["army"] = []
	gs.player(0)["explored"] = {}
	for c in gs.visible_cells(0):
		gs.player(0)["explored"][c] = true   # the stronghold's own view
	t.check(gs.hire_hero(town, String(GameData.factions["orks"]["hero_classes"][0])) == "", "a hero is hired")
	t.check(_unseen(gs, 0) == 0, "the land the hired hero sees is on the map at once (%d hexes missing)" % _unseen(gs, 0))
	var hired: Dictionary = gs.heroes_of(0)[0]
	hired["alive"] = false
	hired["pos"] = GameState.NOWHERE
	hired["army"] = []
	town["hired_today"] = false
	gs.player(0)["explored"] = {}
	for c in gs.visible_cells(0):
		gs.player(0)["explored"][c] = true
	t.check(gs.revive_hero(town, first) == "", "the fallen hero is revived")
	t.check(_unseen(gs, 0) == 0, "and what it sees is on the map at once (%d hexes missing)" % _unseen(gs, 0))
	gs.update_explored(0)
	first["pending_levels"] = 1
	first["offer"] = ["scouting", "logistics"]
	gs.choose_skill(first, 0)
	t.check(int(first["skills"].get("scouting", 0)) == 1 and _unseen(gs, 0) == 0, "a hero who learns Scouting sees further at once (%d hexes missing)" % _unseen(gs, 0))


func _unseen(gs: GameState, pi: int) -> int:
	var n := 0
	for c in gs.visible_cells(pi):
		if not gs.player(pi)["explored"].has(c):
			n += 1
	return n


# --- Old saves ---------------------------------------------------------------

## The three saves of build 4df76d2 (before save slots, seats, teams and map places): each
## is listed by the load window, loads, has every key a new game has, makes sense by the
## random test's checks, plays three more days, and saves and loads again unchanged.
func _old_saves() -> void:
	var old_dir := SaveSlots.dir
	var old_legacy := SaveSlots.legacy_path
	var old_campaign := Campaign.save_path
	var dir := "user://test_old_saves_%d" % OS.get_process_id()
	SaveSlots.dir = dir + "/saves"
	SaveSlots.legacy_path = dir + "/hotseat_save.tres"
	Campaign.save_path = dir + "/campaign_save.tres"
	DirAccess.make_dir_recursive_absolute(SaveSlots.dir)
	# Where that build kept them: the one hotseat save and the campaign's own save. The
	# skirmish is put in a slot without its summary, as a lost .info file would leave it.
	_copy("hotseat_save.save", SaveSlots.legacy_path)
	_copy("skirmish_day20.save", SaveSlots.path_of("save_old"))
	_copy("campaign_chapter4.save", Campaign.save_path)
	var listed := SaveSlots.list()
	var legacy: Array = listed.filter(func(i): return i["id"] == SaveSlots.LEGACY_ID)
	t.check(legacy.size() == 1 and legacy[0]["problem"] == "" and int(legacy[0]["day"]) == 8, "the old hotseat save is listed and loads: %s" % str(legacy))
	var slot: Array = listed.filter(func(i): return i["id"] == "save_old")
	t.check(slot.size() == 1 and slot[0]["problem"] == "" and int(slot[0]["day"]) == 20 and slot[0]["players"].size() == 2, "an old save in a slot is listed with its day and sides: %s" % str(slot))
	t.check(SaveSlots.list().size() == 2, "both are in the load window")
	var fresh := GameState.new_game("ember_reach", [{"name": "A", "faction": "sororitas"}, {"name": "B", "faction": "orks", "ai": "normal"}], 3)
	for case in [["the old hotseat save", SaveSlots.LEGACY_ID, false], ["an old skirmish against the computer", "save_old", false], ["an old campaign in chapter 4", "", true]]:
		var what: String = case[0]
		var gs: GameState = GameState.load_from(Campaign.save_path) if case[2] else SaveSlots.load_slot(String(case[1]))
		t.check(gs != null, "%s loads" % what)
		if gs == null:
			continue
		t.check(int(gs.data["version"]) == GameState.SAVE_VERSION, "%s is brought up to this version" % what)
		_same_shape(what, gs, fresh)
		if case[2]:
			t.check(Campaign.active(gs) and int(gs.data["campaign"]["chapter"]) == 4, "%s loads back into its campaign" % what)
		var san := Sanity.new()
		san.check(gs, "load")
		var start := int(gs.data["day"])
		var turns := 0
		while not gs.is_game_over() and int(gs.data["day"]) < start + 3 and turns < 40:
			AIPlayer.play_turn(gs)
			san.check(gs, "a turn on day %d" % gs.data["day"])
			if not gs.is_game_over():
				gs.end_turn()
				san.check(gs, "end of a turn on day %d" % gs.data["day"])
			turns += 1
		t.check(int(gs.data["day"]) >= start + 3 or gs.is_game_over(), "%s plays three more days (day %d to %d)" % [what, start, gs.data["day"]])
		t.check(san.count == 0, "%s still makes sense after three days: %s" % [what, str(san.fails.keys())])
		var id := SaveSlots.save_new(gs, "Three days on")
		var back := SaveSlots.load_slot(id)
		t.check(back != null and var_to_str(back.data) == var_to_str(gs.data), "%s, played on, saves and loads unchanged" % what)
	TestEnv.wipe(dir)
	SaveSlots.dir = old_dir
	SaveSlots.legacy_path = old_legacy
	Campaign.save_path = old_campaign


## Keys that a new game may hold and an old one may lack, because they are read with
## .get() and a default (a new optional key needs no new save version).
const OPTIONAL := {
	"game": [],
	"player": [],
	"hero": [],
	"town": [],
}


## An upgraded save has every key a new game has, in the game, each player, hero and town.
func _same_shape(what: String, gs: GameState, fresh: GameState) -> void:
	_keys(what, "game", gs.data, fresh.data)
	for p in gs.data["players"]:
		_keys(what, "player", p, fresh.data["players"][0])
	for h in gs.data["heroes"]:
		_keys(what, "hero", h, fresh.data["heroes"][0])
	for town in gs.data["towns"]:
		_keys(what, "town", town, fresh.data["towns"][0])


func _keys(what: String, kind: String, got: Dictionary, want: Dictionary) -> void:
	var missing: Array = []
	for k in want:
		if not got.has(k) and not OPTIONAL[kind].has(k):
			missing.append(k)
	t.check(missing.is_empty(), "%s: every %s has the keys of a new game's (missing %s)" % [what, kind, missing])


func _copy(file: String, to: String) -> void:
	var data := FileAccess.get_file_as_bytes("%s/%s" % [FIXTURES, file])
	var f := FileAccess.open(to, FileAccess.WRITE)
	f.store_buffer(data)
	f.close()

