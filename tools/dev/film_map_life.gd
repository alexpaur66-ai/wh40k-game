extends SceneTree
## Review tool: films the world map's life (decision 0022): a long march with the camera gliding
## after the hero, then the camera drifting over the land to the sludge and the sites, zooming in
## and out, with the ash, smoke, flags, glows and a stroke of lightning on the way. The whole map
## is put in sight so every place shows. Not part of the game or the tests. Run it with a fixed
## frame rate, then join the frames with ffmpeg:
##   xvfb-run -a -s "-screen 0 1600x900x24" godot --path . --rendering-driver opengl3 --fixed-fps 30 \
##     -s res://tools/dev/film_map_life.gd -- out=/tmp/lifefilm
##   ffmpeg -framerate 30 -i /tmp/lifefilm/%05d.jpg -c:v libx264 -pix_fmt yuv420p -crf 20 map_life.mp4

var main: Node
var out_dir := ""
var _n := 0
var _rec := false


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("out="):
			out_dir = a.substr(4)
	main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	_run.call_deferred()


func _process(_delta: float) -> bool:
	if _rec and out_dir != "":
		root.get_texture().get_image().save_jpg("%s/%05d.jpg" % [out_dir, _n], 0.9)
		_n += 1
	return false


func _run() -> void:
	GameData.ensure_loaded()
	GameData.world["town_sight"] = 40   # the whole map in sight, for the film only
	await _frames(5)
	_press("Begin the Crusade")
	await _frames(5)
	_press("Begin turn")
	await _frames(10)
	var gs: GameState = main.gs
	var mv = main.map_view
	gs.update_explored(0)
	mv.queue_redraw_all()
	var h: Dictionary = gs.heroes_of(0)[0]
	main._select_hero(h["id"], true)
	mv._crow_t = 3.0
	mv._ambience._storm_t = 9.0
	await _frames(20)
	_rec = true
	await _frames(45)

	# A long march: the camera glides after the hero instead of jumping.
	h["move_left"] = 40
	var reach: Dictionary = gs.reachable(h)
	var target := Vector2i(-1, -1)
	var best := 0
	for c in reach:
		var d := Hex.distance(c, h["pos"])
		if not gs._is_stop(c) and d > best and d <= 10:
			best = d
			target = c
	if target.x >= 0:
		main._on_hex_clicked(target)
		await _frames(12)
		main._on_hex_clicked(target)
		await _until(func(): return not main.busy, 900)
	await _frames(40)

	# The camera drifts to the sludge, then over the sites, zooming in and out.
	var sludge := Vector2i(-1, -1)
	for y in gs.height():
		for x in gs.width():
			if gs.terrain_at(Vector2i(x, y)) == "~" and sludge.x < 0:
				sludge = Vector2i(x, y)
	if sludge.x >= 0:
		main.camera.position = mv.cell_center(sludge) + main._field_offset()
		main._clamp_camera()
		await _frames(30)
		main._zoom_to = 2.3
		await _frames(110)
		main._zoom_to = 1.5
		await _frames(30)
	for o in gs.data["objects"]:
		if String(o["type"]) in ["zombie_pit", "necron_tomb", "waystone"]:
			main.camera.position = mv.cell_center(o["pos"]) + main._field_offset()
			main._clamp_camera()
			main._zoom_to = 2.0
			await _frames(90)
	main._zoom_to = 1.0
	await _frames(90)
	_rec = false
	print("saved %d frames" % _n)
	quit(0)


func _frames(n: int) -> void:
	for i in n:
		await process_frame


func _until(cond: Callable, max_frames: int) -> void:
	for i in max_frames:
		if cond.call():
			return
		await process_frame


func _buttons(node: Node, out: Array) -> void:
	for c in node.get_children():
		if c is Button and c.is_visible_in_tree():
			out.append(c)
		_buttons(c, out)


func _press(prefix: String) -> bool:
	var all: Array = []
	_buttons(root, all)
	for b in all:
		if b.text.begins_with(prefix):
			b.pressed.emit()
			return true
	return false
