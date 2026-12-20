extends Node
## Game flow: setup screen, hotseat turns, map input, dialogs, save/load.
## Rules live in GameState; this script only drives them and shows the results.

## The one save before there were slots; SaveSlots lists it as "legacy" (decision 0032).
const SAVE_PATH := SaveSlots.LEGACY_PATH
const STEP_DELAY := 0.06
const PAN_SPEED := 900.0
const START_ZOOM := 1.5
const SIDE_PANEL_W := 368
const TOP_BAR_H := 56
const BOTTOM_BAR_H := 54
const MINIMAP_H := 188
## How near the window's edge the mouse moves the map, as in Heroes (decision 0042).
const EDGE_PAN_PX := 10.0
## How long a click on the end of a road into your own stronghold waits to see whether it is
## the first of a double-click, which enters the stronghold instead of marching (decision 0042).
const DOUBLE_CLICK_WAIT := 0.5
## The side panel's army row: the hero's portrait beside six places in two rows.
const ARMY_SLOT := Vector2(68, 84)
const ARMY_HERO := Vector2(92, 173)
## The height of the gauges on the map's side panel (play-test F35; the forged gauge is 26).
const SIDE_GAUGE := 19.0


class Picker:
	extends RefCounted
	signal picked(index: int)


## The bottom of a scrolled list fades into the panel while more of it lies below
## (play-test F08): a line cut by the edge then reads as "scroll for more".
class ScrollFade:
	extends Control
	const HEIGHT := 32.0
	const BG := Color(0.075, 0.063, 0.051)
	var scroll: ScrollContainer

	func _ready() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		resized.connect(queue_redraw)

	## True while the list goes on below what is shown.
	func more_below() -> bool:
		var bar := scroll.get_v_scroll_bar()
		return bar.max_value - bar.page - scroll.scroll_vertical > 2.0

	func _process(_delta: float) -> void:
		var more := more_below()
		if visible != more:
			visible = more

	func _draw() -> void:
		var bar := scroll.get_v_scroll_bar()
		var w := size.x - (bar.size.x + 2.0 if bar.visible else 0.0)
		var y1 := size.y
		var y0 := maxf(0.0, y1 - HEIGHT)
		draw_polygon(PackedVector2Array([Vector2(0, y0), Vector2(w, y0), Vector2(w, y1), Vector2(0, y1)]),
			PackedColorArray([Color(BG, 0.0), Color(BG, 0.0), BG, BG]))


## Escape in a dialog picks its cancel option, when the dialog is the top window
## (play-test F03). Runs before the windows under it hear the key (_unhandled_input).
class DialogKeys:
	extends Node
	var picker: Picker
	var cancel := 0
	var layer: Control

	func _unhandled_key_input(event: InputEvent) -> void:
		var k := event as InputEventKey
		if k == null or not k.pressed or k.echo or k.keycode != KEY_ESCAPE:
			return
		var host := layer.get_parent()
		for i in range(layer.get_index() + 1, host.get_child_count()):
			var above := host.get_child(i)
			if above.has_meta("modal") and not above.is_queued_for_deletion():
				return   # another window lies over this one: Escape is its
		get_viewport().set_input_as_handled()
		picker.picked.emit(cancel)


var gs: GameState
var resolver: BattleResolver = AutoResolver.new()

var map_view: MapView
var camera: Camera2D
var hud: CanvasLayer
var overlay: CanvasLayer
var top_name: Label
var top_faction: Label
var top_day: Label
var top_pips: HBoxContainer
var top_medallion: Control
var res_row: HBoxContainer
var hero_body: VBoxContainer
var minimap: Minimap
var hover_label: RichTextLabel
var setup_root: Control
var town_window: TownWindow
var hero_window: HeroWindow
var _codex: CodexWindow
## Set while the player picks a hex for a teleport power: {"hero_id", "power"}.
var aiming := {}

var busy := false
var modal_count := 0
## Battle playback speed multiplier; tests raise it so battles flash by.
var battle_time_scale := 1.0
var _cursor_key := 0
var _pan_v := Vector2.ZERO       # the map camera's keyboard pan, eased in and out
var _zoom_to := START_ZOOM       # where the map camera's zoom is easing to
var _follow_id := -1             # the hero the map camera keeps in view while it marches
var _follow_t := 0.0
var _place_info: PlaceInfo       # the card of a right-clicked place (decision 0042)
var _mouse_in := false           # the mouse is over the window, so its edges move the map
var _press_frame := -1           # the frame of the last left press of the mouse, and whether
var _press_double := false       # it was the second of a double-click
var _click_serial := 0           # counts map clicks: a click waiting for a double-click checks it
var _battle_choice := ""   # "play" or "quick": what the attacker picked before the battle now starting


func _ready() -> void:
	GameData.ensure_loaded()
	get_window().title = "Crusade of Embers"
	Prefs.apply(get_window())   # full screen or a window, battle and march speed (settings panel)
	_fit_window_to_screen()
	Cursors.install(minf(get_window().size.x / 1600.0, get_window().size.y / 900.0))
	get_window().mouse_exited.connect(func(): _mouse_in = false)   # the edge pan stops
	overlay = CanvasLayer.new()
	overlay.layer = 10
	add_child(overlay)
	show_setup()


## The game is laid out for 1600x900 and scales with the window (stretch mode
## canvas_items). On smaller screens, such as 1366x768 laptops or 1080p at 150%
## scaling, shrink the window so the title bar and buttons stay on screen.
func _fit_window_to_screen() -> void:
	if DisplayServer.get_name() == "headless":
		return
	var win := get_window()
	if win.mode != Window.MODE_WINDOWED:
		return
	var usable := DisplayServer.screen_get_usable_rect(win.current_screen)
	var room := Vector2(usable.size.x - 16, usable.size.y - 48)  # leave space for borders and title bar
	var scale := minf(1.0, minf(room.x / win.size.x, room.y / win.size.y))
	if scale < 1.0:
		win.size = Vector2i(Vector2(win.size) * scale)
		win.position = usable.position + (usable.size - win.size) / 2


# --- Setup screen ------------------------------------------------------------

func _play_map_music() -> void:
	if gs != null and not gs.is_game_over():
		Audio.music("map_" + String(gs.current_player()["faction"]))


func show_setup() -> void:
	_teardown_game()
	UIKit.set_side("")   # the title wears the shared gilt and iron
	Audio.music("title")
	setup_root = Control.new()
	setup_root.theme = UIKit.theme()
	setup_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	overlay.add_child(setup_root)
	_living_title(setup_root)

	# Left: title and menu.
	var left := UIKit.vbox(10)
	left.anchor_top = 0.0
	left.anchor_bottom = 1.0
	left.offset_left = 70
	left.offset_top = 36
	left.offset_right = 640
	left.offset_bottom = -40
	setup_root.add_child(left)
	# The crest over the title, the title and the creed, centred on one another.
	var head := UIKit.vbox(8)
	head.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	left.add_child(head)
	var crest := UIKit.ornament("crest", Vector2(260, 100))
	head.add_child(crest)
	var logo := UIKit.title("CRUSADE\nOF EMBERS", 68)
	logo.add_theme_constant_override("outline_size", 10)
	logo.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.85))
	logo.add_theme_constant_override("line_spacing", -12)
	logo.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	logo.material = WindowArt.sweep_material(560.0, 7.5)   # light runs over the gilt letters now and then
	head.add_child(logo)
	var tag := UIKit.label("In the grim darkness of the far future, there is only war.", 20, UIKit.PARCHMENT)
	tag.add_theme_constant_override("outline_size", 6)
	tag.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.9))
	tag.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	head.add_child(tag)
	var div := UIKit.rule()
	div.custom_minimum_size.x = 280
	div.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	head.add_child(div)
	left.add_child(UIKit.spacer(8))
	var menu := UIKit.vbox(5)   # nine entries since What's new: they still end above the window's foot
	menu.custom_minimum_size = Vector2(300, 0)
	menu.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	left.add_child(menu)
	# Continue: the newest save that loads, autosaves among them (decision 0032).
	var newest := SaveSlots.newest()
	var cont := UIKit.button("Continue saved game", func(): load_slot(String(newest["id"])))
	cont.disabled = newest.is_empty()
	cont.tooltip_text = "There is no saved game yet." if newest.is_empty() else "%s\n%s" % [newest.get("label", ""), SaveSlots.when_text(int(newest.get("saved_at", 0)))]
	var load_any := UIKit.button("Load a saved game", _on_load, "Every saved game and the newest autosaves.")
	load_any.disabled = SaveSlots.list().is_empty()
	# What's new (decision 0056): ready-made games that show what the newest builds added.
	var news := UIKit.button("What's new: try it", func(): ShowcaseWindow.open(self), "Ready-made games that put what each build added in front of you at once: no clicking to the second week with a large army first.")
	news.name = "WhatsNew"
	news.disabled = Showcase.all().is_empty()
	var entries: Array = [
		UIKit.menu_button(news),
		UIKit.menu_button(cont),
		UIKit.menu_button(load_any),
		UIKit.menu_button(UIKit.button("The campaign", func(): CampaignUI.open_setup(self), "Crusade of Embers: linked chapters for two players, or for one against the computer. Each side has one hero who grows from chapter to chapter.")),
		UIKit.menu_button(UIKit.button("Skirmish: a quick battle", _open_skirmish, "Pick two armies and watch them fight.")),
		UIKit.menu_button(UIKit.button("Codex", open_codex, "Every unit, hero, power, relic, monster and place of the game.  [F1]")),
		UIKit.menu_button(UIKit.button("Settings", _open_settings, "Sound, full screen, battle and march speed, hints, autosaves and every key.  [F10]")),
		UIKit.menu_button(UIKit.button("Credits", _open_credits)),
		UIKit.menu_button(UIKit.button("Quit", func(): get_tree().quit())),
	]
	# The menu slides in from the left, one entry after another, once the title has risen.
	var sleeves: Array = []
	for b: Button in entries:
		var sl := WindowArt.sleeve(b)
		menu.add_child(sl)
		sleeves.append(b)
	if DisplayServer.get_name() != "headless":
		_title_entrance.call_deferred(head, sleeves)

	# Right: the new-game window: map, seats, teams and handicaps (NewGameSetup).
	NewGameSetup.build(self, setup_root)
	_title_corner(setup_root)


## Under the new-game window (decision 0040): the build that is running, "Send feedback",
## which packs the F8 notes into one file, and the self-test.
func _title_corner(root: Control) -> void:
	var row := UIKit.hbox(10)
	row.name = "TitleCorner"
	row.alignment = BoxContainer.ALIGNMENT_END
	row.anchor_left = 1.0
	row.anchor_right = 1.0
	row.anchor_top = 1.0
	row.anchor_bottom = 1.0
	row.offset_right = -46
	row.offset_bottom = -22
	row.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	row.grow_vertical = Control.GROW_DIRECTION_BEGIN
	root.add_child(row)
	var build := UIKit.label(BuildInfo.label(), 15, UIKit.DIM)
	build.name = "BuildLabel"
	build.add_theme_constant_override("outline_size", 5)
	build.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.9))
	build.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	build.mouse_filter = Control.MOUSE_FILTER_PASS
	build.tooltip_text = BuildInfo.stamp()
	row.add_child(build)
	var send := UIKit.button("Send feedback", _send_feedback, "F8 on any screen keeps a note with a screenshot. This packs every note not yet sent into one file and opens its folder: drag that file into the project chat. Nothing is sent by the game itself.")
	send.name = "SendFeedback"
	var test := UIKit.button("Self-test", _ask_self_test, "A tour of about two minutes that plays by itself and measures how smoothly the game runs on this PC. It writes a report with pictures and opens its folder.")
	for b: Button in [send, test]:
		b.add_theme_font_size_override("font_size", 15)
		b.custom_minimum_size = Vector2(0, 36)
		row.add_child(b)
	refresh_feedback_entry()


## "Send feedback (N)" counts the notes waiting; with none it waits. The Feedback autoload
## calls it when a note is written on the title screen.
func refresh_feedback_entry() -> void:
	if setup_root == null or not is_instance_valid(setup_root):
		return
	var send: Button = setup_root.find_child("SendFeedback", true, false)
	if send == null:
		return
	var waiting := FeedbackFiles.unsent().size()
	send.text = "Send feedback (%d)" % waiting if waiting > 0 else "Send feedback"
	send.disabled = waiting == 0


func _send_feedback() -> void:
	var count := FeedbackFiles.unsent().size()
	var zip := FeedbackFiles.pack()
	refresh_feedback_entry()
	if zip == "":
		await dialog("Send feedback", "[center]There is nothing to pack. Press F8 on any screen to keep a note.[/center]", ["OK"])
		return
	await dialog("Feedback packed", "[center]%d note%s and report%s packed in one file:\n[b]%s[/b]\n\n[color=#9a917f]Its folder has opened. Drag the file into the project chat.[/color][/center]" % [
		count, "" if count == 1 else "s", "" if count == 1 else "s", zip.get_file()], ["OK"], 600)


func _ask_self_test() -> void:
	if modal_count > 0:
		return
	var pick := await dialog("Self-test", "[center]The game plays by itself for about two minutes: a skirmish of four, each stronghold, two battles, a victory and a campaign card. It switches to full screen and back once.\n\n[color=#9a917f]Leave the mouse and keyboard alone until it is done. Your saves and settings stay as they are.[/color][/center]", ["Start", "Not now"], 620)
	if pick == 0:
		SelfTest.start(self)


## The title's picture, alive (decision 0028): the painting under a slow camera move, fire
## light breathing up from below, embers, the left side shaded for the menu.
func _living_title(root: Control) -> void:
	var bg := ColorRect.new()
	bg.color = Color(0.05, 0.045, 0.04)
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(bg)
	var tex := Art.tex("screens", "title")
	if tex != null:
		WindowArt.painting(root, tex, "", 32.0, 1.12)
	WindowArt.fire_glow(root, Color(1.0, 0.42, 0.1, 0.42), 0.42)
	WindowArt.shade_left(root, 0.62)   # under the menu
	WindowArt.vignette(root, 0.55)
	WindowArt.motes(root, 70, false)


## The title rises out of the dark, then the menu slides in.
func _title_entrance(head: Control, entries: Array) -> void:
	if not is_instance_valid(head):
		return
	head.modulate.a = 0.0
	var tw := head.create_tween()
	tw.tween_property(head, "modulate:a", 1.0, 0.9).set_trans(Tween.TRANS_SINE)
	WindowArt.slide_in(entries, Vector2(-90, 0), 0.08, 0.5, 0.35)


func _open_skirmish() -> void:
	var path := "res://scripts/ui/skirmish.gd"
	if ResourceLoader.exists(path):
		load(path).open(self)


## Who made the music and what licences it is used under.
func _open_credits() -> void:
	if setup_root == null or not is_instance_valid(setup_root):
		return
	Audio.sfx("ui_open")
	setup_root.add_child(load("res://scripts/ui/credits.gd").new())


## The settings panel (sound, screen and pace, hints, keys), kept by the Audio autoload.
func _open_settings() -> void:
	if Audio.has_method("open_settings"):
		Audio.call("open_settings")


## Starts a game on `map_id` with the players NewGameSetup chose (GameState.new_game's setups).
func _start_new(map_id: String, setups: Array) -> void:
	gs = GameState.new_game(map_id, setups)
	_enter_game()
	show_handover(false)


# --- Game screen -------------------------------------------------------------

