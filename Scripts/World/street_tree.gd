@tool
class_name StreetTree
extends Node2D
## Cheap isometric tree: trunk, two canopy layers and a ground shadow.

var height := 6.0
var leaf := Color("4d7a45")

func setup(plan_position: Vector2, p_height: float, p_leaf: Color) -> void:
	position = IsoSpace.from_plan(plan_position)
	height = p_height
	leaf = p_leaf
	queue_redraw()

func _draw() -> void:
	var lift := height * IsoSpace.UP * IsoSpace.SCALE
	var shadow_pts := PackedVector2Array()
	for i in 12:
		var a := TAU * float(i) / 12.0
		shadow_pts.append(Vector2(cos(a) * 26.0, sin(a) * 11.0) + Vector2(10.0, 3.0))
	draw_colored_polygon(shadow_pts, Color(0.12, 0.16, 0.22, 0.28))
	draw_line(Vector2(0, 0), Vector2(0, -lift * 0.55), Color("4a3a2c"), 4.0, true)
	_blob(Vector2(0, -lift * 0.62), 30.0, 22.0, leaf.darkened(0.22))
	_blob(Vector2(-6.0, -lift * 0.86), 26.0, 20.0, leaf)
	_blob(Vector2(9.0, -lift * 0.78), 20.0, 16.0, leaf.lightened(0.12))

func _blob(c: Vector2, rx: float, ry: float, color: Color) -> void:
	var pts := PackedVector2Array()
	for i in 12:
		var a := TAU * float(i) / 12.0
		pts.append(c + Vector2(cos(a) * rx, sin(a) * ry))
	draw_colored_polygon(pts, color)
