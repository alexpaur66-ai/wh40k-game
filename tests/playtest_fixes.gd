extends RefCounted
## Checks for the small fixes from the play-test of 11 December 2026
## (/mnt/project-files/testing/2026-12-11-play-test/findings.md, F02 F03 F05 F06 F07 F08 F21).
## `rules(t)` is called by tests/run_tests.gd (test_battle_preview_and_events), `run(smoke)`
## by tests/ui_smoke.gd on player 2's turn, with the map open and nothing over it; it
## leaves the game as it found it.

var t
var main: Node


# --- Rules -----------------------------------------------------------------------------------

## F05: the threat word weighs the troops a fight costs, not only whether the hero lives.
## Returns true once every check has run.
func rules(runner) -> bool:
	runner.check(_word(1.0, 0.1) == "Easy", "a cheap sure win is easy")
	runner.check(_word(1.0, 0.3) == "Favourable", "a sure win costing 30% of the troops is not easy")
	runner.check(_word(1.0, 0.64) == "Even", "a sure win costing 64% of the troops is no better than even (play-test F05)")
	runner.check(_word(0.2, 0.9) == "Risky" and _word(0.0, 0.0) == "Deadly", "losses never raise the word")
	runner.check(GameState.threat_word(0.8) == "Favourable", "without losses the word is the old one")
	# The case of the play-test: a level 1 Canoness with two Battle Sisters against the
	# hab-block's three bands of plague zombies wins every time and loses most of the troops.
	var gs := GameState.new_game("ember_reach", [{"name": "Red", "faction": "sororitas"}, {"name": "Blue", "faction": "orks"}], 1234)
	var a: Dictionary = gs.heroes_of(0)[0]
	a["army"] = [{"unit": "battle_sisters", "count": 2}]
	var lair: Dictionary = gs.data["objects"].filter(func(o): return o["type"] == "hab_outbreak")[0]
	var fc := GameState.battle_forecast(gs.battle_preview(a, lair["pos"]))
	runner.check(float(fc["safe"]) >= 0.95 and float(fc["losses"]) > 0.5, "the play-test's fight is won safely at a heavy cost (%s)" % fc)
	var th := gs.threat_at(a, lair["pos"])
	runner.check(String(th.get("word", "")) == "Even", "the map's threat badge calls it even, not easy (%s)" % th)
	return true


## GameState.threat_word with the losses, called by name so that this file also loads where
## the word knows only the odds (and the checks then fail one by one).
func _word(odds: float, losses: float) -> Variant:
	return load("res://scripts/core/game_state.gd").call("threat_word", odds, losses)


# --- Through the screens ---------------------------------------------------------------------

func run(smoke) -> bool:
	t = smoke
	main = t.main
	var gs: GameState = main.gs
	t._check(gs != null and main.modal_count == 0 and not main.busy, "the play-test checks start on an idle map")
	if gs == null:
		return false
	await _guard_words(gs)
	await _bottom_bar()
	await _hero_panel(gs)
	await _saves_refused(gs)
	await _escape_in_dialogs(gs)
	t._check(main.modal_count == 0 and not main.busy, "the play-test checks leave nothing open")
	return true


## F06: a lair's guards are named once per kind of unit, with how many bands they stand in.
func _guard_words(gs: GameState) -> void:
	var lair: Dictionary = {}
	for o in gs.data["objects"]:
		if GameData.object_def(o["type"])["kind"] == "lair" and not o["cleared"] and not o["guards"].is_empty() and gs.player(gs.current_index())["explored"].has(o["pos"]):
			lair = o
			break
	t._check(not lair.is_empty(), "a lair in sight to describe")
	if lair.is_empty():
		return
	var kept: Array = lair["guards"].duplicate(true)
	var unit := String(kept[0]["unit"])
	var name := String(GameData.unit(unit)["name"])
	lair["guards"] = [{"unit": unit, "count": 8}, {"unit": unit, "count": 8}, {"unit": unit, "count": 8}]
	var text: String = main._describe(lair["pos"])
	t._check(text.count(name) == 1, "the status line names a guard once, not once per band (play-test F06): %s" % text)
	t._check(text.contains("Lots of %s in three bands" % name), "the status line says how many guards there are and in how many bands: %s" % text)
	lair["guards"] = kept


