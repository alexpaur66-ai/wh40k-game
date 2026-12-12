extends "res://tools/dev/playtest_kit.gd"
## Last night's features met in pairs, as a person meets them (harden night, piece 6).
## Parts (only=...): teamsave, busysave, retreat, books, victory, hints, voices, campaign, keys.
##   XDG_DATA_HOME=/tmp/pt_pairs xvfb-run -a -s "-screen 0 1920x1080x24" godot --path . --rendering-driver opengl3 \
##     --resolution 1600x900 -s res://tools/dev/playtest_pairs.gd -- out=/tmp/ptp only=teamsave


func run() -> void:
	await wait(2.5)
	for part in ["teamsave", "busysave", "retreat", "books", "victory", "hints", "voices", "campaign", "keys"]:
		if want(part):
			note("=== " + part)
			await call("_" + part)
			await _to_title()


func _to_title() -> void:
	if main.gs != null or main.setup_root == null:
		for i in 6:
			if main.modal_count == 0 and not main.busy:
				break
			await dismiss(["Continue", "OK", "Got it", "Close", "Main menu", "Stand and fight"], 1)
			await key(KEY_ESCAPE)
			await wait(0.3)
		main.busy = false
		main.modal_count = 0
		main.gs = null
		main.show_setup()
		await wait(2.0)


## Starts a game from the new-game window and goes to the first person's map.
func _start(cfg: Dictionary) -> void:
	await new_game(cfg)
	await wait(0.3)
	press("Begin the Crusade")
	await wait(1.2)
	await _begin()


func _begin() -> void:
	for i in 8:
		var any := false
		for b in ["Begin turn", "Read on", "Begin the chapter", "Continue", "Got it"]:
			if press(b, null, true):
				any = true
				await wait(1.2)
				break
		if not any:
			break
	await dismiss(["Continue", "Got it"], 4)
	await until(func(): return not main.busy and main.modal_count == 0, 30.0)


## Ends the turns until it is a person's turn again (computers play theirs).
func _next_person_turn(max_sec := 120.0) -> void:
	await key(KEY_E)
	var t0 := Time.get_ticks_msec()
	while Time.get_ticks_msec() - t0 < max_sec * 1000.0:
		if has_button("Begin turn"):
			break
		if main.gs != null and not AIPlayer.is_ai(main.gs, main.gs.current_index()) and not main.busy and main.modal_count == 0:
			break
		if press("Stand and fight", null, true) or press("Let the officers", null, true) or press("Quick battle", null, true):
			pass
		await process_frame
	await _begin()


## A short text of the parts of the state a person would notice if a load changed them.
func _digest(live: Dictionary) -> Dictionary:
	var d: Dictionary = live.duplicate(true)   # a copy: the game goes on changing the live one
	var out := {}
	out["day"] = d["day"]
	out["current"] = d["current"]
	out["winners"] = d.get("winners", [])
	for i in d["players"].size():
		var p: Dictionary = d["players"][i]
		out["p%d" % i] = {"name": p["name"], "team": p.get("team"), "income_pct": p.get("income_pct"), "ai": p.get("ai", ""), "res": p["res"], "explored": p["explored"].size(), "seat": p.get("seat")}
	for t in d["towns"]:
		out["town%d" % t["id"]] = {"owner": t["owner"], "garrison": t["garrison"], "buildings": t["buildings"]}
	for h in d["heroes"]:
		out["hero%d" % h["id"]] = {"pos": h["pos"], "army": h["army"], "alive": h["alive"], "move_left": h["move_left"], "xp": h["xp"]}
	return out


func _diff(a: Dictionary, b: Dictionary) -> Array:
	var out: Array = []
	for k in a:
		if not b.has(k):
			out.append("%s missing after load" % k)
		elif var_to_str(a[k]) != var_to_str(b[k]):
			out.append("%s: %s -> %s" % [k, var_to_str(a[k]).left(160).replace("\n", " "), var_to_str(b[k]).left(160).replace("\n", " ")])
	for k in b:
		if not a.has(k):
			out.append("%s new after load" % k)
	return out


# --- Save and load in a team game with a handicap and an empty seat --------------

