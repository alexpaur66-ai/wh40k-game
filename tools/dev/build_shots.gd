extends SceneTree
## Review tool: each faction's Build window (every building in one window, no scrolling) and
## the close-up a right-click on a building opens, and the town with its garrison standing in
## it. Not part of the game or the tests.
##   xvfb-run -a -s "-screen 0 1600x900x24" godot --path . --rendering-driver opengl3 -s res://tools/dev/build_shots.gd -- out=/some/dir [factions=orks,chaos]

var main: Node
var out_dir := ""
var factions := ["sororitas", "space_marines", "orks", "chaos"]


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("out="):
			out_dir = a.substr(4)
		elif a.begins_with("factions="):
			factions = Array(a.substr(9).split(","))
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
	var gs: GameState = main.gs
	var town: Dictionary = gs.towns_of(0)[0]
	gs.player(0)["res"] = {"req": 90000, "prom": 90, "relics": 90}
	for f in factions:
		town["faction"] = f
		gs.player(0)["faction"] = f
		var first: Array = GameData.factions[f]["units"]
		town["garrison"] = [{"unit": first[0], "count": 24}, {"unit": first[1], "count": 9}, {"unit": GameData.factions[f]["alt_units"][2], "count": 4}]
		town["buildings"] = []
		town["built_today"] = false
		main._open_town(town["id"])
		main.town_window.show_panel("build")
		await _shot(f + "_build_empty", 8)
		main.town_window.close_panel()
		main._close_town()
		await _frames(2)
		town["buildings"] = ["dwelling_1", "dwelling_2", "treasury"]
		main._open_town(town["id"])
		await _shot(f + "_town_garrison", 40)
		# Recruits come out of their dwelling's door and march to their place.
		var tier2: String = GameData.dwelling_units(f, "dwelling_2")[0]
		town["garrison"] = town["garrison"].filter(func(st): return st["unit"] != tier2)
		main.town_window.refresh()
		await _frames(30)
		town["garrison"].append({"unit": tier2, "count": 6})
		main.town_window.refresh()
		await _shot(f + "_town_recruit_a", 14)
		await _shot(f + "_town_recruit_b", 26)
		main.town_window.show_panel("build")
		await _shot(f + "_build_early", 6)
		main.town_window.show_close_up("dwelling_2b")
		await _shot(f + "_closeup_dwelling", 20)
		main.town_window.close_close_up()
		main.town_window.close_panel()
		main._close_town()
		await _frames(2)
		town["buildings"] = ["dwelling_1", "dwelling_2b", "dwelling_3", "dwelling_4b", "treasury", "walls", "power_hall_1", "relic_vault"]
		main._open_town(town["id"])
		await _shot(f + "_town_built", 40)
		main.town_window.show_panel("build")
		await _shot(f + "_build_late", 6)
		var own := ""
		for bid in GameData.world["buildings"]:
			if GameData.building(bid).get("faction", "") == f:
				own = bid
		main.town_window.show_close_up(own)
		await _shot(f + "_closeup_own", 20)
		main.town_window.close_close_up()
		main.town_window.close_panel()
		main._close_town()
		await _frames(2)
	quit()