## F07: a long status line wraps or is cut; the bar's buttons stay on the screen.
func _bottom_bar() -> void:
	main.hover_label.text = "Ash Plains (move cost 2)   ·   " + "Several Plague Zombies, ".repeat(12) + "and more."
	await t._frames(3)
	var width: float = main.get_viewport().get_visible_rect().size.x
	var all: Array = []
	t._buttons(main.hud, all)
	var end_turn: Button = null
	for b: Button in all:
		if b.text.begins_with("End turn"):
			end_turn = b
	t._check(end_turn != null, "the End turn button is on the bar")
	if end_turn != null:
		t._check(end_turn.get_global_rect().end.x <= width + 0.5, "a long status line leaves End turn on the screen (play-test F07): its right edge %d of %d" % [int(end_turn.get_global_rect().end.x), int(width)])
	main.hover_label.text = ""


## F08: while the hero panel goes on below its edge, its bottom fades into the panel; scrolled
## to the end, it does not.
func _hero_panel(gs: GameState) -> void:
	var fade: Control = main.hud.find_child("HeroScrollFade", true, false)
	var scroll: ScrollContainer = main.hud.find_child("HeroScroll", true, false)
	t._check(fade != null and scroll != null, "the hero panel has a fade at its bottom (play-test F08)")
	if fade == null or scroll == null:
		return
	# Enough lines to go past the edge at any window size (headless, the window is 1600 high).
	var filler := UIKit.vbox(6)
	for i in 150:
		filler.add_child(UIKit.label("line %d" % i, 15))
	main.hero_body.add_child(filler)
	scroll.scroll_vertical = 0
	await t._frames(4)
	t._check(fade.visible and fade.size.y == scroll.size.y, "the fade shows over the panel's bottom while more of it lies below")
	scroll.scroll_vertical = int(scroll.get_v_scroll_bar().max_value)
	await t._frames(4)
	t._check(not fade.visible, "the fade goes when the panel is scrolled to its end")
	filler.queue_free()
	scroll.scroll_vertical = 0
	main.refresh_hud()
	await t._frames(2)


## F02: F5 and the save button say why they cannot save, with the deny sound; nothing is saved.
func _saves_refused(gs: GameState) -> void:
	var before: Dictionary = SaveSlots.read_info("quick")
	var audio: Node = main.get_node("/root/Audio")
	# While a hero marches (busy).
	_clear_toast(audio)
	main.busy = true
	main._quick_save()
	t._check(_toast(audio).begins_with("Cannot save now") and _toast(audio).contains("march"), "F5 during a march says why it cannot save (play-test F02): '%s'" % _toast(audio))
	_clear_toast(audio)
	main._on_save()
	await t._frames(2)
	t._check(main.modal_count == 0 and _toast(audio).begins_with("Cannot save now"), "the save button during a march says why it cannot save, and opens nothing")
	main.busy = false
	# With a window open: the key reaches the game although the map is covered.
	main._open_first_town()
	await t._frames(3)
	t._check(main.modal_count == 1, "the stronghold is open")
	_clear_toast(audio)
	_key(KEY_F5)
	await t._frames(2)
	t._check(_toast(audio) == "Cannot save now:\nclose the window first", "F5 in the stronghold says to close it first: '%s'" % _toast(audio))
	_key(KEY_ESCAPE)
	await t._frames(3)
	t._check(main.modal_count == 0, "the stronghold closes on Escape")
	t._check(SaveSlots.read_info("quick") == before, "no save was written while saving was refused")
	# With nothing in the way, F5 saves as before.
	_clear_toast(audio)
	_key(KEY_F5)
	await t._frames(2)
	t._check(_toast(audio) == "Quick saved" and main.save_refusal() == "", "F5 on the open map quick-saves: '%s'" % _toast(audio))


