class_name PlaceInfo
extends Control
## What stands on one hex of the world map, shown on a right-click as in Heroes (decision
## 0042): the hero, stronghold, lair, site or place there, with its picture, what it does,
## whose it is, its guards or garrison, and for the chosen hero the threat and the road.
## It tells no more than the hover line and the attack preview already do: a hero or a
## garrison out of sight stays unknown, and only your own troops are counted exactly.
## Any click or key puts it away, and so does moving the mouse well away from it; a
## right-click on another place shows that place instead.

signal closed
## A right-click on the map while the card is open, at this point of the screen.
signal look_again(screen_pos: Vector2)

const WIDTH := 440.0
const PICTURE := Vector2(104, 104)
const UNIT_CARD := Vector2(56, 70)
## Moving the mouse this far from where it was right-clicked, and off the card, puts it away.
const LEAVE_PX := 170.0

var _panel: PanelContainer
var _anchor := Vector2.ZERO
var _bounds := Rect2()
var _done := false


# --- What the card says ----------------------------------------------------------

## What the card says about `cell` for player `viewer`, whose chosen hero is `sel` (or
## null), as a list of parts: [{"kind": "hero" | "town" | "place" | "land" | "unexplored",
## "title", "sub", "text" (rich text), "lines" (rich text each), "army" ({"hero", "stacks",
## "exact"}, absent when there is none), "threat" ({"word", "odds"} or {}), "art"
## (Texture2D or null), "framed" ("hero" or "unit")}]. The land itself comes last.
static func sections(gs: GameState, viewer: int, cell: Vector2i, sel = null) -> Array:
	if not gs.in_bounds(cell):
		return []
	if not gs.player(viewer)["explored"].has(cell):
		return [{"kind": "unexplored", "title": "Unexplored", "sub": "",
			"text": "None of your heroes has seen this land yet. Send one to scout it.",
			"lines": [], "threat": {}, "art": Art.tex("terrain", "shroud"), "framed": "unit"}]
	if sel != null and (not sel["alive"] or int(sel["owner"]) != viewer):
		sel = null
	var out: Array = []
	var h = gs.hero_at(cell)
	if h != null and (int(h["owner"]) == viewer or gs.visible_cells(viewer).has(cell)):
		out.append(_hero_part(gs, viewer, h, sel, cell))
	var town = gs.town_at(cell)
	if town != null:
		out.append(_town_part(gs, viewer, town, sel, cell, h != null and out.size() > 0))
	var obj = gs.object_at(cell)
	if obj != null:
		out.append(_place_part(gs, viewer, obj, sel, cell))
	out.append(_land_part(gs, sel, cell))
	return out


static func _hero_part(gs: GameState, viewer: int, h: Dictionary, sel, cell: Vector2i) -> Dictionary:
	var owner := int(h["owner"])
	var cls: Dictionary = GameData.hero_classes.get(h["class_id"], {})
	var faction := String(gs.player(owner)["faction"])
	var mine := owner == viewer
	var sub := "Level %d %s" % [int(h["level"]), cls.get("name", "hero")]
	# Beside the portrait: your hero's moves, points, relics and blessings; another's army.
	var said: Array = []
	if mine:
		sub += " · your hero"
		said.append("Moves left today: [b]%d[/b]" % int(h["move_left"]))
		if Powers.max_points(h) > 0:
			said.append("%s: [b]%d[/b] of %d" % [Powers.points_name(h), Powers.points(h), Powers.max_points(h)])
		var relics := GameState.artifacts_of(h).filter(func(a): return String(a) != "")
		if not relics.is_empty():
			var names: Array = relics.map(func(a): return String(GameData.artifact(String(a)).get("name", a)))
			said.append("Relics: %s" % ", ".join(names))
		for b in h.get("blessings", []):
			if int(b["until"]) >= int(gs.data["day"]):
				said.append("Under the [color=#d4a64a]%s[/color] until day %d" % [b["name"], int(b["until"])])
	else:
		sub += " · %s%s" % [gs.player(owner)["name"], ", your ally" if gs.allied(owner, viewer) else ""]
		said.append("A hero of the [color=%s]%s[/color]" % [UIKit.hex_color(UIKit.faction_text(faction)), GameData.factions[faction]["name"]])
	var lines: Array = []
	var threat := _threat(gs, sel, cell)
	if not threat.is_empty():
		lines.append(_threat_line(sel, threat))
	return {"kind": "hero", "title": String(h["name"]), "sub": sub, "text": "\n".join(said), "lines": lines,
		"army": {"hero": h, "stacks": h["army"], "exact": mine}, "threat": threat,
		"art": Art.hero_of(h), "framed": "hero", "flavour": Flavour.hero_class(String(h["class_id"]))}


