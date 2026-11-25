@tool
class_name RaceGate
extends Node2D
## Checkpoint gate laid on the road: two posts and a glowing line to drive through.

var tint := Color("4fd1ff")
var active := false
var finish := false
var half_width := 10.5

func setup(plan_position: Vector2, heading: float, p_color: Color, p_finish: bool = false) -> void:
	position = plan_position
	rotation = heading
	tint = p_color
	finish = p_finish
	z_index = 4
	queue_redraw()

func set_active(value: bool) -> void:
	active = value
	queue_redraw()

func _draw() -> void:
	var k := 1.0 if active else 0.32
	var band := Color(tint.r, tint.g, tint.b, 0.55 * k)
	draw_rect(Rect2(-0.9, -half_width, 1.8, half_width * 2.0), band)
	if finish:
		var squares := 8
		var step := (half_width * 2.0) / float(squares)
		for i in squares:
			var c := Color(1, 1, 1, 0.85 * k) if i % 2 == 0 else Color(0.05, 0.06, 0.08, 0.85 * k)
			draw_rect(Rect2(-1.8, -half_width + float(i) * step, 3.6, step), c)
	for side in [-1.0, 1.0]:
		draw_rect(Rect2(-0.8, side * half_width - 0.8, 1.6, 1.6), Color(tint.r, tint.g, tint.b, 0.85 * k))
