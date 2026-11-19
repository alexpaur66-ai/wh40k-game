class_name BattleScene
extends Control
## Plays a resolved battle as a short animated scene, from the structured
## result["events"] the resolver produces (see docs/battle-interface.md). It shows
## the outcome only; rules already happened in the resolver.
##
## Attacker on the left, defender on the right. Each hero and stack is a card with
## its art, count and health bar. Blows lunge or fire, the target flashes and shows
## the damage, dead stacks fall. Speed buttons and Skip; emits `done` at the end.

signal done

const BASE_STEP := 0.42          # seconds per blow at 1x
const MAX_SECONDS := 28.0        # long battles speed up to fit
const CARD := Vector2(132, 168)

var battle: Dictionary
var result: Dictionary
var viewer_side := "attacker"
var time_scale := 1.0

var _cards := {"attacker": {}, "defender": {}}   # slot -> card Dictionary
var _fx: BattleFx
var _speed := 1.0
var _auto_speed := 1.0
var _skip := false
var _round_label: Label
var _banner: Label
var _speed_btn: Button
var _finished := false


func setup(b: Dictionary, r: Dictionary, viewer: String) -> void:
	battle = b
	result = r
	viewer_side = viewer
	theme = UIKit.theme()
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP

	var bg := ColorRect.new()
	bg.color = Color(0.03, 0.025, 0.02)
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(bg)
	var art := Art.tex("screens", "battle_" + String(b.get("context", "field")))
	if art == null:
		art = Art.tex("screens", "battle_field")
	if art != null:
		var tr := Art.rect(art, Vector2.ZERO)
		tr.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		tr.modulate = Color(0.85, 0.85, 0.85)
		add_child(tr)

	_build_header()
	for side in ["attacker", "defender"]:
		_build_side(side)
	_fx = BattleFx.new()
	_fx.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_fx.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_fx)

	_banner = UIKit.label("", 72, UIKit.GOLD)
	_banner.add_theme_font_override("font", UIKit.display_font())
	_banner.add_theme_constant_override("outline_size", 12)
	_banner.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.9))
	_banner.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_banner.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	_banner.position = Vector2(-500, -60)
	_banner.size = Vector2(1000, 120)
	_banner.modulate.a = 0.0
	_banner.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_banner)

	var blows := 0
	for e in result.get("events", []):
		if e["t"] in ["hit", "back", "psy"]:
			blows += 1
	_auto_speed = maxf(1.0, blows * BASE_STEP / MAX_SECONDS)


func _build_header() -> void:
	var top := UIKit.panel()
	top.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	top.offset_left = 0
	top.offset_right = 0
	top.offset_bottom = 64
	add_child(top)
	var row := UIKit.hbox(16)
	top.add_child(row)
	row.add_child(_side_title("attacker"))
	_round_label = UIKit.label("", 26, UIKit.PARCHMENT)
	_round_label.add_theme_font_override("font", UIKit.display_font())
	_round_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_round_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(_round_label)
	row.add_child(_side_title("defender"))

	var bottom := UIKit.hbox(10)
	bottom.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
	bottom.position = Vector2(-130, -60)
	bottom.size = Vector2(260, 44)
	bottom.alignment = BoxContainer.ALIGNMENT_CENTER
	add_child(bottom)
	_speed_btn = UIKit.button("Speed 1×", _cycle_speed)
	_speed_btn.focus_mode = Control.FOCUS_NONE
	bottom.add_child(_speed_btn)
	var skip := UIKit.button("Skip  [Space]", func(): _skip = true)
	skip.focus_mode = Control.FOCUS_NONE
	bottom.add_child(skip)


func _side_title(side: String) -> Control:
	var b: Dictionary = battle[side]
	var h := UIKit.hbox(10)
	var fid := _faction_of(side)
	var em := Art.emblem(fid) if fid != "" else null
	if em != null:
		var r := Art.rect(em, Vector2(44, 44))
		r.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		h.add_child(r)
	var who := "Neutral guards"
	if int(b["player"]) >= 0:
		who = GameData.factions[fid]["name"]
	var l := UIKit.label(("Attacker · " if side == "attacker" else "Defender · ") + who, 20, UIKit.GOLD)
	l.add_theme_font_override("font", UIKit.display_font())
	h.add_child(l)
	if side == "defender":
		h.alignment = BoxContainer.ALIGNMENT_END
	return h


