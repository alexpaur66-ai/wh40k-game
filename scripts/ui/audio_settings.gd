extends Control
## Sound settings panel: a slider per bus and a mute switch. Opened by
## Audio.open_settings() (F10, or a Settings button); Esc or Close shuts it.
## Changes apply at once and are saved by the Audio autoload.

var _sliders := {}
var _values := {}
var _mute: CheckButton


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	var dim := ColorRect.new()
	dim.color = Color(0, 0, 0, 0.55)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	dim.gui_input.connect(_on_dim_input)
	add_child(dim)

	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(center)
	var panel := PanelContainer.new()
	panel.theme = UIKit.theme()
	panel.custom_minimum_size = Vector2(460, 0)
	center.add_child(panel)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 12)
	panel.add_child(box)

	var title := Label.new()
	title.text = "Sound"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_override("font", UIKit.display_font())
	title.add_theme_font_size_override("font_size", 26)
	title.add_theme_color_override("font_color", UIKit.GOLD)
	box.add_child(title)

	var grid := GridContainer.new()
	grid.columns = 3
	grid.add_theme_constant_override("h_separation", 14)
	grid.add_theme_constant_override("v_separation", 10)
	box.add_child(grid)
	for c in Audio.CHANNELS:
		var key: String = c[0]
		var name := Label.new()
		name.text = c[1]
		name.custom_minimum_size = Vector2(100, 0)
		grid.add_child(name)
		var s := HSlider.new()
		s.min_value = 0.0
		s.max_value = 1.0
		s.step = 0.05
		s.value = Audio.get_volume(key)
		s.custom_minimum_size = Vector2(240, 24)
		s.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		_style_slider(s)
		s.value_changed.connect(_on_slider.bind(key))
		grid.add_child(s)
		var v := Label.new()
		v.custom_minimum_size = Vector2(48, 0)
		v.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		grid.add_child(v)
		_sliders[key] = s
		_values[key] = v
		_show_value(key)

	_mute = CheckButton.new()
	_mute.text = "Mute all sound   [M]"
	_mute.button_pressed = Audio.muted
	_mute.toggled.connect(func(on: bool): Audio.set_muted(on))
	box.add_child(_mute)

	var hint := Label.new()
	hint.text = "M mutes at any time. F10 opens this panel."
	hint.add_theme_color_override("font_color", UIKit.DIM)
	hint.add_theme_font_size_override("font_size", 14)
	box.add_child(hint)

	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_END
	box.add_child(row)
	var close := Button.new()
	close.text = "Close  [Esc]"
	close.pressed.connect(Audio.close_settings)
	row.add_child(close)
	Audio.settings_changed.connect(_sync)
	close.grab_focus.call_deferred()


func _style_slider(s: HSlider) -> void:
	var track := StyleBoxFlat.new()
	track.bg_color = Color("#1c1915")
	track.border_color = Color("#6b5530")
	track.set_border_width_all(1)
	track.set_corner_radius_all(3)
	track.content_margin_top = 4
	track.content_margin_bottom = 4
	var fill := StyleBoxFlat.new()
	fill.bg_color = Color("#8a6a2e")
	fill.set_corner_radius_all(3)
	fill.content_margin_top = 4
	fill.content_margin_bottom = 4
	s.add_theme_stylebox_override("slider", track)
	s.add_theme_stylebox_override("grabber_area", fill)
	s.add_theme_stylebox_override("grabber_area_highlight", fill)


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


func _on_dim_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed:
		Audio.close_settings()


func _input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		Audio.close_settings()
		get_viewport().set_input_as_handled()