func _enter_game() -> void:
	if setup_root != null:
		setup_root.queue_free()
		setup_root = null
	map_view = MapView.new()
	map_view.gs = gs
	add_child(map_view)
	map_view.hex_clicked.connect(_on_hex_clicked)
	map_view.hex_right_clicked.connect(_on_hex_right_clicked)
	map_view.hex_hovered.connect(_on_hex_hovered)
	camera = Camera2D.new()
	camera.zoom = Vector2(START_ZOOM, START_ZOOM)
	_zoom_to = START_ZOOM
	camera.position_smoothing_enabled = true
	camera.position_smoothing_speed = 9.0
	add_child(camera)
	camera.make_current()
	_build_hud()


func _teardown_game() -> void:
	for n in [map_view, camera, hud]:
		if n != null and is_instance_valid(n):
			n.queue_free()
	map_view = null
	camera = null
	hud = null
	aiming = {}
	Hints.clear()
	_close_place_info()
	_close_town()
	_close_hero()
	for c in overlay.get_children():
		if c is BattleScene or c is TacticalScene:
			c.abort()  # ends its play() at once; whoever opened it then frees it


func _build_hud() -> void:
	hud = CanvasLayer.new()
	hud.layer = 5
	add_child(hud)
	var root := Control.new()
	root.theme = UIKit.theme()
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hud.add_child(root)

	# The map sits in a gilt frame between the bars and the hero panel.
	var frame := UIKit.overlay_frame("frame_map")
	frame.offset_top = TOP_BAR_H - 8
	frame.offset_bottom = -BOTTOM_BAR_H + 8
	frame.offset_right = -SIDE_PANEL_W + 8
	root.add_child(frame)

	# The hero panel on the right, under a gilt crest.
	var side := PanelContainer.new()
	side.add_theme_stylebox_override("panel", UIKit.piece("frame_panel", Color.WHITE, [22, 54, 14, 16]))
	side.anchor_left = 1.0
	side.anchor_right = 1.0
	side.anchor_bottom = 1.0
	side.offset_left = -SIDE_PANEL_W
	side.offset_right = 0
	side.offset_top = TOP_BAR_H + 4
	side.offset_bottom = -BOTTOM_BAR_H + 2
	root.add_child(side)
	# As in Heroes: the whole map in small at the top, the side's heroes and the chosen
	# hero's army below it.
	var col := UIKit.vbox(8)
	side.add_child(col)
	var mm_well := UIKit.well(null, [5, 5, 5, 5])
	mm_well.custom_minimum_size = Vector2(0, MINIMAP_H)
	minimap = Minimap.new()
	minimap.main = self
	mm_well.add_child(minimap)
	col.add_child(mm_well)
	# The heroes and the chosen hero's details scroll; while more lies below, the bottom
	# fades into the panel, so a line cut by the edge reads as "scroll for more" (play-test F08).
	var scroll_box := MarginContainer.new()
	scroll_box.size_flags_vertical = Control.SIZE_EXPAND_FILL
	col.add_child(scroll_box)
	var scroll := ScrollContainer.new()
	scroll.name = "HeroScroll"
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll_box.add_child(scroll)
	var fade := ScrollFade.new()
	fade.name = "HeroScrollFade"
	fade.scroll = scroll
	scroll_box.add_child(fade)
	hero_body = UIKit.vbox(6)
	hero_body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(hero_body)
	var crest := UIKit.ornament("crest", Vector2(260, 100))
	crest.anchor_left = 1.0
	crest.anchor_right = 1.0
	crest.offset_left = -SIDE_PANEL_W + 54
	crest.offset_right = crest.offset_left + 260
	crest.offset_top = TOP_BAR_H - 20
	crest.offset_bottom = crest.offset_top + 100
	root.add_child(crest)

	# Top bar: whose turn, the treasury, the day, and the game's round buttons.
	var top := Panel.new()
	top.add_theme_stylebox_override("panel", UIKit.piece("bar_top"))
	top.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	top.offset_top = 0
	top.offset_bottom = TOP_BAR_H
	root.add_child(top)
	var row := UIKit.hbox(10)
	row.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	row.offset_left = 90
	row.offset_right = -12
	row.offset_top = 4
	row.offset_bottom = -4
	top.add_child(row)
	var names := UIKit.vbox(0)
	names.custom_minimum_size.x = 136
	names.alignment = BoxContainer.ALIGNMENT_CENTER
	top_name = UIKit.outline(UIKit.caps("", 16), 4)
	names.add_child(top_name)
	top_faction = UIKit.label("", 15, UIKit.DIM)
	names.add_child(top_faction)
	row.add_child(names)
	res_row = UIKit.hbox(10)
	row.add_child(res_row)
	row.add_child(_expander())
	var day := UIKit.hbox(10)
	day.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	top_day = UIKit.outline(UIKit.caps("", 16, UIKit.GOLD), 4)
	day.add_child(top_day)
	top_pips = UIKit.hbox(0)
	top_pips.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	day.add_child(top_pips)
	row.add_child(day)
	row.add_child(_expander())
	var rounds := UIKit.hbox(4)
	rounds.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	rounds.add_child(UIKit.round_button("save", "Save the game  [F5 quick save]", _on_save))
	rounds.add_child(UIKit.round_button("load", "Load a saved game", _on_load))
	rounds.add_child(UIKit.round_button("codex", "Codex  [F1]", open_codex))
	rounds.add_child(UIKit.round_button("settings", "Settings and keys  [F10]", _open_settings))
	rounds.add_child(UIKit.round_button("menu", "Main menu", _on_main_menu))
	row.add_child(rounds)
	# The faction's medallion hangs over the bar's left end.
	top_medallion = Control.new()
	top_medallion.position = Vector2(8, 3)
	top_medallion.mouse_filter = Control.MOUSE_FILTER_IGNORE
	top.add_child(top_medallion)

	# Bottom bar: what the mouse is over, and the turn's buttons.
	var bottom := Panel.new()
	bottom.add_theme_stylebox_override("panel", UIKit.piece("bar_bottom"))
	bottom.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	bottom.offset_top = -BOTTOM_BAR_H
	bottom.offset_bottom = 0
	root.add_child(bottom)
	var brow := UIKit.hbox(10)
	brow.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	brow.offset_left = 28
	brow.offset_right = -16
	brow.offset_top = 4
	brow.offset_bottom = -4
	bottom.add_child(brow)
	# What the mouse is over: two lines at most, cut at the buttons, never pushing them off
	# the screen (play-test F07).
	hover_label = UIKit.rich("")
	hover_label.fit_content = false
	hover_label.scroll_active = false
	hover_label.clip_contents = true
	hover_label.custom_minimum_size = Vector2(0, BOTTOM_BAR_H - 10)
	hover_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hover_label.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	hover_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	hover_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	brow.add_child(hover_label)
	brow.add_child(_bar_button("Next hero [Tab]", "next_hero", _next_hero))
	brow.add_child(_bar_button("Stronghold [T]", "stronghold", _open_first_town))
	brow.add_child(UIKit.make_primary(_bar_button("End turn [E]", "end_turn", _end_turn)))
	var watcher := Cursors.Watcher.new()
	watcher.check = _update_cursor
	hud.add_child(watcher)


## Map-screen buttons never keep keyboard focus. A focused button would swallow Space
## (move) and Tab (next hero) and could, for example, end the turn by accident.
func _hud_button(text: String, on_press: Callable) -> Button:
	var b := UIKit.button(text, on_press)
	b.focus_mode = Control.FOCUS_NONE
	return b


## A bottom-bar button with its forged icon.
func _bar_button(text: String, icon_id: String, on_press: Callable) -> Button:
	var b := _hud_button(text, on_press)
	b.icon = Art.icon(icon_id)
	b.custom_minimum_size = Vector2(190, 0)
	b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	return b


## Takes up the free width of a row, to push what follows to its end.
func _expander() -> Control:
	var c := Control.new()
	c.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return c


## Whose side the bars, the side panel and the hover line show: the player whose turn it
## is or, while the computer moves in a game with one person, that person.
func _shown_player() -> int:
	var pi := gs.current_index()
	if AIPlayer.is_ai(gs, pi):
		var watcher := AIPlayer.watcher(gs)
		if watcher >= 0:
			return watcher
	return pi


## Opens the screen on the side of `player_index`, the one person in a game that opens on
## the computer's move: what is in their sight is on their map, the bars and the side
## panel are theirs, and the map is centred on their first hero or stronghold, all as
## their own first turn will show it.
func open_on_side(player_index: int) -> void:
	gs.update_explored(player_index)
	refresh_hud()
	var heroes := gs.heroes_of(player_index)
	var towns := gs.towns_of(player_index)
	if heroes.is_empty() and towns.is_empty():
		return
	var cell: Vector2i = heroes[0]["pos"] if not heroes.is_empty() else towns[0]["pos"]
	camera.position = map_view.cell_center(cell) + _field_offset()
	_clamp_camera()
	camera.reset_smoothing()


func refresh_hud() -> void:
	if gs == null or hud == null:
		return
	var pi := _shown_player()
	if AIPlayer.is_ai(gs, pi):
		return  # the computer moves among several people: the screen is hidden, the bars stay as they are
	var p := gs.player(pi)
	UIKit.set_side(String(p["faction"]), String(p.get("subfaction", "")))   # the side's livery (decision 0053)
	var inc := gs.daily_income(pi)
	top_name.text = String(p["name"])
	top_name.add_theme_color_override("font_color", UIKit.faction_text(p["faction"]))
	top_faction.text = String(GameData.factions[p["faction"]]["name"])
	var day := int(gs.data["day"])
	top_day.text = "Day %d · Week %d" % [day, gs.week()]
	UIKit.clear(top_pips)
	top_pips.add_child(UIKit.pips((day - 1) % 7 + 1))
	UIKit.clear(top_medallion)
	top_medallion.add_child(UIKit.medallion(Art.emblem(p["faction"]), 70))
	UIKit.clear(res_row)
	var cur := GameData.currency(p["faction"])
	res_row.add_child(UIKit.res_well("req", p["res"]["req"], inc["req"], cur, p["faction"]))
	res_row.add_child(UIKit.res_well("prom", p["res"]["prom"], inc["prom"], "Promethium"))
	res_row.add_child(UIKit.res_well("relics", p["res"]["relics"], inc["relics"], "Relics"))
	_refresh_side()
	map_view.invalidate()


func _refresh_side() -> void:
	var pi := _shown_player()
	UIKit.clear(hero_body)
	CampaignUI.side_block(self, hero_body)
	_roster(pi)
	var h = gs.hero_by_id(map_view.selected_hero_id)
	if h != null and h["alive"] and h["owner"] == pi:
		_hero_details(h)
	else:
		hero_body.add_child(UIKit.label("Select a hero on the map.", 15, UIKit.DIM))


## The side's heroes and strongholds as a row of portraits, as in Heroes: under each hero
## how far it can still march today (gold) and its power points (its discipline's colour).
## A click picks a hero, a second click on the chosen one opens its screen; a stronghold
## opens. Each button's words are its name (kept for keyboard readers and tests).
func _roster(pi: int) -> void:
	hero_body.add_child(UIKit.heading("Your heroes and strongholds"))
	var flow := HFlowContainer.new()
	flow.add_theme_constant_override("h_separation", 6)
	flow.add_theme_constant_override("v_separation", 6)
	for hero in gs.heroes_of(pi):
		flow.add_child(_roster_hero(hero))
	for t in gs.towns_of(pi):
		flow.add_child(_roster_town(t))
	hero_body.add_child(flow)


func _roster_hero(hero: Dictionary) -> Control:
	var hs := HeroStats.compute(hero)
	var chosen: bool = int(hero["id"]) == map_view.selected_hero_id
	var v := UIKit.vbox(2)
	var card := UIKit.portrait_card(Art.hero_of(hero), "L%d" % hero["level"], "", Vector2(56, 70), true)
	var tip := "%s\nLevel %d %s\n%d of %d move left today" % [hero["name"], hero["level"], GameData.hero_classes[hero["class_id"]]["name"], hero["move_left"], hs["move"]]
	var b := UIKit.slot_button(card, _on_roster_hero.bind(hero["id"]), tip + ("\nClick again for the hero screen." if chosen else ""))
	_name_button(b, "%s · L%d · %d move" % [hero["name"], hero["level"], hero["move_left"]])
	if chosen:
		b.get_node("Glow").visible = true
		b.mouse_exited.connect(func(): b.get_node("Glow").visible = true)
	v.add_child(b)
	v.add_child(UIKit.mini_bar(float(hero["move_left"]) / maxf(1.0, hs["move"]), UIKit.GOLD, Vector2(56, 5)))
	var disc := Powers.discipline(hero)
	if not disc.is_empty():
		v.add_child(UIKit.mini_bar(float(Powers.points(hero)) / maxf(1.0, Powers.max_points(hero)), Color(String(disc["color"])), Vector2(56, 5)))
	return v


func _roster_town(t: Dictionary) -> Control:
	var tex := Art.tex("strongholds", String(t["faction"]) + "_token")
	var card := UIKit.portrait_card(tex, "", "", Vector2(56, 70))
	var b := UIKit.slot_button(card, _open_town.bind(t["id"]), "%s\nOpen the stronghold." % t["name"])
	_name_button(b, String(t["name"]))
	return b


## Gives a picture button its name as words nobody sees: the picture says it.
func _name_button(b: Button, words: String) -> void:
	b.text = words
	b.clip_text = true
	for c in ["font_color", "font_hover_color", "font_pressed_color", "font_hover_pressed_color", "font_focus_color", "font_disabled_color"]:
		b.add_theme_color_override(c, Color(0, 0, 0, 0))


func _on_roster_hero(id: int) -> void:
	if id == map_view.selected_hero_id:
		_open_hero(id)
	else:
		_select_hero(id, true)


