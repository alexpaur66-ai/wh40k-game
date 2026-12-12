extends "res://tools/dev/playtest_kit.gd"
## The first-look tour (next steps N1) as a new player takes it, a still at every step.
## Parts: title, setup, map, place, town, battle, retreat, levelup, keys, saves, hard, campaign.
##   XDG_DATA_HOME=/tmp/pt_tour xvfb-run -a -s "-screen 0 1600x900x24" godot --path . --rendering-driver opengl3 \
##     --resolution 1600x900 -s res://tools/dev/playtest_tour.gd -- out=/tmp/pt tag=1600


func run() -> void:
	await wait(3.0)   # the title rises, the menu slides in, the new-game window fades in
	await shot("title", "The title screen as the game opens")
	if want("title"):
		await _title()
	if want("setup"):
		await _setup()
	await _four_spires()
	if want("map"):
		await _map()
	if want("place") or want("town") or want("battle"):
		await _ember_reach_game()
	if want("place"):
		await _place()
	if want("town"):
		await _town()
	if want("battle"):
		await _battle()
	if want("levelup"):
		await _levelup()
	if want("keys"):
		await _keys()
	if want("saves"):
		await _saves()
	if want("hard"):
		await _hard()
	if want("campaign"):
		await _campaign()


func _title() -> void:
	note("title buttons: " + ", ".join(button_texts()))
	press("Codex")
	await wait(1.0)
	await shot("title_codex", "The codex opened from the title (no game yet)")
	await key(KEY_ESCAPE)
	await wait(0.5)
	press("Settings")
	await wait(1.0)
	await shot("title_settings", "Settings from the title")
	await key(KEY_ESCAPE)
	await wait(0.5)
	if settings_open():
		find("Escape does not close the settings panel opened from the title")
		audio().call("close_settings")
	press("Skirmish")
	await wait(1.0)
	await shot("title_skirmish", "Skirmish: a quick battle")
	await key(KEY_ESCAPE)
	await wait(0.5)
	if has_button("Warzone"):
		note("Escape left the skirmish window open")
		press("Back")
		press("Close")
		await wait(0.5)
	# A click where "Begin the Crusade" lies, while the campaign window is open over it.
	var begin_at: Vector2 = button("Begin the Crusade").get_global_rect().get_center()
	press("The campaign")
	await wait(1.5)
	await shot("title_campaign", "The campaign's first window")
	await click_at(begin_at)
	await wait(1.0)
	if main.gs != null:
		find("A click beside the campaign window reaches 'Begin the Crusade' under it and starts a game")
		await shot("campaign_click_through", "A click beside the campaign window started a skirmish game behind it")
		main.gs = null
		main.show_setup()
		await wait(2.0)
	await key(KEY_ESCAPE)
	await wait(0.5)
	if has_button("Begin the campaign"):
		note("Escape left the campaign window open")
		press("Back")
		await wait(1.0)
	note("after the campaign window: " + ", ".join(button_texts()).left(200))


func _setup() -> void:
	for id in GameData.SKIRMISH_MAPS:
		pick_map(id)
		await wait(0.6)
		await shot("setup_" + id, "The new-game window with %s" % id)


func _four_spires() -> void:
	# The tour's own game: The Four Spires, seats 3 and 4 to the computer, 1 and 2 a team of people.
	await new_game({"map": "four_spires", "seats": [
		{"name": "Red", "faction": "Adepta", "team": "Team 1"},
		{"name": "Blue", "faction": "Space", "team": "Team 1"},
		{"who": "Computer: Normal", "faction": "Orks", "team": "Team 2"},
		{"who": "Computer: Normal", "faction": "Chaos", "team": "Team 2"}]})
	await wait(0.5)
	await shot("setup_four_spires_teams", "Four Spires: two people on Team 1, two computers on Team 2")
	press("Begin the Crusade")
	await wait(1.5)
	await shot("handover", "The handover card before the first turn")
	press("Begin turn")
	await wait(2.5)
	await shot("map_first", "The world map at the first turn (hint card shown?)")


