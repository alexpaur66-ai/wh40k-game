class_name BattleScene
extends Control
## Plays a resolved battle as a short animated scene, from the structured
## result["events"] the resolver produces (see docs/battle-interface.md). It shows
## the outcome only; the rules already happened in the resolver.
##
## A fight is told in three beats (docs/decisions/0006, overnight direction §7):
##   1. Face-off: backdrop fades in, both lines slide in, horn, the battle's title.
##   2. The fight: one action at a time, each with wind-up, delivery, impact, result.
##      Strike-backs are quicker and drawn in a cool colour; the last blow plays at
##      half speed; a fallen hero holds the scene for a beat. Long fights ramp up
##      round by round so nothing runs much past TARGET_SECONDS.
##   3. The end: VICTORY or DEFEAT, then each card shows its losses in the scene,
##      and Continue (Space, Enter or a click) closes it.
## viewer is "attacker", "defender" or "neutral" (Skirmish: the banner names the winner).
## Space, Escape or a click on the field skips to the end. Emits `done` when closed.

signal done

# --- Pacing (seconds at 1x) ----------------------------------------------------
const FACE_OFF := 1.3            # backdrop, lines sliding in, title
const ROUND_PAUSE := 0.45        # "Round N" before the round's first action
const WIND_UP := 0.12            # acting card lifts and glows
const DELIVERY_MELEE := 0.22     # lunge out
const DELIVERY_RANGED := 0.18    # tracer flight
const DELIVERY_PSY := 0.26       # warp bolt, screen tint
const RESULT := 0.34             # number rises, count ticks, bar drops
const HITSTOP := 0.05            # freeze on a big hit
const BIG_HIT := 0.3             # share of the target's health that makes a hit "big"
const SHAKE_MAX := 8.0           # pixels, scaled by share of health lost
const BACK_SCALE := 0.6          # strike-backs run at this share of the time
const LAST_BLOW_SCALE := 2.0     # the last blow runs at half speed
const HERO_FALL_PAUSE := 0.8
const HEAL_TIME := 0.6
const POWER_CALL := 0.3          # the caster lifts and the power's name rises
const POWER_TIME := 0.5          # the power lands on its targets
const END_HOLD := 1.4            # banner before the casualty summary
const TARGET_SECONDS := 30.0     # long fights ramp up to fit about this
const MAX_RAMP := 6.0            # fastest automatic speed-up for late rounds

const CARD := Vector2(190, 240)  # full size; shrinks only when a side needs the height
const LANE_H := 26.0             # one damage-number lane above a card
const LANES := 2
const HEADER_H := 78.0
const SIDE_TITLE_W := 300.0  # each side's name in the header
const FOOTER_H := 96.0

const HIT_COLOR := Color(1.0, 0.42, 0.32)
const BACK_COLOR := Color(0.55, 0.8, 1.0)
const PSY_COLOR := Color(0.62, 0.55, 1.0)
const HEAL_COLOR := Color(0.75, 0.95, 0.45)
const BUFF_COLOR := Color(1.0, 0.82, 0.42)
const CURSE_COLOR := Color(0.72, 0.4, 0.85)
const WALKERS := ["dreadnought", "deff_dread", "helbrute", "paragon_warsuits", "defiler", "killa_kans"]

## Speed the player picked last, kept between battles.
static var remembered_speed := 1.0

var battle: Dictionary
var result: Dictionary
var viewer_side := "attacker"
var time_scale := 1.0

var _cards := {"attacker": {}, "defender": {}}   # slot -> card Dictionary
var _stage: Control                               # everything that shakes
var _backdrop: Control
var _split: SplitArt                               # the two armies' paintings behind the cards
var _tint: ColorRect
var _fx: BattleFx
var _vfx: FxLayer                                 # the powers' own looks, as on the battlefield (decision 0058)
var _speed := 1.0
var _ramp_k := 0.0
var _ramp_base := 1.0
var _ramp := 1.0
var _skip := false
var _in_summary := false
var _closed := false
var _aborted := false
var _title_label: Label
var _round_label: Label
var _big_title: Label
var _banner: Label
var _speed_btn: Button
var _skip_btn: Button
var _footer: HBoxContainer
var _tweens: Array = []
var _view := Vector2(1600, 900)
var _card_scale := 1.0


func setup(b: Dictionary, r: Dictionary, viewer: String) -> void:
	battle = b
	result = r
	viewer_side = viewer
	_speed = remembered_speed
	theme = UIKit.theme()
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	if is_inside_tree():
		_view = get_viewport_rect().size

	var bg := ColorRect.new()
	bg.color = Color(0.035, 0.028, 0.022)
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(bg)

	_stage = Control.new()
	_stage.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_stage.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_stage)
	_backdrop = _make_backdrop()
	_stage.add_child(_backdrop)
	_card_scale = _fit_scale()
	for side in ["attacker", "defender"]:
		_build_side(side)
	_tint = ColorRect.new()
	_tint.color = Color(PSY_COLOR, 0.0)
	_tint.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_tint.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_stage.add_child(_tint)
	_fx = BattleFx.new()
	_fx.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_fx.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_stage.add_child(_fx)
	_vfx = FxLayer.new()
	_vfx.sheet_scale = _unit() / 50.0   # the sheets' scales suit a hex of 50 pixels
	_stage.add_child(_vfx)

	_build_header()
	_build_footer()

	var big := String(b.get("title", _default_title()))
	_big_title = _outlined_label(big, _fitting_size(big, 54, 1340.0), UIKit.PARCHMENT)
	_big_title.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	_big_title.position = Vector2(-700, -50)
	_big_title.size = Vector2(1400, 100)
	_big_title.modulate.a = 0.0
	add_child(_big_title)

	_banner = _outlined_label("", 84, UIKit.GOLD)
	_banner.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	_banner.position = Vector2(-500, -70)
	_banner.size = Vector2(1000, 140)
	_banner.modulate.a = 0.0
	add_child(_banner)

	_plan_ramp()


func _default_title() -> String:
	return {"lair": "Assault on the lair", "siege": "Siege of the stronghold"}.get(String(battle.get("context", "field")), "Battle in the field")


## The largest font size, from `size` down, at which `text` in the display font is no
## wider than `width`. The full names of two campaign heroes make a long title.
func _fitting_size(text: String, size: int, width: float, font: Font = null) -> int:
	if font == null:
		font = UIKit.display_font()
	while size > 14 and font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x > width:
		size -= 1
	return size


func _outlined_label(text: String, size: int, col: Color, font: Font = null) -> Label:
	var l := UIKit.label(text, size, col)
	l.add_theme_font_override("font", font if font != null else UIKit.display_font())
	l.add_theme_constant_override("outline_size", maxi(6, size / 6))
	l.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.92))
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l


