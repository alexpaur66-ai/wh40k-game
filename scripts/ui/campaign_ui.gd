class_name CampaignUI
## What the campaign adds to the screens: story cards, the chapter card, the end of a
## chapter, the chronicle and the campaign lines of the side panel. main.gd calls in here
## at a handful of points; the rules are in scripts/core/campaign.gd.
##
## Every function takes `main`, the game's main node, and uses its dialog().

const CARD_WIDTH := 780
const CARD_FONT := 18
## Width and font size of a story text told over the map (a place cleared, a site captured).
const NEWS_WIDTH := 680
const NEWS_FONT := 17
## The tallest a story text may stand in its dialog. A longer one is told in pages, so that
## the dialog and its buttons stay inside a window 900 high.
const PAGE_HEIGHT := 700.0
const TITLE_ART := "title"
## The map's colour on a day when the chapter's gloom lies over the player, and at the
## deepest of a gloom that deepens step by step (the storm of chapter 6).
const DARK_TINT := Color(0.56, 0.54, 0.70)
const DEEP_TINT := Color(0.40, 0.38, 0.56)

static var _tags: RegEx   # matches a BBCode tag


## The chapter card's picture: the chapter's own painting (screens/ch-<n>-<id>), else the title.
static func chapter_backdrop(c: Dictionary) -> Texture2D:
	var art := WindowArt.chapter_art(int(c["chapter"]), String(Campaign.chapter_def(c).get("id", "")))
	return art if art != null else Art.tex("screens", TITLE_ART)


static func open_setup(main: Node) -> void:
	CampaignScreen.open(main)


## Starts playing `gs`, a chapter that has just been created: the chapter's opening film
## (ChapterCinematic, decision 0051), the chapter card for both players, then the first handover.
static func begin_chapter(main: Node, gs: GameState) -> void:
	main.gs = gs
	main._enter_game()
	main.map_view.visible = false
	main.hud.visible = false
	Audio.stop_music()
	var film: Control = await ChapterCinematic.play(main, int(gs.data["campaign"]["chapter"]))
	Audio.sting("new_week")
	# The card fades in over the black the film ended on, which then goes.
	ChapterCinematic.lift(film)
	await main.dialog(Campaign.chapter_heading(gs.data["campaign"]), chapter_bbcode(gs), ["Begin the chapter"], CARD_WIDTH, true, 0, null, chapter_backdrop(gs.data["campaign"]), "pan")
	if main.gs == gs:
		main.show_handover(false)


## Carries on with a loaded campaign save: in the middle of a chapter, or between two.
static func resume(main: Node, gs: GameState) -> void:
	var c: Dictionary = gs.data["campaign"]
	if not gs.is_game_over():
		main.gs = gs
		main._enter_game()
		main.show_handover(false)
		return
	if not Campaign.chapter_recorded(c):
		Campaign.chapter_finished(gs, int(gs.data["winner"]))
	await _between_chapters(main, c)


## Called when a turn is handed over, after "Begin turn": saves the campaign and shows
## the story cards waiting for the player whose turn begins. Against the computer it is
## called before the computer moves as well: the campaign is saved there too, so that a
## turn the person has ended is kept, and whatever waits for the person is read first (the
## opening of a chapter in which the computer moves first, an objective the computer has
## just completed). Does nothing in other games.
static func turn_cards(main: Node) -> void:
	var gs: GameState = main.gs
	if not Campaign.active(gs):
		return
	# Saved before the cards are taken, so a reloaded game shows them again.
	gs.save_to(Campaign.save_path)
	var seat := Campaign.reader_seat(gs)
	var faction := String(gs.player(seat)["faction"])
	for card in Campaign.take_cards(gs, seat):
		if card.has("battle"):
			# A fight that was settled when the turn began: said in a line, then played.
			await main.dialog(String(card["title"]), "[center][font_size=18]%s[/font_size][/center]" % String(card["text"]), ["To battle"], 620, true, 0, null, Art.tex("screens", "faction_" + faction), "pan")
			await main._present_battle(card["battle"], card["result"])
		else:
			await show_card(main, card, faction)


