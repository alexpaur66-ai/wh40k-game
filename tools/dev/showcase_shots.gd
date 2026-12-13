extends SceneTree
## Stills of every showcase of What's new (decision 0056) as a player starts it: the window,
## then each showcase (every variant with all=1) once what it opens is up. Also runs the UI
## test part tests/ui_showcase.gd on its own (part=1), which ui_smoke.gd runs in CI.
##   xvfb-run -a -s "-screen 0 1600x900x24" godot --path . --rendering-driver opengl3 \
##     --resolution 1600x900 -s res://tools/dev/showcase_shots.gd -- out=/tmp/showcase [only=hosts] [all=1]
##   godot --headless --path . -s res://tools/dev/showcase_shots.gd -- part=1

const TestEnv := preload("res://tests/test_env.gd")
## Loaded once the game runs: the window's script needs the autoloads a -s script compiles without.
var Window_: GDScript

var main: Node
var env
var out := ""
var args := {}
var _ok := true


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		var kv := String(a).split("=", true, 1)
		args[kv[0]] = kv[1] if kv.size() > 1 else "1"
	out = String(args.get("out", ""))
	if out != "":
		DirAccess.make_dir_recursive_absolute(out)
	env = TestEnv.new("showcase_shots")
	env.watchdog(self, 1500)
	main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	_run.call_deferred()


func _run() -> void:
	await _frames(10)
	Window_ = load("res://scripts/ui/showcase_window.gd")
	if args.has("part"):
		var part = TestEnv.part("res://tests/ui_showcase.gd")
		_check(part != null and await part.run(self) == true, "the showcase part ran to its end")
	else:
		await _stills()
	_ok = env.finish() and _ok
	print("SHOWCASE SHOTS %s" % ("PASSED" if _ok else "FAILED"))
	quit(0 if _ok else 1)


func _stills() -> void:
	await _wait(3.0)
	await _shot("00_title")
	main.setup_root.find_child("WhatsNew", true, false).pressed.emit()
	await _wait(1.5)
	await _shot("00_whats_new")
	var w: Node = main.setup_root.find_child("ShowcaseWindow", true, false)
	for c in w.find_children("*", "ScrollContainer", true, false):
		c.scroll_vertical = 100000
	await _wait(0.6)
	await _shot("00_whats_new_end")
	w.close()
	await _wait(0.5)
	for e in Showcase.all():
		var id := String(e["id"])
		if args.has("only") and String(args["only"]) != id:
			continue
		if not Showcase.has_game(e):
			continue
		var n := Showcase.variants(e).size() if args.has("all") else 1
		for vi in n:
			Window_.start(main, id, vi)
			var t0 := Time.get_ticks_msec()
			while Time.get_ticks_msec() - t0 < 25000:
				if _has_button("Begin turn"):
					await _wait(1.0)
					await _shot("%s_%d_handover" % [id, vi])
					_press("Begin turn")
				if _has_button("Attack!") or _has_button("Take command") or (main.town_window != null and is_instance_valid(main.town_window)):
					break
				if main.gs != null and main.map_view != null and main.map_view.visible and main.modal_count == 0 and not main.busy and Time.get_ticks_msec() - t0 > 4000:
					break
				await process_frame
			await _wait(2.5)
			await _shot("%s_%d" % [id, vi])
			if _has_button("Withdraw"):
				_press("Withdraw")
				await _wait(1.5)
				await _shot("%s_%d_map" % [id, vi])
			_to_title()
			await _wait(0.8)


func _shot(name: String) -> void:
	if out == "":
		return
	await _frames(2)
	root.get_texture().get_image().save_png("%s/%s.png" % [out, name])


func _wait(sec: float) -> void:
	await create_timer(sec).timeout


func _to_title() -> void:
	main.gs = null
	for c in main.overlay.get_children():
		if c.has_meta("modal"):
			c.queue_free()
		elif c.has_method("abort"):
			c.abort()
	main.show_setup()
	main.modal_count = 0
	main.busy = false


# --- What tests/ui_showcase.gd asks of its runner (as tests/ui_smoke.gd has it) --------------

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


func _buttons(node: Node, acc: Array) -> void:
	for c in node.get_children():
		if c is Button and c.is_visible_in_tree() and not c.disabled:
			acc.append(c)
		_buttons(c, acc)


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
