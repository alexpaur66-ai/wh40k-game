class_name CampaignScreen
extends Control
## The title screen's campaign page: two players pick their factions and name their
## heroes, or carry on with the saved campaign. One of the two can be given to the
## computer. Opened by CampaignScreen.open(main).

## Said under a side the computer plays, for as long as it is true of the computer player
## (docs/decisions/0013-campaign.md, "The computer in a seat").
const COMPUTER_NOTE := "It plays a chapter as it plays any other map. It knows nothing of the chapter's story objective or special rule, and completes the objective only by the way."

var main: Node
var _factions: Array = []
var _rows: Array = []   # per player: {"name", "who", "faction", "subfaction", "hero"}: the row's controls
var _problem: Label
var _begin: Button


static func open(main_node: Node) -> CampaignScreen:
	var s := CampaignScreen.new()
	s.main = main_node
	main_node.modal_count += 1
	main_node.overlay.add_child(s)
	return s


func _ready() -> void:
	Campaign.ensure_loaded()
	theme = UIKit.theme()
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_factions = GameData.faction_ids()
	UIKit.backdrop(self, Art.tex("screens", CampaignUI.TITLE_ART), 0.45, true)
	add_child(UIKit.ember_layer(40))
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(center)
	var panel := UIKit.panel()
	center.add_child(panel)
	var v := UIKit.vbox(10)
	v.custom_minimum_size = Vector2(1000, 0)
	panel.add_child(v)

	v.add_child(UIKit.title("The campaign: %s" % Campaign.data["title"], 32))
	var total := int(Campaign.data.get("chapters_total", Campaign.chapter_count()))
	var count_word: String = ["No", "One", "Two", "Three", "Four", "Five", "Six", "Seven", "Eight", "Nine"][total] if total < 10 else str(total)
	var intro := "%s linked chapters on the shrine world %s, for two players at this PC or for one against the computer. Each side leads one hero through the whole war: what the hero learns and wins in one chapter stays for the next. Each side reads the story in its own voice." % [count_word, Campaign.data["world"]]
	if Campaign.chapter_count() < total:
		intro += " This build of the game holds chapter%s of %d." % [" 1" if Campaign.chapter_count() == 1 else "s 1 to %d" % Campaign.chapter_count(), total]
	var intro_label := UIKit.label(intro, 16, UIKit.DIM)
	intro_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	v.add_child(intro_label)
	v.add_child(UIKit.rule())

	for i in 2:
		v.add_child(_player_row(i))
		v.add_child(UIKit.rule())

	_problem = UIKit.label("", 16, UIKit.BAD)
	v.add_child(_problem)
	var buttons := UIKit.hbox(12)
	buttons.add_child(UIKit.button("Back", close))
	var gap := Control.new()
	gap.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	buttons.add_child(gap)
	var cont := UIKit.button("Continue the campaign", _continue)
	var problem := GameState.save_problem(Campaign.save_path)
	var saved: GameState = GameState.load_from(Campaign.save_path) if problem == "" else null
	if saved != null and not Campaign.active(saved):
		saved = null
	cont.disabled = saved == null
	cont.tooltip_text = _describe(saved) if saved != null else "There is no saved campaign yet."
	buttons.add_child(cont)
	_begin = UIKit.button("Begin the campaign", _start)
	UIKit.make_primary(_begin)
	buttons.add_child(_begin)
	v.add_child(buttons)
	_validate()


