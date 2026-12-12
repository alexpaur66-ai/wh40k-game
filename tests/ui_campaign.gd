extends RefCounted
## The campaign's part of the UI smoke test: set-up screen, chapter card, story cards,
## the side panel, the chronicle, a completed objective, the end of a chapter, the next
## chapter with the heroes carried over, leaving and continuing, the second chapter's
## dark days, the third chapter's Sanctorum taken and the other player warned, the fourth
## chapter's Great Forge taken and the Chained One's attack played when the next turn
## begins, the fifth chapter's long cards told in pages, its stair lost and then taken and
## the Ancient in the army, the sixth chapter's storm at its three depths, its Spire held
## through the Black Hour, a campaign that waits for a chapter the build does not have and
## carries on in a build that has it, the seventh chapter with no objective and no level
## cap, its eighth day, and the two endings that close the campaign. Then the campaign
## against the computer (_play_alone): a side given to the computer on the set-up screen,
## its turn on the open map, leaving and continuing while it moves, a chapter in which it
## moves first and which it wins on its own turn, and the one ending that closes that
## campaign.
## Run by tests/ui_smoke.gd as its last part; `t` is that script, which has the helpers.

var t
var main: Node
var _errors := ErrorCounter.new()
var _all_chapters: Array = []   # every chapter the game has; the run begins with the first six


## Counts script errors so the run fails on them (Godot only prints them).
class ErrorCounter:
	extends Logger
	var count := 0

	func _log_error(_function: String, _file: String, _line: int, _code: String, _rationale: String, _editor_notify: bool, error_type: int, _script_backtraces: Array[ScriptBacktrace]) -> void:
		if error_type == ERROR_TYPE_SCRIPT:
			count += 1


func run(smoke) -> void:
	t = smoke
	main = t.main
	OS.add_logger(_errors)
	var real_path := Campaign.save_path
	var real_chapters: Array = Campaign.data["chapters"].duplicate()
	var real_total: int = Campaign.data["chapters_total"]
	_all_chapters = real_chapters
	Campaign.save_path = "user://test_campaign_ui.tres"
	_remove_save()
	# The run begins as a build that has only the first six chapters, so that the sixth ends
	# with "To be continued". The seventh is put back when the campaign is continued.
	var chapters: Array = Campaign.data["chapters"]
	chapters.resize(6)
	var done = await _play()
	t._check(done == true, "the campaign part ran to its end")
	Campaign.data["chapters"] = real_chapters
	Campaign.data["chapters_total"] = real_total
	_remove_save()
	var alone = await _play_alone()
	t._check(alone == true, "the campaign against the computer ran to its end")
	_remove_save()
	var later = await _begin_later()
	t._check(later == true, "the campaign begun at a later chapter ran to its end")
	_remove_save()
	var films = await _openings()
	t._check(films == true, "the chapter openings part ran to its end")
	t._check(_errors.count == 0, "no script errors in the campaign part (%d)" % _errors.count)
	_remove_save()
	Campaign.save_path = real_path
	OS.remove_logger(_errors)


func _remove_save() -> void:
	if FileAccess.file_exists(Campaign.save_path):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(Campaign.save_path))