func _hero_details(h: Dictionary) -> void:
	var cls: Dictionary = GameData.hero_classes[h["class_id"]]
	var hs := HeroStats.compute(h)
	hero_body.add_child(UIKit.rule())
	var nm := UIKit.title(h["name"], 19)
	nm.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	hero_body.add_child(nm)
	# Flowing rows: a long title or a high level's large numbers wrap, never widen the panel.
	var line := HFlowContainer.new()
	line.add_theme_constant_override("h_separation", 8)
	line.add_child(UIKit.label("Level %d %s" % [h["level"], cls["name"]], 16))
	var ht := HeroStats.title(h)
	if not ht.is_empty():
		var tl := UIKit.label(ht["name"], 16, UIKit.GOLD)
		tl.tooltip_text = ht["bonus"]
		tl.mouse_filter = Control.MOUSE_FILTER_PASS
		line.add_child(tl)
	hero_body.add_child(line)
	# The army as in Heroes: the hero's portrait beside the six places of the army.
	var army := UIKit.army_row(h, h["army"], ARMY_SLOT, 3, Callable(), _open_hero.bind(h["id"]), "", ARMY_HERO)
	hero_body.add_child(army)
	var next_xp := HeroStats.xp_for_level(h["level"] + 1)
	var prev_xp := HeroStats.xp_for_level(h["level"])
	# The side panel's gauges are drawn smaller, so the hero's numbers and bonuses stay in
	# sight above the panel's fade at 1600 x 900 (play-test F35).
	hero_body.add_child(UIKit.bar(float(h["xp"] - prev_xp) / maxf(1.0, next_xp - prev_xp), UIKit.accent(), "XP %d / %d" % [h["xp"], next_xp], SIDE_GAUGE))
	var mv := UIKit.bar(float(h["move_left"]) / maxf(1.0, hs["move"]), UIKit.GOLD.darkened(0.25), "Move %d / %d" % [h["move_left"], hs["move"]], SIDE_GAUGE)
	mv.tooltip_text = "Movement left today"
	hero_body.add_child(mv)
	var disc := Powers.discipline(h)
	if not disc.is_empty():
		var pool := UIKit.bar(float(Powers.points(h)) / maxf(1.0, Powers.max_points(h)), Color(String(disc["color"])).darkened(0.4), "%s %d / %d" % [disc["points"], Powers.points(h), Powers.max_points(h)], SIDE_GAUGE)
		pool.tooltip_text = "%s: spent on the powers of %s. +%d each morning in the field, all of it in your own stronghold." % [disc["points"], disc["name"], Powers.daily_regen(h)]
		hero_body.add_child(WindowArt.with_icon(pool, WindowArt.points_icon(String(disc["points"])), 24.0))
	var grid := HFlowContainer.new()
	grid.add_theme_constant_override("h_separation", 14)
	grid.add_child(UIKit.icon_label("attack", str(hs["attack"]), 17, UIKit.PARCHMENT, "Attack"))
	grid.add_child(UIKit.icon_label("defense", str(hs["defense"]), 17, UIKit.PARCHMENT, "Defence"))
	grid.add_child(UIKit.icon_label("damage", "%d-%d" % [hs["damage"][0], hs["damage"][1]], 17, UIKit.PARCHMENT, "Damage"))
	grid.add_child(UIKit.icon_label("health", str(hs["hp"]), 17, UIKit.PARCHMENT, "Health"))
	hero_body.add_child(grid)
	var extra := HeroWindow.bonus_lines(hs)
	if not extra.is_empty():
		var bl := UIKit.rich("\n".join(extra))
		bl.add_theme_font_size_override("normal_font_size", 15)
		bl.add_theme_font_size_override("bold_font_size", 15)
		hero_body.add_child(bl)
	var sd := GameData.subfaction(cls["faction"], h.get("subfaction", ""))
	if not sd.is_empty():
		var sl := UIKit.label("%s: %s" % [sd["name"], sd["bonus"]], 15, UIKit.DIM)
		sl.tooltip_text = sd["text"]
		sl.mouse_filter = Control.MOUSE_FILTER_PASS
		sl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		hero_body.add_child(sl)
	if h["class_id"] == "chaos_spawn":
		var sp := UIKit.label("A mindless Chaos Spawn. It grows stronger but learns no skills.", 16, UIKit.BAD)
		sp.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		hero_body.add_child(sp)
	if not h.get("boons", []).is_empty():
		hero_body.add_child(UIKit.heading("Gifts of the Dark Gods"))
		var counts := {}
		for b in h["boons"]:
			counts[b] = counts.get(b, 0) + 1
		for b in counts:
			hero_body.add_child(UIKit.label("%s%s" % [GameData.chaos_boons["boons"][b]["name"], " ×%d" % counts[b] if counts[b] > 1 else ""], 16))
	if not h["skills"].is_empty():
		hero_body.add_child(UIKit.heading("Skills"))
		var chips := HFlowContainer.new()
		chips.add_theme_constant_override("h_separation", 6)
		chips.add_theme_constant_override("v_separation", 6)
		for sid in h["skills"]:
			var sk: Dictionary = GameData.skills[sid]
			chips.add_child(UIKit.chip("%s %s" % [sk["name"], "●".repeat(int(h["skills"][sid]))], sk["text"] + "\nRank: " + GameData.skill_ranks[h["skills"][sid] - 1]))
		hero_body.add_child(chips)
	_hero_powers(h)
	_hero_relics(h)
	var buttons := HFlowContainer.new()
	buttons.add_theme_constant_override("h_separation", 6)
	buttons.add_theme_constant_override("v_separation", 6)
	var hero_btn := _hud_button("Hero screen [H]", _open_hero.bind(h["id"]))
	hero_btn.icon = Art.icon("hero")
	hero_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	buttons.add_child(hero_btn)
	var town = gs.town_at(h["pos"])
	if town != null and town["owner"] == h["owner"]:
		var enter := _hud_button("Enter stronghold", _open_town.bind(town["id"]))
		enter.icon = Art.icon("stronghold")
		enter.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		buttons.add_child(enter)
	hero_body.add_child(buttons)


## Hero panel: the powers the hero knows as small tiles, and a button for each map
## power it can cast today.
func _hero_powers(h: Dictionary) -> void:
	var disc := Powers.discipline(h)
	if disc.is_empty():
		return
	hero_body.add_child(UIKit.heading(disc["name"]))
	var tiles := HFlowContainer.new()
	tiles.add_theme_constant_override("h_separation", 5)
	tiles.add_theme_constant_override("v_separation", 5)
	for id in Powers.usable_all(h):
		var tile := UIKit.power_tile(id, 40, Powers.is_on(h, id))
		tiles.add_child(tile)
	hero_body.add_child(tiles)
	for id in Powers.map_powers(h):
		var err := gs.can_cast_map_power(h, id)
		var b := _hud_button("Cast %s (%d)" % [GameData.powers[id]["name"], Powers.cost(id)], _cast_map_power.bind(h["id"], id))
		b.tooltip_text = UIKit.power_tooltip(id) + ("\n" + err if err != "" else "")
		b.disabled = err != ""
		hero_body.add_child(b)


## Hero panel: the five relic slots, and how many spares are in the pack.
func _hero_relics(h: Dictionary) -> void:
	if GameData.hero_classes[h["class_id"]]["skills"].is_empty():
		return  # a Chaos Spawn wears nothing
	hero_body.add_child(UIKit.heading("Relics"))
	var rules: Dictionary = GameData.artifact_rules
	var row := UIKit.hbox(5)
	var worn: Dictionary = h.get("artifacts", {})
	for slot in rules["slots"]:
		row.add_child(UIKit.relic_tile(worn.get(slot, ""), 46, "Empty %s slot" % String(rules["slot_names"][slot]).to_lower()))
	var spare: int = h.get("pack", []).size()
	if spare > 0:
		var l := UIKit.label("+%d in pack" % spare, 15, UIKit.DIM)
		l.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		row.add_child(l)
	hero_body.add_child(row)


# --- Turn flow ---------------------------------------------------------------

func show_handover(new_week: bool) -> void:
	_close_town()
	_close_hero()
	_stop_aiming()
	_clear_path()
	if AIPlayer.is_ai(gs, gs.current_index()):
		# A campaign is saved here as well, and what waits for the person is read before the
		# computer moves.
		var game := gs
		await CampaignUI.turn_cards(self)
		if gs == game:
			AITurn.run(self)   # plays the computer's turn, then comes back here for the next player
		return
	# One person against the computer: nobody to hide the map from. A campaign's chapter
	# card has opened its first day already. People who are all allies share one map, so
	# the card only says whose turn it is (decision 0029).
	var shared: bool = AIPlayer.watcher(gs) >= 0 and gs.data["players"].size() > 1
	var solo: bool = shared and AIPlayer.humans(gs).size() == 1
	if solo and not new_week and (int(gs.data["day"]) > 1 or Campaign.active(gs)):
		_begin_turn()
		return
	map_view.visible = false
	hud.visible = false
	var p := gs.current_player()
	UIKit.set_side(String(p["faction"]), String(p.get("subfaction", "")))
	Audio.stop_music()
	Audio.sting("new_week" if new_week else "handover")
	var line := handover_line(new_week)
	# A new week shows the faction's stronghold, an ordinary handover its army's painting.
	var art: Texture2D = WindowArt.screen(["week"]) if new_week else null
	if art == null and new_week:
		art = Art.tex("strongholds", String(p["faction"]))
	if art == null:
		art = Art.tex("screens", "faction_" + String(p["faction"]))
	await _handover_card(p, line, art)
	if new_week:
		Hints.show(self, "new_week")
	_begin_turn()


## What the handover card says. The first of allied people on day 1 is handed nothing
## yet: for them the crusade begins (play-test F28).
func handover_line(new_week: bool) -> String:
	if new_week:
		return "A new week: fresh recruits have mustered."
	var shared: bool = AIPlayer.watcher(gs) >= 0 and gs.data["players"].size() > 1
	var solo: bool = shared and AIPlayer.humans(gs).size() == 1
	var first_up: bool = int(gs.data["day"]) == 1 and AIPlayer.humans(gs).find(gs.current_index()) == 0
	if solo or (shared and first_up):
		return "The crusade begins."
	return "Your ally hands you the field." if shared else "Other players, look away."


## The turn handover: a sheet of parchment over the faction's painting, sealed with the
## faction's medallion, saying the day and whose turn it is. Begin turn closes it.
func _handover_card(p: Dictionary, line: String, bg: Texture2D) -> void:
	modal_count += 1
	var center := _modal_layer(Color(0.03, 0.03, 0.035, 1.0), bg, "pan")
	var sheet := UIKit.parchment()
	sheet.add_theme_stylebox_override("panel", UIKit.piece("parchment", Color.WHITE, [40, 54, 40, 40]))
	sheet.custom_minimum_size = Vector2(460, 0)
	center.add_child(sheet)
	var v := UIKit.vbox(2)
	sheet.add_child(v)
	var ink := UIKit.PARCHMENT_INK
	var day := UIKit.caps("Day %d · Week %d" % [gs.data["day"], gs.week()], 16, ink)
	day.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(day)
	v.add_child(UIKit.spacer(8))
	var who := UIKit.rich("[center][b]%s[/b]\n[font_size=19][color=%s]%s[/color][/font_size][/center]" % [
		p["name"], UIKit.hex_color(Color("#5a4026")), GameData.factions[p["faction"]]["name"]])
	who.add_theme_color_override("default_color", ink)
	who.add_theme_font_override("bold_font", UIKit.caps_font(3))
	who.add_theme_font_size_override("bold_font_size", 32)
	who.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_child(who)
	var div := UIKit.rule()
	div.custom_minimum_size.x = 340
	div.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	v.add_child(UIKit.spacer(8))
	v.add_child(div)
	v.add_child(UIKit.spacer(6))
	var say := UIKit.label(line, 19, ink)
	say.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	say.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	v.add_child(say)
	# The faction's thought for the day, in its own voice (decision 0053).
	var thought := Flavour.thought(String(p["faction"]), int(gs.data["day"]))
	if thought != "":
		v.add_child(UIKit.spacer(12))
		var tt := UIKit.caps(Flavour.thought_title(String(p["faction"])), 12, Color("#7a5a36"))
		tt.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		v.add_child(tt)
		var tl := Flavour.label(thought, 380, 18, Color("#4a3018"), true)
		tl.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		v.add_child(tl)
	v.add_child(UIKit.spacer(18))
	var picker := Picker.new()
	var begin := UIKit.make_primary(UIKit.button("Begin turn", func(): picker.picked.emit(0)))
	begin.custom_minimum_size.x = 200
	begin.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	v.add_child(begin)
	begin.call_deferred("grab_focus")
	# The medallion over the top edge, a purity seal hanging from the bottom.
	var hang := Control.new()
	hang.mouse_filter = Control.MOUSE_FILTER_IGNORE
	sheet.add_child(hang)
	var med := UIKit.medallion(Art.emblem(p["faction"]), 76)
	med.anchor_left = 0.5
	med.anchor_right = 0.5
	med.offset_left = -38
	med.offset_right = 38
	med.offset_top = -54 - 38
	med.offset_bottom = med.offset_top + 76
	hang.add_child(med)
	var seal := UIKit.ornament("purity_seal", Vector2(110, 170))
	seal.anchor_left = 1.0
	seal.anchor_right = 1.0
	seal.anchor_top = 1.0
	seal.anchor_bottom = 1.0
	seal.offset_right = 6
	seal.offset_left = 6 - 110
	seal.offset_bottom = 40 + 112
	seal.offset_top = seal.offset_bottom - 170
	hang.add_child(seal)
	await picker.picked
	center.get_parent().queue_free()
	modal_count -= 1


## Opens the map for the person whose turn it is and tells them what happened meanwhile.
func _begin_turn() -> void:
	map_view.viewer = gs.current_index()
	# Saved before anything of the turn is taken, so a loaded autosave shows the news again.
	# A showcase (decision 0056) is not: it would push the player's own autosaves out.
	if Prefs.autosave_on() and not gs.is_game_over() and not Showcase.is_showcase(gs):
		SaveSlots.autosave(gs)
	await CampaignUI.turn_cards(self)  # the campaign's story cards, before the map opens
	_play_map_music()
	map_view.visible = true
	hud.visible = true
	var heroes := gs.heroes_of(gs.current_index())
	if not heroes.is_empty():
		_select_hero(heroes[0]["id"], true)
	elif not gs.towns_of(gs.current_index()).is_empty():
		camera.position = map_view.cell_center(gs.towns_of(gs.current_index())[0]["pos"]) + _field_offset()
		_clamp_camera()
		camera.reset_smoothing()
		map_view.selected_hero_id = -1
	refresh_hud()
	var news := gs.take_news(gs.current_index())
	var replays := gs.take_replays(gs.current_index())
	if not news.is_empty():
		var opts := ["Continue"] if replays.is_empty() else ["Watch the battle" if replays.size() == 1 else "Watch the battles", "Continue"]
		if await dialog("While you were away", "\n\n".join(news), opts, 620) == 0 and not replays.is_empty():
			for rp in replays:
				var side := "attacker" if int(rp["battle"]["attacker"]["player"]) == gs.current_index() else "defender"
				await _present_battle(rp["battle"], rp["result"], side)  # ends on its own casualty summary
	await _ambushes()
	if gs == null:
		return
	_band_hint()
	if int(gs.data["day"]) == 1:
		Hints.show(self, "first_turn")
	Hints.turn_begins(self)
	await _resolve_pending_level_ups()


## Roaming bands that marched up to this player's heroes in the night fall upon them as the
## turn begins (decision 0049): each is fought before the turn goes on. The hero takes
## command, lets its officers fight a quick battle, or retreats when it can.
func _ambushes() -> void:
	var game := gs
	for _i in 8:
		if gs == null or gs != game or gs.is_game_over():
			return
		var battle := gs.next_ambush(gs.current_index())
		if battle.is_empty():
			return
		var h = gs.hero_by_id(int(battle["attacker_hero_id"]))
		_select_hero(int(h["id"]), true)
		var fc := GameState.battle_forecast(battle)
		var word := GameState.threat_word(fc["safe"], fc["losses"])
		var col: Color = {"Easy": UIKit.GOOD, "Favourable": UIKit.GOOD, "Even": UIKit.GOLD}.get(word, UIKit.BAD)
		var row := UIKit.hbox(24)
		row.alignment = BoxContainer.ALIGNMENT_CENTER
		row.add_child(_army_column("Your army", battle["attacker"], true))
		var vs := UIKit.title("VS", 40)
		vs.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		row.add_child(vs)
		row.add_child(_army_column("Enemy", battle["defender"], false))
		var opts: Array = ["Take command", "Quick battle"]
		var can_run := GameState.can_retreat(battle, "attacker")
		var how := "Take command of the fight, or let the officers fight a quick battle."
		if can_run:
			opts.append("Retreat")
			how += " Or retreat: %s escapes to the %s, and the army is lost." % [h["name"], battle["attacker"]["retreat"]]
		var text := "[center]A band that roams out of its lair has marched up in the night and falls upon %s.\n[font_size=24]Threat: [b][color=%s]%s[/color][/b][/font_size]\n[color=#9a917f]%s[/color][/center]" % [
			h["name"], UIKit.hex_color(col), word, how]
		Audio.sfx("battle_horn")
		Hints.show(self, "band_ambush", row)
		var pick := await dialog(String(battle["title"]) + "!", text, opts, 760, false, 0, row)
		if gs == null or gs != game:
			return
		if can_run and pick == 2:
			var events := gs.finish_battle(battle, GameState.retreat_result(battle, "attacker"))
			map_view.invalidate()
			refresh_hud()
			await show_events(events)
			if gs == game and h["alive"]:
				_select_hero(int(h["id"]), true)   # the camera goes to the stronghold it escaped to
			continue
		_battle_choice = "play" if pick == 0 else "quick"
		await _run_battle(battle)
		map_view.invalidate()