func _teamsave() -> void:
	await new_game({"map": "four_spires", "seats": [
		{"name": "Red", "faction": "Adepta", "who": "Human", "team": "Team 1", "income": "Income 150%", "army": "Double army"},
		{"name": "Blue", "faction": "Orks", "who": "Human", "team": "Team 2", "income": "Income 75%"},
		{"faction": "Space", "who": "Computer: Normal", "team": "Team 1"},
		{"who": "Nobody"}]})
	await shot("teamsave_setup", "Four Spires: Red (150%, double army) and a computer on Team 1, Blue (75%) alone on Team 2, seat 4 empty")
	press("Begin the Crusade")
	await wait(1.2)
	await _begin()
	var g := gs()
	note("players: %s" % [g.data["players"].map(func(p): return "%s team %s income %s ai '%s'" % [p["name"], p.get("team"), p.get("income_pct"), p.get("ai", "")])])
	note("towns: %s" % [g.data["towns"].map(func(t): return "%s owner %d" % [t["name"], t["owner"]])])
	note("Red income %s, Blue income %s" % [g.daily_income(0), g.daily_income(1)])
	await shot("teamsave_red_day1", "Red's first turn")
	# Two rounds: Red, Blue, and the computer play.
	for r in 2:
		await _next_person_turn()
		await shot("teamsave_turn_%d" % r, "Next person's turn")
	g = gs()
	note("day %d, current %s" % [int(g.data["day"]), g.current_player()["name"]])
	# Save under a name through the save window.
	var before := _digest(g.data)
	var full_before := var_to_str(g.data)
	press_tip("Save the game")
	await wait(1.0)
	await shot("teamsave_save_window", "The save window in the team game")
	press("Save as a new game")
	await wait(0.8)
	await shot("teamsave_saved", "Saved")
	await key(KEY_ESCAPE)
	await wait(0.5)
	# Change something (Blue's turn begins), then load the save back.
	await key(KEY_E)
	await wait(1.5)
	await _begin()
	note("now: day %d, current %s" % [int(gs().data["day"]), gs().current_player()["name"]])
	press_tip("Load a saved game")
	await wait(1.0)
	await shot("teamsave_load_window", "The load window")
	note("load window lines: %s" % [texts().filter(func(t: String) -> bool: return t.contains(" against ")).slice(0, 2)])
	await _load_named()
	await wait(2.0)
	await shot("teamsave_loaded", "After loading: the handover")
	var after := _digest(gs().data)
	var diffs := _diff(before, after)
	note("state differences after load: %d" % diffs.size())
	for d in diffs:
		note("  diff " + d)
	note("the whole state after load is %s the state saved" % ("the same as" if var_to_str(gs().data) == full_before else "NOT the same as"))
	await _begin()
	await shot("teamsave_loaded_map", "The loaded game, first person's map")
	note("after load: allied(0,2)=%s allied(0,1)=%s, neutral towns %s" % [gs().allied(0, 2), gs().allied(0, 1), gs().data["towns"].filter(func(t): return int(t["owner"]) < 0).size()])


## Loads the newest save that is neither an autosave nor the quick save, through its row
## in the open load window (what its Load button calls).
func _load_named() -> void:
	var named := SaveSlots.list().filter(func(i): return not bool(i.get("auto", false)) and i["id"] != "quick" and i["id"] != SaveSlots.LEGACY_ID)
	var w := root.find_children("*", "SaveWindow", true, false)
	note("named saves: %s; load window open %s" % [named.map(func(i): return i.get("label", "")), not w.is_empty()])
	if named.is_empty() or w.is_empty():
		return
	w[0].call("_load", String(named[0]["id"]))


# --- Saving while the computer moves, and at the Stand or Retreat question -------