func _map() -> void:
	var g := gs()
	await dismiss(["Got it"], 2)
	await wait(0.5)
	await shot("map_clean", "The map with the hint put away")
	# The camera across the map: WASD as a person does.
	var ev := InputEventKey.new()
	ev.keycode = KEY_D
	ev.physical_keycode = KEY_D
	ev.pressed = true
	Input.parse_input_event(ev)
	await wait(1.2)
	ev = ev.duplicate()
	ev.pressed = false
	Input.parse_input_event(ev)
	await wait(0.8)
	await shot("map_panned", "After holding D a second: the land out of sight")
	var h: Dictionary = g.heroes_of(g.current_index())[0]
	main.show_place(h["pos"])
	await wait(0.8)
	# Hover a lair and a site: the cursor and the side text.
	for o in g.data["objects"]:
		var kind := String(GameData.object_def(o["type"])["kind"])
		if kind == "lair" and g.current_player()["explored"].has(o["pos"]):
			main._on_hex_hovered(o["pos"])
			await wait(0.3)
			await shot("map_hover_lair", "Hovering a lair the hero can see")
			break


## A second game for the rest of the tour: The Ember Reach (the map with the eight new
## places), a person against a Hard computer.
func _ember_reach_game() -> void:
	if main.gs != null:
		press_tip("Main menu")
		await wait(0.8)
		press("Leave")
		await wait(2.5)
	await new_game({"map": "ember_reach", "seats": [
		{"name": "Red", "faction": "Adepta", "who": "Human"},
		{"faction": "Orks", "who": "Computer: Hard"}]})
	await wait(0.3)
	await shot("setup_vs_hard", "The Ember Reach against a Hard computer")
	press("Begin the Crusade")
	await wait(1.5)
	if has_button("Begin turn"):
		press("Begin turn")
	await wait(2.0)
	await dismiss(["Got it"], 2)
	await wait(0.4)
	await shot("er_map", "The Ember Reach, first turn")


func _place() -> void:
	var g := gs()
	var h: Dictionary = g.heroes_of(0)[0]
	main._select_hero(h["id"], true)
	var place := nearest_object(h["pos"], ["school", "blessing", "camp", "trade", "watchtower", "font"], func(o): return not GameState.is_guarded(o))
	if place.is_empty():
		find("no unguarded place on The Ember Reach")
		return
	note("place: %s at %s" % [place["type"], place["pos"]])
	stage_beside(h, place["pos"])
	main._select_hero(h["id"], true)
	await wait(0.5)
	main._on_hex_hovered(place["pos"])
	await shot("place_hover", "Hovering %s: what the side text says" % place["type"])
	await click_cell(place["pos"], false)
	await wait(0.4)
	await shot("place_path", "First click: the path to the place")
	await click_cell(place["pos"], false)
	await wait(2.5)
	await shot("place_visit", "Second click: the hero walks in and the place speaks")
	note("place texts: " + " | ".join(texts(main.overlay)).left(600))
	# Take what it offers if it offers a choice, else go on.
	var took := false
	for b in buttons(main.overlay, []):
		var t := String(b.get("text"))
		if not b.disabled and t != "" and not t.begins_with("Leave") and not t.begins_with("Continue") and not t.begins_with("Got it") and not t.begins_with("No more"):
			note("place choice pressed: " + t)
			b.pressed.emit()
			took = true
			break
	await wait(1.5)
	await shot("place_after", "After the choice (took one: %s)" % took)
	await dismiss(["Continue", "Leave", "OK", "Got it"], 6)
	await until(func(): return not main.busy and main.modal_count == 0, 8.0)
	await wait(0.5)
	await shot("place_done", "Back on the map after the place")


func _town() -> void:
	var g := gs()
	if g == null:
		await _ember_reach_game()
		g = gs()
	await key(KEY_T)
	await wait(2.5)
	await shot("town", "T: the stronghold")
	await dismiss(["Got it"], 1)
	var tw = main.town_window
	if tw == null:
		find("T did not open the stronghold")
		return
	tw.scene._on_click_for_test("keep")
	await wait(1.0)
	await shot("town_build", "The keep clicked: what can be built")
	var built := ""
	for b in buttons(tw, []):
		var t := String(b.get("text"))
		if not b.disabled and t.begins_with("Build ") and not t.contains("[B]"):
			built = t
			b.pressed.emit()
			break
	note("built: " + built)
	await wait(0.6)
	if has_button("Build it"):
		await shot("town_build_choice", "The dwelling choice")
		press("Build it")
	await wait(0.5)
	await shot("town_rising", "The new building rising (%s)" % built)
	await wait(3.0)
	await shot("town_risen", "The new building stands")
	await key(KEY_R)
	await wait(1.0)
	await shot("town_recruit", "R: recruit")
	await key(KEY_ESCAPE)
	await wait(0.6)
	await key(KEY_ESCAPE)
	await wait(1.0)
	if main.town_window != null:
		note("two Escapes left the stronghold open")
		main._close_town()
		await wait(0.5)
	await shot("town_closed", "Back on the map")


