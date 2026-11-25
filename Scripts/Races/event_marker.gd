@tool
class_name EventMarker
extends Node2D
## Marker on the road for a race start, drawn in the ground layer.

var tint := Color("ff2d55")
var radius := 6.0
var _pulse := 0.0
var _tick := 0.0

func setup(plan_position: Vector2, p_color: Color) -> void:
	position = plan_position
	tint = p_color
	z_index = 4
	queue_redraw()

func _process(delta: float) -> void:
	_pulse = fmod(_pulse + delta, 2.0)
	_tick += delta
	if _tick < 0.05:
		return
	_tick = 0.0
	queue_redraw()

func _draw() -> void:
	var t := _pulse / 2.0
	var ring := radius + 3.0 * t
	draw_arc(Vector2.ZERO, ring, 0.0, TAU, 36, Color(tint.r, tint.g, tint.b, 0.5 * (1.0 - t)), 1.0, true)
	draw_arc(Vector2.ZERO, radius, 0.0, TAU, 36, Color(tint.r, tint.g, tint.b, 0.9), 1.4, true)
	var pts := PackedVector2Array([
		Vector2(0, -radius * 0.34), Vector2(radius * 0.34, 0), Vector2(0, radius * 0.34), Vector2(-radius * 0.34, 0),
	])
	draw_colored_polygon(pts, Color(tint.r, tint.g, tint.b, 0.9))