## Backdrop by context, and for lairs by lair type: screens/battle_lair_<type>,
## then screens/battle_<context>, then screens/battle_field, else a drawn ember field.
func _make_backdrop() -> Control:
	var ctx := String(battle.get("context", "field"))
	var art: Texture2D = null
	if battle.has("lair_type"):
		art = Art.tex("screens", "battle_lair_" + String(battle["lair_type"]))
	if art == null:
		art = Art.tex("screens", "battle_" + ctx)
	if art == null:
		art = Art.tex("screens", "battle_field")
	var holder := Control.new()
	holder.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	# Until a backdrop is painted for it, the land composed from the paintings, as on the
	# battlefield (decision 0027), darkened so the cards stand out.
	var layered: BattleBackdrop = null
	if art == null or not art.resource_path.begins_with("res://assets/art/"):
		var land := _faction_of("defender")
		if land == "" or int(battle["defender"].get("player", -1)) < 0:
			land = _faction_of("attacker") if ctx != "siege" else land
		var code: String = {"siege": "=", "lair": "r"}.get(ctx, ".")
		layered = BattleBackdrop.make(battle, code, land, _view)
	if layered != null:
		layered.self_modulate = Color(0.8, 0.76, 0.72)
		layered.far.modulate = Color(0.8, 0.76, 0.72)
		layered.ground.modulate = Color(0.72, 0.68, 0.64)
		holder.add_child(layered)
	elif art != null:
		var tr := Art.rect(art, Vector2.ZERO)
		tr.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
		tr.modulate = Color(0.78, 0.74, 0.7)
		tr.mouse_filter = Control.MOUSE_FILTER_IGNORE
		holder.add_child(tr)
	else:
		var glow := EmberGround.new()
		glow.context = ctx
		glow.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		glow.mouse_filter = Control.MOUSE_FILTER_IGNORE
		holder.add_child(glow)
	# Each army's painting on its own side, darkened so the cards stand out; they sweep
	# in when battle is joined.
	var left := SplitArt.side_art(battle, "attacker", _faction_of("attacker"))
	var right := SplitArt.side_art(battle, "defender", _faction_of("defender"))
	if left != null and right != null:
		_split = SplitArt.new()
		_split.left_tex = left
		_split.right_tex = right
		_split.light = 0.5
		_split.backing = 0.0
		_split.k = 0.0
		holder.add_child(_split)
		holder.add_child(UIKit.ember_layer(40))
	holder.modulate.a = 0.0
	return holder


func _build_header() -> void:
	var top := Panel.new()
	top.add_theme_stylebox_override("panel", UIKit.piece("bar_top"))
	top.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	top.offset_left = 0
	top.offset_right = 0
	top.offset_bottom = HEADER_H
	add_child(top)
	var row := UIKit.hbox(16)
	row.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	row.offset_left = 90
	row.offset_right = -90
	row.offset_top = 4
	row.offset_bottom = -10
	top.add_child(row)
	row.add_child(_side_title("attacker"))
	var mid := UIKit.vbox(0)
	mid.alignment = BoxContainer.ALIGNMENT_CENTER
	mid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var title := String(battle.get("title", _default_title()))
	var title_w := _view.x - 2.0 * (90.0 + SIDE_TITLE_W + 16.0)
	_title_label = UIKit.outline(UIKit.label(title, _fitting_size(title, 22, title_w, UIKit.display_spaced(1)), UIKit.GOLD), 4)
	_title_label.add_theme_font_override("font", UIKit.display_spaced(1))
	_title_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_title_label.clip_text = true
	mid.add_child(_title_label)
	_round_label = UIKit.outline(UIKit.caps("", 15, UIKit.PARCHMENT), 4)
	_round_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	mid.add_child(_round_label)
	row.add_child(mid)
	row.add_child(_side_title("defender"))
	# Each side's medallion over its end of the bar.
	for side in ["attacker", "defender"]:
		var fid := _faction_of(side)
		if fid == "" or not GameData.factions.has(fid):
			continue
		var med := UIKit.medallion(Art.emblem(fid), 70)
		top.add_child(med)
		med.size = Vector2(70, 70)
		if side == "attacker":
			med.position = Vector2(8, 3)
		else:
			med.anchor_left = 1.0
			med.anchor_right = 1.0
			med.offset_left = -78.0
			med.offset_right = -8.0
			med.offset_top = 3.0
			med.offset_bottom = 73.0


func _build_footer() -> void:
	_footer = UIKit.hbox(12)
	_footer.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
	_footer.position = Vector2(-200, -64)
	_footer.size = Vector2(400, 48)
	_footer.alignment = BoxContainer.ALIGNMENT_CENTER
	add_child(_footer)
	_speed_btn = UIKit.button("Speed %d×" % int(_speed), _cycle_speed)
	_speed_btn.focus_mode = Control.FOCUS_NONE
	_footer.add_child(_speed_btn)
	_skip_btn = UIKit.button("Skip  [Space]", func(): _skip_now())
	_skip_btn.focus_mode = Control.FOCUS_NONE
	_footer.add_child(_skip_btn)


## "Attacker" over the side's name in its colour; the defender's reads from the right.
func _side_title(side: String) -> Control:
	var b: Dictionary = battle[side]
	var v := UIKit.vbox(0)
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	v.custom_minimum_size.x = SIDE_TITLE_W
	var role := UIKit.outline(UIKit.caps("Attacker" if side == "attacker" else "Defender", 13, UIKit.DIM), 3)
	v.add_child(role)
	var fid := _faction_of(side)
	var who := String(b.get("name", "Neutral guards"))  # a side that is no player may have a name of its own
	if int(b["player"]) >= 0 and fid != "":
		who = GameData.factions[fid]["name"]
	var named := fid != "" and GameData.factions.has(fid) and int(b["player"]) >= 0
	var l := UIKit.label(who, 18, UIKit.faction_text(fid) if named else UIKit.PARCHMENT)
	l.add_theme_font_override("font", UIKit.display_spaced(1))
	l.clip_text = true
	l.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	v.add_child(l)
	if side == "defender":
		role.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	return v


func _faction_of(side: String) -> String:
	var b: Dictionary = battle[side]
	if b["hero"] != null:
		return String(GameData.hero_classes[b["hero"]["class_id"]]["faction"])
	for s in b["stacks"]:
		return String(GameData.unit(s["unit"])["faction"])
	return ""


# --- Layout --------------------------------------------------------------------

func _cols(n: int) -> int:
	return 1 if n <= 3 else (2 if n <= 8 else 3)


## One card scale for both sides: the largest that fits each side's columns into the
## window's height and its half of the width.
func _fit_scale() -> float:
	var sc := 1.0
	for side in ["attacker", "defender"]:
		var b: Dictionary = battle[side]
		var n: int = b["stacks"].size() + (1 if b["hero"] != null else 0)
		if n == 0:
			continue
		var cols := _cols(n)
		var per_col := int(ceil(float(n) / cols))
		var avail_h := _view.y - HEADER_H - FOOTER_H - 20.0
		sc = minf(sc, avail_h / (per_col * (CARD.y + 16.0)))
		sc = minf(sc, (_view.x * 0.33 - 24.0) / (cols * (CARD.x + 26.0)))
	return maxf(sc, 0.3)


## Cards in one or more columns per side, scaled to fit the real window.
func _build_side(side: String) -> void:
	var b: Dictionary = battle[side]
	var slots: Array = []
	if b["hero"] != null:
		slots.append(-1)
	for i in b["stacks"].size():
		slots.append(i)
	var n := slots.size()
	if n == 0:
		return
	# One column for up to three cards, two after that (three past eight), so cards
	# stay at full size until five or more need the height.
	var cols := _cols(n)
	var per_col := int(ceil(float(n) / cols))
	var avail_h := _view.y - HEADER_H - FOOTER_H - 20.0
	var cell_h := CARD.y + 16.0
	var cs := CARD * _card_scale
	var ch := cell_h * _card_scale
	var gap_x := 26.0 * _card_scale
	# Lines stand a fifth of the way in from each edge, front column facing the enemy.
	var front_x := _view.x * 0.33
	for k in n:
		var slot: int = slots[k]
		var col := k / per_col
		var row := k % per_col
		var in_col := mini(per_col, n - col * per_col)
		var y0 := HEADER_H + 10.0 + (avail_h - in_col * ch) / 2.0
		# col 0 = front (heroes lead from the front), col 1 = behind it
		var x: float
		if side == "attacker":
			x = front_x - cs.x - col * (cs.x + gap_x)
		else:
			x = _view.x - front_x + col * (cs.x + gap_x)
		var pos := Vector2(x, y0 + row * ch)
		_cards[side][slot] = _make_card(side, slot, pos)


