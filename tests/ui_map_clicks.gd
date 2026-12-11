extends RefCounted
## Part of the UI smoke test for decision 0042, the map's clicks as in Heroes: the card a
## right-click shows (PlaceInfo) for a lair, your stronghold, an enemy stronghold and hero
## in and out of sight, land never seen and bare land; that it tells no more than the map
## already does; that any click or key puts it away and a right-click elsewhere shows the
## next place; that a planned road stays. Then the double-click on your own stronghold,
## which enters it with moves or without and never marches, while a single click on the end
## of the road still marches. Then the edge pan, which stays still without a screen. Run by
## tests/ui_smoke.gd after its extras; `t` is that script, which has the helpers.

var t
var main: Node
var _errors := ErrorCounter.new()


class ErrorCounter:
	extends Logger
	var count := 0

	func _log_error(_function: String, _file: String, _line: int, _code: String, _rationale: String, _editor_notify: bool, error_type: int, _script_backtraces: Array[ScriptBacktrace]) -> void:
		if error_type == ERROR_TYPE_SCRIPT:
			count += 1


func run(smoke) -> bool:
	t = smoke
	main = t.main
	OS.add_logger(_errors)
	var gs: GameState = main.gs
	t._check(gs != null and main.modal_count == 0, "a game is open for the map's clicks")
	if gs == null:
		return false
	var pi := gs.current_index()
	var foe := 1 - pi
	var town: Dictionary = gs.towns_of(pi)[0]
	var faction := String(gs.player(pi)["faction"])

	# A hero of ours a few steps from the stronghold, chosen, with moves.
	var cls := ""
	for id in GameData.hero_classes:
		if String(GameData.hero_classes[id].get("faction", "")) == faction and id != "chaos_spawn":
			cls = id
			break
	var h: Dictionary = gs._create_hero(pi, cls, town["pos"])
	h["army"] = [{"unit": GameData.factions[faction]["units"][0], "count": 12}]
	var near := _spot_near(gs, h, 3, 6)
	h["pos"] = near
	h["move_left"] = 20
	gs.update_explored(pi)
	main._select_hero(h["id"], true)
	await t._frames(3)

	# --- What the card says ---
	var unseen := _unexplored(gs, pi)
	var parts := PlaceInfo.sections(gs, pi, unseen, h)
	t._check(parts.size() == 1 and parts[0]["kind"] == "unexplored", "land never seen says only that it is unexplored")

	var home := PlaceInfo.sections(gs, pi, town["pos"], h)
	var home_town := _part(home, "town")
	t._check(not home_town.is_empty() and String(home_town["text"]).contains("Double-click"), "your stronghold says a double-click enters it")
	town["garrison"] = [{"unit": GameData.factions[faction]["units"][0], "count": 7}]
	home_town = _part(PlaceInfo.sections(gs, pi, town["pos"], h), "town")
	t._check(home_town.has("army") and home_town["army"]["exact"], "your own garrison is counted exactly")
	t._check(home_town["threat"].is_empty(), "and there is no threat in your own stronghold")
	t._check(_part(home, "land").get("lines", []).any(func(l): return String(l).contains("can be there today")), "the chosen hero's road there is told")

	var lair = null
	for o in gs.data["objects"]:
		if GameData.object_def(o["type"])["kind"] == "lair" and not o["cleared"]:
			lair = o
			break
	t._check(lair != null, "the map holds a lair")
	if lair != null:
		gs.player(pi)["explored"][lair["pos"]] = true
		var lp := _part(PlaceInfo.sections(gs, pi, lair["pos"], h), "place")
		t._check(lp.get("title", "") == GameData.object_def(lair["type"])["name"], "a lair's card names it")
		t._check(lp.has("army") and not lp["army"]["exact"] and lp["army"]["stacks"].size() == lair["guards"].size(), "its guards are shown, sized in words")
		t._check(not lp["threat"].is_empty() and lp["lines"].any(func(l): return String(l).contains("Threat for")), "and the threat to the chosen hero")
		t._check(PlaceInfo.short_size(14) == "Pack" and PlaceInfo.short_size(3) == "Few" and PlaceInfo.short_size(250) == "Legion", "a stack's size in one word for a card's corner")

	# An enemy hero out of sight is not given away; in sight it is shown, its troops in words.
	var enemy: Dictionary = gs._create_hero(foe, _class_of(String(gs.player(foe)["faction"])), gs.towns_of(foe)[0]["pos"])
	enemy["army"] = [{"unit": GameData.factions[String(gs.player(foe)["faction"])]["units"][0], "count": 33}]
	var hidden := _hidden_cell(gs, pi)
	enemy["pos"] = hidden
	t._check(_part(PlaceInfo.sections(gs, pi, hidden, h), "hero").is_empty(), "an enemy hero out of sight is not shown")
	var beside: Vector2i = Hex.neighbors(h["pos"]).filter(func(c): return gs.move_cost(c) > 0 and not gs._is_stop(c) and gs.hero_at(c) == null)[0]
	enemy["pos"] = beside
	var ep := _part(PlaceInfo.sections(gs, pi, beside, h), "hero")
	t._check(not ep.is_empty() and not ep["army"]["exact"], "an enemy hero in sight is shown, its troops in words")
	t._check(not ep["threat"].is_empty(), "with the threat to the chosen hero")
	var foe_town: Dictionary = gs.towns_of(foe)[0]
	if not gs.visible_cells(pi).has(foe_town["pos"]):
		gs.player(pi)["explored"][foe_town["pos"]] = true
		var ft := _part(PlaceInfo.sections(gs, pi, foe_town["pos"], h), "town")
		t._check(not ft.has("army") and ft["lines"].any(func(l): return String(l).contains("not known")), "an enemy garrison out of sight is not known")

	# --- The card on the screen ---
	var path_before: Array = []
	main._on_hex_clicked(town["pos"])   # a planned road into the stronghold (a call, not the mouse)
	await t._frames(2)
	path_before = main.map_view.path_preview.duplicate()
	t._check(not path_before.is_empty() and path_before[-1] == town["pos"], "a road to the stronghold is planned")
	main._on_hex_right_clicked(beside)
	await t._frames(3)
	var card: Node = _card()
	t._check(card != null and main.modal_count == 1, "a right-click shows the place's card")
	t._check(card != null and _text_under(card).contains(String(enemy["name"])), "naming the hero there")
	t._check(main.map_view.path_preview == path_before, "and the planned road stays")
	await t._shot_as("place_card_enemy_hero")
	# A right-click on another place, while the card is open, shows that place.
	if card != null:
		var at: Vector2 = main.map_view.get_global_transform_with_canvas() * main.map_view.cell_center(town["pos"])
		card._gui_input(_mouse(MOUSE_BUTTON_RIGHT, at))
		await t._frames(3)
		var next: Node = _card()
		t._check(next != null and next != card and main.modal_count == 1, "a right-click elsewhere shows the next place")
		t._check(next != null and _text_under(next).contains(String(town["name"])), "the stronghold under it")
		await t._shot_as("place_card_own_town")
		next._gui_input(_mouse(MOUSE_BUTTON_LEFT, Vector2(20, 300)))
		await t._frames(2)
		t._check(_card() == null and main.modal_count == 0, "a click puts the card away")
		t._check(main.map_view.path_preview == path_before and h["pos"] == near, "and does nothing else")
	if lair != null:
		main.show_place_info(lair["pos"], Vector2(700, 380))
		await t._frames(3)
		t._check(_card() != null and _text_under(_card()).contains("Threat for"), "a lair's card shows its guards and the threat")
		await t._shot_as("place_card_lair")
		var esc := InputEventKey.new()
		esc.keycode = KEY_ESCAPE
		esc.pressed = true
		_card()._input(esc)
		await t._frames(2)
		t._check(_card() == null and main.modal_count == 0, "Esc puts the card away")
		t._check(main.map_view.path_preview == path_before, "and leaves the road for the next Esc")
	unseen = _unexplored(gs, pi)
	main.show_place_info(unseen, Vector2(500, 500))
	await t._frames(3)
	t._check(_card() != null and _text_under(_card()).contains("Unexplored"), "land never seen has a card too")
	await t._shot_as("place_card_unexplored")
	_card().close()
	await t._frames(2)
	var bare := _spot_near(gs, h, 1, 4)
	main.show_place_info(bare, Vector2(900, 300))
	await t._frames(3)
	t._check(_card() != null and _text_under(_card()).contains(GameData.terrain(gs.terrain_at(bare))["name"]), "bare land names its ground")
	await t._shot_as("place_card_land")
	_card().close()
	await t._frames(2)
	main.show_place_info(h["pos"], Vector2(420, 420))
	await t._frames(3)
	t._check(_card() != null and _text_under(_card()).contains("Moves left today") and _text_under(_card()).contains("12 "), "your own hero's card counts its troops and moves")
	await t._shot_as("place_card_own_hero")
	_card().close()
	await t._frames(2)
	t._check(main.modal_count == 0, "nothing left open after the cards")

	# --- Double-click on your own stronghold ---
	enemy["alive"] = false
	h["move_left"] = 20
	main._select_hero(h["id"], false)
	main._on_hex_clicked(town["pos"])     # the road again
	await t._frames(2)
	_mouse_click(false)
	main._on_hex_clicked(town["pos"])     # a click of the mouse on the road's end: it waits
	await t._frames(2)
	t._check(h["pos"] == near and not main.busy, "a click on the road's end into your stronghold waits for a second click")
	_mouse_click(true)
	main._on_hex_clicked(town["pos"])     # and the second click of a double-click
	await t._frames(3)
	t._check(main.town_window != null, "a double-click on your stronghold enters it")
	await t._shot_as("double_click_town")
	await main.get_tree().create_timer(main.DOUBLE_CLICK_WAIT + 0.2).timeout
	t._check(h["pos"] == near and h["move_left"] == 20, "and the hero has not marched there")
	main._close_town()
	await t._frames(2)
	# With no moves left the double-click enters it too.
	h["move_left"] = 0
	main._select_hero(h["id"], false)
	_mouse_click(false)
	main._on_hex_clicked(town["pos"])
	await t._frames(1)
	_mouse_click(true)
	main._on_hex_clicked(town["pos"])
	await t._frames(3)
	t._check(main.town_window != null and h["pos"] == near, "with no moves left a double-click enters it as well")
	main._close_town()
	await t._frames(2)
	# A single click of the mouse on the road's end still marches, after the short wait.
	h["move_left"] = 20
	main._select_hero(h["id"], false)
	main._on_hex_clicked(town["pos"])
	await t._frames(2)
	_mouse_click(false)
	main._on_hex_clicked(town["pos"])
	await main.get_tree().create_timer(main.DOUBLE_CLICK_WAIT + 0.1).timeout
	await t._until(func(): return not main.busy and h["pos"] == town["pos"], 600)
	t._check(h["pos"] == town["pos"], "one click on the road's end still marches into the stronghold")
	while t._has_button("Continue") and main.modal_count > 0:
		t._press("Continue")
		await t._frames(3)
	if main.town_window != null:
		main._close_town()
		await t._frames(2)

	# --- The edge pan ---
	t._check(main._edge_pan_dir() == Vector2.ZERO, "without a screen the window's edge moves nothing")

	t._check(_errors.count == 0, "no script errors in this part (%d)" % _errors.count)
	OS.remove_logger(_errors)
	return true


