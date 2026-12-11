class_name MapGround
extends RefCounted
## The world map's ground and fog (decision 0025).
##
## Ground: once per map, the terrain paintings are mixed hex by hex on the GPU
## (map_ground.gdshader: the three variants of each land, soft ragged seams between lands, a
## colour grade per region, brighter mid-tones) into chunk textures of 512 world pixels at
## two texels a pixel. The chunks are read back with mipmaps and drawn by one layer behind
## the map (MapGroundLayer), so the map draws a handful of quads a frame instead of
## hundreds of textured hexes. The terrain never changes during a game: a new map (a new
## campaign chapter) bakes anew.
##
## Fog: one quad over the map and far past it (map_fog.gdshader), fed a tiny texture of
## what the viewer has explored and sees, rewritten only when that changes.
##
## Headless (the tests) nothing bakes: `ready` stays false and MapView draws the ground the
## old way, polygon by polygon.
##
## Relief and liquid (decision 0044): the bake lights the land's height with the map's sun, and
## keeps in each chunk's alpha where the sludge lies as liquid. The ground layer draws the chunks
## opaque; the liquid layer (map_liquid.gdshader) draws them again over the sludge, flowing,
## glinting and lapping at its shores. The fog shader also casts the shadows of the high clouds
## (MapClouds) on the known land.

const BAKE_SCALE := 2.0             # texels per world pixel in a baked chunk
const CHUNK_PX := 1024              # texels per side of a chunk
const NAMES := [".", "=", "r", "h", "#", "~"]   # terrain index in the shader

## How each kind of place colours the land around it: [warm forges, sick green, pale gold, cold violet].
const WARM := ["manufactorum", "refinery", "great_forge", "forge_door", "works_gate", "scrap_gate", "muster_square",
	"iron_graves", "feral_camp", "feral_stockade", "gun_gallery", "garrison_redoubt", "sump_tribe"]
const GREEN := ["zombie_pit", "plague_rift", "spore_crater", "hab_outbreak", "turned_den", "sluice_gate", "brood_temple",
	"genestealer_lair", "capillary_towers"]
const GOLD := ["memorial", "waystone", "reliquary", "candle_mile", "kneeling_stone", "pilgrims_gate",
	"hymnal_wall", "lantern_stair", "sanctorum", "field_of_staves", "last_well", "penitent_gate", "penitent_postern",
	"standing_choir", "choir_band", "choir_watch", "great_congregation", "stair_head", "sanctum_stair", "sergeants_post"]
const COLD := ["necron_tomb", "overlord_vault", "null_spire", "hall_of_slabs", "ring_wardens", "long_trace"]

var map: MapView
var ready := false                  # the chunks are baked and drawn
var chunks: Array = []              # [Rect2 world, ImageTexture]
var layer: MapGroundLayer
var liquid: MapGroundLayer           # the chunks again, over the sludge, flowing
var fog: Node2D
var _sig := 0
var _for_gs: GameState            # the game whose map is baked (or baking)
var _baking := false
var _land_img: Image                # per hex: the colour grade (rgb / 2) and light (a / 2)
var _state_img: Image               # what the viewer knows now (r explored, g in sight)
var _state_tex: ImageTexture
var _prev_img: Image                # what the fog showed before the last change
var _prev_tex: ImageTexture
var _reveal := 1.0                  # 0..1 how far the fog has rolled from _prev to _state
var _fog_mat: ShaderMaterial


static func can_bake() -> bool:
	return DisplayServer.get_name() != "headless"