func _busysave() -> void:
	# A person against the computer: the map stays open while it moves.
	await _start({"map": "ash_crossing", "seats": [
		{"name": "Red", "faction": "Adepta", "who": "Human"},
		{"faction": "Orks", "who": "Computer: Normal"}]})
	var g := gs()
	var quick_before := SaveSlots.list().filter(func(i): return i["id"] == "quick").size()
	# First a turn in which the computer only marches: F5 and the save button meanwhile.
	await key(KEY_E)
	var tried := false
	var t1 := Time.get_ticks_msec()
	while Time.get_ticks_msec() - t1 < 60000:
		if main.busy and not tried and main.gs.current_index() == 1:
			note("while the computer moves the game says: '%s'" % main.save_refusal())
			await key(KEY_F5)
			await wait(0.2)
			await shot("busysave_f5_march", "F5 while the computer marches")
			note("F5 while the computer marches: toast %s, quick saves %d -> %d" % [shows("Quick saved") or shows("Could not save"), quick_before, SaveSlots.list().filter(func(i): return i["id"] == "quick").size()])
			press_tip("Save the game")
			await wait(0.5)
			note("save button while the computer marches opened a window: %s" % (root.find_children("*", "SaveWindow", true, false).size() > 0))
			tried = true
		if tried and not main.busy and main.gs.current_index() == 0:
			break
		await process_frame
	await _begin()
	g = gs()
	# Bring the computer's hero beside Red's, strong, so it attacks.
	var red: Dictionary = g.heroes_of(0)[0]
	var ork: Dictionary = g.heroes_of(1)[0]
	stage_beside(red, ork["pos"])
	red["army"] = [{"unit": "battle_sisters", "count": 6}]
	ork["army"] = [{"unit": "boyz", "count": 80}, {"unit": "nobz", "count": 20}]
	red["level"] = 3
	main.map_view.invalidate()
	await key(KEY_E)
	var pressed_f5_busy := false
	var at_question := false
	var t0 := Time.get_ticks_msec()
	while Time.get_ticks_msec() - t0 < 60000:
		if main.busy and not pressed_f5_busy and shows("is on the march"):
			await key(KEY_F5)
			await wait(0.3)
			await shot("busysave_f5_computer", "F5 while the computer moves")
			pressed_f5_busy = true
			note("F5 during the computer's turn: quick saves %d -> %d, toast shown %s" % [quick_before, SaveSlots.list().filter(func(i): return i["id"] == "quick").size(), shows("Quick saved")])
			press_tip("Save the game")
			await wait(0.6)
			note("save button during the computer's turn opened a window: %s" % shows("Save the game"))
			await shot("busysave_savebutton_computer", "The save button while the computer moves")
		if has_button("Take command") or has_button("Stand and fight"):
			at_question = true
			await shot("busysave_question", "The Stand or Retreat question")
			await key(KEY_F5)
			await wait(0.3)
			await shot("busysave_question_f5", "F5 at the question")
			note("F5 at the question: toast %s, quick saves %d" % [shows("Quick saved"), SaveSlots.list().filter(func(i): return i["id"] == "quick").size()])
			await key(KEY_ESCAPE)
			await wait(0.3)
			note("Escape at the question: still asking %s" % (has_button("Take command") or has_button("Stand and fight")))
			press_tip("Save the game")
			await wait(0.5)
			note("save button at the question opened a window: %s" % (buttons(null, []).any(func(b): return String(b.get("text")).begins_with("Save as a new game"))))
			await shot("busysave_question_savebutton", "The save button at the question")
			await key(KEY_ESCAPE)
			await wait(0.3)
			press("Retreat")
			break
		await process_frame
	note("the question came: %s" % at_question)
	await until(func(): return has_button("Begin turn") or (not main.busy and main.modal_count == 0), 40.0)
	await dismiss(["Continue", "OK"], 6)
	await wait(1.0)
	await shot("busysave_after", "After the retreat: Red's next turn")
	note("Red's hero: alive %s pos %s army %s" % [red["alive"], red["pos"], red["army"]])
	var autos := SaveSlots.list().filter(func(i): return bool(i.get("auto", false)))
	note("autosaves now: %s" % [autos.map(func(i): return i.get("label", ""))])


# --- Retreat from a guarded place, and with a hero who carries relics -----------

func _retreat() -> void:
	await _start({"map": "ember_reach", "seats": [
		{"name": "Red", "faction": "Space", "who": "Human"},
		{"name": "Blue", "faction": "Chaos", "who": "Human"}]})
	var g := gs()
	var h: Dictionary = g.heroes_of(0)[0]
	main.battle_time_scale = 2.0
	for id in ["iron_halo", "auspex", "chapter_banner", "storm_shield"]:
		g.give_artifact(h, id)
	h["level"] = 4
	var relics_before := GameState.artifacts_of(h)
	note("relics before: %s" % [relics_before])
	# A guarded site or place (decision 0023: guards on a site work like a lair's).
	var guarded := nearest_object(h["pos"], ["site", "school", "blessing", "camp", "trade", "watchtower", "font", "shrine", "cache"], func(o): return GameState.is_guarded(o))
	if guarded.is_empty():
		find("no guarded site or place on The Ember Reach")
		return
	note("guarded: %s at %s guards %s" % [guarded["type"], guarded["pos"], guarded.get("guards", [])])
	guarded["guards"] = [{"unit": "plague_zombies", "count": 60}, {"unit": "plaguebearers", "count": 20}]
	h["army"] = [{"unit": "scouts", "count": 4}]
	stage_beside(h, guarded["pos"])
	main._select_hero(h["id"], true)
	await wait(0.5)
	main._on_hex_hovered(guarded["pos"])
	await shot("retreat_guarded_hover", "Hovering the guarded %s" % guarded["type"])
	await click_cell(guarded["pos"], false)
	await click_cell(guarded["pos"], false)
	await until(func(): return has_button("Attack!"), 8.0)
	await shot("retreat_guarded_confirm", "Attack the guards?")
	press("Attack!")
	await until(func(): return has_button("Retreat") and not has_button("Finish now"), 40.0)   # past the opening
	await dismiss(["Got it"], 1)
	await shot("retreat_guarded_field", "On the battlefield at the guarded place")
	press("Retreat")
	await wait(0.6)
	await shot("retreat_guarded_ask", "Retreat asks again")
	press("Sound retreat!")
	await until(func(): return has_button("Continue  [Space]"), 40.0)
	await wait(1.0)
	await shot("retreat_guarded_end", "The retreat")
	await key(KEY_SPACE)
	await wait(1.5)
	await shot("retreat_guarded_report", "The report")
	note("report texts: " + " | ".join(texts(main.overlay)).left(700))
	await dismiss(["Continue", "OK", "Got it"], 6)
	await until(func(): return not main.busy, 20.0)
	await wait(1.0)
	await shot("retreat_guarded_home", "Home after the retreat")
	note("after: alive %s pos %s army %s relics %s; guards left %s, owner %s" % [h["alive"], h["pos"], h["army"], GameState.artifacts_of(h), guarded.get("guards", []), guarded.get("owner", -1)])
	if GameState.artifacts_of(h).size() != relics_before.size():
		find("a hero who retreated lost relics: %s -> %s" % [relics_before, GameState.artifacts_of(h)])
	# Blue's turn: what Blue is told.
	await _next_person_turn()
	await shot("retreat_blue_turn", "Blue's turn after Red's retreat")


