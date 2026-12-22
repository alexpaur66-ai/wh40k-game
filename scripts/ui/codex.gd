class_name CodexWindow
extends PanelContainer
## The codex (decision 0032): every army, hero class, skill, title, power, relic, monster,
## place and sub-faction of the game, each with its picture, its numbers and a line of
## lore. Everything but the lore lines (data/codex.json) is read from the game's own data,
## so it never goes stale. Opened from the main menu, the top bar and F1.

signal closed

const SECTIONS := [["armies", "Armies"], ["heroes", "Heroes"], ["powers", "Powers"], ["relics", "Relics"],
	["monsters", "Monsters"], ["places", "Places"], ["subfactions", "Sub-factions"], ["rules", "Rules of war"]]
const LIST_W := 300
const PAGE := Vector2(940, 600)
const KINDS := {"site": "Site to capture", "shrine": "Shrine", "cache": "Cache", "artifact": "Relic find", "lair": "Lair",
	"school": "School", "blessing": "Blessing", "camp": "Muster camp", "trade": "Trading post", "watchtower": "Watchtower", "font": "Font of power",
	"band": "Monsters that roam"}
## The places section's groups, in order: [heading, kinds]. A kind not named here is listed
## under the places to visit, so no place of the data is ever left out.
const PLACE_GROUPS := [["Sites to capture", ["site"]], ["Shrines", ["shrine"]],
	["Places to visit", ["school", "blessing", "camp", "trade", "watchtower", "font"]],
	["Caches", ["cache"]], ["Relic finds", ["artifact"]], ["Lairs", ["lair", "band"]]]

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


## Fills the list with one section's entries and shows the first, or in a game the first
## of the player's own faction (the armies and the heroes are listed by faction).
func show_section(id: String) -> void:
	_section = id
	UIKit.clear(_list)
	var first := Callable()
	var first_button: Button = null
	var mine := _own_faction_name()
	var mine_show := Callable()
	var mine_button: Button = null
	var intro := String(lore().get("sections", {}).get(id, ""))
	if intro != "":
		var l := UIKit.label(intro, 14, UIKit.DIM)
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		l.custom_minimum_size = Vector2(LIST_W - 30, 0)
		_list.add_child(l)
	for group in _entries(id):
		_list.add_child(UIKit.heading(String(group[0]), 14))
		var own := mine != "" and String(group[0]) == mine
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
				first_button = b
			if own and not mine_show.is_valid():
				mine_show = show
				mine_button = b
	if mine_show.is_valid():
		first = mine_show
		first_button = mine_button
	if first.is_valid():
		first_button.set_pressed_no_signal(true)
		_open(first)
		if first_button != mine_button:
			return
		# Scroll the list to the player's faction once it has been laid out.
		if is_inside_tree():
			get_tree().process_frame.connect(_scroll_to.bind(mine_button), CONNECT_ONE_SHOT)


## Scrolls the list so that entry `b` stands near the top, under its faction's heading.
func _scroll_to(b: Variant) -> void:
	if is_instance_valid(b) and (b as Node).is_inside_tree() and (b as Node).get_parent() == _list:
		(_list.get_parent() as ScrollContainer).scroll_vertical = maxi(0, int((b as Control).position.y) - 40)


