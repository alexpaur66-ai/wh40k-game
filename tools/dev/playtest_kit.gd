extends SceneTree
## Helpers for the play-test tools (tools/dev/playtest_*.gd): they drive the real screens
## the way a person would (buttons pressed, keys pushed through the window), take a still
## at every step and note what they see. Not part of the game or the tests.
##
## Run each tool with its own user data, so it starts like a fresh install:
##   XDG_DATA_HOME=/tmp/pt_a xvfb-run -a -s "-screen 0 1600x900x24" godot --path . \
##     --rendering-driver opengl3 --resolution 1600x900 -s res://tools/dev/playtest_tour.gd -- out=/tmp/pt
##
## Lines that start with "PT " are the notes; "PT FIND" marks something that looks wrong.

var main: Node
var out := "/tmp/playtest"
var tag := ""          # put before every still's name (the resolution, for example)
var only := ""         # run just this part of the tool
var _n := 0
var _shots: Array = []
var _finds: Array = []
var args := {}


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		var kv: PackedStringArray = a.split("=", true, 1)
		args[kv[0]] = kv[1] if kv.size() > 1 else "1"
	out = String(args.get("out", out))
	tag = String(args.get("tag", ""))
	only = String(args.get("only", ""))
	DirAccess.make_dir_recursive_absolute(out)
	main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	current_scene = main   # as in the game: the settings panel counts as a window over the map
	_go.call_deferred()


func _go() -> void:
	await frames(5)   # the game sizes its window first (main._fit_window_to_screen)
	# A person sees the scenes that scripts driving the game skip (decision 0037's Triumph.wanted).
	if ResourceLoader.exists("res://scripts/ui/triumph.gd"):
		load("res://scripts/ui/triumph.gd").set("wanted", true)
		note("triumph scenes on: %s" % load("res://scripts/ui/triumph.gd").get("wanted"))
	note("window %s, viewport %s, screen %s" % [root.size, root.get_visible_rect().size, DisplayServer.screen_get_size()])
	await run()
	_write_index()
	note("done: %d stills, %d finds" % [_n, _finds.size()])
	quit(0)


## Overridden by each tool.
func run() -> void:
	pass


func want(part: String) -> bool:
	return only == "" or only.split(",").has(part)


# --- Notes and stills ---------------------------------------------------------

func note(text: String) -> void:
	print("PT ", text)


func find(text: String) -> void:
	_finds.append(text)
	print("PT FIND ", text)


func shot(name: String, caption := "") -> String:
	await process_frame
	await process_frame
	_n += 1
	var file := "%02d_%s%s.png" % [_n, tag + "_" if tag != "" else "", name]
	if DisplayServer.get_name() != "headless":
		root.get_texture().get_image().save_png(out.path_join(file))
	_shots.append([file, caption])
	note("shot %s  %s" % [file, caption])
	_layout_check(name)
	return file


func _write_index() -> void:
	var f := FileAccess.open(out.path_join("index_%s.txt" % (tag if tag != "" else "run")), FileAccess.WRITE)
	if f == null:
		return
	for s in _shots:
		f.store_line("%s\t%s" % s)
	f.store_line("")
	for t in _finds:
		f.store_line("FIND\t" + t)


# --- Waiting ------------------------------------------------------------------

func frames(n: int) -> void:
	for i in n:
		await process_frame


func wait(sec: float) -> void:
	await create_timer(sec).timeout


## Waits until `cond` holds, at most `sec` seconds. Returns whether it held.
func until(cond: Callable, sec := 10.0) -> bool:
	var t0 := Time.get_ticks_msec()
	while Time.get_ticks_msec() - t0 < sec * 1000.0:
		if cond.call():
			return true
		await process_frame
	return false


# --- Buttons, labels and keys ---------------------------------------------------

func buttons(node: Node = null, acc: Array = []) -> Array:
	if node == null:
		node = root
	for c in node.get_children():
		if c is BaseButton and c.is_visible_in_tree():
			acc.append(c)
		buttons(c, acc)
	return acc


