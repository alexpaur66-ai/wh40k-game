class_name NewGameSetup
extends RefCounted
## The "A new crusade" window on the title screen (decision 0029): the map, and for each
## of its seats who plays it (a person, the computer at a level, or nobody, which leaves
## its stronghold to a neutral garrison), the faction, hero, sub-faction, team and
## handicap. "Begin the Crusade" hands the choices to main._start_new(map_id, setups).

const INCOME_PCTS := [75, 100, 125, 150]
const ARMY_PCTS := [100, 150, 200]
const ARMY_WORDS := ["Usual army", "Army +50%", "Double army"]
const TEAM_IDS := [100, 101, 102]   # "Team 1".. as team numbers; "Alone" plays as its own seat
const TEAM_WORDS := ["Team 1", "Team 2", "Team 3", "Alone"]

var main: Node
var panel: PanelContainer
var map_pick: OptionButton
var map_text: Label
var seats_box: VBoxContainer
var rows: Array = []
var begin: Button
var hint: Label
var _kept: Array = []   # what each seat was set to, kept when another map is picked


## Builds the window on `parent` and returns it.
static func build(main_node: Node, parent: Control) -> PanelContainer:
	var s := NewGameSetup.new()
	s.main = main_node
	s._build(parent)
	s.panel.set_meta("setup", s)   # the window keeps this alive
	return s.panel


func _build(parent: Control) -> void:
	panel = UIKit.window("A new crusade")
	panel.anchor_left = 1.0
	panel.anchor_right = 1.0
	panel.anchor_top = 0.5
	panel.anchor_bottom = 0.5
	panel.offset_left = -840
	panel.offset_right = -40
	panel.offset_top = 0
	panel.offset_bottom = 0
	panel.grow_vertical = Control.GROW_DIRECTION_BOTH  # hugs its content, centred
	panel.grow_horizontal = Control.GROW_DIRECTION_BEGIN  # wider rows push it left, never off the screen
	parent.add_child(panel)
	if DisplayServer.get_name() != "headless":
		panel.modulate.a = 0.0
		var pt := panel.create_tween()
		pt.tween_interval(0.5)
		pt.tween_property(panel, "modulate:a", 1.0, 0.6).set_trans(Tween.TRANS_SINE)
	var v := UIKit.vbox(6)
	panel.add_child(v)

	var top := UIKit.hbox(10)
	v.add_child(top)
	var map_label := UIKit.caps("Map", 16, UIKit.GOLD)
	map_label.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	top.add_child(map_label)
	map_pick = OptionButton.new()
	map_pick.custom_minimum_size = Vector2(380, 0)
	map_pick.tooltip_text = "Where the war is fought. Larger maps make longer games."
	for id in GameData.SKIRMISH_MAPS:
		var m := GameData.load_map(id)
		map_pick.add_item("%s  ·  %s, %d players" % [m["name"], String(m.get("size", "medium")), GameData.map_seats(m)])
		map_pick.set_item_metadata(map_pick.item_count - 1, id)
		if id == GameData.DEFAULT_MAP:
			map_pick.selected = map_pick.item_count - 1
	top.add_child(map_pick)
	map_text = UIKit.label("", 15, UIKit.DIM)
	map_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	map_text.custom_minimum_size = Vector2(720, 0)
	v.add_child(map_text)
	v.add_child(UIKit.rule())

	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.custom_minimum_size = Vector2(0, 0)
	v.add_child(scroll)
	seats_box = UIKit.vbox(6)
	seats_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(seats_box)

	v.add_child(UIKit.rule())
	hint = UIKit.label("", 15, UIKit.DIM)
	hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	hint.custom_minimum_size = Vector2(720, 0)
	v.add_child(hint)
	begin = UIKit.button("Begin the Crusade", _on_begin)
	UIKit.make_primary(begin)
	begin.size_flags_horizontal = Control.SIZE_SHRINK_END
	v.add_child(begin)
	map_pick.item_selected.connect(func(_i): _fill_seats(scroll))
	_fill_seats(scroll)
	Hints.show_at_title(main, "new_game", panel)


