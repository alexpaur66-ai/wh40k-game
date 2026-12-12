class_name MapClouds
extends Node2D
## High clouds over the world map (decision 0044, map_clouds.gdshader): thin wisps drifting with
## the wind, nearer the eye than the land so they slide past faster when the view pans, a faint
## haze over the far side of the view, and their shadows on the land (MapGround's fog shader
## draws the same field). Thinner the closer the camera comes. Drawn over the fog and under the
## markers, so the path and the blades stay sharp. Inactive headless.

## The cloud field both shaders share.
const SCALE := 640.0
const WIND := Vector2(8.0, 2.6)

## Off for comparisons.
static var enabled := true

var map: MapView
var _mat: ShaderMaterial


func setup(m: MapView) -> void:
	map = m
	texture_repeat = CanvasItem.TEXTURE_REPEAT_DISABLED
	_mat = ShaderMaterial.new()
	_mat.shader = load("res://scripts/ui/map_clouds.gdshader")
	_mat.set_shader_parameter("cloud_scale", SCALE)
	_mat.set_shader_parameter("cloud_wind", WIND)
	material = _mat
	visible = MapGround.can_bake() and enabled
	m.add_child(self)


func tick() -> void:
	if not visible or map.gs == null:
		return
	var view: Rect2 = map._view
	var zoom := map.get_global_transform_with_canvas().get_scale().x
	_mat.set_shader_parameter("cam", view.get_center())
	_mat.set_shader_parameter("alpha", 0.2 * clampf(1.55 - zoom * 0.55, 0.2, 1.0))
	_mat.set_shader_parameter("haze", 0.07 * clampf(1.6 - zoom * 0.45, 0.35, 1.0))
	queue_redraw()


func _draw() -> void:
	if map == null or map.gs == null:
		return
	draw_rect(map._view.grow(16.0), Color.WHITE)
