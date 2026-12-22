class_name UIKit
## Small helpers so UI can be built in code with one consistent grimdark look: frames,
## buttons, bars and ornaments forged as worn black iron, bone and tarnished brass by the
## UI forge (assets/ui, tools/ui/make_ui.py), New Rocker for the great titles, Texturina for
## names and headings and EB Garamond for text. docs/ui-design.md says which piece goes
## where (decisions 0017 and 0083).

## Old brass, for names and headings; its light, for the words on plaques and lit buttons.
const GOLD := Color("#c9ae78")
const GOLD_HI := Color("#eee0b6")
## Bone, for what is read.
const PARCHMENT := Color("#dcd4c2")
const DIM := Color("#8f8a7e")
const DISABLED := Color("#55524b")
const BAD := Color("#cf4f40")
const GOOD := Color("#8cb86a")
## What a gauge fills with where the side has no colour of its own: amber, as a live coal.
const AMBER := Color("#c8862c")
## The march gauge: worn steel.
const MARCH := Color("#8d9daa")
## The darkest ground, behind pictures.
const INK := Color("#050403")
## Ink on parchment (the handover card).
const PARCHMENT_INK := Color("#2a1a0c")
const PANEL_BG := Color(0.05, 0.05, 0.055, 0.96)
const PANEL_EDGE := Color("#5a5142")

## Edge colours for relics by rarity.
const RARITY := {"common": Color("#a89f8a"), "rare": Color("#6ea0e0"), "legendary": Color("#e8a23a")}

const _SLICES := preload("res://scripts/ui/ui_slices.gd")
## How strongly the light from above falls into each kind of frame (ForgedBox.sheen).
const SHEEN := {"frame_window": 0.16, "frame_panel": 0.12, "frame_card": 0.07}
const _UI_DIR := "res://assets/ui/"

static var _theme: Theme
static var _fonts := {}
static var _ui := {}
## Whose livery the interface wears: the faction of the person at the keyboard ("" on the
## title, the shared iron and bone). Set by set_side (decision 0053).
static var _side := ""
## The side's sub-faction, whose colours its livery wears (Saša's pick B).
static var _sub := ""

## Each sub-faction's own colour, for what the interface fills with the side's colour (the
## XP gauge, the march gauge): the Orders', Chapters', clans' and gods' colours of decision
## 0053. A white order fills with ivory, a black one with its second colour.
const SUB_COLOUR := {
	"martyred_lady": Color("#9b2420"), "valorous_heart": Color("#d8d2c4"), "bloody_rose": Color("#a8201c"),
	"argent_shroud": Color("#b8c0cc"), "sacred_rose": Color("#e2dccf"), "ebon_chalice": Color("#d6ccb8"),
	"ultramarines": Color("#3866c0"), "blood_angels": Color("#a81c1c"), "space_wolves": Color("#7a94ae"), "white_scars": Color("#e4e0d6"),
	"goffs": Color("#d4d2ca"), "evil_sunz": Color("#c0281a"), "bad_moons": Color("#e0b420"), "blood_axes": Color("#7a8a46"), "deathskulls": Color("#3a70c8"),
	"undivided": Color("#c9a227"), "khorne": Color("#b01a1a"), "nurgle": Color("#8a9a30"), "tzeentch": Color("#3478e0"), "slaanesh": Color("#b050b0"),
}


## Texturina (SIL Open Font License, assets/fonts) for names and headings: a roman letter cut
## like a black letter, heavy and still read at a glance (decision 0083).
static func display_font() -> Font:
	return _font("display", "res://assets/fonts/Texturina-Variable.ttf", 800, 0)


## The same with a little air between the letters, for headings and the big buttons.
static func display_spaced(spacing := 1) -> Font:
	return _font("display_%d" % spacing, "res://assets/fonts/Texturina-Variable.ttf", 800, spacing)


## New Rocker (SIL Open Font License, assets/fonts), a black letter whose capitals still read
## at a glance, for the few great words: a window's title, the game's name, VICTORY. Not
## under 20 px. (Pirata One was tried first: its V reads as U and its G as C.)
static func gothic_font(spacing := 0) -> Font:
	return _font("gothic_%d" % spacing, "res://assets/fonts/NewRocker-Regular.ttf", 400, spacing)


## EB Garamond (SIL Open Font License, assets/fonts) for body text, with lining figures.
static func body_font() -> Font:
	return _font("body", "res://assets/fonts/EBGaramond-Variable.ttf", 500, 0)


## EB Garamond's own italic (same family and licence), for the setting's voice: flavour lines
## and quotes (decision 0053). RichTextLabel's [i] uses it.
static func italic_font() -> Font:
	return _font("italic", "res://assets/fonts/EBGaramond-Italic-Variable.ttf", 500, 0)


## EB Garamond semibold with open spacing, for labels in spaced capitals (see caps()).
static func caps_font(spacing := 2) -> Font:
	return _font("caps_%d" % spacing, "res://assets/fonts/EBGaramond-Variable.ttf", 600, spacing)


static func _font(key: String, path: String, weight: int, spacing: int) -> Font:
	if _fonts.has(key):
		return _fonts[key]
	var f: Font = ThemeDB.fallback_font
	if ResourceLoader.exists(path):
		var ts := TextServerManager.get_primary_interface()
		var v := FontVariation.new()
		v.base_font = load(path)
		v.variation_opentype = {ts.name_to_tag("wght"): weight}
		v.opentype_features = {ts.name_to_tag("lnum"): 1}
		v.spacing_glyph = spacing
		f = v
	_fonts[key] = f
	return f


# --- Liveries ---------------------------------------------------------------------
# Each faction's interface is forged from its own metals (decision 0053): Sororitas black
# lacquer and ivory under gold, Space Marines blue ceramite, Orks rusted scrap and hazard
# paint, Chaos black iron and dark brass. The pieces are the same, so a screen needs no
# change: the frames, bars and buttons follow the side whose turn it is.

## The faction whose livery the interface wears ("" for the shared look).
static func side() -> String:
	return _side


## The sub-faction whose colours the interface wears ("" for none).
static func sub_side() -> String:
	return _sub


## The side's own colour: its sub-faction's (amber with none), for the gauges it fills.
static func accent() -> Color:
	return SUB_COLOUR.get(_sub, AMBER)


## Dresses the whole interface in `faction`'s livery ("" for the shared iron and bone), in
## the colours of its sub-faction `sub` where the forge made them. Every forged frame, bar,
## button and ornament drawn after this takes the side's pieces; those on screen redraw at
## once through the theme.
static func set_side(faction: String, sub := "") -> void:
	var f := faction if faction != "" and ResourceLoader.exists(_UI_DIR + "liveries/" + faction + "/frame_window.png") else ""
	var sb := sub if f != "" else ""   # a piece the sub-faction does not change is its faction's
	if f == _side and sb == _sub:
		return
	_side = f
	_sub = sb
	if _theme != null:
		_fill_theme(_theme)   # the theme's icons (checks, arrows, knob) are textures, not pieces
		_theme.emit_changed()


# --- Forged pieces ---------------------------------------------------------------

## A forged piece from assets/ui, saved at twice the layout size; null if the forge has not
## made it. The side's livery wins where it has the piece (frames, bars, buttons, ornaments;
## icons and cursors are shared).
static func ui_tex(id: String) -> Texture2D:
	var key := _side + "/" + _sub + "/" + id
	if not _ui.has(key):
		var tex: Texture2D = null
		if _sub != "":
			var sp := _UI_DIR + "liveries/" + _side + "/" + _sub + "/" + id + ".png"
			if ResourceLoader.exists(sp):
				tex = load(sp)
		if tex == null and _side != "":
			var lp := _UI_DIR + "liveries/" + _side + "/" + id + ".png"
			if ResourceLoader.exists(lp):
				tex = load(lp)
		if tex == null:
			var p := _UI_DIR + id + ".png"
			tex = load(p) if ResourceLoader.exists(p) else null
		_ui[key] = tex
	return _ui[key]


