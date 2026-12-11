class_name SaveWindow
extends PanelContainer
## The save and load windows (decision 0032). Saving: a new named save, or over an old
## one. Loading: every slot, autosaves among them, newest first, each with its map, day,
## sides and when it was saved. The rules of the slots are SaveSlots'; loading itself is
## the main screen's (main.load_slot).

signal closed

const ROW_W := 760

var main: Node
var mode := "load"   # "save" or "load"
var _list: VBoxContainer
var _name: LineEdit
var _status: Label


func setup(main_node: Node, which: String) -> void:
	main = main_node
	mode = which
	theme = UIKit.theme()
	UIKit.dress_window(self, "Save the game" if mode == "save" else "Load a game")
	custom_minimum_size = Vector2(ROW_W + 60, 0)
	var v := UIKit.vbox(10)
	add_child(v)
	if mode == "save":
		var row := UIKit.hbox(10)
		row.add_child(UIKit.label("Name", 17))
		_name = LineEdit.new()
		_name.text = _default_name()
		_name.max_length = 48
		_name.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		_name.text_submitted.connect(func(_t): _save_new())
		row.add_child(_name)
		var go := UIKit.make_primary(UIKit.button("Save as a new game", _save_new))
		row.add_child(go)
		v.add_child(row)
		_name.call_deferred("grab_focus")
		_name.call_deferred("select_all")
		v.add_child(UIKit.label("Or save over one of these:", 15, UIKit.DIM))
	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size = Vector2(ROW_W, 470 if mode == "load" else 400)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	v.add_child(scroll)
	_list = UIKit.vbox(6)
	_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(_list)
	v.add_child(UIKit.rule())
	var foot := UIKit.hbox(10)
	_status = UIKit.label("", 15, UIKit.DIM)
	_status.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	foot.add_child(_status)
	foot.add_child(UIKit.icon_button("Close  [Esc]", "close", func(): closed.emit()))
	v.add_child(foot)
	refresh()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		closed.emit()
		get_viewport().set_input_as_handled()


func refresh() -> void:
	UIKit.clear(_list)
	var slots := SaveSlots.list()
	if mode == "save":
		slots = slots.filter(func(i): return not bool(i.get("auto", false)) and String(i["id"]) != SaveSlots.LEGACY_ID)
	if slots.is_empty():
		var none := UIKit.label("No saved games yet." if mode == "load" else "No saves of your own yet.", 16, UIKit.DIM)
		_list.add_child(none)
	for info in slots:
		_list.add_child(_row(info))
	if mode == "load" and main != null and main.gs != null:
		_status.text = "Loading leaves this game. What was done since it was last saved is lost."


## "Ember Reach, day 12" for the game on screen.
func _default_name() -> String:
	var gs: GameState = main.gs
	if gs == null:
		return "Saved game"
	var s := SaveSlots.summary(gs.data)
	var where: String = s["campaign"] if String(s["campaign"]) != "" else String(s["map_name"])
	return "%s, day %d" % [where, int(s["day"])]


func _row(info: Dictionary) -> Control:
	var card := UIKit.card([12, 8, 12, 8])
	var h := UIKit.hbox(12)
	card.add_child(h)
	# The sides' emblems, a fallen side dimmed.
	var ems := UIKit.hbox(2)
	ems.custom_minimum_size = Vector2(84, 0)
	for p in info.get("players", []):
		var t := Art.emblem(String(p.get("faction", "")))
		if t == null:
			continue
		var r := Art.rect(t, Vector2(38, 38))
		r.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		if not bool(p.get("alive", true)):
			r.modulate = Color(0.4, 0.4, 0.4)
		r.tooltip_text = "%s, %s" % [p.get("name", ""), GameData.factions.get(String(p.get("faction", "")), {}).get("name", "")]
		ems.add_child(r)
	ems.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	h.add_child(ems)
	var mid := UIKit.vbox(0)
	mid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h.add_child(mid)
	var head := UIKit.label(String(info.get("label", "Saved game")), 17, UIKit.GOLD if bool(info.get("auto", false)) else UIKit.PARCHMENT)
	head.clip_text = true
	mid.add_child(head)
	mid.add_child(UIKit.label(_line(info), 15, UIKit.DIM))
	var problem := String(info.get("problem", ""))
	if problem != "":
		var bad := UIKit.label(problem, 14, UIKit.BAD)
		bad.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		mid.add_child(bad)
	var id := String(info["id"])
	if mode == "load":
		var load_b := UIKit.button("Load", func(): _load(id), problem)
		load_b.disabled = problem != ""
		load_b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		h.add_child(load_b)
	else:
		var over := UIKit.button("Save here", func(): _save_over(info), "Save this game in place of the one kept here.")
		over.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		h.add_child(over)
	var del := UIKit.button("Delete", func(): _delete(info), "Delete this save for good.")
	del.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	h.add_child(del)
	return card


