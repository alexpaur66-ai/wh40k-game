class_name HeroWindow
extends PanelContainer
## Hero screen: what the hero is, the powers of its discipline and the relics it
## carries. Battle powers can be held back, map powers are cast from here, and relics
## move between the five slots and the pack. All rules are GameState's and Powers'.

signal closed
signal changed
## The player asked to cast a map power; the map screen takes it from here (a teleport
## needs a hex picked on the map).
signal cast_requested(power_id: String)
## The player asked for the hero's spellbook (B).
signal spellbook_requested

const COL_W := [330, 500, 370]
const ARMY_SLOT := Vector2(60, 75)

var gs: GameState
var hero: Dictionary
var _cols: HBoxContainer
var _army_box: HBoxContainer
var _status: Label


func setup(state: GameState, h: Dictionary) -> void:
	gs = state
	hero = h
	theme = UIKit.theme()
	UIKit.dress_window(self, String(hero["name"]))
	custom_minimum_size = Vector2(1260, 0)
	var outer := UIKit.vbox(8)
	add_child(outer)
	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size = Vector2(1240, 628)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	outer.add_child(scroll)
	_cols = UIKit.hbox(18)
	_cols.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(_cols)
	outer.add_child(UIKit.rule())
	# As in Heroes: the hero's army along the foot of the window.
	var footer := UIKit.hbox(14)
	_army_box = UIKit.hbox(10)
	footer.add_child(_army_box)
	_status = UIKit.label("", 15, UIKit.BAD)
	_status.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_status.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	footer.add_child(_status)
	var book := UIKit.icon_button("Spellbook  [B]", "spellbook", func(): spellbook_requested.emit(), "Every power and skill of the hero, and what it has not learned yet.")
	book.size_flags_vertical = Control.SIZE_SHRINK_END
	footer.add_child(book)
	var close := UIKit.icon_button("Close  [Esc]", "close", func(): closed.emit())
	close.size_flags_vertical = Control.SIZE_SHRINK_END
	footer.add_child(close)
	outer.add_child(footer)
	refresh()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		closed.emit()
		get_viewport().set_input_as_handled()
	elif event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_B:
		spellbook_requested.emit()
		get_viewport().set_input_as_handled()


func refresh() -> void:
	UIKit.clear(_cols)
	UIKit.clear(_army_box)
	var who := UIKit.vbox(0)
	who.alignment = BoxContainer.ALIGNMENT_CENTER
	who.add_child(UIKit.caps("Army", 15, UIKit.GOLD))
	var n := 0
	for st in hero["army"]:
		n += int(st["count"])
	who.add_child(UIKit.label("%d troops" % n if n > 0 else "Travelling alone", 14, UIKit.DIM))
	who.custom_minimum_size.x = 120
	_army_box.add_child(who)
	_army_box.add_child(UIKit.army_row(hero, hero["army"], ARMY_SLOT))
	_cols.add_child(_who_column())
	_cols.add_child(_powers_column())
	_cols.add_child(_relics_column())


# --- Who the hero is -----------------------------------------------------------

