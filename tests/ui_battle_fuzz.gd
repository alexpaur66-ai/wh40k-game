extends SceneTree
## Plays battles on the battlefield screen the way a person who presses everything would
## (decision 0076): random keys of the battlefield (W, D, C, O, G, E, P, F, H, Esc,
## Space), random clicks and hovers on hexes, and now and then one of the buttons on the
## screen, in battles of random hero classes at a random Skirmish stage, with a person on
## one side or on both. It fails on any script error, on a battle that stops asking for
## orders, and on a result that does not name a winner. Slow, not in CI.
##   godot --headless --path . -s res://tests/ui_battle_fuzz.gd -- battles=40
## Options after "--": battles=N (20), seed=N (1) the first battle's dice, steps=N (160)
## the random things done in a battle before the battle AI plays it out, log prints each.

const TestEnv := preload("res://tests/test_env.gd")
const SCENE := "res://scripts/ui/tactical_scene.gd"
const KEYS := [KEY_W, KEY_D, KEY_C, KEY_O, KEY_G, KEY_E, KEY_P, KEY_F, KEY_H, KEY_ESCAPE, KEY_SPACE]
## Buttons a fuzz must not press: they leave the battle, hand it to the battle AI (after
## which nobody is asked for an order again) or open what is not the battlefield's.
const NOT_PRESSED := ["Finish", "Retreat", "Settings", "Quit", "Speed", "Automate", "Take over"]

var env
var main: Node
var _ok := true
var _rng := RandomNumberGenerator.new()
var _battles := 20
var _seed := 1
var _steps := 160
var _log := false
var _did := {}


func _initialize() -> void:
	env = TestEnv.new("ui_battle_fuzz")
	for a in OS.get_cmdline_user_args():
		if a.begins_with("battles="):
			_battles = int(a.substr(8))
		elif a.begins_with("seed="):
			_seed = int(a.substr(5))
		elif a.begins_with("steps="):
			_steps = int(a.substr(6))
		elif a == "log":
			_log = true
	env.watchdog(self, 120.0 + 60.0 * _battles)
	main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	_run.call_deferred()


func _run() -> void:
	await _frames(5)
	var classes: Array = []
	for f in GameData.faction_ids():
		for c in GameData.factions[f]["hero_classes"]:
			classes.append([f, c])
	for n in _battles:
		_rng.seed = _seed + n
		var a: Array = classes[_rng.randi_range(0, classes.size() - 1)]
		var b: Array = classes[_rng.randi_range(0, classes.size() - 1)]
		var stage := _rng.randi_range(0, Balance.SKIRMISH_STAGES.size() - 1)
		var sa := {"name": "Fuzz one", "faction": a[0], "hero_class": a[1], "subfaction": GameData.subfaction_ids(a[0])[0]}
		var sb := {"name": "Fuzz two", "faction": b[0], "hero_class": b[1], "subfaction": GameData.subfaction_ids(b[0])[0]}
		var battle: Dictionary = Balance.skirmish([sa, sb], stage, _seed + n)
		var both := _rng.randi_range(0, 2) == 0
		var what := "battle %d (seed %d): %s against %s, %s, %s" % [n + 1, _seed + n, a[1], b[1], Balance.SKIRMISH_STAGES[stage]["name"], "two people" if both else "a person against the battle AI"]
		if _log:
			print(what)
		var before: int = env.errors.count
		await _play(battle, {"attacker": "human", "defender": "human" if both else "ai"}, what)
		_check(env.errors.count == before, "%s: no script error" % what)
		if not _ok:
			break
	print("did: %s" % str(_did))
	_ok = env.finish() and _ok
	print("UI BATTLE FUZZ %s (%d battles)" % ["PASSED" if _ok else "FAILED", _battles])
	quit(0 if _ok else 1)


