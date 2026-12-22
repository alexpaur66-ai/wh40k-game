class_name TownWindow
extends Control
## Stronghold screen, laid out like a Heroes 4 town (decision 0019): the stronghold itself
## fills the screen (TownScene), every building it has raised standing in place, and a new
## one rising out of its dust when built. Click a building to use it: a dwelling recruits,
## the vault trades relics, the keep opens the list of what can be built. The bottom bar
## holds the garrison and the visiting hero, and buttons for the same panels.
##
## Tiers 2 to 4 each offer two dwellings and the stronghold may raise only one: the two
## are shown side by side with their troops, and building one asks first (through `ask`)
## because the other is then ruled out for good.

signal closed
signal changed

const ARMY_CARD := Vector2(56, 68)
## The left end of each army row: who it is.
const ROW_LABEL_W := 150.0
const MUSTER_CARD := Vector2(64, 80)
const TOP_H := 64.0
const BOTTOM_H := 168.0
## The build list (every building in one window): a dwelling card's width, the height of a
## card's picture and the width the row of other buildings may take.
const DWELLING_W := 190
const CARD_PIC_H := 84
const BUILD_ROW_W := 1440.0
## The close-up of a building: its picture's size, the width of its words, and how long the
## right button must be held before letting it go closes the window.
const ZOOM_VIEW := Vector2(800, 520)
const ZOOM_TEXT_W := 380.0
const HOLD_MS := 350

var gs: GameState
var town: Dictionary
var scene: TownScene
## The panel open over the town ("build", "recruit", "heroes", "vault", "info:<building>"
## or "" for none).
var panel := ""
var _body: VBoxContainer
var _panel_layer: Control
var _panel_box: PanelContainer
var _top_row: HBoxContainer
var _army_row_box: VBoxContainer
var _muster_box: VBoxContainer
var _buttons_box: GridContainer
var _status: Label
var _counts := {}
var _req := "Req"
## The faction of the side that pays here (its icons: an Ork side pays in teef).
var _payer := ""
var _asking := false
## Optional modal question from the host screen:
## ask.call(title, bbcode, options, extra_control) -> index of the option picked.
var ask := Callable()
## The garrison and the visiting army standing in the town (decision 0043).
var _standing: TownMuster
## The close-up window of a building (show_close_up), or null.
var _zoom: Control
var _zoom_since := 0


func setup(state: GameState, t: Dictionary) -> void:
	gs = state
	town = t
	theme = UIKit.theme()
	custom_minimum_size = TownScene.SIZE
	size = TownScene.SIZE
	clip_contents = true
	scene = TownScene.new()
	scene.setup(String(town["faction"]), town["buildings"])
	scene.set_flag(Triumph.flag_of(gs, int(town["owner"])))
	scene.set_day(int(gs.data.get("day", 1)))
	scene.building_clicked.connect(_on_building_clicked)
	add_child(scene)
	_standing = TownMuster.new(scene)

	# Top bar: the faction and its creed on the left, the stronghold's name on a plaque,
	# the treasury on the right.
	var top := Panel.new()
	top.add_theme_stylebox_override("panel", UIKit.piece("bar_top"))
	top.position = Vector2.ZERO
	top.size = Vector2(TownScene.SIZE.x, TOP_H)
	add_child(top)
	_top_row = UIKit.hbox(14)
	_top_row.position = Vector2(24, 4)
	_top_row.size = Vector2(TownScene.SIZE.x - 40, TOP_H - 8)
	top.add_child(_top_row)

	# Bottom bar: garrison and visiting hero, the panels' buttons, a line of news.
	var bottom := Panel.new()
	bottom.add_theme_stylebox_override("panel", UIKit.piece("bar_bottom"))
	bottom.position = Vector2(0, TownScene.SIZE.y - BOTTOM_H)
	bottom.size = Vector2(TownScene.SIZE.x, BOTTOM_H)
	add_child(bottom)
	var brow := UIKit.hbox(18)
	brow.position = Vector2(26, 12)
	brow.size = Vector2(TownScene.SIZE.x - 48, BOTTOM_H - 20)
	bottom.add_child(brow)
	_army_row_box = UIKit.vbox(6)
	_army_row_box.alignment = BoxContainer.ALIGNMENT_CENTER
	brow.add_child(_army_row_box)
	# What the dwellings offer this week, as in Heroes: a click opens recruiting.
	_muster_box = UIKit.vbox(4)
	_muster_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_muster_box.alignment = BoxContainer.ALIGNMENT_CENTER
	brow.add_child(_muster_box)
	_buttons_box = GridContainer.new()
	_buttons_box.columns = 2
	_buttons_box.add_theme_constant_override("h_separation", 8)
	_buttons_box.add_theme_constant_override("v_separation", 6)
	_buttons_box.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	brow.add_child(_buttons_box)
	_status = UIKit.outline(UIKit.label("", 17, UIKit.BAD), 5)
	_status.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_status.position = Vector2(0, TownScene.SIZE.y - BOTTOM_H - 34)
	_status.size = Vector2(TownScene.SIZE.x, 28)
	_status.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_status)

	# Panels open over the town; clicking beside one closes it.
	_panel_layer = Control.new()
	_panel_layer.position = Vector2.ZERO
	_panel_layer.size = TownScene.SIZE
	_panel_layer.visible = false
	add_child(_panel_layer)
	var dim := ColorRect.new()
	dim.color = Color(0, 0, 0, 0.45)
	dim.size = TownScene.SIZE
	dim.gui_input.connect(func(e: InputEvent):
		if e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT:
			close_panel())
	_panel_layer.add_child(dim)
	refresh()


func _unhandled_input(event: InputEvent) -> void:
	if _asking:
		return
	if _zoom != null and event.is_action_pressed("ui_cancel"):
		close_close_up()
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed("ui_cancel"):
		if panel != "":
			close_panel()
		else:
			closed.emit()
		get_viewport().set_input_as_handled()
	elif event is InputEventKey and event.pressed and not event.echo and panel == "":
		var keys := {KEY_B: "build", KEY_R: "recruit", KEY_H: "heroes", KEY_V: "vault"}
		if keys.has(event.keycode) and (keys[event.keycode] != "vault" or gs.has_vault(town)):
			show_panel(keys[event.keycode])
			get_viewport().set_input_as_handled()


