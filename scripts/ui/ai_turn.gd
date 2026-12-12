class_name AITurn
extends RefCounted
## Shows a computer player's turn on the game screen (the brain is scripts/core/ai_player.gd).
##
## With one person in the game the map stays open on that person's side: the computer's
## heroes are seen marching wherever the person has sight, and an attack on the person
## is fought on screen, watched from the defender's side. A game that opens on the
## computer's move (the computer is the first player, or a campaign chapter in which it
## moves first) opens on the person's side as well. With several people at the PC
## the map stays hidden, and attacks reach them as news and replays at their next turn,
## the same way another person's attacks do.

const BUDGET_MSEC := 12   # thinking per frame before the screen gets a turn


## Plays the current computer player's turn, ends it and hands over to the next player.
static func run(main) -> void:
	var gs: GameState = main.gs
	var me := gs.current_index()
	# One person, or people who are all allies, watch the map; others look away.
	var watcher := AIPlayer.watcher(gs)
	main.busy = true
	main.map_view.selected_hero_id = -1
	main.map_view.reach = {}
	if watcher >= 0:
		main.map_view.viewer = watcher
		main.map_view.visible = true
		main.hud.visible = true
	else:
		main.map_view.visible = false
		main.hud.visible = false
	main.map_view.invalidate()
	if watcher >= 0 and main.top_name.text == "":
		main.open_on_side(watcher)   # the game opens on the computer's move: the screen is the person's from the start
	var banner := _banner(main, gs.player(me))
	await main.get_tree().process_frame

	var ai := AIPlayer.new(gs, me)
	var quiet := AutoResolver.new()
	var sight: Dictionary = gs.visible_cells(watcher) if watcher >= 0 else {}
	var over := false
	var tick := Time.get_ticks_msec()
	ai.start_turn()
	while true:
		var step := ai.next_step()
		if main.gs != gs:
			break   # the game was left while a battle played
		if step.is_empty():
			break
		if watcher >= 0 and String(step.get("say", "")) != "":
			_speak(banner, gs.hero_by_id(step["hero_id"]), String(step["say"]))
		if step["kind"] == "battle":
			var battle: Dictionary = step["battle"]
			var events: Array = []
			var defender := int(battle["defender"]["player"])
			if watcher >= 0 and defender >= 0 and not AIPlayer.is_ai(gs, defender) and gs.allied(defender, watcher):
				var hero = gs.hero_by_id(step["hero_id"])
				if hero != null:
					main._follow_hero(hero)
				banner.visible = false
				events = await main._run_battle(battle, false)
				if main.gs != gs:
					break
				_forget_report(gs, defender)   # the person has just watched it
				ai.after_battle()             # may add a line from the victor: that one stays
				banner.visible = true
			else:
				var fled := AIPlayer.pre_battle_retreat(gs, battle)
				if fled.is_empty() and defender >= 0 and not AIPlayer.is_ai(gs, defender) and GameState.can_retreat(battle, "defender"):
					banner.visible = false
					fled = await _ask_retreat(main, gs, battle)
					banner.visible = true
					if main.gs != gs:
						break
				events = ai.battle_done(battle, fled if not fled.is_empty() else quiet.resolve_now(battle))
			# The victor's line belongs to this battle's hero, not to whoever steps next.
			var won_line := ai.take_said()
			if watcher >= 0 and won_line != "":
				_speak(banner, gs.hero_by_id(step["hero_id"]), won_line)
			if watcher >= 0:
				sight = gs.visible_cells(watcher)
			main.map_view.invalidate()
			over = await _show(main, gs, events, watcher >= 0 and defender >= 0 and not AIPlayer.is_ai(gs, defender) and gs.allied(defender, watcher), watcher)
		else:
			over = await _show(main, gs, step["events"], false, watcher)
			if not over and watcher >= 0 and (sight.has(step["from"]) or sight.has(step["to"])):
				var hero = gs.hero_by_id(step["hero_id"])
				main.map_view.invalidate()
				if hero != null and sight.has(step["to"]):
					main._follow_hero(hero)
				Audio.sfx("march", -8.0)
				if hero != null:
					await main._await_march(hero)
				else:
					await main.get_tree().create_timer(main.STEP_DELAY).timeout
				tick = Time.get_ticks_msec()
		if over or main.gs != gs:
			break
		if Time.get_ticks_msec() - tick > BUDGET_MSEC:
			await main.get_tree().process_frame
			tick = Time.get_ticks_msec()
	if is_instance_valid(banner):
		banner.queue_free()
	main.busy = false
	if over or main.gs != gs or gs.is_game_over():
		return
	var flags := gs.end_turn()
	main.show_handover(flags["new_week"])


