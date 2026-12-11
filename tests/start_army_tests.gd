extends RefCounted
## The starting army of a new game is made by worth (decision 0045). Run by
## tests/run_tests.gd from test_handicap.

var t  # the test runner; t.check(cond, what)


func run(runner) -> void:
	t = runner
	var worth := {}
	for f in GameData.faction_ids():
		var gs := GameState.new_game("ember_reach", [{"name": "A", "faction": f}, {"name": "B", "faction": "space_marines" if f != "space_marines" else "orks"}], 7)
		var w := 0.0
		for s in gs.heroes_of(0)[0]["army"]:
			w += Balance.unit_value(String(s["unit"])) * int(s["count"])
		worth[f] = w
		t.check(gs.heroes_of(0)[0]["army"] == GameState.starting_army(f), "a new game's %s hero starts with GameState.starting_army" % f)
	var lo: float = worth.values().min()
	var hi: float = worth.values().max()
	t.check(hi <= lo * 1.2, "every faction starts with an army of about the same worth: %s" % str(worth))
	var target := float(GameData.world["start_army_worth"])
	for f in worth:
		t.check(absf(float(worth[f]) - target) <= target * 0.1, "%s's starting army is worth %d, about %d" % [f, int(worth[f]), int(target)])
