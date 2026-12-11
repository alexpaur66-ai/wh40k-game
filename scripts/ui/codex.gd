class_name CodexWindow
extends PanelContainer
## The codex (decision 0032): every army, hero class, skill, title, power, relic, monster,
## place and sub-faction of the game, each with its picture, its numbers and a line of
## lore. Everything but the lore lines (data/codex.json) is read from the game's own data,
## so it never goes stale. Opened from the main menu, the top bar and F1.

signal closed

const SECTIONS := [["armies", "Armies"], ["heroes", "Heroes"], ["powers", "Powers"], ["relics", "Relics"],
	["monsters", "Monsters"], ["places", "Places"], ["subfactions", "Sub-factions"]]
const LIST_W := 300
const PAGE := Vector2(940, 600)
const KINDS := {"site": "Site to capture", "shrine": "Shrine", "cache": "Cache", "artifact": "Relic find", "lair": "Lair"}

static var _lore: Dictionary = {}

var gs: GameState
var _tabs: TabStrip
var _list: VBoxContainer
var _page: VBoxContainer
var _group := ButtonGroup.new()
var _section := ""


## The lore lines of data/codex.json.
static func lore() -> Dictionary:
	if _lore.is_empty():
		var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string("res://data/codex.json"))
		_lore = parsed if parsed is Dictionary else {"_": {}}
	return _lore


func setup(state: GameState) -> void:
	gs = state
	theme = UIKit.theme()
	UIKit.dress_window(self, "Codex")
	var v := UIKit.vbox(10)
	add_child(v)
	_tabs = TabStrip.make(SECTIONS.map(func(s): return s[1]))
	_tabs.alignment = BoxContainer.ALIGNMENT_CENTER
	v.add_child(_tabs)
	var body := UIKit.hbox(14)
	v.add_child(body)
	var list_scroll := ScrollContainer.new()
	list_scroll.custom_minimum_size = Vector2(LIST_W, PAGE.y)
	list_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	body.add_child(UIKit.well(list_scroll, [8, 8, 8, 8]))
	_list = UIKit.vbox(2)
	_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	list_scroll.add_child(_list)
	var page_scroll := ScrollContainer.new()
	page_scroll.custom_minimum_size = PAGE
	page_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	body.add_child(page_scroll)
	_page = UIKit.vbox(10)
	_page.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	page_scroll.add_child(_page)
	var foot := UIKit.hbox(10)
	var note := UIKit.label("F1 opens the codex from anywhere.", 15, UIKit.DIM)
	note.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	note.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	foot.add_child(note)
	foot.add_child(UIKit.icon_button("Close  [Esc]", "close", func(): closed.emit()))
	v.add_child(foot)
	_tabs.picked.connect(func(i): show_section(String(SECTIONS[i][0])))
	_tabs.select(0)


func _input(event: InputEvent) -> void:
	if not (event is InputEventKey) or not is_visible_in_tree():
		return
	if event.pressed and not event.echo and event.keycode in [KEY_ESCAPE, KEY_F1]:
		closed.emit()
	# The screen under the codex (the battlefield, the stronghold, the map) takes no keys
	# meanwhile; the sound keys and the settings (M, F10, F11) still work.
	if not event.keycode in [KEY_M, KEY_F10, KEY_F11]:
		get_viewport().set_input_as_handled()


## Fills the list with one section's entries and shows the first.
func show_section(id: String) -> void:
	_section = id
	UIKit.clear(_list)
	var first := Callable()
	var intro := String(lore().get("sections", {}).get(id, ""))
	if intro != "":
		var l := UIKit.label(intro, 14, UIKit.DIM)
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		l.custom_minimum_size = Vector2(LIST_W - 30, 0)
		_list.add_child(l)
	for group in _entries(id):
		_list.add_child(UIKit.heading(String(group[0]), 14))
		for e in group[1]:
			var show: Callable = e[1]
			var b := Button.new()
			b.text = String(e[0])
			b.flat = true
			b.toggle_mode = true
			b.button_group = _group
			b.alignment = HORIZONTAL_ALIGNMENT_LEFT
			b.focus_mode = Control.FOCUS_NONE
			b.add_theme_color_override("font_color", UIKit.PARCHMENT)
			b.add_theme_color_override("font_hover_color", UIKit.GOLD)
			b.add_theme_color_override("font_pressed_color", UIKit.GOLD_HI)
			b.add_theme_color_override("font_hover_pressed_color", UIKit.GOLD_HI)
			b.add_theme_font_size_override("font_size", 16)
			b.pressed.connect(func(): _open(show))
			_list.add_child(b)
			if not first.is_valid():
				first = show
				b.set_pressed_no_signal(true)
	if first.is_valid():
		_open(first)