func _who_column() -> Control:
	var v := _column(0)
	var cls: Dictionary = GameData.hero_classes[hero["class_id"]]
	var hs := HeroStats.compute(hero)
	var head := UIKit.hbox(12)
	v.add_child(head)
	var face := UIKit.portrait_card(Art.hero_of(hero), "L%d" % hero["level"], cls["name"], Vector2(168, 210), true)
	HeroHonours.dress_portrait(face, hero)
	head.add_child(UIKit.hover_glow(face))
	var info := UIKit.vbox(3)
	info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(info)
	info.add_child(UIKit.label("Level %d %s" % [hero["level"], cls["name"]], 19))
	var said := Flavour.hero_class(String(hero["class_id"]))
	if said != "":
		info.add_child(Flavour.label(said, 0, 14))
	# Epithets earned by deeds and the honours of the hero's level (decision 0035): words only.
	var named := Epithets.herald(hero)
	if named != "":
		var el := UIKit.label(named, 16, Color("#e8c872"))
		el.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		info.add_child(el)
	var hon := HeroHonours.words(hero)
	var nxt := HeroHonours.next_words(hero)
	if hon != "" or nxt != "":
		var hl := UIKit.label(("Honours: %s. " % hon if hon != "" else "") + nxt, 13, UIKit.DIM)
		hl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		hl.tooltip_text = "Every five levels a hero stands larger on the battlefield and gains an honour: a gilded frame, an aura, a banner bearer, two honour guards. Looks only."
		hl.mouse_filter = Control.MOUSE_FILTER_PASS
		info.add_child(hl)
	var ht := HeroStats.title(hero)
	if not ht.is_empty():
		var tl := UIKit.label("%s: %s" % [ht["name"], ht["bonus"]], 15, UIKit.GOLD)
		tl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		info.add_child(tl)
	var next_xp := HeroStats.xp_for_level(hero["level"] + 1)
	var prev_xp := HeroStats.xp_for_level(hero["level"])
	info.add_child(UIKit.bar(float(hero["xp"] - prev_xp) / maxf(1.0, next_xp - prev_xp), UIKit.accent(), "XP %d / %d" % [hero["xp"], next_xp]))
	var fid := String(cls.get("faction", ""))
	if GameData.factions.has(fid):
		var fl := UIKit.caps(String(GameData.factions[fid]["name"]), 14, UIKit.faction_text(fid))
		info.add_child(UIKit.spacer(4))
		info.add_child(fl)
	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 22)
	grid.add_child(UIKit.icon_label("attack", "Attack %d" % hs["attack"], 16))
	grid.add_child(UIKit.icon_label("defense", "Defence %d" % hs["defense"], 16))
	grid.add_child(UIKit.icon_label("health", "Health %d" % hs["hp"], 16))
	grid.add_child(UIKit.icon_label("damage", "Damage %d-%d" % [hs["damage"][0], hs["damage"][1]], 16))
	grid.add_child(UIKit.icon_label("speed", "Speed %d" % hs["speed"], 16))
	grid.add_child(UIKit.icon_label("move", "Move %d / %d" % [hero["move_left"], hs["move"]], 16))
	v.add_child(grid)
	var lines := bonus_lines(hs)
	if not lines.is_empty():
		v.add_child(UIKit.rich("\n".join(lines)))

	var sd := GameData.subfaction(cls.get("faction", ""), hero.get("subfaction", ""))
	if not sd.is_empty():
		v.add_child(_heading("%s: %s" % [sd["name"], sd["bonus"]]))
		var st := UIKit.label(sd["text"], 15, UIKit.DIM)
		st.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		v.add_child(st)
		var motto := Flavour.subfaction(String(hero.get("subfaction", "")))
		if motto != "":
			v.add_child(Flavour.label(motto, 0, 14))
	if hero["class_id"] == "chaos_spawn":
		var sp := UIKit.label("A mindless Chaos Spawn. It grows stronger but learns no skills, casts no powers and wears no wargear.", 15, UIKit.BAD)
		sp.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		v.add_child(sp)
	if not hero.get("boons", []).is_empty():
		v.add_child(_heading("Gifts of the Dark Gods"))
		var counts := {}
		for b in hero["boons"]:
			counts[b] = counts.get(b, 0) + 1
		var gifts := HFlowContainer.new()
		gifts.add_theme_constant_override("h_separation", 8)
		gifts.add_theme_constant_override("v_separation", 6)
		for b in counts:
			var boon: Dictionary = GameData.chaos_boons["boons"][b]
			var gift := UIKit.hbox(6)
			gift.add_child(UIKit.boon_tile(String(b), 40.0))
			var gl := UIKit.label("%s%s" % [boon["name"], " ×%d" % counts[b] if counts[b] > 1 else ""], 14, Color("#e07a6a"))
			gl.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			gift.add_child(gl)
			gifts.add_child(gift)
		v.add_child(gifts)
	v.add_child(_heading("Skills"))
	if hero["skills"].is_empty():
		v.add_child(UIKit.label("None.", 15, UIKit.DIM))
	for sid in hero["skills"]:
		var sk: Dictionary = GameData.skills[sid]
		var rank: int = hero["skills"][sid]
		var line := UIKit.hbox(10)
		var tile := UIKit.skill_tile(String(sid), rank, 52.0)
		tile.name = "Skill_" + String(sid)
		line.add_child(tile)
		var row := UIKit.vbox(0)
		row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(UIKit.label("%s  %s  %s" % [sk["name"], "●".repeat(rank) + "○".repeat(4 - rank), GameData.skill_ranks[rank - 1]], 16))
		var t := UIKit.label(sk["text"], 14, UIKit.DIM)
		t.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		row.add_child(t)
		var saying := Flavour.skill(String(sid))
		if saying != "":
			row.add_child(Flavour.label(saying, 0, 14))
		line.add_child(row)
		v.add_child(line)
	return v


