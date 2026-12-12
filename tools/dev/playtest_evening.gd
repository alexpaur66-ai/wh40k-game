extends "res://tools/dev/playtest_pairs.gd"
## The evening build of 12 December played like a person (overnight thread 5): PRs 51, 56,
## 64, 66 and 67 together for the first time. A still at every step; "PT FIND" marks what
## looks wrong to the tool, and every still is looked at by the play-tester afterwards.
## Parts (only=...):
##   maps      a few days on each skirmish map, played by hand: the stronghold (build, recruit,
##             troops to the hero), the hero marching to the nearest place, mine or lair and
##             taking it, battles on the battlefield or quick, the computer's turns between
##   campaign  chapter one from its first card, a few days in it; then chapter three's
##             ready-made heroes and their spellbooks
##   powers    each casting class with every power learned: the spellbook, its map powers
##             cast from the hero panel, and every battle power cast by hand on the battlefield
##             (menu, aim, cast, after), then a quick battle with powers
##   fall      a neutral stronghold taken in a siege (its banners fall), the person's own
##             stronghold taken by the computer, and the won war's triumph
##   feedback  F8 on the map, in the stronghold, on the battlefield and over the spellbook;
##             what each note holds; Send feedback on the title
##   toasts    the short notes ("Quick saved", "Cannot save now", "Feedback kept") over the
##             map, the stronghold, a window and the battlefield
##   XDG_DATA_HOME=/tmp/pt_ev xvfb-run -a -s "-screen 0 1920x1080x24" godot --path . --rendering-driver opengl3 \
##     --resolution 1600x900 --position 0,0 -s res://tools/dev/playtest_evening.gd -- out=/tmp/pte only=maps
## Other switches: maps=ash_crossing,four_spires  days=4  classes=hospitaller,warboss  own_only=1 (fall)

var san: Object = null
var _cast_log: Array = []


func run() -> void:
	await wait(2.5)
	san = load("res://tests/sanity.gd").new()
	for part in ["maps", "campaign", "powers", "fall", "feedback", "toasts"]:
		if want(part):
			note("=== " + part)
			await call("_" + part)
			await _to_title()
	if san != null and int(san.get("count")) > 0:
		find("sanity: %d faults" % int(san.get("count")))
		san.call("report")
	for line in _cast_log:
		note("cast " + line)


func _sane(after: String) -> void:
	if san != null and main.gs != null:
		var before := int(san.get("count"))
		san.call("check", main.gs, after)
		if int(san.get("count")) > before:
			find("sanity fault after %s: %s" % [after, san.get("fails").keys()])


func _days() -> int:
	return int(args.get("days", "5"))


# --- A few days on each skirmish map ----------------------------------------------

func _maps() -> void:
	var setups := {
		"ember_reach": [{"name": "Red", "faction": "Adepta", "who": "Human"}, {"faction": "Orks", "who": "Computer: Normal"}],
		"ash_crossing": [{"name": "Red", "faction": "Orks", "who": "Human"}, {"faction": "Chaos", "who": "Computer: Hard"}],
		"sundered_bastions": [{"name": "Red", "faction": "Space", "who": "Human"}, {"faction": "Adepta", "who": "Computer: Normal"}],
		"four_spires": [{"name": "Red", "faction": "Chaos", "who": "Human", "team": "Team 1"}, {"name": "Blue", "faction": "Adepta", "who": "Human", "team": "Team 1"},
			{"faction": "Orks", "who": "Computer: Normal", "team": "Team 2"}, {"faction": "Space", "who": "Computer: Normal", "team": "Team 2"}],
	}
	var which: Array = String(args.get("maps", "ember_reach,ash_crossing,sundered_bastions,four_spires")).split(",")
	for m in which:
		note("--- map " + m)
		await _start({"map": m, "seats": setups[m]})
		await shot(m + "_first", "%s: the first turn" % m)
		var played := 0
		var guard := 0
		while played < _days() * _people() and guard < 40:
			guard += 1
			if main.gs == null or main.gs.is_game_over():
				break
			await _person_turn(m, played)
			played += 1
			await _sane("%s turn %d" % [m, played])
			await _next_person_turn(180.0)
			await _sane("%s computer turns after %d" % [m, played])
		var g := gs()
		if g != null:
			note("%s after %d turns: day %d, towns %s, heroes %s" % [m, played, int(g.data["day"]), g.data["towns"].map(func(t): return int(t["owner"])),
				g.data["heroes"].filter(func(h): return h["alive"]).map(func(h): return "%s L%d p%d army %d" % [h["name"], h["level"], h["owner"], h["army"].size()])])
			await shot(m + "_last", "%s after %d of a person's turns" % [m, played])
		await _to_title()


func _people() -> int:
	if main.gs == null:
		return 1
	var n := 0
	for i in main.gs.data["players"].size():
		if not AIPlayer.is_ai(main.gs, i) and main.gs.data["players"][i].get("alive", true):
			n += 1
	return maxi(1, n)


## One person's turn, as a person plays it: the stronghold first, then each hero.
func _person_turn(tag: String, n: int) -> void:
	var g := gs()
	var pi := g.current_index()
	var who := String(g.current_player()["name"])
	await dismiss(["Got it", "Continue"], 3)
	await shot("%s_t%02d_%s_start" % [tag, n, who], "%s, day %d: the turn begins" % [who, int(g.data["day"])])
	if not g.towns_of(pi).is_empty():
		await _stronghold(tag, n)
	for h in g.heroes_of(pi).duplicate():
		if main.gs != g or g.is_game_over():
			return
		if h["alive"] and int(h["move_left"]) > 0:
			await _march(h, tag, n)
	await shot("%s_t%02d_%s_end" % [tag, n, who], "%s, day %d: before ending the turn" % [who, int(g.data["day"])])