# --- The spellbook and the codex for a hero with a faction special and a shared skill

func _books() -> void:
	await _start({"map": "ember_reach", "seats": [
		{"name": "Red", "faction": "Adepta", "who": "Human"},
		{"name": "Blue", "faction": "Orks", "who": "Human"}]})
	var g := gs()
	var h: Dictionary = g.heroes_of(0)[0]
	var cls := String(h["class_id"])
	var fav: Array = GameData.favoured_skills(cls)
	var others: Array = GameData.other_skills(cls)
	note("class %s favoured %s other %s" % [cls, fav, others])
	var special := ""
	for sid in fav:
		if GameData.skills.has(sid) and String(GameData.skills[sid].get("faction", "")) != "":
			special = sid
	var shared := String(others[0]) if not others.is_empty() else ""
	h["skills"][special] = 2
	h["skills"][shared] = 1
	g.grant_xp(h, 3000)
	h["offer"] = []
	main.refresh_hud()
	await wait(0.5)
	await shot("books_panel", "The hero panel with %s (special) and %s (shared)" % [special, shared])
	await key(KEY_H)
	await wait(1.2)
	await dismiss(["Got it"], 1)
	await shot("books_hero", "The hero screen")
	await key(KEY_B)
	await wait(1.2)
	await shot("books_spellbook", "B over the hero screen: the spellbook")
	note("spellbook tabs: " + ", ".join(button_texts()).left(400))
	# Each tab of the spellbook.
	var tabs := buttons(null, []).filter(func(b): return b.get_parent() != null and String(b.get_parent().get_class()) == "HBoxContainer" and String(b.get("text")) != "")
	for b in buttons(null, []):
		var t := String(b.get("text"))
		if t in ["Skills", "Combat", "Leadership", "Faith", "Special", "Titles", "Shared"] or t.contains("skill"):
			b.pressed.emit()
			await wait(0.5)
			await shot("books_tab_" + t.to_snake_case(), "Spellbook tab " + t)
	note("spellbook shows %s: %s; %s: %s" % [special, shows(String(GameData.skills[special]["name"])), shared, shows(String(GameData.skills[shared]["name"]))])
	await key(KEY_ESCAPE)
	await wait(0.6)
	await key(KEY_ESCAPE)
	await wait(0.6)
	await key(KEY_F1)
	await wait(1.0)
	press("Heroes")
	await wait(0.6)
	await shot("books_codex_heroes", "Codex: heroes")
	for b in buttons(null, []):
		if String(b.get("text")) == String(GameData.skills[special]["name"]):
			b.pressed.emit()
			await wait(0.6)
			await shot("books_codex_special", "Codex page of " + special)
			break
	for b in buttons(null, []):
		if String(b.get("text")) == String(GameData.skills[shared]["name"]):
			b.pressed.emit()
			await wait(0.6)
			await shot("books_codex_shared", "Codex page of " + shared)
			break
	press("Places")
	await wait(0.6)
	await shot("books_codex_places", "Codex: places")
	await key(KEY_ESCAPE)
	await wait(0.6)


# --- Four seats, two winners: the victory and the war record ---------------------

