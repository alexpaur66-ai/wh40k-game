extends SceneTree
## Review tool (decision 0048): each kind of power worked on the battlefield, with stills through its
## cast, travel and landing, then the marks it leaves once the battle waits for the next order. One
## contact sheet per power (frames side by side) and the last still at full size. Not part of the game
## or the tests. Run it with a fixed frame rate, so the stills fall at the same moments every time:
##   xvfb-run -a -s "-screen 0 1600x900x24" godot --path . --rendering-driver opengl3 --fixed-fps 30 \
##     --resolution 1600x900 --position 0,0 -s res://tools/dev/power_kinds.gd -- out=/tmp/power_kinds [only=smite,dark_flame] [film=1]
## film=1 saves every frame of each cast (for ffmpeg) instead of a few stills. reel=1 is for a film with
## sound: run it with --write-movie /tmp/reel/reel.avi and it names each power on screen, keeps the
## music and the fast-forward to the hero's turn quiet, and holds on the marks a little longer.

const SCENE := "res://scripts/ui/tactical_scene.gd"
## [power, the caster's class, the foe's class, what it shows]
const SPECS := [
	["smite", "librarian", "warboss", "bolt: a psychic blast"],
	["dark_flame", "sorcerer", "captain", "line: a beam of warp fire, burning"],
	["the_avenger", "librarian", "warboss", "line: a burning beam"],
	["jabbin_fingerz", "weirdboy", "captain", "chain: leaps from foe to foe"],
	["linebreaker_bombardment", "captain", "warboss", "area: a sigil, then the barrage"],
	["purge_the_unclean", "canoness", "chaos_lord", "area: set ablaze"],
	["cursed_earth", "sorcerer", "captain", "area curse: warp fire, cursed"],
	["storm_of_the_emperors_wrath", "librarian", "warboss", "storm: stuns the ranks"],
	["blessed_radiance", "canoness", "chaos_lord", "nova: holy light, stuns"],
	["soultearer_portent", "chaos_lord", "captain", "nova: drains life back"],
	["warp_marked", "sorcerer", "captain", "bolt curse: marked"],
	["oath_of_moment", "captain", "warboss", "bolt curse: an oath"],
	["warpath", "warboss", "captain", "touch: a blessing"],
	["hellfire_shells", "captain", "warboss", "touch: blessed shells"],
	["verse_of_holy_piety", "hospitaller", "chaos_lord", "wave: a ward against shots"],
	["armour_of_contempt", "captain", "warboss", "touch: a shield"],
	["suffering_and_sacrifice", "hospitaller", "chaos_lord", "touch: guarded by the hero"],
	["honour_the_chapter", "captain", "warboss", "touch: acts again"],
	["psychic_fortress", "librarian", "warboss", "wave: turns powers aside"],
	["litany_of_enduring_faith", "hospitaller", "chaos_lord", "wave: wounds close"],
	["daemonforge", "chaos_lord", "captain", "touch: a pact that bleeds"],
	["possession", "sorcerer", "captain", "self: possessed, shielded and silenced"],
	["divine_intervention", "canoness", "chaos_lord", "self: warded, a halo"],
	["light_of_the_emperor", "hospitaller", "chaos_lord", "wave: healing"],
	["combat_revival", "captain", "warboss", "touch: a fallen stack rises"],
	["pure_faith", "hospitaller", "chaos_lord", "wave: cleansed and warded"],
]
## Frames (at 30 a second) after the order at which stills are taken.
const AT := [6, 12, 18, 26, 36, 50]

var out := "/tmp/power_kinds"
var only: Array = []
var film := false
var reel := false
var _caption: Label
var main: Node
var _sheet_tiles: Array = []


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("out="):
			out = a.substr(4)
		elif a.begins_with("only="):
			only = Array(a.substr(5).split(","))
		elif a == "film=1":
			film = true
		elif a == "reel=1":
			reel = true
	DirAccess.make_dir_recursive_absolute(out)
	main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	_run.call_deferred()