## The stronghold: build what is first on the list, recruit everything, give the troops to
## a hero standing there. Every few days a still of each window.
func _stronghold(tag: String, n: int) -> void:
	var g := gs()
	await key(KEY_T)
	await wait(2.0)
	await dismiss(["Got it"], 1)
	var tw = main.town_window
	if tw == null:
		find("%s: T did not open the stronghold" % tag)
		return
	if n % 3 == 0:
		await shot("%s_t%02d_town" % [tag, n], "The stronghold")
	await key(KEY_B)
	await wait(0.8)
	var built := ""
	for b in buttons(tw, []):
		var t := String(b.get("text"))
		if not b.disabled and t.begins_with("Build ") and not t.contains("[B]"):
			built = t
			b.pressed.emit()
			break
	await wait(0.6)
	if has_button("Build it"):
		if n % 3 == 0:
			await shot("%s_t%02d_dwelling_choice" % [tag, n], "The dwelling choice")
		press("Build it")
	await wait(0.4)
	if built != "":
		await wait(2.0)
		if n % 2 == 0:
			await shot("%s_t%02d_built" % [tag, n], "Built: " + built)
	note("%s turn %d built: %s" % [tag, n, built])
	await key(KEY_R)
	await wait(0.8)
	var recruited := 0
	for i in 8:
		var b := button("Recruit", tw)
		if b == null or String(b.text) != "Recruit":
			break
		b.pressed.emit()
		recruited += 1
		await wait(0.4)
	if n % 3 == 1:
		await shot("%s_t%02d_recruit" % [tag, n], "Recruit (pressed %d times)" % recruited)
	await key(KEY_ESCAPE)
	await wait(0.5)
	# Troops across to a hero in the stronghold.
	var moved := 0
	for i in 7:
		var across: BaseButton = null
		for b in buttons(tw, []):
			if String(b.get("text")).ends_with(">>") and not b.disabled:
				across = b
				break
		if across == null:
			break
		across.pressed.emit()
		moved += 1
		await wait(0.3)
	if moved > 0:
		await shot("%s_t%02d_troops_across" % [tag, n], "Troops given to the hero (%d)" % moved)
	await key(KEY_ESCAPE)
	await wait(1.0)
	if main.town_window != null:
		find("%s: Escape left the stronghold open" % tag)
		main._close_town()
		await wait(0.4)


## Kinds a hero marches to by itself, with what it takes there.
const GOALS := ["school", "blessing", "camp", "trade", "watchtower", "font", "mine", "site", "cache", "relic", "artifact", "shrine", "lair", "dwelling"]


## Marches `h` towards the nearest place worth a visit, with two clicks as a person does,
## and answers whatever the place or a battle asks.
func _march(h: Dictionary, tag: String, n: int) -> void:
	var g := gs()
	main._select_hero(h["id"], true)
	await wait(0.6)
	var pi := int(h["owner"])
	var goal := {}
	var best := 1 << 30
	for o in g.data["objects"]:
		var def := GameData.object_def(o["type"])
		var kind := String(def.get("kind", ""))
		if not (kind in GOALS):
			continue
		if o.get("cleared", false) and not GameState.is_guarded(o) and kind in ["cache", "artifact", "relic", "lair"]:
			continue
		if int(o.get("owner", -1)) >= 0 and g.allied(int(o["owner"]), pi):
			continue
		if o.get("visited", []).has(pi) or o.get("visited", []).has(h["id"]) or h.get("visited", []).has(o["id"]):
			continue
		if GameState.is_guarded(o):
			var th: Dictionary = g.threat_at(h, o["pos"])
			if th.is_empty() or String(th.get("word", "")) in ["Deadly", "Risky"]:
				continue
		var p: Vector2i = o["pos"]
		var d := g.find_path(h, p)
		if d.is_empty():
			continue
		var cost := int(d["path"].size())
		if cost < best:
			best = cost
			goal = o
	if goal.is_empty():
		note("%s: %s has nowhere to go" % [tag, h["name"]])
		return
	var gp: Vector2i = goal["pos"]
	main._on_hex_hovered(gp)
	note("%s turn %d: %s marches to %s at %s (%d steps): %s" % [tag, n, h["name"], goal["type"], gp, best, main.hover_label.get_parsed_text().replace("\n", " ").left(200)])
	await click_cell(gp, true)
	await wait(0.4)
	if n % 2 == 0:
		await shot("%s_t%02d_path_%s" % [tag, n, goal["type"]], "The road to %s" % goal["type"])
	await click_cell(gp, false)
	await _answer(tag, n, String(goal["type"]))


## Answers what comes up after a march: a place's choice, a battle question, the battle
## itself, messages, a level-up. Takes stills of the first of each kind.
func _answer(tag: String, n: int, what: String) -> void:
	var t0 := Time.get_ticks_msec()
	var seen := {}
	while Time.get_ticks_msec() - t0 < 150000:
		await wait(0.4)
		if main.gs == null:
			return
		var sc := _field()
		if sc != null:
			await _fight_on_field(sc, tag, n)
			continue
		if has_button("Attack!"):
			await shot("%s_t%02d_battle_question" % [tag, n], "Attack? (%s)" % what)
			note("%s battle question: %s" % [tag, " | ".join(texts(main.overlay)).left(400)])
			# Every other battle on the battlefield, the rest quick.
			if n % 2 == 0:
				press("Attack!")
			else:
				press("Quick battle")
			await wait(1.0)
			continue
		if has_button("Continue  [Space]") or has_button("Continue"):
			var k := "msg"
			if not seen.has(k) or n % 3 == 0:
				seen[k] = true
				await shot("%s_t%02d_message" % [tag, n], "What %s says" % what)
				note("%s message: %s" % [tag, " | ".join(texts(main.overlay)).left(300)])
			press("Continue  [Space]", null, true) or press("Continue", null, true)
			continue
		if shows("has reached level"):
			await wait(1.5)
			await shot("%s_t%02d_levelup" % [tag, n], "A level gained")
			note("%s level-up: %s" % [tag, " | ".join(texts(main.overlay)).left(300)])
			var all := buttons(main.overlay, []).filter(func(b): return not b.disabled and b.is_visible_in_tree() and String(b.get("text")) != "No more hints" and String(b.get("text")) != "Got it")
			if not all.is_empty():
				all[0].pressed.emit()
			await wait(1.2)
			continue
		var choice := _place_choice()
		if choice != null:
			await shot("%s_t%02d_place_choice" % [tag, n], "The place's choice (%s)" % what)
			note("%s place choice: %s -> %s" % [tag, button_texts(), choice.text])
			choice.pressed.emit()
			continue
		if press("Take it", null, true) or press("OK", null, true) or press("Got it", null, true) or press("Leave", null, true):
			continue
		if not main.busy and main.modal_count == 0:
			return
	find("%s turn %d: stuck after marching to %s (%s)" % [tag, n, what, button_texts()])