func map_id() -> String:
	return String(map_pick.get_item_metadata(map_pick.selected))


## Rebuilds the seat rows for the map picked, keeping what each seat was set to.
func _fill_seats(scroll: ScrollContainer) -> void:
	_keep()
	UIKit.clear(seats_box)
	rows = []
	var m := GameData.load_map(map_id())
	map_text.text = String(m["description"])
	var seats := GameData.map_seats(m)
	panel.offset_left = -1000 if seats > 2 else -840   # four seats: one row of pickers each, a wider window
	var suggested: Array = m.get("teams", [])
	for i in seats:
		if i > 0:
			seats_box.add_child(UIKit.rule())
		var team := TEAM_WORDS.size() - 1   # alone
		for t in suggested.size():
			for seat_no in suggested[t]:
				if int(seat_no) == i:
					team = t
		rows.append(_seat_row(i, seats, team))
	# The rows as tall as they need; on a small screen the list scrolls.
	var vp: Vector2 = main.get_viewport().get_visible_rect().size if main.get_viewport() != null else Vector2(1600, 900)
	scroll.custom_minimum_size.y = minf(seats_box.get_combined_minimum_size().y + 4.0, vp.y - 340.0)
	_check()


func _seat_row(i: int, seats: int, team: int) -> Dictionary:
	var kept: Dictionary = _kept[i] if i < _kept.size() else {}
	var factions := GameData.faction_ids()
	var compact := seats > 2
	# Each player's row over a faint wash of the faction's painting (decision 0028).
	var row_box := MarginContainer.new()
	seats_box.add_child(row_box)
	var wash := Control.new()
	wash.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row_box.add_child(wash)
	var row := UIKit.hbox(12)
	row_box.add_child(row)
	var pic_holder := Control.new()
	pic_holder.custom_minimum_size = Vector2(66, 84) if compact else Vector2(96, 120)
	row.add_child(pic_holder)
	var col := UIKit.vbox(3 if compact else 5)
	col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(col)
	var top := UIKit.hbox(8)
	col.add_child(top)
	var em := TextureRect.new()
	em.custom_minimum_size = Vector2(36, 36)
	em.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	em.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	top.add_child(em)
	var seat := UIKit.caps("Player %d" % (i + 1), 16, UIKit.GOLD)
	seat.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	top.add_child(seat)
	var name_edit := LineEdit.new()
	name_edit.text = String(kept.get("name", "Player %d" % (i + 1)))
	name_edit.custom_minimum_size = Vector2(160, 0)
	top.add_child(name_edit)
	# Who plays this seat: a person at this PC, the computer at a level, or (past the
	# first two) nobody, which leaves its stronghold to a neutral garrison.
	var who := OptionButton.new()
	who.add_item("Human")
	for lid: String in AIPlayer.level_ids():
		who.add_item("Computer: %s" % AIPlayer.level(lid)["name"])
		who.set_item_tooltip(who.item_count - 1, String(AIPlayer.level(lid).get("text", "")))
	if i >= 2:
		who.add_item("Nobody")
		who.set_item_tooltip(who.item_count - 1, "Nobody plays here: a neutral garrison holds this stronghold, for anyone to take.")
	var default_who := 0 if i < 2 else 1 + AIPlayer.level_ids().find(String(AIPlayer.config()["default"]))
	who.selected = clampi(int(kept.get("who", default_who)), 0, who.item_count - 1)
	who.custom_minimum_size = Vector2(180, 0)
	who.tooltip_text = "A person at this PC, or the computer."
	top.add_child(who)
	var team_pick := OptionButton.new()
	for w in TEAM_WORDS:
		team_pick.add_item(w)
	team_pick.selected = team if seats > 2 else TEAM_WORDS.size() - 1   # each map suggests its own teams
	team_pick.tooltip_text = "Players of one team are allies: they share their sight, never fight each other and win together."
	team_pick.visible = seats > 2
	top.add_child(team_pick)

	var picks := UIKit.hbox(6 if compact else 8)
	col.add_child(picks)
	var fac := OptionButton.new()
	for f in factions:
		fac.add_item(GameData.factions[f]["name"])
	fac.selected = int(kept.get("faction", [1, 0, 2, 3][i % 4]))
	fac.custom_minimum_size = Vector2(150 if compact else 180, 0)
	picks.add_child(fac)
	var cls := OptionButton.new()
	cls.custom_minimum_size = Vector2(110 if compact else 140, 0)
	picks.add_child(cls)
	var sub := OptionButton.new()
	sub.custom_minimum_size = Vector2(150 if compact else 180, 0)
	picks.add_child(sub)

	# The handicap: a share more or less income every day, a larger army to start with.
	# With four seats it sits beside the pickers, so that every row fits on the screen.
	var hand := picks
	if not compact:
		hand = UIKit.hbox(8)
		col.add_child(hand)
	var income := OptionButton.new()
	for p in INCOME_PCTS:
		income.add_item("Income %d%%" % p)
	income.selected = int(kept.get("income", INCOME_PCTS.find(100)))
	income.tooltip_text = "Handicap: this player's daily income, in percent. Give the less practised player more."
	hand.add_child(income)
	var army := OptionButton.new()
	for w in ARMY_WORDS:
		army.add_item(w)
	army.selected = int(kept.get("army", 0))
	army.tooltip_text = "Handicap: a larger army for this player's hero on the first day."
	hand.add_child(army)
	# The sub-faction's look beside its words; with four seats the words are the picker's tooltip.
	var sub_line := UIKit.hbox(10)
	sub_line.visible = not compact
	col.add_child(sub_line)
	var sub_pic := Control.new()
	sub_pic.custom_minimum_size = Vector2(64, 80)
	sub_line.add_child(sub_pic)
	var sub_text := UIKit.label("", 14, UIKit.DIM)
	sub_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	sub_text.custom_minimum_size = Vector2(480, 0)
	sub_text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sub_text.max_lines_visible = 4
	sub_line.add_child(sub_text)

	var r := {"seat": i, "name": name_edit, "faction": fac, "class": cls, "subfaction": sub, "who": who, "team": team_pick, "income": income, "army": army}
	var show_bonus := func():
		var fid: String = factions[fac.selected]
		var sid: String = GameData.subfaction_ids(fid)[maxi(sub.selected, 0)]
		var sd := GameData.subfaction(fid, sid)
		sub_text.text = "%s: %s" % [sd["bonus"], sd["text"]]
		sub.tooltip_text = sub_text.text + Flavour.tip(Flavour.subfaction(sid))
		if not compact:
			UIKit.clear(sub_pic)
			var sc := WindowArt.subfaction_card(fid, sid, Vector2(64, 80))
			if sc != null:
				sub_pic.add_child(sc)
		WindowArt.fill_wash(wash, fid, sub.selected, 0.32)
		var lvl := who.selected - 1
		if lvl >= 0 and lvl < AIPlayer.level_ids().size():
			sub_text.text = "Computer: %s  %s" % [String(AIPlayer.level(AIPlayer.level_ids()[lvl]).get("text", "")), sub_text.text]
		var empty := _is_empty(r)
		for c in [name_edit, fac, cls, sub, team_pick, income, army]:
			(c as Control).modulate.a = 0.4 if empty else 1.0
		if empty:
			sub_text.text = "Nobody plays here: a neutral garrison holds this stronghold, for anyone to take."
	var show_pic := func():
		var fid: String = factions[fac.selected]
		var cid: String = GameData.factions[fid]["hero_classes"][maxi(cls.selected, 0)]
		UIKit.clear(pic_holder)
		pic_holder.add_child(UIKit.portrait_card(Art.hero(cid), "", GameData.hero_classes[cid]["name"], pic_holder.custom_minimum_size, true))
		em.texture = Art.emblem(fid)
		seat.add_theme_color_override("font_color", UIKit.faction_text(fid))
	var fill_choices := func(first: bool):
		var fid: String = factions[fac.selected]
		cls.clear()
		for c in GameData.factions[fid]["hero_classes"]:
			cls.add_item(GameData.hero_classes[c]["name"])
		sub.clear()
		for sid in GameData.subfaction_ids(fid):
			sub.add_item(GameData.subfaction(fid, sid)["name"])
		if first:
			cls.selected = clampi(int(kept.get("class", 0)), 0, cls.item_count - 1)
			sub.selected = clampi(int(kept.get("subfaction", 0)), 0, sub.item_count - 1)
		show_bonus.call()
		show_pic.call()
	fill_choices.call(true)
	fac.item_selected.connect(func(_i): fill_choices.call(false))
	cls.item_selected.connect(func(_i): show_pic.call())
	sub.item_selected.connect(func(_i): show_bonus.call())
	who.item_selected.connect(func(_i):
		show_bonus.call()
		_check())
	team_pick.item_selected.connect(func(_i): _check())
	return r