## The hero's passive strengths in words, shared with the map screen's hero panel.
static func bonus_lines(hs: Dictionary) -> Array:
	var out: Array = []
	if hs["psy_damage"] > 0:
		out.append("Warp blast [b]%d[/b] a round" % hs["psy_damage"])
	if hs["heal_pct"] > 0:
		out.append("Heals [b]%d%%[/b] of losses a round" % hs["heal_pct"])
	if hs["ward_pct"] > 0:
		out.append("Ward: the hero takes [b]%d%%[/b] less damage" % hs["ward_pct"])
	if hs["psy_resist_pct"] > 0:
		out.append("Army takes [b]%d%%[/b] less harm from enemy powers" % hs["psy_resist_pct"])
	var army: Array = []
	if hs["army_attack"] != 0:
		army.append("%+d attack" % hs["army_attack"])
	if hs["army_defense"] != 0:
		army.append("%+d defence" % hs["army_defense"])
	if hs["army_speed"] != 0:
		army.append("%+d speed" % hs["army_speed"])
	if hs["army_damage_pct"] != 0:
		army.append("%+d%% damage" % hs["army_damage_pct"])
	if hs["army_ward_pct"] != 0:
		army.append("%d%% less damage taken" % hs["army_ward_pct"])
	if hs["army_hp_pct"] != 0:
		army.append("%+d%% health" % hs["army_hp_pct"])
	if hs["ranged_attack"] != 0:
		army.append("shooters %+d attack" % hs["ranged_attack"])
	if hs["melee_attack"] != 0:
		army.append("close combat %+d attack" % hs["melee_attack"])
	if not army.is_empty():
		out.append("Army: " + ", ".join(army))
	if hs["raise_pct"] > 0:
		out.append("After a won battle [b]%d%%[/b] of losses return" % hs["raise_pct"])
	if hs["xp_pct"] != 0:
		out.append("Experience [b]%+d%%[/b]" % hs["xp_pct"])
	if hs["loot_pct"] != 0:
		out.append("Spoils [b]%+d%%[/b]" % hs["loot_pct"])
	if hs["power_pct"] != 0:
		out.append("Powers [b]%+d%%[/b] strength" % hs["power_pct"])
	return out


# --- Powers ----------------------------------------------------------------------

func _powers_column() -> Control:
	var v := _column(1)
	var disc := Powers.discipline(hero)
	if disc.is_empty():
		v.add_child(UIKit.heading("Powers", 17))
		v.add_child(UIKit.label("This hero has no powers.", 15, UIKit.DIM))
		return v
	var col := Color(String(disc.get("color", "#d4a64a")))
	v.add_child(UIKit.heading(disc["name"], 17))
	var dt := UIKit.label(disc["text"], 15, UIKit.DIM)
	dt.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	v.add_child(dt)
	var top := Powers.max_points(hero)
	var pname := Powers.points_name(hero)
	var pool := UIKit.bar(float(Powers.points(hero)) / maxf(1.0, top), col.darkened(0.4), "%s %d / %d" % [pname, Powers.points(hero), top])
	v.add_child(WindowArt.with_icon(pool, WindowArt.points_icon(pname), 30.0))
	var skill: Dictionary = GameData.skills[disc["skill"]]
	var rank := Powers.rank(hero)
	var rank_text := "%s is %s: powers up to level %d." % [skill["name"], GameData.skill_ranks[rank - 1], rank] if rank > 0 else "No rank in %s yet: only level 1 powers." % skill["name"]
	var note := UIKit.label("%s  +%d %s each morning in the field, all of it in your own stronghold." % [rank_text, Powers.daily_regen(hero), pname], 14, UIKit.DIM)
	note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	v.add_child(note)
	var level := 0
	for id in Powers.discipline_powers(hero):
		var p: Dictionary = GameData.powers[id]
		if int(p["level"]) != level:
			level = int(p["level"])
			var lv := UIKit.label("Level %d  ·  %d %s each" % [level, Powers.cost(id), pname], 15, UIKit.GOLD)
			lv.add_theme_font_override("font", UIKit.caps_font(0))
			v.add_child(UIKit.spacer(2))
			v.add_child(lv)
		v.add_child(_power_row(id))
	return v