static func _town_part(gs: GameState, viewer: int, town: Dictionary, sel, cell: Vector2i, hero_shown: bool) -> Dictionary:
	var owner := int(town["owner"])
	var faction := String(town["faction"])
	var fname := String(GameData.factions[faction]["name"])
	var mine := owner == viewer
	var ally := owner >= 0 and not mine and gs.allied(owner, viewer)
	var sub := ""
	var text := ""
	var lines: Array = []
	if mine:
		sub = "Your stronghold · " + fname
		text = "Double-click it to enter, even with no moves left."
	elif owner < 0:
		sub = "Held by no one · " + fname
		text = "Storm it to make it yours." if not town["garrison"].is_empty() else "Walk in to take it."
	else:
		sub = "Stronghold of %s%s · %s" % [gs.player(owner)["name"], ", your ally" if ally else "", fname]
		if ally:
			text = "Your ally's: you may not enter it."
	var walls := 0
	for b in town["buildings"]:
		walls += int(GameData.building(b).get("siege_defense", 0))
	if walls > 0:
		lines.append("Walls raised: its defenders get [b]+%d[/b] defence in a siege." % walls)
	# Neutral garrisons are shown as the hover line shows them; a player's only while in sight.
	var seen := mine or owner < 0 or gs.visible_cells(viewer).has(cell)
	var part := {"kind": "town", "title": String(town["name"]), "sub": sub, "text": text, "lines": lines,
		"threat": {}, "art": _stronghold_art(faction), "framed": "unit"}
	if seen and not town["garrison"].is_empty():
		part["army"] = {"hero": null, "stacks": town["garrison"], "exact": mine, "caption": "Garrison"}
	elif seen:
		lines.append("No garrison stands on its walls." if not hero_shown else "No garrison besides the hero.")
	else:
		lines.append("Out of sight: its garrison is not known.")
	if not mine and not ally:
		var threat := _threat(gs, sel, cell)
		if not threat.is_empty():
			lines.append(_threat_line(sel, threat))
		part["threat"] = threat
	return part