## The name of the faction of the side whose turn it is, "" outside a game.
func _own_faction_name() -> String:
	if gs == null or gs.data.get("players", []).is_empty():
		return ""
	var f := String(gs.current_player().get("faction", ""))
	return String(GameData.factions.get(f, {}).get("name", ""))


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
				var group := 2   # the places to visit
				for g in PLACE_GROUPS.size():
					if PLACE_GROUPS[g][1].has(k):
						group = g
				if not by_kind.has(group):
					by_kind[group] = []
				by_kind[group].append([String(od["name"]), _place_page.bind(oid)])
			for g in PLACE_GROUPS.size():
				if by_kind.has(g):
					out.append([String(PLACE_GROUPS[g][0]), by_kind[g]])
		"rules":
			var items: Array = []
			var rules: Dictionary = lore().get("rules", {})
			for rid in rules:
				items.append([String(rules[rid]["name"]), _rules_page.bind(String(rid))])
			out.append(["How the war is fought", items])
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
	_voice(t, Flavour.unit(id))
	var grid := GridContainer.new()
	grid.columns = 3
	grid.add_theme_constant_override("h_separation", 24)
	grid.add_theme_constant_override("v_separation", 6)
	grid.add_child(UIKit.icon_label("attack", "Attack %d" % int(u["attack"]), 16))
	grid.add_child(UIKit.icon_label("defense", "Defence %d" % int(u["defense"]), 16))
	grid.add_child(UIKit.icon_label("health", "Health %d" % int(u["hp"]), 16))
	grid.add_child(UIKit.icon_label("damage", "Damage %d-%d" % [int(u["damage"][0]), int(u["damage"][1])], 16))
	grid.add_child(UIKit.icon_label("speed", "Speed %d" % int(u["speed"]), 16))
	grid.add_child(UIKit.label(("Shoots: reach %d hexes" % TacticalBattle.unit_range(id)) if bool(u.get("ranged", false)) else "Fights hand to hand", 16))
	t.add_child(grid)
	if f != "neutral":
		var cost := UIKit.cost_row(u.get("cost", {}), f, 16, UIKit.GOLD, "Costs ")
		t.add_child(cost)
		t.add_child(UIKit.label("%d join each week" % int(u["growth"]), 15, UIKit.DIM))
	for tr in TacticalBattle.unit_traits(id):
		var info := TacticalBattle.trait_info(String(tr))
		var line := "[b]%s.[/b] %s" % [info.get("name", tr), info.get("text", "")]
		if String(info.get("flavour", "")) != "":
			line += " [i]%s[/i]" % String(info["flavour"])
		t.add_child(_para(line, UIKit.PARCHMENT, false, true))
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
	_voice(t, Flavour.hero_class(c))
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
	if TacticalBattle.cfg().get("tenders", []).has(c):
		# What the class does on the battlefield that no other does (decision 0065).
		t.add_child(UIKit.heading("On the battlefield"))
		t.add_child(_para(rules_text("Tends the wounded: once a round, for free and without spending the turn, gives one wounded stack of its own troops within {tend_reach} hexes its health back, {tend_base} health and {tend_per_level} more for each level, and the stack's fallen stand up again as far as that reaches.")))
	var aura: Dictionary = TacticalBattle.cfg().get("auras", {}).get(c, {})
	if not aura.is_empty():
		# A hero whose presence is an aura (decision 0066).
		t.add_child(UIKit.heading("On the battlefield"))
		if int(aura.get("pct", 0)) > 0:
			t.add_child(_para("%s: its own troops within %d hexes of it deal %d%% more damage, and %d%% more for each of its levels, while it stands." % [aura["name"], int(aura["reach"]), int(aura["pct"]), int(aura.get("per_level", 0))]))
		elif int(aura.get("per_level", 0)) > 0:
			t.add_child(_para("%s: its own troops within %d hexes of it deal %d%% more damage for each of its levels, while it stands." % [aura["name"], int(aura["reach"]), int(aura["per_level"])]))
		if int(aura.get("null", 0)) > 0:
			# An aura that turns the warp aside (decision 0074).
			t.add_child(_para("%s: its own troops within %d hexes of it take %d%% less harm from powers and warp blasts while it stands%s." % [String(aura.get("null_name", aura["name"])), int(aura["reach"]), int(aura["null"]), ", and so does it while one of its stacks stands that near" if bool(aura.get("self", false)) else ""]))
		if int(aura.get("ward", 0)) > 0:
			# An aura that wards (decision 0071).
			t.add_child(_para("%s: its own troops within %d hexes of it take %d%% less of any damage while it stands%s." % [aura["name"], int(aura["reach"]), int(aura["ward"]), ", and so does it while one of its stacks stands that near" if bool(aura.get("self", false)) else ""]))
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
	_voice(t, Flavour.skill(sid))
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
	if disc.get("school", false):
		# A psychic school (decision 0057): its casters take it for good at a Great Shrine.
		var takers: Array = GameData.power_rules.get("schools", {}).get("classes", []).map(func(c): return String(GameData.hero_classes[c]["name"]))
		_page.add_child(_para("A psychic school. A %s takes one of the five, for good, at the first Great Shrine where the hero studies; its powers then come like the hero's own, by the rank of %s, paid from the same pool." % [
			" or a ".join(takers), GameData.skills[disc["skill"]]["name"]], UIKit.DIM))
	else:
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
			var kind := Spellbook.kind_name(p)
			var flav := String(p.get("flavour", ""))
			row.add_child(_para("[b]%s[/b]  [color=#%s]%s %s, %d %s[/color]\n%s%s" % [p["name"], UIKit.DIM.to_html(false), kind,
				Spellbook.where_words(pid), Powers.cost(pid), disc["points"], p["text"],
				("\n[i][color=#%s]%s[/color][/i]" % [UIKit.DIM.to_html(false), flav]) if flav != "" else ""], UIKit.PARCHMENT, false, true))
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
	var kind := Spellbook.kind_name(p)
	t.add_child(UIKit.label("%s, level %s  ·  %s %s  ·  %d %s" % [disc.get("name", ""), ["I", "II", "III", "IV"][int(p["level"]) - 1], kind,
		Spellbook.where_words(pid), Powers.cost(pid), disc.get("points", "points")], 16, UIKit.GOLD))
	if p.has("subfaction"):
		var owner_f := ""
		for f in GameData.faction_ids():
			if GameData.subfaction_ids(f).has(String(p["subfaction"])):
				owner_f = f
		t.add_child(UIKit.label("Only for the %s" % GameData.subfaction(owner_f, String(p["subfaction"])).get("name", p["subfaction"]), 15, UIKit.DIM))
	t.add_child(_para(String(p["text"])))
	if String(p.get("flavour", "")) != "":
		t.add_child(_para(String(p["flavour"]), UIKit.DIM, true))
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
	if String(a.get("flavour", "")) != "":
		t.add_child(_para(String(a["flavour"]), UIKit.DIM, true))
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
	_voice(_page, Flavour.family(fid))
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
	if String(fam.get("band", "")) != "":
		var joins: Array = []
		for f in Bands.cfg().get("join", {}).get(fid, []):
			joins.append(String(GameData.factions[f]["name"]))
		_page.add_child(_para("On the skirmish maps its lairs send out a %s that roams up to %d hexes around them%s." % [fam["band"], int(Bands.cfg().get("leash", 4)),
			(" and offers to join an army of the %s far stronger than itself" % " or ".join(joins)) if not joins.is_empty() else ""], UIKit.DIM))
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
	_voice(t, Flavour.place(oid))
	if od.has("income"):
		var loot := UIKit.loot_row(od["income"], "", 44.0, " a day")
		loot.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
		t.add_child(loot)
	if bool(od.get("boss", false)):
		t.add_child(_para("A monster lord holds it, and a relic waits inside.", UIKit.DIM))
	_place_gives(od, t)
	_page.add_child(head)