## The visible, enabled button whose text begins with `prefix` (the topmost one drawn
## last when several match).
func button(prefix: String, node: Node = null) -> BaseButton:
	var found: BaseButton = null
	for b in buttons(node, []):
		if not b.disabled and String(b.get("text")).begins_with(prefix):
			found = b
	return found


func has_button(prefix: String) -> bool:
	return button(prefix) != null


## Presses a button the way a click does. Notes it when there is none to press.
func press(prefix: String, node: Node = null, quiet := false) -> bool:
	var b := button(prefix, node)
	if b == null:
		if not quiet:
			note("no button '%s' (shown: %s)" % [prefix, ", ".join(button_texts())])
		return false
	if b is OptionButton or b is CheckBox or b is CheckButton:
		b.pressed.emit()
	else:
		b.pressed.emit()
	return true


## Presses the visible button whose tooltip begins with `prefix` (the round buttons).
func press_tip(prefix: String) -> bool:
	for b in buttons(null, []):
		if not b.disabled and String(b.tooltip_text).begins_with(prefix):
			b.pressed.emit()
			return true
	note("no button with the tip '%s'" % prefix)
	return false


func button_texts() -> Array:
	var t: Array = []
	for b in buttons(null, []):
		var s := String(b.get("text"))
		if s != "" and not b.disabled:
			t.append(s.replace("\n", " "))
	return t


## Whether any visible label or rich text on screen holds `text`.
func shows(text: String, node: Node = null) -> bool:
	if node == null:
		node = root
	for c in node.get_children():
		if c is CanvasItem and not c.is_visible_in_tree():
			continue
		if (c is Label or c is RichTextLabel) and String(c.get("text")).contains(text):
			return true
		if c is RichTextLabel and c.get_parsed_text().contains(text):
			return true
		if shows(text, c):
			return true
	return false


## Every visible text on screen, for the log.
func texts(node: Node = null, acc: Array = []) -> Array:
	if node == null:
		node = root
	for c in node.get_children():
		if c is CanvasItem and not c.is_visible_in_tree():
			continue
		if c is Label and String(c.text).strip_edges() != "":
			acc.append(String(c.text).replace("\n", " / "))
		elif c is RichTextLabel and c.get_parsed_text().strip_edges() != "":
			acc.append(c.get_parsed_text().replace("\n", " / "))
		texts(c, acc)
	return acc


## A key pressed and let go, sent through the window as the keyboard sends it.
func key(code: Key, shift := false) -> void:
	for pressed in [true, false]:
		var ev := InputEventKey.new()
		ev.keycode = code
		ev.physical_keycode = code
		ev.pressed = pressed
		ev.shift_pressed = shift
		if code < 128:
			ev.unicode = code
		Input.parse_input_event(ev)
		await process_frame
		await process_frame


## A left click at a point of the 1600x900 layout, sent through the window.
func click_at(p: Vector2, button_index := MOUSE_BUTTON_LEFT) -> void:
	var screen: Vector2 = root.get_final_transform() * p
	Input.warp_mouse(screen)   # the window asks the pointer where it is, not the event
	await process_frame
	var mv := InputEventMouseMotion.new()
	mv.position = screen
	mv.global_position = screen
	Input.parse_input_event(mv)
	await process_frame
	for pressed in [true, false]:
		var ev := InputEventMouseButton.new()
		ev.button_index = button_index
		ev.position = screen
		ev.global_position = screen
		ev.pressed = pressed
		ev.button_mask = MOUSE_BUTTON_MASK_LEFT if pressed and button_index == MOUSE_BUTTON_LEFT else 0
		Input.parse_input_event(ev)
		await process_frame
	await process_frame


# --- Looking for faults a picture may hide ----------------------------------------

## Texts cut short or running off the screen, panels outside the window.
func _layout_check(where: String) -> void:
	var vis := root.get_visible_rect()
	var probs: Array = []
	_walk_layout(root, vis, probs)
	for p in probs.slice(0, 12):
		note("layout [%s] %s" % [where, p])


