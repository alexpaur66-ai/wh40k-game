class_name Art
## Looks up images by kind and id. Hand-made or AI-painted art in
## res://assets/art/<kind>/<id>.png wins; otherwise the procedural art made by
## tools/art/make_art.py in res://assets/gen/<kind>/<id>.png is used. Returns null
## when neither exists, so callers can fall back to drawing in code.
##
## Kinds and ids follow /mnt/project-files/design/art-audio/art-audio-direction.md §5:
## terrain/<terrain name>, units/<unit id>, heroes/<class id>, objects/<object id>,
## strongholds/<faction>_token, emblems/<faction>, screens/<name>, ui/<name>.

static var _cache := {}


static func tex(kind: String, id: String) -> Texture2D:
	var key := kind + "/" + id
	if _cache.has(key):
		return _cache[key]
	var t: Texture2D = null
	for root in ["res://assets/art/", "res://assets/gen/"]:
		var p: String = root + key + ".png"
		if ResourceLoader.exists(p):
			t = load(p)
			break
	_cache[key] = t
	return t


static func unit(id: String) -> Texture2D:
	return tex("units", id)


static func hero(class_id: String) -> Texture2D:
	return tex("heroes", class_id)


static func emblem(faction: String) -> Texture2D:
	return tex("emblems", faction)


## A TextureRect sized to `size`, keeping the aspect ratio and cropping to fill.
static func rect(t: Texture2D, size: Vector2) -> TextureRect:
	var r := TextureRect.new()
	r.texture = t
	r.custom_minimum_size = size
	r.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	r.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	r.mouse_filter = Control.MOUSE_FILTER_PASS
	return r
