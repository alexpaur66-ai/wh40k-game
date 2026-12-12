extends SceneTree
## Review tool: stills of a hero of renown off the battlefield (decision 0035): the hero on the map
## and its portrait in the side panel, then the hero screen with its epithets, at level `level`.
##   xvfb-run -a -s "-screen 0 1600x900x24" godot --path . --rendering-driver opengl3 \
##     -s res://tools/dev/honour_shots.gd -- out=/tmp/honours level=20

var main: Node
var out_dir := ""
var level := 20


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("out="):
			out_dir = a.substr(4)
		elif a.begins_with("level="):
			level = int(a.substr(6))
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


func _shot(name: String) -> void:
	await _frames(6)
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
	await _frames(3)
	var gs: GameState = main.gs
	var hero: Dictionary = gs.heroes_of(0)[0]
	hero["level"] = level
	Epithets.note(hero, "boss")
	Epithets.note(hero, "strongholds", 3)
	main.refresh_hud()
	main.camera.position = main.map_view.cell_center(hero["pos"])
	main.camera.zoom = Vector2(2.2, 2.2)
	main.camera.reset_smoothing()
	await _shot("map_hero_L%d" % level)
	main._open_hero(int(hero["id"]))
	await _frames(10)
	await _shot("hero_window_L%d" % level)
	quit(0)