func _play(battle: Dictionary, ctl: Dictionary, what: String) -> void:
	var scene: Node = load(SCENE).new()
	main.overlay.add_child(scene)
	scene.setup(battle, ctl, "attacker")
	scene.time_scale = 60.0
	var closed := [false]
	scene.done.connect(func(): closed[0] = true)
	scene.play.call_deferred()
	var tb: TacticalBattle = scene.tb
	var done := 0
	var idle := 0
	while not closed[0] and not scene._ended and idle < 40:
		await _until(func(): return scene._awaiting or scene._ended or closed[0], 1500)
		if closed[0] or scene._ended:
			break
		if not scene._awaiting:
			idle += 1   # a turn of the battle AI, an animation or a great scene: let it play
			_key(KEY_SPACE)
			continue
		idle = 0
		if done >= _steps:
			# Enough of that: the battle AI plays the person's side out.
			scene._pick(BattleAI.choose(tb, tb.active()))
			continue
		done += 1
		_one(scene, tb)
		await _frames(2)
	_check(idle < 40, "%s: the battle goes on asking for orders" % what)
	await _until(func(): return scene._ended or closed[0], 3000)
	_check(scene._ended or closed[0], "%s: the battle ends" % what)
	if not closed[0]:
		_key(KEY_SPACE)
		await _until(func(): return closed[0], 600)
	_check(closed[0], "%s: its screen closes" % what)
	var r: Dictionary = scene.result
	_check(String(r.get("winner", "")) in ["attacker", "defender"] and r.has("attacker") and r.has("defender"), "%s: the result names a winner (%s)" % [what, str(r.get("winner", "none"))])
	if is_instance_valid(scene) and not scene.is_queued_for_deletion():
		scene.queue_free()
	await _frames(3)


## One random thing a person might do on their turn.
func _one(scene: Node, tb: TacticalBattle) -> void:
	var u: Dictionary = tb.active()
	var roll := _rng.randi_range(0, 99)
	if roll < 30:
		var key: int = KEYS[_rng.randi_range(0, KEYS.size() - 1)]
		_note("key %s" % OS.get_keycode_string(key))
		_key(key)
	elif roll < 50:
		# An enemy: hover, then click (shoot, charge, the oath's aim, a power's target).
		var foes := tb.living(TacticalBattle.other(String(u["side"])))
		if not foes.is_empty():
			var f: Dictionary = foes[_rng.randi_range(0, foes.size() - 1)]
			_note("click an enemy")
			scene._set_hover(f["cell"])
			scene.click_cell(f["cell"])
	elif roll < 62:
		# One of its own: tending, a power on an ally.
		var own := tb.living(String(u["side"]))
		var c: Dictionary = own[_rng.randi_range(0, own.size() - 1)]
		_note("click its own")
		scene._set_hover(c["cell"])
		scene.click_cell(c["cell"])
	elif roll < 82:
		var cell := Vector2i(_rng.randi_range(-1, tb.cols), _rng.randi_range(-1, tb.rows))
		_note("click a hex")
		scene._set_hover(cell)
		scene.click_cell(cell)
	elif roll < 90:
		_note("hover")
		scene._set_hover(Vector2i(_rng.randi_range(-1, tb.cols), _rng.randi_range(-1, tb.rows)))
	else:
		var all: Array = []
		_buttons(scene, all)
		all = all.filter(func(bt): return not NOT_PRESSED.any(func(p): return String(bt.text).begins_with(p)))
		if not all.is_empty():
			var bt: Button = all[_rng.randi_range(0, all.size() - 1)]
			_note("button %s" % String(bt.text).get_slice("  ", 0))
			bt.pressed.emit()


func _key(code: int) -> void:
	var ev := InputEventKey.new()
	ev.keycode = code as Key
	ev.physical_keycode = code as Key
	ev.pressed = true
	root.push_input(ev)
	var up := InputEventKey.new()
	up.keycode = code as Key
	up.physical_keycode = code as Key
	up.pressed = false
	root.push_input(up)


func _note(what: String) -> void:
	_did[what] = int(_did.get(what, 0)) + 1
	if _log:
		print("   ", what)


func _buttons(node: Node, out: Array) -> void:
	for c in node.get_children():
		if c is Button and c.is_visible_in_tree() and not c.disabled:
			out.append(c)
		_buttons(c, out)


func _check(cond: bool, what: String) -> void:
	if not cond:
		_ok = false
		printerr("UI FAIL: " + what)


func _frames(n: int) -> void:
	for i in n:
		await process_frame


func _until(cond: Callable, max_frames: int) -> void:
	for i in max_frames:
		if cond.call():
			return
		await process_frame