func setup(m: MapView) -> void:
	map = m
	if not can_bake():
		return
	layer = MapGroundLayer.new()
	layer.ground = self
	layer.show_behind_parent = true
	layer.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	layer.texture_repeat = CanvasItem.TEXTURE_REPEAT_DISABLED
	var opaque := ShaderMaterial.new()
	opaque.shader = Shader.new()
	opaque.shader.code = "shader_type canvas_item;\nvoid fragment() {\n\tCOLOR = vec4(texture(TEXTURE, UV).rgb * COLOR.rgb, 1.0);\n}\n"
	layer.material = opaque
	m.add_child(layer)
	liquid = MapGroundLayer.new()
	liquid.ground = self
	liquid.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	liquid.texture_repeat = CanvasItem.TEXTURE_REPEAT_DISABLED
	var lm := ShaderMaterial.new()
	lm.shader = load("res://scripts/ui/map_liquid.gdshader")
	liquid.material = lm
	liquid.visible = false
	m.add_child(liquid)
	m.move_child(liquid, 0)
	fog = MapFogLayer.new()
	fog.ground = self
	_fog_mat = ShaderMaterial.new()
	_fog_mat.shader = load("res://scripts/ui/map_fog.gdshader")
	var smoke := Art.tex("map", "smoke")
	if smoke != null:
		_fog_mat.set_shader_parameter("smoke", smoke)
	_fog_mat.set_shader_parameter("hex_size", MapView.HEX_SIZE)
	_fog_mat.set_shader_parameter("cloud_scale", MapClouds.SCALE)
	_fog_mat.set_shader_parameter("cloud_shadow", 0.2 * cloud_shadow_k)
	_fog_mat.set_shader_parameter("cloud_wind", MapClouds.WIND)
	# A painted shroud (assets/art/terrain/shroud) colours the smoke; the generated one does not.
	for ext in [".webp", ".png", ".jpg"]:
		if ResourceLoader.exists("res://assets/art/terrain/shroud" + ext):
			_fog_mat.set_shader_parameter("shroud_paint", load("res://assets/art/terrain/shroud" + ext))
			_fog_mat.set_shader_parameter("use_paint", true)
			break
	fog.material = _fog_mat
	fog.visible = false
	m.add_child(fog)


## Puts the fog above the map's own drawing and the life layers, under heroes and markers.
func place_fog(index: int) -> void:
	if fog != null:
		map.move_child(fog, index)


## True while the ground and fog layers carry the map (so MapView skips its old drawing).
func active() -> bool:
	return ready and fog != null


## Bakes the ground for the map in play when it is not baked yet (a new game, a new chapter).
func ensure() -> void:
	if layer == null or map.gs == null or _baking or map.gs == _for_gs:
		return
	var gs := map.gs
	_for_gs = gs
	var sig := hash([gs.data.get("map_id", ""), gs.width(), gs.height(), _terrain_rows(gs), _places(gs)])
	if sig == _sig and ready:
		return   # the same map (a loaded save, the next seat)
	_sig = sig
	ready = false
	fog.visible = false
	liquid.visible = false
	_bake.call_deferred(sig)


## How strongly the land's relief is lit (decision 0044; 0 bakes it flat, for comparisons).
static var relief_k := 1.0
## How dark the clouds' shadows lie on the land (decision 0044).
static var cloud_shadow_k := 1.0

const REVEAL_TIME := 0.9            # seconds the smoke takes to roll back off new land


## Rewrites the fog's picture of what the viewer knows: one texel per hex. The smoke rolls
## back off newly seen land over a moment (and a veil drifts over land left behind), unless
## `snap` (another seat, another game) says to show the new state at once.
func update_fog(explored: Dictionary, seen: Dictionary, snap := false) -> void:
	if fog == null or map.gs == null:
		return
	var gs := map.gs
	var w := gs.width()
	var h := gs.height()
	var fresh := _state_img == null or _state_img.get_width() != w or _state_img.get_height() != h
	var now := Image.create(w, h, false, Image.FORMAT_RGBA8)
	for y in h:
		for x in w:
			var c := Vector2i(x, y)
			now.set_pixel(x, y, Color(1.0 if explored.has(c) else 0.0, 1.0 if seen.has(c) else 0.0, 0.0, 1.0))
	if fresh or snap:
		_prev_img = now.duplicate()
	else:
		# Start from what is on screen now, even when the last roll is not finished.
		var k := smoothstep(0.0, 1.0, _reveal)
		for y in h:
			for x in w:
				_prev_img.set_pixel(x, y, _prev_img.get_pixel(x, y).lerp(_state_img.get_pixel(x, y), k))
	_state_img = now
	_reveal = 1.0 if (fresh or snap) else 0.0
	if fresh or _state_tex == null:
		_state_tex = ImageTexture.create_from_image(_state_img)
		_prev_tex = ImageTexture.create_from_image(_prev_img)
		_fog_mat.set_shader_parameter("state", _state_tex)
		_fog_mat.set_shader_parameter("state_prev", _prev_tex)
		_fog_mat.set_shader_parameter("dims", Vector2i(w, h))
	else:
		_state_tex.update(_state_img)
		_prev_tex.update(_prev_img)
	_fog_mat.set_shader_parameter("reveal", _reveal)


