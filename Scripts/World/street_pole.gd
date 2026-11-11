@tool
class_name StreetPole
extends Node2D
## Simple isometric street lamp post.

var pole_height := 8.0
var lamp_color := Color("cfe0ff")

func setup(plan_position: Vector2, p_height: float, p_color: Color) -> void:
	position = IsoSpace.from_plan(plan_position)
	pole_height = p_height
	lamp_color = p_color
	z_index = 0
	queue_redraw()

func _draw() -> void:
	var top := Vector2(0.0, -pole_height * IsoSpace.UP * IsoSpace.SCALE)
	draw_line(Vector2(-1.0, 0.0), top + Vector2(-1.0, 0.0), Color(0.08, 0.09, 0.11), 3.0, true)
	draw_line(Vector2(1.4, 0.0), top + Vector2(1.4, 0.0), Color(0.28, 0.31, 0.37), 2.2, true)
	var arm := Vector2(6.0, -2.6)
	draw_line(top + Vector2(0.6, 0.0), top + arm, Color(0.2, 0.22, 0.27), 2.4, true)
	var head := PackedVector2Array([
		top + arm + Vector2(-3.0, -1.4), top + arm + Vector2(3.4, -1.4),
		top + arm + Vector2(4.6, 1.0), top + arm + Vector2(-2.0, 1.0),
	])
	draw_colored_polygon(head, Color(lamp_color.r, lamp_color.g, lamp_color.b, 0.95))
