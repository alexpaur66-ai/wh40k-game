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


func _draw(item: RID, rect: Rect2) -> void:
	if texture == null:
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
	RenderingServer.canvas_item_add_nine_patch(item, Rect2(Vector2.ZERO, r.size / s), Rect2(Vector2.ZERO, texture.get_size()),
		texture.get_rid(), Vector2(margin.x, margin.y) * SCALE, Vector2(margin.z, margin.w) * SCALE, mode, mode, draw_center, tint)
	RenderingServer.canvas_item_add_set_transform(item, Transform2D.IDENTITY)


func _get_draw_rect(rect: Rect2) -> Rect2:
	return Rect2(rect.position - Vector2(expand.x, expand.y), rect.size + Vector2(expand.x + expand.z, expand.y + expand.w))