func _play() -> bool:
	# Back to the title screen from whatever the smoke test left open.
	if main.gs != null:
		main._on_main_menu()
		await t._frames(3)
		t._check(t._press("Leave"), "leave the game the smoke test played")
		await t._frames(5)
	var title_layers: int = main.overlay.get_child_count()

	# --- The set-up screen ---
	t._check(t._press("The campaign"), "the title menu offers the campaign")
	await t._frames(5)
	var screen := _screen()
	t._check(screen != null, "the campaign screen opens")
	t._check(not t._has_button("Continue the campaign"), "nothing to continue before a campaign was started")
	screen._rows[1]["faction"].select(1)
	screen._rows[1]["faction"].item_selected.emit(1)
	await t._frames(2)
	t._check(not t._has_button("Begin the campaign") and t._find_label(screen, "two different factions"), "the same faction twice is refused, with the reason")
	screen._rows[1]["faction"].select(3)
	screen._rows[1]["faction"].item_selected.emit(3)
	screen._rows[0]["name"].text = "Red"
	screen._rows[1]["name"].text = "Blue"
	await t._frames(2)
	await t._shot_as("campaign_setup")
	t._check(t._press("Begin the campaign"), "the campaign begins")
	await t._frames(5)

	# --- Chapter card, handover, opening ---
	t._check(t._find_label(main, "Chapter One: Landfall") and t._has_button("Begin the chapter"), "the chapter card is shown to both players")
	t._check(_find_rich(main, "Story objective"), "the chapter card states the objective")
	var packs_stay := Campaign.carried_keys().has("artifacts") and not Campaign.carried_keys().has("pack")
	t._check(_find_rich(main, "leaves the pack behind") == packs_stay, "and warns that the pack stays behind, where the campaign's rule has it so")
	t._check(_find_rich(main, "one guard holds a relic for the hero who beats it") or _find_rich(main, "guards hold a relic for the hero who beats them"), "and says which guards on each side hold a relic")
	await t._shot_as("campaign_chapter_card")
	t._press("Begin the chapter")
	await t._frames(5)
	var gs: GameState = main.gs
	t._check(gs != null and Campaign.active(gs), "a campaign game is running")
	var c: Dictionary = gs.data["campaign"]
	t._check(t._press("Begin turn"), "the first handover")
	await t._frames(5)
	t._check(_find_rich(main, "Record of the Librarius") and _find_rich(main, "Heretic Astartes"), "the first player reads their own opening, with the paragraph about this enemy")
	t._check(not main.map_view.visible, "the map stays hidden while the story card is up")
	await t._shot_as("campaign_opening")
	t._check(await _continue(), "the opening closes")
	await t._frames(5)
	t._check(main.map_view.visible and main.modal_count == 0, "then the map opens")
	t._check(FileAccess.file_exists(Campaign.save_path), "the campaign saved itself when the turn began")
	t._check(t._find_label(main, "Hold the pilgrim road. You hold 0 of 3.") and t._has_button("Chronicle"), "the side panel shows the chapter's objective")
	await t._shot_as("campaign_map")
	var camera_before: Vector2 = main.camera.position
	t._check(t._press("Kneeling Stone") and main.camera.position.distance_to(camera_before) > 200.0, "a click on one of the objective's places shows it on the map")
	await t._frames(20)
	await t._shot_as("campaign_far_shrine")

	# --- A named site tells its line; the chronicle keeps it ---
	var varn: Dictionary = gs.hero_by_id(int(c["hero_ids"][0]))
	t._check(varn["name"] == "Captain Cassius Varn", "the campaign hero has his story name")
	var gate: Dictionary = gs.data["objects"].filter(func(o): return o["type"] == "pilgrims_gate")[0]
	_stand_next_to(gs, varn, gate["pos"])
	main._select_hero(varn["id"], true)
	main._move_selected([gate["pos"]])
	await _message_up()
	t._check(t._find_label(main, "Pilgrim's Gate") and await _continue(), "the shrine is captured")
	await t._frames(5)
	t._check(_find_rich(main, "HERE THE ROAD BEGINS"), "the shrine's inscription is shown")
	await t._shot_as("campaign_site")
	await _continue()
	await t._until(func(): return not main.busy, 120)
	t._check(t._find_label(main, "You hold 1 of 3."), "the side panel counts the shrine")
	t._check(t._press("Chronicle"), "the chronicle opens")
	await t._frames(5)
	t._check(_find_rich(main, "Record of the Librarius") and _find_rich(main, "HERE THE ROAD BEGINS"), "the chronicle holds what this player has read")
	await t._shot_as("campaign_chronicle")
	t._press("Close")
	await t._frames(3)

	# --- A guard that holds a relic: the map marks it and the hover line says what it holds ---
	var bands: Array = gs.data["objects"].filter(func(o): return o["type"] == "choir_band" and o.has("artifact"))
	t._check(bands.size() == 2, "the Choir band at each end of the Candle Mile holds a relic")
	if bands.size() == 2:
		var home: Vector2i = gs.towns_of(0)[0]["pos"]
		bands.sort_custom(func(a, b): return Hex.distance(a["pos"], home) < Hex.distance(b["pos"], home))
		var band: Dictionary = bands[0]
		var stood: Vector2i = varn["pos"]
		_stand_next_to(gs, varn, band["pos"])
		gs.update_explored(0)
		main._select_hero(varn["id"], true)
		main._on_hex_hovered(band["pos"])
		await t._frames(20)
		t._check(String(main._describe(band["pos"])).contains("They hold a common relic."), "the hover line of a guard that holds a relic says so (%s)" % main._describe(band["pos"]))
		await t._shot_as("campaign_relic_guard")
		varn["pos"] = stood
		gs.update_explored(0)
		main._select_hero(varn["id"], true)
		await t._frames(3)

	# --- The other player's turn, then the objective is completed ---
	for o in gs.data["objects"]:
		if Campaign.chapter_def(c)["objective"]["sites"].has(o["type"]):
			o["owner"] = 0
	main._end_turn()
	await t._frames(5)
	t._press("Begin turn")
	await t._frames(5)
	t._check(_find_rich(main, "I promised my lord") and not _find_rich(main, "Record of the Librarius"), "the second player reads their own opening, not the first player's")
	await t._shot_as("campaign_opening_2")
	await _continue()
	await t._frames(5)
	main._end_turn()
	await t._frames(5)
	t._press("Begin turn")
	await t._frames(5)
	t._check(t._find_label(main, "Hold the pilgrim road") and _find_rich(main, "Legend gained: The Ash-walker's Itinerary"), "holding the road through the enemy's turn wins the Legend")
	await t._shot_as("campaign_objective")
	await _continue()
	await t._frames(5)
	t._check(c["objective"]["done"] and t._find_label(main, "The Ash-walker's Itinerary"), "the side panel shows the Legend")
	t._check(HeroStats.compute(varn)["move"] == int(GameData.world["hero_move"]) + 2, "and the hero has its effect")
	await t._shot_as("campaign_legend")

	# --- The chapter is won; the next one begins with the heroes carried over ---
	varn["level"] = 4
	varn["xp"] = HeroStats.xp_for_level(4)
	await _take_last_stronghold(gs, 0)
	t._check(t._find_label(main, "Chapter One: Landfall") and _find_rich(main, "has taken the enemy's last stronghold"), "the chapter's result is shown")
	t._check(_find_rich(main, "Next: Chapter Two") and _find_rich(main, CampaignUI.carry_text()), "and names the next chapter, and what both heroes take into it")
	var carry_rule = Campaign.data.get("carry", {})
	var carry_lines := {}
	for setting in [{"powers": true, "relics": "worn"}, {"powers": true, "relics": "all"}, {"powers": true, "relics": "none"}, {}]:
		Campaign.data["carry"] = setting
		carry_lines[str(setting)] = CampaignUI.carry_text()
	Campaign.data["carry"] = carry_rule
	t._check(carry_lines.values() == [
		"Both heroes keep their level, skills, powers, the relics they wear and Legends. Armies, resources and the relics in the pack are left behind.",
		"Both heroes keep their level, skills, powers, relics and Legends. Armies and resources are left behind.",
		"Both heroes keep their level, skills, powers and Legends. Armies, resources and relics are left behind.",
		"Both heroes keep their level, skills and Legends. Armies, resources, learned powers and relics are left behind.",
	], "that sentence follows the campaign's rule, whichever way it is set (%s)" % str(carry_lines.values()))
	await t._shot_as("campaign_chapter_won")
	await _continue()
	await t._until(func(): return t._has_button("Begin the chapter"), 120)
	t._check(main.gs != null and main.gs != gs and int(main.gs.data["campaign"]["chapter"]) == 1, "the next chapter is a new game")
	gs = main.gs
	c = gs.data["campaign"]
	t._check(_find_rich(main, "Special rule: The Vigil") and _find_rich(main, "Face the great congregation"), "the second chapter's card states its objective and its special rule")
	await t._shot_as("campaign_chapter_two")
	t._press("Begin the chapter")
	await t._frames(5)
	t._check(gs.player(0)["faction"] == "chaos" and _find_rich(main, "Blue"), "the other player moves first in the second chapter")
	t._press("Begin turn")
	await t._frames(5)
	while await _continue():
		await t._frames(5)
	t._check(main.map_view.visible and main.modal_count == 0, "the second chapter is being played")
	varn = gs.hero_by_id(int(c["hero_ids"][Campaign.seat_of(c, 0)]))
	t._check(varn["level"] == 4 and varn["name"] == "Captain Cassius Varn" and HeroStats.compute(varn)["move"] == int(GameData.world["hero_move"]) + 2, "the hero comes back with his level and his Legend")

	# --- Leaving and continuing ---
	main._on_main_menu()
	await t._frames(3)
	t._check(_find_rich(main, "saved when this turn began"), "leaving a campaign says what is kept")
	t._press("Leave")
	await t._frames(5)
	t._check(main.gs == null, "back at the title screen")
	t._press("The campaign")
	await t._frames(5)
	t._check(t._press("Continue the campaign"), "the saved campaign can be continued")
	await t._frames(5)
	t._check(main.gs != null and int(main.gs.data["campaign"]["chapter"]) == 1 and int(main.gs.data["day"]) == 1, "it continues in the second chapter")
	gs = main.gs
	c = gs.data["campaign"]
	t._press("Begin turn")
	await t._frames(5)
	t._check(t._find_label(main, Campaign.heading_of(1)), "the cards of the saved turn are shown again")
	while await _continue():
		await t._frames(5)
	t._check(main.map_view.visible and main.modal_count == 0, "and the game carries on")

	# --- The Vigil: every third day of the second chapter is dark ---
	t._check(t._find_label(main, "Face the great congregation. Not yet beaten.") and t._find_label(main, "The Vigil comes in 2 days."), "the side panel shows the objective and announces the Vigil")
	t._check(_on_screen("Chronicle") and _on_screen("Great Congregation"), "and fits the window")
	t._check(main.map_view.modulate == Color.WHITE, "an ordinary day is drawn in full light")
	await t._shot_as("campaign_chapter_two_map")
	for _i in 3:
		await _next_turn()
		while await _continue():
			await t._frames(5)
	t._check(int(gs.data["day"]) == 2 and gs.current_index() == 1 and t._find_label(main, "The Vigil comes tomorrow."), "the day before, the side panel says so")
	await _next_turn()
	t._check(int(gs.data["day"]) == 3 and _find_rich(main, "The noon went black"), "on the third day the Vigil is told, in the player's own voice")
	await t._shot_as("campaign_vigil_card")
	await _continue()
	await t._frames(5)
	var vorkan: Dictionary = gs.hero_by_id(int(c["hero_ids"][0]))
	t._check(t._find_label(main, "The Vigil is today: heroes move 6 less and see 2 less.") and vorkan["move_left"] == int(GameData.world["hero_move"]) - 6, "the side panel says what the Vigil does, and the hero is slowed")
	t._check(main.map_view.modulate == CampaignUI.DARK_TINT, "and the map is drawn dark")
	await t._shot_as("campaign_vigil")
	await _next_turn()
	t._check(_find_rich(main, "Noon: full dark") and not _find_rich(main, "The noon went black"), "the other player reads their own Vigil")
	await _continue()
	await t._frames(5)
	t._check(main.map_view.modulate == CampaignUI.DARK_TINT, "the Vigil lies on both turns of the day")
	await _next_turn()
	while await _continue():
		await t._frames(5)
	t._check(int(gs.data["day"]) == 4 and main.map_view.modulate == Color.WHITE and t._find_label(main, "The Vigil comes in 2 days."), "the next day is light again")

	# --- The third chapter: a place to take and to hold ---
	await _take_last_stronghold(gs, 0)
	t._check(_find_rich(main, "Next: Chapter Three"), "the second chapter's result names the third")
	await _continue()
	await t._until(func(): return t._has_button("Begin the chapter"), 120)
	gs = main.gs
	c = gs.data["campaign"]
	t._check(int(c["chapter"]) == 2 and _find_rich(main, "Hold the Sanctorum") and not _find_rich(main, "Special rule"), "the third chapter's card states its objective, and no special rule")
	await t._shot_as("campaign_chapter_three")
	t._press("Begin the chapter")
	await t._frames(5)
	t._check(gs.player(0)["faction"] == "space_marines", "the first player moves first again in the third chapter")
	t._press("Begin turn")
	await t._frames(5)
	while await _continue():
		await t._frames(5)
	t._check(t._find_label(main, "Hold the Sanctorum. You do not hold it. Turns held: 0 of 3."), "the side panel shows the objective and the turns held")
	t._check(_on_screen("Chronicle") and _on_screen("Sanctorum"), "and fits the window, long chapter title and all")
	t._check(t._find_label(main, "The Ash-walker's Itinerary") and t._find_label(main, "The Verse of the Hundred"), "and both Legends won so far")
	varn = gs.hero_by_id(int(c["hero_ids"][0]))
	var shrine: Dictionary = gs.data["objects"].filter(func(o): return o["type"] == "sanctorum")[0]
	_stand_next_to(gs, varn, shrine["pos"])
	main._select_hero(varn["id"], true)
	main._move_selected([shrine["pos"]])
	await _message_up()
	t._check(t._find_label(main, "Sanctorum") and await _continue(), "the Sanctorum is captured")
	await t._frames(5)
	t._check(_find_rich(main, "to be given to the Captain who comes"), "what the player finds there is told in their own voice")
	await t._shot_as("campaign_sanctorum_taken")
	await _continue()
	await t._until(func(): return not main.busy, 120)
	t._check(t._find_label(main, "Hold the Sanctorum. You hold it. Turns held: 0 of 3."), "the side panel says who holds it")
	t._check(t._press("Sanctorum"), "its button shows the Sanctorum on the map")
	await t._frames(20)
	await t._shot_as("campaign_sanctorum_held")
	await _next_turn()
	t._check(_find_rich(main, "I have nobody left to tell") or _find_rich(main, "Tonight I told my lord"), "the other player reads their own opening first")
	await _continue()
	await t._frames(5)
	t._check(t._find_label(main, "They are inside") and _find_rich(main, "Red completes the story objective in 3 turns, unless you take it back."), "then they are told that the Sanctorum is taken, and how long they have")
	await t._shot_as("campaign_enemy_inside")
	await _continue()
	await t._frames(5)
	t._check(t._find_label(main, "Hold the Sanctorum. You do not hold it. Turns held: 0 of 3. Red holds it and completes the objective in 3 turns."), "and their side panel keeps the clock")
	await t._shot_as("campaign_sanctorum_clock")

	# --- The fourth chapter: the Great Forge, and what is chained in it ---
	await _take_last_stronghold(gs, 0)
	t._check(_find_rich(main, "Next: Chapter Four"), "the third chapter's result names the fourth")
	await _continue()
	await t._until(func(): return t._has_button("Begin the chapter"), 120)
	gs = main.gs
	c = gs.data["campaign"]
	t._check(int(c["chapter"]) == 3 and _find_rich(main, "Light the Great Forge") and _find_rich(main, "Special rule: The Chained One"), "the fourth chapter's card states its objective and its special rule")
	await t._shot_as("campaign_chapter_four")
	t._press("Begin the chapter")
	await t._frames(5)
	t._check(gs.player(0)["faction"] == "chaos", "the other player moves first in the fourth chapter")
	t._press("Begin turn")
	await t._frames(5)
	while await _continue():
		await t._frames(5)
	vorkan = gs.hero_by_id(int(c["hero_ids"][0]))
	t._check(t._find_label(main, "Light the Great Forge. You do not hold it.") and t._find_label(main, "The Chained One waits in the Great Forge. For %s, your officers call the fight: " % vorkan["name"]),
		"the side panel shows the objective, and rates the selected hero against the Chained One")
	t._check(_on_screen("Chronicle") and _on_screen("Great Forge"), "and fits the window")
	await t._shot_as("campaign_chapter_four_map")
	# At the chapter's level cap, so that the fight brings no level-up to choose, and with
	# an army that destroys the Chained One for certain.
	vorkan["level"] = 15
	vorkan["xp"] = HeroStats.xp_for_level(16) - 1
	vorkan["army"] = [{"unit": "chaos_marines", "count": 300}, {"unit": "possessed", "count": 60}, {"unit": "helbrute", "count": 20}]
	var forge: Dictionary = gs.data["objects"].filter(func(o): return o["type"] == "great_forge")[0]
	_stand_next_to(gs, vorkan, forge["pos"])
	main._select_hero(vorkan["id"], true)
	main._move_selected([forge["pos"]])
	await _message_up()
	t._check(_find_rich(main, "raises your banner over the Great Forge") and await _continue(), "the Great Forge is captured")
	await t._frames(5)
	t._check(_find_rich(main, "three words long"), "what the player finds there is told in their own voice")
	await t._shot_as("campaign_forge_taken")
	await _continue()
	await t._frames(5)
	t._check(t._find_label(main, "The Chained One") and _find_rich(main, "The Chained One wakes. When your next turn begins it attacks %s at the Great Forge." % vorkan["name"]), "then the player is told that the Chained One wakes and whom it attacks")
	await t._shot_as("campaign_chained_one_wakes")
	await _continue()
	await t._until(func(): return not main.busy, 120)
	t._check(t._find_label(main, "Light the Great Forge. You hold it.") and t._find_label(main, "The Chained One attacks %s when your next turn begins. Your officers call the fight: " % vorkan["name"]),
		"the side panel says who holds the Forge, and rates the fight that is coming")
	await t._shot_as("campaign_forge_held")
	await _next_turn()
	t._check(_find_rich(main, "Record of the Librarius") and not _find_rich(main, "three words long"), "the other player reads their own opening first")
	await _continue()
	await t._frames(5)
	t._check(t._find_label(main, "It wakes") and _find_rich(main, "The Chained One attacks Blue when their next turn begins. If they beat it, they complete the story objective, unless you take the place from them first."),
		"then they are told that the Forge is taken, and what happens next")
	await t._shot_as("campaign_it_wakes")
	await _continue()
	await t._frames(5)
	t._check(t._find_label(main, "Light the Great Forge. You do not hold it. Blue holds it.") and t._find_label(main, "The Chained One attacks Blue at the Great Forge when their next turn begins. If they beat it, they complete the story objective."),
		"and their side panel keeps it in view")
	await t._shot_as("campaign_forge_theirs")
	# The Chained One attacks when the turn of the Forge's owner begins: said in a line,
	# played as a battle, and then told by the player's own narrator.
	await _next_turn()
	t._check(_find_rich(main, "The Chained One has come for the Great Forge. It attacks %s." % vorkan["name"]) and t._has_button("To battle"), "when the owner's turn begins, the Chained One's attack is announced")
	t._check(not main.map_view.visible, "before the map is shown")
	await t._shot_as("campaign_chained_one_comes")
	t._press("To battle")
	await t._until(func(): return t._find_label(main, "Round"), 300)
	await t._frames(20)
	await t._shot_as("campaign_chained_one_battle")
	await t._until(func(): return t._has_button("Continue  [Space]"), 6000)
	await t._frames(10)
	await t._shot_as("campaign_chained_one_summary")
	t._check(t._press("Continue  [Space]"), "the fight is played to its casualty summary")
	await t._frames(8)
	t._check(not Campaign.warden_alive(c) and c["objective"]["done"], "the Chained One is destroyed, and with it the objective is done")
	t._check(t._find_label(main, "Light the Great Forge") and _find_rich(main, "It came at the dead hour") and _find_rich(main, "Legend gained: The Tithe of Cinders"), "then the player's narrator tells it, and the Legend is theirs")
	await t._shot_as("campaign_forge_lit")
	await _continue()
	await t._frames(5)
	while await _continue():  # news, only if the Chaos Lord fell in the fight his army won
		await t._frames(5)
	t._check(main.map_view.visible and main.modal_count == 0 and t._find_label(main, "Light the Great Forge. Completed by Blue.") and t._find_label(main, "The Tithe of Cinders") and not t._find_label(main, "The Chained One"),
		"the map opens: the side panel shows the objective done and the Legend, and the Chained One no more")
	var prom: Node = main.find_child("Res_prom", true, false)
	t._check(prom != null and t._find_label(prom, "10") and t._find_label(prom, "+5"), "and the top bar counts the Legend's 2 Promethium a day with the Forge's 3")
	await t._shot_as("campaign_forge_lit_map")
	await _next_turn()
	t._check(_find_rich(main, "destroyed what was chained in it"), "the other player is told that the Forge is lit, in their own voice")
	await t._shot_as("campaign_forge_lost")
	while await _continue():
		await t._frames(5)
	t._check(main.modal_count == 0 and t._find_label(main, "Light the Great Forge. Completed by Blue."), "and their side panel says who did it")

	# --- The fifth chapter: the stair of the Sanctum, and a story too long for one card ---
	await _take_last_stronghold(gs, 0)
	t._check(_find_rich(main, "Next: Chapter Five"), "the fourth chapter's result names the fifth")
	await _continue()
	await t._until(func(): return t._has_button("Begin the chapter"), 120)
	gs = main.gs
	c = gs.data["campaign"]
	t._check(int(c["chapter"]) == 4 and _find_rich(main, "Story objective: Take the stair") and _find_rich(main, "The Ancient") and not _find_rich(main, "Special rule"), "the fifth chapter's card states its objective and its Legend, and no special rule")
	t._check(_on_screen("Begin the chapter"), "and fits the window")
	await t._shot_as("campaign_chapter_five")
	t._press("Begin the chapter")
	await t._frames(5)
	t._check(gs.player(0)["faction"] == "space_marines", "the first player moves first again in the fifth chapter")
	t._press("Begin turn")
	await t._frames(5)
	# The opening is taller than the window: it is told in two pages of one size.
	t._check(t._find_label(main, "Page 1 of 2") and t._has_button("Read on") and not _has_exact("Continue") and not _has_exact("Back"), "a long opening is told in pages: the first offers only to read on")
	t._check(_find_rich(main, "Record of the Librarius") and not _find_rich(main, "The traitors entered the under-hive"), "the first page begins the record, and the end of it is not there yet")
	t._check(_on_screen("Read on") and _dialog_fits(), "the page and its button fit the window")
	var page_size := _dialog_size()
	await t._shot_as("campaign_page_one")
	_press_exact("Read on")
	await t._frames(5)
	t._check(t._find_label(main, "Page 2 of 2") and _has_exact("Continue") and _has_exact("Back") and not t._has_button("Read on"), "the last page offers to continue, or to go back")
	t._check(_find_rich(main, "The traitors entered the under-hive") and not _find_rich(main, "Record of the Librarius"), "and holds the rest of the record")
	t._check(_dialog_fits() and _dialog_size() == page_size, "both pages stand in a dialog of one size (%s, %s)" % [page_size, _dialog_size()])
	await t._shot_as("campaign_page_two")
	_press_exact("Back")
	await t._frames(5)
	t._check(t._find_label(main, "Page 1 of 2") and _find_rich(main, "Record of the Librarius") and not main.map_view.visible, "Back shows the first page again")
	t._check(await _continue(), "reading on to the end closes the card")
	await t._frames(5)
	t._check(main.map_view.visible and main.modal_count == 0, "then the map opens")
	t._check(t._find_label(main, "Take the stair. Not yet beaten.") and _on_screen("Chronicle") and _on_screen("Sanctum Stair"), "the side panel shows the objective, and fits the window")
	await t._shot_as("campaign_chapter_five_map")
	t._check(t._press("Sanctum Stair"), "its button shows the stair on the map")
	await t._frames(20)
	await t._shot_as("campaign_sanctum_stair")
	t._check(t._press("Chronicle"), "the chronicle opens")
	await t._frames(5)
	t._check(_find_rich(main, "Record of the Librarius") and _find_rich(main, "The traitors entered the under-hive"), "the chronicle keeps a paged card whole")
	t._press("Close")
	await t._frames(3)

	# The Captain goes against the stair with his escort, and is thrown back.
	varn = gs.hero_by_id(int(c["hero_ids"][0]))
	varn["level"] = 18
	varn["xp"] = HeroStats.xp_for_level(19) - 1
	var stair: Dictionary = gs.data["objects"].filter(func(o): return o["type"] == "sanctum_stair")[0]
	var guard: String = str(stair["guards"])
	_stand_next_to(gs, varn, stair["pos"])
	main._select_hero(varn["id"], true)
	main._move_selected([stair["pos"]])
	await t._frames(5)
	t._check(t._find_label(main, "Assault the lair?") and t._has_button("Attack!"), "the assault on the stair is previewed")
	await t._shot_as("campaign_stair_preview")
	t._press("Quick battle")   # played battles (decision 0012) have their own tests
	await t._until(func(): return t._find_label(main, "Round"), 300)
	await t._frames(20)
	await t._shot_as("campaign_stair_battle")
	await t._until(func(): return t._has_button("Continue  [Space]"), 6000)
	await t._frames(10)
	t._press("Continue  [Space]")
	await t._frames(8)
	t._check(t._find_label(main, "Defeat") and await _continue(), "the assault fails")
	await t._frames(5)
	t._check(t._find_label(main, "Hero slain") and await _continue(), "and the Captain falls")
	await t._frames(5)
	t._check(t._find_label(main, "The Stair of the Sanctum") and _find_rich(main, "No brother fired on the sarcophagus") and _find_rich(main, "The guard of the Sanctum Stair is whole again."), "his narrator tells the defeat, and what it means")
	await t._shot_as("campaign_thrown_back")
	await _continue()
	await t._until(func(): return not main.busy, 120)
	t._check(not varn["alive"] and str(stair["guards"]) == guard and main.modal_count == 0, "the stair's guard is whole again")

	# He comes back with an army that can take it. The Ancient joins him.
	varn["alive"] = true
	varn["army"] = [{"unit": "tactical_marines", "count": 900}, {"unit": "terminators", "count": 500}, {"unit": "dreadnought", "count": 90}]
	_stand_next_to(gs, varn, stair["pos"])
	main._select_hero(varn["id"], true)
	main._move_selected([stair["pos"]])
	await t._frames(5)
	t._press("Quick battle")
	await t._until(func(): return t._has_button("Continue  [Space]"), 6000)
	await t._frames(10)
	t._press("Continue  [Space]")
	await t._frames(8)
	t._check(t._find_label(main, "Victory!"), "the stair is taken")
	# The report and the spoils (and the news of his fall, if the Ancient's fire found him), then the story.
	for _i in 6:
		if t._find_label(main, "Page 1 of 2"):
			break
		_press_exact("Continue")
		await t._frames(5)
	t._check(c["objective"]["done"] and c["objective"]["by"] == 0 and stair["cleared"], "taking the stair completes the objective")
	t._check(t._find_label(main, "Take the stair") and t._find_label(main, "Page 1 of 2") and _find_rich(main, "The stair of the Sanctum is carried"), "the victory is told in pages, over the map")
	t._check(_on_screen("Read on") and _dialog_fits() and main.map_view.visible, "and the page fits the window")
	await t._shot_as("campaign_stair_taken")
	_press_exact("Read on")
	await t._frames(5)
	t._check(t._find_label(main, "Page 2 of 2") and _find_rich(main, "Legend gained: Brother Ancient Thaddeon.") and _dialog_fits(), "the Legend stands under the last page")
	var fell: bool = not varn["alive"]
	t._check(_find_rich(main, "waits in the garrison of the Fortress Monastery: there is no hero to lead it." if fell else "Brother Ancient Thaddeon has joined the army of Captain Cassius Varn."), "with where the Ancient now stands (the Captain %s)" % ("fell" if fell else "stood"))
	await t._shot_as("campaign_stair_taken_2")
	await _continue()
	await t._until(func(): return not main.busy, 120)
	var keeper: Array = gs.towns_of(0)[0]["garrison"] if fell else varn["army"]
	t._check(keeper.any(func(st): return st["unit"] == "ancient" and int(st["count"]) == 1), "and he is there")
	t._check(main.modal_count == 0 and t._find_label(main, "Take the stair. Completed by Red.") and t._find_label(main, "Brother Ancient Thaddeon"), "the side panel shows the objective done and the Legend")
	await t._shot_as("campaign_ancient_joined")
	await _next_turn()
	t._check(_find_rich(main, "From the grimoire of Ahzrael") and not _find_rich(main, "Record of the Librarius"), "the other player reads their own opening first")
	await t._shot_as("campaign_chapter_five_opening_2")
	await _continue()
	await t._frames(5)
	t._check(t._find_label(main, "Take the stair") and (_find_rich(main, "have taken the stair of the sanctum") or t._has_button("Read on")), "then they are told that the stair is taken, in their own voice")
	await t._shot_as("campaign_stair_lost")
	while await _continue():
		await t._frames(5)
	t._check(main.modal_count == 0 and t._find_label(main, "Take the stair. Completed by Red."), "and their side panel says who did it")
	# Day 3: both sides hear the Ancient's challenge, each in their own telling.
	for _i in 2:
		await _next_turn()
		while await _continue():
			await t._frames(5)
	await _next_turn()
	t._check(int(gs.data["day"]) == 3 and gs.current_index() == 0 and t._find_label(main, "The challenge") and _find_rich(main, "The stair is held. Who comes?"), "on the third day the challenge is told")
	t._check(_find_rich(main, "Word accepted. Present the key.") and _dialog_fits(), "with what the other side answered, on one card that fits the window")
	await t._shot_as("campaign_challenge")
	while await _continue():
		await t._frames(5)
	await _next_turn()
	t._check(t._find_label(main, "The challenge") and _find_rich(main, "Now he knows who is at his door.") and not _find_rich(main, "Record of the Librarius"), "the other player reads their own telling of it")
	await t._shot_as("campaign_challenge_2")
	while await _continue():
		await t._frames(5)

	# --- The sixth chapter: the storm over the pole, and the Spire held through the Black Hour ---
	await _take_last_stronghold(gs, 0)
	t._check(_find_rich(main, "Next: Chapter Six"), "the fifth chapter's result names the sixth")
	await _continue()
	await t._until(func(): return t._has_button("Begin the chapter"), 120)
	gs = main.gs
	c = gs.data["campaign"]
	t._check(int(c["chapter"]) == 5 and _find_rich(main, "Story objective: Hold the Null Spire") and _find_rich(main, "The Null Shard") and _find_rich(main, "Special rule: The Pall"), "the sixth chapter's card states its objective, its Legend and its special rule")
	t._check(_on_screen("Begin the chapter"), "and fits the window")
	await t._shot_as("campaign_chapter_six")
	t._press("Begin the chapter")
	await t._frames(5)
	t._check(gs.player(0)["faction"] == "chaos", "the other player moves first in the sixth chapter")
	t._press("Begin turn")
	await t._frames(5)
	t._check(_find_rich(main, "From the grimoire of Ahzrael") and _find_rich(main, "We have lost the under-hive of Cindrael") and _dialog_fits(), "the first player reads their own opening, which knows how the last chapter ended")
	await t._shot_as("campaign_chapter_six_opening")
	while await _continue():
		await t._frames(5)
	# Day 1: the Pall lies on everybody, a third as dark as it will get.
	vorkan = gs.hero_by_id(int(c["hero_ids"][0]))
	var slowed: int = HeroStats.compute(vorkan)["move"]
	t._check(main.map_view.visible and main.modal_count == 0 and t._find_label(main, "Hold the Null Spire. You do not hold it. The count begins on day 15.") and t._find_label(main, "The Pall: heroes move 3 less and see 1 less. It deepens in 7 days."),
		"the side panel shows the objective, the day from which it is counted, and the storm")
	t._check(_on_screen("Chronicle") and _on_screen("Null Spire") and _side_fits(), "and fits the window, with a hero of a long name and a high level in its list")
	t._check(main.map_view.modulate.is_equal_approx(_storm(1)), "the map is drawn a third of the way into the storm's dark")
	await t._shot_as("campaign_pall_one")
	t._check(t._press("Null Spire"), "its button shows the Spire on the map")
	await t._frames(20)
	await t._shot_as("campaign_pall_one_spire")
	# The Chaos Lord takes the Spire, and the storm lets him be.
	var spire: Dictionary = gs.data["objects"].filter(func(o): return o["type"] == "null_spire")[0]
	_stand_next_to(gs, vorkan, spire["pos"])
	main._select_hero(vorkan["id"], true)
	main._move_selected([spire["pos"]])
	await _message_up()
	t._check(_find_rich(main, "raises your banner over the Null Spire") and await _continue(), "the Null Spire is captured")
	await t._frames(5)
	t._check(t._find_label(main, "The Null Spire") and _find_rich(main, "It is tired.") and _dialog_fits(), "what the player finds there is told in their own voice")
	await t._shot_as("campaign_spire_taken")
	await _continue()
	await t._until(func(): return not main.busy, 120)
	t._check(t._find_label(main, "Hold the Null Spire. You hold it. The count begins on day 15.") and t._find_label(main, "The Pall does not hinder you while you hold the Null Spire. It deepens in 7 days."), "the side panel says who holds it, and that the storm spares them")
	t._check(main.map_view.modulate == Color.WHITE and HeroStats.compute(vorkan)["move"] == slowed + 3, "the map is drawn in full light, and the hero is slowed no longer")
	await t._shot_as("campaign_spire_held")
	await _next_turn()
	t._check(_find_rich(main, "Record of the Librarius") and not _find_rich(main, "From the grimoire of Ahzrael"), "the other player reads their own opening")
	t._check(await _continue(), "which closes")
	await t._frames(5)
	t._check(main.map_view.visible and main.modal_count == 0, "and nothing else is told: before the Hour, a Spire in the enemy's hands starts no clock")
	t._check(t._find_label(main, "Hold the Null Spire. You do not hold it. The count begins on day 15.") and main.map_view.modulate.is_equal_approx(_storm(1)), "their side panel says so, and their map lies under the storm")

	# Day 8: the storm is twice as deep, and each player is told what that means for them.
	await _play_to(gs, 7, 1)
	while await _continue():
		await t._frames(5)
	t._check(t._find_label(main, "The Pall: heroes move 3 less and see 1 less. It deepens tomorrow."), "the day before the storm deepens, the side panel says so")
	await _play_to(gs, 8, 0)
	t._check(_told("The Pall has deepened. It does not hinder you. Everybody else: heroes move 6 less and see 2 less."), "on day 8 the Spire's owner is told what the storm spares them")
	while await _continue():
		await t._frames(5)
	t._check(main.map_view.modulate == Color.WHITE and t._find_label(main, "The Pall does not hinder you while you hold the Null Spire. It deepens in 7 days."), "and their map stays light")
	await _play_to(gs, 8, 1)
	t._check(_told("The Pall has deepened: heroes move 6 less and see 2 less."), "everybody else is told what it costs them")
	while await _continue():
		await t._frames(5)
	t._check(t._find_label(main, "The Pall: heroes move 6 less and see 2 less. It deepens in 7 days.") and main.map_view.modulate.is_equal_approx(_storm(2)), "and their map is darker")
	await t._shot_as("campaign_pall_two")
	t._press("Null Spire")
	await t._frames(20)
	await t._shot_as("campaign_pall_two_spire")

	# Day 15: the Black Hour. Both are told, the count begins, and whoever lacks the Spire is warned.
	await _play_to(gs, 15, 0)
	t._check(t._find_label(main, "The ringing stops") and _find_rich(main, "the Eighth Hour is begun") and not main.map_view.visible, "on day 15 the Hour is told, in the player's own voice, before the map opens")
	await _last_page()
	t._check(_find_rich(main, "The Black Hour has fallen. The Pall is at its deepest, and from today the turns that the Null Spire is held are counted.") and _dialog_fits(), "with what it means for the rules")
	await t._shot_as("campaign_ringing_stops")
	while await _continue():
		await t._frames(5)
	t._check(main.modal_count == 0 and t._find_label(main, "Hold the Null Spire. You hold it. Turns held: 1 of 3.") and t._find_label(main, "The Pall does not hinder you while you hold the Null Spire.") and main.map_view.modulate == Color.WHITE,
		"for the Spire's owner the count has begun, and the storm still spares them")
	await _play_to(gs, 15, 1)
	t._check(t._find_label(main, "The ringing stops") and _find_rich(main, "The eighth interval has begun") and not _find_rich(main, "the Eighth Hour is begun"), "the other player reads their own telling of the Hour")
	await t._shot_as("campaign_ringing_stops_2")
	await _continue()
	await t._frames(5)
	t._check(t._find_label(main, "They hold the Spire") and _find_rich(main, "The Captain has ordered the advance.") and _find_rich(main, "Blue completes the story objective in 2 turns, unless you take it back."), "then they are warned that the Spire is held, with the turns they have")
	await t._shot_as("campaign_they_hold_the_spire")
	await _continue()
	await t._frames(5)
	t._check(_told("The Pall has deepened: heroes move 9 less and see 3 less."), "and that the storm is at its deepest")
	while await _continue():
		await t._frames(5)
	t._check(main.modal_count == 0 and t._find_label(main, "Hold the Null Spire. You do not hold it. Turns held: 0 of 3. Blue holds it and completes the objective in 2 turns.") and t._find_label(main, "The Pall: heroes move 9 less and see 3 less."),
		"their side panel keeps the clock")
	t._check(_on_screen("Chronicle") and _side_fits(), "and still fits the window")
	t._check(main.map_view.modulate.is_equal_approx(CampaignUI.DEEP_TINT), "and their map is as dark as the storm gets")
	await t._shot_as("campaign_pall_three")
	t._press("Null Spire")
	await t._frames(20)
	await t._shot_as("campaign_pall_three_spire")

	# Day 17: three turns held. The Legend is won, the storm breaks, and the other side tells it their way.
	await _play_to(gs, 17, 0)
	t._check(c["objective"]["done"] and t._find_label(main, "Hold the Null Spire") and _find_rich(main, "on the third the rite was made"), "after three turns of the Hour the objective is won, and the player's narrator tells it")
	await t._shot_as("campaign_spire_won")
	await _last_page()
	t._check(_find_rich(main, "Legend gained: The Black Tooth.") and _find_rich(main, "The Pall has lifted.") and _dialog_fits(), "under the last page stand the Legend, in the name this side gives it, and the end of the storm")
	await t._shot_as("campaign_spire_won_2")
	while await _continue():
		await t._frames(5)
	t._check(main.modal_count == 0 and t._find_label(main, "Hold the Null Spire. Completed by Blue.") and t._find_label(main, "The Black Tooth") and t._find_label(main, "The Pall has lifted."), "the side panel shows the objective done and the Legend, and that the storm is over")
	t._check(main.map_view.modulate == Color.WHITE and HeroStats.compute(vorkan)["move"] == slowed + 3, "and the map is light")
	t._check(_find_rich(main, "Warp blast %d a round" % HeroStats.compute(vorkan)["psy_damage"]) and _find_rich(main, "20% less") and not _find_rich(main, "Shield of Faith"), "the hero's panel shows what the Legend does for him, and does not call a Chaos Lord's ward a Shield of Faith")
	await t._shot_as("campaign_spire_won_map")
	await _play_to(gs, 17, 1)
	t._check(t._find_label(main, "Hold the Null Spire") and _find_rich(main, "The traitors have held the Spire through three turns of the interval") and not _find_rich(main, "the rite was made"), "the other player is told that the Spire is answered, in their own voice")
	await _last_page()
	t._check(_find_rich(main, "What did you say to it?") and _find_rich(main, "Blue has completed the story objective. The Pall has lifted.") and _dialog_fits(), "with what they asked the enemy that night, who completed the objective, and the end of the storm")
	await t._shot_as("campaign_spire_lost")
	while await _continue():
		await t._frames(5)
	t._check(main.modal_count == 0 and main.map_view.modulate == Color.WHITE and t._find_label(main, "Hold the Null Spire. Completed by Blue.") and t._find_label(main, "The Pall has lifted."), "and their map is light again")
	await t._shot_as("campaign_pall_lifted")

	# --- The last chapter this build has: to be continued ---
	await _take_last_stronghold(gs, 0)
	await _continue()
	await t._frames(8)
	t._check(t._find_label(main, "To be continued") and _find_rich(main, "Chapter 7: Crusade of Embers"), "after the last chapter in the build, the campaign waits for the next one")
	await t._shot_as("campaign_to_be_continued")
	t._press("Main menu")
	await t._frames(5)
	t._check(main.gs == null and main.modal_count == 0, "and returns to the title screen")
	t._check(main.overlay.get_child_count() == title_layers, "with nothing left open (%d layers, %d before)" % [main.overlay.get_child_count(), title_layers])
	t._press("The campaign")
	await t._frames(5)
	t._check(t._press("Continue the campaign"), "a campaign saved between two chapters can be continued")
	await t._frames(8)
	t._check(t._find_label(main, "To be continued"), "and says again that it waits")
	t._press("Main menu")
	await t._frames(5)
	t._check(main.modal_count == 0 and main.overlay.get_child_count() == title_layers, "the title screen is not stacked twice")

	# --- The same save, in a build that has the next chapter: the campaign carries on ---
	Campaign.data["chapters"] = _all_chapters.duplicate()
	t._press("The campaign")
	await t._frames(5)
	t._check(t._press("Continue the campaign"), "the campaign that waited can be continued once its next chapter is in the game")
	await t._until(func(): return t._has_button("Begin the chapter"), 120)
	gs = main.gs
	t._check(gs != null and int(gs.data["campaign"]["chapter"]) == 6, "and it carries on with the seventh chapter")
	c = gs.data["campaign"]
	t._check(t._find_label(main, "Chapter Seven: Crusade of Embers") and _find_rich(main, "To win the campaign:") and _find_rich(main, "Heroes rise without limit in this chapter.") and not _find_rich(main, "Story objective") and not _find_rich(main, "Special rule"),
		"the last chapter's card says that it decides the campaign, and has no objective, no special rule and no level cap")
	t._check(_on_screen("Begin the chapter"), "and fits the window")
	await t._shot_as("campaign_chapter_seven")
	t._press("Begin the chapter")
	await t._frames(5)
	t._check(gs.player(0)["faction"] == "space_marines", "the first player moves first in the last chapter")
	t._press("Begin turn")
	await t._frames(5)
	t._check(_find_rich(main, "Record of the Librarius") and _find_rich(main, "The fortress of the traitors at the pole is destroyed.") and _dialog_fits(), "the first player reads how the war came back to the plain where it began")
	await t._shot_as("campaign_chapter_seven_opening")
	while await _continue():
		await t._frames(5)
	t._check(main.map_view.visible and main.modal_count == 0, "the last chapter is being played")
	t._check(t._find_label(main, "The last chapter: take the enemy's last stronghold to win the campaign.") and t._find_label(main, "Heroes rise without limit in this chapter.") and _side_fits() and _on_screen("Chronicle"),
		"the side panel says what the last chapter decides, and fits the window")
	await t._shot_as("campaign_chapter_seven_map")
	# The Captain, who holds the Ancient, takes the head of the Ancient's stair.
	varn = gs.hero_by_id(int(c["hero_ids"][0]))
	var stair_head: Dictionary = gs.data["objects"].filter(func(o): return o["type"] == "stair_head")[0]
	_stand_next_to(gs, varn, stair_head["pos"])
	main._select_hero(varn["id"], true)
	main._move_selected([stair_head["pos"]])
	await _message_up()
	t._check(_find_rich(main, "raises your banner over the Stair Head") and await _continue(), "the Stair Head is captured")
	await t._frames(5)
	t._check(t._find_label(main, "The Stair Head") and _find_rich(main, "worn into two hollows") and _find_rich(main, "I held the foot of this stair. I never saw the head of it.") and _dialog_fits(), "what the player finds there is told in their own voice, with the paragraph for the Ancient he holds")
	await t._shot_as("campaign_stair_head")
	await _continue()
	await t._until(func(): return not main.busy, 120)
	# The eighth day: each side takes stock, once.
	await _play_to(gs, 8, 0)
	t._check(t._find_label(main, "The eighth day") and _find_rich(main, "fallen on Cindrael") and _find_rich(main, "On post.") and _dialog_fits(), "on the eighth day the first player's narrator tells how the roll was read")
	await t._shot_as("campaign_eighth_day")
	while await _continue():
		await t._frames(5)
	t._check(main.modal_count == 0 and main.map_view.visible, "and the day goes on")

	# --- The campaign's end: the last chapter's winner has won it, whatever went before ---
	await _take_last_stronghold(gs, 1)
	t._check(t._find_label(main, "Chapter Seven: Crusade of Embers") and _find_rich(main, "has taken the enemy's last stronghold") and not _find_rich(main, "Next:"), "the last chapter's result names no next chapter")
	await t._shot_as("campaign_last_result")
	_press_exact("Continue")
	await t._frames(8)
	t._check(main.gs == null and t._find_label(main, "The Debt of the Ancient: Defeat") and _find_rich(main, "The company's last fortress on Cindrael is lost to the traitors.") and _dialog_fits(), "the loser's ending is told first, in their own narrator's voice")
	await t._shot_as("campaign_ending_defeat")
	await _last_page()
	t._check(_find_rich(main, "This time it was received on the day that it was sent.") and not t._find_label(main, "Page 3 of 3") and _dialog_fits(), "it closes on its last line, in no more than two pages")
	await t._shot_as("campaign_ending_defeat_2")
	_press_exact("Continue")
	await t._frames(8)
	var victor: Dictionary = c["players"][1]
	var first_line := "followed it since the plain" if Campaign._is_spawn(victor) else "for once I had not to ask him"
	var last_line := "The gods had chosen after all, just not him." if Campaign._is_spawn(victor) else ("I am to give it to him when I have written this line." if Campaign.is_titled(victor) else "It will not be I.")
	t._check(t._find_label(main, "The Eighth Hour: Victory") and _find_rich(main, "The last stronghold of the loyalists on Cindrael is ash") and _find_rich(main, first_line) and _dialog_fits(), "then the winner's, which knows what became of their Lord")
	await t._shot_as("campaign_ending_victory")
	await _last_page()
	t._check(_find_rich(main, "Then the Spire turned.") and _find_rich(main, last_line) and not t._find_label(main, "Page 3 of 3") and _dialog_fits(), "it closes on the end that this campaign earned (%s)" % last_line)
	await t._shot_as("campaign_ending_victory_2")
	_press_exact("Continue")
	await t._frames(8)
	t._check(t._find_label(main, "The Crusade of Embers is over") and _find_rich(main, "Blue") and _find_rich(main, "has won the campaign") and _find_rich(main, "6 chapters won") and _find_rich(main, "1 chapter won"), "the campaign is over: the winner of the last chapter has won it, with one chapter against six")
	t._check(_find_rich(main, "The last chapter decides the campaign, whatever the count of chapters before it."), "and the card says why the count of chapters did not decide it")
	await t._shot_as("campaign_over")
	t._press("Main menu")
	await t._frames(5)
	t._check(main.gs == null and main.modal_count == 0 and main.overlay.get_child_count() == title_layers, "and the title screen is back, with nothing left open")
	# A finished campaign can be opened again: it tells its endings once more.
	t._press("The campaign")
	await t._frames(5)
	t._check(t._press("Continue the campaign"), "a finished campaign can be opened again")
	await t._frames(8)
	t._check(t._find_label(main, "The Debt of the Ancient: Defeat"), "and tells its endings once more")
	while await _continue():
		await t._frames(5)
	t._check(t._find_label(main, "The Crusade of Embers is over"), "down to its last card")
	t._press("Main menu")
	await t._frames(5)
	t._check(main.gs == null and main.modal_count == 0 and main.overlay.get_child_count() == title_layers, "and the title screen is not stacked twice")
	return true