func _run() -> void:
	await _frames(5)
	GameData.ensure_loaded()
	if reel:
		AudioServer.set_bus_mute(AudioServer.get_bus_index("Music"), true)
		var layer := CanvasLayer.new()
		layer.layer = 100
		root.add_child(layer)
		_caption = Label.new()
		_caption.add_theme_font_size_override("font_size", 26)
		_caption.add_theme_color_override("font_color", Color(1.0, 0.9, 0.6))
		_caption.add_theme_color_override("font_outline_color", Color.BLACK)
		_caption.add_theme_constant_override("outline_size", 8)
		_caption.position = Vector2(240, 120)
		layer.add_child(_caption)
	for spec in SPECS:
		if only.is_empty() or only.has(spec[0]):
			await _cast(spec)
	quit()


func _side(cls: String) -> Dictionary:
	var f: String = GameData.hero_classes[cls]["faction"]
	return {"name": GameData.factions[f]["name"], "faction": f, "hero_class": cls, "subfaction": GameData.subfaction_ids(f)[0]}


func _cast(spec: Array) -> void:
	var pid := String(spec[0])
	var fx: Dictionary = GameData.powers[pid]["effect"]
	var saved := fx.duplicate()
	if fx.has("stun_pct"):
		fx["stun_pct"] = 100   # a still of a stun needs the dice to give one
	var battle := Balance.skirmish([_side(spec[1]), _side(spec[2])], 2, 5)
	var scene: Node = load(SCENE).new()
	main.overlay.add_child(scene)
	scene.setup(battle, {"attacker": "human", "defender": "human"}, "attacker")
	var tb: TacticalBattle = scene.tb
	var me: Dictionary = tb.sides["attacker"].filter(func(c): return c["is_hero"])[0]
	# Gather the enemy's troops in front of the hero, close together, so areas, lines and chains
	# find several; and the hero's own troops about it, so waves and novas reach them.
	var them: Array = tb.sides["defender"].filter(func(c): return not c["is_hero"])
	var spots := [Vector2i(3, 0), Vector2i(4, 0), Vector2i(4, 1), Vector2i(5, -1), Vector2i(5, 0)]
	var mine: Array = tb.sides["attacker"].filter(func(c): return not c["is_hero"])
	if Powers.target_kind(pid) == "near":
		# A nova reaches only so far: the foes close about the hero, its own troops behind it.
		_place(tb, mine, me["cell"], [Vector2i(-1, 0), Vector2i(-1, 1), Vector2i(-1, -1), Vector2i(-2, 0), Vector2i(-2, 1)])
		var near: Array = []
		for dy in range(-2, 3):
			for dx in range(0, 3):
				var cell: Vector2i = me["cell"] + Vector2i(dx, dy)
				var d := Hex.distance(me["cell"], cell)
				if d >= 1 and d <= 2 and tb.in_field(cell) and tb.is_free(cell):
					near.append(Vector2i(dx, dy))
		near.sort_custom(func(a, b): return absi(a.y) < absi(b.y) if a.x == b.x else a.x > b.x)
		_place(tb, them, me["cell"], near)
	else:
		_place(tb, them, me["cell"], spots)
		_place(tb, mine, me["cell"], [Vector2i(1, 0), Vector2i(0, 1), Vector2i(0, -1), Vector2i(-1, 1), Vector2i(-1, -1)])
	if String(fx.get("type", "")) == "heal" and (fx.has("revive_pct") or fx.get("raise", false)) and not mine.is_empty():
		# Something to raise: the hero's biggest stack has fallen.
		var dead: Dictionary = mine[0]
		dead["total_hp"] = 0
		dead["count"] = 0
		tb._occ.erase(dead["cell"])
	if reel:
		_caption.text = ""
		AudioServer.set_bus_mute(AudioServer.get_bus_index("SFX"), true)
		AudioServer.set_bus_mute(AudioServer.get_bus_index("UI"), true)
	scene.time_scale = 40.0
	scene.play.call_deferred()
	await _until(func(): return scene._awaiting, 3000)
	var guard := 0
	while not scene.tb.active().get("is_hero", false) and guard < 30:
		guard += 1
		_press("Defend")
		await _frames(2)
		await _until(func(): return scene._awaiting, 3000)
	scene.time_scale = 1.0
	scene._sync_from_rules()
	await _frames(10)
	var u: Dictionary = scene.tb.active()
	if not u["powers"].has(pid):
		u["powers"].append(pid)
	u["pp"] = 99
	u["cast"].erase(pid)
	var order := {"type": "cast", "power": pid}
	if Powers.target_kind(pid) in ["enemy", "ally", "area", "line", "chain"]:
		var pool: Array = scene.tb.power_targets(u, pid).filter(func(c): return not c["is_hero"] or Powers.target_kind(pid) == "ally")
		pool.sort_custom(func(a, b): return Hex.distance(a["cell"], u["cell"]) < Hex.distance(b["cell"], u["cell"]))
		if not pool.is_empty():
			order["target"] = int(pool[0]["uid"])
	_sheet_tiles = []
	if reel:
		_caption.text = "%s  (%s)" % [String(GameData.powers[pid]["name"]), String(spec[3])]
		AudioServer.set_bus_mute(AudioServer.get_bus_index("SFX"), false)
		AudioServer.set_bus_mute(AudioServer.get_bus_index("UI"), false)
		await _frames(20)
	scene._pick(order)
	var n := 0
	var last: int = AT[-1]
	for f in range(1, last + 1):
		await process_frame
		if film:
			_save(root.get_texture().get_image(), "%s/%s_%04d.jpg" % [out, pid, f])
		elif AT.has(f):
			_sheet_tiles.append(root.get_texture().get_image())
	# Once the animation is over and the battle waits again, the marks stand from the rules.
	await _until(func(): return scene._awaiting, 600)
	await _frames(70 if reel else 20)
	var after := root.get_texture().get_image()
	_sheet_tiles.append(after)
	_save(after, "%s/%s_after.png" % [out, pid])
	_contact(pid, String(spec[3]))
	for k in saved:
		fx[k] = saved[k]
	scene.queue_free()
	await _frames(3)


