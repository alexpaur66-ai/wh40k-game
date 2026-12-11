extends RefCounted
## Part of the UI smoke test, run by tests/ui_explain.gd: where the hint cards stand and
## when they go, and three codex fixes, from the play-test of 11 December 2026 (F04 a
## guarded site is no lair, F09 cards over what they explain, F10 a battle's card over
## the victory, F15 one person's card over another's question, F19 Martyrdom's words,
## F20 the codex opens on the player's faction, F22 the Armies intro in a skirmish).

var t
var main: Node


func run(smoke) -> void:
	t = smoke
	main = t.main
	var gs: GameState = main.gs
	var prefs: GDScript = load("res://scripts/ui/prefs.gd")
	var me := gs.current_index()
	var other := 1 - me
	prefs.reset_hints()
	prefs.set_value("hints", true)
	Hints.clear()
	var h: Dictionary = gs.heroes_of(me)[0]

	# The spellbook's card stands beside the book, not over its pages.
	main.open_spellbook(h["id"])
	await t._frames(4)
	var books: Array = main.overlay.find_children("*", "Spellbook", true, false)
	t._check(books.size() == 1 and _card_says("The spellbook"), "the spellbook brings its hint")
	if books.size() == 1:
		var book: Rect2 = (books[0] as Control).get_global_rect()
		var card: Rect2 = Hints._card.get_global_rect()
		t._check(card.position.x >= book.end.x - Hints.FRAME_OVERLAP - 1.0 and card.end.x <= 1601.0,
			"beside the book, over its frame at most (card from x %d, the book ends at %d)" % [card.position.x, book.end.x])
		await t._shot_as("hint_spellbook_beside")
		books[0].closed.emit()
		await t._frames(3)
	t._check(not Hints.showing() and main.modal_count == 0, "the card goes with the book")

	# The hero screen's card: in the middle, above the army row, gone with the screen.
	main._open_hero(h["id"])
	await t._frames(4)
	t._check(_card_says("The hero screen"), "the hero screen brings its hint")
	if Hints.showing():
		var card: Rect2 = Hints._card.get_global_rect()
		t._check(absf(card.get_center().x - 800.0) < 2.0 and card.end.y <= 731.0,
			"in the middle of the screen, above the army row (%s)" % card)
	await t._shot_as("hint_hero_screen_middle")
	main._close_hero()
	await t._frames(3)
	t._check(not Hints.showing() and main.modal_count == 0, "and goes with the hero screen")

	# The battle question: a guarded site is no lair; the card goes with the question.
	var site = null
	var lair = null
	for o in gs.data["objects"]:
		var kind := String(GameData.object_def(o["type"]).get("kind", ""))
		if kind == "lair" and lair == null:
			lair = o
		elif kind == "site" and site == null:
			site = o
	t._check(site != null and lair != null, "the map has a site and a lair")
	if site != null and lair != null:
		var question := Control.new()   # stands for the question's window, not yet on screen
		Hints.battle_question(main, {"context": "lair", "object_id": site["id"]}, question)
		await t._frames(2)
		t._check(_card_says("A guarded place") and not _card_says("A lair"), "the guards of a site bring the guarded place's hint, not the lair's")
		main.overlay.add_child(question)
		await t._frames(2)
		question.queue_free()
		await t._frames(2)
		t._check(not Hints.showing(), "which goes when the question is answered")
		question = Control.new()
		Hints.battle_question(main, {"context": "lair", "object_id": lair["id"]}, question)
		await t._frames(2)
		t._check(_card_says("A lair"), "a lair brings the lair's hint")
		main.overlay.add_child(question)
		await t._frames(1)
		question.queue_free()
		await t._frames(2)
		t._check(not Hints.showing(), "and it goes with its question too")
	# A hint waiting about a window that closes goes with it, not over what comes after
	# (the window still counts as on screen while it leaves).
	var leaving := Control.new()
	main.overlay.add_child(leaving)
	Hints.show(main, "relic", leaving)
	Hints.show(main, "powers", leaving)
	await t._frames(2)
	t._check(_card_says("A relic"), "a card about a window, another waiting behind it")
	leaving.queue_free()
	await t._frames(3)
	t._check(not Hints.showing() and not prefs.hints_seen(String(gs.player(me)["name"])).has("powers"),
		"both go when the window closes, and the waiting one comes again later")
	var field := Control.new()
	main.overlay.add_child(field)
	Hints.show(main, "battlefield", field)
	await t._frames(3)
	if Hints.showing():
		var card: Rect2 = Hints._card.get_global_rect()
		t._check(absf(card.get_center().x - 800.0) < 2.0 and card.end.y <= 731.0 and card.position.x > 200.0,
			"the battlefield's card stands in the middle, clear of the turn order (%s)" % card)
	else:
		t._check(false, "the battlefield's card shows")
	# Hotseat, both sides people who may retreat: the battlefield opens for the attacker, so
	# only the attacker hears of retreat now; the defender's cards wait for their own battle.
	var my_hero: Dictionary = gs.heroes_of(me)[0]
	var both := {"context": "field", "attacker": {"player": me, "hero": my_hero, "retreat": "Fortress", "stacks": []},
		"defender": {"player": other, "hero": {"name": "the other hero"}, "retreat": "Fortress", "stacks": []}}
	Hints.battle_opens(main, both, {"attacker": "human", "defender": "human"}, field)
	await t._frames(2)
	t._check(_card_says("The battlefield"), "the attacker's card stays when both sides may retreat")
	t._check(not prefs.hints_seen(String(gs.player(other)["name"])).has("retreat"), "and the defender is not told of retreat on the attacker's screen")
	field.queue_free()
	await t._frames(3)
	t._check(not Hints.showing(), "the battlefield's card goes with the battlefield, and the retreat hint waiting for it too")
	t._check(not prefs.hints_seen(String(gs.player(me)["name"])).has("retreat"), "which comes again at the next battle")

	# Hotseat: one person's card goes when another person is asked something.
	Hints.show(main, "place")
	await t._frames(2)
	t._check(_card_says("A place on the map"), "a card for the person whose turn it is")
	Hints.show_to(main, "retreat_question", other)
	await t._frames(3)
	t._check(_card_says("Stand or retreat") and not _card_says("A place on the map"), "the other person's question puts it away")
	t._press("Got it")
	await t._frames(2)
	Hints.show(main, "relic")
	await t._frames(2)
	Hints.show_to(main, "retreat_question", other)
	await t._frames(3)
	t._check(not Hints.showing(), "even when the other person has seen that question's hint before")
	Hints.show(main, "site")
	await t._frames(2)
	t._check(_card_says("A captured site"), "a card on screen")
	Hints.for_event(main, {"type": "game_over", "winner": me})
	await t._frames(2)
	t._check(not Hints.showing(), "the end of the game puts every card away")

	# Martyrdom's effect in words.
	var words := Spellbook.effect_words("martyr_pct", 20)
	t._check(words.begins_with("+20% damage of every stack as the army falls") and not "for all of the army fallen" in words, "Martyrdom's effect reads plainly: %s" % words)

	# The codex opens on the faction of the side whose turn it is, and its Armies intro
	# does not name the campaign's world. (The first faction listed would prove nothing:
	# the side plays the last one listed for the check.)
	var keep := String(gs.current_player()["faction"])
	var last: String = GameData.faction_ids()[-1]
	gs.current_player()["faction"] = last
	main.open_codex()
	await t._frames(5)
	var codex: CodexWindow = main._codex
	if codex != null:
		codex._tabs.select(_section("armies"))
		await t._frames(3)
		t._check(_pressed(codex) == "The %s" % GameData.factions[last]["name"], "the Armies open on the player's own faction (%s)" % _pressed(codex))
		t._check(not _holds(codex._list, "Cindrael"), "the Armies intro does not name the campaign's world")
		t._check((codex._list.get_parent() as ScrollContainer).scroll_vertical > 0, "and the list is scrolled to it")
		await t._shot_as("codex_own_faction")
		codex._tabs.select(_section("heroes"))
		await t._frames(3)
		var first_class := String(GameData.hero_classes[GameData.factions[last]["hero_classes"][0]]["name"])
		t._check(_pressed(codex) == first_class, "the Heroes open on its first hero class (%s)" % _pressed(codex))
		codex.closed.emit()
		await t._frames(3)
	gs.current_player()["faction"] = keep
	t._check(main._codex == null and main.modal_count == 0, "the codex closes")
	Hints.clear()


func _card_says(text: String) -> bool:
	return Hints.showing() and _holds(Hints._card, text)


func _section(id: String) -> int:
	for i in CodexWindow.SECTIONS.size():
		if String(CodexWindow.SECTIONS[i][0]) == id:
			return i
	return 0


## The text of the codex entry that is open.
func _pressed(codex: CodexWindow) -> String:
	for b in codex._list.find_children("*", "Button", true, false):
		if b.button_pressed:
			return b.text
	return ""


func _holds(node: Node, text: String) -> bool:
	if node is Label and text in node.text:
		return true
	if node is RichTextLabel and text in node.get_parsed_text():
		return true
	for c in node.get_children():
		if _holds(c, text):
			return true
	return false