func _victory() -> void:
	await _start({"map": "four_spires", "seats": [
		{"name": "Red", "faction": "Adepta", "who": "Human", "team": "Team 1"},
		{"name": "Blue", "faction": "Space", "who": "Human", "team": "Team 1"},
		{"faction": "Orks", "who": "Computer: Normal", "team": "Team 2"},
		{"faction": "Chaos", "who": "Computer: Normal", "team": "Team 2"}]})
	var g := gs()
	main.battle_time_scale = 4.0
	# A few days for the record.
	for r in 3:
		await _next_person_turn()
	g = gs()
	note("day %d" % int(g.data["day"]))
	# The foes are worn down: their heroes fall and all but one of their strongholds are taken.
	var foes: Array = [2, 3]
	var last := {}
	for fi in foes:
		for fh in g.heroes_of(fi):
			g._kill_hero(fh)
		for t in g.towns_of(fi):
			if last.is_empty() and fi == 3:
				last = t
				continue
			g._capture_town(t, 0)
	for t in g.data["towns"]:
		if int(t["owner"]) < 0:
			g._capture_town(t, 1)
	if last.is_empty():
		find("no stronghold left to take")
		return
	last["garrison"] = [{"unit": "cultists", "count": 3}]
	var cur := g.current_index()
	var h: Dictionary = g.heroes_of(cur)[0]
	h["army"] = [{"unit": "terminators" if g.current_player()["faction"] == "space_marines" else "retributors", "count": 40}]
	stage_beside(h, last["pos"])
	main._select_hero(h["id"], true)
	main.refresh_hud()
	await wait(0.6)
	await shot("victory_before", "The last enemy stronghold")
	await click_cell(last["pos"], false)
	await click_cell(last["pos"], false)
	await until(func(): return has_button("Quick battle"), 8.0)
	press("Quick battle")
	# film=1: a still every few tenths of a second from the attack to the victory (at most
	# 120), pressing Continue only every few seconds so that scenes play out.
	var filmed := 0
	var loops := 0
	var t0 := Time.get_ticks_msec()
	while Time.get_ticks_msec() - t0 < 90000:
		if has_button("The war record"):
			break
		loops += 1
		if args.has("film") and filmed < 120:
			filmed += 1
			await shot("victory_film", "From the attack to the victory, %.1f s" % ((Time.get_ticks_msec() - t0) / 1000.0))
		if not args.has("film") or loops % 8 == 0:
			press("Continue  [Space]", null, true)
			press("Continue", null, true)
		await wait(0.3)
	await wait(1.5)
	await shot("victory", "Victory with two winners")
	note("victory texts: " + " | ".join(texts(main.overlay)).left(400))
	note("winners: %s" % [g.data.get("winners", [])])
	press("The war record")
	await wait(1.5)
	await shot("victory_record", "The war record")
	note("record texts: " + " | ".join(texts(main.overlay)).left(900))
	await key(KEY_ESCAPE)
	await wait(1.0)
	await shot("victory_after_record", "After the war record")


# --- Hints over the new-game window and over the retreat question ----------------

func _hints() -> void:
	await shot("hints_title", "The title and the new-game window on a fresh install")
	note("hint on the title: %s" % Hints.showing())
	# Hotseat with a computer: the person is attacked behind the hidden map and asked.
	await _start({"map": "ash_crossing", "seats": [
		{"name": "Red", "faction": "Adepta", "who": "Human"},
		{"name": "Blue", "faction": "Orks", "who": "Human"}]})
	await shot("hints_first_map", "The first hint on the map")
	var g := gs()
	var red: Dictionary = g.heroes_of(0)[0]
	var blue: Dictionary = g.heroes_of(1)[0]
	red["level"] = 3
	# Blue's hero is staged beside Red's; Red ends the turn and Blue attacks.
	await key(KEY_E)
	await wait(1.0)
	press("Begin turn")
	await wait(1.5)
	await shot("hints_blue_first", "Blue's first turn: the same first hint again (new name)")
	await dismiss(["Got it"], 2)
	# Red's hero stands in the field, not in its stronghold (a siege's defender may not retreat).
	var g2 := gs()
	for c in g2.reachable(red):
		if g2.town_at(c) == null and g2.object_at(c) == null and not g2._is_stop(c) and Hex.neighbors(c).all(func(n): return g2.town_at(n) == null):
			red["pos"] = c
			break
	stage_beside(blue, red["pos"])
	blue["army"] = [{"unit": "boyz", "count": 90}]
	red["army"] = [{"unit": "battle_sisters", "count": 5}]
	main._select_hero(blue["id"], true)
	await wait(0.5)
	await click_cell(red["pos"], false)
	await click_cell(red["pos"], false)
	await until(func(): return has_button("Attack!"), 8.0)
	await shot("hints_battle_confirm", "Blue's attack: the battle hint over the confirm window")
	press("Quick battle")
	await until(func(): return has_button("Stand and fight") or has_button("Retreat"), 10.0)
	await wait(0.6)
	await shot("hints_retreat_question", "Red is asked to stand or retreat (no hint about retreat?)")
	note("hint showing at the retreat question: %s; texts %s" % [Hints.showing(), " | ".join(texts(main.overlay)).left(400)])
	press("Retreat")
	await wait(2.0)
	await dismiss(["Continue", "OK", "Got it"], 6)
	await shot("hints_after_retreat", "After Red retreats")