func _open(show: Callable) -> void:
	UIKit.clear(_page)
	show.call()


## A section's entries: [[group heading, [[name, Callable that fills the page], ...]], ...].
func _entries(id: String) -> Array:
	var out: Array = []
	match id:
		"armies":
			for f in GameData.faction_ids():
				var fd: Dictionary = GameData.factions[f]
				var items: Array = [["The %s" % fd["name"], _faction_page.bind(f)]]
				for u in fd["units"] + fd["alt_units"]:
					items.append([String(GameData.unit(u)["name"]), _unit_page.bind(u)])
				out.append([fd["name"], items])
		"heroes":
			for f in GameData.faction_ids():
				var items: Array = []
				for c in GameData.factions[f]["hero_classes"]:
					items.append([String(GameData.hero_classes[c]["name"]), _class_page.bind(c)])
				if f == "chaos" and GameData.hero_classes.has("chaos_spawn"):
					items.append([String(GameData.hero_classes["chaos_spawn"]["name"]), _class_page.bind("chaos_spawn")])
				out.append([GameData.factions[f]["name"], items])
			var skills: Array = []
			for sid in GameData.skills:
				skills.append([String(GameData.skills[sid]["name"]), _skill_page.bind(sid)])
			out.append(["Skills", skills])
			var titles: Array = []
			for f in GameData.faction_ids():
				titles.append(["Titles of the %s" % GameData.factions[f]["name"], _titles_page.bind(f)])
			if not GameData.chaos_boons.get("boons", {}).is_empty():
				titles.append(["Gifts of the Dark Gods", _gifts_page])
			out.append(["Titles", titles])
		"powers":
			for d in GameData.disciplines:
				var items: Array = [[String(GameData.disciplines[d]["name"]), _discipline_page.bind(d)]]
				for lv in range(1, 5):
					for pid in GameData.powers:
						var p: Dictionary = GameData.powers[pid]
						if String(p["discipline"]) == d and int(p["level"]) == lv:
							items.append(["%s  (%s)" % [p["name"], ["I", "II", "III", "IV"][lv - 1]], _power_page.bind(pid)])
				out.append([GameData.disciplines[d]["name"], items])
		"relics":
			var rules: Dictionary = GameData.artifact_rules
			for slot in rules["slots"]:
				var items: Array = []
				for aid in GameData.artifacts:
					if String(GameData.artifacts[aid]["slot"]) == slot:
						items.append([String(GameData.artifacts[aid]["name"]), _relic_page.bind(aid)])
				items.sort_custom(func(a, b): return String(a[0]) < String(b[0]))
				out.append([rules["slot_names"][slot], items])
		"monsters":
			var fams: Dictionary = GameData.neutrals.get("families", {})
			for fid in fams:
				var fam: Dictionary = fams[fid]
				var items: Array = [[String(fam["name"]), _family_page.bind(fid)]]
				for u in fam["units"]:
					items.append([String(GameData.unit(u)["name"]), _unit_page.bind(u)])
				if String(fam.get("boss", "")) != "":
					items.append([String(GameData.unit(fam["boss"])["name"]), _unit_page.bind(String(fam["boss"]))])
				out.append([fam["name"], items])
		"places":
			var by_kind := {}
			for oid in GameData.world["objects"]:
				var od: Dictionary = GameData.world["objects"][oid]
				if Campaign.data.get("objects", {}).has(oid):
					continue   # the campaign's own places are met in its story
				var k := String(od.get("kind", ""))
				if not by_kind.has(k):
					by_kind[k] = []
				by_kind[k].append([String(od["name"]), _place_page.bind(oid)])
			for k in ["site", "shrine", "cache", "artifact", "lair"]:
				if by_kind.has(k):
					out.append([String(KINDS[k]) + "s", by_kind[k]])
		"subfactions":
			for f in GameData.faction_ids():
				var items: Array = []
				for sid in GameData.subfaction_ids(f):
					items.append([String(GameData.subfaction(f, sid)["name"]), _subfaction_page.bind(f, sid)])
				out.append([GameData.factions[f]["name"], items])
	return out