func _place_choice() -> BaseButton:
	for b in buttons(main.overlay, []):
		var t := String(b.get("text"))
		if b.disabled or t == "":
			continue
		if t.begins_with("Learn") or t.begins_with("Take") or t.begins_with("Buy") or t.begins_with("Trade") or t.begins_with("Pray") or t.begins_with("Drink") or t.begins_with("Study") or t.begins_with("Hire") or t.begins_with("Recruit"):
			return b
	return null


## The battlefield: give a few orders by hand, then hand it to the officers.
func _fight_on_field(sc: Node, tag: String, n: int) -> void:
	await wait(3.0)
	await dismiss(["Got it"], 1)
	await shot("%s_t%02d_field" % [tag, n], "The battlefield opens")
	for i in 4:
		if not await until(func(): return sc._awaiting or has_button("Continue  [Space]"), 20.0):
			break
		if has_button("Continue  [Space]"):
			break
		var u: Dictionary = sc.tb.active()
		var target := _nearest_foe(sc, u)
		if not target.is_empty():
			await click_at(_field_point(sc, target["cell"]))
		else:
			await key(KEY_D)
		await wait(1.5)
	await shot("%s_t%02d_field_mid" % [tag, n], "After four orders by hand")
	await key(KEY_A)
	await until(func(): return has_button("Continue  [Space]"), 180.0)
	await wait(1.0)
	await shot("%s_t%02d_field_end" % [tag, n], "The battle's end")
	await key(KEY_SPACE)
	await wait(1.5)
	await shot("%s_t%02d_report" % [tag, n], "The report")


func _field() -> Node:
	for c in main.overlay.get_children():
		if c is TacticalScene:
			return c
	return null


func _field_point(sc: Node, cell: Vector2i) -> Vector2:
	return sc._unit_layer.get_global_transform_with_canvas() * sc._cell_pos(cell)


func _nearest_foe(sc: Node, u: Dictionary) -> Dictionary:
	var side := String(u["side"])
	var foes: Array = sc.tb.sides["defender" if side == "attacker" else "attacker"].filter(func(c): return int(c["total_hp"]) > 0)
	var best := {}
	var bd := 1 << 30
	for f in foes:
		var d := Hex.distance(u["cell"], f["cell"])
		if d < bd:
			bd = d
			best = f
	return best


# --- The campaign: chapter one from its first card ----------------------------------

func _campaign() -> void:
	press("The campaign")
	await wait(1.5)
	await shot("camp_window", "The campaign window")
	note("campaign window: " + ", ".join(button_texts()).left(500))
	press("Begin the campaign")
	await wait(2.0)
	for i in 16:
		if main.gs != null and main.map_view != null and main.modal_count == 0 and not main.busy:
			break
		await shot("camp_card_%02d" % i, "Chapter one, card %d" % i)
		note("card %d: %s" % [i, " | ".join(texts(main.overlay)).left(500)])
		await dismiss(["Continue", "Read on", "Begin", "Begin turn", "Begin the chapter", "OK", "Next", "Got it", "To war"], 1)
		await wait(1.2)
	await _begin()
	var g := gs()
	if g == null:
		find("campaign: no game after the cards")
		return
	await shot("camp_map", "Chapter one: the map")
	note("chapter one: day %d, player %s, heroes %s" % [int(g.data["day"]), g.current_player()["name"], g.heroes_of(g.current_index()).map(func(h): return "%s %s L%d" % [h["name"], h["class_id"], h["level"]])])
	for d in _days():
		if main.gs == null or main.gs.is_game_over():
			break
		await _person_turn("camp", d)
		await _sane("campaign day %d" % d)
		await _next_person_turn(180.0)
		for i in 6:
			if not (has_button("Continue") or has_button("Read on")):
				break
			await shot("camp_news_%d_%d" % [d, i], "News of the day")
			await dismiss(["Continue", "Read on", "OK", "Got it"], 1)
			await wait(1.0)
	await shot("camp_after", "Chapter one after a few days")
	# Chapter three's ready-made heroes and their spellbooks.
	await _to_title()
	press("The campaign")
	await wait(1.5)
	var pick: OptionButton = null
	for b in buttons(null, []):
		if b is OptionButton and b.get_item_count() > 3 and String(b.get_item_text(0)).begins_with("Chapter"):
			pick = b
	if pick == null:
		find("campaign: no chapter picker")
		return
	pick_option(pick, "Chapter Three")
	await wait(0.6)
	await shot("camp3_begin", "Begin at chapter three")
	press("Begin the campaign")
	await wait(2.0)
	for i in 14:
		if main.gs != null and main.map_view != null and main.modal_count == 0 and not main.busy:
			break
		await dismiss(["Continue", "Read on", "Begin", "Begin turn", "Begin the chapter", "OK", "Next", "Got it", "To war"], 1)
		await wait(1.0)
	await _begin()
	g = gs()
	if g == null:
		return
	for h in g.heroes_of(g.current_index()):
		note("chapter three hero: %s %s L%d powers %s" % [h["name"], h["class_id"], h["level"], h.get("powers", [])])
		main._select_hero(h["id"], true)
		await wait(0.6)
		await shot("camp3_panel_%s" % h["class_id"], "Hero panel: " + String(h["name"]))
		await key(KEY_B)
		await wait(1.0)
		await shot("camp3_book_%s" % h["class_id"], "Spellbook: " + String(h["name"]))
		await key(KEY_ESCAPE)
		await wait(0.5)