func _make_card(side: String, slot: int, pos: Vector2) -> Dictionary:
	var b: Dictionary = battle[side]
	var root := Control.new()
	root.position = pos
	root.size = CARD
	root.scale = Vector2(_card_scale, _card_scale)
	root.pivot_offset = CARD / 2
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_stage.add_child(root)
	# Dark ground with a shadow; the forged frame (gilt for the hero) goes on top below.
	var frame := Panel.new()
	frame.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var sb := StyleBoxFlat.new()
	sb.bg_color = UIKit.INK
	sb.shadow_color = Color(0, 0, 0, 0.6)
	sb.shadow_size = 8
	frame.add_theme_stylebox_override("panel", sb)
	frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(frame)
	var name: String
	var count: int
	var tex: Texture2D
	var unit_id := ""
	if slot == -1:
		name = String(b["hero"]["name"])
		count = 1
		tex = Art.hero_of(b["hero"])
	else:
		var s: Dictionary = b["stacks"][slot]
		unit_id = String(s["unit"])
		name = String(GameData.unit(unit_id)["name"])
		count = int(s["count"])
		tex = Art.unit(unit_id)
	var pic_size := Vector2(CARD.x - 10, CARD.y - 50)
	if tex != null:
		var pic := Art.rect(tex, pic_size)
		pic.position = Vector2(5, 5)
		pic.size = pic_size
		pic.mouse_filter = Control.MOUSE_FILTER_IGNORE
		if side == "defender":
			pic.flip_h = true
		root.add_child(pic)
	else:
		var init := UIKit.label(_initials(name), 40, Color(UIKit.GOLD, 0.55))
		init.add_theme_font_override("font", UIKit.display_font())
		init.position = Vector2(5, 5)
		init.size = pic_size
		init.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		init.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		root.add_child(init)
	# Name strip and count sit below the picture, in their own rows.
	var strip := ColorRect.new()
	strip.color = Color(0, 0, 0, 0.55)
	strip.position = Vector2(5, CARD.y - 45)
	strip.size = Vector2(CARD.x - 10, 40)
	strip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(strip)
	var nl := UIKit.label(name, 16, UIKit.PARCHMENT)
	nl.clip_text = true
	nl.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	nl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	root.add_child(nl)
	nl.position = Vector2(10, CARD.y - 43)
	nl.size = Vector2(CARD.x - 20, 22)
	var bar_bg := ColorRect.new()
	bar_bg.color = Color(0, 0, 0, 0.8)
	bar_bg.position = Vector2(10, CARD.y - 18)
	bar_bg.size = Vector2(CARD.x - 20, 8)
	root.add_child(bar_bg)
	var bar := ColorRect.new()
	if viewer_side == "neutral":
		var fid := _faction_of(side)
		bar.color = GameData.faction_color(fid).lightened(0.25) if fid != "" else UIKit.DIM
	else:
		bar.color = UIKit.GOOD if side == viewer_side else UIKit.BAD
	bar.position = bar_bg.position
	bar.size = bar_bg.size
	root.add_child(bar)
	root.add_child(UIKit.overlay_frame("frame_portrait" if slot == -1 else "frame_unit"))
	var cl := UIKit.label(str(count) if slot != -1 else "Hero", 30, Color.WHITE)
	cl.add_theme_font_override("font", UIKit.caps_font(0))
	cl.add_theme_constant_override("outline_size", 7)
	cl.add_theme_color_override("font_outline_color", Color.BLACK)
	cl.position = Vector2(CARD.x - 104, CARD.y - 86)
	cl.size = Vector2(92, 38)
	cl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	root.add_child(cl)
	var glow := ColorRect.new()
	glow.color = Color(1.0, 0.8, 0.4, 0.0)
	glow.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	glow.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(glow)
	return {
		"root": root, "home": pos, "count": count, "start": maxi(count, 1), "hp_frac": 1.0,
		"bar": bar, "bar_w": bar_bg.size.x, "count_label": cl, "glow": glow, "slot": slot,
		"side": side, "unit": unit_id, "lanes": [], "name": name,
	}


func _initials(name: String) -> String:
	var parts := name.split(" ", false)
	var s := ""
	for p in parts.slice(0, 2):
		s += p.substr(0, 1)
	return s


func _center(c: Dictionary) -> Vector2:
	return Vector2(c["home"]) + CARD * _card_scale / 2.0


## The quick battle's measure for effects made for the battlefield: what a hex is there.
func _unit() -> float:
	return CARD.y * _card_scale * 0.42


func _card_key(c: Dictionary) -> String:
	return "%s:%d" % [String(c.get("side", "")), int(c["slot"])]


## Sends harm from card `a` to card `t` the way `way` says (FxLayer.deliver). Returns when it lands.
func _send(way: String, a: Dictionary, t: Dictionary, col: Color, fly := "", delay := 0.0, pillar := false) -> float:
	if _skip:
		return 0.0
	var from := _center(a)
	var to := _center(t)
	var u := _unit()
	if way == "" or way == "orb":
		if not FxSheet.has(fly):
			return 0.0
		var dur := clampf(from.distance_to(to) / (15.0 * u), 0.12, 0.7)
		_vfx.sheet(fly, from, {"to": to, "hold": dur, "delay": delay, "trail": col})
		return dur + delay
	return _vfx.deliver(way, from, to, col, {"unit": u, "fly": fly, "delay": delay, "pillar": pillar, "top": 0.0,
		"foot_from": from + Vector2(0, u * 0.9), "foot_to": to + Vector2(0, u * 0.9), "head": from + Vector2(0, -u * 0.5)})


## A power crosses from the caster's card to its targets as its kind does on the battlefield
## (FxRecipes.REACH): one enemy its own way, a thread of light to a friend, lightning down a chain,
## a beam along a line, a storm from above, a wave over the own ranks. Returns {card key: seconds
## until it lands there}.
func _power_cross(a: Dictionary, look: Dictionary, targets: Array, col: Color) -> Dictionary:
	var when := {}
	var cards: Array = []
	for t in targets:
		var c = _card(t["side"], t["slot"])
		if c != null:
			cards.append(c)
	var rs := String(look["reach_sfx"])
	if rs != "" and Audio.has_sfx(rs):
		Audio.sfx(rs, -6.0)
	var u := _unit()
	var from := _center(a)
	var i := 0
	var prev := from
	for c in cards:
		var to := _center(c)
		var d := 0.0
		match String(look["reach"]):
			"bolt":
				d = _send(String(look["way"]), a, c, col, String(look["fly"]), 0.06 * i) if c != a else 0.0
			"touch":
				if c != a:
					_vfx.beam(from, to, col.lightened(0.15), u * 0.09, 0.6)
				d = 0.14
			"chain":
				d = 0.04 + 0.15 * i
				_vfx.lightning(prev, to, col.lightened(0.35), 0.34, 2.6, d)
				_vfx.sheet(FxRecipes.REACH_SHEET["chain"], to, {"size": 0.55, "delay": d + 0.02, "tint": col.lightened(0.4)})
				prev = to
			"line":
				if i == 0:
					_vfx.beam(from, _center(cards[-1]), col.lightened(0.1), u * 0.24, 0.75)
				d = 0.06 + 0.1 * i
			"area", "storm":
				d = 0.1 + 0.09 * i
				if String(look["land"]) in ["blast", "stun", "burn"]:
					_vfx.lightning(Vector2(to.x + randf_range(-0.3, 0.3) * u, 0.0), to, col.lightened(0.45), 0.3, 2.2, d)
				else:
					_vfx.ground_ring(to + Vector2(0, u * 0.9), col.darkened(0.1), u * 1.1, 0.7, 3.0)
			"self":
				_vfx.aura(from, col, 1.3, _dt(0.7))
				d = 0.2
			_:
				if i == 0:
					_vfx.ground_ring(from + Vector2(0, u * 0.9), col.lightened(0.2), u * 4.0, 0.6, 3.0)
				d = 0.08 + 0.06 * i
		when[_card_key(c)] = d
		i += 1
	return when