## The first roaming band a player sees brings its hint (decision 0049).
func _band_hint() -> void:
	if gs == null or map_view == null:
		return
	var seen := map_view.visible_now()
	if gs.data.get("bands", []).any(func(b): return seen.has(b["pos"])):
		Hints.show(self, "band")


## A roaming band far weaker than the hero's army does not fight (decision 0049): it flees,
## or offers to join. The player answers; hunting it down asks the battle's question first.
func _band_offer(h: Dictionary, e: Dictionary) -> void:
	var band = Bands.by_id(gs, int(e["band_id"]))
	if band == null or h["owner"] != gs.current_index() or AIPlayer.is_ai(gs, int(h["owner"])):
		return
	var labels: Array = []
	var cancel := 0
	for i in e["options"].size():
		labels.append(String(e["options"][i]["label"]))
		if String(e["options"][i]["id"]) == "go":
			cancel = i
	var row := _army_column(Bands.family_name(band), {"player": -1, "hero": null, "stacks": band["guards"], "name": Bands.family_name(band)}, false)
	row.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	Hints.show(self, "band_offer", row)
	var pick := await dialog(String(e["title"]), UIKit.res_rich(String(e["text"]), _side_faction()), labels, 640, false, 0, row, null, "", null, cancel)
	if gs == null or pick < 0 or pick >= e["options"].size():
		return
	var id := String(e["options"][pick]["id"])
	if id == "fight" and not await _confirm_battle(h, Bands.battle(gs, h, band, true)):
		return
	var out := gs.answer_band(h, int(e["band_id"]), id)
	map_view.invalidate()
	refresh_hud()
	if out["battle"] != null:
		await _run_battle(out["battle"])
		return
	Audio.sfx("pickup" if id == "join" else "march", -6.0 if id != "join" else 0.0)
	await show_events(out["events"])


## Heroes with a level-up still to choose: those who gained it while defending on the
## other player's turn, or who were revived with one waiting.
func _resolve_pending_level_ups() -> void:
	if gs == null:
		return
	for h in gs.heroes_of(gs.current_index()):
		await _resolve_level_ups(h)


func _end_turn() -> void:
	if busy or modal_count > 0 or gs == null or gs.is_game_over():
		return
	Audio.sfx("end_turn")
	var flags := gs.end_turn()
	show_handover(flags["new_week"])


# --- Map input ---------------------------------------------------------------

func _process(delta: float) -> void:
	if camera == null or map_view == null or not map_view.visible:
		return
	_ease_zoom(delta)
	_keep_in_view(delta)
	if modal_count > 0:
		_pan_v = Vector2.ZERO
		return
	var dir := Vector2.ZERO
	if Input.is_key_pressed(KEY_A) or Input.is_key_pressed(KEY_LEFT):
		dir.x -= 1
	if Input.is_key_pressed(KEY_D) or Input.is_key_pressed(KEY_RIGHT):
		dir.x += 1
	if Input.is_key_pressed(KEY_W) or Input.is_key_pressed(KEY_UP):
		dir.y -= 1
	if Input.is_key_pressed(KEY_S) or Input.is_key_pressed(KEY_DOWN):
		dir.y += 1
	dir += _edge_pan_dir()
	# The pan gathers speed and coasts to a stop instead of starting and halting dead.
	_pan_v = _pan_v.lerp(dir.normalized() * PAN_SPEED, 1.0 - exp(-delta * (10.0 if dir != Vector2.ZERO else 7.0)))
	if _pan_v.length() > 4.0:
		camera.position += _pan_v * delta / camera.zoom.x
		_clamp_camera()
	else:
		_pan_v = Vector2.ZERO


## Where the mouse at the window's edge moves the map (decision 0042): a step left, right,
## up or down for each edge it touches, nothing while it is outside the window, the window
## is not in front, or there is no screen (the headless tests).
func _edge_pan_dir() -> Vector2:
	if not _mouse_in or DisplayServer.get_name() == "headless" or not get_window().has_focus():
		return Vector2.ZERO
	var vp := get_viewport().get_visible_rect().size
	var m := get_viewport().get_mouse_position()
	if not Rect2(Vector2.ZERO, vp).has_point(m):
		return Vector2.ZERO
	var d := Vector2.ZERO
	if m.x <= EDGE_PAN_PX:
		d.x -= 1
	elif m.x >= vp.x - 1.0 - EDGE_PAN_PX:
		d.x += 1
	if m.y <= EDGE_PAN_PX:
		d.y -= 1
	elif m.y >= vp.y - 1.0 - EDGE_PAN_PX:
		d.y += 1
	return d


## Notes what the map's clicks need to know of the mouse: whether it is over the window (the
## edge pan) and whether a left press is the second of a double-click.
func _input(event: InputEvent) -> void:
	if event is InputEventMouseMotion:
		_mouse_in = true
	elif event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		_press_frame = Engine.get_process_frames()
		_press_double = event.double_click


## The zoom eases toward where the wheel set it, keeping the point under the mouse in place.
func _ease_zoom(delta: float) -> void:
	var z := camera.zoom.x
	if absf(z - _zoom_to) < 0.001:
		return
	var nz := lerpf(z, _zoom_to, 1.0 - exp(-delta * 12.0))
	if absf(nz - _zoom_to) < 0.002:
		nz = _zoom_to
	var vp := get_viewport().get_visible_rect().size
	var m := get_viewport().get_mouse_position() - vp / 2.0
	camera.position += m * (1.0 / z - 1.0 / nz)
	camera.zoom = Vector2(nz, nz)
	_clamp_camera()


## While a hero marches the camera keeps it inside the middle of the open field, gliding
## along as it nears the edge rather than jumping to centre it.
func _keep_in_view(delta: float) -> void:
	if _follow_id < 0 or gs == null:
		return
	var h = gs.hero_by_id(_follow_id)
	_follow_t -= delta
	if h == null or not h["alive"] or (_follow_t <= 0.0 and map_view.march_lag(h) < 2.0):
		_follow_id = -1
		return
	if h["owner"] != map_view.viewer and not map_view.visible_now().has(h["pos"]):
		_follow_id = -1   # an enemy gone into the fog is not followed: that would give its road away
		return
	var vp := get_viewport().get_visible_rect().size
	var field := Rect2(Vector2(0, TOP_BAR_H), Vector2(vp.x - SIDE_PANEL_W, vp.y - TOP_BAR_H - BOTTOM_BAR_H))
	var inner := field.grow_individual(-field.size.x * 0.3, -field.size.y * 0.3, -field.size.x * 0.3, -field.size.y * 0.3)
	var at: Vector2 = map_view.get_global_transform_with_canvas() * map_view.hero_shown(h)
	var push := Vector2(at.x - clampf(at.x, inner.position.x, inner.end.x), at.y - clampf(at.y, inner.position.y, inner.end.y))
	if push != Vector2.ZERO:
		camera.position += push / camera.zoom.x * minf(1.0, delta * 6.0)
		_clamp_camera()


func _unhandled_input(event: InputEvent) -> void:
	if camera == null or modal_count > 0 or map_view == null or not map_view.visible:
		return
	if event is InputEventMouseButton and event.pressed:
		if event.button_index == MOUSE_BUTTON_WHEEL_UP:
			_zoom_to = clampf(_zoom_to * 1.15, 0.8, 2.6)
		elif event.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			_zoom_to = clampf(_zoom_to / 1.15, 0.8, 2.6)
	elif event is InputEventMouseMotion and (event.button_mask & (MOUSE_BUTTON_MASK_RIGHT | MOUSE_BUTTON_MASK_MIDDLE)):
		camera.position -= event.relative / camera.zoom
		_clamp_camera()
	elif event is InputEventKey and event.pressed and not event.echo:
		match event.keycode:
			KEY_E:
				_end_turn()
			KEY_TAB:
				_next_hero()
			KEY_T:
				_open_first_town()
			KEY_H:
				_open_hero(map_view.selected_hero_id)
			KEY_B:
				open_spellbook(map_view.selected_hero_id)
			KEY_SPACE:
				if not map_view.path_preview.is_empty():
					_move_selected(map_view.path_preview.duplicate())
			KEY_ESCAPE:
				_stop_aiming()
				_clear_path()


## The hero panel covers SIDE_PANEL_W px on the right, so the open field's centre
## is left of the window's centre. Adding this to a map point centres it in the field.
func _field_offset() -> Vector2:
	return Vector2(SIDE_PANEL_W / 2.0 / camera.zoom.x, 0)


## Keeps a marching hero in view: the camera glides after it while it walks (_keep_in_view).
## A hero that has gone far outside the open field (another hero's turn, a battle report) is
## brought back at once.
func _follow_hero(h: Dictionary) -> void:
	_follow_id = int(h["id"])
	_follow_t = 0.4
	var vp := get_viewport().get_visible_rect().size
	var field := Rect2(Vector2(0, TOP_BAR_H), Vector2(vp.x - SIDE_PANEL_W, vp.y - TOP_BAR_H - BOTTOM_BAR_H))
	var screen_pos: Vector2 = map_view.get_global_transform_with_canvas() * map_view.cell_center(h["pos"])
	if not field.grow(-40.0).has_point(screen_pos):
		camera.position = map_view.cell_center(h["pos"]) + _field_offset()
		_clamp_camera()


## Lets a marching hero's token catch up with its hex before the next step, so the march flows
## at the token's own pace. Never long, and not at all without a screen (the headless tests).
func _await_march(h: Dictionary) -> void:
	await get_tree().create_timer(STEP_DELAY).timeout
	if DisplayServer.get_name() == "headless":
		return
	var waited := 0.0
	while gs != null and map_view != null and map_view.visible and waited < 0.3 and map_view.march_lag(h) > MapView.HEX_SIZE * 0.9:
		await get_tree().process_frame
		waited += get_process_delta_time()


## Centres the open field on a map cell.
func show_place(cell: Vector2i) -> void:
	if camera == null or map_view == null or busy or modal_count > 0:
		return
	camera.position = map_view.cell_center(cell) + _field_offset()
	_clamp_camera()


## Centres the open field on a point of the map (the minimap's click and drag).
func look_at_world(p: Vector2) -> void:
	if camera == null or map_view == null:
		return
	camera.position = p + _field_offset()
	_clamp_camera()


## The part of the map the open field shows now, in map space (the minimap's view box).
func field_world_rect() -> Rect2:
	var vp := get_viewport().get_visible_rect().size
	var field := Rect2(Vector2(0, TOP_BAR_H), Vector2(vp.x - SIDE_PANEL_W, vp.y - TOP_BAR_H - BOTTOM_BAR_H))
	var to_map := map_view.get_global_transform_with_canvas().affine_inverse()
	var a: Vector2 = to_map * field.position
	var b: Vector2 = to_map * field.end
	return Rect2(a, b - a)


## The camera may travel until any map edge or corner sits in the middle of the
## open field (the shroud continues past the map), but no further.
func _clamp_camera() -> void:
	var size := map_view.map_pixel_size()
	var off := _field_offset()
	camera.position = camera.position.clamp(off, size + off)


func _on_hex_clicked(c: Vector2i) -> void:
	if busy or modal_count > 0 or gs.is_game_over():
		return
	if not aiming.is_empty():
		_aim_at(c)
		return
	var pi := gs.current_index()
	_click_serial += 1
	# The press that made this click came from the mouse (the tests call this directly).
	var by_mouse := _press_frame == Engine.get_process_frames()
	var own_town = gs.town_at(c)
	if own_town != null and int(own_town["owner"]) != pi:
		own_town = null
	if by_mouse and _press_double and own_town != null:
		# A double-click on your own stronghold enters it, moves left or not, and the hero
		# stays where it is (as in Heroes).
		_clear_path()
		_open_town(own_town["id"])
		return
	var h = gs.hero_at(c)
	if h != null and h["owner"] == pi:
		if h["id"] == map_view.selected_hero_id:
			var town = gs.town_at(c)
			if town != null and town["owner"] == pi:
				_open_town(town["id"])
		else:
			_select_hero(h["id"], false)
		return
	var sel = gs.hero_by_id(map_view.selected_hero_id)
	if sel == null or not sel["alive"]:
		var town = gs.town_at(c)
		if town != null and town["owner"] == pi:
			_open_town(town["id"])
		return
	if not map_view.path_preview.is_empty() and map_view.path_preview[-1] == c:
		if by_mouse and own_town != null:
			# Maybe the first click of a double-click, which enters the stronghold instead.
			var serial := _click_serial
			await get_tree().create_timer(DOUBLE_CLICK_WAIT).timeout
			if serial != _click_serial or gs == null or busy or modal_count > 0 or map_view.path_preview.is_empty() or map_view.path_preview[-1] != c:
				return
		_move_selected(map_view.path_preview.duplicate())
		return
	var p := gs.find_path(sel, c)
	if p.is_empty():
		_clear_path()
		hover_label.text = "[color=#d65a4a]No route there.[/color]"
		return
	map_view.path_preview = p["path"]
	map_view.path_costs = p["costs"]
	map_view.invalidate()
	_on_hex_hovered(c)


func _on_hex_hovered(c: Vector2i) -> void:
	if gs == null or hover_label == null:
		return
	if not aiming.is_empty():
		var ok: bool = map_view.reach.has(c)
		hover_label.text = "[color=#d4a64a]%s[/color]: %s   ·   Right-click or Esc to cancel." % [GameData.powers[aiming["power"]]["name"], "click to arrive here" if ok else "pick a marked hex"]
		_update_cursor()
		return
	hover_label.text = _describe(c)
	_cursor_key = 0
	_update_cursor()


## A right-click on the map: puts away a power being aimed, or else shows what stands on the
## place (decision 0042). A planned road stays; Esc clears it.
func _on_hex_right_clicked(c: Vector2i) -> void:
	if not aiming.is_empty():
		_stop_aiming()
		return
	show_place_info(c)


## The card of what stands on `cell` (PlaceInfo), beside the mouse or the point `at`.
func show_place_info(cell: Vector2i, at := Vector2(-1, -1)) -> void:
	if gs == null or map_view == null or not map_view.visible or busy or modal_count > 0 or not gs.in_bounds(cell):
		return
	var card := PlaceInfo.new()
	overlay.add_child(card)
	var vp := get_viewport().get_visible_rect().size
	var field := Rect2(0, TOP_BAR_H, vp.x - SIDE_PANEL_W, vp.y - TOP_BAR_H - BOTTOM_BAR_H)
	if not card.setup(gs, _shown_player(), cell, gs.hero_by_id(map_view.selected_hero_id), at if at.x >= 0.0 else get_viewport().get_mouse_position(), field):
		card.queue_free()
		return
	_place_info = card
	modal_count += 1
	Hints.cover(card)   # a hint card waits under it
	Audio.sfx("ui_hover", -4.0)
	card.closed.connect(func():
		modal_count = maxi(0, modal_count - 1)
		if _place_info == card:
			_place_info = null)
	card.look_again.connect(_look_again)


## A right-click while a place's card is open: the place under it, if it is on the open map.
func _look_again(at: Vector2) -> void:
	if map_view == null:
		return
	var vp := get_viewport().get_visible_rect().size
	if not Rect2(0, TOP_BAR_H, vp.x - SIDE_PANEL_W, vp.y - TOP_BAR_H - BOTTOM_BAR_H).has_point(at):
		return
	var to_map := map_view.get_global_transform_with_canvas().affine_inverse()
	show_place_info(Hex.from_pixel(to_map * at, MapView.HEX_SIZE), at)


