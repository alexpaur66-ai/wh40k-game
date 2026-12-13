extends SceneTree
## Drives the real UI through a short game: setup, handover, town, movement, battle,
## level-up, end turn. Fails on script errors. With a display it also saves screenshots.
##   Headless (CI):   godot --headless --path . -s res://tests/ui_smoke.gd
##   Screenshots:     xvfb-run -s "-screen 0 1600x900x24" godot --path . --rendering-driver opengl3 -s res://tests/ui_smoke.gd -- shots=/some/dir

const TestEnv := preload("res://tests/test_env.gd")

var main: Node
var env
var shots_dir := ""
var _shot := 0
var _ok := true


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("shots="):
			shots_dir = a.substr(6)
	if DisplayServer.get_name() == "headless":
		shots_dir = ""
	# Saves and settings of the test go to an empty folder of its own (tests/test_env.gd).
	env = TestEnv.new("ui_smoke")
	env.watchdog(self, 900)
	main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	_run.call_deferred()


func _run() -> void:
	await _frames(5)
	await _shot_as("setup")
	_check(_press("Credits"), "credits button")
	await _frames(3)
	await _shot_as("credits")
	_check(_press("Close"), "credits close")
	await _frames(2)
	# Skirmish: a staged battle straight from the title screen, then back.
	main.battle_time_scale = 3.0 if shots_dir != "" else 40.0
	_check(_press("Skirmish"), "skirmish button")
	await _frames(3)
	await _shot_as("skirmish_menu")
	_check(_press("Warzone"), "skirmish stage")
	await _until(func(): return _find_label(main, "Round"), 300)
	await _frames(20)
	await _shot_as("skirmish_battle")
	# The battlefield waits for the player's orders (tests/ui_tactical.gd plays it by
	# hand); here the officers finish it.
	_check(_press("Automate"), "skirmish opens the battlefield")
	await _frames(2)
	_check(_press("Finish now"), "an automated battle can be finished at once")
	await _until(func(): return _has_button("Continue  [Space]"), 3000)
	await _frames(10)
	await _shot_as("skirmish_summary")
	_check(_press("Continue  [Space]"), "skirmish summary in the scene")
	await _until(func(): return _has_button("Fight again"), 300)
	await _shot_as("skirmish_report")
	_check(_press("Back to menu"), "skirmish result shown")
	await _frames(5)
	_check(main.gs == null and main.modal_count == 0, "skirmish closes cleanly")
	_check(_press("Begin the Crusade"), "start button")
	await _frames(5)
	await _shot_as("handover")
	_check(_press("Begin turn"), "begin turn button")
	await _frames(5)
	await _shot_as("map")

	var gs: GameState = main.gs
	_check(gs != null, "game created")
	# Painted art (decision 0016): fires flicker on the stronghold in sight, and a hero
	# keeps one portrait for life.
	_check(not main.map_view._fires.is_empty(), "the fires painted on the stronghold flicker on the map")
	# The map's own life (decision 0024): a lair's guards stand outside it, drawn from their figure.
	_check(main.map_view._life != null, "the map's life runs")
	var shown_guard := false
	for o in gs.data["objects"]:
		if GameData.object_def(o["type"])["kind"] == "lair" and not main.map_view._life.guard_shown(o).is_empty():
			shown_guard = true
	_check(shown_guard, "a lair's guards stand outside it on the map")
	var face: Texture2D = Art.hero_of(gs.heroes_of(0)[0])
	_check(face != null and face == Art.hero_of(gs.heroes_of(0)[0].duplicate()), "a hero keeps one portrait")
	# Laid out like Heroes 4 (decision 0021): the map in small, the hero's army in its
	# places, and a cursor that says what a click would do.
	var mm: Control = main.minimap
	_check(mm != null and mm.is_visible_in_tree() and mm.size.x > 200.0, "the side panel shows the whole map in small")
	var first: Dictionary = gs.heroes_of(0)[0]
	var places: int = int(GameData.world["max_stacks"])
	_check(_empty_places(main.hero_body) == places - first["army"].size(), "the chosen hero's army shows its %d free places" % (places - first["army"].size()))
	var cam_before: Vector2 = main.camera.position
	mm._look(mm.size - Vector2(8, 8))
	_check(main.camera.position.distance_to(cam_before) > 100.0, "a click on the small map moves the view")
	main.show_place(first["pos"])
	var open_cell := Vector2i(-1, -1)
	var wall := Vector2i(-1, -1)
	for c in gs.reachable(first):
		if gs.object_at(c) == null and gs.town_at(c) == null and gs.hero_at(c) == null and open_cell.x < 0:
			open_cell = c
	for y in gs.height():
		for x in gs.width():
			if gs.move_cost(Vector2i(x, y)) < 0 and gs.player(0)["explored"].has(Vector2i(x, y)) and wall.x < 0:
				wall = Vector2i(x, y)
	_check(main.map_cursor(open_cell) == "move", "the cursor marches over open ground")
	_check(wall.x < 0 or main.map_cursor(wall) == "blocked", "and is barred over ground nobody can cross")
	_check(main.map_cursor(gs.towns_of(0)[0]["pos"]) == "enter", "and enters over the hero's own stronghold")
	var lair_cell := Vector2i(-1, -1)
	for o in gs.data["objects"]:
		if GameData.object_def(o["type"])["kind"] == "lair" and not o["cleared"] and gs.player(0)["explored"].has(o["pos"]):
			lair_cell = o["pos"]
			break
	_check(lair_cell.x < 0 or main.map_cursor(lair_cell) == "attack", "and attacks over a lair")
	main._open_first_town()
	await _frames(5)
	await _shot_as("town")
	# The stronghold is a place (decision 0019): what it has built stands in the scene.
	var tw = main.town_window  # untyped: TownWindow uses the Audio autoload, which this script compiles before
	var start_built: Array = gs.towns_of(0)[0]["buildings"]
	for bid in start_built:
		_check(tw.scene.shown.has(bid), "%s stands in the town" % bid)
	_check(tw.scene.has_picture("dwelling_2") and not tw.scene.shown.has("dwelling_2"), "nothing stands that is not built")
	var garrison_free: int = int(GameData.world["max_stacks"]) - gs.towns_of(0)[0]["garrison"].size()
	var hero_free: int = int(GameData.world["max_stacks"]) - gs.heroes_of(0)[0]["army"].size()
	_check(_empty_places(tw._army_row_box) == garrison_free + hero_free, "the garrison and the visiting hero show their free places as in Heroes")
	# The town's life (decision 0024): its pictures' windows glow, its garrison is about.
	for bid in start_built:
		if tw.scene._pieces.has(bid):
			_check(tw.scene._pieces[bid].glow.material is ShaderMaterial, "%s's windows glow" % bid)
	_check(tw.scene.life != null and tw.scene.life.walkers.size() >= 2, "the garrison stands at the gate and walks the town")
	# The painted ground and sky (decision 0026), for every faction's town.
	for f in ["sororitas", "space_marines", "orks", "chaos"]:
		for part in ["base", "sky", "skyline", "clouds"]:
			_check(Art.tex("town", "ground_%s_%s" % [f, part]) != null, "the %s town has its painted %s" % [f, part])
	_check(tw.scene._tint != Color.WHITE, "the town takes the day's light")
	tw.scene._on_click_for_test("keep")
	await _frames(3)
	_check(tw.panel == "build", "clicking the keep opens the build list")
	await _shot_as("town_build_panel")
	# Every price carries the icons of its resources (UIKit.cost_row).
	_check(_priced(tw) >= 4, "the stronghold's prices show resource icons (%d)" % _priced(tw))
	_check(_press("Build Company Barracks"), "build barracks")
	await _frames(3)
	await _shot_as("dwelling_choice")
	_check(_press("Build it"), "the dwelling choice asks before it rules the other out")
	await _frames(3)
	_check(gs.towns_of(0)[0]["buildings"].has("dwelling_2"), "the chosen dwelling stands")
	_check(tw.panel == "", "the build list closes so the new building is seen")
	_check(tw.scene.shown.has("dwelling_2"), "the barracks stands on its plot")
	_check(tw.scene.busy(), "the barracks rises out of its dust")
	_check(tw.scene.life._doors.has("dwelling_2"), "the barracks' troops walk to its door")
	await _frames(12)
	await _shot_as("town_rising")
	tw.scene._on_click_for_test("dwelling_2")
	await _frames(2)
	_check(tw.panel == "recruit", "clicking a dwelling opens recruiting")
	_check(_press_in(tw._panel_layer, "Recruit"), "recruit")
	await _frames(3)
	await _shot_as("town_after_recruit")
	tw.close_panel()

	# Powers and relics in the stronghold: a hall teaches the visiting hero, a vault sells.
	var town: Dictionary = gs.towns_of(0)[0]
	var h: Dictionary = gs.heroes_of(0)[0]
	gs.player(0)["res"] = {"req": 60000, "prom": 60, "relics": 30}
	h["skills"]["command"] = 2
	town["built_today"] = false
	tw.refresh()
	tw.show_panel("build")
	await _frames(2)
	_check(_press("Build Reclusiam"), "build the hall of powers")
	await _frames(3)
	_check(h["powers"].has("rites_of_battle"), "the visiting hero studies in the new hall")
	_check(_find_label(main, "masters ") and _find_label(main, "Rites of Battle"), "the stronghold says what the hero learned")
	_check(tw.scene.shown.has("power_hall_1"), "the hall stands in the town")
	tw.scene._on_click_for_test("power_hall_1")
	await _frames(3)
	_check(tw.panel == "info:power_hall_1", "clicking the hall says what it does")
	_check(tw._body.get_parent().size.y >= 200.0, "the hall's picture and text can be seen (%d px)" % int(tw._body.get_parent().size.y))
	_check(tw._panel_box.get_rect().end.y <= 900.0, "the hall's window fits on the screen (ends at %d px)" % int(tw._panel_box.get_rect().end.y))
	tw.close_panel()
	town["built_today"] = false
	tw.refresh()
	tw.show_panel("build")
	await _frames(2)
	_check(_press("Build Relic Vault"), "build the relic vault")
	await _frames(3)
	tw.scene._on_click_for_test("relic_vault")
	await _frames(2)
	_check(tw.panel == "vault", "clicking the vault opens it")
	var on_sale: String = gs.vault_stock(town)[0]
	await _shot_as("town_relic_vault")
	_check(_press("Buy " + String(GameData.artifact(on_sale)["name"])), "buy a relic")
	await _frames(3)
	_check(GameState.artifacts_of(h).has(on_sale), "the hero carries the relic bought")
	tw.close_panel()
	await _frames(40)
	await _shot_as("town_grown")
	tw.show_panel("build")
	_scroll_to(tw, 0.56)
	await _frames(3)
	await _shot_as("town_dwellings")
	_scroll_to(tw, 1.0)
	await _frames(3)
	await _shot_as("town_buildings")
	await load("res://tests/ui_town.gd").new().run(self, tw)   # decision 0043: all in one Build window, close-ups, troops in town
	var own_part = TestEnv.part("res://tests/ui_own_building.gd")   # decision 0050: the faction building on its plot
	_check(own_part != null and await own_part.run(self, tw) == true, "the faction building part (tests/ui_own_building.gd) ran to its end")
	var fabric_part = TestEnv.part("res://tests/ui_town_fabric.gd")   # decision 0054: a town that holds together and lives
	_check(fabric_part != null and await fabric_part.run(self, tw) == true, "the town fabric part (tests/ui_town_fabric.gd) ran to its end")
	main._close_town()
	await _frames(3)

	# The hero screen: powers, relic slots and the pack.
	main._select_hero(h["id"], true)
	for id in ["iron_halo", "auspex", "chapter_banner", "storm_shield"]:
		gs.give_artifact(h, id)
	main._open_hero(h["id"])
	await _frames(5)
	_check(main.hero_window != null and _find_label(main, "Rites of Battle"), "hero screen shows the discipline")
	await _shot_as("hero_screen")
	_check(_missing_badges().is_empty(), "every power, relic, skill and boon has its badge: missing %s" % str(_missing_badges()))
	_check(main.hero_window.find_children("Skill_*", "", true, false).size() == h["skills"].size(), "the hero screen shows a badge for each skill")
	var worn: int = h["artifacts"].size()
	_check(_press("Take off"), "take a relic off")
	await _frames(3)
	_check(h["artifacts"].size() == worn - 1, "the relic went to the pack")
	var after_off: Array = h["artifacts"].values()
	var owned: int = GameState.artifacts_of(h).size()
	_check(_press("Wear"), "wear a relic from the pack")
	await _frames(3)
	_check(h["artifacts"].values() != after_off and GameState.artifacts_of(h).size() == owned, "a relic from the pack is worn")
	main._close_hero()
	await _frames(3)
	_check(main.modal_count == 0, "hero screen closes cleanly")

	# Walk the hero somewhere open.
	main._select_hero(h["id"], true)
	var target := Vector2i(-1, -1)
	var reach: Dictionary = gs.reachable(h)
	for c in reach:
		if not gs._is_stop(c) and reach[c] >= 8:
			target = c
			break
	main._on_hex_clicked(target)
	await _frames(3)
	await _shot_as("path_preview")
	main._on_hex_clicked(target)
	await _until(func(): return not main.busy, 300)
	_check(h["pos"] == target, "hero walked to target")

	# Lost wargear: walking onto it hands the hero a relic.
	var wargear = null
	for o in gs.data["objects"]:
		if o["type"] == "lost_wargear" and not o["cleared"]:
			wargear = o
			break
	_check(wargear != null, "the map holds lost wargear")
	if wargear != null:
		var back: Vector2i = h["pos"]
		var beside: Array = Hex.neighbors(wargear["pos"]).filter(func(c): return gs.move_cost(c) > 0 and not gs._is_stop(c))
		h["pos"] = beside[0]
		h["move_left"] = 10
		gs.update_explored(0)
		main._select_hero(h["id"], true)
		await _frames(3)
		await _shot_as("lost_wargear")
		main._move_selected([wargear["pos"]])
		await _until(func(): return _has_button("Continue"), 300)
		_check(_find_label(main, "Relic found"), "the relic is announced")
		await _shot_as("relic_found")
		_check(_press("Continue"), "relic message closes")
		await _until(func(): return not main.busy, 300)
		_check(wargear["cleared"], "the wargear is taken")
		h["pos"] = back
		main._select_hero(h["id"], true)

	# Found supplies and a captured refinery show their resources as icons.
	for kind in ["cache", "refinery"]:
		var site = null
		for o in gs.data["objects"]:
			if o["type"] == kind and not o.get("cleared", false) and int(o.get("owner", -1)) != 0:
				site = o
				break
		_check(site != null, "the map holds a %s" % kind)
		if site == null:
			continue
		var back: Vector2i = h["pos"]
		h["pos"] = Hex.neighbors(site["pos"]).filter(func(c): return gs.move_cost(c) > 0 and not gs._is_stop(c) and gs.hero_at(c) == null)[0]
		h["move_left"] = 10
		gs.update_explored(0)
		main._select_hero(h["id"], true)
		await _frames(2)
		if kind == "refinery":
			_check(String(main._describe(site["pos"])).contains("icons/prom.png"), "the map's hover text shows Promethium's icon")
			# The skirmish map's refineries are guarded (decision 0023): the hover says by whom.
			_check(not GameState.is_guarded(site) or String(main._describe(site["pos"])).contains("Guarded by"), "the hover text names a site's guards")
			main._on_hex_hovered(site["pos"])
			await _shot_as("hover_refinery")
			site["guards"] = []   # beaten, for this part of the test
		main._move_selected([site["pos"]])
		await _until(func(): return _has_button("Continue"), 300)
		var loot: Node = main.overlay.find_child("Loot", true, false)
		_check(loot != null and loot.find_children("*", "TextureRect", true, false).size() >= 1, "the %s message shows its resources as icons" % kind)
		await _shot_as("found_" + kind)
		_check(_press("Continue"), "the %s message closes" % kind)
		await _until(func(): return not main.busy, 300)
		h["pos"] = back
		main._select_hero(h["id"], true)
	# UIKit is loaded here, not named: the test script compiles before the Audio
	# autoload that UIKit uses exists.
	var kit: GDScript = load("res://scripts/ui/ui_kit.gd")
	var site_text: String = kit.res_rich("Capture for +2 Promethium per day.")
	_check(site_text.contains("[img=") and site_text.contains("icons/prom.png") and site_text.contains("+2 Promethium per day."), "an amount of Promethium in a text gets its icon")
	var bank: String = kit.res_rich("+500 Requisition per day.", "orks")
	_check(bank.contains("icons/teef.png") and bank.contains("+500 Teef per day."), "an Ork reads Teef, with a tooth")
	_check(kit.res_rich("Learn Requisition at rank 2.") == "Learn Requisition at rank 2.", "a skill's name is left alone")
	_check(String(kit.cost_bbcode({"req": 90, "prom": 1})).count("[img=") == 2, "a price in rich text has one icon per resource")
	var well: Control = kit.res_well("req", 500, 100, "Teef", "orks")
	_check(well.find_children("*", "TextureRect", true, false).any(func(r): return r.texture == Art.icon("teef")), "an Ork treasury shows teef")
	well.free()

	# A Librarian steps through the warp: Gate of Infinity asks for a hex on the map.
	_check(gs.hire_hero(town, "librarian") == "", "hire a Librarian")
	var lib: Dictionary = gs.hero_at(town["pos"])
	lib["skills"]["psychic_mastery"] = 3
	Powers.learn_all(lib)
	main._select_hero(lib["id"], true)
	await _frames(3)
	_check(_press("Cast Gate of Infinity"), "cast a map power from the hero panel")
	await _frames(3)
	_check(not main.aiming.is_empty(), "a teleport asks for a hex")
	await _shot_as("teleport_aim")
	# A click beside the marked hexes cancels, and the hero's own reach is back.
	var marked_hash: int = main.map_view.reach.hash()
	main._on_hex_clicked(lib["pos"])
	await _frames(2)
	_check(main.aiming.is_empty() and main.map_view.reach.hash() == gs.reachable(lib).hash() and main.map_view.reach.hash() != marked_hash, "a click off the marked hexes cancels the teleport")
	_check(_press("Cast Gate of Infinity"), "and it can be aimed again")
	await _frames(3)
	var landing: Array = gs.map_power_cells(lib, "gate_of_infinity")
	var before_pp := Powers.points(lib)
	main._on_hex_clicked(landing[landing.size() - 1])
	await _frames(3)
	_check(lib["pos"] == landing[landing.size() - 1] and main.aiming.is_empty(), "the Librarian arrives")
	_check(Powers.points(lib) < before_pp and not _has_button("Cast Gate of Infinity"), "the power is spent for today")
	main._select_hero(h["id"], true)
	await _frames(2)

	# Stage a battle next to a weak enemy so the report and level-up dialogs show.
	var enemy: Dictionary = gs.heroes_of(1)[0]
	# The fight marker on a planned path must not give away a hero the player cannot see.
	main.map_view.path_preview = [enemy["pos"]]
	_check(not gs.battle_preview(h, enemy["pos"]).is_empty() and not gs.visible_cells(0).has(enemy["pos"]), "the enemy hero starts out of sight")
	_check(not main.map_view.path_ends_in_fight(), "path marker hides a hero out of sight")
	main.map_view.path_preview = []
	var spot: Vector2i = h["pos"]
	var next_to: Array = Hex.neighbors(spot).filter(func(c): return gs.move_cost(c) > 0 and not gs._is_stop(c))
	enemy["pos"] = next_to[0]
	enemy["army"] = [{"unit": "gretchin", "count": 3}]
	h["army"] = [{"unit": "terminators", "count": 10}]
	h["xp"] = 900
	h["move_left"] = 10
	main.map_view.reach = gs.reachable(h)
	main.map_view.invalidate()
	main.map_view.path_preview = [enemy["pos"]]
	_check(main.map_view.path_ends_in_fight(), "path marker shows a fight with a hero in sight")
	main.map_view.path_preview = []
	main.battle_time_scale = 3.0 if shots_dir != "" else 40.0
	main._move_selected([enemy["pos"]])
	await _frames(5)
	await _shot_as("battle_preview")
	_check(_has_button("Attack!"), "attack-or-withdraw preview shown")
	_check(_press("Quick battle"), "a quick battle is offered beside the played one")
	# The person attacked is asked whether to stand or retreat (decision 0029).
	await _until(func(): return _has_button("Stand and fight"), 120)
	_check(_has_button("Retreat"), "the defender may retreat from a quick battle")
	_check(_press("Stand and fight"), "the defender stands and fights")
	await _until(func(): return _find_label(main, "Round"), 300)
	await _frames(20)
	await _shot_as("battle_scene")
	await _until(func(): return _has_button("Continue  [Space]"), 3000)
	await _frames(10)
	await _shot_as("battle_summary")
	_check(_press("Continue  [Space]"), "casualty summary in the battle scene")
	await _until(func(): return _has_button("Show battle log"), 300)
	await _shot_as("battle_report")
	_check(_press("Show battle log"), "battle report shown")
	await _frames(3)
	await _shot_as("battle_log")
	_press("Close")
	await _frames(3)
	_check(_press("Continue"), "hero slain message")
	await _frames(3)
	await _shot_as("level_up")
	_check(_press_first_dialog_option(), "level-up choice")
	await _until(func(): return not main.busy, 300)
	_check(not enemy["alive"], "enemy hero defeated")
	_check(h["level"] == 2, "hero reached level 2")
	await _shot_as("after_battle")

	h["skills"] = {"close_combat": 2, "fortitude": 2}
	main.refresh_hud()
	await _frames(3)
	_check(_find_label(main, "Chapter Champion"), "hero panel shows the advanced title")
	await _shot_as("hero_title")

	main._end_turn()
	await _frames(5)
	_check(_press("Begin turn"), "second player's handover")
	await _frames(5)
	_check(gs.current_index() == 1, "player 2's turn")
	await _shot_as("player2_news")
	_check(_find_label(main, "While you were away"), "player 2 is told their hero fell")
	_check(_press("Watch the battle"), "player 2 can watch the battle they lost")
	await _until(func(): return _find_label(main, "Round"), 300)
	await _frames(10)
	await _shot_as("player2_replay")
	await _until(func(): return _has_button("Continue  [Space]"), 3000)
	await _shot_as("player2_replay_summary")
	_check(_press("Continue  [Space]"), "replay ends in its summary")
	await _frames(5)
	_check(main.modal_count == 0, "no dialog left after the replay")
	await _shot_as("player2")

	# The play-test of 2026-12-11, F02 F03 F04 F05 F06 F07 F08 F21: tests/playtest_fixes.gd.
	var fixes_part = TestEnv.part("res://tests/playtest_fixes.gd")
	_check(fixes_part != null, "tests/playtest_fixes.gd compiles")
	if fixes_part != null:
		_check(await fixes_part.run(self) == true, "the play-test fixes ran to their end")

	# Save slots, settings, codex, spellbook, hints and the war record: tests/ui_extras.gd.
	var extras_part = TestEnv.part("res://tests/ui_extras.gd")
	_check(extras_part != null, "tests/ui_extras.gd compiles")
	var extras = false
	if extras_part != null:
		extras = await extras_part.run(self)
	_check(extras == true, "the part of saves, settings, codex and spellbook ran to its end")
	# The play-test of the evening build of 2026-12-12: tests/playtest_evening_fixes.gd.
	var evening_part = TestEnv.part("res://tests/playtest_evening_fixes.gd")
	_check(evening_part != null, "tests/playtest_evening_fixes.gd compiles")
	if evening_part != null:
		_check(await evening_part.run(self) == true, "the evening play-test fixes ran to their end")
	var clicks_part = TestEnv.part("res://tests/ui_map_clicks.gd")
	_check(clicks_part != null, "tests/ui_map_clicks.gd compiles")
	var clicks = false
	if clicks_part != null:
		clicks = await clicks_part.run(self)
	_check(clicks == true, "the map's clicks (tests/ui_map_clicks.gd) ran to their end")
	var breath_part = TestEnv.part("res://tests/ui_map_breath.gd")
	_check(breath_part != null, "tests/ui_map_breath.gd compiles")
	var breath = false
	if breath_part != null:
		breath = await breath_part.run(self)
	_check(breath == true, "the map's breath (tests/ui_map_breath.gd) ran to its end")
	# Roaming bands, flee or join (decision 0049): tests/ui_bands.gd.
	var bands_part = TestEnv.part("res://tests/ui_bands.gd")
	_check(bands_part != null, "tests/ui_bands.gd compiles")
	if bands_part != null:
		_check(await bands_part.run(self) == true, "the part of roaming bands ran to its end")
	# The play-test of the evening build, fixed the night after (F28 F29 F30): tests/playtest_night_fixes.gd.
	var night_part = TestEnv.part("res://tests/playtest_night_fixes.gd")
	_check(night_part != null and await night_part.run(self) == true, "the night's play-test fixes (tests/playtest_night_fixes.gd) ran to their end")
	var livery_part = TestEnv.part("res://tests/ui_liveries.gd")   # decision 0053: liveries and flavour lines
	_check(livery_part != null and await livery_part.run(self) == true, "the liveries and flavour part (tests/ui_liveries.gd) ran to its end")
	# The triumph part ends the game: it comes last before the campaign.
	var triumph_part = TestEnv.part("res://tests/ui_triumph.gd")
	_check(triumph_part != null, "tests/ui_triumph.gd compiles")
	var triumphed = false
	if triumph_part != null:
		triumphed = await triumph_part.run(self)
	_check(triumphed == true, "the triumph part ran to its end")

	# The campaign has its own part: tests/ui_campaign.gd.
	var campaign_part = TestEnv.part("res://tests/ui_campaign.gd")
	_check(campaign_part != null, "tests/ui_campaign.gd compiles")
	if campaign_part != null:
		await campaign_part.run(self)

	# Build number, F8 feedback and the self-test (decision 0040): tests/ui_feedback.gd.
	var feedback_part = TestEnv.part("res://tests/ui_feedback.gd")
	_check(feedback_part != null, "tests/ui_feedback.gd compiles")
	if feedback_part != null:
		_check(await feedback_part.run(self) == true, "the part of feedback and the self-test ran to its end")

	# What's new and its showcases (decision 0056): tests/ui_showcase.gd.
	var showcase_part = TestEnv.part("res://tests/ui_showcase.gd")
	_check(showcase_part != null and await showcase_part.run(self) == true, "the part of What's new and its showcases ran to its end")

	_ok = env.finish() and _ok
	print("UI SMOKE %s" % ("PASSED" if _ok else "FAILED"))
	quit(0 if _ok else 1)