# --- Pages ---------------------------------------------------------------------------------

func _faction_page(f: String) -> void:
	var fd: Dictionary = GameData.factions[f]
	var head := UIKit.hbox(16)
	head.add_child(Art.rect(Art.emblem(f), Vector2(110, 110)))
	var t := UIKit.vbox(4)
	t.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	t.add_child(_title(String(fd["name"]), UIKit.faction_text(f)))
	t.add_child(_para(String(fd.get("flavour", ""))))
	t.add_child(_para("Stronghold: %s. Pays in %s." % [fd["town_name"], GameData.currency(f)], UIKit.DIM))
	head.add_child(t)
	_page.add_child(head)
	_page.add_child(UIKit.heading("Heroes"))
	var heroes := HFlowContainer.new()
	heroes.add_theme_constant_override("h_separation", 10)
	for c in fd["hero_classes"]:
		heroes.add_child(UIKit.portrait_card(Art.hero(c), "", String(GameData.hero_classes[c]["name"]), Vector2(110, 138), true))
	_page.add_child(heroes)
	_page.add_child(UIKit.heading("Troops, tier by tier (each dwelling raises one of the two)"))
	var grid := GridContainer.new()
	grid.columns = 4
	grid.add_theme_constant_override("h_separation", 10)
	grid.add_theme_constant_override("v_separation", 10)
	for row in [fd["units"], fd["alt_units"]]:
		for u in row:
			grid.add_child(UIKit.portrait_card(Art.unit(u), "T%d" % int(GameData.unit(u)["tier"]), UIKit.unit_tooltip(u), Vector2(104, 130)))
	_page.add_child(grid)


func _unit_page(id: String) -> void:
	var u: Dictionary = GameData.unit(id)
	var head := UIKit.hbox(18)
	head.add_child(UIKit.portrait_card(Art.unit(id), "", String(u["name"]), Vector2(240, 300)))
	var t := UIKit.vbox(6)
	t.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(t)
	var f := String(u.get("faction", ""))
	t.add_child(_title(String(u["name"])))
	var who := ""
	if f == "neutral":
		var fam := GameData.family(String(u.get("family", "")))
		who = "%s%s" % [fam.get("name", "Neutral"), ", its lord" if bool(u.get("boss", false)) else ", tier %d" % int(u["tier"])]
	else:
		var fd: Dictionary = GameData.factions.get(f, {})
		var alt: bool = fd.get("alt_units", []).has(id)
		who = "%s, tier %d%s" % [fd.get("name", f), int(u["tier"]), " (the dwelling's second choice)" if alt else ""]
	t.add_child(UIKit.label(who, 16, UIKit.faction_text(f) if GameData.factions.has(f) else UIKit.GOLD))
	var lore_line := String(lore().get("units", {}).get(id, ""))
	if lore_line != "":
		t.add_child(_para(lore_line, UIKit.PARCHMENT, true))
	var grid := GridContainer.new()
	grid.columns = 3
	grid.add_theme_constant_override("h_separation", 24)
	grid.add_theme_constant_override("v_separation", 6)
	grid.add_child(UIKit.icon_label("attack", "Attack %d" % int(u["attack"]), 16))
	grid.add_child(UIKit.icon_label("defense", "Defence %d" % int(u["defense"]), 16))
	grid.add_child(UIKit.icon_label("health", "Health %d" % int(u["hp"]), 16))
	grid.add_child(UIKit.icon_label("damage", "Damage %d-%d" % [int(u["damage"][0]), int(u["damage"][1])], 16))
	grid.add_child(UIKit.icon_label("speed", "Speed %d" % int(u["speed"]), 16))
	grid.add_child(UIKit.label("Shoots" if bool(u.get("ranged", false)) else "Fights hand to hand", 16))
	t.add_child(grid)
	if f != "neutral":
		var cost := UIKit.cost_row(u.get("cost", {}), f, 16, UIKit.GOLD, "Costs ")
		t.add_child(cost)
		t.add_child(UIKit.label("%d join each week" % int(u["growth"]), 15, UIKit.DIM))
	for tr in TacticalBattle.unit_traits(id):
		var info := TacticalBattle.trait_info(String(tr))
		t.add_child(_para("[b]%s.[/b] %s" % [info.get("name", tr), info.get("text", "")], UIKit.PARCHMENT, false, true))
	_page.add_child(head)