## One story card, full screen, over the art of the faction that tells it.
static func show_card(main: Node, card: Dictionary, faction: String) -> void:
	var speaker := faction if String(card.get("by", "")) != "" else ""
	await read(main, String(card["title"]), Campaign.card_bbcode(card), CARD_WIDTH, CARD_FONT, true, Art.tex("screens", "faction_" + faction), speaker)


## A story text that arrives in the middle of a turn, over the map.
static func show_news(main: Node, event: Dictionary) -> void:
	var gs: GameState = main.gs
	var speaker := ""
	if gs != null and Campaign.active(gs):
		speaker = String(gs.player(Campaign.reader_seat(gs))["faction"])
	await read(main, String(event["title"]), String(event["text"]), NEWS_WIDTH, NEWS_FONT, false, null, speaker)


## Shows a story text in a dialog and waits until it has been read. One that is too long
## for the window is told in pages ("Read on", "Back"), all in a dialog of one size.
## `speaker` (a faction) puts the portrait of the one who tells it beside the text.
static func read(main: Node, title: String, bbcode: String, width: int, font_size: int, opaque: bool, bg: Texture2D, speaker := "") -> void:
	var all := pages(bbcode, width, font_size)
	var look := "pan" if bg != null else ""
	if all.size() == 1:
		await main.dialog(title, "[font_size=%d]%s[/font_size]" % [font_size, bbcode], ["Continue"], width, opaque, 0, null, bg, look, speaker_portrait(speaker))
		return
	var height := 0.0
	for page in all:
		height = maxf(height, text_height(page, width, font_size))
	var i := 0
	while i < all.size():
		var count := UIKit.label("Page %d of %d" % [i + 1, all.size()], 14, UIKit.DIM)
		count.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		var options: Array = ["Continue" if i == all.size() - 1 else "Read on"]
		if i > 0:
			options.append("Back")
		var choice: int = await main.dialog(title, "[font_size=%d]%s[/font_size]" % [font_size, all[i]], options, width, opaque, ceili(height) + 6, count, bg, look, speaker_portrait(speaker))
		i += 1 if choice == 0 else -1


## Who tells a faction's story, as a portrait from the paintings in the game (decision 0028):
## the companion hero for the Sisters, the Marines and Chaos (the Hagiolater's record, the
## Librarian Ezekar, the Sorcerer Ahzrael), a Boy for Nizzit the banner-waver. Null for "".
static func speaker_portrait(faction: String) -> Control:
	if faction == "" or not Campaign.data.get("factions", {}).has(faction):
		return null
	var f: Dictionary = Campaign.data["factions"][faction]
	var tex: Texture2D = Art.unit("boyz") if faction == "orks" else Art.hero(String(f.get("companion_class", "")))
	if tex == null:
		return null
	var v := UIKit.vbox(6)
	var card := UIKit.portrait_card(tex, "", String(f.get("narrator", "")), Vector2(132, 165), faction != "orks")
	v.add_child(card)
	var em := Art.emblem(faction)
	if em != null:
		var e := Art.rect(em, Vector2(44, 44))
		e.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		e.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		v.add_child(e)
	return v


## Splits a story text (BBCode; its paragraphs are separated by an empty line) into pages
## no taller than PAGE_HEIGHT at this width and font size. A paragraph is never divided,
## and the pages come out about equally long.
static func pages(bbcode: String, width: int, font_size: int) -> Array:
	var blocks := bbcode.split("\n\n")
	var gap := UIKit.body_font().get_height(font_size)
	var heights: Array = []
	var total := 0.0
	for block in blocks:
		heights.append(text_height(block, width, font_size))
		total += heights[-1] + (gap if heights.size() > 1 else 0.0)
	var want := ceili(total / PAGE_HEIGHT)
	var even := total / maxf(want, 1.0)
	var out: Array = []
	var page: Array = []
	var used := 0.0
	for k in blocks.size():
		var more: float = gap + heights[k]
		# Full, or as near to an even share as it will get, with more pages still to fill.
		if not page.is_empty() and (used + more > PAGE_HEIGHT or (out.size() < want - 1 and used + more / 2.0 > even)):
			out.append("\n\n".join(page))
			page = []
			used = 0.0
		used += heights[k] if page.is_empty() else more
		page.append(blocks[k])
	out.append("\n\n".join(page))
	return out