# --- Every power by hand --------------------------------------------------------

const CLASS_SEAT := {
	"canoness": ["Adepta", "Canoness"], "hospitaller": ["Adepta", "Hospitaller"],
	"captain": ["Space", "Captain"], "librarian": ["Space", "Librarian"],
	"warboss": ["Orks", "Warboss"], "weirdboy": ["Orks", "Weirdboy"],
	"chaos_lord": ["Chaos", "Chaos Lord"], "sorcerer": ["Chaos", "Sorcerer"],
}
const ARMIES := {
	"sororitas": [["battle_sisters", 60], ["seraphim", 20], ["retributors", 14], ["penitent_engine", 3], ["exorcist", 2]],
	"space_marines": [["intercessors", 40], ["assault_intercessors", 25], ["hellblasters", 14], ["terminators", 6], ["dreadnought", 2]],
	"orks": [["boyz", 120], ["nobz", 25], ["burna_boyz", 25], ["meganobz", 8], ["deff_dread", 3]],
	"chaos": [["cultists", 90], ["chaos_marines", 35], ["havocs", 14], ["chosen", 10], ["helbrute", 3]],
}


func _powers() -> void:
	var which: Array = String(args.get("classes", ",".join(CLASS_SEAT.keys()))).split(",")
	for cls in which:
		note("--- class " + cls)
		await _class_powers(cls)
		await _to_title()


func _class_powers(cls: String) -> void:
	var seat: Array = CLASS_SEAT[cls]
	await _start({"map": "ember_reach", "seats": [
		{"name": "Red", "faction": seat[0], "class": seat[1], "who": "Human"},
		{"name": "Blue", "faction": "Orks" if seat[0] != "Orks" else "Chaos", "who": "Human"}]})
	var g := gs()
	var h: Dictionary = g.heroes_of(0)[0]
	if String(h["class_id"]) != cls:
		find("powers: asked for %s, got %s" % [cls, h["class_id"]])
	var born_name := String(h["name"])
	g.grant_xp(h, 60000)
	if String(h["class_id"]) == "chaos_spawn":
		# Each level a Chaos hero may be twisted into a Spawn (chaos_boons.spawn_chance_pct):
		# by design. Made the class again so that its powers can be tried.
		note("powers: %s became a Chaos Spawn on the way to level %d (by design); made a %s again" % [born_name, int(h["level"]), cls])
		h["class_id"] = cls
		h["name"] = born_name
	h["offer"] = []
	h["pending_levels"] = 0   # no 17 skill picks waiting: the skills are set by hand below
	var disc := Powers.discipline(h)
	h["skills"][String(disc["skill"])] = 4
	Powers.learn_all(h)
	var fac := String(GameData.hero_classes[cls]["faction"])
	h["army"] = []
	for s in ARMIES[fac]:
		if GameData.units.has(s[0]):
			h["army"].append({"unit": s[0], "count": s[1]})
	main.refresh_hud()
	await wait(0.6)
	var battle_p: Array = Powers.battle_powers(h)
	var map_p: Array = Powers.map_powers(h)
	note("%s L%d %s: %d powers, battle %s, map %s, pp %d/%d" % [cls, h["level"], disc["name"], h["powers"].size(), battle_p, map_p, Powers.points(h), Powers.max_points(h)])
	await shot("pw_%s_panel" % cls, "%s with every power: the hero panel" % cls)
	# The spellbook, every tab.
	await key(KEY_B)
	await wait(1.2)
	await dismiss(["Got it"], 1)
	await shot("pw_%s_book" % cls, "%s: the spellbook" % cls)
	for b in buttons(null, []):
		var t := String(b.get("text"))
		if b.get_parent() != null and b.get_parent().get_parent() != null and String(b.get_parent().get_class()) == "HBoxContainer" and t in ["Powers", "Skills", "Titles", "Gifts", "Relics", "Map"]:
			b.pressed.emit()
			await wait(0.5)
			await shot("pw_%s_book_%s" % [cls, t.to_snake_case()], "%s: spellbook tab %s" % [cls, t])
	await key(KEY_ESCAPE)
	await wait(0.6)
	# Map powers from the hero panel.
	for pid in map_p:
		h["pp"] = Powers.max_points(h)
		h["move_left"] = int(HeroStats.compute(h)["move"])
		main._select_hero(h["id"], true)
		main.refresh_hud()
		await wait(0.4)
		var name := String(GameData.powers[pid]["name"])
		var b := button("Cast " + name)
		if b == null:
			find("powers: no 'Cast %s' button on the hero panel (%s)" % [name, button_texts().filter(func(t): return t.begins_with("Cast"))])
			continue
		var pos_before: Vector2i = h["pos"]
		var move_before := int(h["move_left"])
		b.pressed.emit()
		await wait(0.5)
		if not main.aiming.is_empty():
			await shot("pw_%s_map_%s_aim" % [cls, pid], "%s: pick a hex" % name)
			var cells: Array = main.map_view.reach.keys()
			cells.sort_custom(func(a, c): return Hex.distance(a, pos_before) > Hex.distance(c, pos_before))
			if not cells.is_empty():
				await click_cell(cells[0], false)
		await wait(1.2)
		await shot("pw_%s_map_%s" % [cls, pid], "%s cast on the map" % name)
		_cast_log.append("%s map %s: %s (pos %s -> %s, move %d -> %d, pp %d)" % [cls, pid, main.hover_label.get_parsed_text().left(120), pos_before, h["pos"], move_before, int(h["move_left"]), int(h.get("pp", -1))])
	# Battle powers by hand, as many battles as it takes.
	var left: Array = battle_p.duplicate()
	for round_i in 4:
		if left.is_empty():
			break
		h = g.heroes_of(0)[0] if not g.heroes_of(0).is_empty() else {}
		if h.is_empty() or not h["alive"]:
			find("powers: %s fell before casting %s" % [cls, left])
			break
		h["army"] = []
		for s in ARMIES[fac]:
			h["army"].append({"unit": s[0], "count": s[1]})
		h["pp"] = Powers.max_points(h)
		var lair := nearest_object(h["pos"], ["lair"], func(o): return not o.get("cleared", false) and not o.get("guards", []).is_empty())
		if lair.is_empty():
			find("powers: no lair left for %s" % cls)
			break
		# Strong guards, so that the battle lasts long enough for every power.
		for gd in lair["guards"]:
			gd["count"] = int(gd["count"]) * 4
		stage_beside(h, lair["pos"])
		main._select_hero(h["id"], true)
		await wait(0.5)
		await click_cell(lair["pos"], false)
		await click_cell(lair["pos"], false)
		if not await until(func(): return has_button("Attack!"), 8.0):
			find("powers: no battle question at the lair (%s)" % [button_texts()])
			break
		press("Attack!")
		if not await until(func(): return _field() != null, 10.0):
			find("powers: no battlefield")
			break
		var sc := _field()
		await wait(3.5)
		await dismiss(["Got it"], 2)
		left = await _cast_all(sc, cls, left, round_i)
		await key(KEY_A)
		await until(func(): return has_button("Continue  [Space]"), 240.0)
		await wait(0.8)
		await shot("pw_%s_b%d_end" % [cls, round_i], "%s: the battle's end" % cls)
		await key(KEY_SPACE)
		await wait(1.5)
		await shot("pw_%s_b%d_report" % [cls, round_i], "%s: the report" % cls)
		await dismiss(["Continue", "OK", "Got it", "Take it"], 8)
		await _level_ups("pw_%s_b%d" % [cls, round_i])
		await until(func(): return not main.busy and main.modal_count == 0, 20.0)
		await dismiss(["Continue", "OK", "Got it", "Take it", "Learn"], 6)
		await _level_ups("pw_%s_b%d" % [cls, round_i])
	if not left.is_empty():
		find("powers: %s never cast %s" % [cls, left])
	# A quick battle with powers.
	h = g.heroes_of(0)[0] if not g.heroes_of(0).is_empty() else {}
	if not h.is_empty() and h["alive"]:
		h["pp"] = Powers.max_points(h)
		var lair2 := nearest_object(h["pos"], ["lair"], func(o): return not o.get("cleared", false) and not o.get("guards", []).is_empty())
		if not lair2.is_empty():
			stage_beside(h, lair2["pos"])
			main._select_hero(h["id"], true)
			await wait(0.4)
			await click_cell(lair2["pos"], false)
			await click_cell(lair2["pos"], false)
			if await until(func(): return has_button("Quick battle"), 8.0):
				press("Quick battle")
				await wait(3.0)
				await shot("pw_%s_quick" % cls, "%s: a quick battle with powers" % cls)
				note("%s quick battle texts: %s" % [cls, " | ".join(texts(main.overlay)).left(600)])
				await until(func(): return has_button("Continue"), 30.0)
				await shot("pw_%s_quick_end" % cls, "%s: the quick battle's end" % cls)
				await dismiss(["Continue", "OK", "Got it", "Take it"], 8)
				await _level_ups("pw_%s_quick" % cls)