## The same piece reporting its layout size (half the saved one), for the places where Godot
## draws a texture at its own size: the check box, arrows, slider knob and pips. The full
## picture stays behind it, so it is still sharp on a large screen.
static func ui_small(id: String) -> Texture2D:
	var key := _side + "/" + _sub + "/" + id + "@1x"
	if not _ui.has(key):
		var t := ui_tex(id)
		var out: Texture2D = t
		if t != null:
			var img := t.get_image()
			if img != null and not img.is_empty():
				var it := ImageTexture.create_from_image(img)
				it.set_size_override(Vector2i(t.get_size() / ForgedBox.SCALE))
				out = it
		_ui[key] = out
	return _ui[key]


## A forged piece as a style box, with its 9-slice from scripts/ui/ui_slices.gd. `tint`
## multiplies its colours (the bar fill is near-white for that); `content` replaces its
## padding as [left, top, right, bottom]. Pieces made at one size (the round buttons, the
## medallion) are scaled whole.
static func piece(id: String, tint := Color.WHITE, content: Array = []) -> StyleBox:
	var sl: Dictionary = _SLICES.SLICES.get(id, {})
	var c: Array = content if content.size() == 4 else sl.get("content", [0, 0, 0, 0])
	var sb: StyleBox
	var tex := ui_tex(id)
	if tex == null:
		sb = _box(PANEL_BG, PANEL_EDGE, 1, 3)   # the forge has not been run
	else:
		var f := ForgedBox.new()
		f.texture = tex
		f.piece_id = id   # follows the side's livery when it changes
		f.tint = tint
		var m: Array = sl.get("margin", [0, 0, 0, 0])
		var e: Array = sl.get("expand", [0, 0, 0, 0])
		f.margin = Vector4(float(m[0]), float(m[1]), float(m[2]), float(m[3]))
		f.sheen = SHEEN.get(id, 0.0)
		f.expand = Vector4(float(e[0]), float(e[1]), float(e[2]), float(e[3]))
		f.stretch = sl.is_empty()
		sb = f
	sb.content_margin_left = float(c[0])
	sb.content_margin_top = float(c[1])
	sb.content_margin_right = float(c[2])
	sb.content_margin_bottom = float(c[3])
	return sb


## A forged piece in a given side's livery whoever's turn it is: a stronghold's name plate
## on the map in its holder's colours. Neutral or unknown: the shared piece.
static func livery_piece(id: String, faction: String, sub := "") -> StyleBox:
	var key := "fixed/%s/%s/%s" % [faction, sub, id]
	if not _ui.has(key):
		var tex: Texture2D = null
		for path in [_UI_DIR + "liveries/%s/%s/%s.png" % [faction, sub, id], _UI_DIR + "liveries/%s/%s.png" % [faction, id], _UI_DIR + id + ".png"]:
			if faction != "" and tex == null and ResourceLoader.exists(path):
				tex = load(path)
		if tex == null and ResourceLoader.exists(_UI_DIR + id + ".png"):
			tex = load(_UI_DIR + id + ".png")
		_ui[key] = tex
	var sb := piece(id)
	if sb is ForgedBox and _ui[key] != null:
		(sb as ForgedBox).piece_id = ""
		(sb as ForgedBox).texture = _ui[key]
	return sb


## A frame laid over a picture (portrait, unit, the map) with its middle left open.
## Fills its parent; it never takes the mouse.
static func overlay_frame(id: String) -> Panel:
	var p := Panel.new()
	var sb := piece(id)
	if sb is ForgedBox:
		(sb as ForgedBox).draw_center = false
	elif sb is StyleBoxFlat:
		(sb as StyleBoxFlat).draw_center = false
	p.add_theme_stylebox_override("panel", sb)
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	p.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	return p


## A forged ornament shown whole at `size` (crest, purity seal, medallion, knot). It takes
## the side's livery again when the side changes.
static func ornament(id: String, size: Vector2) -> TextureRect:
	var r := picture(ui_tex(id), size)
	r.theme_changed.connect(func(): r.texture = ui_tex(id))
	return r


## A picture scaled to fit `size`, keeping its shape; it never takes the mouse.
static func picture(tex: Texture2D, size: Vector2) -> TextureRect:
	var r := TextureRect.new()
	r.texture = tex
	r.custom_minimum_size = size
	r.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	r.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return r


# --- Theme -----------------------------------------------------------------------

static func theme() -> Theme:
	if _theme != null:
		return _theme
	_theme = Theme.new()
	_fill_theme(_theme)
	return _theme