## A person attacked while the map stays hidden (people of different sides at this PC)
## is still asked whether to retreat (decision 0029), on a screen that shows nothing of
## the map. Standing, the battle is fought out of sight and reported as news, as before.
## Returns the retreat's result, or {} to stand and fight.
static func _ask_retreat(main, gs: GameState, battle: Dictionary) -> Dictionary:
	var d: Dictionary = battle["defender"]
	var who: String = gs.player(int(d["player"]))["name"]
	var hero_name := String(d["hero"]["name"])
	var foe: String = String(battle["attacker"]["hero"]["name"]) if battle["attacker"]["hero"] != null else "The enemy"
	var text := "[center]%s attacks %s and their army.\n[color=#9a917f]Stand and fight, or retreat: %s escapes to the %s, and the army is lost.[/color][/center]" % [foe, hero_name, hero_name, d["retreat"]]
	Audio.sfx("battle_horn")
	Hints.show_to(main, "retreat_question", int(d["player"]))
	var pick: int = await main.dialog("%s: to arms!" % who, text, ["Stand and fight", "Retreat"], 620, true)
	return GameState.retreat_result(battle, "defender") if pick == 1 else {}


## Shows what a person must see of the computer's events: the report of a battle they
## fought (`fought`), the fall of a stronghold of the side watching (`watcher`, -1 for none:
## its banners come down, decision 0037), and the end of the game. Returns true when the game
## is over.
static func _show(main, gs: GameState, events: Array, fought: bool, watcher := -1) -> bool:
	for e in events:
		if main.gs != gs:
			return true
		match String(e["type"]):
			"message":
				var lost_by := int(e.get("from", -1))
				if e.has("town_id") and watcher >= 0 and lost_by >= 0 and not AIPlayer.is_ai(gs, lost_by) and gs.allied(lost_by, watcher):
					await Triumph.play_fall(main, gs, e, true)
			"battle_report":
				if fought:
					# The report is worded for the attacker; the person here defended.
					var mine: Dictionary = e.duplicate()
					mine["title"] = "Defeat" if e["result"]["winner"] == "attacker" else "Victory!"
					await main._battle_report(mine)
			"game_over":
				Hints.clear()   # no hint stays over the end of the game
				main.busy = false
				await main._game_over(e["winner"])
				return true
	return false


## Drops the news line and the replay GameState queued for the defender of the battle
## that was just watched.
static func _forget_report(gs: GameState, player_index: int) -> void:
	var p: Dictionary = gs.player(player_index)
	if not p.get("news", []).is_empty():
		p["news"].pop_back()
	if not p.get("replays", []).is_empty():
		p["replays"].pop_back()


static func _banner(main, player: Dictionary) -> Control:
	var holder := CenterContainer.new()
	holder.theme = UIKit.theme()
	holder.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	holder.offset_top = main.TOP_BAR_H + 14
	holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var panel := UIKit.panel()
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	holder.add_child(panel)
	var row := UIKit.hbox(10)
	panel.add_child(row)
	var em := TextureRect.new()
	em.texture = Art.emblem(player["faction"])
	em.custom_minimum_size = Vector2(30, 30)
	em.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	em.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	row.add_child(em)
	var col := UIKit.vbox(2)
	row.add_child(col)
	col.add_child(UIKit.label("%s is on the march..." % player["name"], 20, UIKit.GOLD))
	var said := UIKit.label("", 16)
	said.visible = false
	col.add_child(said)
	holder.set_meta("said", said)
	main.overlay.add_child(holder)
	return holder


## Shows a line the computer has just spoken to the person, under the banner's title.
static func _speak(banner: Control, hero, line: String) -> void:
	if not is_instance_valid(banner) or not banner.has_meta("said"):
		return
	var said: Label = banner.get_meta("said")
	said.text = "%s: \"%s\"" % [hero["name"], line] if hero != null else "\"%s\"" % line
	said.visible = true
