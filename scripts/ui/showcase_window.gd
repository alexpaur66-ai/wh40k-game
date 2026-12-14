class_name ShowcaseWindow
extends Control
## "What's new" on the title screen (decision 0056): the showcases of data/showcase.json,
## newest build first, each a ready-made game that starts at once (Showcase builds it), with
## what to try in it. While a showcase is played, a note at the map's lower left keeps its
## lines in view (Note); it can be folded or closed, and goes with the game.

signal closed

const WIDTH := 1180
const LIST_H := 660
const ART := Vector2(208, 132)

var main: Node
var _filming := false
var _first: Button = null


## Opens the window over the title screen.
static func open(main_node: Node) -> ShowcaseWindow:
	var w := ShowcaseWindow.new()
	w.main = main_node
	w.name = "ShowcaseWindow"
	Audio.sfx("ui_open")
	main_node.setup_root.add_child(w)
	return w


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	theme = UIKit.theme()
	var dim := ColorRect.new()
	dim.color = Color(0, 0, 0, 0.62)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	dim.gui_input.connect(func(e: InputEvent):
		if e is InputEventMouseButton and e.pressed and not _filming:
			close())
	add_child(dim)
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(center)
	var panel := UIKit.window("What's new")
	panel.custom_minimum_size = Vector2(WIDTH, 0)
	center.add_child(panel)
	var box := UIKit.vbox(10)
	panel.add_child(box)
	var intro := UIKit.label("Ready-made games that put what each build added in front of you at once. Pick one and it starts; a note on the map says what to try. Your own saves and autosaves stay as they are.", 16, UIKit.DIM)
	intro.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	intro.custom_minimum_size.x = WIDTH - 60
	box.add_child(intro)
	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size = Vector2(WIDTH - 40, LIST_H)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	var list := UIKit.vbox(12)
	list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(list)
	box.add_child(UIKit.well(scroll, [10, 10, 10, 10]))
	var build := ""
	for e in Showcase.all():
		if String(e.get("build", "")) != build:
			build = String(e.get("build", ""))
			list.add_child(UIKit.heading(group_title(build), 17))
		list.add_child(_card(e))
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_END
	box.add_child(row)
	var close_b := UIKit.button("Close  [Esc]", close)
	row.add_child(close_b)
	(_first if _first != null else close_b).grab_focus.call_deferred()
	ScreenFade.fade_in(self)


## "New in this build" for the showcases of the build that is running, else the build's day.
## Entries are tagged with the morning build that first carries them, so the running build is
## named the same way: CI's day, or the next one for a commit built after the morning build
## (BuildInfo.morning_build; a quiet night leaves yesterday's commit in today's build).
static func group_title(build: String, running := BuildInfo.morning_build()) -> String:
	if build != "" and build == running:
		return "New in this build (%s)" % day_words(build)
	return "In the build of %s" % day_words(build) if build != "" else "Earlier"


## "13 December" from "2026-12-13".
static func day_words(day: String) -> String:
	var parts := day.split("-")
	if parts.size() != 3:
		return day
	var months := ["January", "February", "March", "April", "May", "June", "July", "August", "September", "October", "November", "December"]
	return "%d %s" % [int(parts[2]), months[clampi(int(parts[1]) - 1, 0, 11)]]


