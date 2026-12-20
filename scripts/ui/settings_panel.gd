extends Control
## The settings panel (decision 0032): sound, the screen and the game's pace, hints and
## autosaves, and every key of the game. Opened by Audio.open_settings() (F10, the cog in
## the top bar, Settings on the main menu); Esc, Close or a click outside shuts it.
## Sound is kept by the Audio autoload, everything else by Prefs; both apply at once.

## Every key of the game, by screen: [key, what it does].
const KEYS := [
	["The map", [
		["Left click", "Choose a hero, or plan a march; click the end of the path again to go"],
		["Space", "March along the planned path"],
		["Right click", "What stands on a place: hero, stronghold, guards, site; any click or key puts it away"],
		["Double click your stronghold", "Enter it, even with no moves left; the hero stays"],
		["Right or middle drag", "Move the map"],
		["Mouse at the screen's edge", "Move the map"],
		["W A S D or arrows", "Move the map"],
		["Mouse wheel", "Zoom in and out"],
		["Tab", "Next hero"],
		["H", "Hero screen of the chosen hero"],
		["B", "Spellbook of the chosen hero"],
		["T", "Your first stronghold"],
		["E", "End the turn"],
		["Esc", "Stop aiming a power, clear the path"],
		["F5", "Quick save into a slot of its own"],
	]],
	["The battlefield", [
		["Left click", "Carry out the order shown under the mouse: move, shoot, charge or cast"],
		["Right click", "Put away a power being aimed"],
		["W", "Wait: act later this round"],
		["D", "Defend: stand and take less harm"],
		["C", "Cast a power (Esc puts it away)"],
		["F", "The Chosen in a fight: strike hand to hand instead of walking out to fire"],
		["P", "The troops of Chaos: make a dark pact with the next blow, or take it back"],
		["G", "The Orks: call the Waaagh!, once a battle. A Chaos Lord: take his Chance for Glory, once a battle"],
		["O", "The Space Marines: swear the Oath of Moment against the enemy you click next, once a round"],
		["E", "The Adepta Sororitas: spend a Miracle die on the next shot or blow, or keep it"],
		["A", "Hand the battle to your officers, or take command again"],
		["B", "Spellbook of your hero"],
		["H", "How hosts stand: ranks, a large vanguard, or few and large"],
		["Space or Enter", "Skip a replay; close the battle once it ends"],
		["Space or Esc", "Skip a great scene: a great power, a monster lord's entrance, a hero's fall"],
	]],
	["The stronghold", [
		["B", "Build"],
		["R", "Recruit"],
		["H", "Heroes"],
		["V", "Relic vault"],
		["Esc", "Leave the stronghold"],
	]],
	["Anywhere", [
		["F1", "The codex: every unit, hero, power, relic, monster and place"],
		["F8", "Keep a feedback note with a screenshot (any screen)"],
		["F10", "This panel"],
		["F11", "Full screen or a window"],
		["M", "Mute all sound"],
		["Esc", "Close a window"],
	]],
]

var _sliders := {}
var _values := {}
var _mute: CheckButton
var _pages: Array = []
var _tabs: TabStrip


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	theme = UIKit.theme()
	var dim := ColorRect.new()
	dim.color = Color(0, 0, 0, 0.55)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	dim.gui_input.connect(_on_dim_input)
	add_child(dim)

	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(center)
	var panel := UIKit.window("Settings")
	panel.custom_minimum_size = Vector2(760, 0)
	center.add_child(panel)
	var box := UIKit.vbox(12)
	panel.add_child(box)
	_tabs = TabStrip.make(["Sound", "Screen and pace", "Game", "Keys"])
	_tabs.alignment = BoxContainer.ALIGNMENT_CENTER
	box.add_child(_tabs)
	box.add_child(UIKit.rule())
	var stack := Control.new()
	stack.custom_minimum_size = Vector2(720, 430)
	box.add_child(stack)
	for page in [_sound_page(), _screen_page(), _game_page(), _keys_page()]:
		page.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		stack.add_child(page)
		_pages.append(page)
	_tabs.picked.connect(_show_page)
	_tabs.select(0)

	var row := UIKit.hbox(10)
	row.alignment = BoxContainer.ALIGNMENT_END
	box.add_child(row)
	var close := UIKit.icon_button("Close  [Esc]", "close", Audio.close_settings)
	row.add_child(close)
	Audio.settings_changed.connect(_sync)
	close.grab_focus.call_deferred()
	ScreenFade.pop(panel)


