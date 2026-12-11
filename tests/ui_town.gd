extends RefCounted
## Part of the UI smoke test for decision 0043 (Saša's play-test of the town screen, 11
## December): the Build window shows every building in one window, without scrolling, for
## every faction, built or not; a right-click on a building opens it up close in a window,
## with its troops, and Esc, a click or letting go of a held right button closes it; the
## garrison and the visiting army stand in the town as battle models, and a stack recruited
## or moved across walks to its place. Run by tests/ui_smoke.gd while the stronghold is open
## with its hero inside; `t` is that script, which has the helpers.

var t
var main: Node


func run(smoke, tw: Control) -> void:
	t = smoke
	main = t.main
	var gs: GameState = main.gs
	var town: Dictionary = tw.town
	var keep_faction: String = town["faction"]
	var keep_built: Array = town["buildings"].duplicate()
	var keep_today: bool = town["built_today"]
	tw.close_panel()

	# The Build window: every building the faction may raise has its card, and the window
	# fits on the screen without a scroll bar, empty or grown, for every faction.
	for f in ["sororitas", "space_marines", "orks", "chaos"]:
		town["faction"] = f
		for state in ["empty", "grown"]:
			town["buildings"] = [] if state == "empty" else ["dwelling_1", "dwelling_2b", "dwelling_3", "dwelling_4b", "treasury", "walls", "power_hall_1", "relic_vault"]
			town["built_today"] = state == "grown"
			tw.show_panel("build")
			await t._frames(2)
			var box: Control = tw._panel_box
			var r: Rect2 = _on_town(box, tw)
			t._check(Rect2(0, 0, 1600, 900).encloses(r), "%s's Build window (%s) fits on the screen: %s" % [f, state, str(r)])
			t._check(box.find_children("*", "ScrollContainer", true, false).is_empty(), "%s's Build window (%s) needs no scrolling" % [f, state])
			var missing: Array = []
			for bid in GameData.world["buildings"]:
				if GameData.building_allowed(bid, f) and box.find_child("Card_" + bid, true, false) == null:
					missing.append(bid)
			t._check(missing.is_empty(), "%s's Build window (%s) shows every building: missing %s" % [f, state, str(missing)])
			tw.close_panel()
	town["faction"] = keep_faction
	town["buildings"] = keep_built
	town["built_today"] = keep_today
	tw.show_panel("build")
	await t._frames(2)
	await t._shot_as("town_build_all_in_one")

	# A right-click on a dwelling's card: the building up close, with its troops.
	var card: Control = tw._panel_box.find_child("Card_dwelling_2", true, false)
	t._check(card != null, "the barracks has a card in the Build window")
	if card != null:
		_click(card.get_global_rect().get_center(), MOUSE_BUTTON_RIGHT, true)
		await t._frames(3)
		t._check(tw._zoom != null, "a right-click on a building opens it up close")
		_click(card.get_global_rect().get_center(), MOUSE_BUTTON_RIGHT, false)
		await t._frames(2)
		t._check(tw._zoom != null, "a quick right-click leaves the close-up open")
		if tw._zoom != null:
			var win: Control = tw._zoom.find_child("CloseUpWindow", true, false)
			t._check(win != null and Rect2(0, 0, 1600, 900).encloses(_on_town(win, tw)), "the close-up fits on the screen")
			t._check(not win.find_children("Troop_*", "", true, false).is_empty(), "the close-up shows the dwelling's troops")
			t._check(not win.find_children("TownSpot*", "", true, false).is_empty(), "the close-up shows the building where it stands in the town")
			await t._shot_as("town_close_up")
		var esc := InputEventAction.new()
		esc.action = "ui_cancel"
		esc.pressed = true
		main.get_viewport().push_input(esc, true)
		await t._frames(2)
		t._check(tw._zoom == null and tw.panel == "build", "Esc closes the close-up and leaves the Build window open")
		# The blank room above a stretched card's price takes the right-click too, and a click
		# on the blank part of the close-up's text closes it.
		var tall: Control = tw._panel_box.find_child("Card_dwelling_3", true, false)
		var gap: Control = tall.find_child("Fill", true, false) if tall != null else null
		t._check(gap != null and gap.size.y > 8.0, "a single-troop dwelling's card has room above its price")
		if gap != null:
			_click(gap.get_global_rect().get_center(), MOUSE_BUTTON_RIGHT, true)
			await t._frames(2)
			_click(gap.get_global_rect().get_center(), MOUSE_BUTTON_RIGHT, false)
			await t._frames(2)
			t._check(tw._zoom != null, "a right-click on the blank part of a card opens the close-up")
			var blank: Control = tw._zoom.find_child("Fill", true, false) if tw._zoom != null else null
			if blank != null:
				_click(blank.get_global_rect().get_center(), MOUSE_BUTTON_LEFT, true)
				await t._frames(2)
			t._check(tw._zoom == null, "a click on the blank part of the close-up closes it")
		# Held down and let go: the look is over, as in Heroes.
		tw.show_close_up("treasury")
		tw._zoom_since -= 1000
		_click(tw.get_global_rect().get_center(), MOUSE_BUTTON_RIGHT, false)
		await t._frames(2)
		t._check(tw._zoom == null, "letting go of a held right button closes the close-up")
		tw.show_close_up("relic_vault")
		await t._frames(2)
		_click(tw.get_global_rect().position + Vector2(30, 120), MOUSE_BUTTON_LEFT, true)
		await t._frames(2)
		t._check(tw._zoom == null, "a click closes the close-up")
	tw.close_panel()

	# The garrison and the visiting army stand in the town as battle models.
	var standing: TownMuster = tw._standing
	var hero = gs.hero_at(town["pos"])
	var want: int = town["garrison"].filter(func(s): return _has_figure(String(s["unit"]))).size()
	if hero != null:
		want += 1 + hero["army"].filter(func(s): return _has_figure(String(s["unit"]))).size()
	t._check(_live(standing).size() == want and want > 0, "the garrison and the visiting army stand in the town (%d of %d)" % [_live(standing).size(), want])
	for s in _live(standing):
		var p: Vector2 = TownLife.to_screen(Vector3(s.home.x, s.home.y, 0))
		t._check(Rect2(0, 64, 1600, 900 - 64 - 168).has_point(p), "%s stands where it can be seen (%s)" % [s.key, str(p)])
	# A stack moved from the hero to the garrison crosses the road to its new place (the
	# muster is shown the move; the game itself is left as it was).
	if hero != null and not hero["army"].is_empty() and _has_figure(String(hero["army"][0]["unit"])):
		var before := _live(standing).size()
		var garrison: Array = town["garrison"].duplicate(true)
		var moved: Dictionary = hero["army"][0].duplicate()
		garrison.append(moved)
		var h2: Dictionary = hero.duplicate()
		h2["army"] = hero["army"].slice(1)
		standing.set_troops(garrison, h2, town["buildings"])
		await t._frames(2)
		var marching := _live(standing).filter(func(s): return not s.path.is_empty())
		t._check(marching.size() >= 1 and _live(standing).size() == before, "a stack moved to the garrison marches across to its place (%d marching)" % marching.size())
		t._check(marching.any(func(s): return s.key == String(moved["unit"])), "the one marching is the stack moved")
		tw.refresh()
	# Walkers are drawn as battle models where one is painted.
	var models := 0
	for w in tw.scene.life.walkers:
		if not w.rig.cutout:
			models += 1
	t._check(models >= 1, "the town's walkers are battle models (%d of %d)" % [models, tw.scene.life.walkers.size()])
	await t._frames(30)
	await t._shot_as("town_troops_standing")


func _click(at: Vector2, button: MouseButton, pressed: bool) -> void:
	var ev := InputEventMouseButton.new()
	ev.button_index = button
	ev.pressed = pressed
	ev.position = at
	ev.global_position = at
	main.get_viewport().push_input(ev, true)


## Where a control stands on the town screen (which the game may show anywhere in its window).
func _on_town(c: Control, tw: Control) -> Rect2:
	var r := c.get_global_rect()
	r.position -= tw.get_global_rect().position
	return r


func _has_figure(id: String) -> bool:
	return not Art.figure(id).is_empty() or Art.cutout(id) != null


func _live(m: TownMuster) -> Array:
	return m.stands.filter(func(s): return is_instance_valid(s) and not s.leaving)