## The campaign played by one person against the computer.
func _play_alone() -> bool:
	var title_layers: int = main.overlay.get_child_count()

	# --- The set-up screen: a side for the computer ---
	t._check(t._press("The campaign"), "the title menu offers the campaign again")
	await t._frames(5)
	var screen := _screen()
	t._check(screen != null and not t._has_button("Continue the campaign"), "no campaign is saved when this part begins")
	var who: Array = [screen._rows[0]["who"], screen._rows[1]["who"]]
	t._check(who[1].item_count == 1 + AIPlayer.level_ids().size() and who[1].get_item_text(0) == "Human" and who[1].get_item_text(2) == "Computer: Normal", "each side can be given to the computer, at any of its levels")
	_pick(who[0], 1)
	_pick(who[1], 2)
	await t._frames(2)
	t._check(not t._has_button("Begin the campaign") and t._find_label(screen, "has to be a person"), "two computers are refused, with the reason")
	_pick(who[0], 0)
	await t._frames(2)
	t._check(t._has_button("Begin the campaign") and t._find_label(screen, "Computer: Plays by your rules") and t._find_label(screen, "knows nothing of the chapter's story objective"), "one computer is fine, and its row says how it plays, here as well")
	screen._rows[0]["name"].text = "Red"
	await t._frames(2)
	await t._shot_as("campaign_setup_computer")
	t._check(t._press("Begin the campaign"), "the campaign against the computer begins")
	await t._frames(5)

	# --- The first chapter: the person moves first ---
	t._check(t._find_label(main, "Chapter One: Landfall") and t._has_button("Begin the chapter"), "the chapter card is shown")
	t._press("Begin the chapter")
	await t._frames(5)
	var gs: GameState = main.gs
	t._check(gs != null and Campaign.active(gs), "a campaign game is running")
	var c: Dictionary = gs.data["campaign"]
	var colours := String(GameData.subfaction("chaos", GameData.subfaction_ids("chaos")[0])["name"])
	t._check(Campaign.is_computer(c, 1) and AIPlayer.is_ai(gs, 1) and String(gs.player(1)["ai"]) == "normal" and gs.player(1)["name"] == colours, "the second player is the computer, at the level picked, and goes by its colours (%s)" % gs.player(1)["name"])
	t._check(not t._has_button("Begin turn") and _find_rich(main, "Record of the Librarius"), "nobody has to look away: the person's opening follows the chapter card")
	t._check(await _continue(), "the opening closes")
	await t._frames(5)
	t._check(main.map_view.visible and main.modal_count == 0 and main.top_name.text == "Red", "and the map opens on the person's first turn")
	main._end_turn()
	# Nothing waited for the person, so the computer's turn began inside that call.
	var early := GameState.load_from(Campaign.save_path)
	t._check(main.busy and early != null and early.current_index() == 1 and int(early.data["day"]) == 1, "the campaign is saved when the computer's turn begins, so the turn the person ended is kept")
	var told_its := false
	for _i in 2000:
		if gs.current_index() == 0 and not main.busy and int(gs.data["day"]) == 2:
			break
		told_its = told_its or _find_rich(main, "I promised my lord")
		await t._frames(1)
	await t._frames(5)
	while await _continue():   # news, if the computer's march brought any
		await t._frames(5)
	t._check(int(gs.data["day"]) == 2 and gs.current_index() == 0 and main.map_view.visible and main.modal_count == 0, "the computer played its turn, and the person's next turn opens with no card in between")
	t._check(not told_its and c["cards"][1].is_empty() and c["players"][1]["journal"].is_empty(), "the computer's side of the story was shown to nobody and is kept nowhere")
	var kept := GameState.load_from(Campaign.save_path)
	t._check(kept != null and kept.current_index() == 0 and int(kept.data["day"]) == 2, "and the campaign saved itself again when the person's turn began")
	t._check(t._find_label(main, "Hold the pilgrim road. You hold ") and t._press("Chronicle"), "the side panel is the person's, and so is the chronicle")
	await t._frames(5)
	t._check(_find_rich(main, "Record of the Librarius") and not _find_rich(main, "I promised my lord"), "which holds the person's opening and not the computer's")
	t._press("Close")
	await t._frames(3)
	await t._shot_as("campaign_computer_day_two")

	# --- A campaign left while the computer moved carries on with the computer's turn ---
	if early != null:
		early.save_to(Campaign.save_path)
	main._on_main_menu()
	await t._frames(3)
	t._press("Leave")
	await t._frames(5)
	t._press("The campaign")
	await t._frames(5)
	var cont: Array = []
	t._buttons(t.root, cont)
	cont = cont.filter(func(b): return b.text == "Continue the campaign")
	var saved_as: String = String(cont[0].tooltip_text) if cont.size() == 1 else "no button"
	t._check(saved_as == "Chapter One: Landfall, day 1: Red (Space Marines) against %s (Chaos Space Marines, the computer)." % colours, "the saved campaign says which side the computer plays (%s)" % saved_as)
	t._press("Continue the campaign")
	# The computer's turn began inside that press.
	gs = main.gs
	t._check(gs != null and main.busy and gs.current_index() == 1 and int(gs.data["day"]) == 1, "it continues with the computer's turn of the first day")
	t._check(main.map_view.visible and main.map_view.viewer == 0 and main.top_name.text == "Red" and not t._has_button("Begin turn"), "on the person's side of the screen, with no look-away card")
	await t._until(func(): return gs.current_index() == 0 and not main.busy, 2000)
	await t._frames(5)
	while await _continue():
		await t._frames(5)
	c = gs.data["campaign"]
	t._check(int(gs.data["day"]) == 2 and gs.current_index() == 0 and main.map_view.visible and main.modal_count == 0, "and then with the person's second day")

	# --- The second chapter: the computer moves first ---
	await _take_last_stronghold(gs, 0)
	t._check(_find_rich(main, "has taken the enemy's last stronghold") and _find_rich(main, "Next: Chapter Two"), "the first chapter is won from the computer")
	_press_exact("Continue")
	await t._until(func(): return t._has_button("Begin the chapter"), 120)
	gs = main.gs
	c = gs.data["campaign"]
	var mine := Campaign.seat_of(c, 0)
	var its := 1 - mine
	t._check(int(c["chapter"]) == 1 and mine == 1 and AIPlayer.is_ai(gs, its) and gs.current_index() == its, "in the second chapter the computer moves first")
	var opening: Dictionary = c["cards"][mine][0] if not c["cards"][mine].is_empty() else {"by": "no opening waits"}
	t._press("Begin the chapter")
	await t._frames(5)
	t._check(not main.busy and gs.current_index() == its and c["cards"][mine].is_empty() and _find_rich(main, String(opening["by"])) and not t._has_button("Begin the chapter"), "the person's opening is read before the computer makes its first move")
	kept = GameState.load_from(Campaign.save_path)
	t._check(kept != null and int(kept.data["campaign"]["chapter"]) == 1 and kept.data["campaign"]["cards"][mine].size() == 1, "and the campaign was saved with that opening still to be read")
	await t._shot_as("campaign_computer_first_opening")
	t._check(await _continue(), "the opening closes")
	# The computer's turn began inside that press: the map is open and the bars are the person's.
	t._check(main.busy and main.map_view.visible and main.map_view.viewer == mine and main.top_name.text == "Red", "then the computer moves, on the open map, under the person's own bars")
	t._check(t._find_label(main.hero_body, "Face the great congregation") and t._find_label(main.hero_body, "Your heroes"), "and beside the person's own side panel")
	var fort: Dictionary = gs.towns_of(mine)[0]
	t._check(gs.player(mine)["explored"].has(fort["pos"]) and main.camera.position.distance_to(main.map_view.cell_center(fort["pos"]) + main._field_offset()) < 400.0, "the map shows the person's own stronghold and what is in sight of it, not a blank")
	await t._shot_as("campaign_computer_moves_first")
	await t._until(func(): return gs.current_index() == mine and not main.busy, 2000)
	await t._frames(5)
	while await _continue():
		await t._frames(5)
	t._check(int(gs.data["day"]) == 1 and gs.current_index() == mine and main.map_view.visible and main.modal_count == 0 and not t._has_button("Begin turn"), "and the person's first turn follows with no card in between")
	await t._shot_as("campaign_computer_chapter_two")

	# --- The computer wins the chapter on its own turn ---
	# Staged as in tests/ai_smoke.gd: the person's hero holds the stronghold nearly alone, the
	# computer's stands three hexes away with an army, and it knows the whole map.
	var hero: Dictionary = gs.hero_by_id(int(c["hero_ids"][mine]))
	var foe: Dictionary = gs.hero_by_id(int(c["hero_ids"][its]))
	fort["garrison"] = []
	hero["pos"] = fort["pos"]
	# Either hero may have lost all its troops by now (the computer's first move can be a battle
	# that costs its whole army; it failed once in CI that way): stage it with its faction's first troops then.
	var hero_unit: String = hero["army"][0]["unit"] if not hero["army"].is_empty() else GameState.starting_army(String(gs.player(mine)["faction"]))[0]["unit"]
	var foe_unit: String = foe["army"][0]["unit"] if not foe["army"].is_empty() else GameState.starting_army(String(gs.player(its)["faction"]))[0]["unit"]
	hero["army"] = [{"unit": hero_unit, "count": 1}]
	foe["army"] = [{"unit": foe_unit, "count": 400}]
	gs.data["day"] = 40
	for y in gs.height():
		for x in gs.width():
			gs.player(its)["explored"][Vector2i(x, y)] = true
	var spot = _spot_near(gs, fort["pos"], 3)
	t._check(spot != null, "a place for the computer's hero near the person's stronghold")
	if spot == null:
		return false
	foe["pos"] = spot
	gs.update_explored(mine)
	main._select_hero(hero["id"], true)
	await t._frames(3)
	main._end_turn()
	await t._until(func(): return t._has_button("Quick battle") or main.gs != gs, 900)
	t._check(t._press("Quick battle"), "the computer marches on the person's last stronghold, and the person is called to arms")
	await t._until(func(): return t._has_button("Continue  [Space]"), 6000)
	t._check(t._press("Continue  [Space]"), "the assault is fought on screen to its summary")
	await t._until(func(): return t._has_button("Show battle log"), 300)
	t._check(_press_exact("Continue"), "the person gets the battle report")
	await t._until(func(): return _find_rich(main, "has taken the enemy's last stronghold"), 600)
	await t._frames(5)   # the report that was just closed leaves the screen
	t._check(t._find_label(main, "Chapter Two: The Ash Choirs") and _find_rich(main, colours) and _find_rich(main, "Next: Chapter Three"), "a chapter lost on the computer's turn ends with the chapter's result")
	await t._shot_as("campaign_computer_wins")
	_press_exact("Continue")
	await t._until(func(): return t._has_button("Begin the chapter"), 120)
	t._check(main.gs != null and main.gs != gs and not main.busy and int(main.gs.data["campaign"]["chapter"]) == 2, "and the next chapter begins")
	gs = main.gs
	c = gs.data["campaign"]
	mine = Campaign.seat_of(c, 0)
	t._check(c["players"][1]["wins"] == 1 and c["players"][0]["wins"] == 1 and c["players"][0]["deaths"] == 1, "with the computer's win and the fall of the person's hero on the campaign's record")
	t._press("Begin the chapter")
	await t._frames(5)
	t._check(gs.current_index() == mine and not t._has_button("Begin turn") and _find_rich(main, "Record of the Librarius"), "the person moves first again, and reads how the last chapter was lost")
	while await _continue():
		await t._frames(5)
	t._check(main.map_view.visible and main.modal_count == 0, "then the map opens")

	# --- The last chapter, reached by the rules alone, and the one ending ---
	var far := gs
	while not Campaign.is_last_chapter(far.data["campaign"]):
		var fc: Dictionary = far.data["campaign"]
		Campaign.chapter_finished(far, Campaign.seat_of(fc, 1))   # the computer wins every chapter between
		far = Campaign.next_chapter(fc, 70 + int(fc["chapter"]))
	far.save_to(Campaign.save_path)
	main._on_main_menu()
	await t._frames(3)
	t._press("Leave")
	await t._frames(5)
	t._press("The campaign")
	await t._frames(5)
	t._press("Continue the campaign")
	await t._frames(5)
	gs = main.gs
	t._check(gs != null and Campaign.is_last_chapter(gs.data["campaign"]) and not t._has_button("Begin turn"), "the campaign continues in its last chapter")
	c = gs.data["campaign"]
	mine = Campaign.seat_of(c, 0)
	while await _continue():
		await t._frames(5)
	t._check(gs.current_index() == mine and main.map_view.visible and main.modal_count == 0, "the person's turn is open")
	await _take_last_stronghold(gs, 0)
	t._check(t._find_label(main, "Chapter Seven: Crusade of Embers") and _find_rich(main, "Red") and _find_rich(main, "has taken the enemy's last stronghold"), "the person wins the last chapter")
	_press_exact("Continue")
	await t._frames(8)
	t._check(main.gs == null and t._find_label(main, "The Debt of the Ancient: Victory") and _dialog_fits(), "the person's ending is told")
	await t._shot_as("campaign_computer_ending")
	await _last_page()
	_press_exact("Continue")
	await t._frames(8)
	t._check(t._find_label(main, "The Crusade of Embers is over") and not t._find_label(main, "The Eighth Hour: Defeat"), "and no other: the computer's side has no ending to read")
	t._check(_find_rich(main, "Red") and _find_rich(main, "has won the campaign") and _find_rich(main, "The last chapter decides the campaign"), "the campaign is over, and the person has won it with the last chapter")
	await t._shot_as("campaign_computer_over")
	t._press("Main menu")
	await t._frames(5)
	t._check(main.gs == null and main.modal_count == 0 and not main.busy and main.overlay.get_child_count() == title_layers, "and the title screen is back, with nothing left open")
	return true