## "Ember Reach · Day 12, week 2 · Sister Aurelia against Warboss Grukk · 11 Dec, 21:40";
## allies are joined by "and": "Red and Ultramarines (computer) against Blue".
func _line(info: Dictionary) -> String:
	var parts: Array = []
	var where := String(info.get("campaign", ""))
	if where == "":
		where = String(info.get("map_name", ""))
	if where != "":
		parts.append(where)
	if info.has("day"):
		parts.append("Day %d, week %d" % [int(info["day"]), int(info.get("week", 1))])
	var sides := sides_text(info.get("players", []))
	if sides != "":
		parts.append(sides)
	if int(info.get("winner", -1)) >= 0:
		parts.append("ended")
	var when := SaveSlots.when_text(int(info.get("saved_at", 0)))
	if when != "":
		parts.append(when)
	return "  ·  ".join(parts)


## The players of a save's summary by team, in the order they play: "A and B against C".
## A player without a "team" (a summary from before teams) stands alone.
static func sides_text(players: Array) -> String:
	var teams: Array = []   # team id per group, in order of first appearance
	var groups: Array = []  # the names of each group
	for i in players.size():
		var p: Dictionary = players[i]
		var name := String(p.get("name", "")) + (" (computer)" if String(p.get("ai", "")) != "" else "")
		var team := int(p.get("team", i))
		var at := teams.find(team)
		if at < 0:
			teams.append(team)
			groups.append([name])
		else:
			groups[at].append(name)
	return " against ".join(groups.map(func(g: Array) -> String: return " and ".join(g)))


func _save_new() -> void:
	var label := _name.text.strip_edges()
	if label == "":
		label = _default_name()
	if SaveSlots.named_count() >= SaveSlots.MAX_NAMED:
		_say("There are %d saves already. Save over one, or delete one first." % SaveSlots.MAX_NAMED, true)
		return
	var id := SaveSlots.save_new(main.gs, label)
	_saved(id != "", label)


func _save_over(info: Dictionary) -> void:
	var pick: int = await main.dialog("Save over it?", "[center]Save this game in place of [b]%s[/b]?[/center]" % String(info.get("label", "")), ["Save over it", "Keep it"], 520)
	if pick != 0:
		return
	var label := _name.text.strip_edges()
	if label == "":
		label = String(info.get("label", _default_name()))
	_saved(SaveSlots.write(main.gs, String(info["id"]), label) == OK, label)


func _saved(ok: bool, label: String) -> void:
	if ok:
		Audio.sfx("ui_save")
		Audio.toast("Saved")
		_say("Saved as %s." % label)
		closed.emit()
	else:
		_say("The game could not be saved.", true)


func _delete(info: Dictionary) -> void:
	var pick: int = await main.dialog("Delete the save?", "[center]Delete [b]%s[/b] for good?[/center]" % String(info.get("label", "")), ["Keep it", "Delete"], 520)
	if pick != 1:
		return
	SaveSlots.remove(String(info["id"]))
	Audio.sfx("ui_close")
	refresh()


func _load(id: String) -> void:
	closed.emit()
	main.load_slot(id)


func _say(text: String, bad := false) -> void:
	_status.text = text
	_status.add_theme_color_override("font_color", UIKit.BAD if bad else UIKit.DIM)
	if bad:
		Audio.sfx("ui_deny")