## What a place to visit gives, from its numbers, where its text alone says too little.
func _place_gives(od: Dictionary, t: VBoxContainer) -> void:
	var faction := String(gs.current_player()["faction"]) if gs != null else ""
	match String(od.get("kind", "")):
		"school":
			t.add_child(UIKit.cost_row(od.get("level_cost", {}), faction, 16, UIKit.GOLD, "One level, once for each hero: "))
		"blessing":
			var smash: Dictionary = od.get("desecration", {})
			var smashers: Array = []
			var others: Array = []
			for f in GameData.faction_ids():
				(smashers if smash.get("factions", []).has(f) else others).append(String(GameData.factions[f]["name"]))
			for b in [od.get("blessing", {}), smash]:
				if b.is_empty():
					continue
				var words: Array = []
				for k in b.get("effects", {}):
					words.append(Spellbook.effect_words(String(k), int(b["effects"][k])))
				var who := "For the %s" % " and the ".join(smashers if b == smash else others) if not smash.is_empty() else "For any hero"
				t.add_child(_para("[b]%s.[/b] %s: %s, until the week ends. Once a week for each hero." % [b["name"], who, ", ".join(words)], UIKit.PARCHMENT, false, true))
		"trade":
			for tr in od.get("trades", []):
				var row := UIKit.hbox(8)
				var what := UIKit.label(String(tr["label"]) + ":", 16, UIKit.PARCHMENT)
				what.custom_minimum_size = Vector2(170, 0)
				row.add_child(what)
				row.add_child(UIKit.label("pay", 16, UIKit.DIM))
				row.add_child(UIKit.cost_row(tr["give"], faction, 16))
				row.add_child(UIKit.label(", get", 16, UIKit.DIM))
				row.add_child(UIKit.cost_row(tr["get"], faction, 16))
				t.add_child(row)


