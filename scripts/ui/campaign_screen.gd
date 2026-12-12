class_name CampaignScreen
extends Control
## The title screen's campaign page: two players pick their factions and name their
## heroes, or carry on with the saved campaign. One of the two can be given to the
## computer. The campaign can begin at any chapter: the heroes then come ready-made
## (Campaign.start_at) and the players say how the chapters before it went. Opened by
## CampaignScreen.open(main).

## Said under a side the computer plays, for as long as it is true of the computer player
## (docs/decisions/0013-campaign.md, "The computer in a seat").
const COMPUTER_NOTE := "It plays a chapter as it plays any other map. It knows nothing of the chapter's story objective or special rule, and completes the objective only by the way."

var main: Node
var _factions: Array = []
var _rows: Array = []   # per player: {"name", "who", "faction", "subfaction", "hero"}: the row's controls
var _problem: Label
var _begin: Button
var _chapter: OptionButton   # the chapter to begin at
var _ready_note: Label
var _history_button: Button
var _history_panel: Control   # the panel of the earlier chapters, over the page
var _history_title: Label
var _history_box: VBoxContainer
var _history: Array = []   # per earlier chapter: {"winner": OptionButton, "objective": OptionButton, "legend": Label}
var _watch: Button         # plays the picked chapter's opening film (decision 0051)
var _watching := false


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
	UIKit.backdrop(self, WindowArt.screen(["campaign_world", CampaignUI.TITLE_ART]), 0.45, true)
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
	v.add_child(_chapter_row())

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
	_history_panel = _history_layer()
	add_child(_history_panel)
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
		WindowArt.fill_wash(wash, fid, sub.selected, 0.32)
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
		show_bonus.call()
		_validate()
	_rows.append({"name": name_edit, "who": who, "faction": fac, "subfaction": sub, "hero": hero_edit})
	name_edit.text_changed.connect(func(_t): _name_history())
	fill.call()
	fac.item_selected.connect(func(_i): fill.call())
	sub.item_selected.connect(func(_i): show_bonus.call())
	who.item_selected.connect(func(_i):
		show_bonus.call()
		_validate())
	return row_box


## The chapter to begin at: the first, or any later one with ready-made heroes. For a later
## one a line says what the heroes bring and how the chapters before it went, and a button
## opens the panel where the players can say otherwise.
func _chapter_row() -> Control:
	var col := UIKit.vbox(4)
	var row := UIKit.hbox(10)
	col.add_child(row)
	row.add_child(UIKit.label("Begin at", 18, UIKit.GOLD))
	_chapter = OptionButton.new()
	for i in Campaign.chapter_count():
		_chapter.add_item(Campaign.heading_of(i))
	_chapter.custom_minimum_size = Vector2(420, 0)
	_chapter.tooltip_text = "Play the campaign from its first chapter, or start any later chapter with a ready-made hero on each side."
	row.add_child(_chapter)
	_history_button = UIKit.button("The chapters before", _open_history, "Say who won each earlier chapter and who completed its story objective. The story goes on from there.")
	row.add_child(_history_button)
	_watch = UIKit.button("Watch the opening", _watch_opening, "Play the picked chapter's opening film, as it is shown when the chapter begins.")
	row.add_child(_watch)
	_ready_note = UIKit.label("", 15, UIKit.DIM)
	_ready_note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_ready_note.custom_minimum_size = Vector2(960, 0)
	col.add_child(_ready_note)
	_chapter.item_selected.connect(func(_i): _fill_history())
	_fill_history.call_deferred()
	return col


## Plays the picked chapter's opening over this page, then lets the page come back out of
## the black it ended on.
func _watch_opening() -> void:
	if _watching or not ChapterCinematic.has_opening(chapter()):
		return
	_watching = true
	var film: Control = await ChapterCinematic.play(main, chapter())
	_watching = false
	ChapterCinematic.lift_slowly(film)


## The chapter picked on the screen (0 is the first).
func chapter() -> int:
	return _chapter.selected if _chapter != null and _chapter.selected > 0 else 0


## One line for each chapter before the picked one, in the panel of the earlier chapters:
## who won it, and who completed its story objective (the winner, the other side, or
## nobody, and then the winner holds the Legend). The two sides take turns to begin with
## (Campaign.default_history).
func _fill_history() -> void:
	if _history_box == null:
		return
	UIKit.clear(_history_box)
	_history = []
	var n := chapter()
	_ready_note.visible = n > 0
	_history_button.visible = n > 0
	if n == 0:
		return
	var defaults := Campaign.default_history(n)
	for k in n:
		var row := UIKit.hbox(8)
		var heading := UIKit.label(Campaign.heading_of(k), 16)
		heading.custom_minimum_size = Vector2(340, 0)
		row.add_child(heading)
		row.add_child(UIKit.label("won by", 15, UIKit.DIM))
		var winner := OptionButton.new()
		winner.add_item("Player 1")
		winner.add_item("Player 2")
		winner.select(int(defaults[k]["winner"]))
		winner.custom_minimum_size = Vector2(160, 0)
		row.add_child(winner)
		var objective := OptionButton.new()
		objective.add_item("who did the story objective")
		objective.add_item("the other did the objective")
		objective.add_item("nobody did the objective")
		objective.tooltip_text = "Whoever completed the chapter's story objective holds its Legend. If nobody did, the winner holds it, as in play."
		objective.custom_minimum_size = Vector2(250, 0)
		row.add_child(objective)
		var legend := UIKit.label("", 15, UIKit.DIM)
		legend.custom_minimum_size = Vector2(300, 0)
		row.add_child(legend)
		winner.item_selected.connect(func(_i): _name_history())
		objective.item_selected.connect(func(_i): _name_history())
		_history.append({"winner": winner, "objective": objective, "legend": legend})
		_history_box.add_child(row)
	_name_history()