## A campaign begun at chapter 7 with ready-made heroes, as the two players say the six
## chapters before it went. On its map the Capillary Towers come into sight on a march: the
## Hagiolater tells it, and the march goes on.
func _begin_later() -> bool:
	var title_layers: int = main.overlay.get_child_count()
	t._check(t._press("The campaign"), "the title menu offers the campaign once more")
	await t._frames(5)
	var screen := _screen()
	t._check(screen != null and screen._chapter.item_count == Campaign.chapter_count() and screen._chapter.selected == 0 and screen._history.is_empty(), "the campaign screen offers every chapter, the first one picked")
	_pick(screen._rows[0]["faction"], 0)
	_pick(screen._rows[1]["faction"], 2)
	screen._rows[0]["name"].text = "Red"
	screen._rows[0]["name"].text_changed.emit("Red")
	screen._rows[1]["name"].text = "Blue"
	screen._rows[1]["name"].text_changed.emit("Blue")
	_pick(screen._chapter, 6)
	await t._frames(3)
	t._check(screen._history.size() == 6 and t._find_label(screen, "come ready-made, at level 21"), "chapter 7 knows the six chapters before it, and says what the heroes bring")
	t._check(t._find_label(screen, "Red won chapters 1, 3 and 5 and holds The Ash-walker's Boots, The Unburnt Hand and The Warden of the Seed; Blue won chapters 2, 4 and 6 and holds Da Shoutin' Song, Da Big Tap and Gork's Toenail."), "the two sides take turns to begin with, each Legend in its holder's words")
	t._check(main.get_viewport().get_visible_rect().encloses(screen._begin.get_global_rect()), "the page still fits the window")
	await t._shot_as("campaign_setup_later")
	t._check(t._press("The chapters before") and screen._history_panel.visible and t._find_label(screen, "Before Chapter Seven: Crusade of Embers"), "a panel says how the chapters before went")
	t._check(screen._history[1]["winner"].get_item_text(1) == "Blue" and screen._history[1]["winner"].selected == 1 and t._find_label(screen, "Blue holds Da Shoutin' Song"), "by the players' names")
	_pick(screen._history[3]["objective"], 1)
	await t._frames(2)
	t._check(t._find_label(screen, "Red holds The Forge Writ") and not screen.history()[3]["by_default"], "the loser of a chapter can have completed its objective, and then holds its Legend")
	_pick(screen._history[3]["objective"], 2)
	await t._frames(2)
	t._check(t._find_label(screen, "Blue holds Da Big Tap") and screen.history()[3]["by_default"], "when nobody did a chapter's objective, its winner holds the Legend")
	await t._shot_as("campaign_setup_chapters_before")
	t._check(t._press("Done") and not screen._history_panel.visible, "the panel closes")
	t._check(t._press("Begin the campaign"), "the campaign begins at chapter 7")
	await t._frames(5)
	t._check(t._find_label(main, "Chapter Seven: Crusade of Embers") and _find_rich(main, "The campaign begins here") and _find_rich(main, "The Cinder Forges: Blue won, and holds Da Big Tap; nobody completed the story objective."), "the chapter card tells how the chapters before went")
	t._check(_dialog_fits(), "and fits the window")
	await t._shot_as("campaign_later_card")
	t._press("Begin the chapter")
	await t._frames(5)
	var gs: GameState = main.gs
	var c: Dictionary = gs.data["campaign"]
	t._check(gs != null and int(c["chapter"]) == 6 and int(gs.hero_by_id(int(c["hero_ids"][0]))["level"]) == 21, "a campaign game is running in chapter 7, with heroes of level 21")
	t._press("Begin turn")
	await t._frames(5)
	while await _continue():
		await t._frames(5)
	t._check(main.map_view.visible and main.modal_count == 0, "the opening is read and the map opens")
	# A march past the edge of sight of the Capillary Towers.
	var seat := gs.current_index()
	var hero: Dictionary = gs.hero_by_id(int(c["hero_ids"][seat]))
	var vault: Dictionary = gs.data["objects"].filter(func(o): return o["type"] == "capillary_towers")[0]
	var sight := int(HeroStats.compute(hero)["sight"])
	var walk: Array = []
	for y in gs.height():
		for x in gs.width():
			var a := Vector2i(x, y)
			if not walk.is_empty() or Hex.distance(a, vault["pos"]) != sight + 1 or not _open(gs, a):
				continue
			for b in Hex.neighbors(a):
				if walk.is_empty() and Hex.distance(b, vault["pos"]) == sight and _open(gs, b):
					for d in Hex.neighbors(b):
						if walk.is_empty() and d != a and Hex.distance(d, vault["pos"]) >= sight - 1 and _open(gs, d):
							walk = [a, b, d]
	t._check(walk.size() == 3, "a march of two steps crosses into sight of the towers")
	if walk.size() == 3:
		hero["pos"] = walk[0]
		hero["move_left"] = 40
		main._select_hero(hero["id"], true)
		main._move_selected([walk[1], walk[2]])
		await _message_up()
		t._check(t._find_label(main, "Capillary Towers") and _told("Towers of living matter"), "the towers coming into sight are told on the march")
		await t._shot_as("campaign_towers_sighted")
		await _continue()
		await t._until(func(): return not main.busy, 200)
		t._check(hero["pos"] == walk[2], "and the march goes on to where it was going")
	main._on_main_menu()
	await t._frames(3)
	t._press("Leave")
	await t._frames(5)
	t._check(main.gs == null and main.modal_count == 0 and main.overlay.get_child_count() == title_layers, "and back to the title screen")
	return true