func _subfaction_page(f: String, sid: String) -> void:
	var sd := GameData.subfaction(f, sid)
	_page.add_child(_title(String(sd["name"]), UIKit.faction_text(f)))
	_page.add_child(UIKit.label("%s  ·  %s" % [GameData.factions[f]["name"], sd["bonus"]], 16, UIKit.GOLD))
	_page.add_child(_para(String(sd["text"])))
	_voice(_page, Flavour.subfaction(sid))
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


func _rules_page(rid: String) -> void:
	var r: Dictionary = lore()["rules"][rid]
	_page.add_child(_title(String(r["name"])))
	if String(r.get("lore", "")) != "":
		_page.add_child(_para(String(r["lore"]), UIKit.PARCHMENT, true))
	for p in r.get("paras", []):
		_page.add_child(_para(rules_text(String(p))))
	if bool(r.get("levels", false)):
		var conf := AIPlayer.config()
		for id in AIPlayer.level_ids():
			var lv: Dictionary = conf["levels"][id]
			var card := UIKit.card([14, 10, 14, 10])
			var v := UIKit.vbox(2)
			card.add_child(v)
			v.add_child(UIKit.label(String(lv["name"]) + ("   (the default)" if String(id) == String(conf["default"]) else ""), 18, UIKit.GOLD_HI))
			v.add_child(_para(String(lv.get("text", ""))))
			_page.add_child(card)