## Before going back to the title, a level-up still on screen takes its first skill: the
## title would leave the ceremony standing over the next game.
func _to_title() -> void:
	await _level_ups("title")
	await super._to_title()


## Presses the first skill of a level-up on screen, if there is one.
func _pick_level_up() -> bool:
	if not shows("has reached level"):
		return false
	var all := buttons(main.overlay, []).filter(func(b): return not b.disabled and b.is_visible_in_tree() and String(b.get("text")) != "No more hints" and String(b.get("text")) != "Got it")
	if all.is_empty():
		return false
	note("level-up: took '%s'" % String(all[0].get("text")).left(60))
	all[0].pressed.emit()
	return true


## Takes the first skill offered at each level gained (a hero of level 18 gains several
## after a long battle), with a still of the first.
func _level_ups(tag: String) -> void:
	for i in 30:
		await wait(0.8)
		if not shows("has reached level"):
			return
		if i == 0:
			await shot(tag + "_levelup", "A level gained")
		note("%s level-up: %s" % [tag, " | ".join(texts(main.overlay)).left(200)])
		var all := buttons(main.overlay, []).filter(func(b): return not b.disabled and b.is_visible_in_tree() and String(b.get("text")) != "No more hints" and String(b.get("text")) != "Got it")
		if all.is_empty():
			return
		all[0].pressed.emit()
		await wait(1.2)


