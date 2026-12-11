extends SceneTree
## Review tool: films triumph and ruin (decision 0037): the victor's host marching through its
## stronghold, and a taken stronghold's banners coming down and the taker's going up. Not part of
## the game or the tests. Run it with a fixed frame rate, then join the frames with ffmpeg:
##   xvfb-run -a -s "-screen 0 1600x900x24" godot --path . --rendering-driver opengl3 --fixed-fps 30 \
##     -s res://tools/dev/film_triumph.gd -- out=/tmp/triumph [factions=orks,chaos] [scenes=triumph,fall] [stills=1]
##   ffmpeg -framerate 30 -i /tmp/triumph/triumph_orks_%05d.jpg -c:v libx264 -pix_fmt yuv420p -crf 20 triumph.mp4
## stills=1 saves one frame a second instead of every frame. The fall is filmed in a stronghold of
## the other side's faction, with walls (all eight banners) and, for the last faction, without.

var main: Node
var out_dir := ""
var factions := ["sororitas", "space_marines", "orks", "chaos"]
var scenes := ["triumph", "fall"]
var stills := false
var _n := 0
var _rec := ""


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("out="):
			out_dir = a.substr(4)
		elif a.begins_with("factions="):
			factions = Array(a.substr(9).split(","))
		elif a.begins_with("scenes="):
			scenes = Array(a.substr(7).split(","))
		elif a == "stills=1":
			stills = true
	main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	_run.call_deferred()


func _process(_delta: float) -> bool:
	if _rec != "" and out_dir != "":
		var every := 30 if stills else 1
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
	var tr = load("res://scripts/ui/triumph.gd")
	tr.wanted = true
	var all := ["dwelling_1", "dwelling_2", "dwelling_3", "dwelling_4", "treasury", "walls", "power_hall_1", "relic_vault"]
	for fi in factions.size():
		var f: String = factions[fi]
		var gs: GameState = main.gs
		var me: Dictionary = gs.player(0)
		var foe: Dictionary = gs.player(1)
		me["faction"] = f
		foe["faction"] = factions[(fi + 1) % factions.size()]
		var home: Dictionary = gs.towns_of(0)[0]
		home["faction"] = f
		home["name"] = String(GameData.factions[f]["town_name"])
		home["buildings"] = all.duplicate()
		var units: Array = GameData.factions[f]["units"]
		home["garrison"] = [{"unit": units[0], "count": 20}]
		var hero: Dictionary = gs.heroes_of(0)[0]
		hero["class_id"] = String(GameData.factions[f]["hero_classes"][0])
		var cls: Dictionary = GameData.hero_classes[hero["class_id"]]
		hero["name"] = "%s %s" % [cls["name"], cls["names"][0]]
		hero["level"] = 9
		hero["army"] = []
		for i in units.size():
			hero["army"].append({"unit": units[i], "count": 30 - i * 6})
		var side := WarRecord.side(gs, 0)
		side["battles_won"] = 7
		side["foes_slain"] = 412
		side["strongholds_taken"] = 2
		side["lairs_purged"] = 3
		gs.data["day"] = 38
		if "triumph" in scenes:
			_n = 0
			_rec = "triumph_" + f
			await tr.play_triumph(main, gs, 0)
			_rec = ""
			await _frames(5)
		if "fall" in scenes:
			# The other side's stronghold, taken by our hero: its banners come down, ours go up.
			var theirs: Dictionary = gs.towns_of(1)[0]
			theirs["faction"] = String(foe["faction"])
			theirs["name"] = String(GameData.factions[foe["faction"]]["town_name"])
			theirs["buildings"] = all.duplicate() if fi < factions.size() - 1 or factions.size() == 1 else ["dwelling_1", "dwelling_2"]
			theirs["owner"] = 0
			hero["pos"] = theirs["pos"]
			var e := {"type": "message", "title": "Stronghold taken", "text": "The %s now flies the banner of %s." % [theirs["name"], me["name"]],
				"town_id": theirs["id"], "from": 1, "to": 0}
			_n = 0
			_rec = "fall_" + f
			await tr.play_fall(main, gs, e)
			_rec = ""
			theirs["owner"] = 1
			await _frames(5)
	quit(0)