## A rules page's text with its numbers filled in from the game's data, so they never go
## stale: {retreat_level}, {lose_pct} and {below_pct} from the computer's default level,
## {income} and {army} from the handicaps the new-game window offers.
static func rules_text(text: String) -> String:
	var d := AIPlayer.level(String(AIPlayer.config()["default"]))
	return text.format({
		"retreat_level": int(d.get("retreat_min_level", 2)),
		"lose_pct": int(round((1.0 - float(d.get("retreat_odds", 0.9))) * 100.0)),
		"below_pct": int(round(float(d.get("retreat_below", 0.25)) * 100.0)),
		"income": _or_list(NewGameSetup.INCOME_PCTS),
		"army": _or_list(NewGameSetup.ARMY_PCTS),
		# Roaming bands (decision 0049), from data/neutrals.json.
		"band_week": int(Bands.cfg().get("from_week", 2)),
		"band_share": int(Bands.cfg().get("share_pct", 34)),
		"band_leash": int(Bands.cfg().get("leash", 4)),
		"band_guard": int(Bands.cfg().get("raid_guard", 2)),
		"raid_days": int(Bands.cfg().get("raid_days", 7)),
		"flee_ratio": ("%.1f" % float(Bands.cfg().get("flee_ratio", 3.0))).trim_suffix(".0"),
		"month_loot": int(Bands.cfg().get("month", {}).get("loot_pct", 50)),
		# Weapons and their reach (decision 0060), from data/tactics.json.
		"reach_line": int(TacticalBattle.cfg().get("rules", {}).get("range_full", 5)),
		"reach_short": _reach_of("short"),
		"reach_heavy": _reach_of("heavy"),
		"beyond_pct": int(TacticalBattle.cfg().get("rules", {}).get("long_range_pct", 40)),
		"melee_pct": int(TacticalBattle.cfg().get("rules", {}).get("shooter_melee_pct", 75)),
		"on_the_move": _and_list(_units_with_trait("assault")),
		# Guns answer a charge (decision 0064).
		"overwatch_pct": int(TacticalBattle.cfg().get("rules", {}).get("overwatch_pct", 0)),
		"overwatch_flame_pct": int(TacticalBattle.cfg().get("rules", {}).get("overwatch_flame_pct", 0)),
		# Tending the wounded (decision 0065).
		"tenders": _or_list(TacticalBattle.cfg().get("tenders", []).map(func(c): return "the " + String(GameData.hero_classes.get(c, {}).get("name", c)))),
		"tend_base": int(TacticalBattle.cfg().get("rules", {}).get("tend_base", 0)),
		"tend_per_level": int(TacticalBattle.cfg().get("rules", {}).get("tend_per_level", 0)),
		"tend_reach": int(TacticalBattle.cfg().get("rules", {}).get("tend_reach", 0)),
		# A hero's presence (decision 0066): the Captain's aura and the Space Marines' close quarters.
		"captain_aura": String(_aura("captain").get("name", "")),
		"captain_aura_pct": int(_aura("captain").get("pct", 0)),
		"captain_aura_per_level": int(_aura("captain").get("per_level", 0)),
		"captain_aura_reach": int(_aura("captain").get("reach", 0)),
		"captain_aura_at_10": int(_aura("captain").get("pct", 0)) + 10 * int(_aura("captain").get("per_level", 0)),
		# The Canoness's Rod of Office and Null Rod (decision 0074).
		"canoness_aura": String(_aura("canoness").get("name", "")),
		"canoness_aura_per_level": int(_aura("canoness").get("per_level", 0)),
		"canoness_aura_reach": int(_aura("canoness").get("reach", 0)),
		"canoness_aura_at_10": int(_aura("canoness").get("pct", 0)) + 10 * int(_aura("canoness").get("per_level", 0)),
		"canoness_null": String(_aura("canoness").get("null_name", "")),
		"canoness_null_pct": int(_aura("canoness").get("null", 0)),
		"close_fighters": _and_list(_units_with_trait("normal_melee")),
		# Troops with ways of their own (decision 0067): teleport strike and indirect fire.
		"teleporters": _and_list(_units_with_trait("teleport")),
		"teleport_keep": int(TacticalBattle.trait_info("teleport").get("keep", 0)),
		"indirect_guns": _and_list(_units_with_trait("indirect")),
		"indirect_pct": int(TacticalBattle.trait_info("indirect").get("pct", 0)),
		# Specialists of the line (decision 0068).
		"infiltrators": _and_list(_units_with_trait("infiltrate")),
		"infiltrate_ahead": int(TacticalBattle.trait_info("infiltrate").get("ahead", 0)),
		"last_shot_units": _and_list(_units_with_trait("last_shot")),
		"last_shot_pct": int(TacticalBattle.trait_info("last_shot").get("pct", 0)),
		"shock_units": _and_list(_units_with_trait("shock_assault")),
		"shock_pct": int(TacticalBattle.trait_info("shock_assault").get("pct", 0)),
		"marauder_units": _and_list(_units_with_trait("marauders")),
		"braced_guns": _and_list(_units_with_trait("long_range")),
		# Powers that work the ground (decision 0082).
		"gate_name": String(GameData.powers["gate_of_infinity"]["name"]),
		"jump_name": String(GameData.powers["da_jump"]["name"]),
		"smoke_name": String(GameData.powers["smokescreen"]["name"]),
		"cursed_name": String(GameData.powers["cursed_earth"]["name"]),
		"vortex_name": String(GameData.powers["vortex_of_doom"]["name"]),
		"gate_keep": int(TacticalBattle.gate_of("gate_of_infinity").get("keep", 0)),
		"jump_keep": int(TacticalBattle.gate_of("da_jump").get("keep", 0)),
		"smoke_rounds": int(TacticalBattle.ground_of("smokescreen").get("rounds", 0)),
		"cursed_rounds": int(TacticalBattle.ground_of("cursed_earth").get("rounds", 0)),
		"vortex_rounds": int(TacticalBattle.ground_of("vortex_of_doom").get("rounds", 0)),
		"vortex_pct": int(TacticalBattle.ground_of("vortex_of_doom").get("pct", 0)),
		"telly_name": String(GameData.powers["tellyporta"]["name"]),
		"telly_keep": int(TacticalBattle.gate_of("tellyporta").get("keep", 0)),
		"fire_name": String(GameData.powers["purge_the_unclean"]["name"]),
		"fire_rounds": int(TacticalBattle.ground_of("purge_the_unclean").get("rounds", 0)),
		"hallow_name": String(GameData.powers["divine_ministration"]["name"]),
		"hallow_rounds": int(TacticalBattle.ground_of("divine_ministration").get("rounds", 0)),
		"hallow_pct": int(TacticalBattle.ground_of("divine_ministration").get("pct", 0)),
		"dark_name": String(GameData.powers["dark_obscuration"]["name"]),
		"dark_rounds": int(TacticalBattle.ground_of("dark_obscuration").get("rounds", 0)),
		"dark_within": int(TacticalBattle.ground_of("dark_obscuration").get("within", 0)),
		# Three troops with a rule of their own (decision 0077).
		"bitz_units": _and_list(_units_with_trait("good_bitz")),
		"bitz_pct": int(TacticalBattle.trait_info("good_bitz").get("pct", 0)),
		"ladz_units": _and_list(_units_with_trait("da_boss_ladz")),
		"ladz_ward": int(TacticalBattle.trait_info("da_boss_ladz").get("ward_pct", 0)),
		"icon_units": _and_list(_units_with_trait("chaos_icon")),
		"icon_fail": int(round(pow(float(TacticalBattle.trait_info("dark_pact").get("fail_pct", 0)), 2.0) / 100.0)),
		# The Space Marines' line (decision 0078).
		"squad_units": _and_list(_units_with_trait("combat_squads")),
		"rapid_units": _and_list(_units_with_trait("rapid_fire")),
		"rapid_pct": int(TacticalBattle.trait_info("rapid_fire").get("pct", 0)),
		"rapid_within": int(TacticalBattle.trait_info("rapid_fire").get("within", 0)),
		"focus_units": _and_list(_units_with_trait("target_elimination")),
		"focus_pct": int(TacticalBattle.trait_info("target_elimination").get("pct", 0)),
		"ramp_units": _and_list(_units_with_trait("assault_ramp")),
		"ramp_move": int(TacticalBattle.trait_info("assault_ramp").get("move", 0)),
		# Four more Ork troops (decision 0079).
		"scav_units": _and_list(_units_with_trait("thievin_scavengers")),
		"scav_chance": int(TacticalBattle.trait_info("thievin_scavengers").get("chance", 0)),
		"scav_points": int(TacticalBattle.trait_info("thievin_scavengers").get("points", 0)),
		"throttle_units": _and_list(_units_with_trait("full_throttle")),
		"throttle_run": int(TacticalBattle.trait_info("full_throttle").get("run", 0)),
		"throttle_need": int(TacticalBattle.cfg().get("rules", {}).get("charge_min", 0)),
		"piston_units": _and_list(_units_with_trait("piston_brutality")),
		"piston_lo": int((TacticalBattle.trait_info("piston_brutality").get("damage", [0, 0]) as Array)[0]),
		"piston_hi": int((TacticalBattle.trait_info("piston_brutality").get("damage", [0, 0]) as Array)[1]),
		"trip_units": _and_list(_units_with_trait("shooty_power_trip")),
		"trip_harm": int(TacticalBattle.trait_info("shooty_power_trip").get("harm", 0)),
		"trip_more": int(TacticalBattle.trait_info("shooty_power_trip").get("more", 0)),
		"trip_toll": int(TacticalBattle.trait_info("shooty_power_trip").get("toll_pct", 0)),
		"trip_pct": int(TacticalBattle.trait_info("shooty_power_trip").get("pct", 0)),
		"trip_more_pct": int(TacticalBattle.trait_info("shooty_power_trip").get("more_pct", 0)),
		# Four troops of the Sororitas (decision 0080).
		"faith_units": _and_list(_units_with_trait("defenders_of_the_faith")),
		"fervour_units": _and_list(_units_with_trait("impetuous_fervour")),
		"fervour_pct": int(TacticalBattle.trait_info("impetuous_fervour").get("pct", 0)),
		"fervour_near": int(TacticalBattle.trait_info("impetuous_fervour").get("near_pct", 0)),
		"storm_units": _and_list(_units_with_trait("storm_of_retribution")),
		"storm_pct": int(TacticalBattle.trait_info("storm_of_retribution").get("pct", 0)),
		"sworn_units": _and_list(_units_with_trait("sworn_protectors")),
		"sworn_ward": int(TacticalBattle.trait_info("sworn_protectors").get("ward_pct", 0)),
		# The last troops without a rule of their own (decision 0081).
		"wisdom_units": _and_list(_units_with_trait("wisdom_of_the_ancients")),
		"wisdom_reach": int(TacticalBattle.trait_info("wisdom_of_the_ancients").get("reach", 0)),
		"wisdom_pct": int(TacticalBattle.trait_info("wisdom_of_the_ancients").get("pct", 0)),
		"gods_units": _and_list(_units_with_trait("for_the_dark_gods")),
		"terror_units": _and_list(_units_with_trait("terrifying_assault")),
		"terror_pct": int(TacticalBattle.trait_info("terrifying_assault").get("pct", 0)),
		"ascension_units": _and_list(_units_with_trait("dark_ascension")),
		"ascension_reach": int(TacticalBattle.trait_info("dark_ascension").get("reach", 0)),
		"ascension_pct": int(TacticalBattle.trait_info("dark_ascension").get("pct", 0)),
		"defiler_units": _and_list(_units_with_trait("daemonforge")),
		"forge_pct": int(TacticalBattle.trait_info("daemonforge").get("pct", 0)),
		# Dark pacts (decision 0069).
		"pact_units": _and_list(_units_with_trait("dark_pact")),
		"pact_pct": int(TacticalBattle.trait_info("dark_pact").get("pct", 0)),
		"pact_fail": int(TacticalBattle.trait_info("dark_pact").get("fail_pct", 0)),
		"pact_toll": int(TacticalBattle.trait_info("dark_pact").get("toll_pct", 0)),
		"bloodshed_units": _and_list(_units_with_trait("unholy_bloodshed")),
		"bloodshed_pct": int(TacticalBattle.trait_info("unholy_bloodshed").get("pct", 0)),
		"glory_pct": int(TacticalBattle.trait_info("chance_for_glory").get("pct", 0)),
		# The Waaagh! and Righteous Paragons (decision 0070).
		"waaagh_units": _and_list(_units_with_trait("waaagh")),
		"waaagh_move": int(TacticalBattle.trait_info("waaagh").get("move", 0)),
		"waaagh_pct": int(TacticalBattle.trait_info("waaagh").get("pct", 0)),
		"krump_units": _and_list(_units_with_trait("krumpin_time")),
		"krump_ward": int(TacticalBattle.trait_info("krumpin_time").get("ward_pct", 0)),
		"biggest_pct": int(TacticalBattle.trait_info("da_biggest").get("pct", 0)),
		"paragon_units": _and_list(_units_with_trait("righteous_paragons")),
		"paragon_pct": int(TacticalBattle.trait_info("righteous_paragons").get("pct", 0)),
		# The Oath of Moment and the Librarian's Mental Fortress (decision 0071).
		"oath_pct": int(TacticalBattle.trait_info("oath_of_moment").get("pct", 0)),
		"librarian_aura": String(_aura("librarian").get("name", "")),
		"librarian_aura_ward": int(_aura("librarian").get("ward", 0)),
		"librarian_aura_reach": int(_aura("librarian").get("reach", 0)),
		# Miracle dice (decision 0072).
		"miracle_units": _and_list(_units_with_trait("miracle_dice")),
		"miracle_fallen": "a Miracle die" if int(TacticalBattle.trait_info("miracle_dice").get("per_fallen", 0)) == 1 else "%d Miracle dice" % int(TacticalBattle.trait_info("miracle_dice").get("per_fallen", 0)),
		"miracle_keep": int(TacticalBattle.trait_info("miracle_dice").get("keep", 0)),
		# Cover and ground worth holding (the battlefield rebuild), from data/tactics.json.
		"flamers": _and_list(_units_with_trait("ignores_cover")),
		"cover_pct": int(TacticalBattle.cfg().get("rules", {}).get("cover_pct", 0)),
		"tall": _tall_words(),
		"hold_pct": int(TacticalBattle.cfg().get("rules", {}).get("hold_pct", 0)),
		"objectives_field": _count_word(int(TacticalBattle.cfg().get("objectives", {}).get("field", 0))),
		"objectives_lair": _count_word(int(TacticalBattle.cfg().get("objectives", {}).get("lair", 0))),
		"objectives_siege": _count_word(int(TacticalBattle.cfg().get("objectives", {}).get("siege", 0))),
	})


