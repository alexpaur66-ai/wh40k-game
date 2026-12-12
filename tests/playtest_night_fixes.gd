extends RefCounted
## Part of the UI smoke test, run by tests/ui_smoke.gd: three small fixes from the play-test
## of the evening build of 12 December 2026 (findings in testing/2026-12-12-play-test), done
## the night after in main.gd.
##   F28  Day 1 of a game of allied people: the first handover said "Your ally hands you the
##        field." though nobody had played yet.
##   F29  After a retreat from a lair's battlefield the camera stayed at the lair and the
##        march's path to it was drawn again from the stronghold.
##   F30  The "A level gained" hint stayed on the map after the level-up ceremony.

var t
var main: Node
var _prefs: GDScript = load("res://scripts/ui/prefs.gd")


func run(smoke) -> bool:
	t = smoke
	main = t.main
	t._check(main.modal_count == 0 and not main.busy, "the night's play-test checks start with nothing open")
	if main.gs == null:
		t._check(false, "the night's play-test checks need a game")
		return false
	_handover_lines()
	await _level_hint_goes()
	await _retreat_brings_the_camera_home()
	t._check(main.modal_count == 0 and not main.busy, "the night's play-test checks leave nothing open")
	return true


## F28: what the handover card says, for allied people and for foes.
func _handover_lines() -> void:
	var keep: GameState = main.gs
	var allies := GameState.new_game("four_spires", [
		{"name": "Ana", "faction": "sororitas", "seat": 0, "team": 0},
		{"name": "Ben", "faction": "chaos", "seat": 1, "team": 0},
		{"name": "Iron", "faction": "orks", "seat": 2, "team": 2, "ai": "normal"}])
	var people := AIPlayer.humans(allies)
	t._check(people.size() == 2 and AIPlayer.watcher(allies) >= 0, "two allied people share one view")
	if people.size() == 2:
		main.gs = allies
		allies.data["day"] = 1
		allies.data["current"] = int(people[0])
		var first: String = main.handover_line(false)
		allies.data["current"] = int(people[1])
		var second: String = main.handover_line(false)
		allies.data["day"] = 2
		allies.data["current"] = int(people[0])
		var next_day: String = main.handover_line(false)
		var week: String = main.handover_line(true)
		main.gs = keep
		t._check(first == "The crusade begins.", "day 1: the first of the allies begins the crusade (got \"%s\")" % first)
		t._check(second == "Your ally hands you the field.", "day 1: the second is handed the field by the first (got \"%s\")" % second)
		t._check(next_day == "Your ally hands you the field.", "day 2: the first is handed the field too (got \"%s\")" % next_day)
		t._check(week.begins_with("A new week"), "a new week is still told as a new week")
	var foes := GameState.new_game("ember_reach", [
		{"name": "Ana", "faction": "sororitas", "seat": 0, "team": 0},
		{"name": "Ben", "faction": "chaos", "seat": 1, "team": 1}])
	main.gs = foes
	foes.data["day"] = 1
	foes.data["current"] = 0
	var hidden: String = main.handover_line(false)
	main.gs = keep
	t._check(hidden == "Other players, look away.", "people who are foes still look away on day 1 (got \"%s\")" % hidden)


## F30: the level-up ceremony opens with its hint, and the hint goes when the ceremony does.
func _level_hint_goes() -> void:
	var gs: GameState = main.gs
	var heroes := gs.heroes_of(gs.current_index()).filter(func(x): return x["alive"])
	if heroes.is_empty():
		t._check(false, "a hero for the level-up hint")
		return
	var h: Dictionary = heroes[0]
	var hints_were: bool = _prefs.hints_on()
	var seen_were: Dictionary = (_prefs.value("hints_seen") as Dictionary).duplicate(true)
	var seen: Dictionary = seen_were.duplicate(true)
	var who := String(gs.current_player()["name"]).strip_edges().to_lower()
	var mine: Array = (seen.get(who, []) as Array).duplicate()
	mine.erase("level_up")
	seen[who] = mine
	_prefs.set_value("hints_seen", seen)
	_prefs.set_value("hints", true)
	Hints.clear()
	var level_was: int = int(h["level"])
	gs.grant_xp(h, 1)
	while int(h["level"]) == level_was:
		gs.grant_xp(h, 100)
	var up := func(): await main._resolve_level_ups(h)
	up.call()
	await t._frames(8)
	t._check(Hints.showing(), "the level-up ceremony opens with its hint card")
	var shown_over_ceremony: bool = Hints.showing() and Hints._owner != null
	t._check(shown_over_ceremony, "the level-up hint belongs to the ceremony")
	for _i in 12:
		if main.modal_count == 0:
			break
		t._press_first_dialog_option()
		await t._frames(8)
	await t._until(func(): return main.modal_count == 0, 300)
	await t._frames(6)
	t._check(not Hints.showing(), "the level-up hint is gone once the ceremony is over (F30)")
	Hints.clear()
	_prefs.set_value("hints_seen", seen_were)
	_prefs.set_value("hints", hints_were)