func _class_page(c: String) -> void:
	var cls: Dictionary = GameData.hero_classes[c]
	var head := UIKit.hbox(18)
	head.add_child(UIKit.portrait_card(Art.hero(c), "", String(cls["name"]), Vector2(240, 300), true))
	var t := UIKit.vbox(6)
	t.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(t)
	var f := String(cls.get("faction", ""))
	t.add_child(_title(String(cls["name"])))
	t.add_child(UIKit.label(String(GameData.factions.get(f, {}).get("name", "")), 16, UIKit.faction_text(f)))
	var lore_line := String(lore().get("classes", {}).get(c, ""))
	if lore_line != "":
		t.add_child(_para(lore_line, UIKit.PARCHMENT, true))
	var base: Dictionary = cls["base"]
	var grow: Dictionary = cls.get("per_level", {})
	t.add_child(UIKit.heading("At level 1, and each level more"))
	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 24)
	grid.add_child(UIKit.icon_label("attack", "Attack %d  (+%d)" % [int(base["attack"]), int(grow.get("attack", 0))], 16))
	grid.add_child(UIKit.icon_label("defense", "Defence %d  (+%d)" % [int(base["defense"]), int(grow.get("defense", 0))], 16))
	grid.add_child(UIKit.icon_label("health", "Health %d  (+%d)" % [int(base["hp"]), int(grow.get("hp", 0))], 16))
	grid.add_child(UIKit.icon_label("damage", "Damage %d-%d  (+%d)" % [int(base["damage"][0]), int(base["damage"][1]), int(grow.get("damage", 0))], 16))
	grid.add_child(UIKit.icon_label("speed", "Speed %d" % int(base["speed"]), 16))
	t.add_child(grid)
	var skills: Array = GameData.favoured_skills(c)
	if skills.is_empty():
		t.add_child(_para("Learns no skills, casts no powers and wears no wargear.", UIKit.DIM))
	else:
		t.add_child(UIKit.heading("Skills it can learn"))
		var names: Array = skills.map(func(s): return String(GameData.skills[s]["name"]))
		var others: Array = GameData.other_skills(c).map(func(s): return String(GameData.skills[s]["name"]))
		var text := ", ".join(names) + ". Starts with %s." % GameData.skills[cls.get("starting_skill", skills[0])]["name"]
		if not others.is_empty():
			text += " Now and then a level-up offers one of the others: %s." % ", ".join(others)
		t.add_child(_para(text))
		var d := GameData.class_discipline(c)
		if d != "":
			var disc: Dictionary = GameData.disciplines[d]
			t.add_child(UIKit.heading("Discipline: %s" % disc["name"]))
			t.add_child(_para("%s Driven by %s; its points are called %s." % [disc["text"], GameData.skills[disc["skill"]]["name"], disc["points"]]))
	_page.add_child(head)