## Badges (decision 0028) that tools/art/badges.py has not drawn: "kind/id".
func _missing_badges() -> Array:
	var want := {"power": GameData.powers.keys(), "relic": GameData.artifacts.keys(), "skill": GameData.skills.keys(),
		"boon": GameData.chaos_boons["boons"].keys()}
	var out: Array = []
	for kind: String in want:
		for id in want[kind]:
			if not ResourceLoader.exists("res://assets/gen/icons/badges/%s_%s.png" % [kind, id]):
				out.append("%s/%s" % [kind, id])
	return out


func _check(cond: bool, what: String) -> void:
	if not cond:
		_ok = false
		printerr("UI FAIL: " + what)


func _frames(n: int) -> void:
	for i in n:
		await process_frame


func _until(cond: Callable, max_frames: int) -> void:
	for i in max_frames:
		if cond.call():
			return
		await process_frame


func _shot_as(name: String) -> void:
	if shots_dir == "":
		return
	await _frames(2)
	_shot += 1
	var img := root.get_texture().get_image()
	img.save_png("%s/%02d_%s.png" % [shots_dir, _shot, name])


## Scrolls the first scroll area under `node` to a share of its length (1.0 = the end).
func _scroll_to(node: Node, share: float) -> void:
	for c in node.get_children():
		if c is ScrollContainer:
			var bar: VScrollBar = c.get_v_scroll_bar()
			c.scroll_vertical = int((bar.max_value - bar.page) * share)
			return
		_scroll_to(c, share)


