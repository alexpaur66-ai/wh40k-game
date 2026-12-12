extends RefCounted
## Tests of decision 0055: a small card shows a unit's or hero's token (the same figure painted again
## to be read small) and a small icon slot the icon's bold twin, and when there is none everything shows
## today's picture. Run by tests/run_tests.gd as test_small_art.

var t  # the test runner; t.check(cond, what)

const TESTS := [
	"a_small_card_takes_the_token",
	"the_painting_stays_without_a_token",
	"a_hero_finds_the_token_of_its_own_portrait",
	"a_small_icon_slot_takes_the_bold_twin",
	"tokens_and_twins_in_the_game_fit",
]


func run(runner) -> void:
	t = runner
	GameData.ensure_loaded()
	for name in TESTS:
		t.check(call(name) == true, "small art test %s ran to its end" % name)


func _fake() -> Texture2D:
	var img := Image.create(8, 10, false, Image.FORMAT_RGBA8)
	img.fill(Color(0.2, 0.4, 0.8))
	return ImageTexture.create_from_image(img)


## Puts `value` (a texture, or null for "there is none") where Art keeps what it found; returns what was there.
func _put(key: String, value) -> Dictionary:
	var saved := {"key": key, "had": Art._cache.has(key), "old": Art._cache.get(key)}
	Art._cache[key] = value
	return saved


func _restore(saved: Dictionary) -> void:
	if bool(saved["had"]):
		Art._cache[saved["key"]] = saved["old"]
	else:
		Art._cache.erase(saved["key"])


## The picture a card shows (the first TextureRect in it).
func _shown(card: Control) -> Texture2D:
	var rects := card.find_children("*", "TextureRect", true, false)
	var shown: Texture2D = rects[0].texture if not rects.is_empty() else null
	card.free()
	return shown


func a_small_card_takes_the_token() -> bool:
	var base: Texture2D = Art.unit("boyz")
	t.check(base != null and base.resource_path.begins_with("res://assets/art/units/"), "the Boyz have a painted card to start from")
	var fake := _fake()
	var saved := _put("units/boyz_token", fake)
	t.check(Art.token_of(base) == fake, "the token of a unit's painting is found")
	t.check(Art.small(base, Vector2(56, 70)) == fake, "the town's 56 px card takes it")
	t.check(Art.small(base, Vector2(68, 84)) == fake, "the map's 68 px army slot takes it")
	t.check(Art.small(base, Vector2(Art.SMALL_CARD - 1.0, 150)) == fake, "a card one pixel under the limit takes it")
	t.check(Art.small(base, Vector2(Art.SMALL_CARD, 150)) == base, "a card at the limit keeps the painting")
	t.check(Art.small(base, Vector2(240, 300)) == base, "the codex's big card keeps the painting")
	t.check(Art.small(base, Vector2.ZERO) == base, "a card of no size yet keeps the painting")
	t.check(Art.small(null, Vector2(56, 70)) == null, "no picture stays no picture")
	t.check(_shown(UIKit.portrait_card(base, "12", "Boyz", Vector2(56, 70))) == fake, "a small portrait card shows the token")
	t.check(_shown(UIKit.portrait_card(base, "12", "Boyz", Vector2(168, 210))) == base, "a large portrait card shows the painting")
	_restore(saved)
	return true


func the_painting_stays_without_a_token() -> bool:
	var base: Texture2D = Art.unit("boyz")
	var saved := _put("units/boyz_token", null)
	t.check(Art.token_of(base) == null, "no token, none found")
	t.check(Art.small(base, Vector2(56, 70)) == base, "a small card keeps today's painting without one")
	t.check(_shown(UIKit.portrait_card(base, "12", "Boyz", Vector2(56, 70))) == base, "and a small portrait card shows it")
	_restore(saved)
	# The other views of a painting are never swapped, and a picture that is no painting has no token.
	var fake := _fake()
	var s1 := _put("units/boyz_full_token", fake)
	var s2 := _put("units/boyz_token_token", fake)
	t.check(Art.token_of(Art.tex("units", "boyz_full")) == null, "a full view has no token")
	t.check(Art.token_of(_fake()) == null, "a picture made in code has no token")
	t.check(Art.token_of(Art.tex("terrain", "ash_plains_01")) == null, "a terrain tile has no token")
	t.check(Art.token_of(Art.medallion("canoness")) == null, "a medallion has no token")
	_restore(s1)
	_restore(s2)
	return true


