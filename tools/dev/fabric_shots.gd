extends SceneTree
## Review tool: stills of the town's fabric and life (decision 0054): each faction's town
## with a few buildings, with all of them, and a dwelling rising with its court and street
## being laid. Not part of the game or the tests.
##   xvfb-run -a -s "-screen 0 1600x900x24" godot --path . --rendering-driver opengl3 -s res://tools/dev/fabric_shots.gd -- out=/some/dir [factions=orks,chaos] [only=full]

var main: Node
var out_dir := ""
var factions := ["sororitas", "space_marines", "orks", "chaos"]
var only := ""


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("out="):
			out_dir = a.substr(4)
		elif a.begins_with("factions="):
			factions = Array(a.substr(9).split(","))
		elif a.begins_with("only="):
			only = a.substr(5)
	main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	_run.call_deferred()


func _frames(n: int) -> void:
	for i in n:
		await process_frame


func _press(text: String, node: Node = null) -> bool:
	if node == null:
		node = root
	if node is BaseButton and node.is_visible_in_tree() and String(node.get("text")).begins_with(text):
		node.pressed.emit()
		return true
	for c in node.get_children():
		if _press(text, c):
			return true
	return false


func _shot(name: String, wait := 4) -> void:
	await _frames(wait)
	if out_dir != "" and DisplayServer.get_name() != "headless":
		root.get_texture().get_image().save_png("%s/%s.png" % [out_dir, name])
		print("saved ", name)


func _run() -> void:
	await _frames(5)
	_press("Begin the Crusade")
	await _frames(5)
	_press("Begin turn")
	await _frames(5)
	_press("No more hints")
	await _frames(2)
	var gs: GameState = main.gs
	var town: Dictionary = gs.towns_of(0)[0]
	gs.player(0)["res"] = {"req": 90000, "prom": 90, "relics": 90}
	var some := ["dwelling_1", "dwelling_2", "walls"]
	var all_b := ["dwelling_1", "dwelling_2b", "dwelling_3b", "dwelling_4", "treasury", "walls", "power_hall_1", "power_hall_2", "relic_vault"]
	var own := {"sororitas": "martyrs_ossuary", "space_marines": "apothecarion", "orks": "waaagh_banner", "chaos": "altar_of_sacrifice"}
	for f in factions:
		town["faction"] = f
		if only == "" or only == "some":
			town["buildings"] = some.duplicate()
			main._open_town(town["id"])
			await _shot(f + "_a_some", 40)
			main._close_town()
			await _frames(2)
		town["buildings"] = all_b.duplicate()
		town["buildings"].append(own[f])
		# Troops ready in every dwelling, a large garrison, so the crowds and hosts show.
		var fac: Dictionary = GameData.factions[f]
		town["available"] = {}
		for i in 4:
			town["available"][fac["units"][i]] = [30, 14, 6, 2][i]
			town["available"][fac["alt_units"][i]] = [30, 14, 6, 2][i]
		town["garrison"] = [{"unit": fac["units"][0], "count": 60}, {"unit": fac["units"][1], "count": 12}, {"unit": fac["units"][2], "count": 3}]
		main._open_town(town["id"])
		await _shot(f + "_b_full", 40)
		if only == "" or only == "life":
			var life = main.town_window.scene.life
			life._patrol_t = 0.0
			life._machine_t = 0.0
			life._leap_t = 0.0
			await _shot(f + "_e_life1", 50)
			await _shot(f + "_e_life2", 120)
			await _shot(f + "_e_life3", 200)
			life._leap()
			await _shot(f + "_f_leap1", 25)
			await _shot(f + "_f_leap2", 25)
		if only == "" or only == "rise":
			town["garrison"] = []
			town["buildings"].erase("dwelling_3b")
			main.town_window.refresh()
			await _frames(2)
			town["buildings"].append("dwelling_3b")
			main.town_window.refresh()
			await _shot(f + "_c_rising", 40)
			await _shot(f + "_d_laid", 90)
		main._close_town()
		await _frames(2)
	quit(0)
