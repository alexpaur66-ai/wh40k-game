class_name Spellbook
extends PanelContainer
## A hero's spellbook (decision 0032, Saša's ask): every power and ability the hero can ever
## have, divided into sub-classes like the schools of a Heroes spellbook. The first tab is
## the hero's discipline, its powers on four pages by level; then one tab per family of the
## class's skills, each skill with its four ranks; then the titles its skill pairs earn, and
## for a Chaos hero the gifts of the Dark Gods. What the hero has not learned yet is greyed
## out, with what would bring it. Opened from the hero screen, the map (B) and the
## battlefield (B); it only shows, it changes nothing, except that a Librarian or Sorcerer
## who may still pick a psychic school (decision 0057) finds the choice on its tab.

signal closed

const PAGE := Vector2(520, 560)
const INK := UIKit.PARCHMENT_INK
const FADED := Color(0.42, 0.36, 0.3)
const KINDS := {"blast": "Strike", "buff": "Blessing", "curse": "Curse", "heal": "Healing", "march": "March", "teleport": "Teleport",
	"prepare": "Preparation", "bless": "Blessing", "scry": "Scrying"}
## The colour of a power's or relic's flavour line.
const FLAVOUR := Color("#6a5236")


## What kind of power it is, in a word. One that works the ground (decision 0082) is
## named by what it does there, not by its effect's type.
static func kind_name(p: Dictionary) -> String:
	var fx: Dictionary = p["effect"]
	if fx.has("gate"):
		return "Teleport"
	if String((fx.get("ground", {}) as Dictionary).get("kind", "")) == "smoke":
		return "Smoke"
	if String((fx.get("ground", {}) as Dictionary).get("kind", "")) == "dark":
		return "Darkness"
	return String(KINDS.get(String(fx["type"]), "Power"))


## Where a power works: "in battle", "on the map", or both.
static func where_words(power_id: String) -> String:
	var use := String(GameData.powers[power_id].get("use", "battle"))
	return {"map": "on the map", "both": "in battle and on the map"}.get(use, "in battle")

var hero: Dictionary
## Set before setup: the hero may pick its school now (the school tab then offers it).
var school_open := false
## True when the book was closed to pick the school (the opener then shows the choice).
var wants_school := false
var _tabs: TabStrip
var _left: VBoxContainer
var _right: VBoxContainer
var _builders: Array = []   # one Callable per tab, filling the two pages


func setup(h: Dictionary) -> void:
	hero = h
	theme = UIKit.theme()
	UIKit.dress_window(self, "Spellbook of %s" % String(hero["name"]))
	var v := UIKit.vbox(10)
	add_child(v)
	_tabs = TabStrip.new()
	_tabs.add_theme_constant_override("separation", 6)
	_tabs.alignment = BoxContainer.ALIGNMENT_CENTER
	v.add_child(_tabs)
	_add_tabs()
	# The open book: two parchment pages either side of the spine.
	var book := UIKit.hbox(0)
	book.alignment = BoxContainer.ALIGNMENT_CENTER
	v.add_child(book)
	_left = _page(book)
	var spine := ColorRect.new()
	spine.color = Color(0.16, 0.1, 0.05)
	spine.custom_minimum_size = Vector2(10, 0)
	book.add_child(spine)
	_right = _page(book)
	var foot := UIKit.hbox(10)
	var note := UIKit.label(_points_line(), 15, UIKit.DIM)
	note.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	note.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	foot.add_child(note)
	foot.add_child(UIKit.icon_button("Close  [Esc]", "close", func(): closed.emit()))
	v.add_child(foot)
	_tabs.picked.connect(_show_tab)
	_tabs.select(0)


func _input(event: InputEvent) -> void:
	if not is_visible_in_tree():
		return
	if event is InputEventKey and event.pressed and not event.echo:
		if event.keycode in [KEY_ESCAPE, KEY_B]:
			closed.emit()
		# The screen under the book takes no keys meanwhile; the codex, the sound and the
		# settings keys (F1, M, F10, F11) work here as on every other screen.
		if not event.keycode in [KEY_F1, KEY_M, KEY_F10, KEY_F11]:
			get_viewport().set_input_as_handled()