func _skill_page(sid: String) -> void:
	var sk: Dictionary = GameData.skills[sid]
	var head := UIKit.hbox(16)
	head.add_child(UIKit.skill_tile(sid, 0, 96.0))
	var t := UIKit.vbox(4)
	t.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(t)
	t.add_child(_title(String(sk["name"])))
	t.add_child(UIKit.label("%s family" % sk["family"], 16, UIKit.GOLD))
	t.add_child(_para(String(sk["text"])))
	_page.add_child(head)
	for r in range(1, 5):
		var row := UIKit.hbox(10)
		var b := UIKit.label(String(GameData.skill_ranks[r - 1]), 16, UIKit.GOLD)
		b.custom_minimum_size = Vector2(110, 0)
		row.add_child(b)
		row.add_child(_para(Spellbook.effects_line(sk["effects"], r)))
		_page.add_child(row)
	var who: Array = []
	var now_and_then: Array = []
	for c in GameData.hero_classes:
		if GameData.favoured_skills(c).has(sid):
			who.append(String(GameData.hero_classes[c]["name"]))
		elif GameData.other_skills(c).has(sid):
			now_and_then.append(String(GameData.hero_classes[c]["name"]))
	_page.add_child(UIKit.heading("Learned by"))
	var own := String(sk.get("faction", ""))
	var text := ", ".join(who) + "." if not who.is_empty() else "No class."
	if own != "":
		text = "A skill of the %s alone. Favoured by %s" % [GameData.factions[own]["name"], text]
	if not now_and_then.is_empty():
		text += " Now and then offered to: %s." % ", ".join(now_and_then)
	_page.add_child(_para(text))


func _titles_page(f: String) -> void:
	_page.add_child(_title("Titles of the %s" % GameData.factions[f]["name"], UIKit.faction_text(f)))
	_page.add_child(_para("A hero whose two skills both reach the rank named holds the title and its bonus. If several fit, the one with the higher ranks.", UIKit.DIM))
	for t in GameData.titles.get(f, []):
		var need := int(t.get("min_rank", GameData.title_min_rank))
		var card := UIKit.card([14, 10, 14, 10])
		var v := UIKit.vbox(2)
		card.add_child(v)
		v.add_child(UIKit.label(String(t["name"]), 18, UIKit.GOLD_HI))
		v.add_child(_para("%s and %s at %s or better. %s." % [GameData.skills[t["skills"][0]]["name"], GameData.skills[t["skills"][1]]["name"], GameData.skill_ranks[need - 1], t["bonus"]]))
		_page.add_child(card)


func _gifts_page() -> void:
	_page.add_child(_title("Gifts of the Dark Gods", UIKit.faction_text("chaos")))
	var who: Array = []
	for c in GameData.hero_classes:
		if bool(GameData.hero_classes[c].get("chaos_boons", false)):
			who.append(String(GameData.hero_classes[c]["name"]))
	_page.add_child(_para("At every level-up a %s is granted one gift at random, and gifts add up. There is also a %d%% chance at each level-up that the Dark Gods twist the hero into a Chaos Spawn instead." % [
		" or ".join(who), int(GameData.chaos_boons.get("spawn_chance_pct", 0))]))
	var boons: Dictionary = GameData.chaos_boons.get("boons", {})
	for bid in boons:
		var bd: Dictionary = boons[bid]
		var row := UIKit.hbox(10)
		row.add_child(UIKit.boon_tile(String(bid), 48.0))
		var words: Array = []
		for k in bd.get("effects", {}):
			words.append(Spellbook.effect_words(String(k), int(bd["effects"][k])))
		row.add_child(_para("[b]%s.[/b] %s" % [bd["name"], bd.get("text", ", ".join(words))], UIKit.PARCHMENT, false, true))
		_page.add_child(row)