func _faction_of(side: String) -> String:
	var b: Dictionary = battle[side]
	if b["hero"] != null:
		return String(GameData.hero_classes[b["hero"]["class_id"]]["faction"])
	for s in b["stacks"]:
		return String(GameData.unit(s["unit"])["faction"])
	return ""


func _build_side(side: String) -> void:
	var b: Dictionary = battle[side]
	var slots: Array = []
	if b["hero"] != null:
		slots.append(-1)
	for i in b["stacks"].size():
		slots.append(i)
	var n := slots.size()
	var cols := 1 if n <= 4 else 2
	var per_col := int(ceil(float(n) / cols))
	var view := Vector2(1600, 900)
	for k in n:
		var slot: int = slots[k]
		var col := k / per_col
		var row := k % per_col
		var in_col := mini(per_col, n - col * per_col)
		var y0 := 110.0 + (view.y - 200 - in_col * (CARD.y + 14)) / 2.0
		var x: float
		if side == "attacker":
			x = 230.0 + (1 - col if cols == 2 else 0) * (CARD.x + 30) if cols == 2 else 330.0
		else:
			x = view.x - 230.0 - CARD.x - ((1 - col) * (CARD.x + 30) if cols == 2 else 100.0)
		var pos := Vector2(x, y0 + row * (CARD.y + 14))
		_cards[side][slot] = _make_card(side, slot, pos)


func _make_card(side: String, slot: int, pos: Vector2) -> Dictionary:
	var b: Dictionary = battle[side]
	var root := Control.new()
	root.position = pos
	root.size = CARD
	root.pivot_offset = CARD / 2
	add_child(root)
	var frame := Panel.new()
	frame.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.07, 0.06, 0.05)
	sb.set_border_width_all(3)
	sb.border_color = UIKit.GOLD if slot == -1 else UIKit.PANEL_EDGE
	sb.set_corner_radius_all(4)
	frame.add_theme_stylebox_override("panel", sb)
	frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(frame)
	var name: String
	var count: int
	var tex: Texture2D
	if slot == -1:
		name = String(b["hero"]["name"])
		count = 1
		tex = Art.hero(String(b["hero"]["class_id"]))
	else:
		var s: Dictionary = b["stacks"][slot]
		name = String(GameData.unit(s["unit"])["name"])
		count = int(s["count"])
		tex = Art.unit(String(s["unit"]))
	if tex != null:
		var pic := Art.rect(tex, Vector2(CARD.x - 8, CARD.y - 44))
		pic.position = Vector2(4, 4)
		pic.size = Vector2(CARD.x - 8, CARD.y - 44)
		pic.mouse_filter = Control.MOUSE_FILTER_IGNORE
		if side == "defender":
			pic.flip_h = true
		root.add_child(pic)
	var nl := UIKit.label(name, 13, UIKit.PARCHMENT)
	nl.position = Vector2(4, CARD.y - 40)
	nl.size = Vector2(CARD.x - 8, 18)
	nl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	nl.clip_text = true
	root.add_child(nl)
	var bar_bg := ColorRect.new()
	bar_bg.color = Color(0, 0, 0, 0.7)
	bar_bg.position = Vector2(6, CARD.y - 18)
	bar_bg.size = Vector2(CARD.x - 12, 10)
	root.add_child(bar_bg)
	var bar := ColorRect.new()
	bar.color = UIKit.GOOD if side == viewer_side else UIKit.BAD
	bar.position = bar_bg.position
	bar.size = bar_bg.size
	root.add_child(bar)
	var cl := UIKit.label(str(count) if slot != -1 else "Hero", 22, Color.WHITE)
	cl.add_theme_constant_override("outline_size", 6)
	cl.add_theme_color_override("font_outline_color", Color.BLACK)
	cl.position = Vector2(CARD.x - 70, CARD.y - 76)
	cl.size = Vector2(64, 30)
	cl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	root.add_child(cl)
	return {"root": root, "home": pos, "count": count, "start": maxi(count, 1), "bar": bar, "bar_w": bar_bg.size.x, "count_label": cl, "slot": slot, "side": side, "unit": "" if slot == -1 else String(b["stacks"][slot]["unit"])}


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		if event.keycode in [KEY_SPACE, KEY_ESCAPE, KEY_ENTER]:
			_skip = true
			get_viewport().set_input_as_handled()


