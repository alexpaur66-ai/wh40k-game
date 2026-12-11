extends SceneTree
## Review tool: films each faction's stronghold town fully built (decision 0024): the garrison
## walking its roads, the banners, the lit windows, the smoke, the sky. Not part of the game or
## the tests. Run it with a fixed frame rate, then join the frames with ffmpeg:
##   xvfb-run -a -s "-screen 0 1600x900x24" godot --path . --rendering-driver opengl3 --fixed-fps 30 \
##     -s res://tools/dev/film_town.gd -- out=/tmp/townfilm factions=sororitas,orks secs=12 [b=1] [stills=1]
##   ffmpeg -framerate 30 -i /tmp/townfilm/sororitas_%05d.jpg -c:v libx264 -pix_fmt yuv420p -crf 20 town.mp4
## stills=1 saves only a few frames a town (for a quick look) instead of every frame.

var main: Node
var out_dir := ""
var factions := ["sororitas", "space_marines", "orks", "chaos"]
var secs := 10.0
var stills := false
var variant_b := false
var _n := 0
var _rec := ""


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("out="):
			out_dir = a.substr(4)
		elif a.begins_with("factions="):
			factions = Array(a.substr(9).split(","))
		elif a.begins_with("secs="):
			secs = float(a.substr(5))
		elif a == "stills=1":
			stills = true
		elif a == "b=1":
			variant_b = true
	main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	_run.call_deferred()


func _process(_delta: float) -> bool:
	if _rec != "" and out_dir != "":
		var every := 45 if stills else 1
		if _n % every == 0:
			root.get_texture().get_image().save_jpg("%s/%s_%05d.jpg" % [out_dir, _rec, _n / every], 0.9)
		_n += 1
	return false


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


func _run() -> void:
	await _frames(5)
	_press("Begin the Crusade")
	await _frames(5)
	_press("Begin turn")
	await _frames(5)
	var gs: GameState = main.gs
	var town: Dictionary = gs.towns_of(0)[0]
	var all_a := ["dwelling_1", "dwelling_2", "dwelling_3", "dwelling_4", "treasury", "walls", "power_hall_1", "relic_vault"]
	var all_b := ["dwelling_1", "dwelling_2b", "dwelling_3b", "dwelling_4b", "treasury", "walls", "power_hall_1", "power_hall_2", "relic_vault"]
	for f in factions:
		town["faction"] = f
		town["buildings"] = (all_b if variant_b else all_a).duplicate()
		main._open_town(town["id"])
		var life = main.town_window.scene.life
		life._craft_t = 1.5
		life._bolt_t = 4.0
		life._flash_t = 0.5
		await _frames(10)
		_n = 0
		_rec = f
		await _frames(int(secs * 30.0))
		_rec = ""
		main._close_town()
		await _frames(2)
	quit(0)