func _battle() -> void:
	var g := gs()
	if g == null:
		await _ember_reach_game()
		g = gs()
	var h: Dictionary = g.heroes_of(0)[0]
	main.battle_time_scale = 2.0
	await dismiss(["Continue", "OK", "Got it"], 4)
	await until(func(): return not main.busy and main.modal_count == 0, 8.0)
	var lair := nearest_object(h["pos"], ["lair"], func(o): return not o.get("cleared", false) and not o.get("guards", []).is_empty())
	note("lair: %s at %s, guards %s" % [lair["type"], lair["pos"], lair.get("guards", [])])
	h["army"] = [{"unit": "battle_sisters", "count": 30}, {"unit": "seraphim", "count": 12}, {"unit": "retributors", "count": 8}]
	stage_beside(h, lair["pos"])
	main._select_hero(h["id"], true)
	await wait(0.5)
	main._on_hex_hovered(lair["pos"])
	await shot("lair_hover", "Hovering a lair: guards and threat")
	await click_cell(lair["pos"], false)
	await click_cell(lair["pos"], false)
	await until(func(): return has_button("Attack!"), 6.0)
	await wait(0.6)
	await shot("battle_confirm", "Attack or withdraw?")
	press("Attack!")
	await until(func(): return main.overlay.get_children().any(func(c): return c is TacticalScene), 10.0)
	await wait(4.0)
	await shot("battlefield_open", "The battlefield as it opens")
	await dismiss(["Got it"], 1)
	await wait(2.0)
	await shot("battlefield_orders", "Waiting for the first order")
	# A person's first moves: hover a few hexes and give two orders by clicking, then let the officers finish.
	var sc: TacticalScene = null
	for c in main.overlay.get_children():
		if c is TacticalScene:
			sc = c
	if sc != null:
		await key(KEY_D)   # defend with the first stack
		await wait(2.0)
		await key(KEY_W)   # wait with the next
		await wait(2.0)
		await shot("battlefield_after_keys", "After D (defend) and W (wait)")
		await key(KEY_A)   # the officers take over
		await wait(6.0)
		await shot("battlefield_mid", "The officers fight it out")
	await until(func(): return has_button("Continue  [Space]"), 120.0)
	await wait(1.0)
	await shot("battlefield_end", "The battle is won")
	await key(KEY_SPACE)
	await wait(1.5)
	await shot("battle_report", "The report after the battle")
	await dismiss(["Continue", "OK", "Got it"], 6)
	await until(func(): return not main.busy, 20.0)
	await wait(1.0)
	await shot("after_lair", "Back on the map after the lair")
	# A second battle, quit on the battlefield.
	var lair2 := nearest_object(h["pos"], ["lair"], func(o): return not o.get("cleared", false) and o["id"] != lair["id"] and not o.get("guards", []).is_empty())
	if lair2.is_empty():
		find("no second lair for the retreat")
		return
	h["army"] = [{"unit": "battle_sisters", "count": 4}]
	stage_beside(h, lair2["pos"])
	main._select_hero(h["id"], true)
	await wait(0.4)
	await click_cell(lair2["pos"], false)
	await click_cell(lair2["pos"], false)
	await until(func(): return has_button("Attack!"), 6.0)
	await shot("retreat_confirm", "A lair too strong: the threat word")
	press("Attack!")
	await until(func(): return main.overlay.get_children().any(func(c): return c is TacticalScene), 10.0)
	await wait(3.0)
	await until(func(): return has_button("Retreat"), 30.0)
	await shot("retreat_orders", "The Retreat order on the battlefield")
	press("Retreat")
	await wait(0.6)
	await shot("retreat_ask", "Retreat pressed once: it asks again")
	press("Sound retreat!")
	await until(func(): return has_button("Continue  [Space]"), 30.0)
	await wait(1.0)
	await shot("retreat_banner", "The retreat on the battlefield")
	await key(KEY_SPACE)
	await wait(1.5)
	await shot("retreat_report", "After the retreat")
	await dismiss(["Continue", "OK", "Got it"], 6)
	await until(func(): return not main.busy, 20.0)
	await wait(1.0)
	await shot("retreat_home", "The hero home without the army")
	note("hero after the retreat: pos %s army %s alive %s" % [h["pos"], h["army"], h["alive"]])


