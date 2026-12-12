class_name Art
## Looks up images by kind and id. Hand-made or AI-painted art in
## res://assets/art/<kind>/<id>.png wins; otherwise the procedural art made by
## tools/art/make_art.py in res://assets/gen/<kind>/<id>.png is used. Returns null
## when neither exists, so callers can fall back to drawing in code. Interface icons
## and faction emblems come first from the UI forge (res://assets/ui/<kind>/<id>.png,
## tools/ui/make_ui.py), so they match the frames around them (decision 0017).
##
## Kinds and ids follow /mnt/project-files/design/art-audio/art-audio-direction.md §5:
## terrain/<terrain name>, units/<unit id>, heroes/<class id>, objects/<object id>,
## strongholds/<faction>_token, emblems/<faction>, screens/<name>, ui/<name>.

const _FIRES := preload("res://scripts/ui/art_anchors.gd")
const _CUTOUTS := preload("res://scripts/ui/cutout_table.gd")
## Kinds the UI forge makes (assets/ui/<kind>/).
const _FORGED := ["icons", "emblems"]

static var _cache := {}


static func tex(kind: String, id: String) -> Texture2D:
	var key := kind + "/" + id
	if _cache.has(key):
		return _cache[key]
	var t: Texture2D = null
	var roots := ["res://assets/art/", "res://assets/gen/"]
	if kind in _FORGED:
		roots.push_front("res://assets/ui/")
	for root: String in roots:
		for ext in [".png", ".webp", ".jpg", ".jpeg"]:
			var p: String = root + key + ext
			if ResourceLoader.exists(p):
				t = load(p)
				break
		if t != null:
			break
	_cache[key] = t
	return t


static func unit(id: String) -> Texture2D:
	return tex("units", id)


# --- Small cards and icons (decision 0053) ---
# A unit's or hero's painting is a scene made to be looked at large: in a slot 56 px wide it is the same
# fire, smoke and crowd as its neighbours. A "token" is the same unit painted again to be read small
# (tools/art/import_sheets.py, kind "cards": one subject, a bold shape, its faction's own colours on a
# calm field): assets/art/units/<id>_token and assets/art/heroes/<id>_token, 256 x 320 like the card.
# An icon's "bold" twin is assets/art/icons/<kind>_<id>_bold, 128 x 128. Until one exists every call here
# hands back today's picture, so the game looks the same as before; the codex's pages, the battle's opening
# and the large windows keep the painting whatever exists.

## Cards narrower than this many pixels show the token when there is one.
const SMALL_CARD := 120.0
## Icons in a slot smaller than this many pixels show their bold twin when there is one.
const SMALL_ICON := 64.0


## The token of a unit or hero painting (what unit(), hero() or hero_of() gave), or null when there is
## none or `painting` is not one of those paintings (or is already a token, a full view, a medallion).
static func token_of(painting: Texture2D) -> Texture2D:
	if painting == null:
		return null
	var path: String = painting.resource_path
	for kind: String in ["units", "heroes"]:
		if not path.begins_with("res://assets/art/%s/" % kind):
			continue
		var id: String = path.get_file().get_basename()
		for tail: String in ["_token", "_full", "_medallion", "_mask"]:
			if id.ends_with(tail):
				return null
		return tex(kind, id + "_token")
	return null


## The picture to put in a card `size` pixels large: the token of `painting` when the card is small and it
## has one, else `painting` itself. A card of no size yet (width 0) keeps the painting.
static func small(painting: Texture2D, size: Vector2) -> Texture2D:
	if painting == null or size.x <= 0.0 or size.x >= SMALL_CARD:
		return painting
	var token: Texture2D = token_of(painting)
	return token if token != null else painting


static func hero(class_id: String) -> Texture2D:
	return tex("heroes", class_id)


static func emblem(faction: String) -> Texture2D:
	return tex("emblems", faction)


static func medallion(class_id: String) -> Texture2D:
	return tex("heroes", class_id + "_medallion")


## One hero's portrait. A class with more than one painting (heroes/<class>_02, _03 ...)
## gives each hero one of them for life, picked by the hero's name.
static func hero_of(h: Dictionary) -> Texture2D:
	return tex("heroes", _hero_key(h))