func _discipline_page(d: String) -> void:
	var disc: Dictionary = GameData.disciplines[d]
	_page.add_child(_title(String(disc["name"]), Color(String(disc.get("color", "#d4a64a")))))
	_page.add_child(_para(String(disc["text"])))
	var classes: Array = disc["classes"].map(func(c): return String(GameData.hero_classes[c]["name"]))
	_page.add_child(_para("Cast by: %s. Driven by %s. Points: %s." % [", ".join(classes), GameData.skills[disc["skill"]]["name"], disc["points"]], UIKit.DIM))
	_page.add_child(_para("Level I powers need no rank in the skill; Advanced opens level II, Expert level III and Master level IV. Powers are learned in the faction's shrines of powers, and a few belong to one sub-faction alone.", UIKit.DIM))
	for lvl in range(1, 5):
		var ids: Array = []
		for pid in GameData.powers:
			if String(GameData.powers[pid]["discipline"]) == d and int(GameData.powers[pid]["level"]) == lvl:
				ids.append(pid)
		if ids.is_empty():
			continue
		_page.add_child(UIKit.heading("Level %s" % ["I", "II", "III", "IV"][lvl - 1], 15))
		for pid in ids:
			var p: Dictionary = GameData.powers[pid]
			var row := UIKit.hbox(10)
			row.add_child(UIKit.power_tile(pid, 48))
			var kind := String(Spellbook.KINDS.get(String(p["effect"]["type"]), "Power"))
			row.add_child(_para("[b]%s[/b]  [color=#%s]%s %s, %d %s[/color]\n%s" % [p["name"], UIKit.DIM.to_html(false), kind,
				"on the map" if String(p["use"]) == "map" else "in battle", Powers.cost(pid), disc["points"], p["text"]], UIKit.PARCHMENT, false, true))
			_page.add_child(row)


func _power_page(pid: String) -> void:
	var p: Dictionary = GameData.powers[pid]
	var disc: Dictionary = GameData.disciplines.get(String(p["discipline"]), {})
	var head := UIKit.hbox(16)
	head.add_child(UIKit.power_tile(pid, 96))
	var t := UIKit.vbox(4)
	t.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(t)
	t.add_child(_title(String(p["name"])))
	var kind := String(Spellbook.KINDS.get(String(p["effect"]["type"]), "Power"))
	t.add_child(UIKit.label("%s, level %s  ·  %s %s  ·  %d %s" % [disc.get("name", ""), ["I", "II", "III", "IV"][int(p["level"]) - 1], kind,
		"on the map" if String(p["use"]) == "map" else "in battle", Powers.cost(pid), disc.get("points", "points")], 16, UIKit.GOLD))
	if p.has("subfaction"):
		var owner_f := ""
		for f in GameData.faction_ids():
			if GameData.subfaction_ids(f).has(String(p["subfaction"])):
				owner_f = f
		t.add_child(UIKit.label("Only for the %s" % GameData.subfaction(owner_f, String(p["subfaction"])).get("name", p["subfaction"]), 15, UIKit.DIM))
	t.add_child(_para(String(p["text"])))
	_page.add_child(head)


func _relic_page(aid: String) -> void:
	var a: Dictionary = GameData.artifact(aid)
	var rules: Dictionary = GameData.artifact_rules
	var head := UIKit.hbox(16)
	head.add_child(UIKit.relic_tile(aid, 110))
	var t := UIKit.vbox(4)
	t.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(t)
	t.add_child(_title(String(a["name"]), UIKit.RARITY.get(String(a["rarity"]), UIKit.PARCHMENT).lightened(0.2)))
	t.add_child(UIKit.label("%s  ·  %s" % [String(rules.get("rarity_names", {}).get(String(a["rarity"]), a["rarity"])), rules["slot_names"][a["slot"]]], 16, UIKit.GOLD))
	t.add_child(_para(String(a["text"])))
	var who: Array = a.get("who", []).map(func(f): return String(GameData.factions.get(f, {}).get("name", f)))
	if not who.is_empty():
		t.add_child(_para("Worn by heroes of the %s%s." % [", ".join(who), " (psykers only)" if bool(a.get("psyker", false)) else ""], UIKit.DIM))
	_page.add_child(head)


