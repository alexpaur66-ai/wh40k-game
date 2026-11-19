class_name TownWindow
extends PanelContainer
## Stronghold screen: build, recruit, move units between garrison and hero, hire heroes.
## Laid out as cards with art from the art library (Art), over the faction's screen art.

signal closed
signal changed

const CARD_BG := Color(0.07, 0.06, 0.05, 0.92)
const ARMY_CARD := Vector2(84, 105)

var gs: GameState
var town: Dictionary
var _body: VBoxContainer
var _header: HBoxContainer
var _status: Label
var _counts := {}
var _req := "Req"


func setup(state: GameState, t: Dictionary) -> void:
	gs = state
	town = t
	theme = UIKit.theme()
	custom_minimum_size = Vector2(1240, 0)
	var outer := UIKit.vbox(8)
	add_child(outer)
	_header = UIKit.hbox(14)
	outer.add_child(_header)
	outer.add_child(UIKit.rule())
	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size = Vector2(1220, 690)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	outer.add_child(scroll)
	_body = UIKit.vbox(12)
	_body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(_body)
	var footer := UIKit.hbox()
	_status = UIKit.label("", 15, UIKit.BAD)
	_status.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	footer.add_child(_status)
	footer.add_child(UIKit.button("Close  [Esc]", func(): closed.emit()))
	outer.add_child(footer)
	refresh()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		closed.emit()
		get_viewport().set_input_as_handled()


func refresh() -> void:
	UIKit.clear(_body)
	UIKit.clear(_header)
	_counts.clear()
	var faction: Dictionary = GameData.factions[town["faction"]]
	var res: Dictionary = gs.player(town["owner"])["res"]
	var cur := GameData.currency(gs.player(town["owner"])["faction"])
	_req = "Teef" if cur == "Teef" else "Req"

	# Header: emblem, name and flavour, treasury.
	var em := Art.emblem(town["faction"])
	if em != null:
		_header.add_child(Art.rect(em, Vector2(64, 64)))
	var names := UIKit.vbox(2)
	names.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	names.add_child(UIKit.title("%s  ·  %s" % [town["name"], faction["name"]], 26))
	var fl := UIKit.label(faction["flavour"], 14, UIKit.DIM)
	fl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	fl.custom_minimum_size = Vector2(640, 0)
	names.add_child(fl)
	_header.add_child(names)
	var treasury := UIKit.hbox(16)
	treasury.add_child(UIKit.icon_label("req", "%d %s" % [res["req"], cur], 18, UIKit.GOLD, "Treasury"))
	treasury.add_child(UIKit.icon_label("prom", "%d" % res["prom"], 18, UIKit.GOLD, "Promethium"))
	treasury.add_child(UIKit.icon_label("relics", "%d" % res["relics"], 18, UIKit.GOLD, "Relics"))
	_header.add_child(treasury)

	_recruit_section()
	_army_section()
	_build_section()
	_hero_section(faction)


# --- Buildings -----------------------------------------------------------------

func _build_section() -> void:
	_section("Buildings", "One building per day." + ("  Already built today." if town["built_today"] else ""))
	var grid := GridContainer.new()
	grid.columns = 5
	grid.add_theme_constant_override("h_separation", 10)
	grid.add_theme_constant_override("v_separation", 10)
	for bid in _building_order():
		grid.add_child(_building_card(bid))
	_body.add_child(grid)