func _walk_layout(node: Node, vis: Rect2, probs: Array) -> void:
	for c in node.get_children():
		if c is CanvasItem and not c.is_visible_in_tree():
			continue
		if c is Control:
			var ctl: Control = c
			var r := ctl.get_global_rect()
			var text_ctl := ctl is Label or ctl is Button or ctl is RichTextLabel or ctl is LineEdit
			var in_scroll := _in_scroll(ctl)
			if text_ctl and not in_scroll and ctl.modulate.a > 0.05 and r.size.x > 4 and r.size.y > 4:
				var label_text := _text_of(ctl)
				if label_text != "" and not vis.grow(2.0).encloses(r) and r.intersects(vis):
					probs.append("'%s' runs off the screen (%s)" % [label_text.left(50), _rect(r)])
				elif label_text != "" and not r.intersects(vis):
					pass   # wholly off screen: slid away or scrolled; not shown
			if ctl is Label:
				var l: Label = ctl
				if l.clip_text and l.text != "" and l.get_theme_font("font").get_string_size(l.text, HORIZONTAL_ALIGNMENT_LEFT, -1, l.get_theme_font_size("font_size")).x > l.size.x + 2:
					probs.append("'%s' is clipped (%d px wide)" % [l.text.left(50), int(l.size.x)])
				if l.autowrap_mode != TextServer.AUTOWRAP_OFF and l.max_lines_visible > 0 and l.get_line_count() > l.max_lines_visible:
					probs.append("'%s' shows %d of %d lines" % [l.text.left(50), l.max_lines_visible, l.get_line_count()])
				if l.text_overrun_behavior != TextServer.OVERRUN_NO_TRIMMING and l.text != "" and l.get_theme_font("font").get_string_size(l.text, HORIZONTAL_ALIGNMENT_LEFT, -1, l.get_theme_font_size("font_size")).x > l.size.x + 2 and l.autowrap_mode == TextServer.AUTOWRAP_OFF:
					probs.append("'%s' is trimmed (%d px wide)" % [l.text.left(50), int(l.size.x)])
			if ctl is Button:
				var b: Button = ctl
				if b.text != "" and b.clip_text:
					var w := b.get_theme_font("font").get_string_size(b.text, HORIZONTAL_ALIGNMENT_LEFT, -1, b.get_theme_font_size("font_size")).x
					var room := b.size.x - 16.0 - (b.icon.get_width() + 6.0 if b.icon != null and not b.expand_icon else 0.0)
					if w > room + 2:
						probs.append("button '%s' is clipped (%d of %d px)" % [b.text.left(50), int(room), int(w)])
			if ctl is RichTextLabel:
				var rt: RichTextLabel = ctl
				if not rt.scroll_active and not rt.fit_content and rt.get_content_height() > rt.size.y + 4 and rt.size.y > 4:
					probs.append("'%s' is cut at the bottom (%d of %d px)" % [rt.get_parsed_text().left(50).replace("\n", " "), int(rt.size.y), rt.get_content_height()])
		_walk_layout(c, vis, probs)


func _in_scroll(n: Node) -> bool:
	var p := n.get_parent()
	while p != null:
		if p is ScrollContainer:
			return true
		p = p.get_parent()
	return false


func _text_of(c: Control) -> String:
	if c is RichTextLabel:
		return (c as RichTextLabel).get_parsed_text().strip_edges()
	return String(c.get("text")).strip_edges()


func _rect(r: Rect2) -> String:
	return "%d,%d %dx%d" % [int(r.position.x), int(r.position.y), int(r.size.x), int(r.size.y)]


# --- The game -------------------------------------------------------------------

func setup_window() -> NewGameSetup:
	return _find_setup(root)


func _find_setup(n: Node) -> NewGameSetup:
	if n.has_meta("setup"):
		return n.get_meta("setup")
	for c in n.get_children():
		var s := _find_setup(c)
		if s != null:
			return s
	return null