func _levelup() -> void:
	var g := gs()
	if g == null:
		await _ember_reach_game()
		g = gs()
	var h: Dictionary = g.heroes_of(0)[0]
	if not h["alive"]:
		note("hero fallen before the level-up")
		return
	g.grant_xp(h, 2500)
	var lv := func(): await main._resolve_level_ups(h)
	lv.call()
	await wait(2.5)
	await shot("levelup", "A level gained: the ceremony")
	for i in 20:
		if main.modal_count == 0:
			break
		var all := buttons(main.overlay, []).filter(func(b): return not b.disabled and b.is_visible_in_tree())
		if all.is_empty():
			await wait(0.3)
			continue
		all[0].pressed.emit()
		await wait(1.2)
		if i == 0:
			await shot("levelup_picked", "The skill picked")
	await until(func(): return main.modal_count == 0, 10.0)
	main._select_hero(h["id"], true)
	await wait(0.5)
	await shot("levelup_after", "The hero panel after levelling")
	await key(KEY_B)
	await wait(1.2)
	await shot("spellbook", "B: the spellbook")
	await key(KEY_ESCAPE)
	await wait(0.6)
	await key(KEY_F1)
	await wait(1.2)
	await shot("codex_f1", "F1: the codex during a game")
	await key(KEY_ESCAPE)
	await wait(0.6)
	await key(KEY_H)
	await wait(1.2)
	await shot("hero_screen", "H: the hero screen")
	await key(KEY_ESCAPE)
	await wait(0.6)
	if main.hero_window != null:
		note("Escape does not close the hero screen")
		main._close_hero()
		await wait(0.4)


func _keys() -> void:
	if gs() == null:
		await _ember_reach_game()
	await key(KEY_F10)
	await wait(1.0)
	await shot("settings_f10", "F10: settings over the map")
	press("Screen and pace")
	await wait(0.5)
	await shot("settings_screen", "Settings: screen and pace")
	press("Keys")
	await wait(0.5)
	await shot("settings_keys", "Settings: keys")
	await key(KEY_ESCAPE)
	await wait(0.6)
	if settings_open():
		find("Escape does not close the settings panel over the map")
		audio().call("close_settings")
	await key(KEY_F5)
	await wait(0.4)
	await shot("quick_save", "F5: quick save (the toast)")
	var before := root.size
	await key(KEY_F11)
	await wait(1.5)
	note("F11: window %s -> %s, mode %d" % [before, root.size, root.mode])
	await shot("fullscreen", "F11: full screen")
	await key(KEY_F11)
	await wait(1.5)
	note("F11 again: window %s, mode %d" % [root.size, root.mode])
	await shot("windowed_again", "F11 again: back to a window")