func _place(tb: TacticalBattle, list: Array, at: Vector2i, spots: Array) -> void:
	for i in mini(list.size(), spots.size()):
		var cell: Vector2i = at + spots[i]
		if tb.in_field(cell) and tb.is_free(cell):
			tb._occ.erase(list[i]["cell"])
			list[i]["cell"] = cell
			tb._occ[cell] = list[i]["uid"]


## The stills of one power side by side, cut to the field, with what it shows written over them.
func _contact(pid: String, what: String) -> void:
	var crop := Rect2i(190, 110, 900, 540)
	var w := 600
	var h := int(crop.size.y * w / crop.size.x)
	var cols := 4
	var rows := int(ceil(_sheet_tiles.size() / float(cols)))
	var img := Image.create(cols * w, rows * h, false, Image.FORMAT_RGB8)
	for i in _sheet_tiles.size():
		var t: Image = (_sheet_tiles[i] as Image).get_region(crop)
		t.convert(Image.FORMAT_RGB8)
		t.resize(w, h, Image.INTERPOLATE_BILINEAR)
		img.blit_rect(t, Rect2i(0, 0, w, h), Vector2i((i % cols) * w, (i / cols) * h))
	img.save_jpg("%s/sheet_%s.jpg" % [out, pid], 0.82)
	print("%s: %s (%d stills)" % [pid, what, _sheet_tiles.size()])


func _save(im: Image, path: String) -> void:
	if path.ends_with(".png"):
		im.save_png(path)
	else:
		im.save_jpg(path, 0.85)


func _frames(n: int) -> void:
	for i in n:
		await process_frame


func _until(cond: Callable, max_frames: int) -> void:
	for i in max_frames:
		if cond.call():
			return
		await process_frame


func _press(prefix: String) -> bool:
	var all: Array = []
	_buttons(root, all)
	for b in all:
		if b.text.begins_with(prefix):
			b.pressed.emit()
			return true
	return false


func _buttons(node: Node, out_list: Array) -> void:
	for c in node.get_children():
		if c is Button and c.is_visible_in_tree() and not c.disabled:
			out_list.append(c)
		_buttons(c, out_list)