## The sub-classes of this hero, one tab each.
func _add_tabs() -> void:
	var disc := Powers.discipline(hero)
	if not disc.is_empty():
		_tabs.add_tab(String(disc["name"]), String(disc["text"]), Art.icon("power"))
		_builders.append(_fill_powers.bind(Powers.discipline_id(hero)))
	if Powers.takes_school(hero):
		var sid := Powers.school_of(hero)
		if sid != "":
			var school: Dictionary = GameData.disciplines[sid]
			_tabs.add_tab(String(school["name"]), String(school["text"]), UIKit.badge("school", sid, 28))
			_builders.append(_fill_powers.bind(sid))
		else:
			_tabs.add_tab("Psychic schools", "The five schools of the warp: one is taken, for good, at the first Great Shrine.")
			_builders.append(_fill_schools)
	var families: Array = []
	for sid in _class_skills():
		var fam := String(GameData.skills[sid]["family"])
		if not families.has(fam):
			families.append(fam)
	for fam in families:
		_tabs.add_tab(fam, "Skills of the %s family." % fam)
		_builders.append(_fill_family.bind(fam))
	var faction := _faction()
	if not GameData.titles.get(faction, []).is_empty() and not _class_skills().is_empty():
		_tabs.add_tab("Titles", "Titles earned by two skills together.")
		_builders.append(_fill_titles)
	if bool(GameData.hero_classes[hero["class_id"]].get("chaos_boons", false)):
		_tabs.add_tab("Gifts", "Gifts of the Dark Gods, granted at random as the hero rises.")
		_builders.append(_fill_gifts)
	if _builders.is_empty():
		_tabs.add_tab("The beast")
		_builders.append(_fill_spawn)


func _show_tab(i: int) -> void:
	UIKit.clear(_left)
	UIKit.clear(_right)
	if i >= 0 and i < _builders.size():
		(_builders[i] as Callable).call()


# --- The discipline ------------------------------------------------------------------

## One discipline's powers (the hero's own, or its psychic school's): levels 1 and 2 on
## the left page, 3 and 4 on the right.
func _fill_powers(disc_id: String) -> void:
	var disc: Dictionary = GameData.disciplines[disc_id]
	_page_title(_left, String(disc["name"]))
	_text(_left, String(disc["text"]), true)
	if disc.get("school", false):
		_text(_left, "A psychic school, taken for good. Its powers come by the rank of %s and are paid from the hero's %s." % [
			GameData.skills[disc["skill"]]["name"], Powers.points_name(hero)], true)
	var by_level := {}
	for id in Powers.discipline_powers(hero):
		if String(GameData.powers[id]["discipline"]) != disc_id:
			continue
		var lv := int(GameData.powers[id]["level"])
		if not by_level.has(lv):
			by_level[lv] = []
		by_level[lv].append(id)
	for lv in [1, 2, 3, 4]:
		var page := _left if lv <= 2 else _right
		page.add_child(_level_head(lv))
		var ids: Array = by_level.get(lv, [])
		if ids.is_empty():
			_text(page, "No powers of this level.", true)
		for id in ids:
			page.add_child(_power_entry(id))