func refresh() -> void:
	_counts.clear()
	var faction: Dictionary = GameData.factions[town["faction"]]
	var cur := GameData.currency(gs.player(town["owner"])["faction"])
	_req = "Teef" if cur == "Teef" else "Req"
	_payer = String(gs.player(town["owner"])["faction"])
	scene.town_name = String(town["name"])
	scene.set_built(town["buildings"])
	_standing.set_troops(town["garrison"], gs.hero_at(town["pos"]), town["buildings"], town.get("available", {}))
	_fill_top(faction, cur)
	_fill_bottom()
	if panel != "":
		_fill_panel()


func _fill_top(faction: Dictionary, cur: String) -> void:
	UIKit.clear(_top_row)
	var res: Dictionary = gs.player(town["owner"])["res"]
	var em := Art.emblem(town["faction"])
	if em != null:
		_top_row.add_child(UIKit.medallion(em, 52))
	var names := UIKit.vbox(0)
	names.alignment = BoxContainer.ALIGNMENT_CENTER
	names.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var title := UIKit.outline(UIKit.title(String(town["name"]), 22), 5)
	names.add_child(title)
	var fl := UIKit.label("%s  ·  %s" % [faction["name"], faction["flavour"]], 15, UIKit.PARCHMENT)
	fl.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	fl.custom_minimum_size = Vector2(700, 0)
	names.add_child(fl)
	_top_row.add_child(names)
	var treasury := UIKit.hbox(10)
	treasury.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	treasury.add_child(UIKit.res_well("req", res["req"], -1, "Treasury: %d %s" % [res["req"], cur], _payer))
	treasury.add_child(UIKit.res_well("prom", res["prom"], -1, "Promethium"))
	treasury.add_child(UIKit.res_well("relics", res["relics"], -1, "Relics"))
	_top_row.add_child(treasury)


func _fill_bottom() -> void:
	UIKit.clear(_army_row_box)
	UIKit.clear(_buttons_box)
	var hero = gs.hero_at(town["pos"])
	var has_hero: bool = hero != null and hero["owner"] == town["owner"]
	# As in Heroes: the garrison above, the visiting hero below, each with its places.
	_army_row_box.add_child(_army_row("Garrison", town["garrison"], true, has_hero))
	if has_hero:
		_army_row_box.add_child(_army_row(hero["name"], hero["army"], false, true, hero))
	else:
		_army_row_box.add_child(_army_row("No hero visiting", [], false, false, null, true))
	_fill_muster()
	var builds := "Build  [B]" if not town["built_today"] else "Build (done today)  [B]"
	for spec in [[builds, "stronghold", "build"], ["Recruit  [R]", "recruit", "recruit"],
			["Heroes  [H]", "hero", "heroes"], ["%s  [V]" % GameData.building_name("relic_vault", town["faction"]), "relics", "vault"]]:
		var b := UIKit.icon_button(spec[0], spec[1], show_panel.bind(spec[2]))
		b.focus_mode = Control.FOCUS_NONE
		b.custom_minimum_size = Vector2(230, 0)
		b.clip_text = true
		if spec[2] == "vault" and not gs.has_vault(town):
			b.disabled = true
			b.tooltip_text = "Build the %s first." % GameData.building_name("relic_vault", town["faction"])
		_buttons_box.add_child(b)
	var leave := UIKit.icon_button("Leave  [Esc]", "close", func(): closed.emit())
	leave.focus_mode = Control.FOCUS_NONE
	leave.custom_minimum_size = Vector2(230, 0)
	_buttons_box.add_child(leave)


## The bottom bar's middle: each troop the dwellings offer, with how many are ready this
## week. A click opens recruiting.
func _fill_muster() -> void:
	UIKit.clear(_muster_box)
	var units: Array = gs.recruitable_units(town)
	var head := UIKit.caps("Ready to muster" if not units.is_empty() else "No dwellings yet", 14, UIKit.GOLD if not units.is_empty() else UIKit.DIM)
	head.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_muster_box.add_child(head)
	if units.is_empty():
		var hint := UIKit.label("Build a dwelling to recruit.", 14, UIKit.DIM)
		hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		_muster_box.add_child(hint)
		return
	var row := UIKit.hbox(5)
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	for uid in units:
		var left := int(town["available"].get(uid, 0))
		var u := GameData.unit(uid)
		var tip := "%s\n%d ready now, %d more each week.\nClick to recruit." % [u["name"], left, gs.weekly_growth(town, uid)]
		var card := UIKit.portrait_card(Art.unit(uid), str(left), "", MUSTER_CARD)
		if left == 0:
			card.modulate = Color(0.6, 0.58, 0.55)
		row.add_child(UIKit.slot_button(card, show_panel.bind("recruit"), tip))
	_muster_box.add_child(row)


# --- Panels ----------------------------------------------------------------------

## Opens one of the panels over the town: "build", "recruit", "heroes", "vault" or
## "info:<building id>".
func show_panel(which: String) -> void:
	panel = which
	_panel_layer.visible = true
	_fill_panel()


func close_panel() -> void:
	close_close_up()
	panel = ""
	_panel_layer.visible = false
	if _panel_box != null:
		# Taken out at once: left in until the frame ends, the closed panel and its buttons
		# would show again under a panel opened in the same frame.
		_panel_layer.remove_child(_panel_box)
		_panel_box.queue_free()
		_panel_box = null