static func _place_part(gs: GameState, viewer: int, obj: Dictionary, sel, cell: Vector2i) -> Dictionary:
	var def := GameData.object_def(obj["type"])
	var kind := String(def["kind"])
	var faction := String(gs.player(viewer)["faction"])
	var lines: Array = []
	var sub := ""
	match kind:
		"site":
			var owner := int(obj["owner"])
			if owner < 0:
				sub = "Site · held by no one"
			elif owner == viewer:
				sub = "Site · yours"
			else:
				sub = "Site · held by %s%s" % [gs.player(owner)["name"], ", your ally" if gs.allied(owner, viewer) else ""]
		"shrine":
			sub = "Shrine"
			var been := _heroes_named(gs, viewer, obj.get("visited", []))
			lines.append("Already drawn on by %s." % been if been != "" else "None of your heroes has been here yet.")
		"cache":
			sub = "Supply cache"
		"artifact":
			sub = "Relic find"
		"lair":
			sub = "Purged lair" if obj["cleared"] else ("Monster lair · its master dwells here" if def.get("boss", false) else "Monster lair")
		"school":
			sub = "Place to visit"
			var taught := _heroes_named(gs, viewer, obj.get("visited", []))
			if taught != "":
				lines.append("Already taught here: %s." % taught)
		"font":
			sub = "Place to visit"
			var used: Dictionary = obj.get("used", {})
			var today: Array = []
			for id in used:
				if int(used[id]) == int(gs.data["day"]):
					today.append(id)
			var drew := _heroes_named(gs, viewer, today)
			if drew != "":
				lines.append("Drawn on today by %s." % drew)
		"blessing":
			sub = "Place to visit"
			if sel != null:
				for b in sel.get("blessings", []):
					if b["from"] == obj["type"] and int(b["until"]) >= int(gs.data["day"]):
						lines.append("%s's army carries the %s until day %d." % [sel["name"], b["name"], int(b["until"])])
		"camp":
			sub = "Place to visit"
			if sel != null:
				# A copy: looking does not muster the camp's week.
				var stock: Dictionary = gs.camp_stock(obj.duplicate(true), sel)
				var rows: Array = []
				for uid in stock:
					if int(stock[uid]) > 0:
						rows.append("%d %s" % [int(stock[uid]), GameData.unit(uid)["name"]])
				lines.append("Waiting to be hired by %s this week: %s." % [sel["name"], ", ".join(rows)] if not rows.is_empty() else "Nobody is left to hire this week.")
		"trade":
			sub = "Place to visit"
			for t in def.get("trades", []):
				lines.append("%s: %s  for  %s" % [t["label"], UIKit.cost_bbcode(t["get"], faction, 16), UIKit.cost_bbcode(t["give"], faction, 16)])
		"watchtower":
			sub = "Place to visit"
		_:
			sub = "Place"
	var part := {"kind": "place", "title": String(def["name"]), "sub": sub,
		"text": UIKit.res_rich(String(def["text"]), faction, 16), "lines": lines, "threat": {},
		"art": Art.tex("objects", obj["type"]), "framed": "unit", "flavour": Flavour.place(String(obj["type"]))}
	if kind == "lair":
		var relic := GameState.relic_words(obj)
		if obj["cleared"]:
			if relic != "":
				# Its victor fell in the fight: the relic waits for the next hero to enter.
				lines.append("[color=#d4a64a]%s still lies here.[/color]" % (relic.left(1).to_upper() + relic.substr(1)))
			if obj.has("rises_week"):
				lines.append("Its master rises again in week %d." % int(obj["rises_week"]))
		else:
			if int(obj.get("risen", 0)) > 0:
				lines.append("Risen again.")
			var strength := GameState.boss_strength_pct(obj)
			if strength != 0:
				lines.append("Its master is %d%% %s than at full strength." % [absi(strength), "stronger" if strength > 0 else "weaker"])
			# A relic that this place alone holds (a campaign map's): its definition does not tell of it.
			if relic != "" and not def.has("artifact") and not def.has("pool"):
				lines.append("[color=#d4a64a]They hold %s.[/color]" % relic)
	if GameState.is_guarded(obj):
		part["army"] = {"hero": null, "stacks": obj["guards"], "exact": false, "caption": "Guards" if kind == "lair" else "Guarded by"}
		if kind != "lair":
			lines.append("Beat the guards to take it.")
		var threat := _threat(gs, sel, cell)
		if not threat.is_empty():
			lines.append(_threat_line(sel, threat))
		part["threat"] = threat
	return part


## The land of the hex, and the chosen hero's road there.
static func _land_part(gs: GameState, sel, cell: Vector2i) -> Dictionary:
	var code := gs.terrain_at(cell)
	var t := GameData.terrain(code)
	var cost := int(t["cost"])
	var lines: Array = []
	var road := _road_line(gs, sel, cell)
	if road != "":
		lines.append(road)
	return {"kind": "land", "title": String(t["name"]), "sub": "Impassable" if cost < 0 else "%d move%s a hex" % [cost, "" if cost == 1 else "s"],
		"text": "", "lines": lines, "threat": {}, "art": Art.terrain(code, 1), "framed": "unit", "flavour": Flavour.terrain(code)}


static func _road_line(gs: GameState, sel, cell: Vector2i) -> String:
	if sel == null or sel["pos"] == cell or gs.move_cost(cell) < 0:
		return ""
	var p := gs.find_path(sel, cell)
	if p.is_empty():
		return "%s has no road there." % sel["name"]
	var cost := int(p["costs"][-1])
	var left := int(sel["move_left"])
	if cost <= left:
		return "%s can be there today: %d of %d moves left." % [sel["name"], cost, left]
	return "%s needs %d moves to get there, %d left today." % [sel["name"], cost, left]


static func _threat(gs: GameState, sel, cell: Vector2i) -> Dictionary:
	if sel == null or sel["pos"] == cell:
		return {}
	return gs.threat_at(sel, cell)


static func _threat_line(sel, threat: Dictionary) -> String:
	var odds: float = threat["odds"]
	var col := UIKit.GOOD if odds >= 0.7 else (UIKit.GOLD if odds >= 0.4 else UIKit.BAD)
	return "Threat for %s: [b][color=%s]%s[/color][/b]" % [sel["name"], UIKit.hex_color(col), threat["word"]]


## The names of `viewer`'s heroes among the hero ids, "" when none of them is theirs.
static func _heroes_named(gs: GameState, viewer: int, ids: Array) -> String:
	var names: Array = []
	for id in ids:
		var h = gs.hero_by_id(int(id))
		if h != null and int(h["owner"]) == viewer:
			names.append(String(h["name"]))
	return GameState._and_list(names) if not names.is_empty() else ""