## The five psychic schools before one is taken: each with its sign, words and powers;
## the choice itself when the hero may take one now.
func _fill_schools() -> void:
	_page_title(_left, "Psychic schools")
	var hall: String = GameData.building_name("power_hall_2", _faction())
	if school_open:
		_text(_left, "%s has studied at the %s and may now take one of the five schools of the warp, for good." % [hero["name"], hall], false)
		var b := UIKit.button("Choose a school", func():
			wants_school = true
			closed.emit())
		UIKit.make_primary(b)
		b.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
		_left.add_child(b)
	else:
		_text(_left, "The first time %s studies at a %s, one of the five schools of the warp is taken, for good. Its powers then come like the hero's own." % [hero["name"], hall], false)
	var ids := Powers.school_ids()
	for i in ids.size():
		var sid := String(ids[i])
		var page := _left if i < 2 else _right
		var school: Dictionary = GameData.disciplines[sid]
		var row := UIKit.hbox(10)
		var icon := UIKit.badge("school", sid, 52)
		if icon != null:
			row.add_child(UIKit.picture(icon, Vector2(52, 52)))
		var mid := UIKit.vbox(0)
		mid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(mid)
		var name := UIKit.label(String(school["name"]), 17, INK)
		name.add_theme_font_override("font", UIKit.caps_font(0))
		mid.add_child(name)
		_text(mid, String(school["text"]), false)
		var names: Array = []
		for id in GameData.powers:
			if String(GameData.powers[id]["discipline"]) == sid:
				names.append(String(GameData.powers[id]["name"]))
		_text(mid, ", ".join(names) + ".", true)
		page.add_child(row)


func _level_head(lv: int) -> Control:
	var disc := Powers.discipline(hero)
	var open := lv <= Powers.max_level(hero)
	var skill: Dictionary = GameData.skills[disc["skill"]]
	var cost := int(GameData.power_rules["costs"][lv - 1])
	var text := "Level %s  ·  %d %s" % [["I", "II", "III", "IV"][lv - 1], cost, Powers.points_name(hero)]
	var h := UIKit.vbox(0)
	h.add_child(UIKit.spacer(4))
	var l := UIKit.label(text, 17, INK if open else FADED)
	l.add_theme_font_override("font", UIKit.caps_font(1))
	h.add_child(l)
	if not open:
		var need := UIKit.label("Opens with %s at %s." % [skill["name"], GameData.skill_ranks[lv - 1]], 14, FADED)
		h.add_child(need)
	return h


func _power_entry(id: String) -> Control:
	var p: Dictionary = GameData.powers[id]
	var known := Powers.knows(hero, id) and int(p["level"]) <= Powers.max_level(hero)
	var row := UIKit.hbox(10)
	row.add_child(UIKit.power_tile(id, 44, known))
	var mid := UIKit.vbox(0)
	mid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(mid)
	var kind := kind_name(p)
	var where := where_words(id)
	var name := UIKit.label("%s  ·  %s %s" % [p["name"], kind, where], 16, INK if known else FADED)
	name.add_theme_font_override("font", UIKit.caps_font(0))
	mid.add_child(name)
	if p.has("subfaction"):
		var sub := GameData.subfaction(_faction(), String(p["subfaction"]))
		mid.add_child(UIKit.label("Only for the %s" % String(sub.get("name", p["subfaction"])), 13, Color("#7a4a1a") if known else FADED))
	_text(mid, String(p["text"]), not known)
	_flavour(mid, String(p.get("flavour", "")), not known)
	if not known:
		var why := why_unknown(hero, id)
		if why != "":
			var w := UIKit.label(why, 14, Color("#8a3a1a"))
			w.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			w.custom_minimum_size = Vector2(PAGE.x - 130, 0)
			mid.add_child(w)
	if not known:
		row.modulate = Color(1, 1, 1, 0.8)
	return row


## Why the hero does not have a power of its discipline yet ("" if it does).
static func why_unknown(h: Dictionary, id: String) -> String:
	var p: Dictionary = GameData.powers[id]
	var disc := Powers.discipline(h)
	if disc.is_empty() or (Powers.knows(h, id) and int(p["level"]) <= Powers.max_level(h)):
		return ""
	var level := int(p["level"])
	var skill: Dictionary = GameData.skills[disc["skill"]]
	var needs: Array = []
	if level > Powers.max_level(h):
		needs.append("%s at %s" % [skill["name"], GameData.skill_ranks[level - 1]])
	if not p.has("subfaction") and level > int(h.get("studied", 0)) and not Powers.knows(h, id):
		var faction: String = GameData.hero_classes[h["class_id"]].get("faction", "")
		needs.append("a visit to your %s" % GameData.building_name("power_hall_1" if level <= 2 else "power_hall_2", faction))
	return "Needs " + " and ".join(needs) + "." if not needs.is_empty() else ""


