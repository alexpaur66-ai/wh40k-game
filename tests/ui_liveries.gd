extends RefCounted
## Part of the UI smoke test for decision 0053: every faction's livery and its sub-factions'
## colours are forged and worn (UIKit.set_side swaps the pieces, open screens redraw), and
## the setting's voice (data/flavour.json) has a line for every troop, hero class, skill,
## sub-faction, map place, land, monster family and building, shown where the game says it.
## Run by tests/ui_smoke.gd on the map; `t` is that script (the helpers).

var t

const PIECES := ["frame_window", "frame_panel", "frame_card", "button_normal", "primary_normal", "bar_top", "gauge_track", "map_plate", "crest"]


func run(smoke) -> bool:
	t = smoke
	var main: Node = t.main
	var gs: GameState = main.gs
	_liveries()
	_flavour_lines()
	# A ForgedBox made before the side changes is drawn in the new side's piece.
	UIKit.set_side("")
	var box := UIKit.piece("frame_window")
	var shared: Texture2D = UIKit.ui_tex("frame_window")
	UIKit.set_side("orks", "goffs")
	t._check(box.piece_id == "frame_window" and UIKit.ui_tex("frame_window") != shared, "a piece made earlier is drawn in the Orks' livery once they are on")
	t._check(UIKit.accent() == UIKit.SUB_COLOUR["goffs"], "the gauges fill in the Goffs' colour")
	main.refresh_hud()
	await t._frames(2)
	var p := gs.current_player()
	t._check(UIKit.side() == String(p["faction"]), "the map's side panel wears the livery of the player whose turn it is (%s)" % UIKit.side())
	t._check(UIKit.sub_side() == String(p.get("subfaction", "")), "and the colours of their sub-faction (%s)" % UIKit.sub_side())
	# Words in the setting's voice where the game shows a thing.
	var h: Dictionary = gs.heroes_of(gs.current_index())[0]
	main._open_hero(int(h["id"]))
	await t._frames(3)
	var said := Flavour.hero_class(String(h["class_id"]))
	t._check(said != "" and _rich_has(main, said), "the hero screen says the class's line: %s" % said)
	main._close_hero()
	await t._frames(2)
	var uid := String(h["army"][0]["unit"]) if not h["army"].is_empty() else "boyz"
	t._check(UIKit.unit_tooltip(uid).contains(Flavour.unit(uid)), "a troop's tooltip ends with its line")
	var thought := Flavour.thought(String(p["faction"]), int(gs.data["day"]))
	t._check(thought != "" and thought == Flavour.thought(String(p["faction"]), int(gs.data["day"])), "the faction has a thought for today")
	t._check(Flavour.thought(String(p["faction"]), 1) != Flavour.thought(String(p["faction"]), 2), "and another one tomorrow")
	return true


func _liveries() -> void:
	for f in GameData.faction_ids():
		UIKit.set_side(f)
		t._check(UIKit.side() == f, "%s: the livery can be worn" % f)
		for id in PIECES:
			t._check(ResourceLoader.exists("res://assets/ui/liveries/%s/%s.png" % [f, id]), "%s: the %s is forged in its livery" % [f, id])
		var own: Texture2D = UIKit.ui_tex("frame_window")
		UIKit.set_side("")
		t._check(UIKit.ui_tex("frame_window") != own, "%s: its window frame is not the shared one" % f)
		for sub in GameData.subfaction_ids(f):
			UIKit.set_side(f, String(sub))
			t._check(UIKit.sub_side() == String(sub), "%s: %s's colours can be worn" % [f, sub])
			t._check(UIKit.SUB_COLOUR.has(String(sub)), "%s: %s has a colour for its gauges" % [f, sub])
			# A sub-faction in its faction's own colours (the Martyred Lady, Undivided) keeps every piece.
			t._check(UIKit.ui_tex("frame_window") != null and UIKit.ui_tex("gauge_track") != null, "%s: %s's pieces are found" % [f, sub])
		t._check(UIKit.livery_piece("map_plate", f, "") != null, "%s: a stronghold's plate on the map in its livery" % f)
	UIKit.set_side("")
	t._check(UIKit.side() == "", "the shared gilt and iron come back with no side")


func _flavour_lines() -> void:
	# The skirmish's troops and places, as the data files hold them (the campaign adds its own,
	# told by its script).
	var units: Dictionary = _json("res://data/units.json")
	var world: Dictionary = _json("res://data/world.json")
	var missing: Array = []
	for uid in units:
		if Flavour.unit(String(uid)) == "":
			missing.append("unit " + String(uid))
	for c in GameData.hero_classes:
		if Flavour.hero_class(String(c)) == "":
			missing.append("class " + String(c))
	for sid in GameData.skills:
		if Flavour.skill(String(sid)) == "":
			missing.append("skill " + String(sid))
	for f in GameData.faction_ids():
		for sub in GameData.subfaction_ids(f):
			if Flavour.subfaction(String(sub)) == "":
				missing.append("sub-faction " + String(sub))
		for bid in GameData.world["buildings"]:
			if GameData.building_allowed(String(bid), f) and Flavour.building(String(bid), f) == "":
				missing.append("%s building %s" % [f, bid])
		if Flavour.thought_title(f) == "" or (Flavour.data()["thoughts"].get(f, []) as Array).size() < 7:
			missing.append("a week of thoughts for " + f)
		if Flavour.cry(f) == "":
			missing.append("a battle cry for " + f)
	for oid in world["objects"]:
		if Flavour.place(String(oid)) == "":
			missing.append("place " + String(oid))
	for ch in GameData.world["terrain"]:
		if Flavour.terrain(String(ch)) == "":
			missing.append("land " + String(ch))
	for fid in GameData.neutrals["families"]:
		if Flavour.family(String(fid)) == "":
			missing.append("family " + String(fid))
	t._check(missing.is_empty(), "every troop, class, skill, sub-faction, building, place, land and family has a line in its voice: missing %s" % [missing])


func _json(path: String) -> Dictionary:
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	return parsed if parsed is Dictionary else {}


func _rich_has(main: Node, text: String) -> bool:
	for r in main.find_children("*", "RichTextLabel", true, false):
		if (r as RichTextLabel).is_visible_in_tree() and (r as RichTextLabel).text.contains(text):
			return true
	return false