func a_hero_finds_the_token_of_its_own_portrait() -> bool:
	var hero := {"class_id": "canoness", "name": "Aurelia Venn"}
	var base: Texture2D = Art.hero_of(hero)
	t.check(base != null and base.resource_path.begins_with("res://assets/art/heroes/"), "a Canoness has a painted portrait")
	var id: String = base.resource_path.get_file().get_basename() if base != null else "canoness"
	var fake := _fake()
	var saved := _put("heroes/%s_token" % id, fake)
	t.check(Art.small(base, Vector2(92, 173)) == fake, "the map panel's tall hero slot takes the token of that portrait")
	t.check(_shown(UIKit.portrait_card(base, "L3", "Aurelia", Vector2(60, 75), true)) == fake, "a small hero card shows it")
	t.check(_shown(UIKit.portrait_card(base, "L3", "Aurelia", Vector2(168, 210), true)) == base, "the hero window's card keeps the portrait")
	_restore(saved)
	return true


func a_small_icon_slot_takes_the_bold_twin() -> bool:
	var plain: Texture2D = UIKit.painted_icon("power_dark_pact")
	t.check(plain != null, "Dark Pact has a painted icon")
	var fake := _fake()
	var had: bool = UIKit._painted_icons.has("power_dark_pact_bold")
	var old = UIKit._painted_icons.get("power_dark_pact_bold")
	UIKit._painted_icons["power_dark_pact_bold"] = fake
	t.check(UIKit.badge("power", "dark_pact", 48.0) == fake, "a 48 px slot takes the bold twin")
	t.check(UIKit.badge("power", "dark_pact", Art.SMALL_ICON - 1.0) == fake, "a slot one pixel under the limit takes it")
	t.check(UIKit.badge("power", "dark_pact", Art.SMALL_ICON) == plain, "a slot at the limit keeps the icon")
	t.check(UIKit.badge("power", "dark_pact", 96.0) == plain, "the codex's 96 px slot keeps the icon")
	t.check(UIKit.badge("power", "dark_pact") == plain, "a call with no size keeps the icon")
	t.check(_shown(UIKit.power_tile("dark_pact", 48)) == fake, "a small power tile shows the twin")
	t.check(_shown(UIKit.power_tile("dark_pact", 96)) == plain, "a large power tile shows the icon")
	if had:
		UIKit._painted_icons["power_dark_pact_bold"] = old
	else:
		UIKit._painted_icons.erase("power_dark_pact_bold")
	return true


## Whatever tokens and twins the game holds belong to something and are the size the importer makes
## (tools/art/import_sheets.py): a token 256 x 320 for a unit or a hero portrait, a twin 128 x 128 for a
## painted icon. Nothing to check until the first ones are imported.
func tokens_and_twins_in_the_game_fit() -> bool:
	var ids := {"units": {}, "heroes": {}}
	for uid in GameData.units:
		ids["units"][String(uid)] = true
	ids["units"]["ancient_at_stair"] = true
	for file in DirAccess.get_files_at("res://assets/art/heroes/"):
		if file.ends_with(".webp") and not file.ends_with("_token.webp") and not file.ends_with("_medallion.webp"):
			ids["heroes"][file.get_basename()] = true
	var tokens := 0
	for kind in ["units", "heroes"]:
		for file in DirAccess.get_files_at("res://assets/art/%s/" % kind):
			if not file.ends_with("_token.webp"):
				continue
			tokens += 1
			var id: String = file.trim_suffix("_token.webp")
			t.check(ids[kind].has(id), "%s/%s belongs to a %s" % [kind, file, kind.trim_suffix("s")])
			var img: Texture2D = Art.tex(kind, id + "_token")
			t.check(img != null and img.get_width() == 256 and img.get_height() == 320, "%s/%s is 256 x 320" % [kind, file])
	var twins := 0
	for file in DirAccess.get_files_at("res://assets/art/icons/"):
		if not file.ends_with("_bold.webp"):
			continue
		twins += 1
		var plain := file.trim_suffix("_bold.webp")
		t.check(FileAccess.file_exists("res://assets/art/icons/%s.webp" % plain), "icons/%s has the icon it is the twin of" % file)
		var tw: Texture2D = UIKit.painted_icon(plain + "_bold")
		t.check(tw != null and tw.get_width() == 128 and tw.get_height() == 128, "icons/%s is 128 x 128" % file)
	print("small art: %d tokens, %d bold twins in the game" % [tokens, twins])
	return true
