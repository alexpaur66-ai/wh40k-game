extends RefCounted
## The campaign's part of the UI smoke test: set-up screen, chapter card, story cards,
## the side panel, the chronicle, a completed objective, the end of a chapter, the next
## chapter with the heroes carried over, leaving and continuing, the second chapter's
## dark days, the third chapter's Sanctorum taken and the other player warned, the fourth
## chapter's Great Forge taken and the Chained One's attack played when the next turn
## begins, and the campaign's end.
## Run by tests/ui_smoke.gd as its last part; `t` is that script, which has the helpers.

var t
var main: Node
var _errors := ErrorCounter.new()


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
	Campaign.save_path = "user://test_campaign_ui.tres"
	_remove_save()
	# Exactly the first four chapters for this run, however many the game has.
	var chapters: Array = Campaign.data["chapters"]
	chapters.resize(4)
	var done = await _play()
	t._check(done == true, "the campaign part ran to its end")
	t._check(_errors.count == 0, "no script errors in the campaign part (%d)" % _errors.count)
	Campaign.data["chapters"] = real_chapters
	Campaign.data["chapters_total"] = real_total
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
	t._check(_press_exact("Continue"), "the opening closes")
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
	await t._frames(5)
	t._check(t._find_label(main, "Pilgrim's Gate") and _press_exact("Continue"), "the shrine is captured")
	await t._frames(5)
	t._check(_find_rich(main, "HERE THE ROAD BEGINS"), "the shrine's inscription is shown")
	await t._shot_as("campaign_site")
	_press_exact("Continue")
	await t._until(func(): return not main.busy, 120)
	t._check(t._find_label(main, "You hold 1 of 3."), "the side panel counts the shrine")
	t._check(t._press("Chronicle"), "the chronicle opens")
	await t._frames(5)
	t._check(_find_rich(main, "Record of the Librarius") and _find_rich(main, "HERE THE ROAD BEGINS"), "the chronicle holds what this player has read")
	await t._shot_as("campaign_chronicle")
	t._press("Close")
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
	_press_exact("Continue")
	await t._frames(5)
	main._end_turn()
	await t._frames(5)
	t._press("Begin turn")
	await t._frames(5)
	t._check(t._find_label(main, "Hold the pilgrim road") and _find_rich(main, "Legend gained: The Ash-walker's Itinerary"), "holding the road through the enemy's turn wins the Legend")
	await t._shot_as("campaign_objective")
	_press_exact("Continue")
	await t._frames(5)
	t._check(c["objective"]["done"] and t._find_label(main, "The Ash-walker's Itinerary"), "the side panel shows the Legend")
	t._check(HeroStats.compute(varn)["move"] == int(GameData.world["hero_move"]) + 2, "and the hero has its effect")
	await t._shot_as("campaign_legend")

	# --- The chapter is won; the next one begins with the heroes carried over ---
	varn["level"] = 4
	varn["xp"] = HeroStats.xp_for_level(4)
	await _take_last_stronghold(gs, 0)
	t._check(t._find_label(main, "Chapter One: Landfall") and _find_rich(main, "has taken the enemy's last stronghold"), "the chapter's result is shown")
	t._check(_find_rich(main, "Next: Chapter Two"), "and names the next chapter")
	await t._shot_as("campaign_chapter_won")
	_press_exact("Continue")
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
	while _press_exact("Continue"):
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
	while _press_exact("Continue"):
		await t._frames(5)
	t._check(main.map_view.visible and main.modal_count == 0, "and the game carries on")

	# --- The Vigil: every third day of the second chapter is dark ---
	t._check(t._find_label(main, "Face the great congregation. Not yet beaten.") and t._find_label(main, "The Vigil comes in 2 days."), "the side panel shows the objective and announces the Vigil")
	t._check(_on_screen("Chronicle") and _on_screen("Great Congregation"), "and fits the window")
	t._check(main.map_view.modulate == Color.WHITE, "an ordinary day is drawn in full light")
	await t._shot_as("campaign_chapter_two_map")
	for _i in 3:
		await _next_turn()
		while _press_exact("Continue"):
			await t._frames(5)
	t._check(int(gs.data["day"]) == 2 and gs.current_index() == 1 and t._find_label(main, "The Vigil comes tomorrow."), "the day before, the side panel says so")
	await _next_turn()
	t._check(int(gs.data["day"]) == 3 and _find_rich(main, "The noon went black"), "on the third day the Vigil is told, in the player's own voice")
	await t._shot_as("campaign_vigil_card")
	_press_exact("Continue")
	await t._frames(5)
	var vorkan: Dictionary = gs.hero_by_id(int(c["hero_ids"][0]))
	t._check(t._find_label(main, "The Vigil is today: heroes move 6 less and see 2 less.") and vorkan["move_left"] == int(GameData.world["hero_move"]) - 6, "the side panel says what the Vigil does, and the hero is slowed")
	t._check(main.map_view.modulate == CampaignUI.DARK_TINT, "and the map is drawn dark")
	await t._shot_as("campaign_vigil")
	await _next_turn()
	t._check(_find_rich(main, "Noon: full dark") and not _find_rich(main, "The noon went black"), "the other player reads their own Vigil")
	_press_exact("Continue")
	await t._frames(5)
	t._check(main.map_view.modulate == CampaignUI.DARK_TINT, "the Vigil lies on both turns of the day")
	await _next_turn()
	while _press_exact("Continue"):
		await t._frames(5)
	t._check(int(gs.data["day"]) == 4 and main.map_view.modulate == Color.WHITE and t._find_label(main, "The Vigil comes in 2 days."), "the next day is light again")

	# --- The third chapter: a place to take and to hold ---
	await _take_last_stronghold(gs, 0)
	t._check(_find_rich(main, "Next: Chapter Three"), "the second chapter's result names the third")
	_press_exact("Continue")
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
	while _press_exact("Continue"):
		await t._frames(5)
	t._check(t._find_label(main, "Hold the Sanctorum. You do not hold it. Turns held: 0 of 3."), "the side panel shows the objective and the turns held")
	t._check(_on_screen("Chronicle") and _on_screen("Sanctorum"), "and fits the window, long chapter title and all")
	t._check(t._find_label(main, "The Ash-walker's Itinerary") and t._find_label(main, "The Verse of the Hundred"), "and both Legends won so far")
	varn = gs.hero_by_id(int(c["hero_ids"][0]))
	var shrine: Dictionary = gs.data["objects"].filter(func(o): return o["type"] == "sanctorum")[0]
	_stand_next_to(gs, varn, shrine["pos"])
	main._select_hero(varn["id"], true)
	main._move_selected([shrine["pos"]])
	await t._frames(5)
	t._check(t._find_label(main, "Sanctorum") and _press_exact("Continue"), "the Sanctorum is captured")
	await t._frames(5)
	t._check(_find_rich(main, "to be given to the Captain who comes"), "what the player finds there is told in their own voice")
	await t._shot_as("campaign_sanctorum_taken")
	_press_exact("Continue")
	await t._until(func(): return not main.busy, 120)
	t._check(t._find_label(main, "Hold the Sanctorum. You hold it. Turns held: 0 of 3."), "the side panel says who holds it")
	t._check(t._press("Sanctorum"), "its button shows the Sanctorum on the map")
	await t._frames(20)
	await t._shot_as("campaign_sanctorum_held")
	await _next_turn()
	t._check(_find_rich(main, "I have nobody left to tell") or _find_rich(main, "Tonight I told my lord"), "the other player reads their own opening first")
	_press_exact("Continue")
	await t._frames(5)
	t._check(t._find_label(main, "They are inside") and _find_rich(main, "Red completes the story objective in 3 turns, unless you take it back."), "then they are told that the Sanctorum is taken, and how long they have")
	await t._shot_as("campaign_enemy_inside")
	_press_exact("Continue")
	await t._frames(5)
	t._check(t._find_label(main, "Hold the Sanctorum. You do not hold it. Turns held: 0 of 3. Red holds it and completes the objective in 3 turns."), "and their side panel keeps the clock")
	await t._shot_as("campaign_sanctorum_clock")

	# --- The fourth chapter: the Great Forge, and what is chained in it ---
	await _take_last_stronghold(gs, 0)
	t._check(_find_rich(main, "Next: Chapter Four"), "the third chapter's result names the fourth")
	_press_exact("Continue")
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
	while _press_exact("Continue"):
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
	await t._frames(5)
	t._check(_find_rich(main, "raises your banner over the Great Forge") and _press_exact("Continue"), "the Great Forge is captured")
	await t._frames(5)
	t._check(_find_rich(main, "three words long"), "what the player finds there is told in their own voice")
	await t._shot_as("campaign_forge_taken")
	_press_exact("Continue")
	await t._frames(5)
	t._check(t._find_label(main, "The Chained One") and _find_rich(main, "The Chained One wakes. When your next turn begins it attacks %s at the Great Forge." % vorkan["name"]), "then the player is told that the Chained One wakes and whom it attacks")
	await t._shot_as("campaign_chained_one_wakes")
	_press_exact("Continue")
	await t._until(func(): return not main.busy, 120)
	t._check(t._find_label(main, "Light the Great Forge. You hold it.") and t._find_label(main, "The Chained One attacks %s when your next turn begins. Your officers call the fight: " % vorkan["name"]),
		"the side panel says who holds the Forge, and rates the fight that is coming")
	await t._shot_as("campaign_forge_held")
	await _next_turn()
	t._check(_find_rich(main, "Record of the Librarius") and not _find_rich(main, "three words long"), "the other player reads their own opening first")
	_press_exact("Continue")
	await t._frames(5)
	t._check(t._find_label(main, "It wakes") and _find_rich(main, "The Chained One attacks Blue when their next turn begins. If they beat it, they complete the story objective, unless you take the place from them first."),
		"then they are told that the Forge is taken, and what happens next")
	await t._shot_as("campaign_it_wakes")
	_press_exact("Continue")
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
	_press_exact("Continue")
	await t._frames(5)
	while _press_exact("Continue"):  # news, only if the Chaos Lord fell in the fight his army won
		await t._frames(5)
	t._check(main.map_view.visible and main.modal_count == 0 and t._find_label(main, "Light the Great Forge. Completed by Blue.") and t._find_label(main, "The Tithe of Cinders") and not t._find_label(main, "The Chained One"),
		"the map opens: the side panel shows the objective done and the Legend, and the Chained One no more")
	t._check(t._find_label(main, "10 (+5)"), "and the top bar counts the Legend's 2 Promethium a day with the Forge's 3")
	await t._shot_as("campaign_forge_lit_map")
	await _next_turn()
	t._check(_find_rich(main, "destroyed what was chained in it"), "the other player is told that the Forge is lit, in their own voice")
	await t._shot_as("campaign_forge_lost")
	while _press_exact("Continue"):
		await t._frames(5)
	t._check(main.modal_count == 0 and t._find_label(main, "Light the Great Forge. Completed by Blue."), "and their side panel says who did it")

	# --- The last chapter this build has: to be continued ---
	await _take_last_stronghold(gs, 0)
	_press_exact("Continue")
	await t._frames(8)
	t._check(t._find_label(main, "To be continued") and _find_rich(main, "Chapter 5: The Sleeping Ancient"), "after the last chapter in the build, the campaign waits for the next one")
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

	# --- The same save, in a game whose last chapter this was: the campaign ends ---
	Campaign.data["chapters_total"] = 4
	t._press("The campaign")
	await t._frames(5)
	t._press("Continue the campaign")
	await t._frames(8)
	while _press_exact("Continue"):  # the two endings, once they are written
		await t._frames(5)
	t._check(t._find_label(main, "The Crusade of Embers is over") and _find_rich(main, "4 chapters won"), "after the last chapter the campaign is over, with its summary")
	await t._shot_as("campaign_over")
	t._press("Main menu")
	await t._frames(5)
	t._check(main.gs == null and main.modal_count == 0, "and the title screen is back")
	return true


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
		while _press_exact("Continue"):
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
	t._check(_press_exact("Continue"), "the stronghold is taken")
	await t._frames(5)
	t._check(_press_exact("Continue"), "the other player is eliminated")
	await t._frames(8)


## True if the button with exactly this text lies wholly inside the window.
func _on_screen(text: String) -> bool:
	var all: Array = []
	t._buttons(t.root, all)
	for b in all:
		if b.text == text and b.is_visible_in_tree():
			return main.get_viewport().get_visible_rect().encloses(b.get_global_rect())
	return false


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
