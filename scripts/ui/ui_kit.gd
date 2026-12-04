class_name UIKit
## Small helpers so UI can be built in code with one consistent grimdark look.

const GOLD := Color("#d4a64a")
const PARCHMENT := Color("#e8dcc0")
const DIM := Color("#9a917f")
const BAD := Color("#d65a4a")
const GOOD := Color("#8fc26a")
const PANEL_BG := Color(0.09, 0.08, 0.07, 0.96)
const PANEL_EDGE := Color("#6b5530")

## Edge colours for relics by rarity.
const RARITY := {"common": Color("#a89f8a"), "rare": Color("#6ea0e0"), "legendary": Color("#e8a23a")}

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
	var panel := _box(PANEL_BG, PANEL_EDGE, 2, 4)
	panel.content_margin_left = 16
	panel.content_margin_right = 16
	panel.content_margin_top = 12
	panel.content_margin_bottom = 12
	panel.shadow_color = Color(0, 0, 0, 0.55)
	panel.shadow_size = 10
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
		sb.content_margin_top = 6
		sb.content_margin_bottom = 6
	t.set_color("font_color", "Button", PARCHMENT)
	t.set_color("font_hover_color", "Button", GOLD)
	t.set_color("font_disabled_color", "Button", Color("#5d564a"))
	t.set_color("font_color", "Label", PARCHMENT)
	t.set_color("default_color", "RichTextLabel", PARCHMENT)
	t.set_stylebox("normal", "LineEdit", _pad_small(_box(Color("#15120e"), Color("#5a4a2c"), 1, 3)))
	t.set_stylebox("focus", "LineEdit", _pad_small(_box(Color("#15120e"), GOLD, 1, 3)))
	t.set_color("font_color", "LineEdit", PARCHMENT)
	t.set_stylebox("normal", "OptionButton", _pad_small(_box(Color("#2a241c"), Color("#7a6338"), 1, 4)))
	t.set_stylebox("hover", "OptionButton", _pad_small(_box(Color("#3a3124"), GOLD, 1, 4)))
	t.set_stylebox("pressed", "OptionButton", _pad_small(_box(Color("#3a3124"), GOLD, 1, 4)))
	t.set_stylebox("focus", "OptionButton", _pad_small(_box(Color(0, 0, 0, 0), Color(GOLD, 0.6), 1, 4)))
	t.set_color("font_color", "OptionButton", PARCHMENT)
	t.set_constant("minimum_character_width", "LineEdit", 4)
	var grab := _box(GOLD, GOLD.darkened(0.3), 1, 6)
	t.set_icon("grabber", "HSlider", _dot_icon(GOLD))
	t.set_icon("grabber_highlight", "HSlider", _dot_icon(GOLD.lightened(0.3)))
	t.set_stylebox("slider", "HSlider", _box(Color("#2a241c"), Color("#7a6338"), 1, 3))
	t.set_stylebox("grabber_area", "HSlider", grab)
	t.set_stylebox("panel", "TooltipPanel", _box(Color(0.07, 0.06, 0.05, 0.97), GOLD.darkened(0.2), 1, 3))
	t.set_color("font_color", "TooltipLabel", PARCHMENT)
	t.set_color("font_color", "CheckBox", PARCHMENT)
	_theme = t
	return t


static func _dot_icon(c: Color) -> Texture2D:
	var img := Image.create(16, 16, false, Image.FORMAT_RGBA8)
	for y in 16:
		for x in 16:
			var d := Vector2(x - 7.5, y - 7.5).length()
			img.set_pixel(x, y, Color(c, clampf(7.5 - d, 0.0, 1.0)))
	return ImageTexture.create_from_image(img)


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


## Primary action: bright gold edge, bigger text. One per screen.
static func make_primary(b: Button) -> Button:
	b.add_theme_stylebox_override("normal", _pad(_box(Color("#3a2a14"), GOLD, 2, 4)))
	b.add_theme_stylebox_override("hover", _pad(_box(Color("#4d3818"), GOLD.lightened(0.3), 2, 4)))
	b.add_theme_stylebox_override("pressed", _pad(_box(Color("#2a1f10"), GOLD, 3, 4)))
	b.add_theme_color_override("font_color", GOLD.lightened(0.15))
	b.add_theme_font_override("font", display_font())
	b.add_theme_font_size_override("font_size", 20)
	b.custom_minimum_size.y = 44
	return b


static func _pad_small(sb: StyleBoxFlat) -> StyleBoxFlat:
	sb.content_margin_left = 10
	sb.content_margin_right = 8
	sb.content_margin_top = 4
	sb.content_margin_bottom = 4
	return sb


static func _pad(sb: StyleBoxFlat) -> StyleBoxFlat:
	sb.content_margin_left = 18
	sb.content_margin_right = 18
	sb.content_margin_top = 6
	sb.content_margin_bottom = 6
	return sb


