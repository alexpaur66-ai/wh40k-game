class_name TabStrip
extends HBoxContainer
## A row of forged buttons that act as tabs: the chosen one stays pressed and gold.
## Used by the settings panel, the codex and the spellbook.

signal picked(index: int)

var _group := ButtonGroup.new()
var _buttons: Array = []


## A strip with one tab per name in `names`; `tips` (optional) holds a tooltip for each.
static func make(names: Array, tips: Array = [], sep := 6) -> TabStrip:
	var s := TabStrip.new()
	s.add_theme_constant_override("separation", sep)
	for i in names.size():
		s.add_tab(String(names[i]), String(tips[i]) if i < tips.size() else "")
	return s


func add_tab(text: String, tip := "", icon: Texture2D = null) -> Button:
	var i := _buttons.size()
	var b := UIKit.button(text, func(): _on_press(i), tip)
	b.toggle_mode = true
	b.button_group = _group
	b.focus_mode = Control.FOCUS_NONE
	b.icon = icon
	b.add_theme_color_override("font_pressed_color", UIKit.GOLD_HI)
	b.add_theme_color_override("font_hover_pressed_color", UIKit.GOLD_HI)
	add_child(b)
	_buttons.append(b)
	return b


func select(index: int, emit := true) -> void:
	if index < 0 or index >= _buttons.size():
		return
	(_buttons[index] as Button).set_pressed_no_signal(true)
	if emit:
		picked.emit(index)


func selected() -> int:
	for i in _buttons.size():
		if (_buttons[i] as Button).button_pressed:
			return i
	return -1


func tab(index: int) -> Button:
	return _buttons[index]


func count() -> int:
	return _buttons.size()


func _on_press(i: int) -> void:
	(_buttons[i] as Button).set_pressed_no_signal(true)
	picked.emit(i)
