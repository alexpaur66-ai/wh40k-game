class_name SkirmishScreen
extends Control
## Title screen's Skirmish: pick two factions and hero classes, say who commands each
## side (a person or the computer), pick a scale, and fight it out on the battlefield.
## Two clicks from the title screen with the default match-up. Nothing is saved.
## Hook from the title menu: SkirmishScreen.open(main).

var main: Node
var _pickers: Array = []   # per side: {"faction", "class", "subfaction", "commander": OptionButton}
var _factions: Array = []
var _busy := false


static func open(main_node: Node) -> SkirmishScreen:
	var s := SkirmishScreen.new()
	s.main = main_node
	main_node.modal_count += 1
	main_node.overlay.add_child(s)
	return s


func _ready() -> void:
	theme = UIKit.theme()
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_factions = GameData.faction_ids()
	var bg := ColorRect.new()
	bg.color = Color(0.05, 0.045, 0.04)
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(bg)
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(center)
	var panel := UIKit.panel()
	center.add_child(panel)
	var v := UIKit.vbox(14)
	v.custom_minimum_size = Vector2(1060, 0)
	panel.add_child(v)
	v.add_child(UIKit.title("Skirmish", 34))
	v.add_child(UIKit.label("A staged battle between any two factions. Command a side yourself, play both sides with a friend, or watch the computer fight. Nothing is saved.", 17, UIKit.DIM))
	for i in 2:
		var row := UIKit.hbox(12)
		row.add_child(UIKit.label("Attacker" if i == 0 else "Defender", 18, UIKit.GOLD))
		var fac := OptionButton.new()
		fac.custom_minimum_size = Vector2(260, 0)
		for f in _factions:
			fac.add_item(GameData.factions[f]["name"])
		fac.selected = [1, 2][i] if _factions.size() > 2 else i % _factions.size()
		row.add_child(fac)
		var cls := OptionButton.new()
		cls.custom_minimum_size = Vector2(200, 0)
		row.add_child(cls)
		var sub := OptionButton.new()
		sub.custom_minimum_size = Vector2(240, 0)
		row.add_child(sub)
		var cmd := OptionButton.new()
		cmd.custom_minimum_size = Vector2(150, 0)
		cmd.add_item("Player")
		cmd.add_item("Computer")
		cmd.selected = i
		cmd.tooltip_text = "Who gives this side its orders."
		row.add_child(cmd)
		var bonus := UIKit.label("", 16, UIKit.DIM)
		var show_bonus := func():
			var fid: String = _factions[fac.selected]
			var sd := GameData.subfaction(fid, GameData.subfaction_ids(fid)[sub.selected])
			bonus.text = "%s: %s" % [sd["bonus"], sd["text"]]
		var fill := func():
			var fid: String = _factions[fac.selected]
			cls.clear()
			for c in GameData.factions[fid]["hero_classes"]:
				cls.add_item(GameData.hero_classes[c]["name"])
			sub.clear()
			for sid in GameData.subfaction_ids(fid):
				sub.add_item(GameData.subfaction(fid, sid)["name"])
			show_bonus.call()
		fill.call()
		fac.item_selected.connect(func(_i): fill.call())
		sub.item_selected.connect(func(_i): show_bonus.call())
		v.add_child(row)
		v.add_child(bonus)
		_pickers.append({"faction": fac, "class": cls, "subfaction": sub, "commander": cmd})
	v.add_child(HSeparator.new())
	v.add_child(UIKit.label("Choose the scale of the battle:", 17))
	var stages := UIKit.hbox(12)
	for i in Balance.SKIRMISH_STAGES.size():
		var st: Dictionary = Balance.SKIRMISH_STAGES[i]
		var col := UIKit.vbox(4)
		col.custom_minimum_size = Vector2(250, 0)
		var b := UIKit.button(st["name"], func(): _fight(i))
		col.add_child(b)
		var t := UIKit.label(st["text"], 16, UIKit.DIM)
		t.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		col.add_child(t)
		stages.add_child(col)
	v.add_child(stages)
	var bottom := UIKit.hbox(12)
	bottom.add_child(UIKit.button("Back", close))
	v.add_child(bottom)


## Who commands each side: {"attacker": "human" | "ai", "defender": ...}.
func commanders() -> Dictionary:
	return {
		"attacker": "human" if _pickers[0]["commander"].selected == 0 else "ai",
		"defender": "human" if _pickers[1]["commander"].selected == 0 else "ai",
	}


func sides() -> Array:
	var out: Array = []
	for i in 2:
		var fid: String = _factions[_pickers[i]["faction"].selected]
		out.append({
			"name": GameData.factions[fid]["name"],
			"faction": fid,
			"hero_class": GameData.factions[fid]["hero_classes"][_pickers[i]["class"].selected],
			"subfaction": GameData.subfaction_ids(fid)[_pickers[i]["subfaction"].selected],
		})
	return out


func _fight(stage: int) -> void:
	if _busy:
		return
	_busy = true
	visible = false
	var s := sides()
	while true:
		var battle := Balance.skirmish(s, stage, randi())
		var ctl := commanders()
		var scene := TacticalScene.new()
		main.overlay.add_child(scene)
		var viewer := "neutral"
		if ctl["attacker"] != ctl["defender"]:
			viewer = "attacker" if ctl["attacker"] == "human" else "defender"
		scene.setup(battle, ctl, viewer)
		scene.time_scale = main.battle_time_scale
		await scene.play()
		var result: Dictionary = scene.result
		scene.queue_free()
		if result.is_empty():
			break  # the battle was called off
		var winner: String = s[0]["name"] if result["winner"] == "attacker" else s[1]["name"]
		var pick: int = await main.dialog("%s win!" % winner, _summary(battle, result), ["Fight again", "New match-up", "Back to menu"], 640, true)
		if pick == 0:
			continue
		if pick == 2:
			close()
			return
		break
	visible = true
	_busy = false
	Audio.music("title")


## Short casualty list for the dialog after the battle.
func _summary(battle: Dictionary, result: Dictionary) -> String:
	var text := ""
	for side in ["attacker", "defender"]:
		var b: Dictionary = battle[side]
		var r: Dictionary = result[side]
		text += "[b]%s[/b]%s\n" % [b["name"], "  [color=#8fc26a](victorious)[/color]" if result["winner"] == side else "  [color=#d65a4a](defeated)[/color]"]
		text += "  %s, level %d: %s\n" % [b["hero"]["name"], b["hero"]["level"], "stands" if r["hero_alive"] else "[color=#d65a4a]has fallen[/color]"]
		for i in b["stacks"].size():
			var before: int = b["stacks"][i]["count"]
			var after: int = r["stacks"][i]["count"]
			text += "  %s: %d -> %d\n" % [GameData.unit(b["stacks"][i]["unit"])["name"], before, after]
		text += "\n"
	text += "Battle lasted %d round%s." % [result["rounds"], "" if int(result["rounds"]) == 1 else "s"]
	return text


func close() -> void:
	main.modal_count -= 1
	Audio.music("title")
	queue_free()