# --- Skills -------------------------------------------------------------------------------

## Every skill this hero could hold (decision 0034): its class's favoured skills (its own
## six and its faction's special), then the shared skills a level-up offers now and then,
## then anything else it has learned. Empty for a class that learns nothing.
func _class_skills() -> Array:
	var cid := String(hero["class_id"])
	var out: Array = GameData.favoured_skills(cid) + GameData.other_skills(cid)
	if out.is_empty():
		return out
	for sid in hero.get("skills", {}):
		if GameData.skills.has(sid) and not out.has(sid):
			out.append(sid)
	return out


func _favoured(sid: String) -> bool:
	return GameData.favoured_skills(String(hero["class_id"])).has(sid)


## The skills of one family: the first on the left page, the rest on the right (or all on
## the left when there is one, with how skills grow on the right).
func _fill_family(fam: String) -> void:
	var ids := _class_skills().filter(func(sid): return String(GameData.skills[sid]["family"]) == fam)
	_page_title(_left, fam)
	if ids.size() == 1:
		_left.add_child(_skill_entry(ids[0]))
		_page_title(_right, "How skills grow")
		_text(_right, "At every level-up the hero is offered skills to learn or raise. Each skill has four ranks: %s. A rank adds to what the ranks before it gave." % ", ".join(GameData.skill_ranks), false)
		var disc := Powers.discipline(hero)
		if not disc.is_empty() and disc["skill"] == ids[0]:
			_text(_right, "%s also opens the levels of %s: level I powers need no rank, Advanced opens level II, Expert level III and Master level IV, and every rank holds more %s." % [GameData.skills[ids[0]]["name"], disc["name"], Powers.points_name(hero)], false)
		_text(_right, "Two skills raised together earn a title: see the Titles tab.", false)
		return
	# The first half on the left page under the family's name, the rest on the right.
	var split := maxi(1, ids.size() / 2)
	for i in ids.size():
		(_left if i < split else _right).add_child(_skill_entry(ids[i]))


func _skill_entry(sid: String) -> Control:
	var sk: Dictionary = GameData.skills[sid]
	var rank := int(hero["skills"].get(sid, 0))
	var v := UIKit.vbox(2)
	# The skill's badge (decision 0028) beside its name and words, grey while not learned.
	var top := UIKit.hbox(10)
	v.add_child(top)
	var tile := UIKit.skill_tile(sid, rank, 52.0)
	tile.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	if rank == 0:
		tile.modulate = Color(0.55, 0.52, 0.5)
	top.add_child(tile)
	var words := UIKit.vbox(1)
	words.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(words)
	var head := UIKit.label("%s   %s" % [sk["name"], "●".repeat(rank) + "○".repeat(4 - rank)], 18, INK if rank > 0 else FADED)
	head.add_theme_font_override("font", UIKit.caps_font(0))
	words.add_child(head)
	var t := UIKit.label(String(sk["text"]), 15, FADED if rank == 0 else INK.lightened(0.15))
	t.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	t.custom_minimum_size = Vector2(PAGE.x - 200, 0)
	words.add_child(t)
	var own_faction := String(sk.get("faction", ""))
	if own_faction != "":
		words.add_child(UIKit.label("A skill of the %s alone" % GameData.factions[own_faction]["name"], 13, Color("#7a4a1a") if rank > 0 else FADED))
	if rank == 0:
		var why := "Not learned yet: a level-up may offer it." if _favoured(sid) else \
			"Not learned yet: outside the %s's own skills, a level-up offers it now and then." % GameData.hero_classes[hero["class_id"]]["name"]
		var n := UIKit.label(why, 14, Color("#8a3a1a"))
		n.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		n.custom_minimum_size = Vector2(PAGE.x - 200, 0)
		words.add_child(n)
	for r in range(1, 5):
		var have := rank >= r
		var line := UIKit.hbox(8)
		var badge := UIKit.label(String(GameData.skill_ranks[r - 1]), 14, INK if have else FADED)
		badge.add_theme_font_override("font", UIKit.caps_font(1))
		badge.custom_minimum_size = Vector2(92, 0)
		badge.vertical_alignment = VERTICAL_ALIGNMENT_TOP
		badge.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
		line.add_child(badge)
		var fx := UIKit.label(effects_line(sk["effects"], r), 14, INK if have else FADED)
		fx.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		fx.custom_minimum_size = Vector2(PAGE.x - 175, 0)
		line.add_child(fx)
		v.add_child(line)
	v.add_child(UIKit.spacer(8))
	return v


