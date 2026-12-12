class_name ForgedBox
extends StyleBox
## One forged interface piece from assets/ui (made by tools/ui/make_ui.py) as a style box:
## a 9-slice whose corners stay as forged while the middle of each edge and the centre
## repeat a whole number of times (tile-fit), so the studs and the hammered grain line up.
##
## The pieces are saved at twice the layout size, so they stay sharp when the window is
## larger than 1600x900; this draws them at half size. Make them with UIKit.piece().

## Saved pixels per layout pixel (tools/ui/forge.py SCALE).
const SCALE := 2.0

@export var texture: Texture2D
## The forged piece this box shows: when set, the picture is looked up through UIKit at each
## draw, so the box follows the side's livery (decision 0053). Empty: `texture` as given.
@export var piece_id := ""
## The 9-slice margins in layout pixels: left, top, right, bottom.
@export var margin := Vector4.ZERO
## How far the picture reaches outside the box (its bevel and shadow), in layout pixels.
## Negative values draw it inside the box instead.
@export var expand := Vector4.ZERO
@export var tint := Color.WHITE
@export var draw_center := true
## Scales the whole picture to the box instead of repeating its middle: for pieces made
## at one size, such as the round buttons.
@export var stretch := false
## A pool of light falling into the box from above, over its middle: how strong (0 none).
## Windows, panels and cards get it from UIKit.SHEEN; its colour follows the side's livery.
@export var sheen := 0.0

static var _sheen_tex: Texture2D
## The light's colour in each livery: candlelight, a cooler lume for the Space Marines,
## a sickly lamp for the Orks, a red glow for Chaos.
const SHEEN_COLOUR := {"": Color(1.0, 0.82, 0.55), "sororitas": Color(1.0, 0.86, 0.66), "space_marines": Color(0.72, 0.84, 1.0),
	"orks": Color(1.0, 0.9, 0.55), "chaos": Color(1.0, 0.55, 0.42)}


func _draw(item: RID, rect: Rect2) -> void:
	var tex := texture
	if piece_id != "":
		var t := UIKit.ui_tex(piece_id)
		if t != null:
			tex = t
	if tex == null:
		return
	var r := _get_draw_rect(rect)
	if r.size.x <= 0.0 or r.size.y <= 0.0:
		return
	# A box smaller than its corners shrinks the whole piece to fit, like CSS border-image.
	var k := 1.0
	if not stretch:
		k = minf(1.0, minf(r.size.x / maxf(1.0, margin.x + margin.z), r.size.y / maxf(1.0, margin.y + margin.w)))
	var s := k / SCALE
	RenderingServer.canvas_item_add_set_transform(item, Transform2D(0.0, Vector2(s, s), 0.0, r.position))
	var mode := RenderingServer.NINE_PATCH_STRETCH if stretch else RenderingServer.NINE_PATCH_TILE_FIT
	RenderingServer.canvas_item_add_nine_patch(item, Rect2(Vector2.ZERO, r.size / s), Rect2(Vector2.ZERO, tex.get_size()),
		tex.get_rid(), Vector2(margin.x, margin.y) * SCALE, Vector2(margin.z, margin.w) * SCALE, mode, mode, draw_center, tint)
	RenderingServer.canvas_item_add_set_transform(item, Transform2D.IDENTITY)
	if sheen > 0.0 and draw_center:
		var inner := rect.grow_individual(-content_margin_left * 0.6, -content_margin_top * 0.6, -content_margin_right * 0.6, -content_margin_bottom * 0.6)
		if inner.size.x > 8.0 and inner.size.y > 8.0:
			var c: Color = SHEEN_COLOUR.get(UIKit.side(), SHEEN_COLOUR[""])
			RenderingServer.canvas_item_add_texture_rect(item, inner, _light().get_rid(), false, Color(c, sheen))


## A soft pool of light from the top middle, fading out downwards and to the sides.
static func _light() -> Texture2D:
	if _sheen_tex == null:
		var g := Gradient.new()
		g.set_color(0, Color(1, 1, 1, 1))
		g.set_color(1, Color(1, 1, 1, 0))
		g.add_point(0.45, Color(1, 1, 1, 0.35))
		var t := GradientTexture2D.new()
		t.gradient = g
		t.fill = GradientTexture2D.FILL_RADIAL
		t.fill_from = Vector2(0.5, 0.0)
		t.fill_to = Vector2(0.5, 1.05)
		t.width = 256
		t.height = 256
		_sheen_tex = t
	return _sheen_tex


func _get_draw_rect(rect: Rect2) -> Rect2:
	return Rect2(rect.position - Vector2(expand.x, expand.y), rect.size + Vector2(expand.x + expand.z, expand.y + expand.w))
