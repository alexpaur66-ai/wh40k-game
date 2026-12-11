extends SceneTree
## Stills of Heroes 4's map places, skills and faction buildings (decision 0034): the map
## around the new places, the choice windows of a scholam, a muster camp and a trader, a
## blessing, the level-up offer with a new skill, and each faction's Build panel with its
## own building. Needs a display:
##   xvfb-run -a -s "-screen 0 1600x900x24" godot --path . --rendering-driver opengl3 -s res://tools/dev/place_shots.gd -- out=/tmp/pshots

var main: Node
var out := "/tmp/pshots"
var _n := 0


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("out="):
			out = a.substr(4)
	DirAccess.make_dir_recursive_absolute(out)
	main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	_run.call_deferred()


func _run() -> void:
	await _wait(1.0)
	_press("Begin the Crusade")
	await _wait(1.0)
	_press("Begin turn")
	await _wait(0.8)
	var gs: GameState = main.gs
	var h: Dictionary = gs.heroes_of(0)[0]
	var p: Dictionary = gs.current_player()
	p["res"]["req"] = 20000
	p["res"]["prom"] = 20
	p["res"]["relics"] = 10
	# The relays light the land around them (the first one is near home, the other far).
	for relay in gs.data["objects"].filter(func(o): return o["type"] == "auspex_relay"):
		h["pos"] = relay["pos"]
		gs._visit(h, relay)
	for o in gs.data["objects"]:
		if o["type"] in ["muster_camp", "scholam", "motor_pool", "proving_ground", "wayside_shrine", "trade_post", "warp_nexus"]:
			gs._reveal(gs.data["players"][0]["explored"], o["pos"], 3)
	main.map_view.invalidate()
	await _wait(2.5)
	for kind in ["muster_camp", "scholam", "motor_pool", "trade_post", "warp_nexus"]:
		var obj := _object(gs, kind)
		main.look_at_world(main.map_view.cell_center(obj["pos"]))
		main.map_view.queue_redraw()
		await _wait(1.0)
		await _shot("map_" + kind)
	# The places that ask: the hero stands on each and the window opens.
	for kind in ["scholam", "muster_camp", "trade_post"]:
		var obj := _object(gs, kind)
		h["pos"] = obj["pos"]
		var shown := func(): await main.show_events([gs.place_choice(h, obj)])
		shown.call()
		await _wait(1.0)
		await _shot("choice_" + kind)
		if kind == "trade_post":
			_press("Buy 1 Relic")
			await _wait(1.0)
			await _shot("choice_trade_post_again")
		for i in 6:
			if not _press("Leave"):
				_press("Continue")
				_press("OK")
			await _wait(0.4)
	# A blessing taken at the wayside shrine.
	var shrine := _object(gs, "wayside_shrine")
	h["pos"] = shrine["pos"]
	var told := func(): await main.show_events(gs._visit(h, shrine))
	told.call()
	await _wait(1.0)
	await _shot("blessing")
	for i in 3:
		_press("Continue")
		_press("OK")
		await _wait(0.3)
	# A level-up whose offer holds one of the new skills.
	h["skills"] = {"close_combat": 2}
	h["offer"] = []
	gs.grant_xp(h, 1500)
	h["offer"] = ["close_combat", "fire_discipline"]
	var lv := func(): await main._resolve_level_ups(h)
	lv.call()
	await _wait(2.2)
	await _shot("level_up_new_skill")
	for i in 40:
		if main.modal_count == 0:
			break
		_press_first_overlay()
		await _wait(0.3)
		_press("Continue")
		await _wait(0.3)
	# Each faction's Build panel, with its own building beside the rest.
	for f in ["sororitas", "space_marines", "orks", "chaos"]:
		var town: Dictionary = gs.towns_of(0)[0]
		town["faction"] = f
		town["buildings"] = ["dwelling_1", "dwelling_2"]
		town["built_today"] = false
		main._open_town(int(town["id"]))
		await _wait(1.2)
		main.town_window.show_panel("build")
		await _wait(0.8)
		var sc := _scroll(main.town_window)
		if sc:
			sc.scroll_vertical = int(sc.get_v_scroll_bar().max_value)
		await _wait(0.5)
		await _shot("build_" + f)
		main.town_window.queue_free()
		main.town_window = null
		main.modal_count = 0
		await _wait(0.4)
	quit()


func _object(gs: GameState, kind: String) -> Dictionary:
	for o in gs.data["objects"]:
		if o["type"] == kind:
			return o
	return {}


func _scroll(node: Node) -> ScrollContainer:
	for c in node.get_children():
		if c is ScrollContainer and c.is_visible_in_tree() and c.get_v_scroll_bar().max_value > c.size.y:
			return c
		var deeper := _scroll(c)
		if deeper:
			return deeper
	return null


func _wait(sec: float) -> void:
	await create_timer(sec).timeout


func _shot(name: String) -> void:
	await process_frame
	await process_frame
	_n += 1
	root.get_texture().get_image().save_png("%s/%02d_%s.png" % [out, _n, name])


func _buttons(node: Node, acc: Array) -> void:
	for c in node.get_children():
		if c is Button and c.is_visible_in_tree() and not c.disabled:
			acc.append(c)
		_buttons(c, acc)


func _press(prefix: String) -> bool:
	var all: Array = []
	_buttons(root, all)
	for b in all:
		if b.text.begins_with(prefix):
			b.pressed.emit()
			return true
	return false


func _press_first_overlay() -> void:
	var ov: Node = main.overlay
	if ov.get_child_count() == 0:
		return
	var all: Array = []
	_buttons(ov.get_child(ov.get_child_count() - 1), all)
	if not all.is_empty():
		all[0].pressed.emit()