static func _fill_theme(t: Theme) -> void:
	t.default_font = body_font()
	t.default_font_size = 17
	t.set_stylebox("panel", "PanelContainer", piece("frame_panel"))
	t.set_color("font_color", "Label", PARCHMENT)
	t.set_color("default_color", "RichTextLabel", PARCHMENT)
	t.set_font("italics_font", "RichTextLabel", italic_font())
	t.set_stylebox("panel", "TooltipPanel", piece("frame_card", Color.WHITE, [12, 8, 12, 9]))
	t.set_color("font_color", "TooltipLabel", PARCHMENT)
	t.set_font_size("font_size", "TooltipLabel", 16)

	_button_look(t, "Button")
	_button_look(t, "OptionButton")
	t.set_icon("arrow", "OptionButton", ui_small("arrow_down"))
	t.set_constant("arrow_margin", "OptionButton", 12)
	t.set_constant("h_separation", "OptionButton", 10)

	# The list an OptionButton opens.
	t.set_stylebox("panel", "PopupMenu", piece("frame_card", Color.WHITE, [8, 8, 8, 8]))
	var hover := _box(Color(GOLD, 0.16), Color(0, 0, 0, 0), 0, 2)
	t.set_stylebox("hover", "PopupMenu", hover)
	t.set_color("font_color", "PopupMenu", PARCHMENT)
	t.set_color("font_hover_color", "PopupMenu", GOLD_HI)
	t.set_color("font_disabled_color", "PopupMenu", DISABLED)
	t.set_icon("radio_checked", "PopupMenu", ui_small("pip_on"))
	t.set_icon("radio_unchecked", "PopupMenu", ui_small("pip_off"))
	t.set_constant("v_separation", "PopupMenu", 6)
	t.set_constant("h_separation", "PopupMenu", 8)

	# Fields sit in a sunken well.
	t.set_stylebox("normal", "LineEdit", piece("frame_well", Color.WHITE, [10, 6, 10, 6]))
	t.set_stylebox("read_only", "LineEdit", piece("frame_well", Color(0.8, 0.8, 0.8), [10, 6, 10, 6]))
	var focus := _box(Color(0, 0, 0, 0), Color(GOLD, 0.55), 1, 3)
	focus.draw_center = false
	t.set_stylebox("focus", "LineEdit", focus)
	t.set_color("font_color", "LineEdit", PARCHMENT)
	t.set_color("font_placeholder_color", "LineEdit", DIM)
	t.set_color("caret_color", "LineEdit", GOLD_HI)
	t.set_color("selection_color", "LineEdit", Color(GOLD, 0.35))
	t.set_constant("minimum_character_width", "LineEdit", 4)

	# Check boxes and switches: the forged box, no frame around the words.
	for ty in ["CheckBox", "CheckButton"]:
		for s in ["normal", "pressed", "hover", "hover_pressed", "disabled"]:
			var e := StyleBoxEmpty.new()
			e.set_content_margin_all(2)
			t.set_stylebox(s, ty, e)
		t.set_stylebox("focus", ty, StyleBoxEmpty.new())
		t.set_icon("checked", ty, ui_small("check_on"))
		t.set_icon("unchecked", ty, ui_small("check_off"))
		t.set_icon("checked_disabled", ty, ui_small("check_on"))
		t.set_icon("unchecked_disabled", ty, ui_small("check_off"))
		t.set_color("font_color", ty, PARCHMENT)
		t.set_color("font_hover_color", ty, GOLD)
		t.set_color("font_pressed_color", ty, PARCHMENT)
		t.set_color("font_hover_pressed_color", ty, GOLD)
		t.set_color("font_focus_color", ty, PARCHMENT)
		t.set_color("font_disabled_color", ty, DISABLED)
		t.set_constant("h_separation", ty, 8)

	# Sliders: the bar track, a gold fill and the forged knob.
	t.set_stylebox("slider", "HSlider", piece("bar_track"))
	var fill := piece("bar_fill", GOLD)
	if fill is ForgedBox:
		(fill as ForgedBox).expand = Vector4(-2, -2, -2, -2)
	t.set_stylebox("grabber_area", "HSlider", fill)
	t.set_stylebox("grabber_area_highlight", "HSlider", fill)
	t.set_icon("grabber", "HSlider", ui_small("knob"))
	t.set_icon("grabber_highlight", "HSlider", ui_small("knob"))
	t.set_icon("grabber_disabled", "HSlider", ui_small("knob"))

	# Scroll bars: a sunken iron track and a bone grip.
	# (their padding sets the bar's width: 12 px, as forged)
	t.set_stylebox("scroll", "VScrollBar", piece("scroll_track", Color.WHITE, [6, 12, 6, 12]))
	t.set_stylebox("scroll_focus", "VScrollBar", piece("scroll_track", Color.WHITE, [6, 12, 6, 12]))
	t.set_stylebox("grabber", "VScrollBar", piece("scroll_grabber_normal", Color.WHITE, [6, 14, 6, 14]))
	t.set_stylebox("grabber_highlight", "VScrollBar", piece("scroll_grabber_hover", Color.WHITE, [6, 14, 6, 14]))
	t.set_stylebox("grabber_pressed", "VScrollBar", piece("scroll_grabber_hover", Color.WHITE, [6, 14, 6, 14]))
	var htrack := _box(Color("#0b0c0e"), Color("#262a2f"), 1, 3)
	htrack.set_content_margin_all(3)
	t.set_stylebox("scroll", "HScrollBar", htrack)
	t.set_stylebox("scroll_focus", "HScrollBar", htrack)
	for s in ["grabber", "grabber_highlight", "grabber_pressed"]:
		var g := _box(GOLD.darkened(0.45) if s == "grabber" else GOLD.darkened(0.25), Color(0, 0, 0, 0), 0, 3)
		g.set_content_margin_all(3)
		t.set_stylebox(s, "HScrollBar", g)

	# Spin boxes: the field in a well, with the forged arrows beside it.
	for s in ["up_background", "up_background_hovered", "up_background_pressed", "up_background_disabled",
			"down_background", "down_background_hovered", "down_background_pressed", "down_background_disabled",
			"field_and_buttons_separator", "up_down_buttons_separator"]:
		t.set_stylebox(s, "SpinBox", StyleBoxEmpty.new())
	for s in ["up", "up_hover", "up_pressed", "up_disabled"]:
		t.set_icon(s, "SpinBox", ui_small("arrow_up"))
	for s in ["down", "down_hover", "down_pressed", "down_disabled"]:
		t.set_icon(s, "SpinBox", ui_small("arrow_down"))
	for d in ["up", "down"]:
		t.set_color("%s_hover_icon_modulate" % d, "SpinBox", Color(1.25, 1.15, 0.95))
		t.set_color("%s_disabled_icon_modulate" % d, "SpinBox", Color(1, 1, 1, 0.35))
	t.set_constant("field_and_buttons_separation", "SpinBox", 4)
	t.set_constant("buttons_vertical_separation", "SpinBox", 2)


## The forged button for a theme type: four states, parchment words that turn gold.
static func _button_look(t: Theme, ty: String) -> void:
	for s in ["normal", "hover", "pressed", "disabled"]:
		t.set_stylebox(s, ty, piece("button_" + s))
	t.set_stylebox("focus", ty, StyleBoxEmpty.new())
	t.set_color("font_color", ty, PARCHMENT)
	t.set_color("font_focus_color", ty, PARCHMENT)
	t.set_color("font_hover_color", ty, GOLD)
	t.set_color("font_pressed_color", ty, GOLD)
	t.set_color("font_hover_pressed_color", ty, GOLD)
	t.set_color("font_disabled_color", ty, DISABLED)
	t.set_color("icon_disabled_color", ty, Color(1, 1, 1, 0.35))
	t.set_constant("h_separation", ty, 8)
	t.set_constant("icon_max_width", ty, 22)


static func _box(bg: Color, edge: Color, border: int, radius: int) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = edge
	sb.set_border_width_all(border)
	sb.set_corner_radius_all(radius)
	return sb


# --- Text ------------------------------------------------------------------------

static func label(text: String, size := 16, color := PARCHMENT) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	return l


static func title(text: String, size := 24) -> Label:
	var l := label(text, size, GOLD)
	l.add_theme_font_override("font", gothic_font() if size >= 22 else display_font())
	return l


## A label in spaced capitals (the text stays as written, only its look changes): for short
## labels such as PLAYER 1 or DAY 1 · WEEK 1. Not small caps, whose 1 reads as a dotless i,
## and not a display face.
static func caps(text: String, size := 16, color := PARCHMENT) -> Label:
	var l := label(text, size, color)
	l.uppercase = true
	l.add_theme_font_override("font", caps_font(maxi(1, roundi(size * 0.1))))
	return l


## A dark outline behind letters set over a painting or a busy frame.
static func outline(l: Label, size := 5) -> Label:
	l.add_theme_constant_override("outline_size", size)
	l.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.85))
	return l


## A section heading: Texturina in old brass after the side's sign (decision 0053), with a
## thin line running on from the words.
static func heading(text: String, size := 15) -> Control:
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 10)
	h.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var sign := picture(Art.emblem(_side) if _side != "" else null, Vector2(size + 5, size + 5))
	sign.visible = _side != ""
	sign.modulate = Color(1, 1, 1, 0.9)
	sign.theme_changed.connect(func():
		sign.visible = _side != ""
		sign.texture = Art.emblem(_side) if _side != "" else null)
	h.add_child(sign)
	h.add_theme_constant_override("separation", 7)
	var l := label(text, size, GOLD)
	l.add_theme_font_override("font", display_spaced(1))
	l.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.9))
	l.add_theme_constant_override("shadow_offset_y", 1)
	h.add_child(l)
	h.add_child(_line(true))
	return h


## The gold divider with a knot in the middle, between sections.
static func rule() -> Control:
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 0)
	h.custom_minimum_size = Vector2(0, 20)
	h.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if ui_tex("divider_line") == null:
		var r := ColorRect.new()
		r.color = Color(GOLD, 0.45)
		r.custom_minimum_size = Vector2(0, 1)
		r.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		r.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		h.add_child(r)
		return h
	h.add_child(_line(false))
	h.add_child(ornament("divider_knot", Vector2(48, 20)))
	h.add_child(_line(true))
	return h


## One half of a divider: it fades in from its outer end (`flip` turns it around).
static func _line(flip: bool) -> TextureRect:
	var r := TextureRect.new()
	r.texture = ui_tex("divider_line")
	r.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	r.stretch_mode = TextureRect.STRETCH_SCALE
	r.flip_h = flip
	r.custom_minimum_size = Vector2(16, 14)
	r.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	r.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return r


# --- Buttons ---------------------------------------------------------------------