func _close_place_info() -> void:
	if _place_info != null and is_instance_valid(_place_info):
		_place_info.close()
	_place_info = null


## The cursor over the map says what a click there would do (decision 0021): march,
## attack, enter a stronghold, claim a site, cast the power being aimed, or nothing.
## While a march or the computer is busy it is an hourglass.
func _update_cursor() -> void:
	var c: Vector2i = map_view.hover if map_view != null else Vector2i(-1, -1)
	var sel = gs.hero_by_id(map_view.selected_hero_id) if gs != null and map_view != null else null
	var key := hash([c, busy, modal_count, aiming.get("power", ""), map_view.selected_hero_id if map_view != null else -1,
		sel["pos"] if sel != null else Vector2i(-1, -1), map_view.visible if map_view != null else false])
	if key == _cursor_key:
		return
	_cursor_key = key
	Cursors.on_map(map_cursor(c))


func map_cursor(c: Vector2i) -> String:
	if gs == null or map_view == null or not map_view.visible:
		return "pointer"
	if busy:
		return "busy"
	if modal_count > 0 or gs.is_game_over() or not gs.in_bounds(c):
		return "pointer"
	if not aiming.is_empty():
		return "cast" if map_view.reach.has(c) else "blocked"
	var pi := gs.current_index()
	var h = gs.hero_at(c)
	if h != null and h["owner"] == pi:
		var own_town = gs.town_at(c)
		if h["id"] == map_view.selected_hero_id and own_town != null and own_town["owner"] == pi:
			return "enter"
		return "pointer"
	var sel = gs.hero_by_id(map_view.selected_hero_id)
	var town = gs.town_at(c)
	if sel == null or not sel["alive"] or sel["owner"] != pi:
		return "enter" if town != null and town["owner"] == pi else "pointer"
	if not gs.player(pi)["explored"].has(c):
		return "move"
	if gs.move_cost(c) < 0:
		return "blocked"
	var pv: Dictionary = gs.battle_preview(sel, c)
	if not pv.is_empty() and ((pv["context"] == "lair" and not pv.get("band", false)) or map_view.visible_now().has(c)):
		return "attack"
	if gs.band_at(c) != null and map_view.visible_now().has(c):
		return "attack"   # a roaming band that would flee or join (decision 0049)
	if (town != null and int(town["owner"]) != pi and gs.allied(int(town["owner"]), pi)) or (h != null and gs.allied(int(h["owner"]), pi)):
		return "blocked"   # an ally's stronghold or hero
	if town != null:
		return "enter" if town["owner"] == pi else "visit"
	var obj = gs.object_at(c)
	if obj != null and not gs._is_ruin(obj):
		return "visit"
	return "move"


## Guards or a garrison in words, each kind of unit named once with how many bands it
## stands in: "Lots of Plague Zombies in three bands" (play-test F06).
static func guard_words(stacks: Array) -> String:
	var order: Array = []
	var total := {}
	var bands := {}
	for st in stacks:
		var id := String(st["unit"])
		if not total.has(id):
			order.append(id)
			total[id] = 0
			bands[id] = 0
		total[id] += int(st["count"])
		bands[id] += 1
	var out: Array = []
	for id: String in order:
		var w := "%s %s" % [UIKit.size_word(total[id]), GameData.unit(id)["name"]]
		if bands[id] > 1:
			var n: int = bands[id]
			w += " in %s bands" % (["two", "three", "four", "five", "six", "seven"][n - 2] if n <= 7 else str(n))
		out.append(w)
	return ", ".join(out)


## A roaming band in words for the hover line and the place card (decision 0049): who it is,
## where it roams, and what it would do if `hero` (may be null) walked into it.
func band_words(band: Dictionary, hero) -> String:
	var lair = gs.object_by_id(int(band.get("home", -1)))
	var home := ("the " + String(GameData.object_def(lair["type"])["name"])) if lair != null else "its lair"
	var s := "[color=#d4a64a]%s[/color] of the %s: %s. It roams within %d hexes of %s." % [Bands.title_of(band), Bands.family_name(band),
		guard_words(band["guards"]), int(Bands.cfg().get("leash", 4)), home]
	if hero != null and hero["alive"] and int(hero["owner"]) == gs.current_index():
		match Bands.offer_kind(gs, hero, band):
			"flee":
				s += " It would flee from %s's army." % hero["name"]
			"join":
				s += " It would offer to join %s." % hero["name"]
	return s


func _describe(c: Vector2i) -> String:
	if not gs.in_bounds(c):
		return ""
	var pi := _shown_player()
	if not gs.player(pi)["explored"].has(c):
		return "Unexplored"
	var t := GameData.terrain(gs.terrain_at(c))
	var parts: Array = []
	parts.append("%s (%s)" % [t["name"], "impassable" if t["cost"] < 0 else "move cost %d" % t["cost"]])
	var town = gs.town_at(c)
	if town != null:
		if int(town["owner"]) < 0:
			var g := guard_words(town["garrison"])
			parts.append("[color=#d4a64a]%s[/color], held by no one. %s" % [town["name"], ("Garrison: " + g + ". Storm it to make it yours.") if g != "" else "Walk in to take it."])
		else:
			var ally := " (your ally)" if int(town["owner"]) != pi and gs.allied(int(town["owner"]), pi) else ""
			parts.append("[color=#d4a64a]%s[/color] of %s%s" % [town["name"], gs.player(town["owner"])["name"], ally])
	var obj = gs.object_at(c)
	if obj != null:
		var def := GameData.object_def(obj["type"])
		var s := "[color=#d4a64a]%s[/color]: %s" % [def["name"], UIKit.res_rich(String(def["text"]), String(gs.player(pi)["faction"]), 16)]
		if def["kind"] == "site":
			s += " Owner: %s." % ("nobody" if obj["owner"] < 0 else gs.player(obj["owner"])["name"] + (" (your ally)" if int(obj["owner"]) != pi and gs.allied(int(obj["owner"]), pi) else ""))
		if def["kind"] != "lair" and GameState.is_guarded(obj):
			s += " Guarded by " + guard_words(obj["guards"]) + ": beat them to take it."
		if def["kind"] == "lair":
			var relic := GameState.relic_words(obj)
			if obj["cleared"]:
				s = "[color=#d4a64a]%s[/color] (purged)" % def["name"]
				if relic != "":
					# Its victor fell in the fight: the relic waits for the next hero to enter.
					s += ". [color=#d4a64a]%s still lies here.[/color]" % (relic.left(1).to_upper() + relic.substr(1))
				if obj.has("rises_week"):
					s += "%s Its master rises again in week %d." % ["" if relic != "" else ".", int(obj["rises_week"])]
			else:
				s += " Guards: " + guard_words(obj["guards"]) + "."
				var strength := GameState.boss_strength_pct(obj)
				if int(obj.get("risen", 0)) > 0:
					s += " Risen again."
				if strength != 0:
					s += " Its master is %d%% %s than at full strength." % [absi(strength), "stronger" if strength > 0 else "weaker"]
				# A relic that this place alone holds (a campaign map's): its definition does not tell of it.
				if relic != "" and not def.has("artifact") and not def.has("pool"):
					s += " [color=#d4a64a]They hold %s.[/color]" % relic
		parts.append(s)
	var band = gs.band_at(c)
	if band != null and map_view.visible_now().has(c):
		parts.append(band_words(band, gs.hero_by_id(map_view.selected_hero_id)))
	var h = gs.hero_at(c)
	if h != null and (h["owner"] == pi or gs.visible_cells(pi).has(c)):
		var army_n := 0
		for st in h["army"]:
			army_n += st["count"]
		var whose: String = gs.player(h["owner"])["name"] + (", your ally" if int(h["owner"]) != pi and gs.allied(int(h["owner"]), pi) else "")
		parts.append("[color=#d4a64a]%s[/color], level %d (%s), %s" % [h["name"], h["level"], whose, "%s troops" % UIKit.size_word(army_n).to_lower() if army_n > 0 else "alone"])
	var path := map_view.path_preview
	if not path.is_empty() and path[-1] == c:
		var sel = gs.hero_by_id(map_view.selected_hero_id)
		if sel != null:
			var cost: int = map_view.path_costs[-1]
			parts.append("Route: %d move%s. Click again or press Space to go." % [cost, "" if cost <= sel["move_left"] else " (more than this turn)"])
	return "   ·   ".join(parts)


func _select_hero(id: int, center: bool) -> void:
	aiming = {}
	map_view.selected_hero_id = id
	Audio.sfx("hero_select")
	_clear_path()
	var h = gs.hero_by_id(id)
	if h != null:
		map_view.reach = gs.reachable(h)
		if center:
			camera.position = map_view.cell_center(h["pos"]) + _field_offset()
			_clamp_camera()
	refresh_hud()


func _clear_path() -> void:
	if map_view == null:
		return
	map_view.path_preview = []
	map_view.path_costs = []
	map_view.invalidate()


func _next_hero() -> void:
	if busy or modal_count > 0:
		return
	var heroes := gs.heroes_of(gs.current_index())
	if heroes.is_empty():
		return
	heroes.sort_custom(func(a, b): return a["move_left"] > 0 and b["move_left"] <= 0)
	var idx := 0
	for i in heroes.size():
		if heroes[i]["id"] == map_view.selected_hero_id:
			idx = (i + 1) % heroes.size()
	_select_hero(heroes[idx]["id"], true)


func _move_selected(path: Array) -> void:
	var h = gs.hero_by_id(map_view.selected_hero_id)
	if h == null or busy:
		return
	busy = true
	var target: Vector2i = path[-1]
	var retreated := false
	hover_label.text = ""
	_clear_path()
	map_view.reach = {}
	for step in path:
		var before: Vector2i = h["pos"]
		if gs.move_cost(step) <= h["move_left"]:
			var pv := gs.battle_preview(h, step)
			if not pv.is_empty():
				Audio.visit(gs.object_at(step))
			if not pv.is_empty() and not await _confirm_battle(h, pv):
				break
		var found = gs.object_at(step)   # read before the move: a cache or relic is gone once taken
		var res := gs.move_hero(h, [step])
		map_view.invalidate()
		refresh_hud()
		var offer := AIPlayer._band_offer(res["events"])
		if not offer.is_empty():
			await _band_offer(h, offer)
			break
		if res["battle"] != null:
			await _run_battle(res["battle"])
			# A hero that retreated stands in a stronghold far from the march (F29).
			retreated = h["alive"] and Hex.distance(h["pos"], step) > 1
			break
		# A place first seen on the way is told (Campaign.sighted), and the march goes on.
		if not res["events"].is_empty() and res["events"].all(func(e): return e.get("sighted", false)):
			await show_events(res["events"])
			res["events"] = []
			if gs == null:
				break
		if not res["events"].is_empty():
			Audio.visit(found)
			await _let_fx_show(map_view.visit_fx(h, found, res["events"]))
			await show_events(res["events"])
			break
		if h["pos"] == before:
			break
		Audio.sfx("march", -8.0)
		_follow_hero(h)
		await _await_march(h)
	busy = false
	if gs == null or gs.is_game_over():
		return  # the victory screen already returned to the main menu
	_band_hint()
	if h["alive"] and retreated:
		# The march is over: the camera goes to where the hero now stands, no path drawn.
		map_view.reach = gs.reachable(h)
		camera.position = map_view.cell_center(h["pos"]) + _field_offset()
		_clamp_camera()
	elif h["alive"]:
		map_view.reach = gs.reachable(h)
		if h["pos"] != target:
			var p := gs.find_path(h, target)
			if not p.is_empty():
				map_view.path_preview = p["path"]
				map_view.path_costs = p["costs"]
		var town = gs.town_at(h["pos"])
		if h["pos"] == target and town != null and town["owner"] == h["owner"]:
			_open_town(town["id"])
	else:
		map_view.selected_hero_id = -1
	refresh_hud()


# --- Map powers --------------------------------------------------------------

## Casts a map power for the hero. A march power works at once; a teleport first asks
## for a hex: the legal ones are outlined like the hero's reach.
func _cast_map_power(hero_id: int, power_id: String) -> void:
	var h = gs.hero_by_id(hero_id)
	if h == null or busy or modal_count > 0 or gs.is_game_over():
		return
	var err := gs.can_cast_map_power(h, power_id)
	var from := map_view.hero_shown(h)
	if err == "" and Powers.map_fx(power_id)["type"] == "teleport":
		var cells := gs.map_power_cells(h, power_id)
		if cells.is_empty():
			err = "There is no open ground in reach."
		else:
			_clear_path()
			aiming = {"hero_id": hero_id, "power": power_id}
			var marked := {}
			for c in cells:
				marked[c] = 0
			map_view.reach = marked
			hover_label.text = "[color=#d4a64a]%s[/color]: pick a marked hex.   ·   Right-click or Esc to cancel." % GameData.powers[power_id]["name"]
			return
	if err == "":
		err = gs.cast_map_power(h, power_id)
	_after_map_power(h, power_id, err, from)


func _aim_at(c: Vector2i) -> void:
	var h = gs.hero_by_id(aiming["hero_id"])
	# A click beside the marked hexes cancels; _stop_aiming needs `aiming` to still
	# name the hero, so that it can put the hero's own reach back.
	if h == null or not map_view.reach.has(c):
		_stop_aiming()
		return
	var power_id: String = aiming["power"]
	aiming = {}
	var from := map_view.hero_shown(h)
	_after_map_power(h, power_id, gs.cast_map_power(h, power_id, c), from)
	camera.position = map_view.cell_center(h["pos"]) + _field_offset()
	_clamp_camera()


func _after_map_power(h: Dictionary, power_id: String, err: String, from: Vector2) -> void:
	if err != "":
		Audio.sfx("ui_deny")
		hover_label.text = "[color=#d65a4a]%s[/color]" % err
	else:
		Audio.sfx(String(FxRecipes.map_power(power_id).get("sfx", "shrine")), -4.0)
		map_view.power_fx(h, power_id, from)
		hover_label.text = "[color=#d4a64a]%s[/color] casts %s." % [h["name"], GameData.powers[power_id]["name"]]
	_clear_path()
	map_view.reach = gs.reachable(h)
	refresh_hud()


## Leaves teleport aiming without casting.
func _stop_aiming() -> void:
	if aiming.is_empty() or gs == null or map_view == null:
		aiming = {}
		return
	var h = gs.hero_by_id(aiming["hero_id"])
	aiming = {}
	map_view.reach = gs.reachable(h) if h != null and h["alive"] else {}
	hover_label.text = ""


# --- Battles and events ------------------------------------------------------

## Whether a person defended in front of the screen (took command on the battlefield, or
## was shown the quick battle as its defender): they saw the battle, so it is not told
## again as news, nor replayed, when their turn comes (decision 0032).
func defender_saw(battle: Dictionary, ctl: Dictionary) -> bool:
	if not _is_person(int(battle["defender"]["player"])):
		return false
	if ctl.is_empty():
		return _person_side(battle) == "defender"
	return String(ctl.get("defender", "")) == "human"


