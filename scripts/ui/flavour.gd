class_name Flavour
extends RefCounted
## The setting's voice (decision 0052): one line per troop, hero class, skill, sub-faction,
## building, map place, land and monster family, a thought for each day per faction and the
## battle cries, from data/flavour.json. A line goes in italics under what a thing does, never
## in its place; everything here returns "" when there is no line, so callers can skip it.

const PATH := "res://data/flavour.json"
## The colour of a flavour line on dark velvet: faded parchment, a little warm.
const COLOUR := Color("#b9a98a")

static var _data: Dictionary = {}


static func data() -> Dictionary:
	if _data.is_empty():
		var f := FileAccess.open(PATH, FileAccess.READ)
		if f != null:
			var parsed: Variant = JSON.parse_string(f.get_as_text())
			if parsed is Dictionary:
				_data = parsed
	return _data


static func _line(kind: String, id: String) -> String:
	var d: Variant = data().get(kind, {})
	if d is Dictionary:
		return String((d as Dictionary).get(id, ""))
	return ""


static func unit(id: String) -> String:
	return _line("units", id)


static func hero_class(id: String) -> String:
	return _line("classes", id)


static func skill(id: String) -> String:
	return _line("skills", id)


static func subfaction(id: String) -> String:
	return _line("subfactions", id)


static func family(id: String) -> String:
	return _line("families", id)


## A map place by its object type (data/world.json "objects").
static func place(type: String) -> String:
	return _line("objects", type)


## The land by its terrain letter (data/world.json "terrain").
static func terrain(ch: String) -> String:
	return _line("terrain", ch)


static func building(id: String, faction: String) -> String:
	var by: Variant = data().get("buildings", {}).get(faction, {})
	if by is Dictionary:
		return String((by as Dictionary).get(id, ""))
	return ""


## The faction's thought for the day: the same all day long for everyone, the next one tomorrow.
static func thought(faction: String, day: int) -> String:
	var list: Variant = data().get("thoughts", {}).get(faction, [])
	if not (list is Array) or (list as Array).is_empty():
		return ""
	var a: Array = list
	return String(a[posmod(day - 1, a.size())])


## What the faction calls its thought for the day ("Thought for the day", "Wot da boss sez").
static func thought_title(faction: String) -> String:
	return _line("thought_titles", faction)


## A battle cry of a faction or a monster family; `pick` chooses which.
static func cry(side: String, pick := 0) -> String:
	var list: Variant = data().get("cries", {}).get(side, [])
	if not (list is Array) or (list as Array).is_empty():
		return ""
	var a: Array = list
	return String(a[posmod(pick, a.size())])


## The line in italics as a text block of `width` (0: as wide as its parent gives it).
static func label(text: String, width := 0.0, size := 15, colour := COLOUR, centre := false) -> Control:
	var r := UIKit.rich(("[center][i]%s[/i][/center]" if centre else "[i]%s[/i]") % text)
	r.add_theme_color_override("default_color", colour)
	r.add_theme_font_size_override("italics_font_size", size)
	r.custom_minimum_size = Vector2(width, 0)
	return r


## The line for a tooltip: on its own paragraph, in quotes.
static func tip(text: String) -> String:
	return "" if text == "" else "\n\n“%s”" % text