func _saves() -> void:
	if gs() == null:
		await _ember_reach_game()
	var g := gs()
	var day := int(g.data["day"])
	# End the turn: the Hard computer moves, and the person's next turn autosaves.
	await key(KEY_E)
	var spoke := ""
	var t0 := Time.get_ticks_msec()
	var took_banner := false
	while Time.get_ticks_msec() - t0 < 60000:
		if has_button("Begin turn") or (main.gs != null and main.gs.current_index() == 0 and not main.busy):
			break
		if not took_banner and shows("is on the march"):
			await shot("computer_turn", "The Hard computer's turn")
			took_banner = true
		await process_frame
	await wait(0.6)
	await shot("after_computer", "The person's next turn (handover or map)")
	if has_button("Begin turn"):
		press("Begin turn")
		await wait(1.5)
	await dismiss(["Continue", "OK", "Got it"], 6)
	await wait(0.5)
	press_tip("Load a saved game")
	await wait(1.0)
	await shot("load_window", "The load window: autosave and quick save listed")
	note("load window: " + " | ".join(texts(main.overlay)).left(500))
	var autos := SaveSlots.list().filter(func(i): return bool(i.get("auto", false)))
	note("saves: %s" % [SaveSlots.list().map(func(i): return "%s %s" % [i["id"], i.get("label", "")])])
	if autos.is_empty():
		find("no autosave after the person's next turn began")
		await key(KEY_ESCAPE)
		return
	# Load the newest autosave by its row's button.
	var loaded := false
	for b in buttons(null, []):
		if String(b.get("text")).begins_with("Load") and not b.disabled:
			b.pressed.emit()
			loaded = true
			break
	await wait(2.0)
	await shot("loaded", "After loading the autosave")
	if has_button("Begin turn"):
		press("Begin turn")
		await wait(1.5)
	note("loaded=%s day %d -> %d" % [loaded, day, int(main.gs.data["day"]) if main.gs != null else -1])
	await shot("loaded_map", "The loaded game")


func _hard() -> void:
	# Its own game against the Hard computer, also when only=hard leaves the Four Spires open.
	if gs() == null or not gs().data["players"].any(func(p): return String(p.get("ai", "")) == "hard"):
		await _ember_reach_game()
	# Several turns against the Hard computer: every line it speaks is noted.
	var lines := {}
	for turn in 6:
		if main.gs == null or main.gs.is_game_over():
			break
		await dismiss(["Continue", "OK", "Got it"], 4)
		await key(KEY_E)
		var t0 := Time.get_ticks_msec()
		while Time.get_ticks_msec() - t0 < 90000:
			if has_button("Begin turn") or (main.gs != null and main.gs.current_index() == 0 and not main.busy and main.modal_count == 0):
				break
			for t in texts(main.overlay):
				if t.contains(": \"") and not lines.has(t):
					lines[t] = true
					note("computer said: " + t)
					await shot("computer_line", "The computer speaks")
			if has_button("Stand and fight"):
				await shot("hard_attacks", "The computer attacks: stand or retreat")
				press("Stand and fight")
			if has_button("Take command") or has_button("Let the officers"):
				press("Let the officers", null, true)
			await process_frame
		await dismiss(["Begin turn", "Continue", "OK", "Got it", "Skip"], 8)
		await wait(0.5)
	await shot("hard_after", "After six turns against the Hard computer")
	note("computer lines heard: %d" % lines.size())


func _campaign() -> void:
	if main.gs != null:
		press_tip("Main menu")
		await wait(0.8)
		press("Leave")
		await wait(2.5)
	press("The campaign")
	await wait(1.5)
	var opts: Array = []
	for b in buttons(null, []):
		if b is OptionButton and b.get_item_count() > 3 and String(b.get_item_text(0)).begins_with("Chapter"):
			opts.append(b)
	if opts.is_empty():
		find("no Begin at picker")
		return
	var pick: OptionButton = opts[0]
	pick_option(pick, "Chapter Four")
	await wait(0.8)
	await shot("campaign_begin_at", "Begin at: Chapter Four")
	press("Begin the campaign")
	await wait(2.5)
	await shot("campaign_card", "The chapter's first card")
	for i in 12:
		if has_button("Begin turn"):
			break
		await dismiss(["Continue", "Read on", "Begin", "OK", "Next", "Got it"], 1)
		await wait(1.2)
		await shot("campaign_card_%d" % i, "Campaign card")
	press("Begin turn")
	await wait(2.0)
	await dismiss(["Continue", "OK", "Got it"], 6)
	await shot("campaign_map", "The chapter's map")
	await key(KEY_B)
	await wait(1.0)
	await shot("campaign_spellbook", "B in the chapter: the hero's spellbook")
	await key(KEY_ESCAPE)
	await wait(0.5)
	await key(KEY_F1)
	await wait(1.0)
	await shot("campaign_codex", "F1 in the chapter")
	await key(KEY_ESCAPE)
	await wait(0.5)
	press_tip("Save the game")
	await wait(1.0)
	await shot("campaign_save", "The save window in a chapter")
	await key(KEY_ESCAPE)
	await wait(0.5)
