extends SceneTree
## Writes the old saves kept in this folder, with the game as it was on main 4df76d2
## (11 December 2026, SAVE_VERSION 5, before save slots, seats and map places). Not a
## test: run it on that build, so that the files are what that build itself wrote.
##   git worktree add /tmp/old 4df76d2 && cp tests/fixtures/make_fixtures.gd /tmp/old/tests/
##   godot --headless --path /tmp/old --import
##   godot --headless --path /tmp/old -s res://tests/make_fixtures.gd -- out=/abs/path/tests/fixtures
## Every side is played by the computer and the people's sides are handed back to people
## before saving, as their turns would leave them. It uses only calls that both builds have.
## "tag=v8" writes the same saves with "v8_" before each name, for a later build's saves kept
## beside these (the version 8 ones were written on main ba33bc2, decision 0049).

var out := ""
var tag := ""


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("out="):
			out = a.substr(4)
		elif a.begins_with("tag="):
			tag = a.substr(4) + "_"
	GameData.ensure_loaded()
	print("save version of this build: %d" % GameState.SAVE_VERSION)
	# The old "Save game" button wrote the one hotseat save: two people, early in a game.
	_skirmish("hotseat_save.save", "ember_reach", [{"name": "Ana", "faction": "sororitas", "hero_class": "canoness"},
		{"name": "Ben", "faction": "chaos", "hero_class": "sorcerer"}], [], 8, 41)
	# A person against the Hard computer near day 20, written the same way.
	_skirmish("skirmish_day20.save", "ember_reach", [{"name": "Ana", "faction": "space_marines", "hero_class": "librarian"},
		{"name": "Iron", "faction": "orks", "hero_class": "warboss", "ai": "hard"}], [1], 20, 7)
	_campaign("campaign_chapter4.save", 4, 6)
	quit(0)


## Plays a skirmish with the computer on every side until `day`, then saves it with only
## the seats in `computers` left to the computer.
## The first seed from `seed` on whose game is still going at `day` is kept.
func _skirmish(file: String, map_id: String, setups: Array, computers: Array, day: int, seed: int) -> void:
	var gs: GameState = null
	for s in range(seed, seed + 20):
		gs = GameState.new_game(map_id, setups, s)
		for p in gs.data["players"]:
			p["ai"] = "normal" if String(p.get("ai", "")) == "" else p["ai"]
		_play_until(gs, day)
		if not gs.is_game_over():
			break
	for i in gs.data["players"].size():
		if not computers.has(i):
			gs.data["players"][i]["ai"] = ""
			gs.data["players"][i].erase("ai_mem")
	_save(gs, file)


## Plays a two-player campaign by the computer to the start of chapter `chapter`, then
## `days` days into it, and saves it as the campaign keeps itself.
func _campaign(file: String, chapter: int, days: int) -> void:
	var gs := Campaign.start([{"name": "Ana", "faction": "sororitas", "ai": "normal"}, {"name": "Ben", "faction": "orks", "ai": "normal"}], 303)
	while int(gs.data["campaign"]["chapter"]) < chapter:
		_play_until(gs, 25)
		if not gs.is_game_over():
			gs.data["winner"] = 0
		var c: Dictionary = gs.data["campaign"]
		Campaign.chapter_finished(gs, int(gs.data["winner"]))
		gs = Campaign.next_chapter(c, 900 + int(c["chapter"]))
	_play_until(gs, int(gs.data["day"]) + days)
	for p in gs.data["players"]:
		p["ai"] = ""
		p.erase("ai_mem")
	for cp in gs.data["campaign"]["players"]:
		cp["ai"] = ""
	_save(gs, file)


func _play_until(gs: GameState, day: int) -> void:
	while not gs.is_game_over() and int(gs.data["day"]) < day:
		AIPlayer.play_turn(gs)
		if not gs.is_game_over():
			gs.end_turn()


func _save(gs: GameState, file: String) -> void:
	var path := "%s/%s%s" % [out, tag, file]
	var err := gs.save_to(path)
	print("%s: version %d, day %d, winner %d, %s" % [file, gs.data["version"], gs.data["day"], gs.data["winner"], "saved" if err == OK else "error %d" % err])