func _show_page(i: int) -> void:
	for k in _pages.size():
		(_pages[k] as Control).visible = k == i


## Opens the panel on its page of keys.
func show_keys() -> void:
	_tabs.select(3)


# --- Sound -----------------------------------------------------------------------

func _sound_page() -> Control:
	var v := UIKit.vbox(12)
	var grid := GridContainer.new()
	grid.columns = 3
	grid.add_theme_constant_override("h_separation", 14)
	grid.add_theme_constant_override("v_separation", 12)
	v.add_child(grid)
	for c in Audio.CHANNELS:
		var key: String = c[0]
		var name := UIKit.label(c[1], 17)
		name.custom_minimum_size = Vector2(120, 0)
		grid.add_child(name)
		var s := HSlider.new()
		s.min_value = 0.0
		s.max_value = 1.0
		s.step = 0.05
		s.value = Audio.get_volume(key)
		s.custom_minimum_size = Vector2(420, 24)
		s.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		s.value_changed.connect(_on_slider.bind(key))
		grid.add_child(s)
		var val := UIKit.label("", 16, UIKit.DIM)
		val.custom_minimum_size = Vector2(56, 0)
		val.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		grid.add_child(val)
		_sliders[key] = s
		_values[key] = val
		_show_value(key)
	_mute = CheckButton.new()
	_mute.text = "Mute all sound   [M]"
	_mute.button_pressed = Audio.muted
	_mute.toggled.connect(func(on: bool): Audio.set_muted(on))
	v.add_child(UIKit.spacer(4))
	v.add_child(_mute)
	v.add_child(_note("M mutes at any time. F10 opens this panel."))
	return v


func _on_slider(v: float, key: String) -> void:
	Audio.set_volume(key, v)
	_show_value(key)
	if key == "sfx":
		Audio.sfx("bolter", 0.0, 0.0)
	elif key == "ui":
		Audio.sfx("ui_click", 0.0, 0.0)


func _show_value(key: String) -> void:
	_values[key].text = "%d%%" % int(round(Audio.get_volume(key) * 100.0))


func _sync() -> void:
	if _mute != null:
		_mute.set_pressed_no_signal(Audio.muted)


# --- Screen and pace ---------------------------------------------------------------

func _screen_page() -> Control:
	var v := UIKit.vbox(14)
	var full := CheckButton.new()
	full.text = "Full screen   [F11]"
	full.button_pressed = Prefs.fullscreen()
	full.toggled.connect(func(on: bool): Prefs.set_fullscreen(on, get_window()))
	v.add_child(full)
	v.add_child(_note("Off: the game plays in a window that fits your screen."))
	v.add_child(UIKit.spacer(6))

	var battle := OptionButton.new()
	for sp in Prefs.BATTLE_SPEEDS:
		battle.add_item("%d×" % int(sp))
	battle.selected = maxi(0, Prefs.BATTLE_SPEEDS.find(Prefs.battle_speed()))
	battle.item_selected.connect(func(i: int):
		Prefs.set_value("battle_speed", float(Prefs.BATTLE_SPEEDS[i]))
		Prefs.apply(null))
	v.add_child(_row("Battle speed", battle, "How fast battles and their replays play. The Speed button on the battlefield changes it too."))

	var march := OptionButton.new()
	for n in Prefs.MARCH_NAMES:
		march.add_item(n)
	var at := 0
	for i in Prefs.MARCH_SPEEDS.size():
		if absf(float(Prefs.MARCH_SPEEDS[i]) - Prefs.march_speed()) < 0.01:
			at = i
	march.selected = at
	march.item_selected.connect(func(i: int):
		Prefs.set_value("march_speed", float(Prefs.MARCH_SPEEDS[i]))
		Prefs.apply(null))
	v.add_child(_row("Marching on the map", march, "How fast heroes walk on the map, yours and the computer's."))
	v.add_child(UIKit.spacer(6))

	var hosts := OptionButton.new()
	for id in FigureRig.HOST_STYLES:
		hosts.add_item(String(FigureRig.HOST_STYLE_NAMES[id]))
	hosts.selected = maxi(0, FigureRig.HOST_STYLES.find(Prefs.host_style()))
	hosts.item_selected.connect(func(i: int):
		Prefs.set_value("host_style", String(FigureRig.HOST_STYLES[i]))
		Prefs.apply(null))
	v.add_child(_row("Hosts on the battlefield", hosts, "Ranks: every figure of a host the same size. Vanguard: the front figures large, the ranks behind them in shadow. Few and large: at most twelve larger figures. H on the battlefield changes it too; a battle under way shows it from its next opening."))
	v.add_child(UIKit.spacer(6))

	var short := CheckButton.new()
	short.text = "Short great scenes"
	short.button_pressed = Prefs.short_scenes()
	short.toggled.connect(func(on: bool): Prefs.set_value("short_scenes", on))
	v.add_child(short)
	v.add_child(_note("A level 4 power, a monster lord's entrance and a hero's fall play as a scene of a few seconds, and as a battle opens the camera passes along both armies. On: a quicker cut of each. Space or Esc skips any of them."))
	return v