func _power_row(id: String) -> Control:
	var p: Dictionary = GameData.powers[id]
	var known := Powers.knows(hero, id) and int(p["level"]) <= Powers.max_level(hero)
	var card := _card()
	var row := UIKit.hbox(12)
	card.add_child(row)
	row.add_child(UIKit.power_tile(id, 48, known))
	var mid := UIKit.vbox(0)
	mid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(mid)
	var kind: String = {"map": "Map power", "both": "Battle and map power"}.get(String(p["use"]), "Battle power")
	var nm := UIKit.label("%s  ·  %s" % [p["name"], kind], 17, UIKit.PARCHMENT if known else UIKit.DIM)
	nm.add_theme_font_override("font", UIKit.caps_font(0))
	mid.add_child(nm)
	var t := UIKit.label(p["text"], 15, UIKit.DIM)
	t.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	t.custom_minimum_size = Vector2(250, 0)
	mid.add_child(t)
	if String(p.get("flavour", "")) != "":
		var f := UIKit.rich("[i]%s[/i]" % String(p["flavour"]))
		f.add_theme_color_override("default_color", UIKit.DIM.darkened(0.2))
		f.custom_minimum_size = Vector2(250, 0)
		mid.add_child(f)
	if not known:
		var why := UIKit.label(_why_unknown(id), 15, UIKit.GOLD.darkened(0.3))
		why.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		mid.add_child(why)
	else:
		if Powers.works_in(id, "map"):
			var err := gs.can_cast_map_power(hero, id) if _may_act() else "Not this hero's turn."
			var b := UIKit.button("Cast %s" % p["name"], func(): cast_requested.emit(id), err)
			b.disabled = err != ""
			b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			row.add_child(b)
	if known and Powers.works_in(id, "battle"):
		var on := CheckButton.new()
		on.text = "Use"
		on.button_pressed = Powers.is_on(hero, id)
		on.tooltip_text = "Switch off to hold this power back in battles that are fought out for you."
		on.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		on.toggled.connect(func(pressed: bool): _done(gs.set_power_enabled(hero, id, pressed)))
		row.add_child(on)
	return card


## Why the hero does not have a power of its discipline yet.
func _why_unknown(id: String) -> String:
	var p: Dictionary = GameData.powers[id]
	var disc := Powers.discipline(hero)
	var level := int(p["level"])
	var skill: Dictionary = GameData.skills[disc["skill"]]
	var needs: Array = []
	if level > Powers.max_level(hero):
		needs.append("%s at %s" % [skill["name"], GameData.skill_ranks[level - 1]])
	if not p.has("subfaction") and level > int(hero.get("studied", 0)):
		var faction: String = GameData.hero_classes[hero["class_id"]].get("faction", "")
		needs.append("a visit to your %s" % GameData.building_name("power_hall_1" if level <= 2 else "power_hall_2", faction))
	return "Needs " + " and ".join(needs) + "." if not needs.is_empty() else ""


# --- Relics ----------------------------------------------------------------------