# --- The computer's spoken lines with three or four players ------------------------

func _voices() -> void:
	# One person (Red, Team 1) with a computer ally; two Hard computers against them.
	await _start({"map": "four_spires", "seats": [
		{"name": "Red", "faction": "Adepta", "who": "Human", "team": "Team 1"},
		{"faction": "Space", "who": "Computer: Normal", "team": "Team 1"},
		{"faction": "Orks", "who": "Computer: Hard", "team": "Team 2"},
		{"faction": "Chaos", "who": "Computer: Hard", "team": "Team 2"}]})
	var g := gs()
	# Red owns a site beside each computer hero, so that each has something of Red's to seize.
	var given: Array = []
	for pi in [1, 2, 3]:
		var ch: Dictionary = g.heroes_of(pi)[0]
		var site := nearest_object(ch["pos"], ["site"], func(o): return not GameState.is_guarded(o))
		if not site.is_empty():
			site["owner"] = 0
			given.append(site)
			note("gave Red the %s at %s beside player %d's hero" % [site["type"], site["pos"], pi])
	main.map_view.invalidate()
	var heard: Array = []
	for r in 4:
		await key(KEY_E)
		var t0 := Time.get_ticks_msec()
		while Time.get_ticks_msec() - t0 < 120000:
			if has_button("Begin turn") or (gs() != null and gs().current_index() == 0 and not main.busy and main.modal_count == 0):
				break
			for t in texts(main.overlay):
				if t.contains(": \"") and not heard.has(t):
					heard.append(t)
					var who := gs().current_player()
					note("line by %s (%s, team %s): %s" % [who["name"], who["faction"], who.get("team"), t])
					await shot("voices_line", "%s speaks" % who["name"])
			press("Stand and fight", null, true)
			press("Let the officers", null, true)
			press("Quick battle", null, true)
			await process_frame
		await _begin()
		await shot("voices_turn_%d" % r, "Red's turn %d" % r)
	note("lines heard: %d" % heard.size())
	for site in given:
		note("site %s at %s now owned by %s" % [site["type"], site["pos"], gs().player(int(site["owner"]))["name"] if int(site["owner"]) >= 0 else "nobody"])
	note("Red's news: " + " | ".join(texts(main.overlay)).left(500))


# --- Begin at a later campaign chapter, then saves, codex and spellbook -----------

func _campaign() -> void:
	press("The campaign")
	await wait(1.5)
	var pick: OptionButton = null
	for b in buttons(null, []):
		if b is OptionButton and b.get_item_count() > 3 and String(b.get_item_text(0)).begins_with("Chapter"):
			pick = b
	pick_option(pick, "Chapter Six")
	await wait(0.6)
	await shot("campaign_begin_six", "Begin at chapter six")
	press("Begin the campaign")
	await wait(2.0)
	for i in 14:
		if has_button("Begin turn") or (main.gs != null and main.map_view != null and main.modal_count == 0 and not main.busy):
			break
		await shot("campaign_card_%d" % i, "Chapter card")
		await dismiss(["Continue", "Read on", "Begin", "OK", "Next", "Got it", "To war"], 1)
		await wait(1.0)
	await _begin()
	await shot("campaign_map", "Chapter six map")
	var g := gs()
	var h: Dictionary = g.heroes_of(g.current_index())[0]
	note("chapter hero: %s level %d skills %s powers %s relics %s" % [h["name"], h["level"], h["skills"], h.get("powers", []), GameState.artifacts_of(h)])
	main._select_hero(h["id"], true)
	await key(KEY_B)
	await wait(1.0)
	await shot("campaign_spellbook", "The ready-made hero's spellbook")
	await key(KEY_ESCAPE)
	await wait(0.5)
	await key(KEY_F1)
	await wait(1.0)
	await shot("campaign_codex", "The codex in the chapter")
	await key(KEY_ESCAPE)
	await wait(0.5)
	press_tip("Save the game")
	await wait(0.8)
	press("Save as a new game")
	await wait(0.6)
	await key(KEY_ESCAPE)
	await wait(0.5)
	var day := int(g.data["day"])
	press_tip("Main menu")
	await wait(0.6)
	await shot("campaign_leave", "Leaving the campaign")
	press("Leave")
	await wait(2.5)
	await shot("campaign_title_again", "The title after leaving: Continue is lit")
	press("Load a saved game")
	await wait(1.0)
	await shot("campaign_load_window", "The load window with the chapter's saves")
	await _load_named()
	await wait(2.5)
	await shot("campaign_loaded", "The chapter loaded back")
	note("loaded: campaign %s chapter %s day %s" % [Campaign.active(main.gs) if main.gs != null else false, main.gs.data.get("campaign", {}).get("chapter", "?") if main.gs != null else "?", main.gs.data["day"] if main.gs != null else "?"])