func _part(parts: Array, kind: String) -> Dictionary:
	for p in parts:
		if p["kind"] == kind:
			return p
	return {}


func _card() -> Node:
	for c in main.overlay.get_children():
		if c is PlaceInfo and not c.is_queued_for_deletion():
			return c
	return null


## Every word on the card: its labels and its rich text.
func _text_under(node: Node) -> String:
	var out := ""
	for c in node.find_children("*", "", true, false):
		if c is Label:
			out += c.text + "\n"
		elif c is RichTextLabel:
			out += c.get_parsed_text() + "\n"
	return out


func _mouse(button: MouseButton, at: Vector2) -> InputEventMouseButton:
	var e := InputEventMouseButton.new()
	e.button_index = button
	e.pressed = true
	e.position = at
	e.global_position = at
	return e


## What the window tells the game of a left press of the mouse, as main sees it first.
func _mouse_click(double: bool) -> void:
	var e := _mouse(MOUSE_BUTTON_LEFT, Vector2(600, 400))
	e.double_click = double
	main._input(e)


func _class_of(faction: String) -> String:
	for id in GameData.hero_classes:
		if String(GameData.hero_classes[id].get("faction", "")) == faction and id != "chaos_spawn":
			return id
	return ""


## An open hex the hero reaches for a cost in [lo, hi], with nothing on it.
func _spot_near(gs: GameState, h: Dictionary, lo: int, hi: int) -> Vector2i:
	h["move_left"] = 30
	var reach: Dictionary = gs.reachable(h)
	for c in reach:
		if int(reach[c]) >= lo and int(reach[c]) <= hi and not gs._is_stop(c) and gs.hero_at(c) == null and gs.object_at(c) == null:
			return c
	return Hex.neighbors(h["pos"])[0]


func _unexplored(gs: GameState, pi: int) -> Vector2i:
	var explored: Dictionary = gs.player(pi)["explored"]
	for y in gs.height():
		for x in gs.width():
			var c := Vector2i(x, y)
			if not explored.has(c):
				return c
	explored.erase(Vector2i(gs.width() - 1, gs.height() - 1))
	return Vector2i(gs.width() - 1, gs.height() - 1)


## A hex seen once but out of sight now, open and empty: marked explored when there is none.
func _hidden_cell(gs: GameState, pi: int) -> Vector2i:
	var seen := gs.visible_cells(pi)
	for y in gs.height():
		for x in gs.width():
			var c := Vector2i(x, y)
			if not seen.has(c) and gs.move_cost(c) > 0 and not gs._is_stop(c) and gs.hero_at(c) == null and gs.object_at(c) == null:
				gs.player(pi)["explored"][c] = true
				return c
	return Vector2i(-1, -1)
