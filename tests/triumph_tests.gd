extends RefCounted
## Rules tests for triumph and ruin (decision 0037): what the scenes read from the game. Run by
## tests/run_tests.gd as test_triumph.

var t  # the test runner; t.check(cond, what)


func run(runner) -> void:
	t = runner
	stronghold_taken_says_which()
	neutral_stronghold_taken()


## The fall scene reads which stronghold fell, and whose banners come down and go up, from the
## message that tells of it: by siege and by walking into an empty one.
func stronghold_taken_says_which() -> void:
	var gs: GameState = t.new_game()
	var a: Dictionary = gs.heroes_of(0)[0]
	var town: Dictionary = gs.towns_of(1)[0]
	gs._kill_hero(gs.heroes_of(1)[0])
	town["garrison"] = [{"unit": "gretchin", "count": 5}]
	a["pos"] = t._free_beside(gs, town["pos"])
	a["move_left"] = 10
	a["army"] = [{"unit": "terminators", "count": 12}]
	var res := gs.move_hero(a, [town["pos"]])
	t.check(res["battle"] != null, "a siege")
	var events := gs.finish_battle(res["battle"], AutoResolver.new().resolve_now(res["battle"]))
	var taken: Array = events.filter(func(e): return String(e.get("title", "")) == "Stronghold taken")
	t.check(taken.size() == 1 and int(taken[0].get("town_id", -9)) == int(town["id"]) and int(taken[0].get("from", -9)) == 1 and int(taken[0].get("to", -9)) == 0,
		"a stormed stronghold's message says which it is, whose it was and whose it is")
	var gs2: GameState = t.new_game()
	var b: Dictionary = gs2.heroes_of(0)[0]
	var town2: Dictionary = gs2.towns_of(1)[0]
	gs2._kill_hero(gs2.heroes_of(1)[0])
	town2["garrison"] = []
	b["pos"] = t._free_beside(gs2, town2["pos"])
	b["move_left"] = 10
	var walked: Array = gs2.move_hero(b, [town2["pos"]])["events"]
	var taken2: Array = walked.filter(func(e): return e.has("town_id"))
	t.check(taken2.size() == 1 and int(taken2[0]["town_id"]) == int(town2["id"]) and int(taken2[0]["from"]) == 1 and int(taken2[0]["to"]) == 0,
		"so does one walked into empty")


## A neutral stronghold's message says it was nobody's (-1): its plain banners come down.
func neutral_stronghold_taken() -> void:
	var gs: GameState = t.four_seats([0, 1, 3], [0, 1, 3])
	var town = gs.town_at(Vector2i(31, 27))
	t.check(town != null and int(town["owner"]) == -1, "an empty seat's stronghold is neutral")
	if town == null:
		return
	var h: Dictionary = gs.heroes_of(0)[0]
	h["pos"] = t._free_beside(gs, town["pos"])
	h["move_left"] = 20
	h["army"] = [{"unit": "terminators", "count": 30}]
	var res := gs.move_hero(h, [town["pos"]])
	t.check(res["battle"] != null, "storming it is a siege")
	if res["battle"] == null:
		return
	var events := gs.finish_battle(res["battle"], AutoResolver.new().resolve_now(res["battle"]))
	var taken: Array = events.filter(func(e): return e.has("town_id"))
	t.check(int(town["owner"]) == 0 and taken.size() == 1 and int(taken[0]["from"]) == -1 and int(taken[0]["to"]) == 0,
		"its message says it was nobody's")
