class_name UIKit
## Small helpers so UI can be built in code with one consistent grimdark look.

const GOLD := Color("#d4a64a")
const PARCHMENT := Color("#e8dcc0")
const DIM := Color("#9a917f")
const BAD := Color("#d65a4a")
const GOOD := Color("#8fc26a")
const PANEL_BG := Color(0.09, 0.08, 0.07, 0.96)
const PANEL_EDGE := Color("#6b5530")

static var _theme: Theme
static var _display: Font
static var _body: Font


## Cinzel (SIL Open Font License, assets/fonts) for titles and banners.
static func display_font() -> Font:
	if _display == null:
		_display = _load_font("res://assets/fonts/Cinzel-Variable.ttf", 700)
	return _display


## EB Garamond (SIL Open Font License, assets/fonts) for body text.
static func body_font() -> Font:
	if _body == null:
		_body = _load_font("res://assets/fonts/EBGaramond-Variable.ttf", 500)
	return _body


static func _load_font(path: String, weight: int) -> Font:
	if not ResourceLoader.exists(path):
		return ThemeDB.fallback_font
	var base: Font = load(path)
	var v := FontVariation.new()
	v.base_font = base
	v.variation_opentype = {TextServerManager.get_primary_interface().name_to_tag("wght"): weight}
	return v


static func theme() -> Theme:
	if _theme != null:
		return _theme
	var t := Theme.new()
	t.default_font = body_font()
	t.default_font_size = 17
	var panel := _box(PANEL_BG, PANEL_EDGE, 2, 6)
	panel.content_margin_left = 12
	panel.content_margin_right = 12
	panel.content_margin_top = 10
	panel.content_margin_bottom = 10
	t.set_stylebox("panel", "PanelContainer", panel)
	t.set_stylebox("normal", "Button", _box(Color("#2a241c"), Color("#7a6338"), 1, 4))
	t.set_stylebox("hover", "Button", _box(Color("#3a3124"), GOLD, 1, 4))
	t.set_stylebox("pressed", "Button", _box(Color("#4a3d28"), GOLD, 2, 4))
	t.set_stylebox("disabled", "Button", _box(Color("#1c1915"), Color("#3a3328"), 1, 4))
	t.set_stylebox("focus", "Button", StyleBoxEmpty.new())
	for s in ["normal", "hover", "pressed", "disabled"]:
		var sb: StyleBoxFlat = t.get_stylebox(s, "Button")
		sb.content_margin_left = 10
		sb.content_margin_right = 10
		sb.content_margin_top = 4
		sb.content_margin_bottom = 4
	t.set_color("font_color", "Button", PARCHMENT)
	t.set_color("font_hover_color", "Button", GOLD)
	t.set_color("font_disabled_color", "Button", Color("#5d564a"))
	t.set_color("font_color", "Label", PARCHMENT)
	t.set_color("default_color", "RichTextLabel", PARCHMENT)
	t.set_stylebox("normal", "LineEdit", _box(Color("#15120e"), Color("#5a4a2c"), 1, 3))
	t.set_color("font_color", "LineEdit", PARCHMENT)
	t.set_stylebox("normal", "OptionButton", _box(Color("#2a241c"), Color("#7a6338"), 1, 4))
	t.set_stylebox("hover", "OptionButton", _box(Color("#3a3124"), GOLD, 1, 4))
	t.set_color("font_color", "OptionButton", PARCHMENT)
	_theme = t
	return t


static func _box(bg: Color, edge: Color, border: int, radius: int) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = edge
	sb.set_border_width_all(border)
	sb.set_corner_radius_all(radius)
	return sb


static func label(text: String, size := 16, color := PARCHMENT) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	return l


static func title(text: String, size := 24) -> Label:
	var l := label(text, size, GOLD)
	l.add_theme_font_override("font", display_font())
	return l


static func button(text: String, on_press: Callable, tooltip := "") -> Button:
	var b := Button.new()
	b.text = text
	b.tooltip_text = tooltip
	b.pressed.connect(func(): Audio.sfx("ui_click", -4.0))
	b.pressed.connect(on_press)
	return b


## A framed picture with a caption in the corner (a count or a level), for army lists.
## Falls back to a dark plate with the first letters of the name when there is no art.
static func portrait_card(tex: Texture2D, caption: String, tooltip: String, size: Vector2, hero := false) -> Control:
	var p := PanelContainer.new()
	var sb := _box(Color(0.06, 0.05, 0.04), GOLD if hero else PANEL_EDGE, 2, 3)
	sb.set_content_margin_all(2)
	p.add_theme_stylebox_override("panel", sb)
	p.custom_minimum_size = size
	p.tooltip_text = tooltip
	p.mouse_filter = Control.MOUSE_FILTER_PASS
	var holder := Control.new()
	holder.custom_minimum_size = size - Vector2(4, 4)
	holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	p.add_child(holder)
	if tex != null:
		var r := Art.rect(tex, size - Vector2(4, 4))
		r.size = size - Vector2(4, 4)
		r.mouse_filter = Control.MOUSE_FILTER_IGNORE
		holder.add_child(r)
	else:
		var l := label(tooltip.substr(0, 2), 22, DIM)
		l.position = Vector2(8, 8)
		holder.add_child(l)
	var c := label(caption, 15 if caption.length() < 8 else 12, Color.WHITE)
	c.add_theme_constant_override("outline_size", 5)
	c.add_theme_color_override("font_outline_color", Color.BLACK)
	c.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	c.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM
	c.position = Vector2(0, 0)
	c.size = size - Vector2(8, 6)
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	holder.add_child(c)
	return p


static func rich(bbcode: String, min_height := 0) -> RichTextLabel:
	var r := RichTextLabel.new()
	r.bbcode_enabled = true
	r.fit_content = min_height == 0
	r.scroll_active = min_height > 0
	r.custom_minimum_size = Vector2(0, min_height)
	r.text = bbcode
	r.mouse_filter = Control.MOUSE_FILTER_PASS
	return r


static func vbox(sep := 6) -> VBoxContainer:
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", sep)
	return v


static func hbox(sep := 8) -> HBoxContainer:
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", sep)
	return h


static func panel() -> PanelContainer:
	return PanelContainer.new()


static func clear(node: Node) -> void:
	for c in node.get_children():
		node.remove_child(c)
		c.queue_free()


static func cost_text(cost: Dictionary, req_name := "Req") -> String:
	var parts: Array = []
	if cost.get("req", 0) > 0:
		parts.append("%d %s" % [cost["req"], req_name])
	if cost.get("prom", 0) > 0:
		parts.append("%d Prom" % cost["prom"])
	if cost.get("relics", 0) > 0:
		parts.append("%d Relic%s" % [cost["relics"], "s" if cost["relics"] > 1 else ""])
	return ", ".join(parts) if not parts.is_empty() else "free"


static func hex_color(c: Color) -> String:
	return "#" + c.to_html(false)


## HoMM-style vague army size so guards are not exact.
static func size_word(count: int) -> String:
	if count < 5:
		return "A few"
	if count < 10:
		return "Several"
	if count < 20:
		return "A pack of"
	if count < 50:
		return "Lots of"
	if count < 100:
		return "A horde of"
	return "A legion of"