## Rolls the smoke on; MapView calls it every frame.
func tick(delta: float) -> void:
	if _reveal < 1.0 and _fog_mat != null:
		_reveal = minf(1.0, _reveal + delta / REVEAL_TIME)
		_fog_mat.set_shader_parameter("reveal", _reveal)


func _terrain_rows(gs: GameState) -> String:
	var s := ""
	for y in gs.height():
		for x in gs.width():
			s += gs.terrain_at(Vector2i(x, y))
	return s


func _places(gs: GameState) -> Array:
	var out: Array = []
	for o in gs.data["objects"]:
		if String(o["type"]) in WARM or String(o["type"]) in GREEN or String(o["type"]) in GOLD or String(o["type"]) in COLD:
			out.append([o["type"], o["pos"]])
	for t in gs.data["towns"]:
		out.append(["town", t["pos"]])
	return out


## The world rectangle the ground covers: the map and two hexes round it.
func ground_rect() -> Rect2:
	var hx := MapView.HEX_SIZE
	var r := Rect2(Vector2(-hx * Hex.SQRT3 / 2.0, -hx), map.map_pixel_size())
	return r.grow(hx * 2.0)


func _bake(sig: int) -> void:
	if sig != _sig or map.gs == null:
		return
	_baking = true
	var t0 := Time.get_ticks_msec()
	var gs := map.gs
	var paint := _paint_array()
	if paint == null:
		_baking = false
		return
	var cells := ImageTexture.create_from_image(_cells_image(gs))
	_land_img = _land_image(gs)
	var land := ImageTexture.create_from_image(_land_img)
	var shader: Shader = load("res://scripts/ui/map_ground.gdshader")
	var seed := float(absi(hash(String(gs.data.get("map_id", "")))) % 997) * 0.37
	var area := ground_rect()
	var span := CHUNK_PX / BAKE_SCALE
	var nx := int(ceil(area.size.x / span))
	var ny := int(ceil(area.size.y / span))
	var ports: Array = []
	for j in ny:
		for i in nx:
			var origin := area.position + Vector2(i, j) * span
			var vp := SubViewport.new()
			vp.size = Vector2i(CHUNK_PX, CHUNK_PX)
			vp.disable_3d = true
			vp.transparent_bg = true   # the alpha carries the liquid
			vp.render_target_update_mode = SubViewport.UPDATE_ONCE
			var rect := ColorRect.new()
			rect.size = Vector2(CHUNK_PX, CHUNK_PX)
			var mat := ShaderMaterial.new()
			mat.shader = shader
			mat.set_shader_parameter("cells", cells)
			mat.set_shader_parameter("land", land)
			mat.set_shader_parameter("paint", paint)
			mat.set_shader_parameter("dims", Vector2i(gs.width(), gs.height()))
			mat.set_shader_parameter("origin", origin)
			mat.set_shader_parameter("span", Vector2(span, span))
			mat.set_shader_parameter("hex_size", MapView.HEX_SIZE)
			mat.set_shader_parameter("tile_world", MapView.TILE_WORLD)
			mat.set_shader_parameter("seed", seed)
			mat.set_shader_parameter("lift", 0.84 if not _dark_map(gs) else 0.92)
			mat.set_shader_parameter("relief", relief_k)
			mat.set_shader_parameter("bump", relief_k)
			rect.material = mat
			vp.add_child(rect)
			map.add_child(vp)
			ports.append([vp, Rect2(origin, Vector2(span, span))])
	await RenderingServer.frame_post_draw
	await RenderingServer.frame_post_draw
	_baking = false
	if not is_instance_valid(map):
		return
	var out: Array = []
	var looks := {}
	for pr in ports:
		var vp: SubViewport = pr[0]
		if not is_instance_valid(vp):
			continue
		var img := vp.get_texture().get_image()
		if img != null and not img.is_empty():
			img.convert(Image.FORMAT_RGBA8)
			for k in 6:
				looks[img.get_pixel(97 + k * 151, 211 + k * 113).to_rgba32()] = true
			img.generate_mipmaps()
			out.append([pr[1], ImageTexture.create_from_image(img)])
		vp.queue_free()
	if looks.size() < 4:
		out.clear()   # the shader drew nothing real on this machine: keep the old drawing
	if out.size() != ports.size():
		return   # nothing rendered: keep the old drawing
	chunks = out
	ready = true
	if OS.is_debug_build():
		print("map ground baked: %d chunks in %d ms" % [out.size(), Time.get_ticks_msec() - t0])
	fog.visible = true
	liquid.visible = _has_sludge(gs)
	layer.queue_redraw()
	liquid.queue_redraw()
	map.queue_redraw_all()
	if map.gs != _for_gs:
		ensure()   # another game began while this one baked