## Empty army places (UIKit.empty_slot) under `node`.
func _empty_places(node: Node) -> int:
	var n := 0
	for c in node.find_children("*", "Control", true, false):
		if c.tooltip_text == "An empty place in the army.":
			n += 1
	return n


func _buttons(node: Node, out: Array) -> void:
	for c in node.get_children():
		if c is Button and c.is_visible_in_tree() and not c.disabled:
			out.append(c)
		_buttons(c, out)


func _has_button(prefix: String) -> bool:
	var all: Array = []
	_buttons(root, all)
	return all.any(func(b): return b.text.begins_with(prefix))


## Presses the first visible button under `node` whose text starts with `prefix`.
func _press_in(node: Node, prefix: String) -> bool:
	var all: Array = []
	_buttons(node, all)
	for b in all:
		if b.text.begins_with(prefix):
			b.pressed.emit()
			return true
	return false


func _press(prefix: String) -> bool:
	var all: Array = []
	_buttons(root, all)
	for b in all:
		if b.text.begins_with(prefix):
			b.pressed.emit()
			return true
	return false


## Presses the first option of the newest dialog.
func _press_first_dialog_option() -> bool:
	var overlay: Node = main.overlay
	if overlay.get_child_count() == 0:
		return false
	var all: Array = []
	_buttons(overlay.get_child(overlay.get_child_count() - 1), all)
	if all.is_empty():
		return false
	all[0].pressed.emit()
	return true


## How many prices under `node` show resource icons (UIKit.cost_row rows).
func _priced(node: Node) -> int:
	var n := 0
	if String(node.name).contains("Cost") and node is HBoxContainer and not node.find_children("*", "TextureRect", true, false).is_empty():
		n += 1
	for c in node.get_children():
		n += _priced(c)
	return n


func _find_label(node: Node, text: String) -> bool:
	if node is Label and text in node.text:
		return true
	for c in node.get_children():
		if _find_label(c, text):
			return true
	return false