## On the hero's turns: C, the power from the list, the aim, the cast; the other stacks
## defend. Returns the powers not cast yet.
func _cast_all(sc: Node, cls: String, left: Array, round_i: int) -> Array:
	var first_menu := round_i == 0
	var tries := 0
	while not left.is_empty() and tries < 80:
		tries += 1
		if not await until(func(): return sc._awaiting or has_button("Continue  [Space]"), 30.0):
			find("powers: the battlefield waits for nothing (%s)" % cls)
			return left
		if has_button("Continue  [Space]") or sc._ended:
			return left
		var u: Dictionary = sc.tb.active()
		if not u.get("is_hero", false):
			await key(KEY_D)
			await wait(0.4)
			continue
		u["pp"] = int(u.get("pp_max", 99))
		var why_now := {}
		for ab in sc.tb.abilities(u):
			why_now[String(ab["id"])] = String(ab["why"])
		var pid := ""
		for p in left:
			if why_now.get(p, "?") == "":
				pid = p
				break
		if pid == "":
			# Nothing it can work on yet (a heal with nobody hurt): the hero waits a round.
			note("%s: nothing castable now of %s (%s)" % [cls, left, left.map(func(p): return why_now.get(p, "?"))])
			await key(KEY_D)
			await wait(0.4)
			continue
		left.erase(pid)
		var name := String(GameData.powers[pid]["name"])
		await key(KEY_C)
		await wait(0.5)
		if first_menu:
			first_menu = false
			await shot("pw_%s_menu" % cls, "%s: C opens the powers" % cls)
		var b: BaseButton = null
		for x in buttons(sc, []):
			if String(x.get("text")).begins_with(name + "  ·"):
				b = x
		if b == null:
			find("powers: %s not on the battlefield list (%s)" % [name, button_texts().filter(func(t): return t.contains("·"))])
			await key(KEY_ESCAPE)
			continue
		if b.disabled:
			find("powers: %s greyed out: %s" % [name, b.tooltip_text.replace("\n", " / ")])
			await key(KEY_ESCAPE)
			await key(KEY_D)
			continue
		var hp_before := _side_hp(sc)
		b.pressed.emit()
		await wait(0.4)
		var aim := Powers.target_kind(pid)
		var aimed := ""
		if sc._casting != "":
			var pool: Array = sc.tb.power_targets(u, pid)
			if pool.is_empty():
				find("powers: %s has no target" % name)
				await key(KEY_ESCAPE)
				continue
			var t: Dictionary = pool[0]
			for c in pool:
				if not c.get("is_hero", false) and int(c["total_hp"]) > int(t["total_hp"]):
					t = c
			var p := _field_point(sc, t["cell"])
			Input.warp_mouse(root.get_final_transform() * p)
			var mv := InputEventMouseMotion.new()
			mv.position = root.get_final_transform() * p
			mv.global_position = mv.position
			Input.parse_input_event(mv)
			await wait(0.4)
			await shot("pw_%s_%s_aim" % [cls, pid], "%s: aiming %s (%s) at %s" % [cls, name, aim, t.get("name", t.get("unit", "?"))])
			aimed = "%s: %s" % [t.get("unit", "?"), _hover_text(sc)]
			await click_at(p)
		await wait(0.35)
		await shot("pw_%s_%s_cast" % [cls, pid], "%s: %s cast (%s)" % [cls, name, aim])
		await until(func(): return sc._awaiting or has_button("Continue  [Space]"), 20.0)
		await wait(0.3)
		var hp_after := _side_hp(sc)
		await shot("pw_%s_%s_after" % [cls, pid], "%s: after %s" % [cls, name])
		var cast_ok: bool = u["cast"].has(pid)
		_cast_log.append("%s %s (%s, L%d): cast %s; hp mine %d -> %d, foes %d -> %d; said: %s; aim words: %s" % [cls, pid, aim, int(GameData.powers[pid]["level"]), cast_ok,
			hp_before[0], hp_after[0], hp_before[1], hp_after[1], sc._message.get_parsed_text().replace("\n", " ").left(160) if sc._message != null else "", aimed.left(200)])
		if not cast_ok:
			find("powers: %s was not cast (%s)" % [name, sc._message.get_parsed_text().left(120) if sc._message != null else ""])
	return left


func _side_hp(sc: Node) -> Array:
	var me := 0
	var them := 0
	for c in sc.tb.sides["attacker"]:
		me += int(c["total_hp"])
	for c in sc.tb.sides["defender"]:
		them += int(c["total_hp"])
	return [me, them]


func _hover_text(sc: Node) -> String:
	var out: Array = []
	for c in sc.find_children("*", "RichTextLabel", true, false):
		if c.is_visible_in_tree() and c.get_parsed_text().strip_edges() != "":
			out.append(c.get_parsed_text().replace("\n", " / "))
	return " | ".join(out).left(300)


# --- A stronghold falls, the person's own is taken, the war is won --------------------