func _building_card(bid: String) -> Control:
	var b := GameData.building(bid)
	var err := gs.can_build(town, bid)
	var built: bool = town["buildings"].has(bid)
	var ruled_out := not built and err.begins_with("Ruled out")
	var edge := UIKit.GOOD.darkened(0.3) if built else (UIKit.PANEL_EDGE.darkened(0.4) if ruled_out else UIKit.PANEL_EDGE)
	var card := _card(Vector2(234, 0), edge)
	var v := UIKit.vbox(4)
	card.add_child(v)
	var grows: Array = GameData.dwelling_units(town["faction"], bid)
	var pic: Texture2D = Art.unit(grows[0]) if not grows.is_empty() else Art.icon(_building_icon(b))
	var pic_box := Control.new()
	pic_box.custom_minimum_size = Vector2(222, 96)
	pic_box.clip_contents = true
	if pic != null:
		var r := Art.rect(pic, Vector2(222, 96))
		r.size = Vector2(222, 96)
		if grows.is_empty():
			r.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		else:
			# Unit art is a tall portrait: show its upper body, not its feet.
			r.size = Vector2(222, 222 * 1.25)
			r.position = Vector2(0, -40)
		if ruled_out:
			r.modulate = Color(0.35, 0.35, 0.35)
		pic_box.add_child(r)
	v.add_child(pic_box)
	v.add_child(UIKit.label(b["name"], 17, UIKit.DIM if ruled_out else UIKit.PARCHMENT))
	var unit_names: Array = []
	for uid in grows:
		unit_names.append(GameData.unit(uid)["name"])
	var sub := UIKit.label(" & ".join(unit_names) if not unit_names.is_empty() else String(b["text"]), 13, UIKit.DIM)
	sub.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	sub.custom_minimum_size = Vector2(222, 34)
	v.add_child(sub)
	card.tooltip_text = String(b["text"]) + ("\n" + err if err != "" and not built else "")
	if built:
		v.add_child(UIKit.label("Built", 15, UIKit.GOOD))
	elif ruled_out:
		v.add_child(UIKit.label("Ruled out", 15, UIKit.DIM))
	else:
		v.add_child(UIKit.label(UIKit.cost_text(b["cost"], _req) if not b["cost"].is_empty() else "Free", 14, UIKit.GOLD))
		var btn := UIKit.button("Build " + String(b["name"]), _on_build.bind(bid), card.tooltip_text)
		btn.disabled = err != ""
		if err == "":
			UIKit.make_primary(btn)
		v.add_child(btn)
	return card


func _building_icon(b: Dictionary) -> String:
	if b.has("income_req"):
		return "req"
	if b.has("siege_defense"):
		return "defense"
	return "relics"


## Grid order: each tier's two dwellings side by side, other buildings fill the gaps.
func _building_order() -> Array:
	var others: Array = []
	for bid in GameData.world["buildings"]:
		if not GameData.building(bid).has("tier"):
			others.append(bid)
	var out: Array = ["dwelling_1"]
	for tier in range(2, 5):
		out.append_array(["dwelling_%d" % tier, "dwelling_%db" % tier])
	out.append_array(others)
	return out


# --- Recruiting ----------------------------------------------------------------

func _recruit_section() -> void:
	_section("Recruit", "New units join the garrison.")
	var flow := HFlowContainer.new()
	flow.add_theme_constant_override("h_separation", 10)
	flow.add_theme_constant_override("v_separation", 10)
	var units: Array = gs.recruitable_units(town)
	if units.is_empty():
		_body.add_child(UIKit.label("Build a dwelling to recruit.", 15, UIKit.DIM))
		return
	for uid in units:
		flow.add_child(_unit_card(uid))
	_body.add_child(flow)