# --- Input and speed -------------------------------------------------------------

func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		if _in_summary:
			_close()
		else:
			_skip_now()
		accept_event()


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		if event.keycode in [KEY_SPACE, KEY_ESCAPE, KEY_ENTER, KEY_KP_ENTER]:
			if _in_summary:
				_close()
			else:
				_skip_now()
			get_viewport().set_input_as_handled()


func _skip_now() -> void:
	if _skip:
		return
	_skip = true
	for tw in _tweens:
		if tw != null and tw.is_valid():
			tw.kill()
	_tweens.clear()
	_stage.position = Vector2.ZERO
	_tint.color.a = 0.0
	_big_title.modulate.a = 0.0
	_backdrop.modulate.a = 1.0
	if _split != null:
		_split.k = 1.0
		_split.seam = 0.3
	for side in _cards:
		for slot in _cards[side]:
			var c: Dictionary = _cards[side][slot]
			var root: Control = c["root"]
			root.position = c["home"]
			(c["glow"] as ColorRect).color.a = 0.0


func _cycle_speed() -> void:
	_speed = {1.0: 2.0, 2.0: 4.0, 4.0: 1.0}.get(_speed, 1.0)
	remembered_speed = _speed
	_speed_btn.text = "Speed %d×" % int(_speed)


func _tw() -> Tween:
	var tw := create_tween()
	_tweens.append(tw)
	if _tweens.size() > 64:
		_tweens = _tweens.filter(func(t): return t != null and t.is_valid())
	return tw


## Seconds at 1x -> real seconds now.
func _dt(sec: float) -> float:
	return sec / (_speed * _ramp * time_scale)


func _wait(sec: float) -> void:
	if _skip or sec <= 0.0:
		return
	await get_tree().create_timer(_dt(sec)).timeout


## Long fights ramp up round by round: round n runs at
## min(MAX_RAMP, base * (1 + k * (n - 1))), with k picked so the whole fight takes
## about TARGET_SECONDS at 1x. Short fights keep k = 0 and play at full length.
func _plan_ramp() -> void:
	var per_round: Array = [0.0]
	for e in result.get("events", []):
		match e["t"]:
			"round":
				per_round.append(ROUND_PAUSE)
			"hit", "back", "psy":
				per_round[-1] += _blow_cost(e)
			"heal", "tick":
				per_round[-1] += HEAL_TIME
			"power":
				per_round[-1] += POWER_CALL + POWER_TIME
	var fixed := FACE_OFF + END_HOLD + float(per_round[0])
	var first: float = per_round[1] if per_round.size() > 1 else 0.0
	_ramp_base = maxf(1.0, first / (TARGET_SECONDS * 0.4))
	var total := func(k: float) -> float:
		var t := fixed
		for n in range(1, per_round.size()):
			t += float(per_round[n]) / minf(MAX_RAMP, _ramp_base * (1.0 + k * (n - 1)))
		return t
	if total.call(0.0) <= TARGET_SECONDS:
		_ramp_k = 0.0
		return
	var lo := 0.0
	var hi := 8.0
	for _i in 24:
		var mid := (lo + hi) / 2.0
		if total.call(mid) > TARGET_SECONDS:
			lo = mid
		else:
			hi = mid
	_ramp_k = hi


func _blow_cost(e: Dictionary) -> float:
	var t := WIND_UP + RESULT
	match String(e["t"]):
		"psy":
			t += DELIVERY_PSY
		_:
			t += DELIVERY_RANGED if e.get("ranged", false) else DELIVERY_MELEE * 2.0
	if String(e["t"]) == "back":
		t *= BACK_SCALE
	if e.get("last", false):
		t *= LAST_BLOW_SCALE
	return t


## Seconds at 1x the whole scene should take with the current pacing (for tests).
func planned_seconds() -> float:
	var t := FACE_OFF + END_HOLD
	var n := 0
	for e in result.get("events", []):
		var m := minf(MAX_RAMP, _ramp_base * (1.0 + _ramp_k * maxi(n - 1, 0)))
		match e["t"]:
			"round":
				n += 1
				m = minf(MAX_RAMP, _ramp_base * (1.0 + _ramp_k * (n - 1)))
				t += ROUND_PAUSE / m
			"hit", "back", "psy":
				t += _blow_cost(e) / m
			"heal", "tick":
				t += HEAL_TIME / m
			"power":
				t += (POWER_CALL + POWER_TIME) / m
	return t


# --- Playback ------------------------------------------------------------------------

## Plays the three beats, waits for Continue, then emits `done`. Await it.
func play() -> void:
	await _face_off()
	var round_n := 0
	for e in result.get("events", []):
		if _skip:
			break
		match e["t"]:
			"round":
				round_n = int(e["n"])
				_ramp = minf(MAX_RAMP, _ramp_base * (1.0 + _ramp_k * (round_n - 1)))
				_round_label.text = "Round %d" % round_n
				await _wait(ROUND_PAUSE)
			"hit", "back", "psy":
				await _blow(e)
			"heal":
				await _heal(e)
			"tick":
				await _tick(e)
			"stunned":
				var sc = _card(e["side"], e["slot"])
				if sc != null:
					_number(sc, "Stunned", CURSE_COLOR.lightened(0.3))
					_pulse(sc, CURSE_COLOR)
			"power":
				await _power(e)
	_ramp = 1.0
	if not _aborted:
		_apply_final()
		await _outcome()
	if not _aborted:
		await _summary()
	done.emit()


func _face_off() -> void:
	Audio.music("battle")
	Audio.sfx("battle_horn")
	Audio.sfx("battle_start", -4.0)
	_round_label.text = "Battle is joined"
	var tw := _tw()
	tw.tween_property(_backdrop, "modulate:a", 1.0, _dt(0.5))
	if _split != null:
		var sweep := _tw()
		sweep.tween_property(_split, "k", 1.0, _dt(0.6)).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		sweep.tween_property(_split, "seam", 0.9, _dt(0.08))
		sweep.tween_property(_split, "seam", 0.3, _dt(0.5))
	var k := 0
	for side in ["attacker", "defender"]:
		for slot in _cards[side]:
			var c: Dictionary = _cards[side][slot]
			var root: Control = c["root"]
			var off := Vector2(-_view.x * 0.35 if side == "attacker" else _view.x * 0.35, 0)
			root.position = Vector2(c["home"]) + off
			root.modulate.a = 0.0
			var t2 := _tw()
			t2.tween_interval(_dt(0.15 + 0.05 * (k % 5)))
			t2.tween_property(root, "position", c["home"], _dt(0.6)).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
			t2.parallel().tween_property(root, "modulate:a", 1.0, _dt(0.4))
			k += 1
	var tt := _tw()
	tt.tween_property(_big_title, "modulate:a", 1.0, _dt(0.35))
	tt.tween_interval(_dt(0.55))
	tt.tween_property(_big_title, "modulate:a", 0.0, _dt(0.35))
	await _wait(FACE_OFF)