func _family_page(fid: String) -> void:
	var fam := GameData.family(fid)
	_page.add_child(_title(String(fam["name"])))
	var lore_line := String(lore().get("families", {}).get(fid, ""))
	if lore_line != "":
		_page.add_child(_para(lore_line, UIKit.PARCHMENT, true))
	var row := HFlowContainer.new()
	row.add_theme_constant_override("h_separation", 10)
	for u in fam["units"] + ([fam["boss"]] if String(fam.get("boss", "")) != "" else []):
		row.add_child(UIKit.portrait_card(Art.unit(u), "", UIKit.unit_tooltip(u), Vector2(120, 150)))
	_page.add_child(row)
	var lairs: Array = []
	for oid in GameData.world["objects"]:
		var od: Dictionary = GameData.world["objects"][oid]
		if String(od.get("kind", "")) == "lair" and _lair_family(oid) == fid:
			lairs.append(String(od["name"]))
	if not lairs.is_empty():
		_page.add_child(_para("Found in: %s." % ", ".join(lairs), UIKit.DIM))
	if String(fam.get("boss", "")) != "":
		var weeks := int(GameData.neutrals.get("rise", {}).get("weeks", 0))
		var text := "Its lord, the %s, leads the strongest lair." % GameData.unit(fam["boss"])["name"]
		if weeks > 0:
			text += " Beaten, it rises again %d weeks later, stronger, with a new relic." % weeks
		_page.add_child(_para(text))
		for tr in TacticalBattle.unit_traits(String(fam["boss"])):
			var info := TacticalBattle.trait_info(String(tr))
			_page.add_child(_para("[b]%s.[/b] %s" % [info.get("name", tr), info.get("text", "")], UIKit.PARCHMENT, false, true))


## The family whose units guard a lair on the skirmish map ("" if none is found).
func _lair_family(oid: String) -> String:
	for m in ["ember_reach"]:
		var map := GameData.load_map(m)
		for o in map.get("objects", []):
			if String(o.get("type", "")) == oid and o.has("guards"):
				var stacks: Array = []
				for g in o["guards"]:
					stacks.append({"unit": g[0], "count": int(g[1])})
				return GameState.guard_family(stacks)
	return ""


func _place_page(oid: String) -> void:
	var od: Dictionary = GameData.world["objects"][oid]
	var head := UIKit.hbox(18)
	var pic := Art.tex("objects", oid)
	if pic != null:
		var r := Art.rect(pic, Vector2(260, 260))
		r.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		head.add_child(UIKit.well(r, [6, 6, 6, 6]))
	var t := UIKit.vbox(6)
	t.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(t)
	t.add_child(_title(String(od["name"])))
	t.add_child(UIKit.label(String(KINDS.get(String(od.get("kind", "")), od.get("kind", ""))), 16, UIKit.GOLD))
	t.add_child(_para(String(od.get("text", ""))))
	if od.has("income"):
		var loot := UIKit.loot_row(od["income"], "", 44.0, " a day")
		loot.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
		t.add_child(loot)
	if bool(od.get("boss", false)):
		t.add_child(_para("A monster lord holds it, and a relic waits inside.", UIKit.DIM))
	_page.add_child(head)


func _subfaction_page(f: String, sid: String) -> void:
	var sd := GameData.subfaction(f, sid)
	_page.add_child(_title(String(sd["name"]), UIKit.faction_text(f)))
	_page.add_child(UIKit.label("%s  ·  %s" % [GameData.factions[f]["name"], sd["bonus"]], 16, UIKit.GOLD))
	_page.add_child(_para(String(sd["text"])))
	var own: Array = []
	for pid in GameData.powers:
		if String(GameData.powers[pid].get("subfaction", "")) == sid:
			own.append(pid)
	if not own.is_empty():
		_page.add_child(UIKit.heading("Its own powers"))
		for pid in own:
			var row := UIKit.hbox(10)
			row.add_child(UIKit.power_tile(pid, 48))
			row.add_child(_para("[b]%s.[/b] %s" % [GameData.powers[pid]["name"], GameData.powers[pid]["text"]], UIKit.PARCHMENT, false, true))
			_page.add_child(row)


# --- Helpers -------------------------------------------------------------------------------

func _title(text: String, col := UIKit.GOLD_HI) -> Label:
	var l := UIKit.label(text, 28, col)
	l.add_theme_font_override("font", UIKit.display_spaced(1))
	return l


func _para(text: String, col := UIKit.PARCHMENT, italic := false, bbcode := false) -> Control:
	if bbcode or italic:
		var r := UIKit.rich(("[i]%s[/i]" % text) if italic else text)
		r.add_theme_color_override("default_color", col)
		r.custom_minimum_size = Vector2(PAGE.x - 330, 0)
		r.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		return r
	var l := UIKit.label(text, 16, col)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.custom_minimum_size = Vector2(PAGE.x - 330, 0)
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	return l