static func button(text: String, on_press: Callable, tooltip := "") -> Button:
	var b := Button.new()
	b.text = text
	b.tooltip_text = tooltip
	b.pressed.connect(func(): Audio.sfx("ui_click", -4.0))
	b.pressed.connect(on_press)
	press_feel(b)
	return b


## A button sinks a little under the mouse while it is held down.
static func press_feel(b: BaseButton) -> void:
	b.button_down.connect(func():
		b.pivot_offset = b.size / 2.0
		b.scale = Vector2(0.97, 0.97))
	b.button_up.connect(func(): b.scale = Vector2.ONE)


## A button with a forged icon before its words (icons from assets/ui/icons).
static func icon_button(text: String, icon_id: String, on_press: Callable, tooltip := "") -> Button:
	var b := button(text, on_press, tooltip)
	b.icon = Art.icon(icon_id)
	return b


## Primary action: the enamelled plaque (oxblood, or the side's colour) with Texturina in
## pale brass. One per screen.
static func make_primary(b: Button) -> Button:
	for s in ["normal", "hover", "pressed", "disabled"]:
		b.add_theme_stylebox_override(s, piece("primary_" + s))
	b.add_theme_font_override("font", display_spaced(1))
	b.add_theme_font_size_override("font_size", 18)
	for c in ["font_color", "font_focus_color", "font_hover_color", "font_pressed_color", "font_hover_pressed_color"]:
		b.add_theme_color_override(c, GOLD_HI)
	b.add_theme_color_override("font_disabled_color", DISABLED)
	b.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.6))
	b.add_theme_constant_override("outline_size", 2)
	b.add_theme_constant_override("icon_max_width", 24)
	b.custom_minimum_size.y = maxf(b.custom_minimum_size.y, 46)
	return b


## A large title-menu button: a skull on its left end that wakes with an ember glow.
static func menu_button(b: Button) -> Button:
	for s in ["normal", "hover", "pressed", "disabled"]:
		b.add_theme_stylebox_override(s, piece("menu_" + s))
	b.add_theme_font_override("font", display_spaced(1))
	b.add_theme_font_size_override("font_size", 17)
	b.add_theme_color_override("font_hover_color", GOLD_HI)
	b.add_theme_color_override("font_pressed_color", GOLD)
	b.add_theme_color_override("font_hover_pressed_color", GOLD_HI)
	b.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.7))
	b.add_theme_constant_override("outline_size", 2)
	b.custom_minimum_size = Vector2(360, 46)
	b.alignment = HORIZONTAL_ALIGNMENT_LEFT
	return b


## A round iron button with only an icon (Save, Load, Sound and music, Main menu); the
## tooltip names it.
static func round_button(icon_id: String, tooltip: String, on_press: Callable) -> Button:
	var b := button("", on_press, tooltip)
	b.icon = Art.icon(icon_id)
	b.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	b.custom_minimum_size = Vector2(44, 44)
	b.add_theme_stylebox_override("normal", piece("round_normal"))
	b.add_theme_stylebox_override("hover", piece("round_hover"))
	b.add_theme_stylebox_override("pressed", piece("round_pressed", Color.WHITE, [0, 2, 0, 0]))
	b.add_theme_stylebox_override("disabled", piece("round_normal", Color(0.6, 0.6, 0.6)))
	b.focus_mode = Control.FOCUS_NONE
	return b


# --- Frames ----------------------------------------------------------------------

static func panel() -> PanelContainer:
	return PanelContainer.new()


## A large framed window (dialogs, the stronghold, the hero, a new game), with its title
## on a plaque across the top edge.
static func window(title_text := "") -> PanelContainer:
	var p := PanelContainer.new()
	dress_window(p, title_text)
	return p


## Gives a panel the window frame, and a plaque with `title_text` across its top edge
## (the frame then keeps a little more room above its contents).
static func dress_window(p: PanelContainer, title_text := "") -> void:
	var sb := piece("frame_window")
	p.add_theme_stylebox_override("panel", sb)
	if title_text != "":
		sb.content_margin_top += 14.0
		crown(p, title_text)


## An iron name plate with a brass fillet, for a window's title.
static func plaque(text: String, size := 20, piece_id := "title_plaque") -> PanelContainer:
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", piece(piece_id))
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	p.custom_minimum_size.x = 340
	var l := label(text, size, GOLD_HI)
	l.add_theme_font_override("font", gothic_font(1) if size >= 20 else display_spaced(1))
	l.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.9))
	l.add_theme_constant_override("shadow_offset_y", 1)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	p.add_child(l)
	return p


## Sets a plaque with `text` astride the top edge of a framed panel. The panel keeps its
## size; the plaque reaches above it.
static func crown(p: PanelContainer, text: String) -> PanelContainer:
	var holder := Control.new()
	holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	p.add_child(holder)
	var pl := plaque(text, 25, "title_crown")
	pl.anchor_left = 0.5
	pl.anchor_right = 0.5
	pl.grow_horizontal = Control.GROW_DIRECTION_BOTH
	var top := p.get_theme_stylebox("panel").content_margin_top
	pl.offset_top = -top - 22.0
	pl.offset_bottom = pl.offset_top
	holder.add_child(pl)
	return pl


## A sunken well, for numbers and fields.
static func well(child: Control = null, content: Array = []) -> PanelContainer:
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", piece("frame_well", Color.WHITE, content))
	if child != null:
		p.add_child(child)
	return p


## A small card frame, for skills, list rows and tooltips that hold more than words.
static func card(content: Array = []) -> PanelContainer:
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", piece("frame_card", Color.WHITE, content))
	return p


## A sheet of parchment, for the turn handover.
static func parchment() -> PanelContainer:
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", piece("parchment"))
	return p


## A faction's emblem on an iron medallion.
static func medallion(emblem: Texture2D, size := 70.0) -> Control:
	var c := Control.new()
	c.custom_minimum_size = Vector2(size, size)
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var m := ornament("medallion", Vector2(size, size))
	m.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	c.add_child(m)
	if emblem != null:
		var e := picture(emblem, Vector2.ZERO)
		e.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		var inset := size * 0.19
		e.offset_left = inset
		e.offset_top = inset
		e.offset_right = -inset
		e.offset_bottom = -inset
		c.add_child(e)
	return c


## The seven days of the week as pips, today's and those before it lit.
static func pips(today: int, days := 7) -> HBoxContainer:
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 0)
	h.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for d in days:
		h.add_child(ornament("pip_on" if d < today else "pip_off", Vector2(18, 18)))
	return h


## A treasury number in a well: icon, the amount and what comes in each day (left out
## when `income` is below 0). `key` is a resource (RES_KEYS); `faction` picks its icon.
static func res_well(key: String, amount: int, income: int, tooltip: String, faction := "") -> Control:
	var w := well(null, [4, 2, 10, 2])
	w.name = "Res_" + key  # tests find a resource by it
	w.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	w.tooltip_text = tooltip
	w.mouse_filter = Control.MOUSE_FILTER_PASS
	var h := hbox(6)
	h.mouse_filter = Control.MOUSE_FILTER_IGNORE
	w.add_child(h)
	var t := Art.icon(res_icon(key, faction))
	if t != null:
		h.add_child(picture(t, Vector2(28, 28)))
	var a := label(str(amount), 18, Color("#f3e7c9"))
	a.add_theme_font_override("font", caps_font(0))
	a.mouse_filter = Control.MOUSE_FILTER_IGNORE
	h.add_child(a)
	if income >= 0:
		var inc := label("+%d" % income, 15, GOOD if income > 0 else DIM)
		inc.mouse_filter = Control.MOUSE_FILTER_IGNORE
		h.add_child(inc)
	return w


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


## Small icon from the art library followed by text, for stats and resources.
static func icon_label(icon_id: String, text: String, size := 17, color := PARCHMENT, tooltip := "") -> Control:
	var h := hbox(5)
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