## How tall a story text stands when it is wrapped to this width.
static func text_height(bbcode: String, width: int, font_size: int) -> float:
	if _tags == null:
		_tags = RegEx.create_from_string("\\[/?[a-z_]+(=[^\\]]*)?\\]")
	return UIKit.body_font().get_multiline_string_size(_tags.sub(bbcode, "", true), HORIZONTAL_ALIGNMENT_LEFT, width, font_size).y



## Called instead of the ordinary victory screen when a campaign chapter has a winner.
static func chapter_over(main: Node, winner_seat: int) -> void:
	var gs: GameState = main.gs
	var c: Dictionary = gs.data["campaign"]
	var result := Campaign.chapter_finished(gs, winner_seat)
	gs.save_to(Campaign.save_path)
	Audio.stop_music()
	Audio.sting("victory")
	# Under ash when the computer took the chapter from the person, in fire light otherwise.
	var look := "defeat" if AIPlayer.is_ai(gs, winner_seat) and not AIPlayer.humans(gs).is_empty() else "victory"
	var art: Texture2D = main.victory_art(String(c["players"][result["winner"]]["faction"]), look == "defeat")
	await main.dialog(Campaign.chapter_heading(c), result_bbcode(gs, result), ["Continue"], 720, true, 0, null, art, look)
	await _between_chapters(main, c)


## After a recorded chapter: the endings, the next chapter, or a note that the next
## chapter is not in this build. Leaves the finished game either way.
static func _between_chapters(main: Node, c: Dictionary) -> void:
	main.gs = null
	main._teardown_game()
	if Campaign.is_last_chapter(c):
		for card in Campaign.ending_cards(c):
			await show_card(main, card, String(c["players"][card["cp"]]["faction"]))
		var won_by := int(c["results"][-1]["winner"])
		var w: Dictionary = c["players"][won_by]
		# A winner with fewer chapters than the loser is told why the count did not decide it.
		var why := "\n[color=#9a917f]The last chapter decides the campaign, whatever the count of chapters before it.[/color]" if int(w["wins"]) < int(c["players"][1 - won_by]["wins"]) else ""
		var text := "[center][font_size=28]%s[/font_size]\nleading the %s, has won the campaign.%s\n\n%s[/center]" % [w["name"], GameData.factions[w["faction"]]["name"], why, summary_bbcode(c)]
		var end_art: Texture2D = main.victory_art(String(w["faction"]), Campaign.is_computer(c, won_by))
		await main.dialog("The %s is over" % Campaign.data["title"], text, ["Main menu"], 720, true, 0, null, end_art if end_art != null else Art.tex("screens", TITLE_ART), "defeat" if Campaign.is_computer(c, won_by) else "victory")
		_to_menu(main)
	elif Campaign.has_next_chapter(c):
		# Whatever led here (a march, a battle) is still unwinding with the finished game,
		# so the next chapter starts once that is done.
		begin_chapter.call_deferred(main, Campaign.next_chapter(c))
	else:
		var text := "[center]%s\n\nThe next chapter, [color=#d4a64a]%s[/color], is not in this build of the game yet.\n\nYour campaign is saved. When the chapter is there, choose \"Continue the campaign\" and it carries on from here with both heroes as they are now.[/center]" % [
			summary_bbcode(c), next_title(c)]
		await main.dialog("To be continued", text, ["Main menu"], 720, true, 0, null, Art.tex("screens", TITLE_ART), "pan")
		_to_menu(main)


static func _to_menu(main: Node) -> void:
	if main.setup_root == null or not is_instance_valid(main.setup_root):
		main.show_setup()


## Name of the chapter after the one this campaign is in, from the outline's chapter list.
static func next_title(c: Dictionary) -> String:
	var titles: Array = Campaign.data.get("chapter_titles", [])
	var i := int(c["chapter"]) + 1
	return "Chapter %d: %s" % [i + 1, titles[i]] if i < titles.size() else "chapter %d" % (i + 1)


# --- Texts for the cards -------------------------------------------------------------