func _blow(e: Dictionary) -> void:
	var a = _card(e["side"], e["from"])
	var t = _card(e["to_side"], e["to"])
	if a == null or t == null:
		return
	var kind := String(e["t"])
	var is_back := kind == "back"
	var is_last: bool = e.get("last", false)
	var scale := (BACK_SCALE if is_back else 1.0) * (LAST_BLOW_SCALE if is_last else 1.0)
	var ranged: bool = e.get("ranged", false)
	var from_c := _center(a)
	var to_c := _center(t)
	# The free warp blast goes as its caster's family does (decision 0058): colour, way and sound.
	var psy_look := FxRecipes.warp_blast(_faction_of(String(e["side"]))) if kind == "psy" else {}
	var col: Color = psy_look["color"] if kind == "psy" else (BACK_COLOR if is_back else _tracer_color(a))

	# Wind-up: the acting card lifts and glows.
	var root: Control = a["root"]
	var glow: ColorRect = a["glow"]
	var lift := _tw()
	lift.tween_property(root, "position", Vector2(a["home"]) + Vector2(0, -8), _dt(WIND_UP * scale))
	lift.parallel().tween_property(glow, "color:a", 0.22 if not is_back else 0.12, _dt(WIND_UP * scale))
	if is_back:
		glow.color = Color(BACK_COLOR, glow.color.a)
	else:
		glow.color = Color(1.0, 0.8, 0.4, glow.color.a)
	await _wait(WIND_UP * scale)
	if _skip:
		return

	# Delivery.
	if kind == "psy":
		var snd := String(psy_look["sfx"])
		Audio.sfx(snd if Audio.has_sfx(snd) else "warp_blast")
		_vfx.time_scale = _speed * _ramp * time_scale
		var fly := _send(String(psy_look["way"]), a, t, col, String(psy_look["fly"]), 0.0, true)
		if fly <= 0.0:
			_fx.bolt(from_c, to_c, col, _dt(DELIVERY_PSY * scale * 1.2))
		var tint := _tw()
		_tint.color = Color(col, 0.0)
		tint.tween_property(_tint, "color:a", 0.16, _dt(DELIVERY_PSY * scale * 0.4))
		tint.tween_property(_tint, "color:a", 0.0, _dt(DELIVERY_PSY * scale))
		await _wait(maxf(DELIVERY_PSY * scale, fly))
		if not _skip:
			_vfx.sheet(String(psy_look["hit"]), to_c, {"size": 1.1})
	elif ranged:
		Audio.sfx(_attack_sound(a), -3.0 if is_back else 0.0)
		_fx.tracer(from_c, to_c, col, _dt(DELIVERY_RANGED * scale * 1.4), 2.0 if is_back else 3.5)
		await _wait(DELIVERY_RANGED * scale)
	else:
		var dir: Vector2 = (to_c - from_c).normalized()
		var reach := minf(150.0, from_c.distance_to(to_c) * 0.4) * (0.6 if is_back else 1.0)
		var lunge := _tw()
		lunge.tween_property(root, "position", Vector2(a["home"]) + dir * reach, _dt(DELIVERY_MELEE * scale)).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		if a["unit"] in WALKERS:
			Audio.sfx("stomp", -2.0)
		Audio.sfx(_attack_sound(a), -3.0 if is_back else 0.0)
		await _wait(DELIVERY_MELEE * scale)
		var back := _tw()
		back.tween_property(root, "position", a["home"], _dt(DELIVERY_MELEE * scale)).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN_OUT)
	if _skip:
		return
	var settle := _tw()
	settle.tween_property(glow, "color:a", 0.0, _dt(0.2))
	if ranged or kind == "psy":
		settle.parallel().tween_property(root, "position", a["home"], _dt(0.12))

	# Impact.
	var hp_max := maxf(1.0, float(e.get("hp_max", 1)))
	var before: float = t["hp_frac"]
	var after := clampf(float(e.get("hp", 0)) / hp_max, 0.0, 1.0)
	var share := clampf(before - after, 0.0, 1.0)
	var big := share >= BIG_HIT or int(e["left"]) <= 0
	_fx.sparks(to_c + Vector2(randf_range(-24, 24), randf_range(-30, 16)) * _card_scale, col)
	Audio.sfx("hit_flesh", -8.0 if is_back else -5.0)
	_flash(t, col)
	if big:
		_screen_shake(SHAKE_MAX * clampf(share * 2.0, 0.35, 1.0))
		await _wait(HITSTOP)
	_shake_card(t, 3.0 + 6.0 * share)

	# Result: number in its lane, count ticks down, bar drops.
	var label := "-%d" % int(e["dmg"])
	if int(e["slain"]) > 0 and t["slot"] != -1:
		label += "  (%d slain)" % int(e["slain"])
	_number(t, label, BACK_COLOR if is_back else HIT_COLOR)
	_set_hp(t, after)
	_set_count(t, int(e["left"]))
	if int(e["left"]) <= 0:
		Audio.sfx("death_hero" if t["slot"] == -1 else ("death_big" if _is_big(t) else "death"))
	await _wait(RESULT * scale)
	if int(e["left"]) <= 0 and t["slot"] == -1 and not _skip:
		_round_label.text = "%s has fallen!" % String(t["name"])
		await _wait(HERO_FALL_PAUSE)


func _card(side: String, slot) -> Variant:
	return _cards[side].get(int(slot))


func _is_big(c: Dictionary) -> bool:
	return c["unit"] != "" and int(GameData.unit(c["unit"])["tier"]) >= 4


func _attack_sound(c: Dictionary) -> String:
	if c["slot"] == -1:
		var cls: String = battle[c["side"]]["hero"]["class_id"]
		return String(GameData.hero_classes[cls].get("sfx", "chainsword"))
	return String(GameData.unit(c["unit"]).get("sfx", "bolter" if GameData.unit(c["unit"])["ranged"] else "blade"))


func _tracer_color(c: Dictionary) -> Color:
	match _attack_sound(c):
		"flamer", "burna":
			return Color(1.0, 0.55, 0.1)
		"gauss":
			return Color(0.4, 1.0, 0.5)
		"lascannon", "plasma", "lasgun":
			return Color(0.6, 0.85, 1.0)
	return Color(1.0, 0.82, 0.42)


func _flash(c: Dictionary, col: Color) -> void:
	var root: Control = c["root"]
	var dead: bool = c["count"] <= 0
	root.modulate = Color(1.0 + col.r * 0.8, 0.6 + col.g * 0.5, 0.5 + col.b * 0.5)
	var tw := _tw()
	tw.tween_property(root, "modulate", _rest_modulate(c) if not dead else root.modulate, _dt(0.25))


func _rest_modulate(c: Dictionary) -> Color:
	return Color.WHITE if c["count"] > 0 else Color(0.38, 0.33, 0.32, 0.6)


func _shake_card(c: Dictionary, amount: float) -> void:
	var root: Control = c["root"]
	var home: Vector2 = c["home"]
	var tw := _tw()
	for i in 3:
		tw.tween_property(root, "position", home + Vector2(randf_range(-amount, amount), randf_range(-amount, amount) * 0.5), _dt(0.035))
	tw.tween_property(root, "position", home + (Vector2(0, 14) if c["count"] <= 0 else Vector2.ZERO), _dt(0.06))