func _is_empty(r: Dictionary) -> bool:
	var who: OptionButton = r["who"]
	return who.get_item_text(who.selected) == "Nobody"


func _keep() -> void:
	for r in rows:
		var i: int = r["seat"]
		while _kept.size() <= i:
			_kept.append({})
		_kept[i] = {"name": r["name"].text, "who": r["who"].selected, "faction": r["faction"].selected, "class": r["class"].selected,
			"subfaction": r["subfaction"].selected, "income": r["income"].selected, "army": r["army"].selected}


## The team number of a row: one of the shared teams, or its own seat when alone.
func _team(r: Dictionary) -> int:
	var t: int = r["team"].selected
	return TEAM_IDS[t] if t < TEAM_IDS.size() else int(r["seat"])


## Someone has to be at the keyboard, two sides must be in the game, and the teams
## must leave somebody to fight.
func _check() -> void:
	var humans := 0
	var players := 0
	var teams := {}
	for r in rows:
		if _is_empty(r):
			continue
		players += 1
		teams[_team(r)] = true
		if r["who"].selected == 0:
			humans += 1
	var why := ""
	if humans == 0:
		why = "At least one player must be human."
	elif players < 2:
		why = "At least two players must take part."
	elif teams.size() < 2:
		why = "Everyone is on one team: put someone on another, or alone."
	begin.disabled = why != ""
	begin.tooltip_text = why
	var line := "Hotseat: take turns at this PC. The map hides between turns. Against the computer it stays open."
	if rows.size() > 2:
		line = "Players on one team are allies: they share the map, never fight each other and win together. People who are all on one team play on one open map."
	hint.text = line if why == "" else why


func _on_begin() -> void:
	if begin.disabled:
		return
	var factions := GameData.faction_ids()
	var setups: Array = []
	for r in rows:
		if _is_empty(r):
			continue
		var fid: String = factions[r["faction"].selected]
		var sub_id: String = GameData.subfaction_ids(fid)[r["subfaction"].selected]
		var player_name: String = r["name"].text.strip_edges()
		var lvl: int = r["who"].selected - 1
		if lvl >= 0 and (player_name == "" or player_name.begins_with("Player ")):
			player_name = String(GameData.subfaction(fid, sub_id)["name"])   # a computer goes by its colours
		setups.append({
			"name": player_name if player_name != "" else "Commander",
			"faction": fid,
			"hero_class": GameData.factions[fid]["hero_classes"][r["class"].selected],
			"subfaction": sub_id,
			"ai": "" if lvl < 0 else String(AIPlayer.level_ids()[lvl]),
			"seat": int(r["seat"]),
			"team": _team(r),
			"income_pct": INCOME_PCTS[r["income"].selected],
			"army_pct": ARMY_PCTS[r["army"].selected],
		})
	main._start_new(map_id(), setups)