## What a skill gives in all at rank `r`, in words ("+2 attack of every stack, +2 defence
## of every stack").
static func effects_line(effects: Dictionary, r: int) -> String:
	var parts: Array = []
	for key in effects:
		var vals: Array = effects[key]
		parts.append(effect_words(String(key), int(vals[clampi(r, 1, vals.size()) - 1])))
	return ", ".join(parts) if not parts.is_empty() else "No bonus of its own"


## One effect in words: "+2 attack of every stack", "+10% damage of every stack".
static func effect_words(key: String, n: int) -> String:
	var what := String(HeroStats.EFFECT_KEYS.get(key, key.replace("_", " ")))
	if what.begins_with("% "):
		return "%+d%% %s" % [n, what.substr(2)]
	return "%+d %s" % [n, what]


# --- Titles and gifts ------------------------------------------------------------------------

func _fill_titles() -> void:
	var faction := _faction()
	var now := HeroStats.title(hero)
	_page_title(_left, "Titles")
	_text(_left, "Two skills raised together earn a title and its bonus. A hero holds one title: if several fit, the one with the higher ranks.", false)
	var sd := GameData.subfaction(faction, String(hero.get("subfaction", "")))
	if not sd.is_empty():
		_page_title(_left, "Colours: %s" % sd["name"])
		_text(_left, "%s. %s" % [sd["bonus"], sd["text"]], false)
	var list: Array = GameData.titles.get(faction, [])
	for i in list.size():
		var t: Dictionary = list[i]
		var page := _left if i < 2 else _right
		page.add_child(_title_entry(t, String(now.get("id", "")) == String(t["id"])))


func _title_entry(t: Dictionary, held: bool) -> Control:
	var v := UIKit.vbox(1)
	var need := int(t.get("min_rank", GameData.title_min_rank))
	var a := String(GameData.skills[t["skills"][0]]["name"])
	var b := String(GameData.skills[t["skills"][1]]["name"])
	var head := UIKit.label(String(t["name"]) + ("   (held)" if held else ""), 17, INK if held else FADED)
	head.add_theme_font_override("font", UIKit.caps_font(0))
	v.add_child(head)
	_text(v, "%s and %s at %s or better. %s." % [a, b, GameData.skill_ranks[need - 1], t["bonus"]], not held)
	if not held:
		var ra := int(hero["skills"].get(t["skills"][0], 0))
		var rb := int(hero["skills"].get(t["skills"][1], 0))
		if ra >= need and rb >= need:
			v.add_child(UIKit.label("Earned, but another title with higher ranks is held.", 14, Color("#8a3a1a")))
		else:
			v.add_child(UIKit.label("Now: %s %s, %s %s." % [a, _rank_word(ra), b, _rank_word(rb)], 14, Color("#8a3a1a")))
	v.add_child(UIKit.spacer(6))
	return v


func _rank_word(r: int) -> String:
	return "not learned" if r <= 0 else String(GameData.skill_ranks[r - 1])