## F03: Escape withdraws at the attack question and closes the battle report; a window with
## one button closes on Escape; one with a real choice and no way out keeps waiting; Escape
## closes only the top window.
func _escape_in_dialogs(gs: GameState) -> void:
	var heroes: Array = gs.data["heroes"].filter(func(x): return x["alive"])
	t._check(not heroes.is_empty(), "a hero to ask about a battle")
	if heroes.is_empty():
		return
	var h: Dictionary = heroes[0]
	var lair: Dictionary = {}
	for o in gs.data["objects"]:
		if GameData.object_def(o["type"])["kind"] == "lair" and not o["cleared"] and not o["guards"].is_empty():
			lair = o
			break
	var kept_guards: Array = lair["guards"].duplicate(true)
	lair["guards"] = [{"unit": String(kept_guards[0]["unit"]), "count": 30}]
	var pv: Dictionary = gs.battle_preview(h, lair["pos"])
	t._check(not pv.is_empty(), "a lair battle to ask about")
	if pv.is_empty():
		lair["guards"] = kept_guards
		return
	var got := [null]
	var ask := func(): got[0] = await main._confirm_battle(h, pv)
	ask.call()
	await t._frames(3)
	# F21: the guards' cards carry a word that stands alone.
	var words: Array = []
	_labels(_top_layer(), words)
	t._check(words.has("Lots") and not words.any(func(w): return String(w).ends_with(" of")), "the guards' cards say 'Lots', not 'Lots of' (play-test F21): %s" % [words])
	t._check(words.has("Assault the lair?"), "a lair's question is an assault on the lair: %s" % [words])
	await t._shot_as("playtest_attack_question")
	_key(KEY_ESCAPE)
	await t._frames(3)
	t._check(got[0] == false and main._battle_choice == "" and main.modal_count == 0, "Escape at the attack question withdraws (play-test F03): %s" % [got[0]])
	if got[0] == null:
		t._press("Withdraw")
		await t._frames(3)
	lair["guards"] = kept_guards
	# F04: guards on a mine or a site are not a lair.
	var site: Dictionary = {}
	for o in gs.data["objects"]:
		if GameData.object_def(o["type"])["kind"] == "site":
			site = o
			break
	t._check(not site.is_empty(), "a site on the map")
	if not site.is_empty():
		var had_guards: bool = site.has("guards")
		var site_guards = site.get("guards")
		var had_cleared: bool = site.has("cleared")
		var site_cleared = site.get("cleared")
		site["cleared"] = false
		site["guards"] = [{"unit": String(kept_guards[0]["unit"]), "count": 12}]
		var spv: Dictionary = gs.battle_preview(h, site["pos"])
		t._check(not spv.is_empty() and main.battle_question_title(spv) == "Attack the guards?", "the question at a guarded site is about its guards, not a lair (play-test F04)")
		if not spv.is_empty():
			var got_site := [null]
			var ask_site := func(): got_site[0] = await main._confirm_battle(h, spv)
			ask_site.call()
			await t._frames(3)
			var site_words: Array = []
			_labels(_top_layer(), site_words)
			t._check(site_words.has("Attack the guards?") and not site_words.has("Assault the lair?"), "the window at a guarded site says 'Attack the guards?': %s" % [site_words])
			_key(KEY_ESCAPE)
			await t._frames(3)
			if got_site[0] == null:
				t._press("Withdraw")
				await t._frames(3)
		if had_guards:
			site["guards"] = site_guards
		else:
			site.erase("guards")
		if had_cleared:
			site["cleared"] = site_cleared
		else:
			site.erase("cleared")
	# The battle report after a fight.
	var battle := gs.battle_preview(h, lair["pos"])
	var result: Dictionary = AutoResolver.new().resolve_now(battle.duplicate(true))
	var done := [false]
	var report := func():
		await main._battle_report({"title": "Victory!", "battle": battle, "result": result})
		done[0] = true
	report.call()
	await t._frames(3)
	t._check(t._has_button("Show battle log"), "the battle report is open")
	_key(KEY_ESCAPE)
	await t._frames(3)
	t._check(done[0] and main.modal_count == 0, "Escape closes the battle report (play-test F03)")
	if not done[0]:
		t._press("Continue")
		await t._frames(3)
	# A window with one button closes on Escape; with two and no way out it waits.
	var picks := [null, null]
	var one := func(): picks[0] = await main.dialog("One button", "x", ["OK"])
	var two := func(): picks[1] = await main.dialog("Two buttons", "y", ["Yes", "No"])
	one.call()
	await t._frames(2)
	two.call()
	await t._frames(2)
	_key(KEY_ESCAPE)
	await t._frames(2)
	t._check(picks[1] == null and picks[0] == null and main.modal_count == 2, "Escape leaves a choice with no way out open, and never closes the window under it")
	t._press("No")
	await t._frames(2)
	_key(KEY_ESCAPE)
	await t._frames(2)
	t._check(picks[1] == 1 and picks[0] == 0 and main.modal_count == 0, "a window with one button closes on Escape: %s" % [picks])
	if picks[0] == null:
		t._press("OK")
		await t._frames(2)


func _top_layer() -> Node:
	var top: Node = null
	for c in main.overlay.get_children():
		if c.has_meta("modal") and not c.is_queued_for_deletion():
			top = c
	return top


func _labels(n: Node, out: Array) -> void:
	if n == null:
		return
	if n is Label:
		out.append(n.text)
	for c in n.get_children():
		_labels(c, out)


func _toast(audio: Node) -> String:
	var l = audio.get("_toast")
	return String(l.text) if l != null and is_instance_valid(l) else ""


func _clear_toast(audio: Node) -> void:
	var l = audio.get("_toast")
	if l != null and is_instance_valid(l):
		l.text = ""


func _key(k: int) -> void:
	for down in [true, false]:
		var e := InputEventKey.new()
		e.keycode = k
		e.physical_keycode = k
		e.pressed = down
		Input.parse_input_event(e)