## Fights a battle that has begun on the map and applies its result. A person on
## either side can command it on the battlefield (TacticalScene, decision 0012);
## otherwise, or when the attacking player asked for a quick battle, the resolver fights
## it at once and the old animated summary shows it. Returns GameState.finish_battle's
## events; with show == false the caller shows them itself (the computer's turn does).
func _run_battle(battle: Dictionary, show := true) -> Array:
	var game := gs
	var choice := _battle_choice
	_battle_choice = ""
	var ctl := await _battle_commanders(battle, choice)
	if gs == null or gs != game:
		return []
	var result := {}
	# A side may quit before battle is joined (decision 0029): a person defending chose
	# to retreat, or a computer defender judges the fight lost.
	if String(ctl.get("retreat", "")) != "":
		result = GameState.retreat_result(battle, String(ctl["retreat"]))
	elif AIPlayer.is_ai(gs, int(battle["defender"]["player"])):
		result = AIPlayer.pre_battle_retreat(gs, battle)
	if result.is_empty() and ctl.is_empty():
		var holder: Array = []
		resolver.finished.connect(func(_b, r): holder.append(r), CONNECT_ONE_SHOT)
		resolver.start(battle)
		while holder.is_empty():
			await get_tree().process_frame
		result = holder[0]
		await _present_battle(battle, result, _person_side(battle))
	elif result.is_empty():
		result = await _play_battle(battle, ctl)
	if gs == null or gs != game or result.is_empty():
		return []  # the game was left or loaded while the battle played
	if defender_saw(battle, ctl):
		battle["defender_watched"] = true
	var events := gs.finish_battle(battle, result)
	refresh_hud()
	if show:
		await show_events(events)
	return events


## True if a person (not the computer, not neutral guards) commands this player.
func _is_person(player_index: int) -> bool:
	return player_index >= 0 and String(gs.player(player_index).get("ai", "")) == ""


## The side whose eyes the battle is seen through: the attacker if a person attacks,
## else the defender if a person defends.
func _person_side(battle: Dictionary) -> String:
	if _is_person(int(battle["attacker"]["player"])):
		return "attacker"
	if _is_person(int(battle["defender"]["player"])):
		return "defender"
	return "attacker"


## Who gives the orders in a played battle: {"attacker": "human" | "ai", "defender": ...},
## {} for a quick battle, or {"retreat": "defender"} when the defender runs before the
## battle (decision 0029). The attacking player chose in _confirm_battle; a person who is
## attacked is asked here whether to take command, or to retreat when their hero can.
func _battle_commanders(battle: Dictionary, choice: String) -> Dictionary:
	var att_person := _is_person(int(battle["attacker"]["player"]))
	var def_person := _is_person(int(battle["defender"]["player"]))
	var def_flees := def_person and GameState.can_retreat(battle, "defender")
	var quick := att_person and choice == "quick"
	if quick and not def_flees:
		return {}
	var att_plays := att_person and not quick
	var def_plays := false
	if def_person:
		var who: String = gs.player(int(battle["defender"]["player"]))["name"]
		var foe: String = String(battle["attacker"]["hero"]["name"]) if battle["attacker"]["hero"] != null else "The enemy"
		var what := "your stronghold" if battle["context"] == "siege" else "your army"
		if battle["defender"]["hero"] != null:
			what = "%s and %s" % [battle["defender"]["hero"]["name"], "the garrison" if battle["context"] == "siege" else "their army"]
		var how := "Take the mouse to command the defence yourself, or leave it to your officers." if att_plays else "Command the defence yourself, or let it be fought out as a quick battle."
		var opts: Array = ["Take command", "Let the officers fight" if att_plays else "Quick battle"]
		if quick:
			how = "They chose a quick battle."
			opts = ["Stand and fight"]
		if def_flees:
			how += " Or retreat: %s escapes to the %s, and the army is lost." % [battle["defender"]["hero"]["name"], battle["defender"]["retreat"]]
			opts.append("Retreat")
		var text := "[center]%s attacks %s.\n[color=#9a917f]%s[/color][/center]" % [foe, what, how]
		Audio.sfx("battle_horn")
		if def_flees: Hints.show_to(self, "retreat_question", int(battle["defender"]["player"]))
		var pick := await dialog("%s: to arms!" % who, text, opts, 620)
		if def_flees and pick == opts.size() - 1:
			return {"retreat": "defender"}
		def_plays = pick == 0 and not quick
	if not att_plays and not def_plays:
		return {}
	return {"attacker": "human" if att_plays else "ai", "defender": "human" if def_plays else "ai"}


## Opens the battlefield and returns the result once the players have seen the outcome
## ({} if the game was left meanwhile).
func _play_battle(battle: Dictionary, ctl: Dictionary) -> Dictionary:
	modal_count += 1
	var scene := TacticalScene.new()
	scene.ground = _battle_ground(battle)
	overlay.add_child(scene)
	scene.setup(battle, ctl, "attacker" if ctl["attacker"] == "human" else "defender")
	scene.time_scale = battle_time_scale
	# A card about the map that still waits to be closed would lie over the battlefield's
	# turn order for the whole battle (decision 0076): it goes, and those not yet shown
	# come again at their moment.
	Hints.clear()
	Hints.show(self, "battlefield", scene)
	Hints.battle_opens(self, battle, ctl, scene)
	await scene.play()
	var result: Dictionary = scene.result
	scene.queue_free()
	modal_count -= 1
	if gs != null:
		_play_map_music()
	return result


## The map terrain where a battle is fought, which the battlefield is painted with
## ("" lets the battlefield choose).
func _battle_ground(battle: Dictionary) -> String:
	if gs == null or not battle.has("target_pos"):
		return ""
	var p: Vector2i = battle["target_pos"]
	return gs.terrain_at(p) if gs.in_bounds(p) else ""


## Full-screen animated replay of a fought battle, seen from `viewer`'s side ("" for
## the current player's): the battlefield for a played battle, the summary scene for a
## quick one.
func _present_battle(battle: Dictionary, result: Dictionary, viewer := "") -> void:
	if not result.has("events"):
		return
	if viewer == "":
		viewer = "attacker" if int(battle["attacker"]["player"]) == gs.current_index() else "defender"
		if AIPlayer.is_ai(gs, int(battle["attacker"]["player"])):
			viewer = "defender"   # a person watches the computer's attack from their own side
	modal_count += 1
	Hints.clear()   # no card about the map lies over the battle (decision 0076)
	if result.get("tactical", false):
		var replay := TacticalScene.new()
		replay.ground = _battle_ground(battle)
		overlay.add_child(replay)
		replay.setup_replay(battle, result, viewer)
		replay.time_scale = battle_time_scale
		await replay.play()
		replay.queue_free()
	else:
		var scene := BattleScene.new()
		overlay.add_child(scene)
		scene.setup(battle, result, viewer)
		scene.time_scale = battle_time_scale
		await scene.play()
		scene.queue_free()
	modal_count -= 1
	if gs != null:
		_play_map_music()


## "Attack or withdraw?" before a hero steps into a battle. Shows both armies and a
## threat rating from a few simulated battles. Returns true to attack; _battle_choice
## then says whether the player commands the battle ("play") or wants it quick.
func _confirm_battle(h: Dictionary, battle: Dictionary) -> bool:
	var fc := GameState.battle_forecast(battle)
	var word := GameState.threat_word(fc["safe"], fc["losses"])
	var col: Color = {"Easy": UIKit.GOOD, "Favourable": UIKit.GOOD, "Even": UIKit.GOLD}.get(word, UIKit.BAD)
	var notes: Array = []
	if fc["win"] > 0.0:
		notes.append("Expected losses: about %d%% of your troops." % int(round(fc["losses"] * 100.0)))
	if fc["hero_falls"] >= 0.3:
		notes.append("[color=#d65a4a]%s will likely fall.[/color]" % h["name"])
	var row := UIKit.hbox(24)
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_child(_army_column("Your army", battle["attacker"], true))
	var vs := UIKit.title("VS", 40)
	vs.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(vs)
	row.add_child(_army_column("Enemy", battle["defender"], false))
	Audio.sfx("battle_horn")
	Hints.battle_question(self, battle, row)
	var text := "[center][font_size=24]Threat: [b][color=%s]%s[/color][/b][/font_size]\n%s\n[color=#9a917f]Attack to command the battle yourself, or let your officers fight a quick battle. Withdraw to keep your movement.[/color][/center]" % [UIKit.hex_color(col), word, "  ".join(notes)]
	var cry := Flavour.cry(String(gs.player(int(h["owner"]))["faction"]), int(gs.data["day"]) + int(h["id"]))
	if cry != "":
		text = "[center][i][font_size=20][color=%s]“%s”[/color][/font_size][/i][/center]\n" % [UIKit.hex_color(Flavour.COLOUR), cry] + text
	var pick := await dialog(battle_question_title(battle), text, ["Attack!", "Quick battle", "Withdraw"], 760, false, 0, row, null, "", null, 2)
	_battle_choice = ["play", "quick", ""][pick]
	return pick <= 1


## The title of the attack question. Guards on a mine, a site or a cache are not a lair
## (play-test F04): the same test as the hint's (Hints.battle_question).
func battle_question_title(battle: Dictionary) -> String:
	match String(battle["context"]):
		"siege":
			return "Storm the stronghold?"
		"field":
			return "Battle in the field?"
	if battle.get("band", false):
		return "Attack the band?"
	var obj = gs.object_by_id(int(battle.get("object_id", -1))) if gs != null else null
	if obj != null and String(GameData.object_def(obj["type"]).get("kind", "")) != "lair":
		return "Attack the guards?"
	return "Assault the lair?"


func _army_column(title: String, side: Dictionary, exact: bool) -> Control:
	var v := UIKit.vbox(6)
	v.custom_minimum_size = Vector2(320, 0)
	var who := title
	if int(side["player"]) >= 0 and not exact:
		who = gs.player(int(side["player"]))["name"]
	elif int(side["player"]) < 0:
		who = String(side.get("name", "Neutral guards"))   # a roaming band and lair guards fight under their family's name
	var t := UIKit.title(who, 20)
	t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(t)
	var grid := GridContainer.new()
	grid.columns = 4
	grid.add_theme_constant_override("h_separation", 6)
	grid.add_theme_constant_override("v_separation", 6)
	if side["hero"] != null:
		grid.add_child(UIKit.portrait_card(Art.hero_of(side["hero"]), "L%d" % int(side["hero"]["level"]), String(side["hero"]["name"]), Vector2(74, 92), true))
	for st in side["stacks"]:
		var u := GameData.unit(st["unit"])
		var n: String = str(st["count"]) if exact else UIKit.size_tag(int(st["count"]))
		grid.add_child(UIKit.portrait_card(Art.unit(st["unit"]), n, "%s: %s" % [u["name"], n], Vector2(74, 92), false))
	v.add_child(grid)
	if int(side.get("defense_bonus", 0)) > 0:
		v.add_child(UIKit.label("Walls: +%d defence" % int(side["defense_bonus"]), 14, UIKit.DIM))
	return v


## Lets a map effect play for `sec` before a window covers the map (nothing when the map is
## hidden, or when there is no screen to watch it on, as in the headless tests).
func _let_fx_show(sec: float) -> void:
	if sec > 0.0 and map_view.visible and DisplayServer.get_name() != "headless":
		await get_tree().create_timer(sec).timeout


func show_events(events: Array) -> void:
	for e in events:
		Hints.for_event(self, e)
		match e["type"]:
			"message":
				Audio.message_cue(String(e["title"]))
				if e.has("town_id") and Triumph.plays() and gs.town_by_id(int(e["town_id"])) != null:
					# A stronghold taken: its banners come down and ours go up (decision 0037).
					await Triumph.play_fall(self, gs, e)
				elif e.get("story", false):
					await CampaignUI.show_news(self, e)
				else:
					if e.has("artifact") or e.has("powers"):
						Audio.sfx("pickup" if e.has("artifact") else "shrine")
					_hint_for(e)
					var look := _message_look(e)
					await dialog(e["title"], UIKit.res_rich(String(e["text"]), _side_faction()), ["Continue"], 560, look[1] != "", 0, _message_art(e), look[0], look[1])
			"battle_report":
				await _battle_report(e)
			"level_up":
				var h = gs.hero_by_id(e["hero_id"])
				if h != null and h["owner"] == gs.current_index():
					await _resolve_level_ups(h)
					map_view.level_fx(h)   # the hero flashes on the map once the new skill is chosen
			"choice":
				await _place_choice(e)
			"school":
				var hs = gs.hero_by_id(int(e["hero_id"]))
				if hs != null:
					await school_choice(hs)
			"game_over":
				await _game_over(e["winner"])
				return
		refresh_hud()


## A map place's choice (a scholam's level, a camp's troops, a trader's deals, decision
## 0034): one button per option and Leave. What the pick does is shown in turn; a trade
## post asks again while there is more to trade.
func _place_choice(e: Dictionary) -> void:
	if e.has("band_id"):
		var hb = gs.hero_by_id(int(e["hero_id"]))
		if hb != null:
			await _band_offer(hb, e)
		return
	var h = gs.hero_by_id(int(e["hero_id"]))
	var o = gs.object_by_id(int(e["object_id"]))
	if h == null or o == null or h["owner"] != gs.current_index() or AIPlayer.is_ai(gs, int(h["owner"])):
		return
	var labels: Array = []
	for opt in e["options"]:
		labels.append(String(opt["label"]))
	labels.append("Leave")
	var pick := await dialog(String(e["title"]), UIKit.res_rich(String(e["text"]), _side_faction()), labels, 640)
	if pick < e["options"].size():
		Audio.sfx("pickup")
		await show_events(gs.place_action(h, o, String(e["options"][pick]["id"])))


## A Librarian's or Sorcerer's psychic school (decision 0057): the five schools side by
## side, then once more "for good?", since the choice is never undone. "Later" leaves it
## to the spellbook.
func school_choice(h: Dictionary) -> void:
	if gs == null or not gs.school_waiting(h) or h["owner"] != gs.current_index() or AIPlayer.is_ai(gs, int(h["owner"])):
		return
	while true:
		modal_count += 1
		var center := _modal_layer(Color(0.02, 0.02, 0.03, 0.9), null)
		var picker := SchoolPicker.new()
		picker.setup(h, center.get_parent())
		center.add_child(picker)
		Audio.sfx("ui_open")
		var sid: String = await picker.picked
		center.get_parent().queue_free()
		modal_count = maxi(0, modal_count - 1)
		if sid == "":
			return
		var school: Dictionary = GameData.disciplines[sid]
		var text := "%s will take the school of [color=%s]%s[/color] and never another.\n\n[i]%s[/i]" % [
			h["name"], String(school.get("color", "#e0c080")), school["name"], school.get("text", "")]
		var sure := await dialog("The school of %s" % school["name"], text, ["Take it, for good", "Back"], 560, false, 0, null,
			WindowArt.screen(["school_" + sid]), "pan", null, 1)
		if sure == 0:
			var r: Dictionary = gs.choose_school(h, sid)
			if String(r["error"]) != "":
				await dialog("The school", String(r["error"]), ["Continue"])
				return
			await show_events(r["events"])
			return


## The first relic, power, site or fallen hero of a player brings its hint.
func _hint_for(e: Dictionary) -> void:
	if e.has("artifact"):
		Hints.show(self, "relic")
	elif e.has("powers"):
		Hints.show(self, "powers")
	elif e.has("income"):
		Hints.show(self, "site")
	elif String(e.get("title", "")) == "Hero slain":
		Hints.show(self, "hero_fallen")


## The faction of the side whose turn it is ("" with no game), for its resource icons.
func _side_faction() -> String:
	return String(gs.current_player()["faction"]) if gs != null else ""


## The painting behind a message and how it is dressed: [Texture2D or null, look]. A hero
## turned into a Chaos Spawn is shown as the Spawn, in warp light.
func _message_look(e: Dictionary) -> Array:
	if String(e.get("title", "")) == "Spawndom!":
		var spawn := WindowArt.screen(["spawn"])
		return [spawn if spawn != null else Art.hero("chaos_spawn"), "warp"]
	return [null, ""]