func _card(e: Dictionary) -> Control:
	var card := UIKit.card([12, 10, 12, 10])
	card.name = "Showcase_" + String(e["id"])
	var h := UIKit.hbox(16)
	card.add_child(h)
	var art: Array = e.get("art", [])
	var tex: Texture2D = Art.tex(String(art[0]), String(art[1])) if art.size() == 2 else null
	var pic := TextureRect.new()
	pic.texture = tex
	pic.custom_minimum_size = ART
	pic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	pic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	pic.clip_contents = true
	pic.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var frame := UIKit.well(pic, [3, 3, 3, 3])
	frame.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	h.add_child(frame)
	var v := UIKit.vbox(5)
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h.add_child(v)
	var head := UIKit.hbox(12)
	v.add_child(head)
	head.add_child(UIKit.title(String(e["title"]), 22))
	var prs: Array = e.get("prs", [])
	if not prs.is_empty():
		var pr := UIKit.label("PR " + ", ".join(prs.map(func(n): return str(int(n)))), 13, UIKit.DIM)
		pr.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		head.add_child(pr)
	var sum := UIKit.label(String(e["summary"]), 16, UIKit.PARCHMENT)
	sum.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	v.add_child(sum)
	var tries := ""
	var vs := Showcase.variants(e)
	var first_try: Array = Showcase.resolve(e, 0).get("try", [])
	for line in first_try:
		tries += "•  %s\n" % String(line)
	var t := UIKit.rich("[color=%s][font_size=14]%s[/font_size][/color]" % [UIKit.hex_color(UIKit.DIM), tries.strip_edges()])
	t.custom_minimum_size.x = WIDTH - ART.x - 120
	v.add_child(t)
	var buttons := HFlowContainer.new()
	buttons.add_theme_constant_override("h_separation", 8)
	buttons.add_theme_constant_override("v_separation", 6)
	v.add_child(buttons)
	var id := String(e["id"])
	for vi in vs.size():
		var label := String(vs[vi].get("label", ""))
		var b := UIKit.button(label if label != "" else "Try it", _pick.bind(id, vi), "Starts this showcase at once.")
		b.name = "Try_%s_%d" % [id, vi]
		b.add_theme_font_size_override("font_size", 15)
		b.custom_minimum_size = Vector2(0, 34)
		buttons.add_child(b)
		if _first == null:
			_first = b
	return card


func _pick(id: String, variant: int) -> void:
	if _filming:
		return
	var entry := Showcase.by_id(id)
	if String(Showcase.then_of(entry, variant).get("do", "")) == "film":
		_filming = true
		await ShowcaseWindow.start(main, id, variant)
		_filming = false
		return
	close()
	ShowcaseWindow.start(main, id, variant)


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel") and not _filming:
		get_viewport().set_input_as_handled()
		close()


func close() -> void:
	if is_queued_for_deletion():
		return
	Audio.sfx("ui_close")
	closed.emit()
	queue_free()


# --- Starting a showcase ------------------------------------------------------------------

## Starts showcase `id` as `variant` from the title screen: a film plays over it; anything else
## is built (Showcase.build), entered as a new game is, and once the turn has begun the note is
## pinned and the entry's "then" is done. Returns once the film has ended or the game is up.
static func start(main_node: Node, id: String, variant := 0) -> void:
	var entry := Showcase.by_id(id)
	if entry.is_empty():
		return
	var then := Showcase.then_of(entry, variant)
	if String(then["do"]) == "film":
		var film: Control = await ChapterCinematic.play(main_node, int(then.get("chapter", 0)))
		ChapterCinematic.lift_slowly(film)
		return
	var gs := Showcase.build(id, variant)
	if gs == null:
		push_warning("Showcase %s could not be set up: %s" % [id, Showcase.last_error])
		await main_node.dialog("Showcase", "[center]This showcase could not be set up.\n[color=#9a917f]%s[/color][/center]" % Showcase.last_error, ["OK"])
		return
	main_node.gs = null
	main_node._teardown_game()
	if main_node.setup_root != null and is_instance_valid(main_node.setup_root):
		main_node.setup_root.queue_free()
		main_node.setup_root = null
	main_node.gs = gs
	main_node._enter_game()
	main_node.show_handover(false)
	pin_note(main_node)
	if not await _turn_begun(main_node, gs):
		return
	var h = Showcase._hero_of(gs, gs.current_index())
	match String(then["do"]):
		"march":
			var to := Showcase.target(gs)
			if h != null and to != GameState.NOWHERE:
				var p := gs.find_path(h, to)
				if not p.is_empty():
					main_node._select_hero(int(h["id"]), true)
					main_node._move_selected(p["path"])
		"town":
			main_node._open_first_town()
		"spellbook":
			if h != null:
				main_node.open_spellbook(int(h["id"]))
		"hero":
			if h != null:
				main_node._open_hero(int(h["id"]))
		"school":
			if h != null:
				await main_node.school_choice(h)