## One player's row: portrait of the campaign hero, name, who plays, faction, sub-faction,
## hero name.
func _player_row(i: int) -> Control:
	# Over a faint wash of the faction's painting (decision 0028).
	var row_box := MarginContainer.new()
	var wash := Control.new()
	wash.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row_box.add_child(wash)
	var row := UIKit.hbox(14)
	row_box.add_child(row)
	var pic_holder := Control.new()
	pic_holder.custom_minimum_size = Vector2(110, 138)
	row.add_child(pic_holder)
	var col := UIKit.vbox(6)
	col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(col)

	var top := UIKit.hbox(8)
	col.add_child(top)
	var em := TextureRect.new()
	em.custom_minimum_size = Vector2(40, 40)
	em.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	em.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	top.add_child(em)
	top.add_child(UIKit.label("Player %d" % (i + 1), 20, UIKit.GOLD))
	var name_edit := LineEdit.new()
	name_edit.text = "Player %d" % (i + 1)
	name_edit.custom_minimum_size = Vector2(170, 0)
	top.add_child(name_edit)
	# Who plays this side: a person at this PC, or the computer at a difficulty level.
	var who := OptionButton.new()
	who.add_item("Human")
	for lid: String in AIPlayer.level_ids():
		who.add_item("Computer: %s" % AIPlayer.level(lid)["name"])
		who.set_item_tooltip(who.item_count - 1, String(AIPlayer.level(lid).get("text", "")))
	who.custom_minimum_size = Vector2(180, 0)
	who.tooltip_text = "A person at this PC, or the computer."
	top.add_child(who)
	var fac := OptionButton.new()
	for f in _factions:
		fac.add_item(GameData.factions[f]["name"])
	fac.selected = [1, 3][i] if _factions.size() > 3 else i
	fac.custom_minimum_size = Vector2(220, 0)
	top.add_child(fac)
	var sub := OptionButton.new()
	sub.custom_minimum_size = Vector2(220, 0)
	top.add_child(sub)

	var arc := UIKit.label("", 18, UIKit.GOLD)
	col.add_child(arc)
	var hero_row := UIKit.hbox(8)
	col.add_child(hero_row)
	var class_label := UIKit.label("", 17)
	hero_row.add_child(class_label)
	var hero_edit := LineEdit.new()
	hero_edit.custom_minimum_size = Vector2(240, 0)
	hero_edit.tooltip_text = "The hero this side leads through every chapter. Keep the story's name or give your own."
	hero_row.add_child(hero_edit)
	var with := UIKit.label("", 17)
	hero_row.add_child(with)
	var voice := UIKit.label("", 15, UIKit.DIM)
	col.add_child(voice)
	var sub_line := UIKit.hbox(10)
	col.add_child(sub_line)
	var sub_pic := Control.new()
	sub_pic.custom_minimum_size = Vector2(64, 80)
	sub_line.add_child(sub_pic)
	var sub_text := UIKit.label("", 15, UIKit.DIM)
	sub_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	sub_text.custom_minimum_size = Vector2(746, 0)
	sub_text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sub_line.add_child(sub_text)

	var show_bonus := func():
		var fid: String = _factions[fac.selected]
		var sid: String = GameData.subfaction_ids(fid)[sub.selected]
		var sd := GameData.subfaction(fid, sid)
		sub_text.text = "%s: %s" % [sd["bonus"], sd["text"]]
		UIKit.clear(sub_pic)
		var sc := WindowArt.subfaction_card(fid, sid, Vector2(64, 80))
		if sc != null:
			sub_pic.add_child(sc)
		if who.selected > 0:
			sub_text.text += "\nComputer: %s %s" % [String(AIPlayer.level(AIPlayer.level_ids()[who.selected - 1]).get("text", "")), COMPUTER_NOTE]
	var fill := func():
		var fid: String = _factions[fac.selected]
		var f: Dictionary = Campaign.data["factions"][fid]
		sub.clear()
		for sid in GameData.subfaction_ids(fid):
			sub.add_item(GameData.subfaction(fid, sid)["name"])
		arc.text = String(f["arc"])
		class_label.text = String(GameData.hero_classes[f["hero_class"]]["name"])
		hero_edit.text = String(f["hero_name"])
		with.text = "with %s %s" % [GameData.hero_classes[f["companion_class"]]["name"], f["companion"]]
		voice.text = "%s." % f["narrator"]
		UIKit.clear(pic_holder)
		pic_holder.add_child(UIKit.portrait_card(Art.hero(f["hero_class"]), "", GameData.hero_classes[f["hero_class"]]["name"], Vector2(110, 138), true))
		em.texture = Art.emblem(fid)
		UIKit.clear(wash)
		var w := WindowArt.row_wash(Art.tex("screens", "faction_" + fid), 0.32)
		w.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		wash.add_child(w)
		show_bonus.call()
		_validate()
	_rows.append({"name": name_edit, "who": who, "faction": fac, "subfaction": sub, "hero": hero_edit})
	fill.call()
	fac.item_selected.connect(func(_i): fill.call())
	sub.item_selected.connect(func(_i): show_bonus.call())
	who.item_selected.connect(func(_i):
		show_bonus.call()
		_validate())
	return row_box


## What the two players have chosen, in the shape Campaign.start() takes.
func players() -> Array:
	var out: Array = []
	for r in _rows:
		var fid: String = _factions[r["faction"].selected]
		var sub_id: String = GameData.subfaction_ids(fid)[r["subfaction"].selected]
		var level: String = "" if r["who"].selected <= 0 else String(AIPlayer.level_ids()[r["who"].selected - 1])
		var player_name: String = r["name"].text.strip_edges()
		if level != "" and (player_name == "" or player_name.begins_with("Player ")):
			player_name = String(GameData.subfaction(fid, sub_id)["name"])   # a computer goes by its colours
		out.append({
			"name": player_name if player_name != "" else "Commander",
			"faction": fid,
			"subfaction": sub_id,
			"hero_name": r["hero"].text.strip_edges(),
			"ai": level,
		})
	return out


func _validate() -> void:
	if _begin == null or _rows.size() < 2:
		return
	var p := players()
	var problem := Campaign.setup_problem(p[0]["faction"], p[1]["faction"], p[0]["ai"], p[1]["ai"])
	_problem.text = problem
	_begin.disabled = problem != ""


func _describe(saved: GameState) -> String:
	var c: Dictionary = saved.data["campaign"]
	var sides: Array = []
	for cp in 2:
		sides.append("%s (%s%s)" % [c["players"][cp]["name"], GameData.factions[c["players"][cp]["faction"]]["name"], ", the computer" if Campaign.is_computer(c, cp) else ""])
	return "%s, day %d: %s." % [Campaign.chapter_heading(c), saved.data["day"], " against ".join(sides)]


func _start() -> void:
	var p := players()
	if Campaign.setup_problem(p[0]["faction"], p[1]["faction"], p[0]["ai"], p[1]["ai"]) != "":
		return
	close()
	CampaignUI.begin_chapter(main, Campaign.start(p))


func _continue() -> void:
	var saved := GameState.load_from(Campaign.save_path)
	if saved == null or not Campaign.active(saved):
		return
	close()
	CampaignUI.resume(main, saved)


func close() -> void:
	main.modal_count -= 1
	queue_free()