static func chapter_bbcode(gs: GameState) -> String:
	var card := Campaign.chapter_card(gs)
	var parts: Array = []
	if card["epigraph"] != "":
		parts.append("[center][i]\"%s\"[/i]\n[color=#9a917f]%s[/color][/center]" % [card["epigraph"], card["epigraph_source"]])
	if card["situation"] != "":
		parts.append(String(card["situation"]))
	var rules: Array = ["[color=#d4a64a]To win the chapter:[/color] take the enemy's last stronghold."]
	if card["last"]:
		rules = ["[color=#d4a64a]To win the campaign:[/color] take the enemy's last stronghold. This is the last chapter. Whoever wins it has won the %s, whatever the count of chapters before it, and how both players came through the campaign decides what is told of them at the end." % Campaign.data["title"]]
	if card["objective_title"] != "":
		var line := "[color=#d4a64a]Story objective: %s.[/color] %s" % [card["objective_title"], card["objective_text"]]
		if card["legend"] != "":
			line += " The first to do it wins this chapter's Legend, [color=#d4a64a]%s[/color], which their hero keeps for the rest of the campaign. If nobody does, the Legend goes to the chapter's winner." % card["legend"]
		rules.append(line)
	if card["rule_text"] != "":
		rules.append("[color=#d4a64a]Special rule: %s.[/color] %s" % [card["rule_name"], card["rule_text"]])
	parts.append_array(rules)
	# A campaign begun at a later chapter: what the players said of the chapters before it.
	var c: Dictionary = gs.data["campaign"]
	var told := Campaign.history_lines(c)
	if not told.is_empty():
		parts.append("[color=#d4a64a]The campaign begins here.[/color] Both heroes come ready-made, at level %d. The chapters before went as you told them:\n%s" % [Campaign.ready_level(int(c["chapter"])), "\n".join(told)])
	var last := "%s moves first." % card["first"]
	if int(card["level_cap"]) > 0:
		last = "Heroes can rise to level %d in this chapter. %s" % [card["level_cap"], last]
	elif card["last"]:
		last = "Heroes rise without limit in this chapter. %s" % last
	var guards := int(card["relic_guards"])
	if guards == 1:
		last += " On each side of this map one guard holds a relic for the hero who beats it; a gold glint marks it on the map."
	elif guards > 1:
		var count: String = ["two", "three", "four"][guards - 2] if guards <= 4 else str(guards)
		last += " On each side of this map %s guards hold a relic for the hero who beats them; a gold glint marks them on the map." % count
	var carried := Campaign.carried_keys()
	if not card["last"] and carried.has("artifacts") and not carried.has("pack"):
		last += " When the chapter ends, a hero keeps the relics worn and leaves the pack behind."
	parts.append("[color=#9a917f]%s[/color]" % last)
	return "[font_size=18]%s[/font_size]" % "\n\n".join(parts)


## What both heroes take into the next chapter and what they leave, as the rule in
## data/campaign.json ("carry") has it.
static func carry_text() -> String:
	var carried := Campaign.carried_keys()
	var kept: Array = ["level", "skills"]
	var left: Array = ["Armies", "resources"]
	if carried.has("powers"):
		kept.append("powers")
	else:
		left.append("learned powers")
	if carried.has("pack"):
		kept.append("relics")
	elif carried.has("artifacts"):
		kept.append("the relics they wear")
		left.append("the relics in the pack")
	else:
		left.append("relics")
	return "Both heroes keep their %s and Legends. %s and %s are left behind." % [", ".join(kept), ", ".join(left.slice(0, -1)), left[-1]]