static func _has_sludge(gs: GameState) -> bool:
	for y in gs.height():
		for x in gs.width():
			if gs.terrain_at(Vector2i(x, y)) == "~":
				return true
	return false


## The colour of the land on a hex (its grade times its light), for things standing on it.
func land_tint(c: Vector2i) -> Color:
	if _land_img == null or c.x < 0 or c.y < 0 or c.x >= _land_img.get_width() or c.y >= _land_img.get_height():
		return Color.WHITE
	var p := _land_img.get_pixel(c.x, c.y)
	var k := p.a * 2.0
	return Color(p.r * 2.0 * k, p.g * 2.0 * k, p.b * 2.0 * k)


## The eighteen terrain paintings (six lands, three variants) as one texture array.
func _paint_array() -> Texture2DArray:
	var imgs: Array[Image] = []
	for code: String in NAMES:
		for v in [1, 2, 3]:
			var tex := Art.terrain(code, v)
			var img: Image = null
			if tex != null:
				img = tex.get_image()
			if img == null or img.is_empty():
				var col := Color(GameData.world["terrain"][code]["color"])
				img = Image.create(8, 8, false, Image.FORMAT_RGBA8)
				img.fill(col)
			else:
				img = img.duplicate()
				if img.is_compressed():
					img.decompress()
				img.clear_mipmaps()
			img.convert(Image.FORMAT_RGBA8)
			if img.get_width() != 512 or img.get_height() != 512:
				img.resize(512, 512, Image.INTERPOLATE_CUBIC)
			imgs.append(img)
	var arr := Texture2DArray.new()
	if arr.create_from_images(imgs) != OK:
		return null
	return arr


## One texel per hex: r = terrain index, g = variant (stable per hex), b = a place stands there.
func _cells_image(gs: GameState) -> Image:
	var places := {}
	for o in gs.data["objects"]:
		places[o["pos"]] = true
	for t in gs.data["towns"]:
		places[t["pos"]] = true
	var img := Image.create(gs.width(), gs.height(), false, Image.FORMAT_RGBA8)
	for y in gs.height():
		for x in gs.width():
			var c := Vector2i(x, y)
			var t := NAMES.find(gs.terrain_at(c))
			img.set_pixel(x, y, Color8(maxi(0, t), map._variant(c) - 1, 255 if places.has(c) else 0, 255))
	return img


static func _dark_map(gs: GameState) -> bool:
	return String(gs.data.get("map_id", "")).contains("black_hour")