## The picture row for a message about found resources, a captured site's income, a
## relic or newly learned powers (else null).
func _message_art(e: Dictionary) -> Control:
	if e.has("loot"):
		return UIKit.loot_row(e["loot"], _side_faction())
	if e.has("income"):
		return UIKit.loot_row(e["income"], _side_faction(), 56.0, " a day")
	var row := UIKit.hbox(8)
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	if e.has("artifact") and GameData.artifacts.has(e["artifact"]):
		row.add_child(UIKit.relic_tile(e["artifact"], 84))
	for id in e.get("powers", []):
		if GameData.powers.has(id):
			row.add_child(UIKit.power_tile(id, 64))
	if String(e.get("title", "")) == "Gift of the Dark Gods":
		var boons: Dictionary = GameData.chaos_boons.get("boons", {})
		for bid in boons:
			if String(e.get("text", "")).contains(String(boons[bid]["name"])):
				row.add_child(UIKit.boon_tile(String(bid), 84.0))
				break
	if row.get_child_count() == 0:
		row.free()
		return null
	return row


func _battle_report(e: Dictionary) -> void:
	var battle: Dictionary = e["battle"]
	var result: Dictionary = e["result"]
	var cols := UIKit.hbox(28)
	cols.alignment = BoxContainer.ALIGNMENT_CENTER
	var xp_line := ""
	for side in ["attacker", "defender"]:
		var b: Dictionary = battle[side]
		var r: Dictionary = result[side]
		var won: bool = result["winner"] == side
		cols.add_child(_report_side(b, r, won, String(result.get("retreat", "")) == side))
		if won and r["kills_xp"] > 0 and b["hero"] != null and r["hero_alive"]:
			xp_line = "[color=#d4a64a]%s gains %d experience.[/color]  " % [b["hero"]["name"], r["kills_xp"]]
	var text := "[center]%sBattle lasted %d round%s.[/center]" % [xp_line, result["rounds"], "" if int(result["rounds"]) == 1 else "s"]
	var fled := String(result.get("retreat", ""))
	if fled != "" and battle[fled]["hero"] != null:
		var when := "before a blow was struck" if int(result["rounds"]) == 0 else "after %d round%s" % [result["rounds"], "" if int(result["rounds"]) == 1 else "s"]
		text = "[center]%s%s retreated %s.[/center]" % [xp_line, battle[fled]["hero"]["name"], when]
	for n in e.get("epithets", []):
		# A deed done in this battle earns its hero a name (decision 0035).
		text += "\n[center][color=#e8c872]%s[/color][/center]" % Epithets.line(String(n["name"]), String(n["epithet"]))
	var choice := await dialog(e["title"], text, ["Continue", "Show battle log"], 760, false, 0, cols, _battle_art(battle), "", null, 0)
	if choice == 1:
		await dialog("Battle log", "\n".join(result["log"]), ["Close"], 720, false, 460)


## One side of a battle report: who, victorious or defeated, and cards for the hero
## and every stack with its count after the battle and its losses.
func _report_side(b: Dictionary, r: Dictionary, won: bool, fled := false) -> Control:
	var v := UIKit.vbox(6)
	var who := String(b.get("name", "Neutral guards"))   # a band, a family's guards, a garrison
	if b["player"] >= 0:
		who = gs.player(b["player"])["name"]
	var head := UIKit.hbox(8)
	if b["player"] >= 0:
		var em := Art.emblem(gs.player(b["player"])["faction"])
		if em != null:
			head.add_child(Art.rect(em, Vector2(30, 30)))
	head.add_child(UIKit.label(who, 18))
	head.add_child(UIKit.label("Victorious" if won else ("Retreated" if fled else "Defeated"), 16, UIKit.GOOD if won else UIKit.BAD))
	v.add_child(head)
	var row := HFlowContainer.new()
	row.custom_minimum_size = Vector2(340, 0)
	row.add_theme_constant_override("h_separation", 6)
	row.add_theme_constant_override("v_separation", 6)
	if b["hero"] != null:
		var hv := UIKit.vbox(2)
		var hc := UIKit.portrait_card(Art.hero_of(b["hero"]), "L%d" % b["hero"]["level"], b["hero"]["name"], Vector2(76, 95), true)
		if not r["hero_alive"]:
			hc.modulate = Color(0.55, 0.4, 0.4)
		hv.add_child(hc)
		hv.add_child(UIKit.label(("Escaped" if fled else "Stands") if r["hero_alive"] else "Fallen", 13, UIKit.GOOD if r["hero_alive"] else UIKit.BAD))
		row.add_child(hv)
	for i in b["stacks"].size():
		var uid: String = b["stacks"][i]["unit"]
		var before: int = b["stacks"][i]["count"]
		var after: int = r["stacks"][i]["count"]
		var sv := UIKit.vbox(2)
		var c := UIKit.portrait_card(Art.unit(uid), str(after), "%s: %d of %d left" % [GameData.unit(uid)["name"], after, before], Vector2(76, 95))
		if after == 0:
			c.modulate = Color(0.45, 0.4, 0.4)
		sv.add_child(c)
		sv.add_child(UIKit.label("-%d" % (before - after) if after < before else "no losses", 13, UIKit.BAD if after < before else UIKit.DIM))
		row.add_child(sv)
	v.add_child(row)
	return v


## The battle backdrop for a report: lair type, then context, then the open field.
func _battle_art(battle: Dictionary) -> Texture2D:
	var art: Texture2D = null
	if battle.has("lair_type"):
		art = Art.tex("screens", "battle_lair_" + String(battle["lair_type"]))
	if art == null:
		art = Art.tex("screens", "battle_" + String(battle.get("context", "field")))
	if art == null:
		art = Art.tex("screens", "battle_field")
	return art


func _resolve_level_ups(h: Dictionary) -> void:
	while h["alive"] and h["pending_levels"] > 0 and not h["offer"].is_empty():
		var offers: Array = []
		for sid in h["offer"]:
			var sk: Dictionary = GameData.skills[sid]
			var next_rank: int = h["skills"].get(sid, 0) + 1
			var rank_name: String = GameData.skill_ranks[next_rank - 1]
			var text := "[color=#d4a64a][font_size=19]%s[/font_size] · %s[/color]  [i](%s)[/i]\n%s" % [sk["name"], rank_name, sk["family"], sk["text"]]
			if Flavour.skill(String(sid)) != "":
				text += "\n[i][color=%s]%s[/color][/i]" % [UIKit.hex_color(Flavour.COLOUR), Flavour.skill(String(sid))]
			var trial := h.duplicate(true)
			trial["skills"][sid] = next_rank
			var tt := HeroStats.title(trial)
			if not tt.is_empty() and tt["id"] != HeroStats.title(h).get("id", ""):
				text += "\n[color=#8fc26a]Earns the title %s: %s.[/color]" % [tt["name"], tt["bonus"]]
			var disc := Powers.discipline(h)
			if not disc.is_empty() and disc["skill"] == sid:
				text += "\n[color=#8fc26a]Opens level %d powers of %s and holds %d %s (now %d).[/color]" % [next_rank, disc["name"], Powers.max_points(trial), disc["points"], Powers.max_points(h)]
			offers.append({"id": String(sid), "rank": next_rank, "text": text})
		Audio.sting("level_up")
		var pick := await _level_up_ceremony(h, offers)
		var old_title: String = HeroStats.title(h).get("id", "")
		gs.choose_skill(h, pick)
		Audio.sfx("skill_chosen")
		refresh_hud()
		var t := HeroStats.title(h)
		if not t.is_empty() and t["id"] != old_title:
			await dialog("A new title", "[b]%s[/b] is now hailed as [color=#d4a64a]%s[/color].\n\n%s." % [h["name"], t["name"], t["bonus"]], ["Continue"], 520, false, 0, null, Art.hero_of(h), "victory")


## The level-up ceremony (decision 0028): the hero's painting steps forward under a shaft of
## light, embers rising, with the hero's skills as badges beneath it and the skills on offer
## beside it. The chosen skill's badge flies to its place among the others. Returns the
## index of the skill chosen in `offers` ([{"id", "rank", "text"}]).
func _level_up_ceremony(h: Dictionary, offers: Array) -> int:
	modal_count += 1
	var center := _modal_layer(Color(0.025, 0.02, 0.018, 0.93), null)
	var root: Control = center.get_parent()
	# The hint goes with the ceremony (F30).
	Hints.show(self, "level_up", root)
	var fid := String(GameData.hero_classes[h["class_id"]].get("faction", ""))
	# The painted level-up scene, else the faction's painting, faint.
	var painted := WindowArt.screen(["level_up"])
	var back: Texture2D = painted if painted != null else Art.tex("screens", "faction_" + fid)
	var under: Array = []
	if back != null:
		var bp := WindowArt.painting(root, back, "dim", 30.0, 1.06)
		bp.modulate.a = 0.6 if painted != null else 0.28
		under.append(bp)
	under.append(WindowArt.vignette(root, 0.85))
	under.append(WindowArt.light_shaft(root, Color(1.0, 0.86, 0.55, 0.3), 0.27))
	under.append(WindowArt.motes(root, 90, false))
	for n: Node in under:
		root.move_child(n, center.get_index())

	var stage := UIKit.hbox(40)
	stage.alignment = BoxContainer.ALIGNMENT_CENTER
	center.add_child(stage)
	# The hero, large, in the gilt frame, with the skills already learned beneath.
	var hero_col := UIKit.vbox(12)
	stage.add_child(hero_col)
	var portrait := UIKit.portrait_card(Art.hero_of(h), "", h["name"], Vector2(392, 490), true)
	hero_col.add_child(portrait)
	var name_l := UIKit.title("%s  ·  Level %d" % [h["name"], h["level"]], 26)
	name_l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	UIKit.outline(name_l, 6)
	hero_col.add_child(name_l)
	var learned := UIKit.hbox(8)
	learned.alignment = BoxContainer.ALIGNMENT_CENTER
	learned.custom_minimum_size = Vector2(392, 56)
	hero_col.add_child(learned)
	var places := {}
	for sid in h["skills"]:
		var tile := UIKit.skill_tile(String(sid), int(h["skills"][sid]), 52.0)
		learned.add_child(tile)
		places[String(sid)] = tile
	var fresh := UIKit.slot(52)
	fresh.tooltip_text = "The skill chosen now"
	learned.add_child(fresh)

	# The choice: one card for each skill on offer, its badge beside its words.
	var panel := UIKit.window("Level up!")
	panel.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	stage.add_child(panel)
	var v := UIKit.vbox(10)
	v.custom_minimum_size = Vector2(620, 0)
	panel.add_child(v)
	v.add_child(UIKit.rich("[center]%s has reached level %d. Choose a skill.[/center]" % [h["name"], h["level"]]))
	var picker := Picker.new()
	var badges: Array = []
	var cards: Array = []
	for i in offers.size():
		var o: Dictionary = offers[i]
		var card := UIKit.card([12, 10, 12, 10])
		var row := UIKit.hbox(14)
		card.add_child(row)
		var tile := UIKit.skill_tile(String(o["id"]), int(o["rank"]), 72.0)
		tile.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		row.add_child(tile)
		badges.append(tile)
		var words := UIKit.rich(String(o["text"]))
		words.custom_minimum_size.x = 470
		words.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(words)
		for c in card.find_children("*", "Control", true, false):
			c.mouse_filter = Control.MOUSE_FILTER_IGNORE
		# A flat button over the whole card: the card is the choice.
		var b := Button.new()
		b.flat = true
		b.focus_mode = Control.FOCUS_NONE
		for st in ["normal", "hover", "pressed", "disabled", "focus"]:
			b.add_theme_stylebox_override(st, StyleBoxEmpty.new())
		b.pressed.connect(func(): picker.picked.emit(i))
		b.mouse_entered.connect(func(): card.modulate = Color(1.18, 1.12, 1.02))
		b.mouse_exited.connect(func(): card.modulate = Color.WHITE)
		UIKit.hover_glow(b)
		card.add_child(b)
		v.add_child(card)
		cards.append(card)
	# The hero steps forward out of the dark.
	var show_off := DisplayServer.get_name() != "headless"
	if show_off:
		hero_col.modulate.a = 0.0
		panel.modulate.a = 0.0
		var tw := hero_col.create_tween()
		hero_col.resized.connect(func(): hero_col.pivot_offset = hero_col.size / 2.0)
		hero_col.scale = Vector2(0.9, 0.9)
		tw.tween_property(hero_col, "modulate:a", 1.0, 0.7).set_trans(Tween.TRANS_SINE)
		tw.parallel().tween_property(hero_col, "scale", Vector2.ONE, 1.1).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		tw.tween_property(panel, "modulate:a", 1.0, 0.35)
	var choice: int = await picker.picked
	if places.has(String(offers[choice]["id"])) and is_instance_valid(fresh):
		fresh.queue_free()   # a skill already known rises a rank in its own place
	if show_off and is_instance_valid(root):
		await _fly_badge(root, badges[choice], places.get(String(offers[choice]["id"]), fresh), String(offers[choice]["id"]), int(offers[choice]["rank"]), cards, choice)
	if is_instance_valid(root):
		root.queue_free()
	modal_count -= 1
	return choice


## The chosen badge flies from its card to its place under the hero and lands with a flash.
func _fly_badge(root: Control, from: Control, to: Control, sid: String, rank: int, cards: Array, choice: int) -> void:
	for i in cards.size():
		if i != choice and is_instance_valid(cards[i]):
			cards[i].create_tween().tween_property(cards[i], "modulate:a", 0.25, 0.25)
	var tex := UIKit.badge("skill", sid)
	if tex != null and is_instance_valid(from) and is_instance_valid(to):
		var flier := TextureRect.new()
		flier.texture = tex
		flier.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		flier.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		flier.mouse_filter = Control.MOUSE_FILTER_IGNORE
		flier.size = from.size * 0.86
		flier.pivot_offset = flier.size / 2.0
		root.add_child(flier)
		var start := from.global_position + from.size * 0.07
		flier.global_position = start
		var end := to.global_position + (to.size - flier.size) / 2.0
		var mid := (start + end) / 2.0 + Vector2(0, -140)
		var shrink := to.size.x * 0.86 / maxf(1.0, flier.size.x)
		var tw := flier.create_tween()
		tw.tween_method(func(t: float):
			if is_instance_valid(flier):
				flier.global_position = start.lerp(mid, t).lerp(mid.lerp(end, t), t)
				flier.scale = Vector2.ONE * (1.0 + 0.4 * sin(t * PI)) * lerpf(1.0, shrink, t), 0.0, 1.0, 0.75).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
		await tw.finished
		if is_instance_valid(flier):
			flier.queue_free()
	if is_instance_valid(to):
		var landed := UIKit.skill_tile(sid, rank, to.custom_minimum_size.x)
		var parent := to.get_parent()
		if parent != null:
			parent.add_child(landed)
			parent.move_child(landed, to.get_index())
			to.queue_free()
			UIKit.flash(landed)
	await get_tree().create_timer(0.75).timeout
	if is_instance_valid(root):
		var out := root.create_tween()
		out.tween_property(root, "modulate:a", 0.0, 0.25)
		await out.finished