## A large title-menu button.
static func menu_button(b: Button) -> Button:
	b.add_theme_font_override("font", display_font())
	b.add_theme_font_size_override("font_size", 20)
	b.custom_minimum_size = Vector2(320, 46)
	b.alignment = HORIZONTAL_ALIGNMENT_LEFT
	var sb := _pad(_box(Color(0.06, 0.05, 0.04, 0.82), Color("#7a6338"), 1, 3))
	b.add_theme_stylebox_override("normal", sb)
	var hv := _pad(_box(Color(0.16, 0.11, 0.06, 0.92), GOLD, 1, 3))
	b.add_theme_stylebox_override("hover", hv)
	return b


## Full-screen picture behind `parent` (cropped to fill), with a dark fallback.
## A full-screen painting behind a screen. `drift` lets it draw slowly closer and back,
## so a screen the player rests on is never quite still; `shade_left` darkens the left
## side (0..1) where a title and menu stand.
static func backdrop(parent: Control, tex: Texture2D, dim := 0.0, drift := false, shade_left := 0.0) -> void:
	var bg := ColorRect.new()
	bg.color = Color(0.05, 0.045, 0.04)
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(bg)
	if tex != null:
		var r := Art.rect(tex, Vector2.ZERO)
		r.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		r.mouse_filter = Control.MOUSE_FILTER_IGNORE
		r.modulate = Color(1 - dim, 1 - dim, 1 - dim)
		parent.add_child(r)
		if drift:
			r.resized.connect(func(): r.pivot_offset = r.size / 2.0)
			var tw := r.create_tween().set_loops()
			tw.tween_property(r, "scale", Vector2(1.07, 1.07), 28.0).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
			tw.parallel().tween_property(r, "position", Vector2(-18, -8), 28.0).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
			tw.tween_property(r, "scale", Vector2.ONE, 28.0).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
			tw.parallel().tween_property(r, "position", Vector2.ZERO, 28.0).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	if shade_left > 0.0:
		var g := Gradient.new()
		g.offsets = PackedFloat32Array([0.0, 0.32, 0.62])
		g.colors = PackedColorArray([Color(0, 0, 0, shade_left), Color(0, 0, 0, shade_left * 0.6), Color(0, 0, 0, 0)])
		var gt := GradientTexture2D.new()
		gt.gradient = g
		gt.width = 256
		gt.height = 4
		var shade := TextureRect.new()
		shade.texture = gt
		shade.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		shade.stretch_mode = TextureRect.STRETCH_SCALE
		shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
		parent.add_child(shade)


static func ember_layer(count := 50) -> Control:
	var e := EmberLayer.new()
	e.count = count
	e.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	e.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return e


static func spacer(h: float) -> Control:
	var c := Control.new()
	c.custom_minimum_size = Vector2(0, h)
	return c


## A thin gold rule under titles and between sections.
static func rule() -> Control:
	var r := ColorRect.new()
	r.color = Color(GOLD, 0.45)
	r.custom_minimum_size = Vector2(0, 1)
	return r


## Small icon from the art library followed by text, for stats and resources.
static func icon_label(icon_id: String, text: String, size := 17, color := PARCHMENT, tooltip := "") -> Control:
	var h := hbox(4)
	var t := Art.icon(icon_id)
	if t != null:
		var r := TextureRect.new()
		r.texture = t
		r.custom_minimum_size = Vector2(size + 5, size + 5)
		r.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		r.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		h.add_child(r)
	var l := label(text, size, color)
	h.add_child(l)
	h.tooltip_text = tooltip
	h.mouse_filter = Control.MOUSE_FILTER_PASS
	return h


## A thin progress bar with a caption, for XP and health.
static func bar(frac: float, col: Color, caption := "") -> Control:
	var holder := Control.new()
	holder.custom_minimum_size = Vector2(0, 18)
	var bg := ColorRect.new()
	bg.color = Color(0, 0, 0, 0.6)
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	holder.add_child(bg)
	var fill := ColorRect.new()
	fill.color = col.darkened(0.25)
	fill.anchor_bottom = 1.0
	fill.anchor_right = clampf(frac, 0.0, 1.0)
	holder.add_child(fill)
	if caption != "":
		var l := label(caption, 13, PARCHMENT)
		l.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		l.add_theme_constant_override("outline_size", 4)
		l.add_theme_color_override("font_outline_color", Color.BLACK)
		holder.add_child(l)
	return holder


## A small rounded tag, for skills.
static func chip(text: String, tooltip := "") -> Control:
	var p := PanelContainer.new()
	var sb := _box(Color(0.14, 0.11, 0.07), Color("#7a6338"), 1, 8)
	sb.content_margin_left = 8
	sb.content_margin_right = 8
	sb.content_margin_top = 2
	sb.content_margin_bottom = 2
	p.add_theme_stylebox_override("panel", sb)
	p.add_child(label(text, 15, PARCHMENT))
	p.tooltip_text = tooltip
	p.mouse_filter = Control.MOUSE_FILTER_PASS
	return p