func _fall() -> void:
	# A neutral stronghold taken in a siege on Sundered Bastions.
	await _start({"map": "sundered_bastions", "seats": [
		{"name": "Red", "faction": "Orks", "who": "Human"},
		{"faction": "Adepta", "who": "Computer: Normal"}]})
	var g := gs()
	main.battle_time_scale = 2.0
	var h: Dictionary = g.heroes_of(0)[0]
	var neutral := {}
	var best := 1 << 30
	for t in g.data["towns"]:
		if int(t["owner"]) < 0:
			var d := Hex.distance(t["pos"], h["pos"])
			if d < best:
				best = d
				neutral = t
	if args.get("own_only", "") != "":
		pass
	elif neutral.is_empty():
		find("fall: no neutral stronghold on Sundered Bastions")
	else:
		h["army"] = [{"unit": "boyz", "count": 150}, {"unit": "nobz", "count": 30}, {"unit": "meganobz", "count": 12}, {"unit": "deff_dread", "count": 3}]
		stage_beside(h, neutral["pos"])
		main._select_hero(h["id"], true)
		await wait(0.6)
		main._on_hex_hovered(neutral["pos"])
		await shot("fall_neutral_hover", "A neutral stronghold: what the hover says")
		await click_cell(neutral["pos"], false)
		await click_cell(neutral["pos"], false)
		if await until(func(): return has_button("Attack!"), 8.0):
			await shot("fall_neutral_question", "Attack the neutral stronghold?")
			press("Attack!")
			await until(func(): return _field() != null, 10.0)
			await wait(4.0)
			await dismiss(["Got it"], 1)
			await shot("fall_siege_open", "The siege battlefield")
			await key(KEY_A)
			await until(func(): return has_button("Continue  [Space]"), 240.0)
			await wait(0.8)
			await shot("fall_siege_end", "The siege's end")
			await key(KEY_SPACE)
			await _film_until(func(): return not main.busy and main.modal_count == 0, "fall_neutral", 40, 60.0, ["Continue", "OK", "Got it", "Take it"])
			note("neutral stronghold owner now %d" % int(neutral["owner"]))
			await shot("fall_neutral_after", "After the neutral stronghold fell")
	await _to_title()
	# Ash Crossing: the computer takes the person's stronghold, then the person wins the war.
	await _start({"map": "ash_crossing", "seats": [
		{"name": "Red", "faction": "Adepta", "who": "Human"},
		{"faction": "Orks", "who": "Computer: Hard"}]})
	g = gs()
	var red: Dictionary = g.heroes_of(0)[0]
	var ork: Dictionary = g.heroes_of(1)[0]
	var red_town: Dictionary = g.towns_of(0)[0]
	var ork_town: Dictionary = g.towns_of(1)[0]
	red_town["garrison"] = [{"unit": "battle_sisters", "count": 2}]
	# The computer moves against a player's stronghold only from day `no_assault_before_day`
	# of data/ai.json on (8 at Hard).
	g.data["day"] = 9
	ork["army"] = [{"unit": "boyz", "count": 200}, {"unit": "nobz", "count": 40}, {"unit": "meganobz", "count": 15}]
	ork["pos"] = Vector2i(-99, -99)
	stage_beside(ork, red_town["pos"])
	red["army"] = [{"unit": "seraphim", "count": 2}]
	# Red's hero away from both strongholds: beside the Orks' gate the computer goes home to
	# guard it instead of marching on Red's.
	var away := nearest_object(red["pos"], ["mine", "site", "cache"], func(o): return Hex.distance(o["pos"], red_town["pos"]) >= 4 and Hex.distance(o["pos"], ork_town["pos"]) >= 6)
	if not away.is_empty():
		stage_beside(red, away["pos"])
	main.map_view.invalidate()
	note("Ork host at %s (Red's stronghold at %s, distance %d), move %d; Red's hero at %s" % [ork["pos"], red_town["pos"], Hex.distance(ork["pos"], red_town["pos"]), int(ork.get("move_left", -1)), red["pos"]])
	await shot("fall_own_before", "Red's stronghold with an Ork host at its gate")
	await key(KEY_E)
	await _film_until(func(): return main.gs != null and not main.busy and main.gs.current_index() == 0 and int(red_town["owner"]) != 0 or has_button("The war record"), "fall_own", 60, 120.0, ["Quick battle", "Stand and fight", "Continue", "OK", "Got it", "Begin turn"])
	if has_button("The war record"):
		# Red's last stronghold: the war is lost at once (a side with no stronghold is out).
		note("Red's stronghold owner now %d (day %d): the war is lost" % [int(red_town["owner"]), int(g.data["day"])])
		await shot("fall_own_defeat", "Red's last stronghold lost: the defeat")
		press("The war record")
		await wait(1.5)
		await shot("fall_own_record", "The war record of the lost war")
		await key(KEY_ESCAPE)
		await wait(1.0)
		return
	await _begin()
	note("Red's stronghold owner now %d (day %d)" % [int(red_town["owner"]), int(g.data["day"])])
	await shot("fall_own_after", "Red's turn with the stronghold lost")
	# The war won: the Orks' heroes fall and Red takes the last stronghold.
	g = gs()
	for oh in g.heroes_of(1):
		g._kill_hero(oh)
	red = g.heroes_of(0)[0] if not g.heroes_of(0).is_empty() else {}
	if red.is_empty():
		find("fall: Red has no hero left for the last assault")
		return
	red["army"] = [{"unit": "battle_sisters", "count": 80}, {"unit": "retributors", "count": 20}, {"unit": "seraphim", "count": 20}]
	var last: Dictionary = red_town if int(red_town["owner"]) == 1 else ork_town
	for t in g.towns_of(1):
		if t["id"] != last["id"]:
			g._capture_town(t, 0)
	last["garrison"] = [{"unit": "gretchin", "count": 5}]
	stage_beside(red, last["pos"])
	main._select_hero(red["id"], true)
	main.refresh_hud()
	await wait(0.6)
	await shot("triumph_before", "The Orks' last stronghold")
	await click_cell(last["pos"], false)
	await click_cell(last["pos"], false)
	if not await until(func(): return has_button("Quick battle"), 8.0):
		find("fall: no battle question at the last stronghold (%s)" % [button_texts()])
		return
	press("Quick battle")
	await _film_until(func(): return has_button("The war record"), "triumph", 90, 120.0, ["Continue  [Space]", "Continue"])
	await wait(1.0)
	await shot("triumph_victory", "The victory")
	note("victory texts: " + " | ".join(texts(main.overlay)).left(500))
	press("The war record")
	await wait(1.5)
	await shot("triumph_record", "The war record")
	await key(KEY_ESCAPE)
	await wait(1.0)


## Stills every ~0.5 s (at most `most`) until `done` holds, pressing the buttons in `push`
## every few seconds so that scenes play out first.
func _film_until(done: Callable, name: String, most: int, sec: float, push: Array) -> void:
	var t0 := Time.get_ticks_msec()
	var n := 0
	var loops := 0
	while Time.get_ticks_msec() - t0 < sec * 1000.0:
		if done.call():
			return
		loops += 1
		if n < most:
			n += 1
			await shot("%s_film" % name, "%s, %.1f s" % [name, (Time.get_ticks_msec() - t0) / 1000.0])
		if loops % 7 == 0 and _pick_level_up():
			pass
		elif loops % 7 == 0:
			for p in push:
				if press(p, null, true):
					break
		await wait(0.35)
	find("%s: did not finish in %d s (%s)" % [name, int(sec), button_texts()])


# --- F8 feedback on four screens and Send feedback ------------------------------------