# --- Keys on every screen ---------------------------------------------------------

## What is open now, in words.
func _state() -> String:
	var parts: Array = []
	if main.gs != null:
		parts.append("day %d p%d" % [int(main.gs.data["day"]), main.gs.current_index()])
	parts.append("modal %d busy %s" % [main.modal_count, main.busy])
	if main.town_window != null:
		parts.append("town")
	if main.hero_window != null:
		parts.append("hero")
	if main._codex != null:
		parts.append("codex")
	if settings_open():
		parts.append("settings")
	if Hints.showing():
		parts.append("hint")
	if root.mode != Window.MODE_WINDOWED:
		parts.append("fullscreen")
	for c in main.overlay.get_children():
		if c is TacticalScene:
			parts.append("battlefield")
		elif c is BattleScene:
			parts.append("battle_scene")
	for b in buttons(null, []):
		var t := String(b.get("text"))
		if t.begins_with("Close  [Esc]") or t.begins_with("Save as a new") or t == "Begin turn":
			parts.append("[%s]" % t)
	for c in root.get_children():
		if c is CanvasLayer:
			for w in c.get_children():
				if w is Control:
					for s in w.find_children("*", "Spellbook", true, false):
						parts.append("spellbook")
	var spells := root.find_children("*", "Spellbook", true, false)
	if not spells.is_empty():
		parts.append("spellbook")
	if root.find_children("*", "SaveWindow", true, false).size() > 0:
		parts.append("savewindow")
	return ", ".join(parts)


## Presses each key on the screen on show and notes what it did; closes what it opened.
## Presses each key on `screen` and notes what it changed. `reopen` puts the screen back
## when a key closed it (B closes the spellbook, Escape the hero screen), so every key is
## tried on the screen its line names.
func _key_round(screen: String, keys: Array, reopen := Callable()) -> void:
	for k in keys:
		var before := _state()
		var hero_pos = gs().heroes_of(gs().current_index())[0]["pos"] if gs() != null and not gs().heroes_of(gs().current_index()).is_empty() else null
		var quick := SaveSlots.list().filter(func(i): return i["id"] == "quick")
		var quick_at = quick[0].get("saved_at", 0) if not quick.is_empty() else 0
		await key(k)
		await wait(0.7)
		var after := _state()
		var quick2 := SaveSlots.list().filter(func(i): return i["id"] == "quick")
		var saved: bool = not quick2.is_empty() and quick2[0].get("saved_at", 0) != quick_at
		var moved: bool = gs() != null and hero_pos != null and not gs().heroes_of(gs().current_index()).is_empty() and gs().heroes_of(gs().current_index())[0]["pos"] != hero_pos
		note("KEY %s on %s: %s  ->  %s%s%s" % [OS.get_keycode_string(k), screen, before, after, "  (quick saved)" if saved else "", "  (hero moved!)" if moved else ""])
		if after != before or saved:
			await shot("keys_%s_%s" % [screen, OS.get_keycode_string(k).to_lower()], "%s pressed on %s" % [OS.get_keycode_string(k), screen])
		# Put back what the key changed, so the next key meets the same screen.
		if root.mode != Window.MODE_WINDOWED:
			await key(KEY_F11)
			await wait(0.6)
		if settings_open() and not before.contains("settings"):
			audio().call("close_settings")
			await wait(0.4)
		if main._codex != null and not before.contains("codex"):
			main._codex.closed.emit()
			await wait(0.4)
		if root.find_children("*", "Spellbook", true, false).size() > 0 and not before.contains("spellbook"):
			for s in root.find_children("*", "Spellbook", true, false):
				s.closed.emit()
			await wait(0.4)
		if main.town_window != null and not before.contains("town"):
			main._close_town()
			await wait(0.4)
		if main.hero_window != null and not before.contains("hero"):
			main._close_hero()
			await wait(0.4)
		if Hints.showing() and not before.contains("hint"):
			Hints.clear()
		if reopen.is_valid() and _state() != before:
			reopen.call()
			await wait(1.2)
			Hints.clear()
			note("  %s opened again: %s" % [screen, _state()])