## "A wreck or a ruin": the obstacles too tall to see past ("tall" in data/tactics.json).
static func _tall_words() -> String:
	var names := {"wreck": "a wreck", "ruin": "a ruin", "wall": "a wall", "rubble": "rubble", "crater": "a crater", "bones": "a heap of bones"}
	var words: Array = TacticalBattle.cfg().get("tall", []).map(func(k): return String(names.get(k, k)))
	var s := _or_list(words)
	return s.substr(0, 1).to_upper() + s.substr(1)


static func _count_word(n: int) -> String:
	return ["none", "one", "two", "three"][n] if n >= 0 and n <= 3 else str(n)


## The shortest ("short") or longest ("heavy") reach any weapon has in data/tactics.json.
static func _reach_of(which: String) -> int:
	var all: Array = TacticalBattle.cfg().get("ranges", {}).values().filter(func(v): return typeof(v) in [TYPE_INT, TYPE_FLOAT])
	if all.is_empty():
		return int(TacticalBattle.cfg().get("rules", {}).get("range_full", 5))
	return int(all.min()) if which == "short" else int(all.max())


## Names of the faction troops that have a battlefield trait, in the data's order.
static func _aura(class_id: String) -> Dictionary:
	return TacticalBattle.cfg().get("auras", {}).get(class_id, {})


static func _units_with_trait(trait_id: String) -> Array:
	var out: Array = []
	for uid in GameData.units:
		if String(GameData.units[uid].get("faction", "")) != "neutral" and TacticalBattle.unit_traits(String(uid)).has(trait_id):
			out.append(String(GameData.units[uid]["name"]))
	return out


## "Seraphim, Dominions and Gretchin".
static func _and_list(words: Array) -> String:
	if words.size() < 2:
		return "".join(words)
	return ", ".join(words.slice(0, words.size() - 1)) + " and " + String(words.back())


## "75, 100, 125 or 150".
static func _or_list(values: Array) -> String:
	var words: Array = values.map(func(v): return str(v))
	if words.size() < 2:
		return "".join(words)
	return ", ".join(words.slice(0, words.size() - 1)) + " or " + String(words.back())


# --- Helpers -------------------------------------------------------------------------------

## A line in the voice of the setting (decision 0053), quoted, in italics.
func _voice(parent: Control, line: String) -> void:
	if line != "":
		parent.add_child(_para("“%s”" % line, Flavour.COLOUR, true))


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