func _relics_column() -> Control:
	var v := _column(2)
	v.add_child(UIKit.heading("Relics", 17))
	var rules: Dictionary = GameData.artifact_rules
	var worn: Dictionary = hero.get("artifacts", {})
	for slot in rules["slots"]:
		var id: String = worn.get(slot, "")
		var card := _card()
		var row := UIKit.hbox(10)
		card.add_child(row)
		row.add_child(UIKit.relic_tile(id, 52, "Empty %s slot" % String(rules["slot_names"][slot]).to_lower()))
		var mid := UIKit.vbox(0)
		mid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(mid)
		mid.add_child(UIKit.label(String(rules["slot_names"][slot]), 13, UIKit.DIM))
		if id == "":
			mid.add_child(UIKit.label("Empty", 16, UIKit.DIM))
		else:
			var a: Dictionary = GameData.artifact(id)
			mid.add_child(UIKit.label(a["name"], 16, UIKit.RARITY.get(a["rarity"], UIKit.PARCHMENT).lightened(0.2)))
			var t := UIKit.label(_effect_text(a), 14, UIKit.DIM)
			t.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			t.custom_minimum_size = Vector2(190, 0)
			mid.add_child(t)
			var off := UIKit.button("Take off", func(): _done(gs.unequip_artifact(hero, slot)), "Move the %s to the pack." % a["name"])
			off.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			off.disabled = not _may_act()
			row.add_child(off)
		v.add_child(card)
	v.add_child(_heading("Pack"))
	var pack: Array = hero.get("pack", [])
	if pack.is_empty():
		var hint := UIKit.label("Nothing spare. Relics lie on old battlefields and in lairs, fall from beaten heroes, and are sold at a %s." % GameData.building_name("relic_vault", GameData.hero_classes[hero["class_id"]].get("faction", "")), 14, UIKit.DIM)
		hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		v.add_child(hint)
	for id in pack:
		var a: Dictionary = GameData.artifact(id)
		var card := _card()
		var row := UIKit.hbox(10)
		card.add_child(row)
		row.add_child(UIKit.relic_tile(id, 52))
		var mid := UIKit.vbox(0)
		mid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(mid)
		mid.add_child(UIKit.label(a["name"], 16, UIKit.RARITY.get(a["rarity"], UIKit.PARCHMENT).lightened(0.2)))
		var t := UIKit.label(_effect_text(a), 14, UIKit.DIM)
		t.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		t.custom_minimum_size = Vector2(190, 0)
		mid.add_child(t)
		var err := GameState.artifact_problem(hero, id)
		if err == "" and worn.values().has(id):
			err = "The hero already wears one. A second gives nothing."
		if err == "" and not _may_act():
			err = "Not this hero's turn."
		var wear := UIKit.button("Wear", func(): _done(gs.equip_artifact(hero, id)), err if err != "" else _wear_hint(id))
		wear.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		wear.disabled = err != ""
		row.add_child(wear)
		v.add_child(card)
	return v


## What a relic does, without its flavour sentence where the text has one.
func _effect_text(a: Dictionary) -> String:
	return String(a["text"])


func _wear_hint(id: String) -> String:
	var worn: Dictionary = hero.get("artifacts", {})
	var slots := GameState.artifact_slots(id)
	for sl in slots:
		if not worn.has(sl):
			return "Put on the %s." % GameData.artifact(id)["name"]
	return "Put on the %s in place of the %s." % [GameData.artifact(id)["name"], GameData.artifact(worn[slots[0]])["name"]]


# --- Helpers ---------------------------------------------------------------------

## Only the player whose turn it is may change the hero.
func _may_act() -> bool:
	return hero["alive"] and hero["owner"] == gs.current_index()


func _column(index: int) -> VBoxContainer:
	var v := UIKit.vbox(6)
	v.custom_minimum_size = Vector2(COL_W[index], 0)
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	return v


func _heading(text: String) -> Control:
	var v := UIKit.vbox(2)
	v.add_child(UIKit.spacer(6))
	v.add_child(UIKit.heading(text))
	return v


func _card() -> PanelContainer:
	var p := UIKit.card([12, 10, 12, 10])
	p.mouse_filter = Control.MOUSE_FILTER_PASS
	return p


func _done(err: String) -> void:
	_status.text = err
	if err != "":
		Audio.sfx("ui_deny")
	else:
		Audio.sfx("transfer")
	changed.emit()
	refresh()