func _feedback() -> void:
	await _start({"map": "ember_reach", "seats": [
		{"name": "Red", "faction": "Space", "class": "Librarian", "who": "Human"},
		{"faction": "Chaos", "who": "Computer: Normal"}]})
	var fb: Node = root.get_node("Feedback")
	var g := gs()
	var h: Dictionary = g.heroes_of(0)[0]
	main._select_hero(h["id"], true)
	await wait(0.5)
	await _note_here("map", "The road crosses the sludge", 0)
	await key(KEY_T)
	await wait(2.0)
	await dismiss(["Got it"], 1)
	await _note_here("town", "Banner on the keep looks fine", 2)
	await key(KEY_ESCAPE)
	await wait(1.0)
	main._select_hero(h["id"], true)
	await key(KEY_B)
	await wait(1.0)
	await _note_here("spellbook", "Smite text", 1)
	await key(KEY_ESCAPE)
	await wait(0.6)
	h["skills"][String(Powers.discipline(h)["skill"])] = 2
	Powers.learn_all(h)
	h["army"] = [{"unit": "intercessors", "count": 30}]
	var lair := nearest_object(h["pos"], ["lair"], func(o): return not o.get("cleared", false) and not o.get("guards", []).is_empty())
	stage_beside(h, lair["pos"])
	main._select_hero(h["id"], true)
	await wait(0.4)
	await click_cell(lair["pos"], false)
	await click_cell(lair["pos"], false)
	await until(func(): return has_button("Attack!"), 8.0)
	press("Attack!")
	await until(func(): return _field() != null, 10.0)
	await wait(3.5)
	await dismiss(["Got it"], 1)
	await _note_here("battlefield", "Turn order names cut", 0)
	var sc := _field()
	if sc != null:
		await key(KEY_C)
		await wait(0.5)
		await _note_here("battle_powers", "Power list over the orders", 2)
		await key(KEY_ESCAPE)
	await key(KEY_A)
	await until(func(): return has_button("Continue  [Space]"), 180.0)
	await key(KEY_SPACE)
	await wait(1.0)
	await dismiss(["Continue", "OK", "Got it", "Take it"], 6)
	await _to_title()
	await wait(1.0)
	await shot("fb_title", "The title with notes waiting")
	note("send button: %s; unsent %d" % [button_texts().filter(func(t): return t.begins_with("Send")), FeedbackFiles.unsent().size()])
	press("Send feedback")
	await wait(1.5)
	await shot("fb_packed", "Send feedback pressed")
	note("packed: " + " | ".join(texts()).left(300))
	var dir := FeedbackFiles.base()
	note("feedback folder %s: %s" % [ProjectSettings.globalize_path(dir), DirAccess.get_files_at(dir)])
	await dismiss(["OK"], 2)


## F8, a line typed key by key, a kind picked, Enter; then what the note's folder holds.
func _note_here(where: String, text: String, kind_i: int) -> void:
	var fb: Node = root.get_node("Feedback")
	await key(KEY_F8)
	await wait(0.6)
	if not fb.is_open():
		find("F8 did nothing on the %s" % where)
		return
	var kinds: Array = FeedbackFiles.KINDS
	fb._pick_kind(String(kinds[kind_i][0]))
	for ch in text.to_lower():
		var k: int = KEY_SPACE if ch == " " else KEY_A + (ch.unicode_at(0) - "a".unicode_at(0))
		for down in [true, false]:
			var e := InputEventKey.new()
			e.keycode = k as Key
			e.physical_keycode = k as Key
			e.unicode = ch.unicode_at(0) if down else 0
			e.pressed = down
			Input.parse_input_event(e)
			await process_frame
	await wait(0.3)
	await shot("fb_%s_panel" % where, "F8 on the %s, a line typed" % where)
	note("F8 %s: typed '%s', line holds '%s'" % [where, text, fb._line.text if fb._line != null else "?"])
	await key(KEY_ENTER)
	await wait(0.8)
	await shot("fb_%s_written" % where, "After Enter on the %s" % where)
	var folder := String(fb.last_note)
	if folder == "" or fb.is_open():
		find("F8 on the %s: no note written (open %s)" % [where, fb.is_open()])
		if fb.is_open():
			fb.close_panel()
		return
	var files := DirAccess.get_files_at(folder)
	var note_txt := FileAccess.get_file_as_string(folder.path_join("note.txt"))
	note("F8 %s note %s: files %s; note.txt: %s" % [where, folder.get_file(), files, note_txt.replace("\n", " / ").left(500)])
	if not note_txt.to_lower().contains(text.to_lower()):
		find("F8 on the %s: note.txt lacks the typed line" % where)


# --- The short notes over every screen ---------------------------------------------

func _toasts() -> void:
	await _start({"map": "ember_reach", "seats": [{"name": "Red", "faction": "Adepta", "who": "Human"}, {"faction": "Orks", "who": "Computer: Normal"}]})
	var audio: Node = root.get_node("Audio")
	await _toast_shot(audio, "Quick saved", "toast_map", "A toast over the map")
	await _toast_shot(audio, "Cannot save now:\nwait until the march ends.", "toast_map_two_lines", "A two-line toast over the map")
	await key(KEY_T)
	await wait(1.5)
	await _toast_shot(audio, "Feedback kept", "toast_town", "A toast over the stronghold")
	await key(KEY_ESCAPE)
	await wait(0.8)
	await key(KEY_B)
	await wait(1.2)
	await _toast_shot(audio, "Feedback kept", "toast_spellbook", "A toast over the spellbook")
	await key(KEY_ESCAPE)
	await wait(0.8)
	var g := gs()
	var h: Dictionary = g.heroes_of(0)[0]
	var lair := nearest_object(h["pos"], ["lair"], func(o): return not o.get("cleared", false) and not o.get("guards", []).is_empty())
	if lair.is_empty():
		find("toasts: no lair")
		return
	stage_beside(h, lair["pos"])
	main._select_hero(h["id"], true)
	await wait(0.5)
	await click_cell(lair["pos"], false)
	await click_cell(lair["pos"], false)
	if not await until(func(): return has_button("Attack!"), 8.0):
		find("toasts: no battle question")
		return
	press("Attack!")
	if not await until(func(): return _field() != null, 10.0):
		find("toasts: no battlefield")
		return
	await wait(3.5)
	await dismiss(["Got it"], 2)
	await _toast_shot(audio, "Feedback kept", "toast_battlefield", "A toast over the battlefield")


func _toast_shot(audio: Node, text: String, name: String, what: String) -> void:
	audio.call("toast", text)
	await wait(0.25)
	await shot(name, what)
	await wait(2.0)
