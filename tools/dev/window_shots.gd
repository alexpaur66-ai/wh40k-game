extends SceneTree
## Stills of the windows dressed with pictures (decision 0028), after their animations have
## settled: the living title, the level-up ceremony before and during the badge's flight,
## the hero screen, a new week, victory, defeat, the Spawn, a chapter card, campaign story cards
## with their tellers and the campaign and skirmish setups. Needs a display:
##   xvfb-run -a -s "-screen 0 1600x900x24" godot --path . --rendering-driver opengl3 -s res://tools/dev/window_shots.gd -- out=/tmp/wshots

var main: Node
var out := "/tmp/wshots"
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
	await _wait(0.6)
	await _shot("title_rising")
	await _wait(2.4)
	await _shot("title")
	_press("Begin the Crusade")
	await _wait(1.5)
	await _shot("handover")
	_press("Begin turn")
	await _wait(0.5)
	var gs: GameState = main.gs
	var h: Dictionary = gs.heroes_of(0)[0]
	# A hero with a few skills and a level to choose.
	h["skills"] = {"command": 2, "close_combat": 1}
	gs.grant_xp(h, 1500)
	var done := false
	var run := func():
		await main._resolve_level_ups(h)
		done = true
	run.call()
	await _wait(2.2)
	await _shot("level_up")
	_press_first_overlay()
	await _wait(0.4)
	await _shot("level_up_flight")
	await _wait(0.6)
	await _shot("level_up_landed")
	for i in 300:
		if done:
			break
		await process_frame
		if main.modal_count > 0 and _has_button("Continue"):
			_press("Continue")
	await _wait(0.5)
	var faction := String(gs.current_player()["faction"])
	# The hero screen (its painted backdrop and the points icon beside the bar).
	main._open_hero(int(h["id"]))
	await _wait(0.8)
	await _shot("hero_screen")
	main._close_hero()
	await _wait(0.3)
	# A new week: the painted muster, else the faction's stronghold.
	var wk := func(): await main.show_handover(true)
	wk.call()
	await _wait(1.5)
	await _shot("new_week")
	_press("Begin turn")
	await _wait(0.5)
	for look in ["victory", "defeat", "warp", "pan"]:
		var art: GDScript = load("res://scripts/ui/art.gd")
		# The pictures the game picks: victory_art for a win and a loss, the Spawn's look.
		var tex: Texture2D = main.victory_art(faction, look == "defeat")
		if look == "warp":
			tex = main._message_look({"title": "Spawndom!"})[0]
		if look == "pan":
			var wa: GDScript = load("res://scripts/ui/window_art.gd")
			tex = wa.chapter_art(0, "landfall")
			if tex == null:
				tex = art.tex("strongholds", faction)
		var dl := func(): await main.dialog(look.capitalize(), "[center][font_size=28]A test of the %s look[/font_size][/center]" % look, ["Continue"], 600, true, 0, null, tex, look)
		dl.call()
		await _wait(1.8)
		await _shot("look_" + look)
		_press("Continue")
		await _wait(0.3)
	# A campaign story card with its teller beside it.
	var camp: GDScript = load("res://scripts/core/campaign.gd")
	var camp_ui: GDScript = load("res://scripts/ui/campaign_ui.gd")
	camp.ensure_loaded()
	for fid in ["sororitas", "orks"]:
		var card := {"title": "The road to the Sanctorum", "by": String(camp.data["factions"][fid]["narrator"]), "text": "The ash fell all night. By morning the road was grey from edge to edge, and the pilgrims walked it singing.\n\nWe will hold the shrine.", "footer": ""}
		var sc := func(): await camp_ui.show_card(main, card, fid)
		sc.call()
		await _wait(1.2)
		await _shot("story_" + fid)
		_press("Continue")
		await _wait(0.3)
	# The campaign's and the skirmish's setup windows (sub-faction paintings, emblems, washes).
	load("res://scripts/ui/campaign_screen.gd").open(main)
	await _wait(1.0)
	await _shot("campaign_setup")
	load("res://scripts/ui/skirmish.gd").open(main)
	await _wait(1.0)
	await _shot("skirmish_setup")
	quit(0)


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


func _has_button(prefix: String) -> bool:
	var all: Array = []
	_buttons(root, all)
	return all.any(func(b): return b.text.begins_with(prefix))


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
	var all: Array = []
	_buttons(ov.get_child(ov.get_child_count() - 1), all)
	if not all.is_empty():
		all[0].pressed.emit()