## A thin bar with a caption, for XP, health and power points: the forged track with an
## enamel fill in `col`.
## `height` below the forged gauge's own 26 px draws the same gauge smaller (the map's side
## panel, where three of them stand above the hero's numbers: play-test F35).
static func bar(frac: float, col: Color, caption := "", height := 26.0) -> Control:
	var b := Bar.new()
	b.frac = clampf(frac, 0.0, 1.0)
	b.track = piece("gauge_track")
	b.fill = piece("gauge_fill", col.darkened(0.3))   # deep, so that the pale caption reads on it
	b.glass = piece("gauge_glass")
	b.tip = col.lightened(0.55)
	b.custom_minimum_size = Vector2(0, height)
	b.mouse_filter = Control.MOUSE_FILTER_PASS
	if caption != "":
		var l := label(caption, 13 if height >= 22.0 else 12, PARCHMENT.lightened(0.3))
		l.add_theme_font_override("font", caps_font(1))
		l.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		l.offset_top = -1
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		l.add_theme_constant_override("outline_size", 5)
		l.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.92))
		l.mouse_filter = Control.MOUSE_FILTER_IGNORE
		b.add_child(l)
	return b


## A gauge: the forged channel between its capped ends, the tinted enamel fill with a bright
## meniscus where it ends, and the glass's shine over both (decision 0053).
class Bar:
	extends Control
	var frac := 0.0
	var track: StyleBox
	var fill: StyleBox
	var glass: StyleBox
	var tip := Color.WHITE

	func _draw() -> void:
		draw_style_box(track, Rect2(Vector2.ZERO, size))
		if frac > 0.0:
			# A gauge lower than the track's two 11 px borders is drawn smaller by ForgedBox,
			# so the channel the enamel fills shrinks with it.
			var k := minf(1.0, size.y / 22.0)
			var inner := Rect2(Vector2(12, 6) * k, size - Vector2(24, 12) * k)
			var w := clampf(inner.size.x * frac, minf(10.0, inner.size.x), inner.size.x)
			draw_style_box(fill, Rect2(inner.position, Vector2(w, inner.size.y)))
			if frac < 1.0:
				var x := inner.position.x + w - 1.5
				draw_line(Vector2(x, inner.position.y + 1.5), Vector2(x, inner.end.y - 1.5), Color(tip, 0.85), 1.5)
		if glass != null:
			draw_style_box(glass, Rect2(Vector2.ZERO, size))


## A small framed tag, for skills.
static func chip(text: String, tooltip := "") -> Control:
	var p := card([9, 3, 9, 3])
	p.add_child(label(text, 15, PARCHMENT))
	p.tooltip_text = tooltip
	p.mouse_filter = Control.MOUSE_FILTER_PASS
	return p


## A sunken slot for a relic or a power, `size` square. Add pictures to `slot_holder(p)`.
static func slot(size: float) -> PanelContainer:
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", piece("frame_well", Color.WHITE, [0, 0, 0, 0]))
	p.custom_minimum_size = Vector2(size, size)
	p.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	p.mouse_filter = Control.MOUSE_FILTER_PASS
	var holder := Control.new()
	holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	p.add_child(holder)
	return p


## Puts `tex` in the middle of a slot at `frac` of its size.
static func _slot_picture(p: PanelContainer, tex: Texture2D, frac: float, tint := Color.WHITE) -> TextureRect:
	var r := picture(tex, Vector2.ZERO)
	r.modulate = tint
	r.anchor_left = 0.5 - frac / 2.0
	r.anchor_top = 0.5 - frac / 2.0
	r.anchor_right = 0.5 + frac / 2.0
	r.anchor_bottom = 0.5 + frac / 2.0
	p.get_child(0).add_child(r)
	return r


## A relic in its slot, its rarity as a coloured ring, and the full description as a
## tooltip. An empty id draws an empty slot with `empty_hint` as its tooltip.
static func relic_tile(artifact_id: String, size := 56, empty_hint := "") -> Control:
	var a: Dictionary = GameData.artifact(artifact_id) if artifact_id != "" else {}
	var p := slot(size)
	if a.is_empty():
		p.tooltip_text = empty_hint
		_slot_picture(p, Art.icon("relics"), 0.52, Color(0.8, 0.75, 0.65, 0.2))
		return p
	p.tooltip_text = relic_tooltip(artifact_id)
	var tex: Texture2D = badge("relic", artifact_id, float(size))
	if tex != null:
		_slot_picture(p, tex, 0.84)
		hover_glow(p)
	elif Art.icon("relic_" + String(a.get("icon", ""))) != null:
		_slot_picture(p, Art.icon("relic_" + String(a.get("icon", ""))), 0.7)
	else:
		var l := label(String(a["name"]).substr(0, 2), 18, DIM)
		l.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		p.get_child(0).add_child(l)
	var ring := Panel.new()
	var sb := _box(Color(0, 0, 0, 0), RARITY.get(String(a.get("rarity", "")), RARITY["common"]), 2, 3)
	sb.draw_center = false
	ring.add_theme_stylebox_override("panel", sb)
	ring.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ring.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for side in [SIDE_LEFT, SIDE_TOP]:
		ring.set_offset(side, 5)
	for side in [SIDE_RIGHT, SIDE_BOTTOM]:
		ring.set_offset(side, -5)
	p.get_child(0).add_child(ring)
	return p


## Name, slot, rarity, what it does and who can use it.
static func relic_tooltip(artifact_id: String) -> String:
	var a: Dictionary = GameData.artifact(artifact_id)
	if a.is_empty():
		return ""
	var rules: Dictionary = GameData.artifact_rules
	var slot_name: String = "Wargear" if a["slot"] == "wargear" else String(rules["slot_names"].get(a["slot"], a["slot"]))
	var lines: Array = [String(a["name"]), "%s · %s" % [slot_name, rules["rarity_names"].get(a["rarity"], a["rarity"])], String(a["text"])]
	if String(a.get("flavour", "")) != "":
		lines.append("“%s”" % String(a["flavour"]))
	var who: Array = a["who"]
	if not who.has("any"):
		lines.append("Only for: " + ", ".join(who.map(func(f): return String(GameData.factions[f]["name"]))))
	if a.get("psyker", false):
		lines.append("Only for psykers.")
	return "\n".join(lines)


## A hero power in its slot: the white glyph tinted with its discipline's colour, grey
## while it is not known.
static func power_tile(power_id: String, size := 40, known := true) -> Control:
	var pw: Dictionary = GameData.power(power_id)
	var disc: Dictionary = GameData.disciplines.get(String(pw.get("discipline", "")), {})
	var col := Color(String(disc.get("color", "#d4a64a")))
	var p := slot(size)
	p.tooltip_text = power_tooltip(power_id)
	var own := badge("power", power_id, float(size))
	if own != null:
		_slot_picture(p, own, 0.86, Color.WHITE if known else Color(0.42, 0.4, 0.38))
		hover_glow(p)
		return p
	var tex := Art.icon("power_" + String(pw.get("effect", {}).get("type", "")))
	if tex != null:
		_slot_picture(p, tex, 0.72, col.lightened(0.35) if known else Color(0.45, 0.43, 0.4))
	return p


## Name, level, cost and what the power does.
static func power_tooltip(power_id: String) -> String:
	var pw: Dictionary = GameData.power(power_id)
	var disc: Dictionary = GameData.disciplines.get(String(pw.get("discipline", "")), {})
	var flav := String(pw.get("flavour", ""))
	return "%s\nLevel %d · %d %s · %s\n%s%s" % [pw["name"], int(pw["level"]), Powers.cost(power_id), disc.get("points", "points"),
		Spellbook.where_words(power_id), pw["text"], ("\n“%s”" % flav) if flav != "" else ""]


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