## The chapter openings (decision 0051). Every chapter has one, made of paintings and depth maps
## the game ships, with the chapter's own words and none lost, cameras that stay inside their
## painting on any window, and a track long enough to play under it; the short cut keeps the
## title alone. Then on the campaign page: a script that drives the game is shown no film unless
## it asks; asked, "Watch the opening" plays it and the page comes back; and a campaign begun with
## the films wanted still opens on its chapter card.
func _openings() -> bool:
	var cine = load("res://scripts/ui/chapter_cinematic.gd")
	var problems: Array = []
	for i in Campaign.chapter_count():
		var w: Dictionary = cine.words(i)
		var plan: Array = cine.make_plan(i)
		var short_plan: Array = cine.make_plan(i, true)
		var length: float = cine.length_of(plan)
		if not cine.has_opening(i) or plan.size() < 3:
			problems.append("chapter %d has no opening of three shots" % (i + 1))
			continue
		if length < 20.0 or length > 100.0 or short_plan.size() != 1 or cine.length_of(short_plan) >= length:
			problems.append("chapter %d lasts %.1f s, its short cut %d shots" % [i + 1, length, short_plan.size()])
		var kinds: Array = []
		var captions: Array = []
		for shot: Dictionary in plan:
			var art := String(shot["art"])
			if Art.tex("screens", art) == null or not ResourceLoader.exists(cine.DEPTH_DIR + art + "_depth.webp") or cine.dress(art).is_empty():
				problems.append("chapter %d: painting, depth map or dressing missing for %s" % [i + 1, art])
			for u in [0.0, 0.5, 1.0]:
				var cam: Dictionary = cine.camera(shot, u)
				for aspect in [16.0 / 9.0, 16.0 / 10.0, 21.0 / 9.0, 4.0 / 3.0]:
					var r: Rect2 = cine.view_rect(cam["center"], cam["zoom"], aspect, 1672.0 / 941.0)
					if r.position.x < 0.0 or r.position.y < 0.0 or r.end.x > 1.0 or r.end.y > 1.0:
						problems.append("chapter %d: the camera leaves %s at %.1f of a shot" % [i + 1, art, u])
			var last_to := 0.0
			for line: Dictionary in shot["lines"]:
				kinds.append(String(line["kind"]))
				if float(line["from"]) < last_to or float(line["to"]) <= float(line["from"]) or float(line["to"]) > float(shot["sec"]):
					problems.append("chapter %d: words out of their time in %s" % [i + 1, art])
				last_to = float(line["to"])
				if String(line["kind"]) == "caption":
					captions.append(String(line["text"]))
				elif String(line["kind"]) == "title" and (String(line["text"]) != String(w["title"]) or String(line["sub"]) != String(w["number"])):
					problems.append("chapter %d: the title reads %s" % [i + 1, line["text"]])
				elif String(line["kind"]) == "epigraph" and String(line["text"]) != String(w["epigraph"]):
					problems.append("chapter %d: the epigraph is not the chapter's" % (i + 1))
		if not kinds.has("title") or not kinds.has("epigraph") or " ".join(captions) != " ".join(String(w["situation"]).split(" ", false)):
			problems.append("chapter %d: title, epigraph or situation not told whole (%s)" % [i + 1, kinds])
		var music: Dictionary = cine.spec(i).get("music", {})
		var track := Audio.MUSIC_DIR + String(music.get("id", "")) + ".ogg"
		if not ResourceLoader.exists(track) or float(music.get("from", 0.0)) + length > (load(track) as AudioStream).get_length():
			problems.append("chapter %d: its music is missing or too short" % (i + 1))
	t._check(problems.is_empty(), "every chapter has an opening, told whole, inside its paintings, over music long enough %s" % [problems.slice(0, 4)])

	# On the campaign page.
	var title_layers: int = main.overlay.get_child_count()
	t._check(t._press("The campaign"), "the title menu offers the campaign for the openings")
	await t._frames(5)
	var screen := _screen()
	_pick(screen._chapter, 2)
	await t._frames(2)
	t._check(t._has_button("Watch the opening") and main.get_viewport().get_visible_rect().encloses(screen._watch.get_global_rect()), "the campaign page offers the picked chapter's opening, inside the window")
	var modals: int = main.modal_count
	t._press("Watch the opening")
	await t._frames(3)
	t._check(main.find_children("*", "ChapterCinematic", true, false).is_empty() and main.modal_count == modals, "a script that drives the game is shown no film unless it asks")
	cine.wanted = true
	t._press("Watch the opening")
	await t._frames(1)
	t._check(not main.find_children("*", "ChapterCinematic", true, false).is_empty() and main.modal_count == modals + 1, "asked, the opening plays over the page")
	t._check(main.get_viewport().gui_get_focus_owner() is ChapterCinematic, "and takes the keys from the button that started it")
	await t._until(func(): return main.find_children("*", "ChapterCinematic", true, false).is_empty(), 60)
	await t._until(func(): return main.overlay.get_child_count() == title_layers + 1, 240)
	t._check(main.modal_count == modals and main.overlay.get_child_count() == title_layers + 1 and _screen() != null, "it ends, and the page comes back out of the black")
	# A campaign begun with the films wanted: the film, then the chapter card as before.
	_pick(screen._chapter, 0)
	await t._frames(2)
	t._check(t._press("Begin the campaign"), "a campaign begins with the films wanted")
	await t._until(func(): return t._has_button("Begin the chapter"), 120)
	t._check(t._find_label(main, "Chapter One: Landfall") and t._has_button("Begin the chapter"), "after the opening, the chapter card")
	cine.wanted = false
	t._press("Begin the chapter")
	await t._frames(5)
	t._press("Begin turn")
	await t._frames(5)
	while await _continue():
		await t._frames(5)
	main._on_main_menu()
	await t._frames(3)
	t._press("Leave")
	await t._frames(5)
	t._check(main.gs == null and main.modal_count == 0 and main.overlay.get_child_count() == title_layers, "and back to the title screen, with no black left behind")
	return true