func _screen_shake(amount: float) -> void:
	var tw := _tw()
	for i in 4:
		var f := 1.0 - i / 4.0
		tw.tween_property(_stage, "position", Vector2(randf_range(-amount, amount), randf_range(-amount, amount)) * f, _dt(0.03))
	tw.tween_property(_stage, "position", Vector2.ZERO, _dt(0.04))


## Floating number in the first free lane above the card, never over its name or count.
func _number(c: Dictionary, text: String, col: Color) -> void:
	var now := Time.get_ticks_msec() / 1000.0
	var life := maxf(0.5, _dt(1.1))
	var lanes: Array = c["lanes"]
	var lane := 0
	while lane < lanes.size() and float(lanes[lane]) > now:
		lane += 1
	if lane >= LANES:
		# Every lane busy: take the one that frees first.
		lane = 0
		for i in lanes.size():
			if float(lanes[i]) < float(lanes[lane]):
				lane = i
	while lanes.size() <= lane:
		lanes.append(0.0)
	lanes[lane] = now + life * 0.7
	# Numbers float up from the top edge of their own card, lanes stacked upward, so
	# they never cross another card's picture.
	var cs := CARD * _card_scale
	var top := Vector2(c["home"]) + Vector2(cs.x / 2.0, -6.0 - lane * LANE_H)
	_fx.float_text(top, text, col, life, 22 if lane == 0 else 19, HORIZONTAL_ALIGNMENT_CENTER, 26.0)


func _set_hp(c: Dictionary, frac: float) -> void:
	c["hp_frac"] = frac
	var bar: ColorRect = c["bar"]
	var tw := _tw()
	tw.tween_property(bar, "size:x", c["bar_w"] * frac, _dt(0.25)).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)


func _set_count(c: Dictionary, n: int) -> void:
	var old: int = c["count"]
	c["count"] = n
	var lbl: Label = c["count_label"]
	if c["slot"] == -1:
		lbl.text = "Hero" if n > 0 else "Fallen"
	elif old != n and not _skip:
		var tw := _tw()
		tw.tween_method(func(v: float): lbl.text = str(int(round(v))), float(old), float(n), _dt(0.25))
	else:
		lbl.text = str(n)
	if n <= 0 and old > 0:
		c["hp_frac"] = 0.0
		var bar: ColorRect = c["bar"]
		bar.size.x = 0.0
		var root: Control = c["root"]
		var tw2 := _tw()
		tw2.tween_property(root, "modulate", _rest_modulate(c), _dt(0.35))
		tw2.parallel().tween_property(root, "rotation", deg_to_rad(-7.0 if c["side"] == "attacker" else 7.0), _dt(0.35))
	elif n > 0 and old <= 0:
		var root2: Control = c["root"]
		root2.rotation = 0.0
		root2.modulate = Color.WHITE


func _heal(e: Dictionary) -> void:
	Audio.sfx("heal")
	var hp: Dictionary = e.get("hp", {})
	var hp_max: Dictionary = e.get("hp_max", {})
	for slot in e["left"]:
		var c = _card(e["side"], slot)
		if c == null:
			continue
		var n := int(e["left"][slot])
		var gained := n - int(c["count"])
		# The bar follows the health the resolver reports. A hero, or a stack that regains
		# no whole model, heals too. Replays saved before the event carried health fall
		# back to the count.
		var before: float = c["hp_frac"]
		var frac := before
		if hp.has(slot):
			frac = clampf(float(hp[slot]) / maxf(1.0, float(hp_max.get(slot, 1))), 0.0, 1.0)
		elif gained != 0:
			frac = maxf(before, float(n) / float(c["start"]))
		if gained == 0 and frac <= before + 0.001:
			continue
		if gained > 0:
			_number(c, "+%d" % gained, HEAL_COLOR)
		(c["glow"] as ColorRect).color = Color(HEAL_COLOR, 0.3)
		var tw := _tw()
		tw.tween_property(c["glow"], "color:a", 0.0, _dt(HEAL_TIME))
		if gained != 0:
			_set_count(c, n)
		_set_hp(c, frac)
	await _wait(HEAL_TIME)


## A hero's power (see Powers.apply): the caster lifts, the power's name rises over the card, then
## it crosses to its targets and lands on them the way its kind does on the battlefield
## (FxRecipes.power, decision 0058): its family's colour, its way across, its landing and its sounds.
## Until then every blast here was one violet bolt.
func _power(e: Dictionary) -> void:
	var a = _card(e["side"], e["from"])
	if a == null:
		return
	var kind := String(e["kind"])
	var look := FxRecipes.power(String(e["power"]), kind)
	var col: Color = HEAL_COLOR if kind == "heal" else look["color"]
	var disc: Dictionary = GameData.disciplines.get(String(GameData.powers.get(e["power"], {}).get("discipline", "")), {})
	var psychic: bool = disc.get("psychic", false)
	_round_label.text = "%s: %s" % [String(a["name"]), String(e["name"])]
	var root: Control = a["root"]
	var glow: ColorRect = a["glow"]
	glow.color = Color(col, glow.color.a)
	var lift := _tw()
	lift.tween_property(root, "position", Vector2(a["home"]) + Vector2(0, -10), _dt(POWER_CALL * 0.5))
	lift.parallel().tween_property(glow, "color:a", 0.3, _dt(POWER_CALL * 0.5))
	var cs := CARD * _card_scale
	_fx.float_text(Vector2(a["home"]) + Vector2(cs.x / 2.0, -10.0 - LANE_H), String(e["name"]), col.lightened(0.25), maxf(0.7, _dt(1.3)), 24, HORIZONTAL_ALIGNMENT_CENTER, 14.0)
	_vfx.time_scale = _speed * _ramp * time_scale
	_vfx.sheet(String(look["cast"]), _center(a), {"size": 0.8})
	Audio.sfx(String(look["cast_sfx"]), -5.0)
	await _wait(POWER_CALL)
	if _skip:
		return
	if psychic or kind == "blast":
		var tint := _tw()
		_tint.color = Color(col, 0.0)
		tint.tween_property(_tint, "color:a", 0.14, _dt(POWER_TIME * 0.3))
		tint.tween_property(_tint, "color:a", 0.0, _dt(POWER_TIME * 0.7))
	# It crosses as its kind does, and lands when it arrives.
	var when := _power_cross(a, look, e["targets"], col)
	var first := 99.0
	var last := 0.0
	for t in e["targets"]:
		var c = _card(t["side"], t["slot"])
		if c == null:
			continue
		var d := float(when.get(_card_key(c), 0.0))
		first = minf(first, d)
		last = maxf(last, d)
		var name := String(look["hit"])
		if t.get("status", []).has("denied"):
			_vfx.sheet(String(FxRecipes.KIND_FX["deny"]["sheet"]), _center(c), {"size": 0.7, "delay": d, "tint": col.lightened(0.3)})
			continue
		if int(t.get("raised", 0)) > 0 and String(look["raise"]) != "":
			name = String(look["raise"])
		if _vfx.sheet(name, _center(c), {"size": float(look["hit_size"]), "delay": d, "hold": look["hold"], "fade": 0.4, "tint": look["tint"]}) > 0.0 and String(look["then"]) != "":
			_vfx.sheet(String(look["then"]), _center(c), {"size": 0.8, "delay": d + 0.35, "tint": look["then_tint"]})
	if first >= 99.0:
		first = 0.0
	var land := _tw()
	land.tween_interval(maxf(0.001, _dt(first)))
	land.tween_callback(func(): Audio.sfx(String(look["sfx"]), -3.0))
	await _wait(minf(last, 0.9))
	if _skip:
		return
	var fell := ""
	var worst := 0.0
	for t in e["targets"]:
		var c = _card(t["side"], t["slot"])
		if c == null:
			continue
		var frac := clampf(float(t["hp"]) / maxf(1.0, float(t["hp_max"])), 0.0, 1.0)
		var left := int(t["left"])
		match kind:
			"blast":
				_fx.sparks(_center(c), col)
				worst = maxf(worst, float(c["hp_frac"]) - frac)
				_flash(c, col)
				_shake_card(c, 4.0)
				var label := "-%d" % int(t["dmg"])
				if int(t["slain"]) > 0 and c["slot"] != -1:
					label += "  (%d slain)" % int(t["slain"])
				if t.get("status", []).has("denied"):
					label = "Turned aside"
				_number(c, label, col.lightened(0.2))
				_set_hp(c, frac)
				_set_count(c, left)
				if left <= 0:
					Audio.sfx("death_hero" if c["slot"] == -1 else ("death_big" if _is_big(c) else "death"))
					if c["slot"] == -1:
						fell = String(c["name"])
			"heal":
				var gained := left - int(c["count"])
				if gained > 0 and c["slot"] != -1:
					_number(c, "+%d" % gained, HEAL_COLOR)
				_pulse(c, col)
				_set_count(c, left)
				_set_hp(c, frac)
			_:
				_pulse(c, col)
				# A dark pact costs blood: show what its price took.
				if int(t["dmg"]) > 0:
					_number(c, "-%d" % int(t["dmg"]), HIT_COLOR)
					_set_hp(c, frac)
					_set_count(c, left)
	if worst >= BIG_HIT:
		_screen_shake(SHAKE_MAX * clampf(worst * 2.0, 0.35, 1.0))
	if e.has("drained"):
		_number(a, "+%d" % int(e["drained"]), HEAL_COLOR)
		_set_hp(a, clampf(float(e.get("caster_hp", 0)) / maxf(1.0, float(e.get("caster_hp_max", 1))), 0.0, 1.0))
	if e.has("backfire"):
		_number(a, "-%d" % int(e["backfire"]), HIT_COLOR)
		_flash(a, HIT_COLOR)
		_set_hp(a, clampf(float(e.get("caster_hp", 0)) / maxf(1.0, float(e.get("caster_hp_max", 1))), 0.0, 1.0))
	var settle := _tw()
	settle.tween_property(root, "position", a["home"], _dt(0.15))
	settle.parallel().tween_property(glow, "color:a", 0.0, _dt(0.3))
	await _wait(POWER_TIME)
	if fell != "" and not _skip:
		_round_label.text = "%s has fallen!" % fell
		await _wait(HERO_FALL_PAUSE)