## A framed picture with a caption in the corner (a count or a level), for army lists:
## heroes in the brass portrait frame, units in the slimmer unit frame. Falls back to a
## dark plate with the first letters of the name when there is no art. A card under Art.SMALL_CARD
## pixels wide shows the unit's or hero's token (painted to be read small) when it has one.
static func portrait_card(tex: Texture2D, caption: String, tooltip: String, size: Vector2, hero := false, placeholder := true) -> Control:
	tex = Art.small(tex, size)
	var c := Control.new()
	c.custom_minimum_size = size
	c.tooltip_text = tooltip
	c.mouse_filter = Control.MOUSE_FILTER_PASS
	var inset := 6.0 if hero else 4.0
	var bg := ColorRect.new()
	bg.color = INK
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	c.add_child(bg)
	if tex != null:
		var r := Art.rect(tex, Vector2.ZERO)
		r.mouse_filter = Control.MOUSE_FILTER_IGNORE
		r.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		r.offset_left = inset
		r.offset_top = inset
		r.offset_right = -inset
		r.offset_bottom = -inset
		c.add_child(r)
	elif placeholder:
		var l := label(tooltip.substr(0, 2), 22, DIM)
		l.position = Vector2(inset + 6, inset + 4)
		l.mouse_filter = Control.MOUSE_FILTER_IGNORE
		c.add_child(l)
	c.add_child(overlay_frame("frame_portrait" if hero else "frame_unit"))
	if caption != "":
		var cap := label(caption, 16 if caption.length() < 8 else 12, Color.WHITE)
		cap.add_theme_font_override("font", caps_font(0))
		cap.add_theme_constant_override("outline_size", 5)
		cap.add_theme_color_override("font_outline_color", Color.BLACK)
		cap.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		cap.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM
		cap.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		cap.offset_right = -(inset + 3)
		cap.offset_bottom = -(inset - 1)
		cap.mouse_filter = Control.MOUSE_FILTER_IGNORE
		c.add_child(cap)
	return c


## The ground behind a unit's figure in an army place, by its faction (decision 0053): ivory
## dusk for the Sororitas, blue for the Space Marines, green for the Orks, ember for Chaos,
## violet dusk for the monsters.
const TOKEN_BACK := {"sororitas": Color("#4a4238"), "space_marines": Color("#183466"), "orks": Color("#2c4412"),
	"chaos": Color("#4a1612"), "neutral": Color("#30203e")}
static var _token_light: Texture2D


## A unit in an army place as in Heroes (decision 0053): its battle figure standing on a
## glow of its faction's colour, with a warm rim, so a small place reads at a glance; the
## painting where the unit has no figure yet. A painted token (decision 0055) wins at small
## size: it is painted to be read there. `caption` is its count.
static func unit_card(unit_id: String, caption: String, tooltip: String, size: Vector2) -> Control:
	var painting := Art.unit(unit_id)
	if painting != null and size.x < Art.SMALL_CARD and Art.token_of(painting) != null:
		return portrait_card(painting, caption, tooltip, size)
	var figs := Art.figure(unit_id)
	var fig: Texture2D = figs.get("idle") if not figs.is_empty() else Art.cutout(unit_id)
	if fig == null:
		return portrait_card(painting, caption, tooltip, size)
	var masks := Art.figure_masks(unit_id) if not figs.is_empty() else {}
	var mask: Texture2D = masks.get("idle") if not masks.is_empty() else Art.cutout_mask(unit_id)
	var c := portrait_card(null, caption, tooltip, size, false, false)
	var u := GameData.unit(unit_id)
	var back: Color = TOKEN_BACK.get(String(u.get("faction", "neutral")), TOKEN_BACK["neutral"])
	if _token_light == null:
		var g := Gradient.new()
		g.set_color(0, Color(1, 1, 1, 1))
		g.set_color(1, Color(1, 1, 1, 0))
		var t := GradientTexture2D.new()
		t.gradient = g
		t.fill = GradientTexture2D.FILL_RADIAL
		t.fill_from = Vector2(0.5, 0.42)
		t.fill_to = Vector2(0.5, 1.15)
		t.width = 128
		t.height = 128
		_token_light = t
	var inset := 4.0
	var glow := TextureRect.new()
	glow.texture = _token_light
	glow.modulate = back
	glow.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	glow.stretch_mode = TextureRect.STRETCH_SCALE
	glow.mouse_filter = Control.MOUSE_FILTER_IGNORE
	glow.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for side in [SIDE_LEFT, SIDE_TOP, SIDE_RIGHT, SIDE_BOTTOM]:
		glow.set_offset(side, inset if side < 2 else -inset)
	# under the frame, over the ink ground
	c.add_child(glow)
	c.move_child(glow, 1)
	var at := 2
	if mask != null:
		var rim := picture(mask, Vector2.ZERO)
		rim.modulate = Color(1.0, 0.86, 0.6, 0.38)
		rim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		rim.offset_left = inset - 1
		rim.offset_top = inset
		rim.offset_right = -inset + 1
		rim.offset_bottom = -inset + 2
		c.add_child(rim)
		c.move_child(rim, at)
		at += 1
	var f := picture(fig, Vector2.ZERO)
	f.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	f.offset_left = inset + 1
	f.offset_top = inset + 1
	f.offset_right = -inset - 1
	f.offset_bottom = -inset + 1
	c.add_child(f)
	c.move_child(f, at)
	return c


## An army laid out as in Heroes (decision 0021): the hero's portrait in the brass frame,
## then one slot for each place in the army (GameData.world "max_stacks"), the empty ones
## dark under a dim frame, so a glance tells how many places are free. `hero` may be
## null (a garrison). `columns` 0 puts everything in one row; with `hero_slot` set the
## hero stands beside the places, which fill `columns` columns. A filled unit slot calls
## `on_unit` with its index when clicked (when valid), the hero's portrait `on_hero`;
## `unit_hint` is added under a unit's tooltip.
static func army_row(hero, army: Array, slot: Vector2, columns := 0, on_unit := Callable(), on_hero := Callable(), unit_hint := "", hero_slot := Vector2.ZERO) -> Control:
	var places := int(GameData.world.get("max_stacks", 6))
	var g := GridContainer.new()
	g.add_theme_constant_override("h_separation", 5)
	g.add_theme_constant_override("v_separation", 5)
	var beside := hero != null and hero_slot != Vector2.ZERO and columns > 0
	g.columns = columns if columns > 0 else places + (1 if hero != null else 0)
	var out: Control = g
	if hero != null:
		var cls: Dictionary = GameData.hero_classes.get(hero["class_id"], {})
		var tip := "%s\nLevel %d %s" % [hero["name"], int(hero["level"]), cls.get("name", "")]
		var named := Epithets.herald(hero)
		if named != "":
			tip += "\n" + named
		if on_hero.is_valid():
			tip += "\nClick for the hero screen."
		var face := portrait_card(Art.hero_of(hero), "L%d" % int(hero["level"]), tip, hero_slot if beside else slot, true)
		HeroHonours.dress_portrait(face, hero)
		var cell: Control = slot_button(face, on_hero, tip) if on_hero.is_valid() else hover_glow(face)
		if beside:
			var row := hbox(6)
			row.add_child(cell)
			row.add_child(g)
			out = row
		else:
			g.add_child(cell)
	for i in places:
		if i < army.size():
			var st: Dictionary = army[i]
			var tip := unit_tooltip(String(st["unit"]), int(st["count"]))
			if unit_hint != "":
				tip += "\n" + unit_hint
			var card := unit_card(String(st["unit"]), str(st["count"]), tip, slot)
			g.add_child(slot_button(card, on_unit.bind(i), tip) if on_unit.is_valid() else hover_glow(card))
		else:
			g.add_child(empty_slot(slot))
	return out


