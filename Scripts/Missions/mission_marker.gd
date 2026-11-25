@tool
class_name MissionMarker
extends Node2D
## Ground marker for a mission start or its destination, drawn in the road layer.

var tint := Color("2f6bff")
var kind := "delivery"
var radius := 6.0
var is_target := false
var done := false
var _pulse := 0.0
var _tick := 0.0

func setup(plan_position: Vector2, p_color: Color, p_kind: String, p_target: bool = false) -> void:
	position = plan_position
	tint = p_color
	kind = p_kind
	is_target = p_target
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
	var k := 0.22 if done else 1.0
	var r := radius * (1.35 if is_target else 1.0)
	var t := _pulse / 2.0
	draw_arc(Vector2.ZERO, r + 2.5 + 4.5 * t, 0.0, TAU, 40, Color(tint.r, tint.g, tint.b, 0.42 * (1.0 - t) * k), 1.0, true)
	draw_arc(Vector2.ZERO, r, 0.0, TAU, 40, Color(tint.r, tint.g, tint.b, 0.9 * k), 1.5, true)
	var ink := Color(tint.r * 0.35, tint.g * 0.35, tint.b * 0.35, 0.9 * k)
	match kind:
		"delivery":
			draw_rect(Rect2(-r * 0.24, -r * 0.24, r * 0.48, r * 0.48), ink)
		"speed":
			draw_colored_polygon(PackedVector2Array([
				Vector2(0, -r * 0.34), Vector2(r * 0.34, r * 0.24), Vector2(-r * 0.34, r * 0.24),
			]), ink)
		"drift":
			for i in 3:
				draw_arc(Vector2.ZERO, r * (0.18 + float(i) * 0.12), -2.2, 0.8, 10, ink, 1.3, true)
		"escape":
			draw_line(Vector2(-r * 0.3, -r * 0.3), Vector2(r * 0.3, r * 0.3), ink, 1.8, true)
			draw_line(Vector2(r * 0.3, -r * 0.3), Vector2(-r * 0.3, r * 0.3), ink, 1.8, true)
		_:
			draw_colored_polygon(PackedVector2Array([
				Vector2(0, -r * 0.32), Vector2(r * 0.32, 0), Vector2(0, r * 0.32), Vector2(-r * 0.32, 0),
			]), ink)
