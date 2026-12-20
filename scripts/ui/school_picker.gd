class_name SchoolPicker
extends PanelContainer
## The choice of a psychic school (decision 0057): a Librarian or a Sorcerer who has studied
## at a Great Shrine takes one of the five schools of the warp for good. The five stand
## side by side, each with its sign, what it is and its powers by level; the painting of
## the one under the mouse fills the screen behind. `picked` gives the school's id, or ""
## for "Later" (the spellbook then offers the choice again).

signal picked(school_id: String)

const COLUMN := Vector2(236, 0)

var hero: Dictionary
var _backdrop: TextureRect


## `layer`: the modal layer this window is put in; the school paintings are laid on it,
## under the window.
func setup(h: Dictionary, layer: Control = null) -> void:
	hero = h
	theme = UIKit.theme()
	UIKit.dress_window(self, "Choose a psychic school")
	if layer != null:
		_backdrop = TextureRect.new()
		_backdrop.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		_backdrop.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		_backdrop.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
		_backdrop.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_backdrop.modulate = Color(0.55, 0.55, 0.55, 0.0)
		layer.add_child(_backdrop)
		layer.move_child(_backdrop, 1)   # over the dimming, under the window
	var v := UIKit.vbox(12)
	add_child(v)
	var intro := UIKit.rich("[center]%s has studied at a Great Shrine and may now take one of the five schools of the warp, [b]for good[/b]. Its powers come as the hero's own do, by the rank of %s, and are paid from the same %s.[/center]" % [
		hero["name"], _mastery(), Powers.points_name(hero)])
	intro.custom_minimum_size = Vector2(COLUMN.x * 5 + 40, 0)
	v.add_child(intro)
	var row := UIKit.hbox(10)
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	v.add_child(row)
	for sid in Powers.school_ids():
		row.add_child(_column(String(sid)))
	var foot := UIKit.hbox(10)
	foot.alignment = BoxContainer.ALIGNMENT_CENTER
	foot.add_child(UIKit.button("Later  [Esc]", func(): picked.emit(""), "Choose in the hero's spellbook later."))
	v.add_child(foot)
	var first := Powers.default_school(hero)
	if first != "":
		_show_backdrop(first)


func _input(event: InputEvent) -> void:
	if is_visible_in_tree() and event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_ESCAPE:
		get_viewport().set_input_as_handled()
		picked.emit("")


## One school: its sign, name, words and powers, and the button that takes it.
func _column(sid: String) -> Control:
	var school: Dictionary = GameData.disciplines[sid]
	var col := UIKit.card([12, 12, 12, 12])
	col.custom_minimum_size = COLUMN
	var v := UIKit.vbox(6)
	col.add_child(v)
	var icon := UIKit.badge("school", sid, 96)
	if icon != null:
		var pic := UIKit.picture(icon, Vector2(96, 96))
		pic.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		v.add_child(pic)
	var name := UIKit.label(String(school["name"]), 22, Color(String(school.get("color", "#e0c080"))))
	name.add_theme_font_override("font", UIKit.caps_font(1))
	name.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(name)
	var words := UIKit.label(String(school.get("text", "")), 14, UIKit.DIM)
	words.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	words.custom_minimum_size = Vector2(COLUMN.x - 24, 0)
	v.add_child(words)
	var top := Powers.max_level(hero)
	for lv in [1, 2, 3, 4]:
		var ids: Array = []
		for id in GameData.powers:
			if String(GameData.powers[id]["discipline"]) == sid and int(GameData.powers[id]["level"]) == lv:
				ids.append(id)
		if ids.is_empty():
			continue
		var head := UIKit.label("Level %s" % ["I", "II", "III", "IV"][lv - 1], 13, UIKit.GOLD if lv <= top else UIKit.DIM)
		head.add_theme_font_override("font", UIKit.caps_font(1))
		v.add_child(head)
		var tiles := UIKit.hbox(4)
		for id in ids:
			tiles.add_child(UIKit.power_tile(id, 40, lv <= top))
		v.add_child(tiles)
	var spring := Control.new()
	spring.size_flags_vertical = Control.SIZE_EXPAND_FILL
	v.add_child(spring)
	var b := UIKit.button("Take %s" % school["name"], func(): picked.emit(sid))
	b.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	if sid == Powers.default_school(hero):
		UIKit.make_primary(b)
	v.add_child(b)
	col.mouse_entered.connect(_show_backdrop.bind(sid))
	col.mouse_filter = Control.MOUSE_FILTER_PASS
	return col


## The school's painting behind the window (screens/school_<id>), faded in.
func _show_backdrop(sid: String) -> void:
	if _backdrop == null:
		return
	var tex := WindowArt.screen(["school_" + sid])
	if tex == null or tex == _backdrop.texture:
		return
	_backdrop.texture = tex
	_backdrop.modulate.a = 0.0
	if is_inside_tree():
		create_tween().tween_property(_backdrop, "modulate:a", 1.0, 0.35)
	else:
		_backdrop.modulate.a = 1.0


func _mastery() -> String:
	var disc := Powers.discipline(hero)
	return String(GameData.skills[disc["skill"]]["name"]) if not disc.is_empty() else "mastery"