func _fill_gifts() -> void:
	var boons: Dictionary = GameData.chaos_boons.get("boons", {})
	var have := {}
	for b in hero.get("boons", []):
		have[b] = int(have.get(b, 0)) + 1
	_page_title(_left, "Gifts of the Dark Gods")
	_text(_left, "At every level-up the Dark Gods grant one gift at random, and gifts add up. At each level-up there is also a %d%% chance that they twist the hero into a Chaos Spawn instead." % int(GameData.chaos_boons.get("spawn_chance_pct", 0)), false)
	var ids := boons.keys()
	for i in ids.size():
		var page := _left if i < ids.size() / 2 - 1 else _right
		var bd: Dictionary = boons[ids[i]]
		var n := int(have.get(ids[i], 0))
		var line := UIKit.hbox(10)
		var tile := UIKit.boon_tile(String(ids[i]), 40.0)
		tile.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
		if n == 0:
			tile.modulate = Color(0.55, 0.52, 0.5)
		line.add_child(tile)
		var row := UIKit.vbox(0)
		row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		line.add_child(row)
		var head := UIKit.label(String(bd["name"]) + (" ×%d" % n if n > 1 else ""), 16, INK if n > 0 else FADED)
		head.add_theme_font_override("font", UIKit.caps_font(0))
		row.add_child(head)
		var words: Array = []
		for k in bd.get("effects", {}):
			words.append(effect_words(String(k), int(bd["effects"][k])))
		var t := UIKit.label(String(bd.get("text", ", ".join(words))), 15, FADED if n == 0 else INK.lightened(0.15))
		t.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		t.custom_minimum_size = Vector2(PAGE.x - 180, 0)
		row.add_child(t)
		page.add_child(line)


func _fill_spawn() -> void:
	_page_title(_left, "The beast")
	_text(_left, "A mindless Chaos Spawn. It grows stronger but learns no skills, casts no powers and wears no wargear.", false)


# --- The book ----------------------------------------------------------------------------------

func _page(parent: Control) -> VBoxContainer:
	var sheet := UIKit.parchment()
	sheet.add_theme_stylebox_override("panel", UIKit.piece("parchment", Color.WHITE, [30, 28, 30, 28]))
	sheet.custom_minimum_size = PAGE
	parent.add_child(sheet)
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.custom_minimum_size = PAGE - Vector2(60, 56)
	sheet.add_child(scroll)
	var v := UIKit.vbox(6)
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(v)
	return v


func _page_title(page: Control, text: String) -> void:
	var l := UIKit.label(text, 22, INK)
	l.add_theme_font_override("font", UIKit.display_spaced(1))
	page.add_child(l)


func _text(parent: Control, text: String, faded: bool) -> void:
	var l := UIKit.label(text, 15, FADED if faded else INK.lightened(0.15))
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.custom_minimum_size = Vector2(PAGE.x - 130, 0)
	parent.add_child(l)


## The power's or relic's line in the voice of the setting, in italics under its text.
func _flavour(parent: Control, text: String, faded: bool) -> void:
	if text == "":
		return
	var r := UIKit.rich("[i]%s[/i]" % text)
	r.add_theme_color_override("default_color", FADED if faded else FLAVOUR)
	r.custom_minimum_size = Vector2(PAGE.x - 130, 0)
	parent.add_child(r)


func _faction() -> String:
	return String(GameData.hero_classes[hero["class_id"]].get("faction", ""))


func _points_line() -> String:
	var disc := Powers.discipline(hero)
	if disc.is_empty():
		return "Level %d %s." % [int(hero["level"]), GameData.hero_classes[hero["class_id"]]["name"]]
	return "Level %d %s  ·  %s %d of %d, +%d each morning in the field, all of it in your own stronghold." % [int(hero["level"]),
		GameData.hero_classes[hero["class_id"]]["name"], Powers.points_name(hero), Powers.points(hero), Powers.max_points(hero), Powers.daily_regen(hero)]
