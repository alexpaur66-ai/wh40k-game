extends SceneTree
## Review tool: films the world map's animation (decision 0018): a hero marching under its
## pennant, taking a cache and a relic, a level gained, a Librarian's teleport, a march power
## and crows crossing. Not part of the game or the tests. Run it with a fixed frame rate,
## then join the frames with ffmpeg:
##   xvfb-run -a -s "-screen 0 1600x900x24" godot --path . --rendering-driver opengl3 --fixed-fps 30 \
##     -s res://tools/dev/film_map.gd -- out=/tmp/mapfilm
##   ffmpeg -framerate 30 -i /tmp/mapfilm/%05d.jpg -c:v libx264 -pix_fmt yuv420p -crf 20 map.mp4

var main: Node
var out_dir := ""
var _n := 0
var _rec := false
var _stop := 0       # until=N: quit after N frames


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("out="):
			out_dir = a.substr(4)
		if a.begins_with("until="):
			_stop = int(a.substr(6))
	main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	_run.call_deferred()


func _process(_delta: float) -> bool:
	if _rec and out_dir != "":
		root.get_texture().get_image().save_jpg("%s/%05d.jpg" % [out_dir, _n], 0.9)
		_n += 1
		if _stop > 0 and _n >= _stop:
			print("saved %d frames" % _n)
			quit(0)
	return false


func _run() -> void:
	await _frames(5)
	_press("Begin the Crusade")
	await _frames(5)
	_press("Begin turn")
	await _frames(10)
	var gs: GameState = main.gs
	var mv = main.map_view
	var h: Dictionary = gs.heroes_of(0)[0]
	var town: Dictionary = gs.towns_of(0)[0]
	mv._crow_t = 0.4   # a flock early on
	main._select_hero(h["id"], true)
	await _frames(10)
	_rec = true
	await _frames(25)

	# A march of a few hexes under the pennant.
	var reach: Dictionary = gs.reachable(h)
	var target := Vector2i(-1, -1)
	for c in reach:
		if not gs._is_stop(c) and reach[c] >= 6 and reach[c] <= 9:
			target = c
			break
	if target.x >= 0:
		main._on_hex_clicked(target)
		await _frames(12)
		main._on_hex_clicked(target)
		await _until(func(): return not main.busy, 900)
	await _frames(30)

	# A cache: gold sparks, then its message.
	await _visit(gs, h, "cache")
	# Lost wargear: a beam of light over the relic.
	await _visit(gs, h, "lost_wargear")

	# A level gained on the map.
	var events: Array = gs.grant_xp(h, HeroStats.xp_for_level(int(h["level"]) + 1) - int(h["xp"]))
	if not events.is_empty():
		main.show_events(events)
		await _frames(60)
		_press_any_choice()
		await _frames(10)

	# A Librarian steps through the warp: Gate of Infinity.
	if gs.hire_hero(town, "librarian") == "":
		var lib: Dictionary = gs.hero_at(town["pos"])
		lib["skills"]["psychic_mastery"] = 3
		Powers.learn_all(lib)
		main._select_hero(lib["id"], true)
		await _frames(20)
		if _press("Cast Gate of Infinity"):
			await _frames(10)
			var cells: Array = mv.reach.keys()
			cells.sort_custom(func(a, b): return Hex.distance(a, lib["pos"]) > Hex.distance(b, lib["pos"]))
			if not cells.is_empty():
				var to: Vector2i = cells[mini(3, cells.size() - 1)]
				main._aim_at(to)
				await _frames(60)
	# A march power: the hero glows in its faction's colour.
	for p in Powers.map_powers(h):
		if String(GameData.powers[p]["effect"]["type"]) != "teleport":
			h["pp"] = Powers.max_points(h)
			main._select_hero(h["id"], true)
			await _frames(5)
			main._cast_map_power(h["id"], p)
			await _frames(70)
			break
	mv._crow_t = 0.0
	await _frames(150)
	_rec = false
	print("saved %d frames" % _n)
	quit(0)


## Puts the hero beside the first object of `kind` (an object kind or type) and walks onto it.
func _visit(gs: GameState, h: Dictionary, kind: String) -> void:
	for o in gs.data["objects"]:
		var def: Dictionary = GameData.object_def(o["type"])
		if (o["type"] == kind or String(def.get("kind", "")) == kind) and not o["cleared"]:
			var beside: Array = Hex.neighbors(o["pos"]).filter(func(c): return gs.in_bounds(c) and gs.move_cost(c) > 0 and not gs._is_stop(c) and gs.hero_at(c) == null)
			if beside.is_empty():
				continue
			h["pos"] = beside[0]
			h["move_left"] = 20
			gs.update_explored(0)
			main._select_hero(h["id"], true)
			main.map_view.invalidate()
			await _frames(20)
			main._move_selected([o["pos"]])
			await _until(func(): return _has_button("Continue"), 300)
			await _frames(25)
			_press("Continue")
			await _until(func(): return not main.busy, 300)
			await _frames(10)
			return


func _press_any_choice() -> void:
	var all: Array = []
	_buttons(root, all)
	for b in all:
		if b.text.contains("(") or b.text.begins_with("Continue") or b.text.begins_with("Learn"):
			b.pressed.emit()
			return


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
		if c is Button and c.is_visible_in_tree() and not c.disabled:
			out.append(c)
		_buttons(c, out)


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