func _open(gs: GameState, cell: Vector2i) -> bool:
	return gs.in_bounds(cell) and gs.move_cost(cell) > 0 and gs.object_at(cell) == null and gs.town_at(cell) == null and gs.hero_at(cell) == null


func _pick(picker: OptionButton, index: int) -> void:
	picker.select(index)
	picker.item_selected.emit(index)


## A free cell in open land, `far` hexes from `from` (as in tests/ai_smoke.gd).
func _spot_near(gs: GameState, from: Vector2i, far: int) -> Variant:
	for y in gs.height():
		for x in gs.width():
			var cell := Vector2i(x, y)
			if Hex.distance(from, cell) != far or gs.move_cost(cell) < 0:
				continue
			if gs.hero_at(cell) != null or gs.town_at(cell) != null or gs.object_at(cell) != null:
				continue
			if Hex.neighbors(cell).all(func(n): return gs.move_cost(n) >= 0 and gs.object_at(n) == null):
				return cell
	return null


func _screen() -> CampaignScreen:
	for n in main.overlay.get_children():
		if n is CampaignScreen:
			return n
	return null


## Ends the turn through the UI and begins the next player's, up to their story cards.
func _next_turn() -> void:
	main._end_turn()
	await t._frames(5)
	t._press("Begin turn")
	await t._frames(5)