## The end of a round's burns, regeneration and prices (Powers.round_end).
func _tick(e: Dictionary) -> void:
	for t in e.get("targets", []):
		var c = _card(t["side"], t["slot"])
		if c == null:
			continue
		var frac := clampf(float(t["hp"]) / maxf(1.0, float(t["hp_max"])), 0.0, 1.0)
		if int(t.get("dmg", 0)) > 0:
			_number(c, "-%d" % int(t["dmg"]), HIT_COLOR)
			_flash(c, HIT_COLOR if String(t.get("why", "")) == "burn" else CURSE_COLOR)
		elif int(t.get("healed", 0)) > 0:
			_number(c, "+%d" % int(t["healed"]), HEAL_COLOR)
			_pulse(c, HEAL_COLOR)
		_set_hp(c, frac)
		_set_count(c, int(t["left"]))
	await _wait(HEAL_TIME)


## A soft glow over a card that fades: a blessing, a curse or mending.
func _pulse(c: Dictionary, col: Color) -> void:
	var g: ColorRect = c["glow"]
	g.color = Color(col, 0.38)
	var tw := _tw()
	tw.tween_property(g, "color:a", 0.0, _dt(POWER_TIME * 1.4))


## Make every card match the result exactly (after a skip, or rounding in bars).
func _apply_final() -> void:
	for side in ["attacker", "defender"]:
		var r: Dictionary = result[side]
		for i in r["stacks"].size():
			var c = _card(side, i)
			if c == null:
				continue
			var n := int(r["stacks"][i]["count"])
			if c["count"] != n:
				_set_count(c, n)
			if n <= 0:
				_set_hp(c, 0.0)
		var hc = _card(side, -1)
		if hc != null and not r["hero_alive"] and hc["count"] > 0:
			_set_count(hc, 0)
	for side in _cards:
		for slot in _cards[side]:
			var c: Dictionary = _cards[side][slot]
			(c["count_label"] as Label).text = ("Hero" if c["count"] > 0 else "Fallen") if c["slot"] == -1 else str(c["count"])
			var root: Control = c["root"]
			root.modulate = _rest_modulate(c)
			root.rotation = 0.0 if c["count"] > 0 else deg_to_rad(-7.0 if side == "attacker" else 7.0)


func _outcome() -> void:
	_skip = false
	_ramp = 1.0
	var won: bool = result["winner"] == viewer_side or viewer_side == "neutral"
	_banner.text = "VICTORY" if won else "DEFEAT"
	if viewer_side == "neutral":
		# Skirmish: nobody's side, so name the winner.
		var wb: Dictionary = battle[result["winner"]]
		var who := String(wb.get("name", ""))
		if who == "":
			var fid := _faction_of(String(result["winner"]))
			who = String(GameData.factions[fid]["name"]) if fid != "" else "The guards"
		_banner.text = "%s triumph" % who
		_banner.add_theme_font_size_override("font_size", 56)
	_banner.add_theme_color_override("font_color", UIKit.GOLD if won else UIKit.BAD)
	Audio.stop_music()
	Audio.sting("win" if won else "lose")
	_banner.pivot_offset = _banner.size / 2
	_banner.scale = Vector2(1.4, 1.4)
	var tw := _tw()
	tw.tween_property(_banner, "modulate:a", 1.0, _dt(0.4))
	tw.parallel().tween_property(_banner, "scale", Vector2.ONE, _dt(0.5)).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	var rounds := int(result["rounds"])
	_round_label.text = "The battle is over after %d round%s" % [rounds, "" if rounds == 1 else "s"]
	await _wait(END_HOLD)


