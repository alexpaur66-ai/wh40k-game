extends Control
## Credits panel, opened from the title screen. Lists every music track that comes
## from someone else, read from assets/audio/music_credits.json (written by
## tools/audio/import_music.py from tools/audio/music_sources.json), so the in-game
## attribution always matches what ships, then the artists whose outlines the interface's
## icons and ornaments are forged from and the makers of its lettering (decision 0083).
## Esc, Close or a click outside shuts it.

const MUSIC_CREDITS := "res://assets/audio/music_credits.json"
## The artists of game-icons.net whose outlines tools/ui/glyphs.json holds, the busiest first
## (docs/credits-icons.md says which outline is whose; tests/run_tests.gd checks this list
## against that file, so a glyph by someone new fails until they are named here).
const ICON_ARTISTS := ["Lorc", "Delapouite", "Sbed", "Skoll", "Lucas", "DarkZaitzev"]


## Credited music tracks: [{id, title, author, licence, licence_url, source, changes}].
## Empty when every track is synthesised (no file, or an empty list).
static func music_rows() -> Array:
	if not FileAccess.file_exists(MUSIC_CREDITS):
		return []
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(MUSIC_CREDITS))
	return parsed if parsed is Array else []


## Credits as BBCode, links as [url] tags.
static func bbcode() -> String:
	var gold := "#" + UIKit.GOLD.to_html(false)
	var t := "[center][font_size=30][color=%s]Crusade of Embers[/color][/font_size]\n" % gold
	t += "A private, non-commercial fan game made for two players.[/center]\n\n"
	t += "[color=%s]Music[/color]\n" % gold
	var rows := music_rows()
	# One entry per track, even when a track plays in more than one place.
	var seen := {}
	var order: Array = []
	for r in rows:
		var key: String = "%s|%s" % [r.get("title", ""), r.get("author", "")]
		if not seen.has(key):
			seen[key] = []
			order.append(r)
		seen[key].append(String(r.get("id", "")).replace("_", " ").capitalize())
	if order.is_empty():
		t += "All music was synthesised for this game.\n"
	for r in order:
		var title: String = r.get("title", "")
		var author: String = r.get("author", "")
		var lic: String = r.get("licence", "")
		var lic_url: String = r.get("licence_url", "")
		var src: String = r.get("source", "")
		var key: String = "%s|%s" % [title, author]
		t += "\"%s\" by %s" % [_link(title, src), author]
		t += _origin(src)
		t += ", licensed under %s." % _link(lic, lic_url)
		t += " [color=#8f8a7e](%s) %s[/color]\n" % [", ".join(seen[key]), r.get("changes", "")]
	if not order.is_empty():
		t += "Music marked (from Warzone 2100) or (from Battle for Wesnoth) comes from those free, open-source games (wz2100.net, wesnoth.org); music marked (from OpenGameArt) was given to the public domain on OpenGameArt.org. Our thanks to their composers. "
		t += "The GNU GPL v2 text ships with this game in assets/audio/licenses/GPL-2.0.txt. "
		t += "Other music was synthesised for this game.\n"
	t += "\n[color=%s]Sound[/color]\n" % gold
	t += "Sound effects and ambience were synthesised for this game.\n"
	t += "\n[color=%s]Interface[/color]\n" % gold
	t += "Icons made by %s of %s, licensed under %s. The interface's icons, the skulls, wings and signs on its frames, the mouse cursors and the signs of many powers are forged from their outlines: the game's forge raises, wears and lights them, so they are changed from the originals. " % [_names(ICON_ARTISTS), _link("game-icons.net", "https://game-icons.net"), _link("CC BY 3.0", "https://creativecommons.org/licenses/by/3.0/")]
	t += "Lettering: Texturina by the Texturina Project Authors (Omnibus-Type), New Rocker by Pablo Impallari, Brenda Gallo and Rodrigo Fuenzalida, and EB Garamond by the EB Garamond Project Authors, each under the %s (its text ships beside each font in assets/fonts).\n" % _link("SIL Open Font License 1.1", "https://openfontlicense.org")
	t += "\n[color=%s]Visual effects[/color]\n" % gold
	t += "Many battle and map effects are baked from %s by Patch, which adapts parts of Hugo Duprez's Sprite Fusion effects, under the MIT licence (its text ships in assets/fx/NOTICE.md). " % _link("pixelfx", "https://github.com/patch-gg/pixelfx")
	t += "Other effects were drawn in code for this game.\n"
	t += "\n[color=#8f8a7e]Warhammer 40,000 and its names are trademarks of Games Workshop Limited. "
	t += "This fan game is not affiliated with or endorsed by Games Workshop.[/color]"
	return t


## Where a credited track was published, as " (from ...)", or "" when unknown.
static func _origin(src: String) -> String:
	if src.contains("wesnoth"):
		return " (from Battle for Wesnoth)"
	if src.contains("Warzone2100"):
		return " (from Warzone 2100)"
	if src.contains("opengameart.org"):
		return " (from OpenGameArt)"
	return ""


## "A, B and C".
static func _names(names: Array) -> String:
	if names.size() < 2:
		return ", ".join(names)
	return "%s and %s" % [", ".join(names.slice(0, names.size() - 1)), names[names.size() - 1]]


static func _link(text: String, url: String) -> String:
	if url.begins_with("https://") or url.begins_with("http://"):
		return "[url=%s]%s[/url]" % [url, text]
	return text


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	var dim := ColorRect.new()
	dim.color = Color(0, 0, 0, 0.6)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	dim.gui_input.connect(func(e: InputEvent):
		if e is InputEventMouseButton and e.pressed:
			close())
	add_child(dim)
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(center)
	# The forged window with its title plaque, like the sound panel (decision 0017).
	var panel := UIKit.window("Credits")
	panel.theme = UIKit.theme()
	panel.custom_minimum_size = Vector2(780, 0)
	center.add_child(panel)
	var box := UIKit.vbox(12)
	panel.add_child(box)
	var text := RichTextLabel.new()
	text.bbcode_enabled = true
	text.fit_content = false
	text.scroll_active = true
	text.custom_minimum_size = Vector2(720, 460)
	text.add_theme_font_size_override("normal_font_size", 17)
	text.add_theme_color_override("default_color", UIKit.PARCHMENT)
	text.text = bbcode()
	text.meta_clicked.connect(func(meta: Variant): OS.shell_open(str(meta)))
	box.add_child(UIKit.well(text))
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_END
	box.add_child(row)
	var close_b := UIKit.button("Close  [Esc]", close)
	row.add_child(close_b)
	# Keyboard focus moves into the panel and stays there: Enter/Space close it
	# instead of pressing the menu button behind it again.
	var here := close_b.get_path()
	for side in [SIDE_LEFT, SIDE_TOP, SIDE_RIGHT, SIDE_BOTTOM]:
		close_b.set_focus_neighbor(side, here)
	close_b.focus_next = here
	close_b.focus_previous = here
	close_b.grab_focus.call_deferred()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		close()


func close() -> void:
	Audio.sfx("ui_close")
	queue_free()