func _fill_panel() -> void:
	if _panel_box != null:
		_panel_layer.remove_child(_panel_box)
		_panel_box.queue_free()
	var titles := {"build": "Build", "recruit": "Recruit", "heroes": "Heroes",
		"vault": GameData.building_name("relic_vault", town["faction"])}
	var title: String = titles.get(panel, "")
	if panel.begins_with("info:"):
		title = GameData.building_name(panel.substr(5), town["faction"])
	_panel_box = UIKit.window(title)
	_panel_layer.add_child(_panel_box)
	var v := UIKit.vbox(8)
	_panel_box.add_child(v)
	_body = UIKit.vbox(12)
	_body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var scroll: ScrollContainer = null
	if panel == "build":
		# Every building in one window, without scrolling (Saša's play-test, 11 December).
		_body.add_theme_constant_override("separation", 6)
		v.add_child(_body)
	else:
		scroll = ScrollContainer.new()
		scroll.custom_minimum_size = Vector2(1300, 0 if panel.begins_with("info:") else 560)
		scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
		v.add_child(scroll)
		scroll.add_child(_body)
	match panel:
		"build":
			_build_section()
		"recruit":
			_recruit_section()
		"heroes":
			_hero_section(GameData.factions[town["faction"]])
		"vault":
			_vault_section()
		_:
			if panel.begins_with("info:"):
				# Short: no scrolling, so the window grows to the picture and text (a
				# ScrollContainer does not take its child's height on a scrolling axis).
				scroll.custom_minimum_size = Vector2(760, 0)
				scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
				_info_section(panel.substr(5))
	var foot := UIKit.hbox()
	foot.alignment = BoxContainer.ALIGNMENT_END
	if panel == "build":
		var tip := UIKit.label("Right-click a building to see it up close.", 14, UIKit.DIM)
		tip.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		tip.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		foot.add_child(tip)
	foot.add_child(UIKit.icon_button("Back to the stronghold  [Esc]", "close", close_panel))
	v.add_child(foot)
	_panel_box.reset_size()
	var y := maxf(TOP_H + 26.0, (TownScene.SIZE.y - BOTTOM_H - _panel_box.size.y) / 2.0 + 10.0)
	# A tall window (the build list) may reach over the bottom bar, never off the screen.
	y = maxf(TOP_H - 14.0, minf(y, TownScene.SIZE.y - 6.0 - _panel_box.size.y))
	_panel_box.position = Vector2((TownScene.SIZE.x - _panel_box.size.x) / 2.0, y)


## What a building that recruits nothing does, with its picture.
func _info_section(bid: String) -> void:
	var row := UIKit.hbox(16)
	var pic := building_picture(bid)
	if pic != null:
		var box := Control.new()
		box.custom_minimum_size = Vector2(320, 220)
		box.clip_contents = true
		_town_view(box, bid, pic, box.custom_minimum_size)
		var framed := Control.new()
		framed.custom_minimum_size = box.custom_minimum_size
		framed.add_child(box)
		framed.add_child(UIKit.overlay_frame("frame_unit"))
		row.add_child(framed)
	var v := UIKit.vbox(6)
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var t := UIKit.label(String(GameData.building(bid)["text"]), 18, UIKit.PARCHMENT)
	t.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	t.custom_minimum_size = Vector2(400, 0)
	v.add_child(t)
	var b := GameData.building(bid)
	if b.has("teaches"):
		var hero = gs.hero_at(town["pos"])
		var who := "Heroes of this faction who stand in the stronghold learn here."
		if hero != null:
			who = ("%s stands in the stronghold and learns what the hall teaches." if gs.hall_level(town, hero) > 0
				else "%s stands in the stronghold but cannot study here: only its own faction's heroes can.") % hero["name"]
		var w := UIKit.label(who, 15, UIKit.DIM)
		w.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		w.custom_minimum_size = Vector2(400, 0)  # a wrapping label needs a width, or it stands a word per line
		v.add_child(w)
	row.add_child(v)
	_body.add_child(row)


func _on_building_clicked(bid: String) -> void:
	if bid == "keep":
		show_panel("build")
	elif bid.begins_with("dwelling"):
		show_panel("recruit")
	elif bid == "relic_vault":
		show_panel("vault")
	else:
		show_panel("info:" + bid)


# --- Buildings -----------------------------------------------------------------

func _build_section() -> void:
	var head := UIKit.hbox(14)
	head.add_child(UIKit.heading("Dwellings", 17))
	head.get_child(0).size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var hint := UIKit.label("One building a day." + ("  Already built today." if town["built_today"] else "") + "  From tier 2 on the stronghold may raise only one of each pair.", 14, UIKit.DIM)
	head.add_child(hint)
	_body.add_child(head)
	# All seven dwellings in one row, the tier's pair side by side.
	var row := UIKit.hbox(12)
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_child(_choice_group(1, ["dwelling_1"]))
	for tier in range(2, 5):
		row.add_child(_choice_group(tier, ["dwelling_%d" % tier, "dwelling_%db" % tier]))
	_body.add_child(row)
	_body.add_child(UIKit.spacer(2))
	_body.add_child(UIKit.heading("Other buildings", 17))
	var others: Array = []
	for bid in GameData.world["buildings"]:
		if not GameData.building(bid).has("tier") and GameData.building_allowed(bid, town["faction"]):
			others.append(bid)
	var orow := UIKit.hbox(10)
	orow.alignment = BoxContainer.ALIGNMENT_CENTER
	var w := clampi(int((BUILD_ROW_W - 10.0 * (others.size() - 1)) / maxf(1.0, others.size())), 180, 250)
	for bid in others:
		orow.add_child(_building_card(bid, w))
	_body.add_child(orow)


## One tier's dwellings. Two of them are a choice: side by side with "or" between, and a
## heading that says which was chosen once one stands.
func _choice_group(tier: int, bids: Array) -> Control:
	var chosen := ""
	for bid in bids:
		if town["buildings"].has(bid):
			chosen = bid
	var is_choice := bids.size() > 1
	var v := UIKit.vbox(3)
	var head := "Tier %d" % tier
	var head_col := UIKit.PARCHMENT
	if is_choice and chosen == "":
		head += "  ·  choose one"
		head_col = UIKit.GOLD
	elif is_choice:
		head += "  ·  chosen"
	var hl := UIKit.label(head, 15, head_col)
	hl.add_theme_font_override("font", UIKit.caps_font(0))
	hl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(hl)
	var row := UIKit.hbox(4)
	row.size_flags_vertical = Control.SIZE_EXPAND_FILL
	v.add_child(row)
	for i in bids.size():
		if i > 0:
			var word := UIKit.label("or", 15, UIKit.GOLD.darkened(0.3))
			word.add_theme_font_override("font", UIKit.display_spaced(0))
			word.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			word.modulate.a = 1.0 if chosen == "" else 0.3
			row.add_child(word)
		row.add_child(_building_card(bids[i], DWELLING_W))
	return v