## A thin bar with no words, `size` large: a hero's march or power points under its
## portrait.
static func mini_bar(frac: float, col: Color, size: Vector2) -> Control:
	var c := Control.new()
	c.custom_minimum_size = size
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var back := ColorRect.new()
	back.color = Color(0, 0, 0, 0.8)
	back.mouse_filter = Control.MOUSE_FILTER_IGNORE
	back.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	c.add_child(back)
	var f := ColorRect.new()
	f.color = col
	f.mouse_filter = Control.MOUSE_FILTER_IGNORE
	f.anchor_right = clampf(frac, 0.0, 1.0)
	f.anchor_bottom = 1.0
	f.offset_left = 1
	f.offset_top = 1
	f.offset_right = -1 if frac >= 1.0 else 0.0
	f.offset_bottom = -1
	c.add_child(f)
	return c


## A unit's name and numbers, for a tooltip.
static func unit_tooltip(unit_id: String, count := 0) -> String:
	var u := GameData.unit(unit_id)
	if u.is_empty():
		return unit_id
	var head := "%d × %s" % [count, u["name"]] if count > 0 else String(u["name"])
	return "%s\nAttack %d  Defence %d  Health %d\nDamage %d-%d  Speed %d%s%s" % [head, u["attack"], u["defense"], u["hp"], u["damage"][0], u["damage"][1], u["speed"], ("  Shoots %d hexes" % TacticalBattle.unit_range(unit_id)) if u["ranged"] else "", Flavour.tip(Flavour.unit(unit_id))]


## An empty place in an army: dark, under a dim iron frame.
static func empty_slot(size: Vector2) -> Control:
	var c := Control.new()
	c.custom_minimum_size = size
	c.mouse_filter = Control.MOUSE_FILTER_PASS
	c.tooltip_text = "An empty place in the army."
	var bg := ColorRect.new()
	bg.color = Color(INK, 0.55)
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	bg.offset_left = 3
	bg.offset_top = 3
	bg.offset_right = -3
	bg.offset_bottom = -3
	c.add_child(bg)
	var mark := picture(Art.icon("relics"), Vector2.ZERO)
	mark.modulate = Color(0.8, 0.72, 0.58, 0.1)
	mark.set_anchors_preset(Control.PRESET_CENTER)
	var m := minf(size.x, size.y) * 0.42
	mark.offset_left = -m / 2.0
	mark.offset_top = -m / 2.0
	mark.offset_right = m / 2.0
	mark.offset_bottom = m / 2.0
	c.add_child(mark)
	var fr := overlay_frame("frame_unit")
	fr.modulate = Color(0.55, 0.5, 0.45, 0.8)
	c.add_child(fr)
	return c


## A pale light that comes up round `c` while the mouse is over it: what can be looked at
## or clicked answers the mouse.
static func hover_glow(c: Control) -> Control:
	var ring := Panel.new()
	var sb := _box(Color(0, 0, 0, 0), Color(GOLD_HI, 0.9), 2, 3)
	sb.draw_center = false
	sb.set_expand_margin_all(1)
	ring.add_theme_stylebox_override("panel", sb)
	ring.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ring.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	ring.visible = false
	ring.name = "Glow"
	var halo := Panel.new()
	var hb := _box(Color(0, 0, 0, 0), Color(1.0, 0.62, 0.22, 0.35), 3, 5)
	hb.draw_center = false
	hb.set_expand_margin_all(4)
	halo.add_theme_stylebox_override("panel", hb)
	halo.mouse_filter = Control.MOUSE_FILTER_IGNORE
	halo.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	ring.add_child(halo)
	c.add_child(ring)
	if c.mouse_filter == Control.MOUSE_FILTER_IGNORE:
		c.mouse_filter = Control.MOUSE_FILTER_PASS
	c.mouse_entered.connect(func():
		if is_instance_valid(ring):
			ring.visible = true
			c.modulate = Color(1.15, 1.1, 1.02))
	c.mouse_exited.connect(func():
		if is_instance_valid(ring):
			ring.visible = false
			c.modulate = Color.WHITE)
	return c


## Makes a picture card clickable: a flat button the card's size with the card inside,
## lit while the mouse is over it.
static func slot_button(card: Control, on_press: Callable, tooltip := "") -> Button:
	var b := Button.new()
	b.flat = true
	b.focus_mode = Control.FOCUS_NONE
	b.custom_minimum_size = card.custom_minimum_size
	b.tooltip_text = tooltip
	for s in ["normal", "hover", "pressed", "disabled", "focus"]:
		b.add_theme_stylebox_override(s, StyleBoxEmpty.new())
	b.pressed.connect(func(): Audio.sfx("ui_click", -4.0))
	b.pressed.connect(on_press)
	card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	card.tooltip_text = ""
	card.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	b.add_child(card)
	b.button_down.connect(func():
		card.pivot_offset = card.size / 2.0
		card.scale = Vector2(0.96, 0.96))
	b.button_up.connect(func(): card.scale = Vector2.ONE)
	hover_glow(b)
	return b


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


static func clear(node: Node) -> void:
	for c in node.get_children():
		node.remove_child(c)
		c.queue_free()


# --- Resources -------------------------------------------------------------------------
# Every amount of Requisition, Promethium or Relics on screen carries its forged icon
# (assets/ui/icons: req, prom, relics, and teef for the Orks, who pay in teef).

## The resources, in the order every screen lists them.
const RES_KEYS := ["req", "prom", "relics"]
## Words in texts that name a resource, and the resource they name.
const _RES_WORDS := {"Requisition": "req", "Req": "req", "Teef": "req", "Promethium": "prom", "Prom": "prom",
	"Relics": "relics", "Relic": "relics"}

static var _res_regex: RegEx


## The icon of a resource for a side of `faction` ("" for no side): an Ork's
## Requisition is teef.
static func res_icon(key: String, faction := "") -> String:
	if key == "req" and faction != "" and GameData.currency(faction) == "Teef":
		return "teef"
	return key


## A resource's name for a side of `faction` ("" for no side).
static func res_name(key: String, faction := "", amount := 2) -> String:
	match key:
		"req":
			return GameData.currency(faction)
		"prom":
			return "Promethium"
	return "Relic" if absi(amount) == 1 else "Relics"


## A price or a gain as icons with their numbers, in RES_KEYS order: "(coin) 90  (drop) 2".
## `prefix` goes before each number ("+" for a gain); `none` shows when it holds nothing.
## Hovering it names the resources in words.
static func cost_row(cost: Dictionary, faction := "", size := 14, color := GOLD, prefix := "", none := "Free") -> HBoxContainer:
	var h := hbox(10)
	h.name = "Cost"  # tests find a price by it
	h.mouse_filter = Control.MOUSE_FILTER_PASS
	h.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var words: Array = []
	for k: String in RES_KEYS:
		var n := int(cost.get(k, 0))
		if n == 0:
			continue
		var pair := hbox(3)
		pair.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var t := Art.icon(res_icon(k, faction))
		if t != null:
			pair.add_child(picture(t, Vector2(size + 7, size + 7)))
		var l := label("%s%d" % [prefix, n], size, color)
		l.add_theme_font_override("font", caps_font(0))
		l.mouse_filter = Control.MOUSE_FILTER_IGNORE
		pair.add_child(l)
		h.add_child(pair)
		words.append("%s%d %s" % [prefix, n, res_name(k, faction, n)])
	if words.is_empty():
		var l := label(none, size, color)
		l.mouse_filter = Control.MOUSE_FILTER_IGNORE
		h.add_child(l)
	h.tooltip_text = ", ".join(words)
	return h


