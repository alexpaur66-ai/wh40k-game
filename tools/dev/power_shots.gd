extends SceneTree
## Stills of hero powers being aimed on the battlefield (decision 0046): an area, a line
## and a chain, each hovered over an enemy so the struck hexes and rings show; then the
## spellbook of a Hospitaller and of a Librarian with every power learned.
## xvfb-run -a -s "-screen 0 1600x900x24" godot --path . --rendering-driver opengl3 -s res://tools/dev/power_shots.gd -- out=/tmp/shots_powers

const SCENE := "res://scripts/ui/tactical_scene.gd"
var out := "/tmp/shots_powers"
var main: Node
var _n := 0


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("out="):
			out = a.substr(4)
	DirAccess.make_dir_recursive_absolute(out)
	main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	_run.call_deferred()


func _run() -> void:
	await _frames(5)
	for spec in [["librarian", "warboss", ["vortex_of_doom", "fury_of_the_ancients"]], ["weirdboy", "captain", ["jabbin_fingerz", "power_vomit"]],
			["hospitaller", "chaos_lord", ["suffering_and_sacrifice"]]]:
		await _aim(spec[0], spec[1], spec[2])
	for cls in ["hospitaller", "librarian", "warboss"]:
		var h := Balance.typical_hero(cls, 12)
		h["skills"][String(Powers.discipline(h)["skill"])] = 4
		Powers.learn_all(h)
		var center := CenterContainer.new()
		center.set_anchors_preset(Control.PRESET_FULL_RECT)
		main.overlay.add_child(center)
		var book: Control = load("res://scripts/ui/spellbook.gd").new()
		center.add_child(book)
		book.setup(h)
		await _frames(6)
		await _shot("spellbook_%s" % cls)
		center.queue_free()
		await _frames(2)
	quit()


func _aim(cls: String, foe_cls: String, powers: Array) -> void:
	var sides: Array = []
	for c in [cls, foe_cls]:
		var f: String = GameData.hero_classes[c]["faction"]
		sides.append({"name": GameData.factions[f]["name"], "faction": f, "hero_class": c, "subfaction": GameData.subfaction_ids(f)[0]})
	var battle := Balance.skirmish(sides, 2, 5)
	var scene: Node = load(SCENE).new()
	main.overlay.add_child(scene)
	scene.setup(battle, {"attacker": "human", "defender": "ai"}, "attacker")
	# Bring two enemy stacks within reach of a line, one behind the other.
	var tb: TacticalBattle = scene.tb
	var me: Dictionary = tb.sides["attacker"].filter(func(c): return c["is_hero"])[0]
	var them: Array = tb.sides["defender"].filter(func(c): return not c["is_hero"])
	for i in 2:
		var cell: Vector2i = me["cell"] + Vector2i(4 + 2 * i, 0)
		if tb.is_free(cell):
			tb._occ.erase(them[i]["cell"])
			them[i]["cell"] = cell
			tb._occ[cell] = them[i]["uid"]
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
	var u: Dictionary = scene.tb.active()
	for pid in powers:
		var ab: Dictionary = scene.tb._ability(u, pid)
		scene._choose_power(ab)
		await _frames(2)
		var pool: Array = scene.tb.power_targets(u, pid).filter(func(c): return not c["is_hero"])
		pool.sort_custom(func(a, b): return int(a["total_hp"]) > int(b["total_hp"]))
		if pool.is_empty():
			continue
		var aim: Dictionary = pool[0]
		scene._mouse = scene._cell_pos(aim["cell"])
		scene._set_hover(aim["cell"])
		await _frames(8)
		await _shot("%s_%s" % [cls, pid])
		scene._casting = ""
		scene._refresh_plan()
		await _frames(2)
	scene.queue_free()
	await _frames(3)


func _shot(name: String) -> void:
	await _frames(2)
	_n += 1
	root.get_texture().get_image().save_png("%s/%02d_%s.png" % [out, _n, name])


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