func _building_card(bid: String, width: int) -> Control:
	var b := GameData.building(bid)
	var bname := GameData.building_name(bid, town["faction"])
	var err := gs.can_build(town, bid)
	var built: bool = town["buildings"].has(bid)
	var ruled_out := not built and err.begins_with("Ruled out")
	var card := UIKit.card([9, 8, 9, 8])
	card.custom_minimum_size = Vector2(width, 0)
	card.mouse_filter = Control.MOUSE_FILTER_PASS
	card.name = "Card_" + bid
	var v := UIKit.vbox(3)
	card.add_child(v)
	var inner := width - 18
	var grows: Array = GameData.dwelling_units(town["faction"], bid)
	# The building where it stands in the town, and the troops it raises in the corner.
	var pic_box := Control.new()
	pic_box.custom_minimum_size = Vector2(inner, CARD_PIC_H)
	pic_box.clip_contents = true
	pic_box.mouse_filter = Control.MOUSE_FILTER_PASS
	var bpic := building_picture(bid)
	if bpic != null:
		_town_view(pic_box, bid, bpic, Vector2(inner, CARD_PIC_H))
	elif grows.is_empty():
		var ic := Art.rect(Art.icon(_building_icon(b)), Vector2(inner, CARD_PIC_H - 16))
		ic.size = Vector2(inner, CARD_PIC_H - 16)
		ic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		pic_box.add_child(ic)
	for i in grows.size():
		var pc := UIKit.portrait_card(Art.unit(grows[i]), "", GameData.unit(grows[i])["name"], Vector2(32, 40))
		pc.position = Vector2(inner - 35.0 * (i + 1), CARD_PIC_H - 43)
		pc.mouse_filter = Control.MOUSE_FILTER_PASS
		pic_box.add_child(pc)
	if ruled_out:
		pic_box.modulate = Color(0.4, 0.4, 0.4)
	var banner := Control.new()
	banner.custom_minimum_size = pic_box.custom_minimum_size
	banner.mouse_filter = Control.MOUSE_FILTER_PASS
	banner.add_child(pic_box)
	banner.add_child(UIKit.overlay_frame("frame_unit"))
	v.add_child(banner)
	var bl := UIKit.label(bname, 16, UIKit.DIM if ruled_out else UIKit.PARCHMENT)
	bl.add_theme_font_override("font", UIKit.caps_font(0))
	bl.clip_text = true
	bl.custom_minimum_size = Vector2(inner, 0)
	v.add_child(bl)
	if grows.is_empty():
		var sub := UIKit.label(String(b["text"]), 13, UIKit.DIM)
		sub.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		# Three lines at most, the rest in the tooltip and the close-up: a fixed height, so
		# the label trims what does not fit instead of growing the card.
		sub.custom_minimum_size = Vector2(inner, 54)
		sub.text_overrun_behavior = TextServer.OVERRUN_TRIM_WORD_ELLIPSIS
		sub.clip_text = true
		v.add_child(sub)
	for uid in grows:
		v.add_child(_troop_lines(uid, ruled_out))
	# What is left of the card's height goes above its price, so the prices and buttons of a
	# row stand level.
	var fill := Control.new()
	fill.name = "Fill"
	fill.size_flags_vertical = Control.SIZE_EXPAND_FILL
	fill.mouse_filter = Control.MOUSE_FILTER_IGNORE   # a right-click there still opens the close-up
	v.add_child(fill)
	card.tooltip_text = String(b["text"]) + ("\n" + err if err != "" and not built else "") + "\nRight-click to see it up close." + Flavour.tip(Flavour.building(bid, String(town["faction"])))
	if built:
		v.add_child(UIKit.label("Built", 15, UIKit.GOOD))
	elif ruled_out:
		v.add_child(UIKit.label("Ruled out", 15, UIKit.DIM))
	else:
		v.add_child(UIKit.cost_row(b["cost"], _payer, 13))
		var btn := UIKit.button("Build " + bname, _on_build.bind(bid), card.tooltip_text)
		btn.disabled = err != ""
		btn.clip_text = true
		btn.custom_minimum_size = Vector2(inner, 0)
		_fit_text(btn, inner - 22.0)
		v.add_child(btn)
	card.gui_input.connect(_on_card_input.bind(bid))
	return card