static func _stronghold_art(faction: String) -> Texture2D:
	var t := Art.tex("strongholds", faction)
	return t if t != null else Art.tex("strongholds", faction + "_token")


## A stack's size the way the hover line and the attack preview say it, cut to one word
## for a card's corner.
static func short_size(count: int) -> String:
	var w := UIKit.size_word(count).trim_prefix("A ").trim_suffix(" of")
	return w.left(1).to_upper() + w.substr(1)


# --- The card --------------------------------------------------------------------

## Builds the card for `cell` beside the point `at` of the screen, inside `bounds` (the
## open map; the whole window when empty). Returns false when there is nothing to show.
func setup(gs: GameState, viewer: int, cell: Vector2i, sel, at: Vector2, bounds := Rect2()) -> bool:
	name = "PlaceInfo"
	_anchor = at
	_bounds = bounds
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	theme = UIKit.theme()
	var parts := sections(gs, viewer, cell, sel)
	if parts.is_empty():
		return false
	var land: Dictionary = parts[-1] if parts[-1]["kind"] == "land" else {}
	var main_parts: Array = parts.filter(func(p): return p["kind"] != "land")
	if main_parts.is_empty():
		main_parts = [land]
		land = {}
	_panel = UIKit.window(main_parts[0]["title"])
	_panel.name = "PlaceCard"
	_panel.mouse_filter = Control.MOUSE_FILTER_PASS   # a click on the card closes it too
	var v := UIKit.vbox(8)
	v.custom_minimum_size.x = WIDTH
	v.mouse_filter = Control.MOUSE_FILTER_PASS
	_panel.add_child(v)
	for i in main_parts.size():
		if i > 0:
			v.add_child(UIKit.rule())
		v.add_child(_part_view(main_parts[i], i > 0))
	if not land.is_empty():
		var foot: Array = ["[color=%s]%s · %s[/color]" % [UIKit.hex_color(UIKit.DIM), land["title"], land["sub"].to_lower()]]
		if String(land.get("flavour", "")) != "":
			foot[0] += "  [i][color=%s]%s[/color][/i]" % [UIKit.hex_color(Flavour.COLOUR), land["flavour"]]
		foot.append_array(land["lines"])
		v.add_child(_text("\n".join(foot), WIDTH, 14))
	add_child(_panel)
	_panel.modulate.a = 0.0
	_settle.call_deferred()
	return true


func _part_view(p: Dictionary, heading: bool) -> Control:
	var box := UIKit.vbox(6)
	box.mouse_filter = Control.MOUSE_FILTER_PASS
	if heading:
		box.add_child(UIKit.heading(p["title"], 16))
	var row := UIKit.hbox(12)
	row.mouse_filter = Control.MOUSE_FILTER_PASS
	var words_w := WIDTH
	if p["art"] != null:
		row.add_child(_picture(p))
		words_w -= PICTURE.x + 12
	var col := UIKit.vbox(4)
	col.mouse_filter = Control.MOUSE_FILTER_PASS
	col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	if p["sub"] != "":
		var sub := UIKit.caps(p["sub"], 13, UIKit.GOLD)
		sub.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		sub.custom_minimum_size.x = words_w
		col.add_child(sub)
	if p["text"] != "":
		col.add_child(_text(p["text"], words_w, 16))
	if String(p.get("flavour", "")) != "":
		col.add_child(Flavour.label(String(p["flavour"]), words_w, 14))
	if not p["lines"].is_empty() and not p.has("army"):
		col.add_child(_text("\n".join(p["lines"]), words_w, 15))
	row.add_child(col)
	box.add_child(row)
	if p.has("army"):
		box.add_child(_army_view(p["army"]))
		if not p["lines"].is_empty():
			box.add_child(_text("\n".join(p["lines"]), WIDTH, 15))
	return box


func _picture(p: Dictionary) -> Control:
	if p["framed"] == "hero":
		return UIKit.portrait_card(p["art"], "", "", PICTURE, true)
	# Map pieces are cut-outs: shown whole on the dark ground, not cropped.
	var c := Control.new()
	c.custom_minimum_size = PICTURE
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var bg := ColorRect.new()
	bg.color = UIKit.INK
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	c.add_child(bg)
	var tex: Texture2D = p["art"]
	var pic: TextureRect
	if p["kind"] == "town" or p["kind"] == "land" or p["kind"] == "unexplored":
		pic = Art.rect(tex, Vector2.ZERO)   # paintings fill the frame
		pic.mouse_filter = Control.MOUSE_FILTER_IGNORE
	else:
		pic = UIKit.picture(tex, Vector2.ZERO)
	pic.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	pic.offset_left = 5
	pic.offset_top = 5
	pic.offset_right = -5
	pic.offset_bottom = -5
	c.add_child(pic)
	c.add_child(UIKit.overlay_frame("frame_unit"))
	return c