## Third beat: losses under every card and the hero's experience, then Continue.
func _summary() -> void:
	_skip = false
	var tw := _tw()
	tw.tween_property(_banner, "position:y", _banner.position.y - _view.y * 0.28, _dt(0.4)).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tw.parallel().tween_property(_banner, "scale", Vector2(0.7, 0.7), _dt(0.4))
	for side in ["attacker", "defender"]:
		var b: Dictionary = battle[side]
		var r: Dictionary = result[side]
		for slot in _cards[side]:
			var c: Dictionary = _cards[side][slot]
			var text := ""
			var col := UIKit.BAD
			if slot == -1:
				if not r["hero_alive"]:
					text = "Fallen"
				elif result["winner"] == side and int(r["kills_xp"]) > 0:
					text = "+%d XP" % int(r["kills_xp"])
					col = UIKit.GOLD
				else:
					text = "Stands"
					col = UIKit.DIM
			else:
				var lost := int(b["stacks"][slot]["count"]) - int(c["count"])
				if lost > 0:
					text = "%d lost" % lost
				else:
					text = "No losses"
					col = UIKit.GOOD
			# A plate across the top of the card's picture, so it reads as that card's.
			var plate := ColorRect.new()
			plate.color = Color(0, 0, 0, 0.78)
			plate.position = Vector2(5, 12)
			plate.size = Vector2(CARD.x - 10, 34)
			plate.mouse_filter = Control.MOUSE_FILTER_IGNORE
			var l := _outlined_label(text, 18, col, UIKit.caps_font(1))
			l.uppercase = true
			l.clip_text = true
			if slot == -1:
				(c["count_label"] as Label).visible = false
			l.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
			plate.add_child(l)
			var root: Control = c["root"]
			root.add_child(plate)
			root.modulate = Color(1, 1, 1, 1) if c["count"] > 0 else Color(0.7, 0.62, 0.6, 0.85)
			plate.modulate.a = 0.0
			var t2 := _tw()
			t2.tween_property(plate, "modulate:a", 1.0, _dt(0.3))
	_skip_btn.visible = false
	_speed_btn.visible = false
	var cont := UIKit.make_primary(UIKit.button("Continue  [Space]", _close))
	cont.focus_mode = Control.FOCUS_NONE
	cont.custom_minimum_size = Vector2(240, 46)
	_footer.add_child(cont)
	_in_summary = true
	while not _closed:
		await get_tree().process_frame


func _close() -> void:
	_closed = true


## Ends the scene at once with no outcome or summary (the game is being left).
func abort() -> void:
	_aborted = true
	_skip_now()
	_closed = true


## Code-drawn backdrop until painted art exists: ember ground, a fire glow on the
## horizon and drifting embers. Tinted by context.
class EmberGround:
	extends Control
	var context := "field"
	var _embers: Array = []
	var _t := 0.0

	func _ready() -> void:
		var rng := RandomNumberGenerator.new()
		rng.seed = hash(context)
		for i in 70:
			_embers.append({"x": rng.randf(), "y": rng.randf(), "s": rng.randf_range(0.6, 2.2), "v": rng.randf_range(0.02, 0.07), "ph": rng.randf() * TAU})

	func _process(delta: float) -> void:
		_t += delta
		queue_redraw()

	func _draw() -> void:
		var r := get_rect()
		var w := r.size.x
		var h := r.size.y
		var fire: Color = {"lair": Color(0.55, 0.42, 0.12), "siege": Color(0.7, 0.22, 0.08)}.get(context, Color(0.75, 0.33, 0.1))
		# Sky to ground bands, warm near-black.
		for i in 24:
			var f := i / 23.0
			var col := Color(0.09, 0.075, 0.065).lerp(Color(0.045, 0.035, 0.03), absf(f - 0.62) * 1.6)
			draw_rect(Rect2(0, h * i / 24.0, w, h / 24.0 + 1), col)
		# Fire glow low on the horizon.
		for i in 10:
			var rad := w * (0.55 - i * 0.045)
			draw_circle(Vector2(w * 0.5, h * 0.78), rad, Color(fire, 0.035 + i * 0.006))
		# Ground line.
		draw_rect(Rect2(0, h * 0.8, w, h * 0.2), Color(0.03, 0.025, 0.02, 0.85))
		# Embers drifting up and to the right.
		for e in _embers:
			var y := fposmod(float(e["y"]) - _t * float(e["v"]), 1.0)
			var x := fposmod(float(e["x"]) + _t * float(e["v"]) * 0.4 + sin(_t + float(e["ph"])) * 0.004, 1.0)
			var a := 0.35 + 0.35 * sin(_t * 2.0 + float(e["ph"]))
			draw_circle(Vector2(x * w, y * h), float(e["s"]) * 2.5, Color(1.0, 0.5, 0.15, a * 0.15))
			draw_circle(Vector2(x * w, y * h), float(e["s"]), Color(1.0, 0.75, 0.35, a))


## Effects layer: tracers, warp bolts, sparks and floating numbers, drawn in code.
class BattleFx:
	extends Control
	var _items: Array = []

	func tracer(a: Vector2, b: Vector2, col: Color, dur: float, width := 3.0) -> void:
		_items.append({"k": "line", "a": a, "b": b, "col": col, "t": 0.0, "dur": maxf(dur, 0.06), "w": width})

	func bolt(a: Vector2, b: Vector2, col: Color, dur: float) -> void:
		var pts := PackedVector2Array()
		for i in 9:
			var f := i / 8.0
			var p := a.lerp(b, f)
			if i > 0 and i < 8:
				p += Vector2(randf_range(-18, 18), randf_range(-18, 18))
			pts.append(p)
		_items.append({"k": "bolt", "pts": pts, "col": col, "t": 0.0, "dur": maxf(dur, 0.1)})

	func sparks(at: Vector2, col: Color) -> void:
		for i in 14:
			var v := Vector2.from_angle(randf() * TAU) * randf_range(80, 260)
			_items.append({"k": "spark", "p": at, "v": v, "col": col, "t": 0.0, "dur": randf_range(0.25, 0.55)})
		_items.append({"k": "flash", "p": at, "col": col, "t": 0.0, "dur": 0.18})

	## Text centred on `at`, rising a little within its lane.
	func float_text(at: Vector2, s: String, col: Color, dur := 1.0, size := 22, align := HORIZONTAL_ALIGNMENT_CENTER, rise := 10.0) -> void:
		_items.append({"k": "text", "p": at, "s": s, "col": col, "t": 0.0, "dur": dur, "size": size, "align": align, "rise": rise})

	func _process(delta: float) -> void:
		if _items.is_empty():
			return
		for it in _items:
			it["t"] += delta
			if it["k"] == "spark":
				it["p"] += it["v"] * delta
				it["v"] *= 0.9
				it["v"].y += 300 * delta
		_items = _items.filter(func(it): return it["t"] < it["dur"])
		queue_redraw()

	func _draw() -> void:
		var font := UIKit.caps_font(1)  # numbers read clearly in it (never in the display face)
		for it in _items:
			var f: float = it["t"] / it["dur"]
			var col: Color = it["col"]
			match it["k"]:
				"line":
					var head: Vector2 = it["a"].lerp(it["b"], minf(1.0, f * 1.6))
					var tail: Vector2 = it["a"].lerp(it["b"], maxf(0.0, f * 1.6 - 0.35))
					draw_line(tail, head, Color(col, 1.0 - f), it["w"])
					draw_circle(it["a"], 10 * (1.0 - f), Color(1, 0.9, 0.6, 1.0 - f))
				"bolt":
					draw_polyline(it["pts"], Color(col, 1.0 - f), 4.0)
					draw_polyline(it["pts"], Color(1, 1, 1, 0.8 * (1.0 - f)), 1.5)
				"spark":
					draw_circle(it["p"], 2.5 * (1.0 - f) + 0.5, Color(col, 1.0 - f))
				"flash":
					draw_circle(it["p"], 40 * f + 10, Color(col, 0.5 * (1.0 - f)))
				"text":
					var size: int = it["size"]
					var align: int = it["align"]
					var x0: float = {HORIZONTAL_ALIGNMENT_LEFT: 0.0, HORIZONTAL_ALIGNMENT_RIGHT: -260.0}.get(align, -130.0)
					var rise: float = it.get("rise", 10.0)
					var p: Vector2 = it["p"] + Vector2(x0, -rise * minf(1.0, f * 1.5))
					var a := 1.0 if f < 0.7 else 1.0 - (f - 0.7) / 0.3
					draw_string_outline(font, p, it["s"], align, 260, size, 8, Color(0, 0, 0, a * 0.95))
					draw_string(font, p, it["s"], align, 260, size, Color(col, a))