## Puts the players' names and the Legends' names (each in its holder's words) on the lines,
## and says on the page what the heroes bring and how the earlier chapters went.
func _name_history() -> void:
	if _history.is_empty() or _rows.size() < 2:
		return
	var p := players()
	var said := history()
	var won: Array = [[], []]
	var held: Array = [[], []]
	for k in _history.size():
		var line: Dictionary = _history[k]
		for cp in 2:
			line["winner"].set_item_text(cp, String(p[cp]["name"]))
		won[int(said[k]["winner"])].append(str(k + 1))
		var legend_id := String(Campaign.data["chapters"][k].get("objective", {}).get("legend", ""))
		var holder := int(said[k]["legend_by"])
		line["legend"].text = ""
		if legend_id != "":
			var legend := Campaign.legend_name(legend_id, String(p[holder]["faction"]))
			line["legend"].text = "%s holds %s" % [p[holder]["name"], legend]
			held[holder].append(legend)
	var sides: Array = []
	for cp in 2:
		var part := String(p[cp]["name"])
		part += " won no chapter" if won[cp].is_empty() else " won chapter%s %s" % ["" if won[cp].size() == 1 else "s", _and(won[cp])]
		if not held[cp].is_empty():
			part += " and holds %s" % _and(held[cp])
		sides.append(part)
	_ready_note.text = "Both heroes come ready-made, at level %d: the usual skills of their class, every power those skills allow, and the relics of the guards and boss lairs on their side of the maps before. %s; %s." % [Campaign.ready_level(_history.size()), sides[0], sides[1]]


static func _and(items: Array) -> String:
	if items.size() <= 1:
		return "".join(items)
	return "%s and %s" % [", ".join(items.slice(0, items.size() - 1)), items[-1]]


## The panel of the earlier chapters, over the page; "Done" closes it.
func _open_history() -> void:
	if _history_panel == null:
		return
	_history_title.text = "Before %s" % Campaign.heading_of(chapter())
	_history_panel.visible = true


func _history_layer() -> Control:
	var layer := Control.new()
	layer.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	layer.mouse_filter = Control.MOUSE_FILTER_STOP
	var shade := ColorRect.new()
	shade.color = Color(0, 0, 0, 0.6)
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	layer.add_child(shade)
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	layer.add_child(center)
	var panel := UIKit.panel()
	center.add_child(panel)
	var v := UIKit.vbox(8)
	v.custom_minimum_size = Vector2(1180, 0)
	panel.add_child(v)
	_history_title = UIKit.title("", 26)
	v.add_child(_history_title)
	var note := UIKit.label("Say who won each chapter before this one and who completed its story objective. Whoever did holds the chapter's Legend; if nobody did, the winner holds it, as in play. The story texts go on from there.", 15, UIKit.DIM)
	note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	v.add_child(note)
	v.add_child(UIKit.rule())
	_history_box = UIKit.vbox(6)
	v.add_child(_history_box)
	v.add_child(UIKit.rule())
	var buttons := UIKit.hbox(12)
	var gap := Control.new()
	gap.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	buttons.add_child(gap)
	var done := UIKit.button("Done", func(): layer.visible = false)
	UIKit.make_primary(done)
	buttons.add_child(done)
	v.add_child(buttons)
	layer.visible = false
	return layer


## How the earlier chapters went, as the lines say, in the shape Campaign.start_at() takes.
func history() -> Array:
	var out: Array = []
	for line in _history:
		var winner: int = line["winner"].selected
		var kind: int = line["objective"].selected
		out.append({"winner": winner, "legend_by": winner if kind != 1 else 1 - winner, "by_default": kind == 2})
	return out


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
	_name_history()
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
	var n := chapter()
	close()
	CampaignUI.begin_chapter(main, Campaign.start_at(p, n, history()) if n > 0 else Campaign.start(p))


func _continue() -> void:
	var saved := GameState.load_from(Campaign.save_path)
	if saved == null or not Campaign.active(saved):
		return
	close()
	CampaignUI.resume(main, saved)


func close() -> void:
	main.modal_count -= 1
	queue_free()


## Escape closes the panel of the earlier chapters if it is open, else goes back to the
## title, as Back does.
func _unhandled_input(event: InputEvent) -> void:
	if not event.is_action_pressed("ui_cancel"):
		return
	get_viewport().set_input_as_handled()
	if _history_panel != null and _history_panel.visible:
		_history_panel.visible = false
	else:
		close()