## Ends turns through the UI, closing whatever each of them begins with, until the turn of
## `seat` on `day` has begun. What that turn begins with is left up.
func _play_to(gs: GameState, day: int, seat: int) -> void:
	for _i in 80:
		if main.gs != gs or (int(gs.data["day"]) == day and gs.current_index() == seat):
			return
		while await _continue():
			await t._frames(5)
		await _next_turn()
	t._check(false, "day %d, seat %d is reached (it is day %d, seat %d)" % [day, seat, int(gs.data["day"]), gs.current_index()])


## The map's colour under the sixth chapter's storm at this depth, of three.
func _storm(depth: int) -> Color:
	return Color.WHITE.lerp(CampaignUI.DEEP_TINT, depth / 3.0)


## True if the dialog that is up says this.
func _told(text: String) -> bool:
	return main.modal_count > 0 and _find_rich(main.overlay, text)


## Turns a paged card to its last page, where its footer stands.
func _last_page() -> void:
	while _press_exact("Read on"):
		await t._frames(3)


## Puts `hero` on a free cell beside `target` with movement to spare.
func _stand_next_to(gs: GameState, hero: Dictionary, target: Vector2i) -> void:
	var free: Array = Hex.neighbors(target).filter(func(n): return gs.in_bounds(n) and gs.move_cost(n) > 0 and not gs._is_stop(n))
	hero["pos"] = free[0]
	hero["move_left"] = 12