## Waits until the person's turn has begun on the map with nothing open over it (the handover
## card answered, a band's ambush fought). False if the game was left meanwhile.
static func _turn_begun(main_node: Node, gs: GameState) -> bool:
	var tree := main_node.get_tree()
	var limit := Time.get_ticks_msec() + 15 * 60 * 1000
	while Time.get_ticks_msec() < limit:
		if main_node.gs != gs:
			return false
		if main_node.map_view != null and main_node.map_view.visible and main_node.hud != null and main_node.hud.visible \
				and int(main_node.modal_count) == 0 and not bool(main_node.busy):
			await tree.create_timer(0.3).timeout   # the map settles; a level-up or hint may still come
			if main_node.gs == gs and int(main_node.modal_count) == 0 and not bool(main_node.busy):
				return true
		await tree.process_frame
	return false


## Pins the note of the showcase being played (if the game is one) over the map's lower left.
static func pin_note(main_node: Node) -> Note:
	var s := Showcase.of(main_node.gs)
	if s.is_empty():
		return null
	for c in main_node.get_children():
		if c is Note:
			c.queue_free()
	var n := Note.new()
	n.main = main_node
	n.game = main_node.gs
	n.name = "ShowcaseNote"
	main_node.add_child(n)
	return n


## The note over the map: the showcase's title and what to try in it. It sits above the map
## and its bars but under every window, hides while the map does (handover, battles), folds
## to its title, and goes with the game.
class Note extends CanvasLayer:
	var main: Node
	var game: GameState
	var panel: PanelContainer
	var body: Control
	var fold_b: Button

	func _ready() -> void:
		layer = 6
		var s := Showcase.of(game)
		panel = UIKit.card([14, 10, 14, 12])
		panel.theme = UIKit.theme()
		panel.anchor_top = 1.0
		panel.anchor_bottom = 1.0
		panel.offset_left = 18
		panel.offset_right = 18 + 440
		panel.offset_bottom = -54 - 14
		panel.grow_vertical = Control.GROW_DIRECTION_BEGIN
		add_child(panel)
		var v := UIKit.vbox(4)
		panel.add_child(v)
		var head := UIKit.hbox(8)
		v.add_child(head)
		var cap := UIKit.caps("Showcase: what to try", 12, UIKit.GOLD)
		cap.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		cap.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		head.add_child(cap)
		fold_b = UIKit.button("Fold", _fold, "Fold the note to its title, or open it again.")
		fold_b.add_theme_font_size_override("font_size", 13)
		head.add_child(fold_b)
		var x := UIKit.button("Close", queue_free, "Put the note away for this game.")
		x.add_theme_font_size_override("font_size", 13)
		head.add_child(x)
		var t := UIKit.title(String(s.get("title", "")), 19)
		t.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		t.custom_minimum_size.x = 412
		v.add_child(t)
		var lines := ""
		var n := 1
		for line in s.get("try", []):
			lines += "[color=%s]%d.[/color]  %s\n" % [UIKit.hex_color(UIKit.GOLD), n, String(line)]
			n += 1
		lines += "[color=%s][font_size=13]Leave by Main menu in the top bar. This game is not autosaved; F5 saves it.[/font_size][/color]" % UIKit.hex_color(UIKit.DIM)
		var r := UIKit.rich("[font_size=15]%s[/font_size]" % lines)
		r.custom_minimum_size.x = 412
		body = r
		v.add_child(r)

	func _fold() -> void:
		body.visible = not body.visible
		fold_b.text = "Fold" if body.visible else "Open"
		panel.reset_size()
		panel.offset_top = panel.offset_bottom - panel.get_combined_minimum_size().y

	func _process(_delta: float) -> void:
		if main == null or main.gs != game:
			queue_free()
			return
		panel.visible = main.map_view != null and main.map_view.visible and main.hud != null and main.hud.visible
