class_name TownWindow
extends PanelContainer
## Stronghold screen: build, recruit, move units between garrison and hero, hire heroes.

signal closed
signal changed

var gs: GameState
var town: Dictionary
var _body: VBoxContainer
var _status: Label
var _counts := {}
var _req := "Req"


func setup(state: GameState, t: Dictionary) -> void:
	gs = state
	town = t
	theme = UIKit.theme()
	custom_minimum_size = Vector2(980, 0)
	var outer := UIKit.vbox(8)
	add_child(outer)
	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size = Vector2(960, 720)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	outer.add_child(scroll)
	_body = UIKit.vbox(10)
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
	var faction: Dictionary = GameData.factions[town["faction"]]
	var res: Dictionary = gs.player(town["owner"])["res"]
	_body.add_child(UIKit.title("%s  ·  %s" % [town["name"], faction["name"]], 26))
	_body.add_child(UIKit.label(faction["flavour"], 14, UIKit.DIM))
	var cur := GameData.currency(gs.player(town["owner"])["faction"])
	_req = "Teef" if cur == "Teef" else "Req"
	_body.add_child(UIKit.label("Treasury: %d %s · %d Promethium · %d Relics" % [res["req"], cur, res["prom"], res["relics"]], 16, UIKit.GOLD))

	_section("Buildings" + ("  (already built today)" if town["built_today"] else ""))
	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 12)
	grid.add_theme_constant_override("v_separation", 6)
	for bid in _building_order():
		var b := GameData.building(bid)
		var row := UIKit.hbox()
		row.custom_minimum_size = Vector2(460, 0)
		var name := String(b["name"])
		var grows: Array = []
		for uid in GameData.dwelling_units(town["faction"], bid):
			grows.append(GameData.unit(uid)["name"])
		if not grows.is_empty():
			name += " – " + " & ".join(grows)
		var err := gs.can_build(town, bid)
		if town["buildings"].has(bid):
			row.add_child(UIKit.label("[Built] " + name, 15, UIKit.GOOD))
		elif err.begins_with("Ruled out"):
			row.add_child(UIKit.label("[Ruled out] " + name, 15, UIKit.DIM))
		else:
			var btn := UIKit.button("Build %s (%s)" % [name, UIKit.cost_text(b["cost"], _req)], _on_build.bind(bid), b["text"] + ("\n" + err if err != "" else ""))
			btn.disabled = err != ""
			row.add_child(btn)
		grid.add_child(row)
	_body.add_child(grid)

	_section("Recruit (units join the garrison)")
	for uid in gs.recruitable_units(town):
		var u := GameData.unit(uid)
		var row := UIKit.hbox()
		var info := UIKit.label("T%d %s   Atk %d  Def %d  HP %d  Dmg %d-%d  Spd %d%s" % [u["tier"], u["name"], u["attack"], u["defense"], u["hp"], u["damage"][0], u["damage"][1], u["speed"], "  Ranged" if u["ranged"] else ""], 15)
		info.custom_minimum_size = Vector2(470, 0)
		row.add_child(info)
		row.add_child(UIKit.label("Avail %d" % town["available"].get(uid, 0), 15, UIKit.GOLD))
		row.add_child(UIKit.label(UIKit.cost_text(u["cost"], _req) + " each", 14, UIKit.DIM))
		var mx := gs.max_recruit(town, uid)
		var spin := SpinBox.new()
		spin.min_value = 0
		spin.max_value = mx
		spin.value = mx
		spin.custom_minimum_size = Vector2(90, 0)
		_counts[uid] = spin
		row.add_child(spin)
		var rb := UIKit.button("Recruit", _on_recruit.bind(uid))
		rb.disabled = mx <= 0
		row.add_child(rb)
		_body.add_child(row)

	var hero = gs.hero_at(town["pos"])
	_section("Garrison and visiting hero (click a unit to move it across)")
	var cols := UIKit.hbox(24)
	cols.add_child(_army_column("Garrison", town["garrison"], true, hero != null))
	if hero != null and hero["owner"] == town["owner"]:
		cols.add_child(_army_column(hero["name"], hero["army"], false, true))
	else:
		cols.add_child(UIKit.label("No hero in the stronghold.", 15, UIKit.DIM))
	_body.add_child(cols)

	_section("Heroes")
	var hire_err := gs.can_hire(town)
	var hrow := UIKit.hbox()
	for cid in faction["hero_classes"]:
		var cls: Dictionary = GameData.hero_classes[cid]
		var hb := UIKit.button("Hire %s (%d %s)" % [cls["name"], GameData.world["hire_cost"], _req], _on_hire.bind(cid), "Starts with %s. %s" % [GameData.skills[cls["starting_skill"]]["name"], hire_err])
		hb.disabled = hire_err != ""
		hrow.add_child(hb)
	_body.add_child(hrow)
	for dead in gs.dead_heroes_of(town["owner"]):
		var err := gs.can_revive(town, dead)
		var rb := UIKit.button("Revive %s, level %d (free)" % [dead["name"], dead["level"]], _on_revive.bind(dead["id"]), err)
		rb.disabled = err != ""
		_body.add_child(rb)


## Grid order: each tier's two dwellings side by side, other buildings fill the gaps.
func _building_order() -> Array:
	var others: Array = []
	for bid in GameData.world["buildings"]:
		if not GameData.building(bid).has("tier"):
			others.append(bid)
	var out: Array = ["dwelling_1", others.pop_front() if not others.is_empty() else ""]
	for tier in range(2, 5):
		out.append_array(["dwelling_%d" % tier, "dwelling_%db" % tier])
	out.append_array(others)
	return out.filter(func(bid): return bid != "")


func _section(text: String) -> void:
	var sep := HSeparator.new()
	_body.add_child(sep)
	_body.add_child(UIKit.label(text, 18, UIKit.GOLD))


func _army_column(heading: String, army: Array, is_garrison: bool, can_move: bool) -> VBoxContainer:
	var v := UIKit.vbox(4)
	v.custom_minimum_size = Vector2(420, 0)
	v.add_child(UIKit.label(heading, 16, UIKit.PARCHMENT))
	if army.is_empty():
		v.add_child(UIKit.label("(empty)", 14, UIKit.DIM))
	for i in army.size():
		var s: Dictionary = army[i]
		var b := UIKit.button("%d × %s  %s" % [s["count"], GameData.unit(s["unit"])["name"], ">>" if is_garrison else "<<"], _on_transfer.bind(is_garrison, i))
		b.disabled = not can_move
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		v.add_child(b)
	return v


func _done(err: String, ok_sfx := "") -> void:
	Audio.sfx("ui_deny" if err != "" else ok_sfx)
	_status.text = err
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
	_done(gs.transfer_stack(town, hero, from_garrison, index), "transfer")


func _on_hire(cid: String) -> void:
	_done(gs.hire_hero(town, cid), "hire")


func _on_revive(hero_id: int) -> void:
	_done(gs.revive_hero(town, gs.hero_by_id(hero_id)), "revive")