## One hero's round medallion for the map, matching hero_of().
static func medallion_of(h: Dictionary) -> Texture2D:
	var t := tex("heroes", _hero_key(h) + "_medallion")
	return t if t != null else medallion(String(h["class_id"]))


static func _hero_key(h: Dictionary) -> String:
	var cid := String(h["class_id"])
	var n := 1
	while tex("heroes", "%s_%02d" % [cid, n + 1]) != null:
		n += 1
	if n == 1:
		return cid
	var pick := absi(hash(String(h.get("name", "")))) % n
	return cid if pick == 0 else "%s_%02d" % [cid, pick + 1]


## The five poses a battle model is painted in (pose sheets BM-*, docs/art part 4b; decision 0018).
const POSES := ["idle", "move", "attack", "hit", "death"]


## A battle model's poses, {pose: Texture2D}, from assets/art/figures/<id>_<pose> (made by
## tools/art/import_figures.py); empty when the model has no idle pose, so the card is drawn instead.
## `id` is a unit id, or "hero_<class>" for a hero.
static func figure(id: String) -> Dictionary:
	var idle := tex("figures", id + "_idle")
	if idle == null:
		return {}
	var out := {}
	for p: String in POSES:
		var t := tex("figures", id + "_" + p)
		out[p] = t if t != null else idle
	return out


## The silhouettes of a battle model's poses in white, {pose: Texture2D}, from
## assets/art/figures/<id>_<pose>_mask (tools/art/import_figures.py): its outline, the gold rim of the
## one whose turn it is and the white flash of a blow. Empty when the model has none.
static func figure_masks(id: String) -> Dictionary:
	var idle := tex("figures", id + "_idle_mask")
	if idle == null:
		return {}
	var out := {}
	for p: String in POSES:
		var t := tex("figures", id + "_" + p + "_mask")
		out[p] = t if t != null else idle
	return out


## The battle figure cut out of a unit's or hero's painting (tools/art/cut_figures.py, decision 0020):
## the battlefield's stand-in until the real battle model (figure() above) is painted. `id` is a unit
## id, or "hero_<class>" (hero_cutout_of picks a hero's own painting). Null when there is none.
static func cutout(id: String) -> Texture2D:
	return tex("cutouts", id)


## The cut-out's silhouette in white (its outline and the flash of a blow).
static func cutout_mask(id: String) -> Texture2D:
	return tex("cutouts", id + "_mask")


## Which way the cut-out faces in its painting (1 right, -1 left) and how many figures a full squad
## shows: {"face": int, "squad": int}, from tools/art/cutouts.json.
static func cutout_row(id: String) -> Dictionary:
	var row: Dictionary = _CUTOUTS.FIGURES.get(id, {"face": 1, "squad": 1})
	return row


## The id of a hero's cut-out: the one cut from the same painting as its portrait (hero_of).
static func hero_cutout_id(h: Dictionary) -> String:
	var id := "hero_" + _hero_key(h)
	return id if cutout(id) != null else "hero_" + String(h["class_id"])


static func icon(id: String) -> Texture2D:
	return tex("icons", id)


## Terrain tile for a terrain code ("." "=" "r" "h" "#" "~"), variant 1-3.
static func terrain(code: String, variant: int) -> Texture2D:
	var names := {".": "ash_plains", "=": "imperial_road", "r": "hive_ruins", "h": "hills", "#": "crags", "~": "toxic_sludge"}
	var t := tex("terrain", "%s_%02d" % [names.get(code, "ash_plains"), variant])
	if t == null:
		t = tex("terrain", "%s_01" % names.get(code, "ash_plains"))
	return t


## Where fires burn on a painted cut-out ("objects/<id>", "strongholds/<faction>_token"):
## [x, y, r] in 0..1 of the image (r as a share of its width), from
## scripts/ui/art_anchors.gd (written by tools/art/import_painted.py); empty for other art.
static func anchors(key: String) -> Array:
	var out: Array = _FIRES.FIRES.get(key, [])
	return out


## A TextureRect sized to `size`, keeping the aspect ratio and cropping to fill.
static func rect(t: Texture2D, size: Vector2) -> TextureRect:
	var r := TextureRect.new()
	r.texture = t
	r.custom_minimum_size = size
	r.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	r.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	r.mouse_filter = Control.MOUSE_FILTER_PASS
	return r