func _cycle_speed() -> void:
	_speed = {1.0: 2.0, 2.0: 4.0, 4.0: 1.0}[_speed]
	_speed_btn.text = "Speed %d×" % int(_speed)


func _wait(sec: float) -> void:
	if _skip:
		return
	await get_tree().create_timer(sec / (_speed * _auto_speed * time_scale)).timeout


## Plays every event, then the outcome banner. Await it.
func play() -> void:
	Audio.music("battle")
	Audio.sfx("battle_start")
	_round_label.text = "Battle is joined"
	await _wait(1.0)
	for e in result.get("events", []):
		if _skip:
			break
		match e["t"]:
			"round":
				_round_label.text = "Round %d" % int(e["n"])
				await _wait(0.35)
			"hit", "back", "psy":
				await _blow(e)
			"heal":
				_heal(e)
				await _wait(0.5)
	_apply_final()
	await _outcome()
	_finished = true
	done.emit()


func _card(side: String, slot) -> Variant:
	return _cards[side].get(int(slot))


func _blow(e: Dictionary) -> void:
	var a = _card(e["side"], e["from"])
	var t = _card(e["to_side"], e["to"])
	if a == null or t == null:
		return
	var from_c: Vector2 = a["home"] + CARD / 2
	var to_c: Vector2 = t["home"] + CARD / 2
	var kind := String(e["t"])
	var ranged: bool = e.get("ranged", false)
	var dur := BASE_STEP / (_speed * _auto_speed * time_scale)
	if kind == "psy":
		Audio.sfx("warp_blast")
		_fx.bolt(from_c, to_c, Color(0.55, 0.8, 1.0), dur * 1.2)
		await _wait(BASE_STEP * 0.5)
	elif ranged:
		Audio.sfx(_attack_sound(a))
		_fx.tracer(from_c, to_c, _tracer_color(a), dur * 0.6)
		await _wait(BASE_STEP * 0.35)
	else:
		var root: Control = a["root"]
		var dir: Vector2 = (to_c - from_c).normalized()
		var tw := create_tween()
		tw.tween_property(root, "position", a["home"] + dir * minf(120.0, from_c.distance_to(to_c) * 0.35), dur * 0.35).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		tw.tween_property(root, "position", a["home"], dur * 0.4)
		await _wait(BASE_STEP * 0.3)
		Audio.sfx(_attack_sound(a))
	if _skip:
		return
	_fx.sparks(to_c + Vector2(randf_range(-30, 30), randf_range(-40, 20)), Color(1.0, 0.6, 0.2) if kind != "psy" else Color(0.6, 0.85, 1.0))
	_fx.float_text(to_c + Vector2(0, -CARD.y * 0.55), "-%d" % int(e["dmg"]) + (("  ✝%d" % int(e["slain"])) if int(e["slain"]) > 0 and t["slot"] != -1 else ""), UIKit.BAD)
	_shake(t)
	_set_count(t, int(e["left"]))
	if int(e["left"]) <= 0:
		Audio.sfx("death_big" if t["slot"] == -1 or _is_big(t) else "death")
	elif int(e["slain"]) > 0:
		Audio.sfx("hit_flesh", -6.0)
	await _wait(BASE_STEP * 0.65)


func _is_big(c: Dictionary) -> bool:
	return c["unit"] != "" and int(GameData.unit(c["unit"])["tier"]) >= 4


func _attack_sound(c: Dictionary) -> String:
	if c["slot"] == -1:
		var cls: String = battle[c["side"]]["hero"]["class_id"]
		return String(GameData.hero_classes[cls].get("sfx", "chainsword"))
	return String(GameData.unit(c["unit"]).get("sfx", "bolter" if GameData.unit(c["unit"])["ranged"] else "blade"))


func _tracer_color(c: Dictionary) -> Color:
	var s := _attack_sound(c)
	match s:
		"flamer", "burna":
			return Color(1.0, 0.55, 0.1)
		"gauss":
			return Color(0.4, 1.0, 0.5)
		"lascannon", "plasma":
			return Color(0.5, 0.8, 1.0)
	return Color(1.0, 0.85, 0.45)


