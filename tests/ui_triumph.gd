extends RefCounted
## Part of the UI smoke test for decision 0037, triumph and ruin: a stronghold flies its holder's
## banners; a stronghold taken plays its fall (the old banners down, the taker's up, the taker's
## hero marching in); the side that loses one to the computer sees it fall; and a war won plays
## the victor's triumph before the victory and the war record. Run by tests/ui_smoke.gd after the
## extras part; `t` is that script, which has the helpers. A game of two people is open; this part
## ends it.

var t
var main: Node
var _errors := ErrorCounter.new()


class ErrorCounter:
	extends Logger
	var count := 0

	func _log_error(_function: String, _file: String, _line: int, _code: String, _rationale: String, _editor_notify: bool, error_type: int, _script_backtraces: Array[ScriptBacktrace]) -> void:
		if error_type == ERROR_TYPE_SCRIPT:
			count += 1


func run(smoke) -> bool:
	t = smoke
	main = t.main
	OS.add_logger(_errors)
	var gs: GameState = main.gs
	t._check(gs != null and main.modal_count == 0, "a game is open for the triumph part")
	if gs == null:
		return false
	# Scripts that drive the game skip the scenes unless they ask for them (Triumph.plays).
	var triumph = load("res://scripts/ui/triumph.gd")
	t._check(not triumph.plays(), "the scenes stay out of the way of the other tests")
	triumph.wanted = true
	var me := gs.current_index()
	var foe := -1
	for i in gs.data["players"].size():
		if i != me and gs.is_foe(me, i) and not gs.towns_of(i).is_empty():
			foe = i
	t._check(foe >= 0, "a foe who holds a stronghold")
	if foe < 0:
		return false
	var mine := String(gs.player(me)["faction"])
	var theirs := String(gs.player(foe)["faction"])

	# A stronghold flies its holder's banners, at the gate and on the walls.
	var home: Dictionary = gs.towns_of(me)[0]
	main._open_town(home["id"])
	await t._frames(3)
	t._check(main.town_window != null and main.town_window.scene.life.flag == mine and main.town_window.scene.life.standards.size() == 2,
		"the stronghold flies its holder's banners on two standards at the gate")
	main._close_town()
	await t._frames(3)

	# The side that loses a stronghold to the computer sees its banners come down.
	var lost := {"type": "message", "title": "Stronghold taken", "text": "The %s now flies the banner of %s." % [home["name"], gs.player(foe)["name"]],
		"town_id": home["id"], "from": me, "to": foe}
	var ai_turn = load("res://scripts/ui/ai_turn.gd")
	ai_turn._show(main, gs, [lost], false, me)
	await t._frames(1)
	var seen := _scene()
	t._check(seen != null and seen._title != null and seen._title.text == "Stronghold lost" and seen.scene.life.old_flag == mine and seen.scene.life.flag == theirs,
		"the person who lost a stronghold to the computer sees its banners come down and the foe's go up")
	if seen != null:
		seen._auto_end = seen._t   # as if its time had run out
	await t._until(func(): return main.overlay.find_children("*", "Triumph", true, false).is_empty() and main.modal_count == 0, 120)
	t._check(_scene() == null and main.modal_count == 0, "the fall ends by itself")

	# The fall: our hero walks into the enemy's last stronghold, left empty.
	for h: Dictionary in gs.heroes_of(foe):
		gs._kill_hero(h)
	var town: Dictionary = gs.towns_of(foe)[0]
	town["garrison"] = []
	town["buildings"] = ["dwelling_1", "walls"]
	var beside := Vector2i(-1, -1)
	for n in Hex.neighbors(town["pos"]):
		if gs.move_cost(n) > 0 and not gs._is_stop(n) and gs.hero_at(n) == null:
			beside = n
	t._check(beside != Vector2i(-1, -1), "a place beside the enemy stronghold")
	var living: Array = gs.heroes_of(me).filter(func(h): return h["alive"])
	var hero: Dictionary = living[0] if not living.is_empty() else gs._create_hero(me, String(GameData.factions[mine]["hero_classes"][0]), beside)
	var troops: Array = GameData.factions[mine]["units"]
	hero["army"] = [{"unit": troops[0], "count": 12}, {"unit": troops[1], "count": 5}, {"unit": troops[3], "count": 1}]
	hero["pos"] = beside
	hero["move_left"] = 20
	var res := gs.move_hero(hero, [town["pos"]])
	t._check(res["battle"] == null and int(town["owner"]) == me, "the empty stronghold is taken")
	main.show_events(res["events"])   # not awaited: the scene is looked at while it plays
	await t._frames(1)
	var fall := _scene()
	t._check(fall != null and fall._title != null and fall._title.text == "Stronghold taken", "taking a stronghold plays its fall")
	if fall != null:
		var life = fall.scene.life
		t._check(life.old_flag == theirs and life.flag == mine and life.fall_t >= 0.0, "its banners come down and ours go up")
		t._check(life.banners != null and life._poles == 8, "on the six wall towers and the two standards")
		t._check(not life.marchers.is_empty() and life.marchers[0].hero, "our hero marches in")
	await t._frames(50)
	await t._shot_as("stronghold_falls")
	if fall != null and is_instance_valid(fall):
		fall._end()
	# Gone from the tree before anything is pressed: its own Continue must not be the one found.
	await t._until(func(): return main.overlay.find_children("*", "Triumph", true, false).is_empty(), 60)
	await t._until(func(): return t._find_label(main, "Eliminated"), 900)
	t._check(t._find_label(main, "Eliminated") and _scene() == null, "then the foe is told to be eliminated")
	# A hint left on screen when the war ends does not stay over the triumph and the victory.
	var prefs = load("res://scripts/ui/prefs.gd")
	var unseen: Array = Hints.texts().keys().filter(func(id): return Hints.texts()[id] is Dictionary and not prefs.hints_seen(String(gs.player(me)["name"])).has(id))
	if not unseen.is_empty():
		Hints.show(main, String(unseen[0]))
	await t._frames(2)
	var hinted := Hints.showing()
	t._check(hinted or unseen.is_empty(), "a hint is up as the war ends")
	t._check(t._press("Continue"), "and that is read")

	# The triumph, then the victory and the war record.
	await t._until(func(): return _scene() != null, 300)
	await t._frames(1)
	var tri := _scene()
	t._check(tri != null and tri._title != null and tri._title.text == "The Triumph of %s" % gs.player(me)["name"], "the war won plays the victor's triumph")
	if tri != null:
		var life = tri.scene.life
		t._check(life.pageant and life.marchers.size() >= 2 and life.marchers.any(func(m): return m.hero), "the victor's host marches, its hero in front")
		t._check(life.marchers.any(func(m): return m.standard == mine), "its standards high")
		t._check(life.marchers.any(func(m): return m.cheer) or life.units.is_empty(), "the garrison lines the road")
		t._check(tri.scene.town_name == String(home["name"]) or gs.towns_of(me).any(func(x): return x["name"] == tri.scene.town_name), "in a stronghold of the victor")
		await t._frames(240)
		await t._shot_as("triumph")
		if is_instance_valid(tri):
			tri._end()
	await t._until(func(): return t._has_button("The war record"), 900)
	t._check(t._has_button("The war record") and t._find_label(main, "Victory"), "then the victory")
	t._check(not Hints.showing(), "with no hint over it (one was up before: %s)" % hinted)
	t._check(t._press("The war record"), "and the war record")
	await t._frames(5)
	t._check(not main.overlay.find_children("*", "WarRecordWindow", true, false).is_empty(), "the war record opens after the triumph")
	t._check(t._press("Main menu"), "and closes to the main menu")
	await t._until(func(): return main.gs == null and main.modal_count == 0, 120)
	await t._frames(5)   # the closed windows leave the tree before the campaign part counts them
	t._check(main.gs == null and main.modal_count == 0, "the game is over and nothing is left open")
	# The war record names every ally who won (play-test finding F11).
	var team_setups: Array = []
	for i in 4:
		team_setups.append({"name": ["Red", "Blue", "Green", "Black"][i], "faction": ["sororitas", "space_marines", "orks", "chaos"][i], "seat": i, "team": [0, 0, 1, 1][i]})
	var team_game := GameState.new_game("four_spires", team_setups, 5)
	team_game.data["winners"] = [0, 1]
	var won: String = load("res://scripts/ui/war_record_window.gd").won_line(team_game, 1)
	t._check(won.begins_with("Red (Adepta Sororitas) and Blue (") and "won together on" in won, "the war record names both allies who won (%s)" % won)
	# A triumph of allies is one side's host: its hero, faction and stronghold (play-test T1), and
	# the deeds of both.
	team_game.heroes_of(0)[0]["level"] = 5
	WarRecord.side(team_game, 0)["battles_won"] = 2
	WarRecord.side(team_game, 1)["battles_won"] = 3
	for w in [0, 1]:
		var lead: int = triumph.lead_of(team_game, w)
		var champ = triumph.champion_of(team_game, lead)
		var stronghold: Dictionary = triumph.home_of(team_game, lead)
		var said: Array = triumph.herald_lines(team_game, lead, champ, stronghold)
		var fname := String(GameData.factions[team_game.player(lead)["faction"]]["name"])
		t._check(lead == w and champ != null and int(champ["owner"]) == lead and String(said[1]).begins_with(String(champ["name"]))
			and ("host of the %s through the %s" % [fname, stronghold["name"]]) in String(said[1]) and String(said[0]) == "The Triumph of Red and Blue"
			and "won 5 battles" in String(said[2]), "the triumph of allies won by seat %d is that side's own host: %s" % [w, str(said.slice(0, 3))])
	# The herald reads the champion's newest epithet (decision 0035).
	var famed = triumph.champion_of(team_game, 0)
	var deed: Dictionary = Epithets.deeds()[0]
	famed["epithets"] = [String(deed["id"])]
	var hailed: Array = triumph.herald_lines(team_game, 0, famed, triumph.home_of(team_game, 0))
	var epithet := Epithets.name_of(String(deed["id"]), "sororitas")
	t._check(epithet != "" and String(hailed[1]).begins_with("%s, %s, at level" % [famed["name"], epithet]), "the herald hails the champion by the newest epithet: %s" % hailed[1])
	t._check(_errors.count == 0, "no script errors in the triumph part (%d)" % _errors.count)
	triumph.wanted = false
	OS.remove_logger(_errors)
	return true


## The triumph or fall on screen, or null.
func _scene() -> Node:
	var found: Array = main.overlay.find_children("*", "Triumph", true, false)
	for n in found:
		if is_instance_valid(n) and not n.is_queued_for_deletion() and not n._ended:
			return n
	return null