func _army_view(army: Dictionary) -> Control:
	var v := UIKit.vbox(4)
	v.mouse_filter = Control.MOUSE_FILTER_PASS
	var row := UIKit.hbox(5)
	row.mouse_filter = Control.MOUSE_FILTER_PASS
	var exact: bool = army["exact"]
	# The list names each kind of troops once, all its stacks together.
	var total := {}
	var stacks := {}
	for st in army["stacks"]:
		var uid := String(st["unit"])
		var n := int(st["count"])
		total[uid] = int(total.get(uid, 0)) + n
		stacks[uid] = int(stacks.get(uid, 0)) + 1
		var said := "%d %s" % [n, GameData.unit(uid)["name"]] if exact else "%s %s" % [UIKit.size_word(n), GameData.unit(uid)["name"]]
		row.add_child(UIKit.portrait_card(Art.unit(uid), str(n) if exact else short_size(n), UIKit.unit_tooltip(uid, n) if exact else said, UNIT_CARD))
	var names: Array = []
	for uid: String in total:
		var n := int(total[uid])
		var said := "%d %s" % [n, GameData.unit(uid)["name"]] if exact else "%s %s" % [UIKit.size_word(n).to_lower(), GameData.unit(uid)["name"]]
		if int(stacks[uid]) > 1:
			said += " in %d bands" % int(stacks[uid])
		names.append(said)
	if army["stacks"].is_empty():
		names.append("no troops")
	var lead := String(army.get("caption", "Army"))
	v.add_child(_text("[color=%s]%s:[/color] %s" % [UIKit.hex_color(UIKit.DIM), lead, ", ".join(names)], WIDTH, 15))
	if not army["stacks"].is_empty():
		v.add_child(row)
	return v


func _text(bbcode: String, width: float, size: int) -> RichTextLabel:
	var r := UIKit.rich(bbcode)
	r.custom_minimum_size.x = width
	r.add_theme_font_size_override("normal_font_size", size)
	r.add_theme_font_size_override("italics_font_size", size)
	r.add_theme_font_size_override("bold_font_size", size)
	r.mouse_filter = Control.MOUSE_FILTER_PASS
	return r


## Sets the card beside the place, on the open map, then fades it in.
func _settle() -> void:
	if _panel == null or _done:
		return
	var room := _bounds if _bounds.has_area() else get_viewport_rect()
	_panel.reset_size()
	var sz := _panel.get_combined_minimum_size()
	_panel.size = sz
	var x := _anchor.x + 30.0
	if x + sz.x > room.end.x - 8.0:
		x = _anchor.x - 30.0 - sz.x
	var y := _anchor.y - sz.y * 0.35
	# The plaque stands above the frame's top edge: keep it in the room too.
	var top := room.position.y + 40.0
	_panel.position = Vector2(clampf(x, room.position.x + 8.0, maxf(room.position.x + 8.0, room.end.x - sz.x - 8.0)),
		clampf(y, top, maxf(top, room.end.y - sz.y - 8.0)))
	var tw := create_tween()
	tw.tween_property(_panel, "modulate:a", 1.0, 0.12)


func _gui_input(event: InputEvent) -> void:
	if _done:
		return
	if event is InputEventMouseButton and event.pressed:
		accept_event()
		var again: bool = event.button_index == MOUSE_BUTTON_RIGHT
		var at: Vector2 = event.global_position
		close()
		if again:
			look_again.emit(at)
	elif event is InputEventMouseMotion and _panel != null:
		var at: Vector2 = event.global_position
		if not _panel.get_global_rect().grow(40.0).has_point(at) and at.distance_to(_anchor) > LEAVE_PX:
			close()


func _input(event: InputEvent) -> void:
	if _done:
		return
	var k := event as InputEventKey
	if k == null or not k.pressed or k.echo:
		return
	# These keys only put the card away; any other key also does what it does on the map.
	if k.keycode in [KEY_ESCAPE, KEY_ENTER, KEY_KP_ENTER, KEY_SPACE]:
		get_viewport().set_input_as_handled()
	close()


func close() -> void:
	if _done:
		return
	_done = true
	closed.emit()
	queue_free()