## A framed relic picture with its rarity on the edge and the full description as a
## tooltip. An empty id draws an empty slot with `empty_hint` as its tooltip.
static func relic_tile(artifact_id: String, size := 56, empty_hint := "") -> Control:
	var p := PanelContainer.new()
	var a: Dictionary = GameData.artifact(artifact_id) if artifact_id != "" else {}
	var edge: Color = RARITY.get(String(a.get("rarity", "")), Color("#4a4032"))
	var sb := _box(Color(0.06, 0.05, 0.04), edge if not a.is_empty() else Color("#3a3328"), 2, 4)
	sb.set_content_margin_all(3)
	p.add_theme_stylebox_override("panel", sb)
	p.custom_minimum_size = Vector2(size, size)
	p.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	p.mouse_filter = Control.MOUSE_FILTER_PASS
	p.tooltip_text = relic_tooltip(artifact_id) if not a.is_empty() else empty_hint
	var tex: Texture2D = Art.icon("relic_" + String(a.get("icon", ""))) if not a.is_empty() else null
	if tex != null:
		var r := Art.rect(tex, Vector2(size - 10, size - 10))
		r.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		r.mouse_filter = Control.MOUSE_FILTER_IGNORE
		p.add_child(r)
	elif not a.is_empty():
		var l := label(String(a["name"]).substr(0, 2), 18, DIM)
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		p.add_child(l)
	return p


## Name, slot, rarity, what it does and who can use it.
static func relic_tooltip(artifact_id: String) -> String:
	var a: Dictionary = GameData.artifact(artifact_id)
	if a.is_empty():
		return ""
	var rules: Dictionary = GameData.artifact_rules
	var slot: String = "Wargear" if a["slot"] == "wargear" else String(rules["slot_names"].get(a["slot"], a["slot"]))
	var lines: Array = [String(a["name"]), "%s · %s" % [slot, rules["rarity_names"].get(a["rarity"], a["rarity"])], String(a["text"])]
	var who: Array = a["who"]
	if not who.has("any"):
		lines.append("Only for: " + ", ".join(who.map(func(f): return String(GameData.factions[f]["name"]))))
	if a.get("psyker", false):
		lines.append("Only for psykers.")
	return "\n".join(lines)


## A small framed picture for a hero power, tinted with its discipline's colour.
static func power_tile(power_id: String, size := 40, known := true) -> Control:
	var pw: Dictionary = GameData.power(power_id)
	var disc: Dictionary = GameData.disciplines.get(String(pw.get("discipline", "")), {})
	var col := Color(String(disc.get("color", "#d4a64a")))
	var p := PanelContainer.new()
	var sb := _box(Color(0.06, 0.05, 0.04), col.darkened(0.15) if known else Color("#3a3328"), 2, 4)
	sb.set_content_margin_all(3)
	p.add_theme_stylebox_override("panel", sb)
	p.custom_minimum_size = Vector2(size, size)
	p.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	p.mouse_filter = Control.MOUSE_FILTER_PASS
	p.tooltip_text = power_tooltip(power_id)
	var tex := Art.icon("power_" + String(pw.get("effect", {}).get("type", "")))
	if tex != null:
		var r := Art.rect(tex, Vector2(size - 10, size - 10))
		r.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		r.mouse_filter = Control.MOUSE_FILTER_IGNORE
		r.modulate = col.lightened(0.35) if known else Color(0.45, 0.43, 0.4)
		p.add_child(r)
	return p


## Name, level, cost and what the power does.
static func power_tooltip(power_id: String) -> String:
	var pw: Dictionary = GameData.power(power_id)
	var disc: Dictionary = GameData.disciplines.get(String(pw.get("discipline", "")), {})
	return "%s\nLevel %d · %d %s · %s\n%s" % [pw["name"], int(pw["level"]), Powers.cost(power_id), disc.get("points", "points"),
		"on the map" if pw["use"] == "map" else "in battle", pw["text"]]


## Drifting embers over menus and screens.
class EmberLayer:
	extends Control
	var count := 50
	var _p: Array = []

	func _ready() -> void:
		for i in count:
			_p.append(_spawn(true))

	func _spawn(anywhere: bool) -> Dictionary:
		var s := size if size.x > 0 else Vector2(1600, 900)
		return {"p": Vector2(randf() * s.x, (randf() if anywhere else 1.02) * s.y), "v": Vector2(randf_range(10, 40), -randf_range(20, 70)), "r": randf_range(1.0, 2.6), "life": randf_range(0.4, 1.0), "ph": randf() * TAU}

	func _process(delta: float) -> void:
		for i in _p.size():
			var e: Dictionary = _p[i]
			e["p"] += e["v"] * delta
			e["ph"] += delta * 3.0
			if e["p"].y < -10 or e["p"].x > size.x + 10:
				_p[i] = _spawn(false)
		queue_redraw()

	func _draw() -> void:
		for e in _p:
			var a: float = e["life"] * (0.55 + 0.45 * sin(e["ph"]))
			draw_circle(e["p"], e["r"] * 3.0, Color(1.0, 0.45, 0.1, a * 0.15))
			draw_circle(e["p"], e["r"], Color(1.0, 0.75, 0.35, a))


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
