extends SceneTree
## Review tool: screenshots of every faction's stronghold town (decision 0019), empty, with
## each plot's first building, with the second ones and the faction's own building (decision
## 0050), a building rising, the faction building rising, and the build panel. Not part of
## the game or the tests.
##   xvfb-run -a -s "-screen 0 1600x900x24" godot --path . --rendering-driver opengl3 -s res://tools/dev/town_shots.gd -- out=/some/dir [factions=orks,chaos]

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


## The building only this faction may raise (decision 0034).
func _own_building(f: String) -> String:
	for bid in GameData.world["buildings"]:
		if String(GameData.building(bid).get("faction", "")) == f:
			return bid
	return ""


func _run() -> void:
	await _frames(5)
	_press("Begin the Crusade")
	await _frames(5)
	_press("Begin turn")
	await _frames(5)
	var gs: GameState = main.gs
	var town: Dictionary = gs.towns_of(0)[0]
	gs.player(0)["res"] = {"req": 90000, "prom": 90, "relics": 90}
	var all_a := ["dwelling_1", "dwelling_2", "dwelling_3", "dwelling_4", "treasury", "walls", "power_hall_1", "relic_vault"]
	var all_b := ["dwelling_1", "dwelling_2b", "dwelling_3b", "dwelling_4b", "treasury", "walls", "power_hall_1", "power_hall_2", "relic_vault"]
	for f in factions:
		town["faction"] = f
		town["buildings"] = []
		main._open_town(town["id"])
		await _shot(f + "_1_empty", 20)
		main._close_town()
		await _frames(2)
		town["buildings"] = all_a.duplicate()
		main._open_town(town["id"])
		await _shot(f + "_2_a", 30)
		main.town_window.scene._set_hover("dwelling_3")
		await _shot(f + "_3_hover", 4)
		main.town_window.scene._set_hover("")
		main.town_window.scene._on_click_for_test("power_hall_1")
		await _shot(f + "_3b_info", 6)
		main.town_window.close_panel()
		main.town_window.show_panel("build")
		await _shot(f + "_4_build_panel", 6)
		main.town_window.close_panel()
		main._close_town()
		await _frames(2)
		var own := _own_building(f)
		town["buildings"] = all_b.duplicate() + [own]
		main._open_town(town["id"])
		await _shot(f + "_5_b", 30)
		# A building rising: take it away and give it back with the animation.
		town["buildings"].erase("dwelling_3b")
		main.town_window.refresh()
		await _frames(2)
		town["buildings"].append("dwelling_3b")
		main.town_window.refresh()
		await _shot(f + "_6_rising", 8)
		await _shot(f + "_6b_rising", 10)
		await _shot(f + "_7_risen", 50)
		# The faction's own building rising on its plot before the keep.
		town["buildings"].erase(own)
		main.town_window.refresh()
		await _frames(2)
		town["buildings"].append(own)
		main.town_window.refresh()
		await _shot(f + "_8_own_rising", 10)
		await _shot(f + "_9_own", 50)
		main._close_town()
		await _frames(2)
	quit(0)