## A line of words around a price: `before`, the price as cost_row(), then `after`.
static func cost_line(before: String, cost: Dictionary, after: String, faction := "", size := 13, color := DIM) -> HBoxContainer:
	var h := hbox(5)
	h.mouse_filter = Control.MOUSE_FILTER_PASS
	if before != "":
		h.add_child(label(before, size, color))
	var row := cost_row(cost, faction, size, color)
	h.add_child(row)
	h.tooltip_text = row.tooltip_text
	if after != "":
		h.add_child(label(after, size, color))
	return h


## Found or won resources shown large, one icon over its amount each, the way a
## treasure is shown when a hero finds it. `suffix` follows each amount (" a day").
static func loot_row(loot: Dictionary, faction := "", size := 56.0, suffix := "") -> HBoxContainer:
	var row := hbox(26)
	row.name = "Loot"  # tests find it by name
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	for k: String in RES_KEYS:
		var n := int(loot.get(k, 0))
		if n == 0:
			continue
		var v := vbox(2)
		v.tooltip_text = res_name(k, faction, n)
		v.mouse_filter = Control.MOUSE_FILTER_PASS
		var t := Art.icon(res_icon(k, faction))
		if t != null:
			v.add_child(picture(t, Vector2(size, size)))
		var l := label("%s%d%s" % ["+" if n > 0 else "", n, suffix], 20, GOOD if n > 0 else BAD)
		l.add_theme_font_override("font", caps_font(0))
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		l.mouse_filter = Control.MOUSE_FILTER_IGNORE
		outline(l, 4)
		v.add_child(l)
		row.add_child(v)
	return row


## A forged icon for rich text, `size` pixels high ("" when there is none).
static func icon_bbcode(icon_id: String, size := 18) -> String:
	var t := Art.icon(icon_id)
	if t == null or t.resource_path == "":
		return ""
	return "[img=%dx%d]%s[/img]" % [size, size, t.resource_path]


## A price or a gain for rich text: "(coin) 90  (drop) 2".
static func cost_bbcode(cost: Dictionary, faction := "", size := 18, prefix := "") -> String:
	var parts: Array = []
	for k: String in RES_KEYS:
		var n := int(cost.get(k, 0))
		if n != 0:
			parts.append("%s %s%d" % [icon_bbcode(res_icon(k, faction), size), prefix, n])
	return "  ".join(parts)


## `text` (rich text or plain) with the resource's icon put before every amount of a
## resource it names, as in "Capture for (drop) +2 Promethium per day". For an Ork side
## an amount of Requisition is called Teef and shows a tooth.
static func res_rich(text: String, faction := "", size := 18) -> String:
	if _res_regex == null:
		_res_regex = RegEx.new()
		_res_regex.compile("([+-]?\\d+)\\s+(%s)\\b" % "|".join(_RES_WORDS.keys()))
	var out := ""
	var at := 0
	for m: RegExMatch in _res_regex.search_all(text):
		var word := m.get_string(2)
		var key: String = _RES_WORDS[word]
		if key == "req" and faction != "":
			word = GameData.currency(faction)
		out += text.substr(at, m.get_start() - at)
		out += "%s %s %s" % [icon_bbcode(res_icon(key, faction), size), m.get_string(1), word]
		at = m.get_end()
	return out + text.substr(at)


## A price in words ("90 Req, 2 Prom"), for tooltips and plain text.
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


## A faction's colour made light enough to read as words on the dark frames.
static func faction_text(faction_id: String) -> Color:
	return GameData.faction_color(faction_id).lightened(0.4)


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


## The same numbers as size_word, as a word that stands alone on a card: "Lots", "Horde"
## (play-test F21).
static func size_tag(count: int) -> String:
	if count < 5:
		return "Few"
	if count < 10:
		return "Several"
	if count < 20:
		return "Pack"
	if count < 50:
		return "Lots"
	if count < 100:
		return "Horde"
	return "Legion"


# --- Badges: one engraved icon per power, relic, skill, Chaos boon and Legend (decision 0028) ---

## The icon of one power, relic, skill, boon or Legend, or null. `kind` is "power", "relic",
## "skill", "boon" or "legend". A painted icon (assets/art/icons/<kind>_<id>, cut from the
## SHEET-I- sheets) wins; else the badge drawn by tools/art/badges.py. In a slot of `px` pixels under
## Art.SMALL_ICON the icon's bold twin (<kind>_<id>_bold, painted to be read small) comes first.
static func badge(kind: String, id: String, px := 0.0) -> Texture2D:
	var key := "%s_%s" % [kind, id]
	if px > 0.0 and px < Art.SMALL_ICON:
		var bold := painted_icon(key + "_bold")
		if bold != null:
			return bold
	var painted := painted_icon(key)
	return painted if painted != null else Art.icon("badges/%s" % key)


static var _painted_icons := {}


## A painted icon at assets/art/icons/<name> only (never the forged or drawn one), or null.
static func painted_icon(name: String) -> Texture2D:
	if not _painted_icons.has(name):
		var t: Texture2D = null
		for ext in [".png", ".webp", ".jpg"]:
			var p: String = "res://assets/art/icons/" + name + ext
			if ResourceLoader.exists(p):
				t = load(p)
				break
		_painted_icons[name] = t
	return _painted_icons[name]


## A badge in a slot with a tooltip, lit gold under the mouse. `caption` (a rank, a count)
## sits in the lower right corner. Falls back to the name's first letters.
static func badge_tile(kind: String, id: String, size: float, tooltip: String, caption := "", fallback := "") -> Control:
	var p := slot(size)
	p.tooltip_text = tooltip
	var tex := badge(kind, id, size)
	if tex != null:
		_slot_picture(p, tex, 0.86)
	else:
		var l := label(fallback.substr(0, 2), int(size * 0.3), DIM)
		l.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		p.get_child(0).add_child(l)
	if caption != "":
		var c := label(caption, maxi(11, int(size * 0.22)), GOLD_HI)
		outline(c, 4)
		c.anchor_left = 0.0
		c.anchor_right = 1.0
		c.anchor_top = 1.0
		c.anchor_bottom = 1.0
		c.offset_top = -size * 0.34
		c.offset_right = -size * 0.06
		c.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		c.mouse_filter = Control.MOUSE_FILTER_IGNORE
		p.get_child(0).add_child(c)
	hover_glow(p)
	return p


## A hero skill's badge with its rank as Roman numerals.
static func skill_tile(skill_id: String, rank: int, size := 48.0) -> Control:
	var sk: Dictionary = GameData.skills.get(skill_id, {})
	var rank_name := ""
	if rank > 0 and rank <= GameData.skill_ranks.size():
		rank_name = String(GameData.skill_ranks[rank - 1])
	var tip := "%s%s\n%s" % [sk.get("name", skill_id), (" · " + rank_name) if rank_name != "" else "", sk.get("text", "")]
	return badge_tile("skill", skill_id, size, tip, ["", "I", "II", "III", "IV", "V", "VI"][clampi(rank, 0, 6)], String(sk.get("name", skill_id)))


## A Chaos boon's badge.
static func boon_tile(boon_id: String, size := 44.0) -> Control:
	var boons: Dictionary = GameData.chaos_boons.get("boons", {})
	var b: Dictionary = boons.get(boon_id, {})
	return badge_tile("boon", boon_id, size, String(b.get("name", boon_id)), "", String(b.get("name", boon_id)))


## A campaign Legend's badge, under the name the hero's faction knows it by.
static func legend_tile(legend_id: String, tooltip: String, size := 48.0) -> Control:
	return badge_tile("legend", legend_id, size, tooltip, "", legend_id)


## A soft light that sweeps once across `c` (a badge landing, a title earned).
static func flash(c: Control, color := Color(1.0, 0.85, 0.5)) -> void:
	if not is_instance_valid(c):
		return
	var tw := c.create_tween()
	c.modulate = Color(color.r * 2.2, color.g * 2.2, color.b * 2.2)
	tw.tween_property(c, "modulate", Color.WHITE, 0.6).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