## The campaign hero of `seat` walks into the other player's undefended last stronghold;
## clicks through the news until the chapter's result is up.
func _take_last_stronghold(gs: GameState, cp: int) -> void:
	var c: Dictionary = gs.data["campaign"]
	var seat := Campaign.seat_of(c, cp)
	if gs.current_index() != seat:
		main._end_turn()
		await t._frames(5)
		t._press("Begin turn")
		await t._frames(5)
		while await _continue():
			await t._frames(5)
	var hero: Dictionary = gs.hero_by_id(int(c["hero_ids"][seat]))
	var town: Dictionary = gs.towns_of(1 - seat)[0]
	for h in gs.heroes_of(1 - seat):
		if h["pos"] == town["pos"]:
			h["pos"] = Hex.neighbors(town["pos"]).filter(func(n): return gs.in_bounds(n) and gs.move_cost(n) > 0 and not gs._is_stop(n))[-1]
	town["garrison"] = []
	_stand_next_to(gs, hero, town["pos"])
	main._select_hero(hero["id"], true)
	main._move_selected([town["pos"]])
	await t._frames(5)
	t._check(await _continue(), "the stronghold is taken")
	await t._frames(5)
	t._check(await _continue(), "the other player is eliminated")
	await t._frames(8)


## True if the side panel lies wholly inside the window: a line in it that cannot wrap
## would push it out over the window's edge.
func _side_fits() -> bool:
	var side: Control = main.hero_body.get_parent().get_parent()
	return main.get_viewport().get_visible_rect().encloses(side.get_global_rect())


## True if the button with exactly this text lies wholly inside the window.
func _on_screen(text: String) -> bool:
	var all: Array = []
	t._buttons(t.root, all)
	for b in all:
		if b.text == text and b.is_visible_in_tree():
			return main.get_viewport().get_visible_rect().encloses(b.get_global_rect())
	return false


## Waits for the message a visit opens: the map lets the visit's effect show for a moment
## first when there is a screen (decision 0018).
func _message_up() -> void:
	await t._until(func(): return main.overlay.get_children().any(func(c): return not c.is_queued_for_deletion()), 300)
	await t._frames(5)


## Closes the story card or message that is up. A long one is read through its pages first.
func _continue() -> bool:
	while _press_exact("Read on"):
		await t._frames(3)
	return _press_exact("Continue")


## True if a button with exactly this text is up.
func _has_exact(text: String) -> bool:
	var all: Array = []
	t._buttons(t.root, all)
	return all.any(func(b): return b.text == text and b.is_visible_in_tree())


## The panel of the newest dialog.
func _dialog_panel() -> Control:
	var found: Array = []
	_panels(main.overlay.get_child(main.overlay.get_child_count() - 1), found)
	return found[0] if not found.is_empty() else null


func _panels(node: Node, out: Array) -> void:
	if node is PanelContainer:
		out.append(node)
		return
	for ch in node.get_children():
		_panels(ch, out)


func _dialog_size() -> Vector2:
	var panel := _dialog_panel()
	return panel.size if panel != null else Vector2.ZERO


## True if the newest dialog lies wholly inside the window.
func _dialog_fits() -> bool:
	var panel := _dialog_panel()
	return panel != null and main.get_viewport().get_visible_rect().encloses(panel.get_global_rect())


## Presses the button with exactly this text ("Continue" alone, not "Continue saved game").
func _press_exact(text: String) -> bool:
	var all: Array = []
	t._buttons(t.root, all)
	for b in all:
		if b.text == text:
			b.pressed.emit()
			return true
	return false


func _find_rich(node: Node, text: String) -> bool:
	if node is RichTextLabel and node.is_visible_in_tree() and text in node.get_parsed_text():
		return true
	for ch in node.get_children():
		if _find_rich(ch, text):
			return true
	return false
