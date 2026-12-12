extends SceneTree
## Review tool for the world map's depth and breath (decision 0044): stills of the stronghold, a
## held site, the crags, the sludge and a lair, close and far, and with film=1 a slow pan and
## zoom over the land frame by frame (the lean, the high clouds and their shadows, the folk at
## work). The whole map is put in sight, every site is given to the first player and the hero
## is set beside a crag. Not part of the game or the tests. With the sound (Movie Maker):
##   xvfb-run -a -s "-screen 0 1600x900x24" godot --path . --rendering-driver opengl3 --fixed-fps 30 \
##     --write-movie /tmp/breath/tour.avi -s res://tools/dev/map_breath.gd -- out=/tmp/breath film=1
##   then cut from the frame it prints: ffmpeg -ss <frame/30> -i /tmp/breath/tour.avi ... tour.mp4
## Stills (or film=1 without --write-movie for pictures frame by frame):
##   xvfb-run -a -s "-screen 0 1600x900x24" godot --path . --rendering-driver opengl3 --fixed-fps 30 \
##     -s res://tools/dev/map_breath.gd -- out=/tmp/breath [film=1] [map=four_spires]

var main: Node
var out_dir := "/tmp/breath"
var film := false
var map_id := ""
var _n := 0
var _rec := false
var movie := false
var nomusic := false


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("out="):
			out_dir = a.substr(4)
		elif a == "film=1":
			film = true
		elif a.begins_with("map="):
			map_id = a.substr(4)
	movie = Engine.get_write_movie_path() != ""
	DirAccess.make_dir_recursive_absolute(out_dir)
	# BREATH_FLAT=1: the old flat look (no relief, no clouds), to compare.
	# (Loaded by path: a class name here would be compiled before the autoloads it needs.)
	if OS.get_environment("BREATH_FLAT") != "":
		var ground: GDScript = load("res://scripts/ui/map_ground.gd")
		ground.set("relief_k", 0.0)
		ground.set("cloud_shadow_k", 0.0)
		(load("res://scripts/ui/map_clouds.gd") as GDScript).set("enabled", false)
	# BREATH_NOMUSIC=1: the map's own sounds alone, the music bus muted.
	nomusic = OS.get_environment("BREATH_NOMUSIC") != ""
	main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	_run.call_deferred()


func _process(_delta: float) -> bool:
	if _rec:
		root.get_texture().get_image().save_jpg("%s/f%05d.jpg" % [out_dir, _n], 0.9)
		_n += 1
	return false


func _shot(name: String) -> void:
	await _frames(4)
	root.get_texture().get_image().save_png("%s/%s.png" % [out_dir, name])
	print("shot ", name)


func _run() -> void:
	GameData.ensure_loaded()
	GameData.world["town_sight"] = 60   # the whole map in sight, for the shots only
	await _frames(5)
	if nomusic:
		AudioServer.set_bus_mute(AudioServer.get_bus_index("Music"), true)
	if map_id != "":
		main.call("_start_new", map_id, [])
	else:
		_press("Begin the Crusade")
	await _frames(5)
	_press("Begin turn")
	await _frames(10)
	_press("Got it")   # the first turn's hint
	await _frames(5)
	var gs: GameState = main.gs
	var mv = main.map_view
	gs.update_explored(0)
	for o in gs.data["objects"]:
		if String(GameData.object_def(o["type"]).get("kind", "")) == "site":
			o["owner"] = 0
	mv.queue_redraw_all()
	await _frames(30)
	var h: Dictionary = gs.heroes_of(0)[0]
	main._select_hero(h["id"], true)
	# The hero stands just above a crag, so the crag stands in front of it.
	for y in range(1, gs.height()):
		var done := false
		for x in gs.width():
			var c := Vector2i(x, y)
			if gs.terrain_at(c) != "#":
				continue
			for nb: Vector2i in Hex.neighbors(c):
				if nb.y == y - 1 and gs.in_bounds(nb) and gs.move_cost(nb) > 0 and gs.object_at(nb) == null and gs.town_at(nb) == null and gs.hero_at(nb) == null:
					h["pos"] = nb
					done = true
					break
			if done:
				break
		if done:
			break
	gs.update_explored(0)
	mv.queue_redraw_all()
	await _frames(20)
	if OS.get_environment("BREATH_CHUNKS") != "":
		for i in mv._ground.chunks.size():
			(mv._ground.chunks[i][1] as Texture2D).get_image().save_png("%s/chunk_%02d.png" % [out_dir, i])
	if film:
		await _film(gs, mv, h)
	else:
		await _stills(gs, mv, h)
	quit(0)