# --- Game ----------------------------------------------------------------------------

func _game_page() -> Control:
	var v := UIKit.vbox(14)
	var hints := CheckButton.new()
	hints.text = "Hints in the first games"
	hints.button_pressed = Prefs.hints_on()
	hints.toggled.connect(func(on: bool): Prefs.set_value("hints", on))
	v.add_child(hints)
	v.add_child(_note("A short note the first time something new happens: a level-up, a lair, a siege, a relic. Each player sees each hint once, by the name they play under."))
	var again := UIKit.button("Show every hint again", func():
		Prefs.reset_hints()
		Audio.sfx("ui_click"))
	again.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	v.add_child(again)
	v.add_child(UIKit.spacer(8))
	var auto := CheckButton.new()
	auto.text = "Autosave when a turn begins"
	auto.button_pressed = Prefs.autosave_on()
	auto.toggled.connect(func(on: bool): Prefs.set_value("autosave", on))
	v.add_child(auto)
	v.add_child(_note("The newest %d autosaves are kept. Load them like any other save. A campaign also keeps its own save of the turn." % SaveSlots.AUTOSAVES))
	return v


# --- Keys ------------------------------------------------------------------------------

func _keys_page() -> Control:
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	var cols := UIKit.hbox(26)
	cols.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(cols)
	var left := UIKit.vbox(4)
	var right := UIKit.vbox(4)
	for c in [left, right]:
		c.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		cols.add_child(c)
	for i in KEYS.size():
		var col: VBoxContainer = left if i == 0 else right
		col.add_child(UIKit.heading(String(KEYS[i][0])))
		var grid := GridContainer.new()
		grid.columns = 2
		grid.add_theme_constant_override("h_separation", 12)
		grid.add_theme_constant_override("v_separation", 3)
		for pair in KEYS[i][1]:
			var k := UIKit.label(String(pair[0]), 15, UIKit.GOLD)
			k.custom_minimum_size = Vector2(118, 0)
			k.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
			grid.add_child(k)
			var d := UIKit.label(String(pair[1]), 15, UIKit.PARCHMENT)
			d.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			d.custom_minimum_size = Vector2(200, 0)
			d.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			grid.add_child(d)
		col.add_child(grid)
		col.add_child(UIKit.spacer(6))
	return scroll


# --- Helpers ---------------------------------------------------------------------------

func _row(caption: String, field: Control, note: String) -> Control:
	var v := UIKit.vbox(4)
	var h := UIKit.hbox(14)
	var l := UIKit.label(caption, 17)
	l.custom_minimum_size = Vector2(220, 0)
	l.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	h.add_child(l)
	field.custom_minimum_size = Vector2(220, 0)
	h.add_child(field)
	v.add_child(h)
	v.add_child(_note(note))
	return v


func _note(text: String) -> Label:
	var l := UIKit.label(text, 15, UIKit.DIM)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.custom_minimum_size = Vector2(680, 0)
	return l


func _on_dim_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed:
		Audio.close_settings()


func _input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		Audio.close_settings()
		get_viewport().set_input_as_handled()
