extends SceneTree
## Stills of the interface in each faction's livery (decision 0053): the map with its side
## panel, the hero screen, the stronghold, a dialog and the handover, one faction after the
## other. Needs a display:
##   xvfb-run -a -s "-screen 0 1600x900x24" godot --path . --rendering-driver opengl3 -s res://tools/dev/livery_shots.gd -- out=/tmp/livery
## "factions=sororitas,orks" takes only those ("space_marines:blood_angels" in a sub-faction's
## colours); "only=map,hero" only those screens (handover, map, place, battle, codex, levelup,
## hero, town, closeup, dialog).

var main: Node
var out := "/tmp/livery"
var factions := ["sororitas", "space_marines", "orks", "chaos"]
var only := []


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("out="):
			out = a.substr(4)
		elif a.begins_with("factions="):
			factions = Array(a.substr(9).split(","))
		elif a.begins_with("only="):
			only = Array(a.substr(5).split(","))
	DirAccess.make_dir_recursive_absolute(out)
	var prefs: GDScript = load("res://scripts/ui/prefs.gd")
	prefs.path = "user://livery_shots_settings.cfg"
	prefs.set_value("hints", false)
	main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	_run.call_deferred()


func _wanted(what: String) -> bool:
	return only.is_empty() or only.has(what)


func _run() -> void:
	await _wait(1.0)
	for entry in factions:
		var parts := String(entry).split(":")
		var f := parts[0]
		var sub := parts[1] if parts.size() > 1 else ""
		var other := "orks" if f != "orks" else "sororitas"
		var mine := {"name": "Player 1", "faction": f, "hero_class": GameData.factions[f]["hero_classes"][0]}
		if sub != "":
			mine["subfaction"] = sub
			f = f + "_" + sub
		var setups := [
			mine,
			{"name": "Player 2", "faction": other, "hero_class": GameData.factions[other]["hero_classes"][0]},
		]
		main._start_new("ember_reach", setups)
		await _wait(1.6)
		if _wanted("handover"):
			await _shot(f + "_handover")
		_press("Begin turn")
		await _wait(1.2)
		_close_hints()
		var gs: GameState = main.gs
		var h: Dictionary = gs.heroes_of(0)[0]
		h["skills"] = {"command": 2, "close_combat": 1}
		main.refresh_hud()
		await _wait(0.6)
		if _wanted("map"):
			await _shot(f + "_map")
		if _wanted("hero"):
			main._open_hero(int(h["id"]))
			await _wait(1.0)
			_close_hints()
			await _wait(0.2)
			await _shot(f + "_hero")
			main._close_hero()
			await _wait(0.3)
		if _wanted("place"):
			# The card of a lair, with the place's and the land's flavour lines.
			for o in gs.data["objects"]:
				if GameData.object_def(o["type"])["kind"] == "lair" and gs.player(0)["explored"].has(o["pos"]):
					main.show_place_info(o["pos"], Vector2(700, 300))
					break
			await _wait(0.9)
			await _shot(f + "_place")
			for c in main.overlay.get_children():
				if c.has_signal("look_again"):   # the place card (no class names here: see _initialize)
					c.queue_free()
			await _wait(0.3)
		if _wanted("battle"):
			for o in gs.data["objects"]:
				if GameData.object_def(o["type"])["kind"] == "lair" and not o["guards"].is_empty():
					var pv: Dictionary = gs.battle_preview(h, o["pos"])
					if not pv.is_empty():
						var ask := func(): await main._confirm_battle(h, pv)
						ask.call()
						await _wait(1.0)
						await _shot(f + "_battle")
						_press("Withdraw")
						await _wait(0.4)
						break
		if _wanted("codex"):
			main.open_codex()
			await _wait(0.6)
			main._codex._open(main._codex._unit_page.bind(GameData.factions[parts[0]]["units"][1]))
			await _wait(0.6)
			await _shot(f + "_codex")
			main._codex.closed.emit()
			await _wait(0.3)
		if _wanted("levelup"):
			h["pending_levels"] = 1
			h["offer"] = ["command", "fortitude"]
			var lv := func(): await main._resolve_level_ups(h)
			lv.call()
			await _wait(2.5)
			await _shot(f + "_levelup")
			var b := _find_flat(root)
			if b != null:
				b.pressed.emit()
			await _wait(2.5)
		if _wanted("town"):
			main._open_first_town()
			await _wait(1.6)
			_close_hints()
			await _wait(0.2)
			await _shot(f + "_town")
			if _wanted("closeup"):
				if main.town_window == null:
					main._open_first_town()
					await _wait(1.6)
				main.town_window.show_close_up("dwelling_2")
				await _wait(0.9)
				await _shot(f + "_closeup")
				main.town_window.close_close_up()
				await _wait(0.3)
			main._close_town()
			await _wait(0.4)
		if _wanted("dialog"):
			var d := func(): await main.dialog("A captured site", "A site pays its owner every day for as long as they hold it. An enemy hero who walks in takes it over.", ["Attack!", "Quick battle", "Withdraw"], 560)
			d.call()
			await _wait(0.8)
			await _shot(f + "_dialog")
			_press("Withdraw")
			await _wait(0.4)
		main.gs = null
		main.show_setup()
		await _wait(0.8)
	quit(0)


func _close_hints() -> void:
	for i in 4:
		if not _press("Got it"):
			return
		await process_frame


func _press(text: String) -> bool:
	var b := _find_button(root, text)
	if b == null:
		return false
	b.pressed.emit()
	return true


## A flat, wordless button over a card (the level-up's choices).
func _find_flat(n: Node) -> Button:
	if n is Button and (n as Button).flat and (n as Button).text == "" and (n as Button).is_visible_in_tree():
		return n
	for c in n.get_children():
		var r := _find_flat(c)
		if r != null:
			return r
	return null


func _find_button(n: Node, text: String) -> Button:
	if n is Button and (n as Button).text == text and (n as Button).is_visible_in_tree():
		return n
	for c in n.get_children():
		var r := _find_button(c, text)
		if r != null:
			return r
	return null


func _wait(sec: float) -> void:
	await create_timer(sec).timeout


func _shot(name: String) -> void:
	await process_frame
	await process_frame
	var img := root.get_viewport().get_texture().get_image()
	img.save_png(out.path_join(name + ".png"))
	print("shot ", name)