func _unit_card(uid: String) -> Control:
	var u := GameData.unit(uid)
	var card := _card(Vector2(298, 0), UIKit.PANEL_EDGE)
	var h := UIKit.hbox(8)
	card.add_child(h)
	h.add_child(UIKit.portrait_card(Art.unit(uid), "T%d" % u["tier"], u["name"], Vector2(104, 130)))
	var v := UIKit.vbox(3)
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h.add_child(v)
	var nm := UIKit.label(u["name"], 16)
	nm.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	nm.custom_minimum_size = Vector2(170, 0)
	v.add_child(nm)
	var stats := GridContainer.new()
	stats.columns = 3
	stats.add_theme_constant_override("h_separation", 8)
	stats.add_child(UIKit.icon_label("attack", "%d" % u["attack"], 14, UIKit.PARCHMENT, "Attack"))
	stats.add_child(UIKit.icon_label("defense", "%d" % u["defense"], 14, UIKit.PARCHMENT, "Defence"))
	stats.add_child(UIKit.icon_label("health", "%d" % u["hp"], 14, UIKit.PARCHMENT, "Hit points"))
	stats.add_child(UIKit.icon_label("damage", "%d-%d" % [u["damage"][0], u["damage"][1]], 14, UIKit.PARCHMENT, "Damage"))
	stats.add_child(UIKit.icon_label("speed", "%d" % u["speed"], 14, UIKit.PARCHMENT, "Speed"))
	stats.add_child(UIKit.label("Ranged" if u["ranged"] else "", 13, UIKit.GOLD))
	v.add_child(stats)
	v.add_child(UIKit.label("%s each · %d available" % [UIKit.cost_text(u["cost"], _req), town["available"].get(uid, 0)], 13, UIKit.DIM))
	var row := UIKit.hbox(6)
	var mx := gs.max_recruit(town, uid)
	var spin := SpinBox.new()
	spin.min_value = 0
	spin.max_value = mx
	spin.value = mx
	spin.custom_minimum_size = Vector2(80, 0)
	_counts[uid] = spin
	row.add_child(spin)
	var rb := UIKit.button("Recruit", _on_recruit.bind(uid))
	rb.disabled = mx <= 0
	if mx > 0:
		UIKit.make_primary(rb)
	row.add_child(rb)
	v.add_child(row)
	return card


# --- Garrison and hero -------------------------------------------------------

func _army_section() -> void:
	var hero = gs.hero_at(town["pos"])
	var has_hero: bool = hero != null and hero["owner"] == town["owner"]
	_section("Garrison and visiting hero", "Click a unit to move it across." if has_hero else "A hero in the stronghold can take units from the garrison.")
	var cols := UIKit.hbox(30)
	cols.add_child(_army_row("Garrison", town["garrison"], true, has_hero))
	if has_hero:
		cols.add_child(_army_row(hero["name"], hero["army"], false, true, hero))
	else:
		cols.add_child(UIKit.label("No hero in the stronghold.", 15, UIKit.DIM))
	_body.add_child(cols)


func _army_row(heading: String, army: Array, is_garrison: bool, can_move: bool, hero = null) -> Control:
	var v := UIKit.vbox(4)
	v.add_child(UIKit.label(heading, 16, UIKit.PARCHMENT))
	var row := UIKit.hbox(6)
	if hero != null:
		row.add_child(UIKit.portrait_card(Art.hero(hero["class_id"]), "L%d" % hero["level"], hero["name"], ARMY_CARD, true))
	if army.is_empty():
		row.add_child(UIKit.label("(empty)", 14, UIKit.DIM))
	for i in army.size():
		var s: Dictionary = army[i]
		var uname: String = GameData.unit(s["unit"])["name"]
		var b := Button.new()
		b.text = "%d × %s %s" % [s["count"], uname, ">>" if is_garrison else "<<"]
		b.custom_minimum_size = ARMY_CARD
		b.flat = true
		b.clip_text = true
		b.add_theme_color_override("font_color", Color(0, 0, 0, 0))
		b.add_theme_color_override("font_hover_color", Color(0, 0, 0, 0))
		b.add_theme_color_override("font_disabled_color", Color(0, 0, 0, 0))
		b.tooltip_text = "%d × %s\n%s" % [s["count"], uname, ("Move to the hero" if is_garrison else "Move to the garrison") if can_move else ""]
		b.disabled = not can_move
		b.pressed.connect(_on_transfer.bind(is_garrison, i))
		var c := UIKit.portrait_card(Art.unit(s["unit"]), str(s["count"]), uname, ARMY_CARD)
		c.mouse_filter = Control.MOUSE_FILTER_IGNORE
		b.add_child(c)
		row.add_child(b)
	v.add_child(row)
	return v


# --- Heroes ----------------------------------------------------------------------

