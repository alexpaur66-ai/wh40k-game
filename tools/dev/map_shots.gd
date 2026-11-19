extends SceneTree
## Review tool: screenshots of the adventure map with everything explored, so terrain,
## features and tokens can be judged in one look. Not part of the game or the tests.
##   xvfb-run -a -s "-screen 0 1600x900x24" godot --path . --rendering-driver opengl3 -s res://tools/dev/map_shots.gd -- out=/some/dir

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
	if node is BaseButton and node.is_visible_in_tree() and String(node.get("text")).begins_with(text):
		node.pressed.emit()
		return true
	for c in node.get_children():
		if _press(text, c):
			return true
	return false


func _shot(name: String) -> void:
	await _frames(4)
	if out_dir != "" and DisplayServer.get_name() != "headless":
		root.get_texture().get_image().save_png("%s/%s.png" % [out_dir, name])
		print("saved ", name)


func _run() -> void:
	await _frames(5)
	_press("Begin the Crusade")
	await _frames(5)
	_press("Begin turn")
	await _frames(5)
	var gs: GameState = main.gs
	var explored: Dictionary = gs.player(0)["explored"]
	# Everything explored except a band on the right, to keep a cloud edge in view.
	for y in gs.height():
		for x in gs.width():
			if x < gs.width() - 3:
				explored[Vector2i(x, y)] = true
	main.map_view.queue_redraw_all()
	var size: Vector2 = main.map_view.map_pixel_size()
	var spots := {"nw": Vector2(0.22, 0.25), "centre": Vector2(0.5, 0.5), "se": Vector2(0.75, 0.75), "ne": Vector2(0.8, 0.2)}
	for k in spots:
		main.camera.position = size * spots[k]
		main.camera.reset_smoothing()
		await _shot("map_" + String(k))
	main.camera.zoom = Vector2(0.8, 0.8)
	main.camera.position = size * 0.5
	main.camera.reset_smoothing()
	await _shot("map_far")
	quit(0)