const SCREEN_KEYS := [KEY_B, KEY_F1, KEY_F5, KEY_F10, KEY_F11, KEY_ESCAPE]
const MAP_KEYS := [KEY_E, KEY_T, KEY_TAB, KEY_SPACE, KEY_H]


func _keys() -> void:
	# The title.
	await _key_round("title", SCREEN_KEYS)
	await _start({"map": "ember_reach", "seats": [
		{"name": "Red", "faction": "Space", "who": "Human"},
		{"faction": "Orks", "who": "Computer: Normal"}]})
	Hints.clear()
	var g := gs()
	var h: Dictionary = g.heroes_of(0)[0]
	main._select_hero(h["id"], true)
	# Plan a path, so that Space would march if it reached the map.
	for c in g.reachable(h):
		if not g._is_stop(c) and c != h["pos"]:
			main._on_hex_clicked(c)
			break
	await wait(0.4)
	await _key_round("map", SCREEN_KEYS)
	# Under each window: the window's keys, then the map's keys.
	var windows := {
		"town": func(): main._open_first_town(),
		"hero": func(): main._open_hero(h["id"]),
		"spellbook": func(): main.open_spellbook(h["id"]),
		"codex": func(): main.open_codex(),
		"settings": func(): audio().call("open_settings"),
		"savewindow": func(): main._on_save(),
		"loadwindow": func(): main._on_load(),
		"dialog": func(): main.dialog("A message", "Nothing much.", ["Continue"]),
	}
	for wname in windows:
		Hints.clear()
		windows[wname].call()
		await wait(1.2)
		Hints.clear()
		await shot("keys_open_" + wname, wname + " open")
		await _key_round(wname, MAP_KEYS + SCREEN_KEYS, windows[wname])
		# Close it if the keys did not.
		for i in 4:
			if main.modal_count == 0 and main.town_window == null and not settings_open():
				break
			if settings_open():
				audio().call("close_settings")
			press("Continue", null, true)
			press("Close", null, true)
			press("Leave", null, true)
			press("Back to the", null, true)
			await key(KEY_ESCAPE)
			await wait(0.5)
		note("after %s: %s" % [wname, _state()])
	# The battlefield.
	var lair := nearest_object(h["pos"], ["lair"], func(o): return not o.get("cleared", false) and not o.get("guards", []).is_empty())
	h["army"] = [{"unit": "terminators", "count": 10}, {"unit": "intercessors", "count": 20}]
	stage_beside(h, lair["pos"])
	main._select_hero(h["id"], true)
	await wait(0.4)
	main._on_hex_clicked(lair["pos"])
	main._on_hex_clicked(lair["pos"])
	await until(func(): return has_button("Attack!"), 8.0)
	await _key_round("battle_confirm", [KEY_B, KEY_F1, KEY_F5, KEY_F10, KEY_ESCAPE])
	if not has_button("Attack!"):
		# Escape at the question withdraws (play-test F03): ask again.
		note("Escape at the attack question withdrew")
		main._on_hex_clicked(lair["pos"])
		main._on_hex_clicked(lair["pos"])
		await until(func(): return has_button("Attack!"), 8.0)
	press("Attack!")
	await until(func(): return has_button("Retreat") and not has_button("Finish now"), 30.0)
	Hints.clear()
	await shot("keys_open_battlefield", "battlefield open")
	await _key_round("battlefield", [KEY_B, KEY_F1, KEY_F5, KEY_F10, KEY_F11, KEY_E, KEY_T, KEY_H, KEY_TAB])
	await key(KEY_A)
	await until(func(): return has_button("Continue  [Space]"), 120.0)
	await _key_round("battle_end", [KEY_B, KEY_F1, KEY_F5, KEY_F10])
	await key(KEY_SPACE)
	await wait(1.5)
	await _key_round("battle_report", [KEY_B, KEY_F1, KEY_F5, KEY_E, KEY_ESCAPE])
	await dismiss(["Continue", "OK", "Got it"], 6)
	# The handover card.
	await key(KEY_E)
	await until(func(): return has_button("Begin turn") or (not main.busy and gs().current_index() == 0), 60.0)
	if has_button("Begin turn"):
		await _key_round("handover", [KEY_B, KEY_F1, KEY_F5, KEY_F10, KEY_E, KEY_T, KEY_ESCAPE])
