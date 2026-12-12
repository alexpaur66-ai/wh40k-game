extends SceneTree
## Review tool for decision 0055: the small cards and icons at their real size, today's paintings and
## the tokens and bold twins (assets/art/units|heroes/<id>_token, icons/<id>_bold) in the same places,
## for each faction. Not part of the game or the tests. It writes, per faction,
##   <faction>_map_paintings.png / _map_tokens.png      the map with the hero's panel (68 x 84 cards, the 92 x 173 hero)
##   <faction>_hero_paintings.png / _hero_tokens.png    the hero window (60 x 75 army row, 168 x 210 card, power tiles)
##   <faction>_town_paintings.png / _town_tokens.png    the stronghold with its garrison (56 x 68 cards)
##   <faction>_compare.png                              the map's army panel both ways, enlarged
## and says how many tokens and twins the game holds (none: both ways look the same).
##   xvfb-run -a -s "-screen 0 1600x900x24" godot --path . --rendering-driver opengl3 -s res://tools/dev/small_art_shots.gd -- out=/some/dir [factions=sororitas,orks]

var main: Node
var out_dir := "/tmp/small_art_shots"
var factions := ["sororitas", "space_marines", "orks", "chaos"]


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("out="):
			out_dir = a.substr(4)
		elif a.begins_with("factions="):
			factions = Array(a.substr(9).split(","))
	DirAccess.make_dir_recursive_absolute(out_dir)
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


func _shot(name: String, wait := 12) -> void:
	await _frames(wait)
	if DisplayServer.get_name() != "headless":
		root.get_texture().get_image().save_png("%s/%s.png" % [out_dir, name])
		print("saved ", name)


## Tokens and twins on (what the game does) or off (today's paintings), whatever the game holds.
func _use_small(on: bool) -> void:
	for kind in ["units", "heroes"]:
		for f in DirAccess.get_files_at("res://assets/art/%s/" % kind):
			if f.ends_with("_token.webp"):
				var key := "%s/%s" % [kind, f.trim_suffix(".webp")]
				if on:
					Art._cache.erase(key)
				else:
					Art._cache[key] = null
	# UIKit is loaded here and not named in the script: naming it compiles it while this script is read,
	# before the autoloads it needs (Audio) exist.
	var kit: GDScript = load("res://scripts/ui/ui_kit.gd")
	var icons: Dictionary = kit._painted_icons
	for f in DirAccess.get_files_at("res://assets/art/icons/"):
		if f.ends_with("_bold.webp"):
			var key := f.trim_suffix(".webp")
			if on:
				icons.erase(key)
			else:
				icons[key] = null


func _count(kind: String, tail: String) -> int:
	var n := 0
	for f in DirAccess.get_files_at("res://assets/art/%s/" % kind):
		if f.ends_with(tail + ".webp"):
			n += 1
	return n


func _run() -> void:
	await _frames(5)
	print("small art in the game: %d unit tokens, %d hero tokens, %d bold twins" % [_count("units", "_token"), _count("heroes", "_token"), _count("icons", "_bold")])
	_press("Begin the Crusade")
	await _frames(5)
	_press("Begin turn")
	await _frames(5)
	_press("No more hints")
	var gs: GameState = main.gs
	var hero: Dictionary = gs.heroes_of(0)[0]
	var town: Dictionary = gs.towns_of(0)[0]
	for f in factions:
		var fd: Dictionary = GameData.factions[f]
		gs.player(0)["faction"] = f
		town["faction"] = f
		hero["class_id"] = String(fd["hero_classes"][0])
		var kinds: Array = []
		for uid in Array(fd["units"]) + Array(fd["alt_units"]):
			if kinds.size() < 6:
				kinds.append(String(uid))
		hero["army"] = []
		var garrison: Array = []
		for i in kinds.size():
			hero["army"].append({"unit": kinds[i], "count": 9 + i * 7})
			if i < 5:
				garrison.append({"unit": kinds[(i + 2) % kinds.size()], "count": 4 + i * 3})
		town["garrison"] = garrison
		town["buildings"] = ["dwelling_1", "dwelling_2", "treasury"]
		for mode in ["paintings", "tokens"]:
			_use_small(mode == "tokens")
			main.refresh_hud()
			await _shot("%s_map_%s" % [f, mode], 20)
			main._open_hero(int(hero["id"]))
			await _shot("%s_hero_%s" % [f, mode], 20)
			main._close_hero()
			await _frames(3)
			main._open_town(int(town["id"]))
			await _shot("%s_town_%s" % [f, mode], 40)
			main._close_town()
			await _frames(3)
		_compare(f)
	_use_small(true)
	quit(0)


## The map's army panel (right-hand side, under the minimap) with paintings and with tokens, enlarged.
func _compare(f: String) -> void:
	if DisplayServer.get_name() == "headless":
		return
	var a := Image.load_from_file("%s/%s_map_paintings.png" % [out_dir, f])
	var b := Image.load_from_file("%s/%s_map_tokens.png" % [out_dir, f])
	if a == null or b == null:
		return
	var r := Rect2i(int(a.get_width() * 0.78), int(a.get_height() * 0.56), int(a.get_width() * 0.21), int(a.get_height() * 0.215))
	var ca := a.get_region(r)
	var cb := b.get_region(r)
	for im: Image in [ca, cb]:
		im.convert(Image.FORMAT_RGB8)
		im.resize(im.get_width() * 2, im.get_height() * 2, Image.INTERPOLATE_NEAREST)
	var sheet := Image.create(ca.get_width() * 2 + 20, ca.get_height(), false, Image.FORMAT_RGB8)
	sheet.fill(Color(0.12, 0.12, 0.12))
	sheet.blit_rect(ca, Rect2i(Vector2i.ZERO, ca.get_size()), Vector2i.ZERO)
	sheet.blit_rect(cb, Rect2i(Vector2i.ZERO, cb.get_size()), Vector2i(ca.get_width() + 20, 0))
	sheet.save_png("%s/%s_compare.png" % [out_dir, f])