func _shake(c: Dictionary) -> void:
	var root: Control = c["root"]
	root.modulate = Color(1.6, 0.7, 0.6)
	var tw := create_tween()
	var home: Vector2 = c["home"]
	for i in 3:
		tw.tween_property(root, "position", home + Vector2(randf_range(-7, 7), randf_range(-4, 4)), 0.04)
	tw.tween_property(root, "position", home, 0.05)
	tw.parallel().tween_property(root, "modulate", Color.WHITE if c["count"] > 0 else Color(0.35, 0.3, 0.3, 0.55), 0.25)


func _set_count(c: Dictionary, n: int) -> void:
	c["count"] = n
	var lbl: Label = c["count_label"]
	lbl.text = (str(n) if c["slot"] != -1 else ("Hero" if n > 0 else "Fallen"))
	var bar: ColorRect = c["bar"]
	bar.size.x = c["bar_w"] * clampf(float(n) / c["start"], 0.0, 1.0)
	if n <= 0:
		var root: Control = c["root"]
		var tw := create_tween()
		tw.tween_property(root, "modulate", Color(0.35, 0.3, 0.3, 0.55), 0.3)
		tw.parallel().tween_property(root, "rotation", deg_to_rad(-6.0 if c["side"] == "attacker" else 6.0), 0.3)


func _heal(e: Dictionary) -> void:
	Audio.sfx("heal")
	for slot in e["left"]:
		var c = _card(e["side"], slot)
		if c != null and int(e["left"][slot]) != c["count"]:
			_fx.float_text(c["home"] + Vector2(CARD.x / 2, -10), "+%d" % (int(e["left"][slot]) - int(c["count"])), UIKit.GOOD)
			_set_count(c, int(e["left"][slot]))


func _apply_final() -> void:
	for side in ["attacker", "defender"]:
		var r: Dictionary = result[side]
		for i in r["stacks"].size():
			var c = _card(side, i)
			if c != null and c["count"] != int(r["stacks"][i]["count"]):
				_set_count(c, int(r["stacks"][i]["count"]))
		var hc = _card(side, -1)
		if hc != null and not r["hero_alive"] and hc["count"] > 0:
			_set_count(hc, 0)


func _outcome() -> void:
	_skip = false
	var won: bool = result["winner"] == viewer_side
	_banner.text = "VICTORY" if won else "DEFEAT"
	_banner.add_theme_color_override("font_color", UIKit.GOLD if won else UIKit.BAD)
	Audio.stop_music()
	Audio.sting("win" if won else "lose")
	var tw := create_tween()
	_banner.scale = Vector2(1.4, 1.4)
	_banner.pivot_offset = _banner.size / 2
	tw.tween_property(_banner, "modulate:a", 1.0, 0.4)
	tw.parallel().tween_property(_banner, "scale", Vector2.ONE, 0.5).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_round_label.text = "The battle is over after %d rounds" % int(result["rounds"])
	await get_tree().create_timer(1.6 / time_scale).timeout


## Effects layer: tracers, warp bolts, sparks and floating numbers, drawn in code.
class BattleFx:
	extends Control
	var _items: Array = []

	func tracer(a: Vector2, b: Vector2, col: Color, dur: float) -> void:
		_items.append({"k": "line", "a": a, "b": b, "col": col, "t": 0.0, "dur": maxf(dur, 0.08), "w": 3.0})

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

	func float_text(at: Vector2, s: String, col: Color) -> void:
		_items.append({"k": "text", "p": at, "s": s, "col": col, "t": 0.0, "dur": 1.0})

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
		var font := UIKit.display_font()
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
					var p: Vector2 = it["p"] + Vector2(0, -50 * f)
					draw_string_outline(font, p - Vector2(100, 0), it["s"], HORIZONTAL_ALIGNMENT_CENTER, 200, 30, 6, Color(0, 0, 0, 1.0 - f))
					draw_string(font, p - Vector2(100, 0), it["s"], HORIZONTAL_ALIGNMENT_CENTER, 200, 30, Color(col, 1.0 - f * f))
