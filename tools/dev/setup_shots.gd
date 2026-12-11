extends SceneTree
## Review tool: screenshots of the new-game window for each map, of every skirmish map
## explored and seen whole, and of a played battle that ends in a retreat (decision 0029).
## Not part of the game or the tests.
##   xvfb-run -a -s "-screen 0 1600x900x24" godot --path . --rendering-driver opengl3 -s res://tools/dev/setup_shots.gd -- out=/some/dir

var main: Node
var out_dir := ""


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("out="):
			out_dir = a.substr(4)
	main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	_run.call_deferred()


func _frames(n: int) -> void:
	for i in n:
		await process_frame


func _press(text: String, node: Node = null) -> bool:
	if node == null:
		node = root
	if node is BaseButton and node.is_visible_in_tree() and not node.disabled and String(node.get("text")).begins_with(text):
		node.pressed.emit()
		return true
	for c in node.get_children():
		if _press(text, c):
			return true
	return false


func _setup() -> NewGameSetup:
	return _find_setup(root)


func _find_setup(n: Node) -> NewGameSetup:
	if n.has_meta("setup"):
		return n.get_meta("setup")
	for c in n.get_children():
		var s := _find_setup(c)
		if s != null:
			return s
	return null


func _shot(name: String) -> void:
	await _frames(4)
	if out_dir != "" and DisplayServer.get_name() != "headless":
		root.get_texture().get_image().save_png("%s/%s.png" % [out_dir, name])
		print("saved ", name)


func _pick_map(s: NewGameSetup, id: String) -> void:
	for i in s.map_pick.item_count:
		if String(s.map_pick.get_item_metadata(i)) == id:
			s.map_pick.select(i)
			s.map_pick.item_selected.emit(i)


func _run() -> void:
	await _frames(5)
	var s := _setup()
	await root.get_tree().create_timer(2.0).timeout   # the title and the window fade in
	await _shot("setup_ember_reach")
	_pick_map(s, "four_spires")
	await _frames(3)
	await _shot("setup_four_spires")
	_pick_map(s, "sundered_bastions")
	await _frames(3)
	await _shot("setup_sundered_bastions")
	# Every skirmish map, explored, seen from far away.
	for id in GameData.SKIRMISH_MAPS:
		_pick_map(s, id)
		await _frames(2)
		for r in s.rows:
			r["who"].select(0)
		s._check()
		_press("Begin the Crusade")
		await _frames(5)
		_press("Begin turn")
		await _frames(5)
		var gs: GameState = main.gs
		for p in gs.data["players"]:
			for y in gs.height():
				for x in gs.width():
					p["explored"][Vector2i(x, y)] = true
		main.map_view.queue_redraw_all()
		var size: Vector2 = main.map_view.map_pixel_size()
		main.camera.zoom = Vector2(0.55, 0.55) if gs.width() > 30 else Vector2(0.75, 0.75)
		main.camera.position = size * 0.5
		main.camera.reset_smoothing()
		await _shot("map_" + id)
		main.camera.zoom = Vector2(1.5, 1.5)
		for t in gs.data["towns"]:
			if int(t["owner"]) < 0:
				main.camera.position = main.map_view.cell_center(t["pos"]) + main._field_offset()
				main.camera.reset_smoothing()
				main._on_hex_hovered(t["pos"])
				await _shot("neutral_" + id)
				break
		main._on_main_menu()
		await _frames(5)
		_press("Leave")
		_press("Yes")
		await _frames(8)
		s = _setup()
		if s == null:
			break
	# A played battle the attacker quits.
	await _retreat_battle()
	quit(0)


func _retreat_battle() -> void:
	var gs := GameState.new_game("ember_reach", [{"name": "Red", "faction": "space_marines"}, {"name": "Blue", "faction": "chaos"}], 77)
	main.gs = gs
	var h: Dictionary = gs.heroes_of(0)[0]
	var e: Dictionary = gs.heroes_of(1)[0]
	h["level"] = 5
	h["army"] = [{"unit": "scouts", "count": 6}, {"unit": "tactical_marines", "count": 2}]
	e["army"] = [{"unit": "chaos_marines", "count": 14}, {"unit": "havocs", "count": 6}]
	var b := gs._field_battle(h, e)
	var scene := TacticalScene.new()
	main.overlay.add_child(scene)
	scene.setup(b, {"attacker": "human", "defender": "ai"}, "attacker")
	scene.time_scale = 1.0
	var done := false
	var play := func():
		await scene.play()
		done = true
	play.call()
	for i in 300:   # until the attacker's hero is asked for an order
		await _frames(2)
		if scene._awaiting:
			break
	await _frames(10)
	_press("Retreat")
	await _frames(3)
	await _shot("retreat_ask")
	_press("Sound retreat!")
	for i in 120:
		await _frames(2)
		if _press_exists("Continue  [Space]"):
			break
	await _frames(30)
	await _shot("retreat_banner")


func _press_exists(text: String, node: Node = null) -> bool:
	if node == null:
		node = root
	if node is BaseButton and node.is_visible_in_tree() and String(node.get("text")).begins_with(text):
		return true
	for c in node.get_children():
		if _press_exists(text, c):
			return true
	return false