## Shrinks a button's words until they fit `w` pixels (a long building's name on a card).
func _fit_text(btn: Button, w: float) -> void:
	var font := btn.get_theme_font("font")
	var fs := btn.get_theme_font_size("font_size")
	while fs > 12 and font != null and font.get_string_size(btn.text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x > w:
		fs -= 1
	btn.add_theme_font_size_override("font_size", fs)


## What a dwelling raises: the troop's name, its numbers and how many muster a week.
func _troop_lines(uid: String, dim: bool) -> Control:
	var u := GameData.unit(uid)
	var v := UIKit.vbox(0)
	v.mouse_filter = Control.MOUSE_FILTER_PASS
	var col := UIKit.DIM if dim else UIKit.PARCHMENT
	var nl := UIKit.label("%s%s" % [u["name"], "  (ranged)" if u["ranged"] else ""], 13, UIKit.DIM if dim else UIKit.GOLD.lightened(0.1))
	nl.clip_text = true
	nl.custom_minimum_size = Vector2(DWELLING_W - 18, 0)
	v.add_child(nl)
	# Two short rows, so a narrow card holds them: attack, defence, health; damage, speed.
	var rows := [[["attack", "%d" % u["attack"], "Attack"], ["defense", "%d" % u["defense"], "Defence"], ["health", "%d" % u["hp"], "Health"]],
		[["damage", "%d-%d" % [u["damage"][0], u["damage"][1]], "Damage"], ["speed", "%d" % u["speed"], "Speed"]]]
	for r: Array in rows:
		var stats := UIKit.hbox(8)
		stats.mouse_filter = Control.MOUSE_FILTER_PASS
		for st: Array in r:
			var il := UIKit.icon_label(st[0], st[1], 12, col, st[2])
			il.add_theme_constant_override("separation", 2)
			stats.add_child(il)
		v.add_child(stats)
	v.add_child(UIKit.cost_line("%d a week ·" % gs.weekly_growth(town, uid), u["cost"], "each", _payer, 12))
	if dim:
		v.modulate = Color(0.7, 0.7, 0.7)
	return v


## A building's picture: Saša's painting if there is one, else the rendered one.
func building_picture(bid: String) -> Texture2D:
	var f := String(town["faction"])
	if bid == "walls" and Art.tex("buildings", "%s_walls" % f) != null:
		return Art.tex("buildings", "%s_walls" % f)
	return TownScene.picture(f, bid)


## Fills `box` with the spot of the town where `bid` stands: its sky and ground, and the
## building on them as the town screen draws it, its windows and fires lit. `margin` is how
## much of the town shows round the building (1 = the building fills the box); `live` keeps
## the clouds drifting and the lights flickering. A painting of the walls fills the box.
func _town_view(box: Control, bid: String, pic: Texture2D, sz: Vector2, margin := 1.12, live := false) -> void:
	var f := String(town["faction"])
	var at := TownScene.place(f, bid)
	if at.size.x <= 0.0 or (bid == "walls" and Art.tex("buildings", "%s_walls" % f) != null):
		var r := Art.rect(pic, sz)
		r.size = sz
		r.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED if bid == "walls" else TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		box.add_child(r)
		return
	# The view: the building's picture with a margin, widened to the box's shape and
	# kept inside the screen.
	var w := minf(maxf(at.size.x * margin, at.size.y * margin * sz.x / sz.y), 520.0 if bid == "walls" else 1600.0)
	var h := w * sz.y / sz.x
	if h > TownScene.SIZE.y:
		h = TownScene.SIZE.y
		w = h * sz.x / sz.y
	var c := at.get_center() + Vector2(0, at.size.y * 0.04)
	var view := Rect2(c - Vector2(w, h) / 2.0, Vector2(w, h))
	view.position = view.position.clamp(Vector2.ZERO, TownScene.SIZE - view.size)
	var k := sz.x / view.size.x
	var spot := TownSpot.new()
	spot.name = "TownSpot"
	spot.faction = f
	spot.pic = pic
	spot.at = at
	spot.live = live
	spot.position = -view.position * k
	spot.scale = Vector2(k, k)
	box.add_child(spot)
	var lit := TownSpot.new()
	lit.name = "TownSpotLights"
	lit.faction = f
	lit.pic = pic
	lit.at = at
	lit.live = live
	lit.lights_only = true
	lit.material = TownLife.glow_material(f)
	lit.position = spot.position
	lit.scale = spot.scale
	box.add_child(lit)


## A spot of the town drawn as TownScene draws it (sky, ground and one building), in the
## town screen's own pixels; its parent moves and scales it to show the part wanted. With
## `lights_only` it draws only the building again, for the glow pass.
class TownSpot:
	extends Node2D
	var faction := ""
	var pic: Texture2D
	var at := Rect2()
	var live := false
	var lights_only := false
	var _t := 0.0

	func _process(delta: float) -> void:
		if live:
			_t += delta
			queue_redraw()

	func _draw() -> void:
		if not lights_only:
			TownGround.draw_sky(self, faction, _t + 40.0, Vector2.ZERO)
			var base := TownGround.picture(faction, "base")
			if base != null:
				draw_texture_rect(base, Rect2(Vector2.ZERO, TownScene.SIZE), false)
		if pic != null:
			draw_texture_rect(pic, at, false)


func _building_icon(b: Dictionary) -> String:
	if b.has("icon"):
		return String(b["icon"])
	if b.has("income_req"):
		return UIKit.res_icon("req", _payer)
	if b.has("siege_defense"):
		return "defense"
	if b.has("teaches"):
		return "power_buff" if int(b["teaches"]) <= 2 else "power_blast"
	if b.get("market", false):
		return "relic_seal"
	return "relics"


# --- Recruiting ----------------------------------------------------------------

func _recruit_section() -> void:
	_section("Recruit", "New units join the garrison.", true)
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
	var card := _card(Vector2(298, 0))
	var h := UIKit.hbox(10)
	card.add_child(h)
	h.add_child(UIKit.portrait_card(Art.unit(uid), "T%d" % u["tier"], u["name"], Vector2(104, 130)))
	var v := UIKit.vbox(3)
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h.add_child(v)
	var nm := UIKit.label(u["name"], 18)
	nm.add_theme_font_override("font", UIKit.caps_font(0))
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
	stats.add_child(UIKit.label(("Shoots %d hexes" % TacticalBattle.unit_range(uid)) if u["ranged"] else "", 13, UIKit.GOLD))
	v.add_child(stats)
	v.add_child(UIKit.cost_line("", u["cost"], "each  ·  %d available" % town["available"].get(uid, 0), _payer))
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
	rb.custom_minimum_size.x = 110
	row.add_child(rb)
	v.add_child(row)
	return card


# --- Garrison and hero -------------------------------------------------------

## One army in the bottom bar: who it is, then its places (UIKit.army_row). A hero in
## the stronghold moves a unit across with a click.
func _army_row(heading: String, army: Array, is_garrison: bool, can_move: bool, hero = null, nobody := false) -> Control:
	var row := UIKit.hbox(10)
	var who := UIKit.vbox(0)
	who.custom_minimum_size.x = ROW_LABEL_W
	who.alignment = BoxContainer.ALIGNMENT_CENTER
	var hl := UIKit.caps(heading, 14, UIKit.GOLD if not nobody else UIKit.DIM)
	hl.clip_text = true
	hl.tooltip_text = "Click a unit to move it across." if can_move else "A hero in the stronghold can take units from the garrison."
	hl.mouse_filter = Control.MOUSE_FILTER_PASS
	who.add_child(hl)
	var sub := ""
	if hero != null:
		sub = "Level %d %s" % [hero["level"], GameData.hero_classes[hero["class_id"]]["name"]]
	elif is_garrison:
		sub = "Holds the walls" if not army.is_empty() else "Empty"
	if sub != "":
		var sl := UIKit.label(sub, 14, UIKit.DIM)
		sl.clip_text = true
		who.add_child(sl)
	if can_move and not army.is_empty():
		var hint := UIKit.label("Click to move across", 13, UIKit.DIM.darkened(0.15))
		hint.clip_text = true
		who.add_child(hint)
	row.add_child(who)
	var hint_line := ("Click: move to the hero" if is_garrison else "Click: move to the garrison") if can_move else ""
	if is_garrison:
		# The stronghold itself stands where a hero's portrait would.
		var keep := UIKit.portrait_card(Art.tex("strongholds", String(town["faction"]) + "_token"), "", String(town["name"]), ARMY_CARD, true)
		row.add_child(UIKit.hover_glow(keep))
	elif hero == null:
		row.add_child(UIKit.empty_slot(ARMY_CARD))
	var on_unit := _on_transfer.bind(is_garrison) if can_move else Callable()
	row.add_child(UIKit.army_row(hero, army, ARMY_CARD, 0, on_unit, Callable(), hint_line))
	if can_move:
		# Keep the words the old buttons had, for keyboard readers and tests.
		var grid := row.get_child(row.get_child_count() - 1)
		var i := 0
		for b in grid.get_children():
			if b is Button and i < army.size():
				var s: Dictionary = army[i]
				b.text = "%d × %s %s" % [s["count"], GameData.unit(s["unit"])["name"], ">>" if is_garrison else "<<"]
				b.clip_text = true
				for c in ["font_color", "font_hover_color", "font_pressed_color", "font_hover_pressed_color", "font_focus_color"]:
					b.add_theme_color_override(c, Color(0, 0, 0, 0))
				i += 1
	return row


# --- Relic vault -----------------------------------------------------------------

## The vault's three relics of the week, and what the visiting hero could sell.
func _vault_section() -> void:
	if not gs.has_vault(town):
		_body.add_child(UIKit.label("Build the %s first." % GameData.building_name("relic_vault", town["faction"]), 16, UIKit.DIM))
		return
	var hero = gs.hero_at(town["pos"])
	var has_hero: bool = hero != null and hero["owner"] == town["owner"]
	_section(GameData.building_name("relic_vault", town["faction"]), "Three relics each week. A hero in the stronghold buys them, and sells spares from the pack for half their worth.", true)
	var flow := HFlowContainer.new()
	flow.add_theme_constant_override("h_separation", 10)
	flow.add_theme_constant_override("v_separation", 10)
	var stock := gs.vault_stock(town)
	for i in stock.size():
		var id: String = stock[i]
		var price := GameState.artifact_price(id)
		var err := ""
		var warn := ""
		if not has_hero:
			err = "A hero must stand in the stronghold."
		elif not gs.can_afford(town["owner"], {"req": price}):
			err = "Not enough %s." % _req
		else:
			warn = GameState.artifact_problem(hero, id)
		flow.add_child(_relic_card(id, {"req": price}, "Buy", _on_buy.bind(i), err, warn))
	if stock.is_empty():
		flow.add_child(UIKit.label("Sold out until next week.", 15, UIKit.DIM))
	_body.add_child(flow)
	if has_hero and not hero.get("pack", []).is_empty():
		_body.add_child(UIKit.label("In %s's pack" % hero["name"], 15, UIKit.PARCHMENT))
		var sell := HFlowContainer.new()
		sell.add_theme_constant_override("h_separation", 10)
		sell.add_theme_constant_override("v_separation", 10)
		for id in hero["pack"]:
			sell.add_child(_relic_card(id, {"req": GameState.artifact_sale_value(id)}, "Sell", _on_sell.bind(id), "", ""))
		_body.add_child(sell)


func _relic_card(id: String, price: Dictionary, verb: String, on_press: Callable, err: String, warn: String) -> Control:
	var a: Dictionary = GameData.artifact(id)
	var card := _card(Vector2(396, 0))
	var h := UIKit.hbox(8)
	card.add_child(h)
	h.add_child(UIKit.relic_tile(id, 68))
	var v := UIKit.vbox(2)
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h.add_child(v)
	v.add_child(UIKit.label(a["name"], 16, UIKit.RARITY.get(a["rarity"], UIKit.PARCHMENT).lightened(0.2)))
	var slot: String = "Wargear" if a["slot"] == "wargear" else String(GameData.artifact_rules["slot_names"].get(a["slot"], a["slot"]))
	v.add_child(UIKit.label("%s · %s" % [slot, GameData.artifact_rules["rarity_names"].get(a["rarity"], a["rarity"])], 13, UIKit.DIM))
	var t := UIKit.label(a["text"], 13, UIKit.DIM)
	t.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	t.custom_minimum_size = Vector2(290, 0)
	v.add_child(t)
	if warn != "":
		var w := UIKit.label(warn, 13, UIKit.BAD)
		w.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		v.add_child(w)
	var row := UIKit.hbox(10)
	row.add_child(UIKit.cost_row(price, _payer, 15, UIKit.GOLD, "+" if verb == "Sell" else ""))
	var b := UIKit.button("%s %s" % [verb, a["name"]], on_press, err)
	b.disabled = err != ""
	row.add_child(b)
	v.add_child(row)
	return card


# --- Heroes ----------------------------------------------------------------------

func _hero_section(faction: Dictionary) -> void:
	_section("Heroes", "Hire a new hero, or bring a fallen one back for free.", true)
	var hire_err := gs.can_hire(town)
	var row := UIKit.hbox(10)
	for cid in faction["hero_classes"]:
		var cls: Dictionary = GameData.hero_classes[cid]
		var card := _card(Vector2(300, 0))
		var h := UIKit.hbox(10)
		card.add_child(h)
		h.add_child(UIKit.portrait_card(Art.hero(cid), "", cls["name"], Vector2(96, 120), true))
		var v := UIKit.vbox(4)
		h.add_child(v)
		var cl := UIKit.label(cls["name"], 18)
		cl.add_theme_font_override("font", UIKit.caps_font(0))
		v.add_child(cl)
		v.add_child(UIKit.label("Starts with %s" % GameData.skills[cls["starting_skill"]]["name"], 13, UIKit.DIM))
		var disc: Dictionary = GameData.disciplines.get(GameData.class_discipline(cid), {})
		if not disc.is_empty():
			var dl := UIKit.label("Powers: %s" % disc["name"], 13, Color(String(disc["color"])).lightened(0.2))
			dl.tooltip_text = disc["text"]
			dl.mouse_filter = Control.MOUSE_FILTER_PASS
			v.add_child(dl)
		v.add_child(UIKit.cost_row({"req": GameData.world["hire_cost"]}, _payer, 15))
		var hb := UIKit.button("Hire %s" % cls["name"], _on_hire.bind(cid), hire_err)
		hb.disabled = hire_err != ""
		v.add_child(hb)
		row.add_child(card)
	for dead in gs.dead_heroes_of(town["owner"]):
		var err := gs.can_revive(town, dead)
		var card := _card(Vector2(300, 0))
		var h := UIKit.hbox(10)
		card.add_child(h)
		var pc := UIKit.portrait_card(Art.hero_of(dead), "L%d" % dead["level"], dead["name"], Vector2(96, 120), true)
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

func _section(text: String, hint := "", first := false) -> void:
	if not first:
		_body.add_child(UIKit.spacer(6))
	_body.add_child(UIKit.heading(text, 17))
	if hint != "":
		var l := UIKit.label(hint, 15, UIKit.DIM)
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		_body.add_child(l)


func _card(min_size: Vector2) -> PanelContainer:
	var p := UIKit.card([12, 10, 12, 10])
	p.custom_minimum_size = min_size
	p.mouse_filter = Control.MOUSE_FILTER_PASS
	return p


## A line of good news in the footer (errors are red, this is green).
func _note(text: String) -> void:
	_status.add_theme_color_override("font_color", UIKit.GOOD)
	_status.text = text


func _done(err: String, ok_sfx := "ui_click") -> void:
	_status.add_theme_color_override("font_color", UIKit.BAD)
	_status.text = err
	if err != "":
		Audio.sfx("ui_deny")
	elif not Audio.sfx(ok_sfx):
		Audio.sfx("ui_click")
	changed.emit()
	refresh()


func _on_build(bid: String) -> void:
	var b := GameData.building(bid)
	if b.has("blocks") and ask.is_valid() and gs.can_build(town, bid) == "":
		_asking = true
		var pick: int = await ask.call("Raise the %s?" % GameData.building_name(bid, town["faction"]), _choice_text(bid), ["Build it", "Not yet"], _choice_art(bid))
		if not is_inside_tree():
			return
		_asking = false
		if pick != 0:
			return
	var visitor = gs.hero_at(town["pos"])
	var knew: int = visitor.get("powers", []).size() if visitor != null else 0
	var err := gs.build(town, bid)
	if err == "":
		close_panel()
	_done(err, "build")
	if err == "":
		_note("%s rises in %s." % [GameData.building_name(bid, town["faction"]), town["name"]])
	if err == "" and visitor != null and visitor.get("powers", []).size() > knew:
		var names: Array = visitor["powers"].slice(knew).map(func(id): return String(GameData.powers[id]["name"]))
		_note("%s studies there and masters %s." % [visitor["name"], ", ".join(names)])


func _choice_text(bid: String) -> String:
	var other: String = GameData.building(bid)["blocks"]
	var mine: Array = GameData.dwelling_units(town["faction"], bid).map(func(u): return String(GameData.unit(u)["name"]))
	var theirs: Array = GameData.dwelling_units(town["faction"], other).map(func(u): return String(GameData.unit(u)["name"]))
	return "[center]This stronghold will muster [color=#c9ae78]%s[/color].\n\nThe [b]%s[/b] can then never be built here, and %s will never serve this stronghold.[/center]" % [
		" and ".join(mine), GameData.building_name(other, town["faction"]), " and ".join(theirs)]


## The two troops of a dwelling choice side by side: the chosen one bright, the other dark.
func _choice_art(bid: String) -> Control:
	var row := UIKit.hbox(26)
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	var other: String = GameData.building(bid)["blocks"]
	for pair in [[bid, true], [other, false]]:
		var col := UIKit.vbox(4)
		for uid in GameData.dwelling_units(town["faction"], pair[0]):
			var pc := UIKit.portrait_card(Art.unit(uid), "", GameData.unit(uid)["name"], Vector2(150, 188), pair[1])
			if not pair[1]:
				pc.modulate = Color(0.42, 0.4, 0.4)
			col.add_child(pc)
		var cap := UIKit.label(GameData.building_name(pair[0], town["faction"]), 15, UIKit.GOLD if pair[1] else UIKit.DIM)
		cap.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		col.add_child(cap)
		var fate := UIKit.label("Chosen" if pair[1] else "Ruled out for good", 13, UIKit.GOOD if pair[1] else UIKit.BAD)
		fate.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		col.add_child(fate)
		row.add_child(col)
	return row


func _on_buy(index: int) -> void:
	var hero = gs.hero_at(town["pos"])
	if hero == null:
		return
	_done(gs.buy_artifact(town, hero, index), "pickup")


func _on_sell(artifact_id: String) -> void:
	var hero = gs.hero_at(town["pos"])
	if hero == null:
		return
	_done(gs.sell_artifact(town, hero, artifact_id), "gold")


func _on_recruit(uid: String) -> void:
	if not _counts.has(uid):
		return  # a button of a panel that has been closed
	_done(gs.recruit(town, uid, int(_counts[uid].value)), "recruit")


func _on_transfer(index: int, from_garrison: bool) -> void:
	var hero = gs.hero_at(town["pos"])
	if hero == null:
		return
	_done(gs.transfer_stack(town, hero, from_garrison, index), "transfer")


func _on_hire(cid: String) -> void:
	_done(gs.hire_hero(town, cid), "hire")


func _on_revive(hero_id: int) -> void:
	_done(gs.revive_hero(town, gs.hero_by_id(hero_id)), "revive")


# --- A building up close (right-click in the build list) ----------------------------------

func _on_card_input(event: InputEvent, bid: String) -> void:
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_RIGHT:
		show_close_up(bid)
		accept_event()


## Shows `bid` up close in a window over the build list: the building large where it stands
## in the town, its windows lit and the clouds passing, the troops it musters standing before
## it, and what it does and costs. Any click or Esc closes it; held down, the right button
## closes it when let go, as in Heroes.
func show_close_up(bid: String) -> void:
	close_close_up()
	_zoom_since = Time.get_ticks_msec()
	var f := String(town["faction"])
	var b := GameData.building(bid)
	var bname := GameData.building_name(bid, f)
	_zoom = Control.new()
	_zoom.name = "CloseUp"
	_zoom.size = TownScene.SIZE
	add_child(_zoom)
	var dim := ColorRect.new()
	dim.color = Color(0, 0, 0, 0.5)
	dim.size = TownScene.SIZE
	dim.gui_input.connect(func(e: InputEvent):
		if e is InputEventMouseButton and e.pressed:
			close_close_up())
	_zoom.add_child(dim)
	var win := UIKit.window(bname)
	win.name = "CloseUpWindow"
	win.mouse_filter = Control.MOUSE_FILTER_STOP
	win.gui_input.connect(func(e: InputEvent):
		if e is InputEventMouseButton and e.pressed:
			close_close_up())
	_zoom.add_child(win)
	var row := UIKit.hbox(20)
	win.add_child(row)
	# The building where it stands, large.
	var sz := ZOOM_VIEW
	var box := Control.new()
	box.custom_minimum_size = sz
	box.clip_contents = true
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var pic := building_picture(bid)
	if pic != null and TownScene.place(f, bid).size.x > 0.0:
		_town_view(box, bid, pic, sz, 1.45, true)
	else:
		# No picture of it in the town yet: the town's sky and ground, and its sign.
		var spot := TownSpot.new()
		spot.faction = f
		spot.live = true
		var k := sz.x / 820.0
		spot.scale = Vector2(k, k)
		spot.position = -Vector2(390, 240) * k
		box.add_child(spot)
		var ic := Art.rect(pic if pic != null else Art.icon(_building_icon(b)), sz * 0.6)
		ic.size = sz * 0.6
		ic.position = sz * 0.2
		ic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		ic.mouse_filter = Control.MOUSE_FILTER_IGNORE
		box.add_child(ic)
	var grows: Array = GameData.dwelling_units(f, bid)
	# Its troops before it, one at each side, turned towards each other.
	for i in grows.size():
		var fig := TroopFigure.make(String(grows[i]), sz.y * 0.44)
		if fig == null:
			continue
		fig.name = "Troop_" + String(grows[i])
		var left := i == 0
		fig.size = Vector2(sz.x * 0.3, sz.y * 0.5)
		fig.position = Vector2(sz.x * (0.02 if left else 0.68), sz.y * 0.5)
		fig.face = 1.0 if left else -1.0
		box.add_child(fig)
	var framed := Control.new()
	framed.custom_minimum_size = sz
	framed.mouse_filter = Control.MOUSE_FILTER_IGNORE
	framed.add_child(box)
	framed.add_child(UIKit.overlay_frame("frame_unit"))
	row.add_child(framed)
	# What it does, what it musters and what it costs.
	var col := UIKit.vbox(8)
	col.custom_minimum_size = Vector2(ZOOM_TEXT_W, 0)
	var t := UIKit.label(String(b["text"]), 17, UIKit.PARCHMENT)
	t.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	t.custom_minimum_size = Vector2(ZOOM_TEXT_W, 0)
	col.add_child(t)
	var said := Flavour.building(bid, f)
	if said != "":
		col.add_child(Flavour.label(said, ZOOM_TEXT_W, 16))
	for uid in grows:
		var u := GameData.unit(uid)
		col.add_child(UIKit.spacer(2))
		var nl := UIKit.label("%s%s" % [u["name"], "  (ranged)" if u["ranged"] else ""], 17, UIKit.GOLD)
		nl.add_theme_font_override("font", UIKit.caps_font(0))
		col.add_child(nl)
		var stats := UIKit.hbox(12)
		stats.add_child(UIKit.icon_label("attack", "%d" % u["attack"], 15, UIKit.PARCHMENT, "Attack"))
		stats.add_child(UIKit.icon_label("defense", "%d" % u["defense"], 15, UIKit.PARCHMENT, "Defence"))
		stats.add_child(UIKit.icon_label("health", "%d" % u["hp"], 15, UIKit.PARCHMENT, "Health"))
		stats.add_child(UIKit.icon_label("damage", "%d-%d" % [u["damage"][0], u["damage"][1]], 15, UIKit.PARCHMENT, "Damage"))
		stats.add_child(UIKit.icon_label("speed", "%d" % u["speed"], 15, UIKit.PARCHMENT, "Speed"))
		col.add_child(stats)
		col.add_child(UIKit.cost_line("%d a week  ·" % gs.weekly_growth(town, uid), u["cost"], "each", _payer, 14))
	var fill := Control.new()
	fill.name = "Fill"
	fill.size_flags_vertical = Control.SIZE_EXPAND_FILL
	fill.mouse_filter = Control.MOUSE_FILTER_IGNORE   # a click there still closes the window
	col.add_child(fill)
	var err := gs.can_build(town, bid)
	if town["buildings"].has(bid):
		col.add_child(UIKit.label("Built", 17, UIKit.GOOD))
	elif err.begins_with("Ruled out"):
		col.add_child(UIKit.label("Ruled out", 17, UIKit.DIM))
	else:
		col.add_child(UIKit.cost_row(b["cost"], _payer, 16))
		if err != "":
			var el := UIKit.label(err, 14, UIKit.BAD)
			el.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			el.custom_minimum_size = Vector2(ZOOM_TEXT_W, 0)
			col.add_child(el)
	col.add_child(UIKit.label("Click anywhere or press Esc to close.", 13, UIKit.DIM))
	row.add_child(col)
	win.reset_size()
	win.position = ((TownScene.SIZE - win.size) / 2.0).round()
	ScreenFade.pop(win)
	Audio.sfx("ui_open")


## Closes the close-up window, if one is open.
func close_close_up() -> void:
	if _zoom == null:
		return
	remove_child(_zoom)
	_zoom.queue_free()
	_zoom = null


func _input(event: InputEvent) -> void:
	# The right button held down on a building and let go: the look is over.
	if _zoom != null and event is InputEventMouseButton and not event.pressed and event.button_index == MOUSE_BUTTON_RIGHT \
			and Time.get_ticks_msec() - _zoom_since > HOLD_MS:
		close_close_up()
		get_viewport().set_input_as_handled()


## A unit's battle model standing still and breathing (FigureRig), for the close-up.
class TroopFigure:
	extends Control
	var rig: FigureRig
	var tok: TownLife.LifeToken
	var h := 200.0
	var face := 1.0
	var _t := 0.0

	## A figure of `uid` `height` pixels tall, or null when the unit has no model or cut-out.
	static func make(uid: String, height: float) -> TroopFigure:
		var fig := Art.figure(uid)
		var r: FigureRig = null
		if not fig.is_empty():
			r = FigureRig.from_sheet(fig, 1, Art.figure_masks(uid))
		elif Art.cutout(uid) != null:
			var row := Art.cutout_row(uid)
			r = FigureRig.from_cutout(Art.cutout(uid), Art.cutout_mask(uid), float(row.get("face", 1)), 1)
		if r == null:
			return null
		var f := TroopFigure.new()
		f.rig = r
		f.tok = TownLife.LifeToken.new()
		f.h = height
		f.mouse_filter = Control.MOUSE_FILTER_IGNORE
		return f

	func _process(delta: float) -> void:
		_t += delta
		queue_redraw()

	func _draw() -> void:
		tok.face = face
		var feet := Vector2(size.x / 2.0, size.y - 6.0)
		draw_set_transform(feet + Vector2(h * 0.06, 0), 0.0, Vector2(1.0, 0.28))
		draw_circle(Vector2.ZERO, h * 0.3, Color(0, 0, 0, 0.4))
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
		tok.pos = feet
		rig.draw(self, tok, feet, h, size.x, 40.0, _t, 1.0, Color(0.05, 0.03, 0.02, 0.6))
