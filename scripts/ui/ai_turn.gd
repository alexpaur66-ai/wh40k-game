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
	var humans := AIPlayer.humans(gs)
	var watcher: int = humans[0] if humans.size() == 1 else -1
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
			if watcher >= 0 and int(battle["defender"]["player"]) == watcher:
				var hero = gs.hero_by_id(step["hero_id"])
				if hero != null:
					main._follow_hero(hero)
				banner.visible = false
				events = await main._run_battle(battle, false)
				if main.gs != gs:
					break
				_forget_report(gs, watcher)   # the person has just watched it
				ai.after_battle()             # may add a line from the victor: that one stays
				banner.visible = true
			else:
				events = ai.battle_done(battle, quiet.resolve_now(battle))
			# The victor's line belongs to this battle's hero, not to whoever steps next.
			var won_line := ai.take_said()
			if watcher >= 0 and won_line != "":
				_speak(banner, gs.hero_by_id(step["hero_id"]), won_line)
			if watcher >= 0:
				sight = gs.visible_cells(watcher)
			main.map_view.invalidate()
			over = await _show(main, gs, events, watcher >= 0 and int(battle["defender"]["player"]) == watcher)
		else:
			over = await _show(main, gs, step["events"], false)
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


## Shows what a person must see of the computer's events: the report of a battle they
## fought (`fought`), and the end of the game. Returns true when the game is over.
static func _show(main, gs: GameState, events: Array, fought: bool) -> bool:
	for e in events:
		if main.gs != gs:
			return true
		match String(e["type"]):
			"battle_report":
				if fought:
					# The report is worded for the attacker; the person here defended.
					var mine: Dictionary = e.duplicate()
					mine["title"] = "Defeat" if e["result"]["winner"] == "attacker" else "Victory!"
					await main._battle_report(mine)
			"game_over":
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