## One texel per hex: the colour grade of the land there (rgb / 2) and its light (a / 2).
## Each kind of place throws its colour a few hexes round it, fading hex by hex: forges and
## refineries warm orange, sludge and plague sick green, shrines and roads pale gold, tombs
## and the map's rim cold violet. A slow drift of warmer and cooler earth runs under it all,
## seeded by the map's id. The Black Hour (campaign chapter 6) lies under violet dusk.
func _land_image(gs: GameState) -> Image:
	var w := gs.width()
	var h := gs.height()
	var n := w * h
	var warm := _zeros(n)
	var green := _zeros(n)
	var gold := _zeros(n)
	var cold := _zeros(n)
	for y in h:
		for x in w:
			var t := gs.terrain_at(Vector2i(x, y))
			if t == "~":
				green[y * w + x] = 0.85
			elif t == "=":
				gold[y * w + x] = 0.5
	for o in gs.data["objects"]:
		var id := String(o["type"])
		var p: Vector2i = o["pos"]
		var i := p.y * w + p.x
		if i < 0 or i >= n:
			continue
		var kind := String(GameData.object_def(id).get("kind", "")) if GameData.world["objects"].has(id) else ""
		if id in WARM:
			warm[i] = maxf(warm[i], 1.0)
		elif id in GREEN:
			green[i] = maxf(green[i], 1.0)
		elif id in GOLD or kind == "shrine":
			gold[i] = maxf(gold[i], 1.0)
		elif id in COLD:
			cold[i] = maxf(cold[i], 1.0)
	for t in gs.data["towns"]:
		var p: Vector2i = t["pos"]
		warm[p.y * w + p.x] = maxf(warm[p.y * w + p.x], 0.8)
	warm = _spread(gs, warm, 0.7, 5)
	green = _spread(gs, green, 0.58, 4)
	gold = _spread(gs, gold, 0.55, 4)
	cold = _spread(gs, cold, 0.62, 4)
	var noise := FastNoiseLite.new()
	noise.seed = hash(String(gs.data.get("map_id", "")))
	noise.frequency = 0.085
	noise.fractal_octaves = 2
	var dark := _dark_map(gs)
	var img := Image.create(w, h, false, Image.FORMAT_RGBA8)
	for y in h:
		for x in w:
			var i := y * w + x
			var drift := noise.get_noise_2d(x * 1.0, y * 0.87)
			var ground := gs.terrain_at(Vector2i(x, y))
			var col := Color(1.10, 0.99, 0.86).lerp(Color(0.94, 0.97, 1.04), clampf(0.5 + drift * 1.3, 0.0, 1.0))
			var light := 1.04 + 0.08 * noise.get_noise_2d(x * 1.0 + 40.0, y * 0.87 - 17.0)
			if ground == "#":
				light *= 1.2   # the crag painting is near black: lift it so the spires read
			var edge := float(mini(mini(x, y), mini(w - 1 - x, h - 1 - y)))
			var rim := pow(clampf(1.0 - edge / 4.5, 0.0, 1.0), 1.4) * 0.75
			var c := maxf(cold[i], rim)
			if dark:
				c = maxf(c, 0.7)
			col = col.lerp(Color(0.74, 0.70, 1.30), c * 0.9)
			light *= lerpf(1.0, 0.86, c)
			col = col.lerp(Color(1.42, 0.94, 0.60), warm[i] * 0.9)
			light *= 1.0 + 0.12 * warm[i]
			col = col.lerp(Color(0.82, 1.22, 0.66), green[i] * 0.85)
			col = col.lerp(Color(1.24, 1.13, 0.84), gold[i] * 0.8)
			light *= 1.0 + 0.09 * gold[i]
			img.set_pixel(x, y, Color(col.r / 2.0, col.g / 2.0, col.b / 2.0, clampf(light / 2.0, 0.0, 1.0)))
	return img


## Lets each value fade out over the hexes round it: `fall` is what is left a hex further.
func _spread(gs: GameState, v: PackedFloat32Array, fall: float, steps: int) -> PackedFloat32Array:
	var w := gs.width()
	var h := gs.height()
	for s in steps:
		var nv := v.duplicate()
		for y in h:
			for x in w:
				var c := Vector2i(x, y)
				var best := v[y * w + x]
				for nb: Vector2i in Hex.neighbors(c):
					if nb.x >= 0 and nb.y >= 0 and nb.x < w and nb.y < h:
						best = maxf(best, v[nb.y * w + nb.x] * fall)
				nv[y * w + x] = best
		v = nv
	return v


static func _zeros(n: int) -> PackedFloat32Array:
	var a := PackedFloat32Array()
	a.resize(n)
	a.fill(0.0)
	return a


## Draws the baked chunks: behind everything the map draws itself (the ground), or over the
## sludge with the liquid's shader.
class MapGroundLayer:
	extends Node2D
	var ground: MapGround

	func _draw() -> void:
		if ground == null or not ground.ready:
			return
		for ch in ground.chunks:
			var r: Rect2 = ch[0]
			draw_texture_rect(ch[1], r, false)


## The fog quad: the map and far past it.
class MapFogLayer:
	extends Node2D
	var ground: MapGround

	func _draw() -> void:
		if ground == null or ground.map == null or ground.map.gs == null:
			return
		var m := MapView.SHROUD_MARGIN
		draw_rect(Rect2(Vector2(-m, -m), ground.map.map_pixel_size() + Vector2(m, m) * 2.0), Color.WHITE)