func _game_over(winner: int) -> void:
	if Campaign.active(gs):
		await CampaignUI.chapter_over(self, winner)  # leaves this game; may start the next chapter
		return
	var p := gs.player(winner)
	# The war is over: no hint stays over the triumph, the victory or the war record.
	Hints.clear()
	Audio.stop_music()
	Audio.sting("victory")
	# Allies win together (decision 0029); the game is lost only when every winner is a computer.
	var winners: Array = gs.data.get("winners", [winner])
	var people := winners.filter(func(i): return not AIPlayer.is_ai(gs, int(i)))
	var text := "[center][font_size=28]%s[/font_size]\nleading the %s, has conquered %s.\n\nDay %d.[/center]" % [p["name"], GameData.factions[p["faction"]]["name"], gs.data["map_name"], gs.data["day"]]
	if winners.size() > 1:
		var names: Array = winners.map(func(i): return "%s (%s)" % [gs.player(int(i))["name"], GameData.factions[gs.player(int(i))["faction"]]["name"]])
		text = "[center][font_size=28]%s[/font_size]\nhave conquered %s together.\n\nDay %d.[/center]" % [GameState._and_list(names), gs.data["map_name"], gs.data["day"]]
	# The winner's painting: panned slowly in fire light, or drained of colour under ash for a
	# player beaten by the computer.
	var lost := people.is_empty()
	var cover: Control = null
	if not lost:
		# First the triumph: the victor's host marches through its stronghold (decision 0037). It
		# ends on black, which stays under the victory until that has faded in.
		cover = await Triumph.play_triumph(self, gs, winner)
		if gs == null:
			if cover != null:
				cover.queue_free()
			return
		if cover != null:
			get_tree().create_timer(0.8).timeout.connect(cover.queue_free)
	var art := victory_art(String(p["faction"]), lost)
	var pick := await dialog("Defeat" if lost else "Victory", text, ["The war record", "Main menu"], 600, true, 0, null, art, "defeat" if lost else "victory")
	if is_instance_valid(cover):
		cover.queue_free()
	if pick == 0:
		await show_war_record(winner)
	gs = null
	show_setup()


## The war record of the game that just ended (decision 0032): each side's battles, losses,
## lairs, relics and heroes, and its army's worth day by day.
func show_war_record(winner: int) -> void:
	if gs == null:
		return
	modal_count += 1
	var center := _modal_layer(Color(0.03, 0.03, 0.035, 1.0), Art.tex("screens", "faction_" + String(gs.player(winner)["faction"])))
	var w := WarRecordWindow.new()
	center.add_child(w)
	w.setup(gs, winner)
	await w.closed
	center.get_parent().queue_free()
	modal_count -= 1


# --- Town --------------------------------------------------------------------

func _open_first_town() -> void:
	if busy or modal_count > 0 or gs == null:
		return
	var towns := gs.towns_of(gs.current_index())
	if not towns.is_empty():
		_open_town(towns[0]["id"])


func _open_town(id: int) -> void:
	if busy or town_window != null:
		return
	var town = gs.town_by_id(id)
	if town == null or town["owner"] != gs.current_index():
		return
	_stop_aiming()
	var center := _modal_layer(Color(0, 0, 0, 0.6), Art.tex("screens", "faction_" + String(town["faction"])))
	town_window = TownWindow.new()
	center.add_child(town_window)
	town_window.ask = func(title: String, text: String, options: Array, extra: Control) -> int:
		return await dialog(title, text, options, 640, false, 0, extra)
	town_window.setup(gs, town)
	modal_count += 1
	Hints.show(self, "stronghold")
	town_window.changed.connect(refresh_hud)
	town_window.closed.connect(_close_town)


func _close_town() -> void:
	if town_window == null or not is_instance_valid(town_window):
		town_window = null
		return
	town_window.get_parent().get_parent().queue_free()
	town_window = null
	modal_count = maxi(0, modal_count - 1)
	if gs != null and map_view != null:
		var h = gs.hero_by_id(map_view.selected_hero_id)
		if h != null and h["alive"]:
			map_view.reach = gs.reachable(h)
		refresh_hud()
		_resolve_pending_level_ups()


# --- Hero screen -------------------------------------------------------------

func _open_hero(id: int) -> void:
	if busy or modal_count > 0 or gs == null or hero_window != null:
		return
	var h = gs.hero_by_id(id)
	if h == null or not h["alive"] or h["owner"] != gs.current_index():
		return
	_stop_aiming()
	Audio.sfx("ui_open")
	var center := _modal_layer(Color(0, 0, 0, 0.6), WindowArt.screen(["hero", "faction_" + String(gs.current_player()["faction"])]))
	hero_window = HeroWindow.new()
	center.add_child(hero_window)
	hero_window.setup(gs, h)
	modal_count += 1
	Hints.show(self, "hero_screen", hero_window)
	hero_window.changed.connect(refresh_hud)
	hero_window.closed.connect(_close_hero)
	hero_window.cast_requested.connect(func(power_id: String):
		_close_hero()
		_cast_map_power(id, power_id))
	hero_window.spellbook_requested.connect(func(): open_spellbook(id, true))


## The hero's spellbook (decision 0032): from the map (B), or over the hero screen.
func open_spellbook(id: int, over_hero := false) -> void:
	if gs == null or busy or (modal_count > 0 and not over_hero):
		return
	var h = gs.hero_by_id(id)
	if h == null or not h["alive"] or h["owner"] != gs.current_index():
		return
	Audio.sfx("ui_open")
	modal_count += 1
	var center := _modal_layer(Color(0, 0, 0, 0.6), null)
	var book := Spellbook.new()
	book.school_open = gs.school_waiting(h) and not AIPlayer.is_ai(gs, int(h["owner"]))
	center.add_child(book)
	book.setup(h)
	Hints.cover(book)
	Hints.show(self, "spellbook", book)
	await book.closed
	Audio.sfx("ui_close")
	center.get_parent().queue_free()
	modal_count = maxi(0, modal_count - 1)
	if book.wants_school:
		await school_choice(h)
		refresh_hud()


## The codex (decision 0032): every unit, hero, power, relic, monster and place, from the
## game's data. From the main menu, the top bar's book and F1, over whatever is open.
func open_codex() -> void:
	if _codex != null and is_instance_valid(_codex):
		return
	Audio.sfx("ui_open")
	var layer := CanvasLayer.new()
	layer.layer = 110
	add_child(layer)
	var root := Control.new()
	root.theme = UIKit.theme()
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	layer.add_child(root)
	var dim := ColorRect.new()
	dim.color = Color(0, 0, 0, 0.72)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.add_child(dim)
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.add_child(center)
	_codex = CodexWindow.new()
	center.add_child(_codex)
	_codex.setup(gs)
	Hints.cover(_codex)
	ScreenFade.fade_in(root)
	modal_count += 1
	await _codex.closed
	Audio.sfx("ui_close")
	layer.queue_free()
	_codex = null
	modal_count = maxi(0, modal_count - 1)


func _unhandled_key_input(event: InputEvent) -> void:
	var k := event as InputEventKey
	if k != null and k.pressed and not k.echo and k.keycode == KEY_F1:
		open_codex()
		get_viewport().set_input_as_handled()
	elif k != null and k.pressed and not k.echo and k.keycode == KEY_F5 and gs != null:
		# On every screen of a game, so that a refusal is said, not silent (play-test F02).
		_quick_save()
		get_viewport().set_input_as_handled()


func _close_hero() -> void:
	if hero_window == null or not is_instance_valid(hero_window):
		hero_window = null
		return
	hero_window.get_parent().get_parent().queue_free()
	hero_window = null
	modal_count = maxi(0, modal_count - 1)
	if gs != null and map_view != null:
		var h = gs.hero_by_id(map_view.selected_hero_id)
		if h != null and h["alive"]:
			map_view.reach = gs.reachable(h)
		refresh_hud()


# --- Save / load / menu ------------------------------------------------------

## The save window: a new named save, or over an old one (decision 0032).
func _on_save() -> void:
	if gs == null:
		return
	if save_refusal() != "":
		_deny_save()
		return
	await _slot_window("save")


## The load window: every save, autosaves among them. Also from the main menu.
func _on_load() -> void:
	if busy or modal_count > 0:
		return
	await _slot_window("load")


func _slot_window(mode: String) -> void:
	Audio.sfx("ui_open")
	modal_count += 1
	var center := _modal_layer(Color(0, 0, 0, 0.6), null)
	var w := SaveWindow.new()
	center.add_child(w)
	w.setup(self, mode)
	Hints.cover(w)
	Hints.show(self, "save_slots", w)
	await w.closed
	if is_instance_valid(center):
		center.get_parent().queue_free()
	modal_count = maxi(0, modal_count - 1)


## F5: saves the game in its own slot at once, over the last quick save.
func _quick_save() -> void:
	if gs == null:
		return
	if save_refusal() != "":
		_deny_save()
		return
	var ok := SaveSlots.write(gs, "quick", "Quick save: day %d, %s" % [int(gs.data["day"]), String(gs.current_player()["name"])]) == OK
	Audio.sfx("ui_save" if ok else "ui_deny")
	Audio.toast("Quick saved" if ok else "Could not save")


## Why the game cannot be saved at this moment, "" when it can. F5 and the save button say
## it with the deny sound instead of doing nothing (play-test F02).
func save_refusal() -> String:
	if gs == null:
		return "there is no game"
	if gs.is_game_over():
		return "the war is over"
	if busy and AIPlayer.is_ai(gs, gs.current_index()):
		return "the computer is moving"
	if _battle_on_screen():
		return "finish the battle first"
	if modal_count > 0:
		return "close the window first"
	if busy:
		return "wait for the march to end"
	return ""


func _deny_save() -> void:
	Audio.sfx("ui_deny")
	Audio.toast("Cannot save now:\n" + save_refusal())


func _battle_on_screen() -> bool:
	if overlay == null:
		return false
	for c in overlay.get_children():
		if (c is TacticalScene or c is BattleScene) and not c.is_queued_for_deletion():
			return true
	return false


## Loads the game kept in slot `id` and opens it at the handover of the turn it was saved
## in. A campaign game goes back into its campaign.
func load_slot(id: String) -> void:
	var problem := SaveSlots.problem(id)
	if problem != "":
		await dialog("Cannot load", problem, ["OK"])
		return
	var loaded := SaveSlots.load_slot(id)
	if loaded == null:
		return
	gs = null
	_teardown_game()
	if setup_root != null:
		setup_root.queue_free()
		setup_root = null
	if Campaign.active(loaded):
		CampaignUI.resume(self, loaded)
		return
	gs = loaded
	_enter_game()
	show_handover(false)
	ShowcaseWindow.pin_note(self)   # a saved showcase keeps its note (decision 0056)


func _on_main_menu() -> void:
	if busy or modal_count > 0:
		return
	var warning := "Leave this game? Unsaved progress is lost."
	if Campaign.active(gs):
		warning = "Leave the campaign? It was saved when this turn began; what has been done since is lost."
	var pick := await dialog("Main menu", warning, ["Stay", "Leave"])
	if pick == 1:
		gs = null
		show_setup()


# --- Dialogs -----------------------------------------------------------------

## A full-window modal layer: a dim (and optional art) that blocks the map,
## with a CenterContainer on top for the window. Free it via center.get_parent().
func _modal_layer(dim_color: Color, bg: Texture2D, look := "") -> CenterContainer:
	var root := Control.new()
	root.set_meta("modal", true)
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.theme = UIKit.theme()
	var dim := ColorRect.new()
	dim.color = dim_color
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	dim.mouse_filter = Control.MOUSE_FILTER_STOP
	root.add_child(dim)
	if bg != null:
		_dress_modal(root, bg, look)
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(center)
	overlay.add_child(root)
	# It fades in over the map, and the window put in it settles into place.
	ScreenFade.fade_in(root)
	center.child_entered_tree.connect(_settle_window.bind(center))
	return center


## The picture for a victory: the faction's painted victory, else its army painting. A
## person beaten by the computer gets the painted defeat when there is one.
static func victory_art(faction: String, lost := false) -> Texture2D:
	if lost and WindowArt.screen(["defeat"]) != null:
		return WindowArt.screen(["defeat"])
	return WindowArt.screen(["victory_" + faction, "faction_" + faction])


## The picture behind a modal window (decision 0028). `look`: "" the painting still, as it
## always was; "pan" a slow camera move over it; "victory" warm, with fire light and embers;
## "defeat" drained of colour under falling ash; "warp" violet, for the gifts of Chaos.
func _dress_modal(root: Control, bg: Texture2D, look: String) -> void:
	match look:
		"victory":
			WindowArt.painting(root, bg, "warm", 22.0, 1.1)
			WindowArt.vignette(root, 0.8)
			WindowArt.fire_glow(root, Color(1.0, 0.5, 0.15, 0.5), 0.5)
			WindowArt.light_shaft(root, Color(1.0, 0.85, 0.5, 0.14), 0.5)
			WindowArt.motes(root, 80, false)
		"defeat":
			# A painted defeat scene is shown as painted, only dimmed; any other picture is drained.
			WindowArt.painting(root, bg, "dim" if bg == WindowArt.screen(["defeat"]) else "defeat", 36.0, 1.05)
			WindowArt.vignette(root, 0.95)
			WindowArt.motes(root, 120, true)
		"warp":
			WindowArt.painting(root, bg, "warp", 20.0, 1.1)
			WindowArt.vignette(root, 0.85)
			WindowArt.fire_glow(root, Color(0.6, 0.2, 1.0, 0.45), 0.55)
			WindowArt.motes(root, 60, false)
		_:
			var art: TextureRect
			if look == "pan":
				art = WindowArt.painting(root, bg, "", 26.0, 1.08)
			else:
				art = Art.rect(bg, Vector2.ZERO)
				art.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
				art.mouse_filter = Control.MOUSE_FILTER_IGNORE
				root.add_child(art)
			var shade := ColorRect.new()
			shade.color = Color(0, 0, 0, 0.35)
			shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
			shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
			root.add_child(shade)
			if look == "pan":
				WindowArt.vignette(root, 0.6)
			root.add_child(UIKit.ember_layer(40))


## The window put in a modal layer settles into place (ScreenFade.pop), once.
func _settle_window(n: Node, center: Node) -> void:
	if n is Control and n.get_parent() == center and not n.has_meta("settled"):
		n.set_meta("settled", true)
		ScreenFade.pop(n)


## Shows a modal message and returns the index of the button pressed.
## `look` dresses the picture behind it (see _dress_modal); `side` (a speaker's portrait)
## stands to the left of the text, which keeps `width`.
## A window with `options` as buttons; returns the index picked. Escape picks `cancel`
## (-1: Escape does nothing; a window with one button closes on Escape by itself).
func dialog(title: String, bbcode: String, options: Array, width := 560, opaque := false, scroll_height := 0, extra: Control = null, bg: Texture2D = null, look := "", side: Control = null, cancel := -1) -> int:
	modal_count += 1
	var center := _modal_layer(Color(0.03, 0.03, 0.035, 1.0) if opaque else Color(0, 0, 0, 0.5), bg, look)
	var panel := UIKit.window(title)
	center.add_child(panel)
	var v := UIKit.vbox(10)
	v.custom_minimum_size = Vector2(width, 0)
	panel.add_child(v)
	if extra != null:
		v.add_child(extra)
	if side != null:
		v.custom_minimum_size.x = width + side.get_combined_minimum_size().x + 18
		var beside := UIKit.hbox(18)
		side.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
		beside.add_child(side)
		var words := UIKit.rich(bbcode, scroll_height)
		words.custom_minimum_size.x = width
		words.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		beside.add_child(words)
		v.add_child(beside)
	else:
		v.add_child(UIKit.rich(bbcode, scroll_height))
	var row := UIKit.hbox(10)
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	v.add_child(row)
	var picker := Picker.new()
	for i in options.size():
		var b := UIKit.button(options[i], func(): picker.picked.emit(i))
		row.add_child(b)
		if i == 0:
			UIKit.make_primary(b)
			b.call_deferred("grab_focus")
	if cancel < 0 and options.size() == 1:
		cancel = 0
	if cancel >= 0:
		var keys := DialogKeys.new()
		keys.picker = picker
		keys.cancel = cancel
		keys.layer = center.get_parent()
		center.get_parent().add_child(keys)
	var choice: int = await picker.picked
	center.get_parent().queue_free()
	modal_count -= 1
	return choice