func pick_option(o: OptionButton, text_prefix: String) -> bool:
	for i in o.item_count:
		if o.get_item_text(i).begins_with(text_prefix):
			o.select(i)
			o.item_selected.emit(i)
			return true
	note("no option '%s' in %s" % [text_prefix, [range(o.item_count).map(func(i): return o.get_item_text(i))]])
	return false


func pick_map(id: String) -> void:
	var s := setup_window()
	for i in s.map_pick.item_count:
		if String(s.map_pick.get_item_metadata(i)) == id:
			s.map_pick.select(i)
			s.map_pick.item_selected.emit(i)


## Closes whatever dialog is up by pressing its first button (or `prefer` when it has one).
func dismiss(prefer: Array = ["Continue", "OK", "Got it", "Close"], max_tries := 12) -> void:
	for i in max_tries:
		var done := false
		for p in prefer:
			if press(p, null, true):
				done = true
				break
		if not done:
			return
		await wait(0.35)


## The point of the 1600x900 layout where map cell `c` is drawn now.
func cell_on_screen(c: Vector2i) -> Vector2:
	return main.map_view.get_global_transform_with_canvas() * main.map_view.cell_center(c)


## A click on map cell `c`, after the camera has gone there, as a person clicks it.
func click_cell(c: Vector2i, look := true) -> void:
	if look:
		main.show_place(c)
		await wait(0.8)
	await click_at(cell_on_screen(c))


## Puts `h` on a free cell beside `target` with a full day's march (staging: the tour
## does not walk for days to get there).
func stage_beside(h: Dictionary, target: Vector2i) -> bool:
	var g := gs()
	for n in Hex.neighbors(target):
		if g.in_bounds(n) and g.move_cost(n) >= 0 and g.object_at(n) == null and g.town_at(n) == null and g.hero_at(n) == null:
			h["pos"] = n
			h["move_left"] = int(HeroStats.compute(h)["move"])
			g.update_explored(int(h["owner"]))
			main.map_view.reach = g.reachable(h)
			main.map_view.invalidate()
			main.refresh_hud()
			return true
	return false


## The nearest map object to `from` whose kind is one of `kinds` (and passes `ok`).
func nearest_object(from: Vector2i, kinds: Array, ok: Callable = func(_o): return true) -> Dictionary:
	var best := {}
	var best_d := 1 << 30
	for o in gs().data["objects"]:
		var k := String(GameData.object_def(o["type"]).get("kind", ""))
		if kinds.has(k) and ok.call(o):
			var p: Vector2i = o["pos"]
			var d := absi(p.x - from.x) + absi(p.y - from.y)
			if d < best_d:
				best_d = d
				best = o
	return best


func audio() -> Node:
	return root.get_node("Audio")


func settings_open() -> bool:
	var l = audio().get("_settings_layer")
	return l != null and is_instance_valid(l)


func gs() -> GameState:
	return main.gs


## Starts a game from the title's new-game window with what `cfg` asks for:
## {"map": id, "seats": [{"who": "Human"|"Computer: Normal"|"Nobody", "faction": "Orks", "team": "Team 1", "income": "Income 125%", "army": "Army +50%", "name": "Red"}, ...]}
func new_game(cfg: Dictionary) -> void:
	var s := setup_window()
	if cfg.has("map"):
		pick_map(String(cfg["map"]))
		await frames(3)
	var seats: Array = cfg.get("seats", [])
	for i in mini(seats.size(), s.rows.size()):
		var r: Dictionary = s.rows[i]
		var want_seat: Dictionary = seats[i]
		if want_seat.has("name"):
			r["name"].text = String(want_seat["name"])
		if want_seat.has("faction"):
			pick_option(r["faction"], String(want_seat["faction"]))
		if want_seat.has("class"):
			pick_option(r["class"], String(want_seat["class"]))
		if want_seat.has("who"):
			pick_option(r["who"], String(want_seat["who"]))
		if want_seat.has("team"):
			pick_option(r["team"], String(want_seat["team"]))
		if want_seat.has("income"):
			pick_option(r["income"], String(want_seat["income"]))
		if want_seat.has("army"):
			pick_option(r["army"], String(want_seat["army"]))
	await frames(3)