## The card both players see when a chapter is won. `result` is what
## Campaign.chapter_finished() returned.
static func result_bbcode(gs: GameState, result: Dictionary) -> String:
	var c: Dictionary = gs.data["campaign"]
	var w: Dictionary = c["players"][result["winner"]]
	var lines: Array = []
	lines.append("[font_size=28]%s[/font_size]\nleading the %s, has taken the enemy's last stronghold on day %d." % [w["name"], GameData.factions[w["faction"]]["name"], gs.data["day"]])
	if String(result["legend"]) != "":
		var holder: Dictionary = c["players"][result["legend_by"]]
		var legend := Campaign.legend_name(String(result["legend"]), String(holder["faction"]))
		var ob: Dictionary = Campaign.chapter_def(c).get("objective", {})
		if result["by_default"]:
			lines.append("Nobody completed the story objective (%s), so the chapter's Legend goes to the victor: [color=#d4a64a]%s[/color]." % [String(ob.get("title", "")).to_lower(), legend])
		else:
			lines.append("%s completed the story objective and keeps the chapter's Legend: [color=#d4a64a]%s[/color]." % [holder["name"], legend])
	var heroes: Array = []
	for cp in 2:
		var p: Dictionary = c["players"][cp]
		heroes.append("%s: level %d" % [p["hero"].get("name", p["hero_name"]), int(p["hero"].get("level", 1))])
	lines.append("[color=#9a917f]%s[/color]" % "   ·   ".join(heroes))
	if not Campaign.is_last_chapter(c) and Campaign.has_next_chapter(c):
		lines.append("Next: %s. %s" % [Campaign.heading_of(int(c["chapter"]) + 1), carry_text()])
	return "[center]%s[/center]" % "\n\n".join(lines)


## The campaign so far: chapters won and Legends held.
static func summary_bbcode(c: Dictionary) -> String:
	var lines: Array = []
	for cp in 2:
		var p: Dictionary = c["players"][cp]
		var legends: Array = []
		for legend_id in p["legends"]:
			legends.append(Campaign.legend_name(String(legend_id), String(p["faction"])))
		lines.append("[b]%s[/b] (%s): %d chapter%s won, %s at level %d%s" % [p["name"], GameData.factions[p["faction"]]["name"], p["wins"], "" if int(p["wins"]) == 1 else "s",
			p["hero"].get("name", p["hero_name"]), int(p["hero"].get("level", 1)), "\nLegends: " + ", ".join(legends) if not legends.is_empty() else ""])
	return "\n\n".join(lines)


# --- Side panel and chronicle --------------------------------------------------------