## F29: a hero that sounds the retreat on a lair's battlefield is followed home by the
## camera, and the march's path to the lair is not drawn again.
func _retreat_brings_the_camera_home() -> void:
	var gs: GameState = main.gs
	var me := gs.current_index()
	var homes := gs.towns_of(me)
	var heroes := gs.heroes_of(me).filter(func(x): return x["alive"])
	if homes.is_empty() or heroes.is_empty():
		t._check(false, "a hero and a stronghold for the retreat")
		return
	var h: Dictionary = heroes[0]
	var home: Dictionary = homes[0]
	gs.data["bands"] = []
	# A lair some way from the stronghold with a free hex beside it.
	var lair = null
	var beside = null
	for o in gs.data["objects"]:
		if GameData.object_def(o["type"]).get("kind", "") != "lair" or not gs.is_guarded(o):
			continue
		if Hex.distance(o["pos"], home["pos"]) < 4:
			continue
		for n in Hex.neighbors(o["pos"]):
			if gs.move_cost(n) > 0 and gs.hero_at(n) == null and gs.town_at(n) == null and gs.object_at(n) == null:
				beside = n
				break
		if beside != null:
			lair = o
			break
	if lair == null:
		t._check(false, "a guarded lair for the retreat")
		return
	var hints_were: bool = _prefs.hints_on()
	_prefs.set_value("hints", false)
	Hints.clear()
	h["pos"] = beside
	h["move_left"] = 30
	var unit_id := ""
	for st in h["army"]:
		unit_id = String(st["unit"])
		break
	if unit_id == "":
		for u in GameData.units:
			if String(GameData.units[u].get("faction", "")) == String(gs.current_player()["faction"]):
				unit_id = String(u)
				break
	h["army"] = [{"unit": unit_id, "count": 2}]
	gs.update_explored(me)
	main._select_hero(int(h["id"]), true)
	await t._frames(4)
	var march := func(): await main._move_selected([lair["pos"]])
	march.call()
	await t._until(func(): return t._has_button("Attack!"), 300)
	t._check(t._press("Attack!"), "the hero attacks the lair")
	await t._until(func(): return t._has_button("Retreat"), 1200)
	t._check(t._press("Retreat"), "the battlefield offers the retreat")
	await t._frames(4)
	t._check(t._press("Sound retreat!"), "the retreat is sounded")
	await t._until(func(): return t._has_button("Continue  [Space]"), 1200)
	t._press("Continue  [Space]")
	for _i in 10:
		await t._frames(10)
		if not main.busy and main.modal_count == 0:
			break
		if not (t._press("Continue") or t._press("OK")):
			t._press_first_dialog_option()
	await t._until(func(): return not main.busy and main.modal_count == 0, 300)
	await t._frames(4)
	t._check(h["alive"] and gs.town_at(h["pos"]) != null, "the hero escaped to a stronghold")
	var want: Vector2 = main.map_view.cell_center(h["pos"]) + main._field_offset()
	var at_lair: Vector2 = main.map_view.cell_center(lair["pos"]) + main._field_offset()
	t._check(main.camera.position.distance_to(want) < main.camera.position.distance_to(at_lair), "the camera goes to the stronghold, not the lair (F29)")
	t._check(main.map_view.path_preview.is_empty(), "no path to the lair is drawn after the retreat (F29)")
	_prefs.set_value("hints", hints_were)