func _look(cell: Vector2i, zoom: float) -> void:
	main.camera.position = main.map_view.cell_center(cell) + main._field_offset()
	main._clamp_camera()
	main._zoom_to = zoom
	main.camera.zoom = Vector2(zoom, zoom)
	await _frames(25)


func _first(gs: GameState, pred: Callable) -> Vector2i:
	for o in gs.data["objects"]:
		if pred.call(o):
			return o["pos"]
	return Vector2i(-1, -1)


func _stills(gs: GameState, mv, h: Dictionary) -> void:
	var home: Vector2i = gs.towns_of(0)[0]["pos"] if not gs.towns_of(0).is_empty() else h["pos"]
	await _look(home, 1.0)
	await _shot("1_stronghold")
	await _look(home, 2.0)
	await _shot("2_stronghold_close")
	await _look(h["pos"], 1.9)
	await _shot("3_hero_behind_crag")
	var site := _first(gs, func(o): return String(GameData.object_def(o["type"]).get("kind", "")) == "site")
	if site.x >= 0:
		await _look(site, 2.2)
		await _shot("4_site_at_work")
	var sludge := Vector2i(-1, -1)
	for y in gs.height():
		for x in gs.width():
			if gs.terrain_at(Vector2i(x, y)) == "~" and sludge.x < 0:
				sludge = Vector2i(x, y)
	if sludge.x >= 0:
		await _look(sludge, 2.0)
		await _shot("5_sludge")
	var lair := _first(gs, func(o): return GameState.is_guarded(o))
	if lair.x >= 0:
		await _look(lair, 1.8)
		await _shot("6_lair")
	var mid := Vector2i(gs.width() / 2, gs.height() / 2)
	await _look(mid, 0.8)
	await _shot("7_far")


func _film(gs: GameState, mv, h: Dictionary) -> void:
	# A tour with the sound on: the stronghold, a site at work, the sludge, a lair, the land
	# from high up with a storm. Under --write-movie the frames and the sound go to the movie
	# (cut it from the frame printed below); otherwise the frames are saved as pictures.
	var home: Vector2i = gs.towns_of(0)[0]["pos"] if not gs.towns_of(0).is_empty() else h["pos"]
	await _look(home, 1.5)
	await _frames(60)
	print("tour starts at frame %d" % Engine.get_process_frames())
	_rec = not movie
	await _frames(120)
	var site := _first(gs, func(o): return String(GameData.object_def(o["type"]).get("kind", "")) == "site")
	if site.x >= 0:
		main._zoom_to = 2.0
		await _glide(mv.cell_center(site) + main._field_offset(), 150)
		await _frames(150)
	var sludge := _nearest(gs, mv, func(c): return gs.terrain_at(c) == "~")
	if sludge.x >= 0:
		await _glide(mv.cell_center(sludge) + main._field_offset(), 150)
		await _frames(100)
	var lair := _first(gs, func(o): return GameState.is_guarded(o) and GameState.guard_family(o.get("guards", [])) in ["tyranids", "plague"])
	if lair.x < 0:
		lair = _first(gs, func(o): return GameState.is_guarded(o))
	if lair.x >= 0:
		main._zoom_to = 1.8
		await _glide(mv.cell_center(lair) + main._field_offset(), 150)
		await _frames(170)
	main._zoom_to = 0.9
	await _glide(mv.cell_center(Vector2i(gs.width() / 2, gs.height() / 2)) + main._field_offset(), 160)
	mv._ambience._storm_t = 0.0
	await _frames(150)
	_rec = false
	print("tour ends at frame %d (%d frames saved)" % [Engine.get_process_frames(), _n])


## The hex nearest the camera for which `pred` holds.
func _nearest(gs: GameState, mv, pred: Callable) -> Vector2i:
	var best := Vector2i(-1, -1)
	var d := INF
	for y in gs.height():
		for x in gs.width():
			var c := Vector2i(x, y)
			if pred.call(c) and mv.cell_center(c).distance_to(main.camera.position) < d:
				d = mv.cell_center(c).distance_to(main.camera.position)
				best = c
	return best


func _glide(to: Vector2, n: int) -> void:
	var from: Vector2 = main.camera.position
	for i in n:
		main.camera.position = from.lerp(to, smoothstep(0.0, 1.0, float(i) / n))
		await process_frame


func _frames(n: int) -> void:
	for i in n:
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