func _hero_section(faction: Dictionary) -> void:
	_section("Heroes", "Hire a new hero, or bring a fallen one back for free.")
	var hire_err := gs.can_hire(town)
	var row := UIKit.hbox(10)
	for cid in faction["hero_classes"]:
		var cls: Dictionary = GameData.hero_classes[cid]
		var card := _card(Vector2(300, 0), UIKit.PANEL_EDGE)
		var h := UIKit.hbox(8)
		card.add_child(h)
		h.add_child(UIKit.portrait_card(Art.hero(cid), "", cls["name"], Vector2(96, 120), true))
		var v := UIKit.vbox(4)
		h.add_child(v)
		v.add_child(UIKit.label(cls["name"], 17))
		v.add_child(UIKit.label("Starts with %s" % GameData.skills[cls["starting_skill"]]["name"], 13, UIKit.DIM))
		v.add_child(UIKit.label("%d %s" % [GameData.world["hire_cost"], _req], 14, UIKit.GOLD))
		var hb := UIKit.button("Hire %s" % cls["name"], _on_hire.bind(cid), hire_err)
		hb.disabled = hire_err != ""
		v.add_child(hb)
		row.add_child(card)
	for dead in gs.dead_heroes_of(town["owner"]):
		var err := gs.can_revive(town, dead)
		var card := _card(Vector2(300, 0), UIKit.BAD.darkened(0.4))
		var h := UIKit.hbox(8)
		card.add_child(h)
		var pc := UIKit.portrait_card(Art.hero(dead["class_id"]), "L%d" % dead["level"], dead["name"], Vector2(96, 120), true)
		pc.modulate = Color(0.6, 0.55, 0.55)
		h.add_child(pc)
		var v := UIKit.vbox(4)
		h.add_child(v)
		v.add_child(UIKit.label(dead["name"], 17))
		v.add_child(UIKit.label("Fallen, level %d" % dead["level"], 13, UIKit.DIM))
		var rb := UIKit.button("Revive %s (free)" % dead["name"], _on_revive.bind(dead["id"]), err)
		rb.disabled = err != ""
		v.add_child(rb)
		row.add_child(card)
	var flow := HFlowContainer.new()
	flow.add_theme_constant_override("h_separation", 10)
	flow.add_theme_constant_override("v_separation", 10)
	for c in row.get_children():
		row.remove_child(c)
		flow.add_child(c)
	row.queue_free()
	_body.add_child(flow)


# --- Helpers ---------------------------------------------------------------------

func _section(text: String, hint := "") -> void:
	_body.add_child(UIKit.spacer(4))
	var h := UIKit.hbox(12)
	h.add_child(UIKit.title(text, 20))
	if hint != "":
		var l := UIKit.label(hint, 14, UIKit.DIM)
		l.size_flags_vertical = Control.SIZE_SHRINK_END
		h.add_child(l)
	_body.add_child(h)
	_body.add_child(UIKit.rule())


func _card(min_size: Vector2, edge: Color) -> PanelContainer:
	var p := PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = CARD_BG
	sb.border_color = edge
	sb.set_border_width_all(1)
	sb.set_corner_radius_all(4)
	sb.set_content_margin_all(6)
	p.add_theme_stylebox_override("panel", sb)
	p.custom_minimum_size = min_size
	p.mouse_filter = Control.MOUSE_FILTER_PASS
	return p


func _done(err: String, ok_sfx := "ui_click") -> void:
	_status.text = err
	# A refused action stays silent until the sound set has a deny cue.
	if err == "" and not Audio.sfx(ok_sfx):
		Audio.sfx("ui_click")
	changed.emit()
	refresh()


func _on_build(bid: String) -> void:
	_done(gs.build(town, bid), "build")


func _on_recruit(uid: String) -> void:
	_done(gs.recruit(town, uid, int(_counts[uid].value)), "recruit")


func _on_transfer(from_garrison: bool, index: int) -> void:
	var hero = gs.hero_at(town["pos"])
	if hero == null:
		return
	_done(gs.transfer_stack(town, hero, from_garrison, index), "march")


func _on_hire(cid: String) -> void:
	_done(gs.hire_hero(town, cid), "gold")


func _on_revive(hero_id: int) -> void:
	_done(gs.revive_hero(town, gs.hero_by_id(hero_id)), "heal")