## The campaign's lines at the top of the side panel: chapter, objective, level cap, Legends.
static func side_block(main: Node, body: VBoxContainer) -> void:
	var gs: GameState = main.gs
	if not Campaign.active(gs):
		return
	var c: Dictionary = gs.data["campaign"]
	var seat := Campaign.reader_seat(gs)   # the person's side, also while the computer moves
	# "Chapter Three" beside the Chronicle button, the chapter's name on a line of its own:
	# a long name wraps there and cannot widen the panel.
	var words := Campaign.chapter_heading(c).split(": ", true, 1)
	var head := UIKit.hbox(8)
	var heading := UIKit.title(words[0], 17)
	heading.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(heading)
	var chronicle := UIKit.button("Chronicle", func(): show_chronicle(main), "Read again what your side has been told so far.")
	chronicle.focus_mode = Control.FOCUS_NONE
	head.add_child(chronicle)
	body.add_child(head)
	if words.size() > 1:
		var chapter_name := UIKit.title(words[1], 17)
		chapter_name.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		body.add_child(chapter_name)
	var ob := Campaign.objective_status(gs, seat)
	if not ob.is_empty():
		var mine: bool = ob["done"] and int(ob["by"]) == seat
		var line := UIKit.label("%s. %s" % [ob["title"], ob["progress"]], 15, UIKit.GOOD if mine else (UIKit.DIM if ob["done"] else UIKit.PARCHMENT))
		line.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		line.tooltip_text = String(ob["text"])
		line.mouse_filter = Control.MOUSE_FILTER_PASS
		body.add_child(line)
		if not ob["done"] and not ob["places"].is_empty():
			# Each place in the colour of who holds it; a click shows it on the map.
			var places := HFlowContainer.new()
			places.add_theme_constant_override("h_separation", 6)
			places.add_theme_constant_override("v_separation", 4)
			for place in ob["places"]:
				var owner: int = place["owner"]
				var b := UIKit.button(String(place["name"]), func(): main.show_place(place["pos"]), "Yours." if owner == seat else ("Nobody holds it." if owner < 0 else "Held by %s." % gs.player(owner)["name"]))
				b.focus_mode = Control.FOCUS_NONE
				b.add_theme_font_size_override("font_size", 14)
				b.add_theme_color_override("font_color", UIKit.GOOD if owner == seat else (UIKit.DIM if owner < 0 else UIKit.BAD))
				places.add_child(b)
			body.add_child(places)
	elif Campaign.is_last_chapter(c):
		# The last chapter has no story objective: its line says what the chapter decides.
		var stake := UIKit.label("The last chapter: take the enemy's last stronghold to win the campaign.", 15, UIKit.PARCHMENT)
		stake.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		body.add_child(stake)
	# The chapter's special rule (the Vigil, the storm): a line here and a darker map.
	var gloom := Campaign.gloom_notice(gs, seat)
	if not gloom.is_empty():
		var note := UIKit.label(String(gloom["text"]), 14, UIKit.BAD if gloom["dark"] else UIKit.DIM)
		note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		note.tooltip_text = String(Campaign.gloom(c).get("text", ""))
		note.mouse_filter = Control.MOUSE_FILTER_PASS
		body.add_child(note)
	if main.map_view != null:
		var deepest: Color = DARK_TINT if Campaign.gloom(c).get("deepens", []).is_empty() else DEEP_TINT
		main.map_view.modulate = Color.WHITE.lerp(deepest, float(gloom.get("shade", 0.0))) if gloom.get("dark", false) else Color.WHITE
	# The chapter's warden (the Chained One): whom it attacks next, and how that fight looks.
	var warden := Campaign.warden_notice(gs, seat, int(main.map_view.selected_hero_id) if main.map_view != null else -1)
	if not warden.is_empty():
		var wnote := UIKit.label(String(warden["text"]), 14, UIKit.BAD if warden["bad"] else UIKit.DIM)
		wnote.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		wnote.tooltip_text = String(Campaign.warden(c).get("text", ""))
		wnote.mouse_filter = Control.MOUSE_FILTER_PASS
		body.add_child(wnote)
	var cap: int = gs.data.get("level_cap", 0)
	if cap > 0:
		body.add_child(UIKit.label("Heroes can rise to level %d in this chapter." % cap, 14, UIKit.DIM))
	elif Campaign.is_last_chapter(c):
		body.add_child(UIKit.label("Heroes rise without limit in this chapter.", 14, UIKit.DIM))
	var legends := Campaign.legends_of(gs, seat)
	if not legends.is_empty():
		var chips := HFlowContainer.new()
		chips.add_theme_constant_override("h_separation", 6)
		chips.add_theme_constant_override("v_separation", 6)
		for l in legends:
			var tip := "Legend: %s\n%s" % [l["name"], l["text"]]
			var one := UIKit.hbox(6)
			one.tooltip_text = tip
			one.mouse_filter = Control.MOUSE_FILTER_PASS
			one.add_child(UIKit.legend_tile(String(l["id"]), tip, 36.0))
			var ln := UIKit.label(String(l["name"]), 14, UIKit.GOLD)
			ln.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			one.add_child(ln)
			chips.add_child(one)
		body.add_child(chips)
	body.add_child(UIKit.rule())


## Everything the current player's side has been told, newest chapter last.
static func show_chronicle(main: Node) -> void:
	var gs: GameState = main.gs
	if main.busy or main.modal_count > 0 or not Campaign.active(gs):
		return
	var seat := Campaign.reader_seat(gs)
	var parts: Array = []
	var chapter := -1
	for entry in Campaign.journal_of(gs, seat):
		if int(entry["chapter"]) != chapter:
			chapter = int(entry["chapter"])
			parts.append("[center][font_size=22][color=#d4a64a]%s[/color][/font_size][/center]" % Campaign.heading_of(chapter))
		var by := "[color=#9a917f][i]%s[/i][/color]\n" % entry["by"] if String(entry["by"]) != "" else ""
		# The opening carries the chapter's own heading, which is already above it.
		var title := "[color=#d4a64a]%s[/color]\n" % entry["title"] if String(entry["title"]) != Campaign.heading_of(chapter) else ""
		parts.append("%s%s%s" % [title, by, entry["text"]])
	if parts.is_empty():
		parts.append("Nothing has been written yet.")
	var who: Dictionary = gs.data["campaign"]["players"][Campaign.cp_of(gs.data["campaign"], seat)]
	await main.dialog("Chronicle: %s" % Campaign.data["factions"][who["faction"]]["arc"], "\n\n".join(parts), ["Close"], CARD_WIDTH, false, 520)
