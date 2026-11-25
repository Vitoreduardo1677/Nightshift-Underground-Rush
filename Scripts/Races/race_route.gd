class_name RaceRoute
extends Node2D
## Race route painted on the ground: a soft ribbon, direction chevrons and a
## pulsing arrow at the next checkpoint. Drawn in plan space inside World/Ground.

var points: Array = []
var tint := Color("ff2d55")
var next_index := 1
var _pulse := 0.0
var _tick := 0.0

func setup(p_points: Array, p_color: Color) -> void:
	points = p_points
	tint = p_color
	next_index = 1
	z_index = 4
	queue_redraw()

func set_next(index: int) -> void:
	var clamped := clampi(index, 1, maxi(points.size() - 1, 1))
	if clamped == next_index:
		return
	next_index = clamped
	queue_redraw()

func clear_arrow() -> void:
	if next_index == -1:
		return
	next_index = -1
	queue_redraw()

func _process(delta: float) -> void:
	_pulse = fmod(_pulse + delta, 1.2)
	_tick += delta
	if _tick < 0.05:
		return
	_tick = 0.0
	queue_redraw()

func _draw() -> void:
	if points.size() < 2:
		return
	var packed := PackedVector2Array(points)
	draw_polyline(packed, Color(tint.r, tint.g, tint.b, 0.15), 1.15, true)
	for i in range(points.size() - 1):
		_leg(points[i], points[i + 1])
	if next_index > 0 and next_index < points.size():
		_next_arrow(points[next_index - 1], points[next_index])

func _leg(a: Vector2, b: Vector2) -> void:
	var length := a.distance_to(b)
	if length < 0.1:
		return
	var dir := (b - a) / length
	var side := dir.orthogonal()
	var t := 5.0
	while t < length - 1.5:
		var p0 := a + dir * t
		var p1 := a + dir * minf(t + 3.2, length)
		draw_line(p0, p1, Color(tint.r, tint.g, tint.b, 0.5), 0.18, true)
		t += 9.0
	t = 14.0
	while t < length - 4.0:
		var p := a + dir * t
		var back := p - dir * 2.0
		draw_polyline(PackedVector2Array([back + side * 1.3, p, back - side * 1.3]), Color(tint.r, tint.g, tint.b, 0.78), 0.32, true)
		t += 30.0

func _next_arrow(a: Vector2, b: Vector2) -> void:
	var dir := (b - a).normalized()
	if dir == Vector2.ZERO:
		return
	var side := dir.orthogonal()
	draw_line(a, b, Color(tint.r, tint.g, tint.b, 0.38), 0.55, true)
	var t := _pulse / 1.2
	draw_arc(b, 4.2 + 2.6 * t, 0.0, TAU, 28, Color(tint.r, tint.g, tint.b, 0.4 * (1.0 - t)), 0.55, true)
	var tip := b + dir * 3.4
	var back := b - dir * 2.6
	draw_colored_polygon(PackedVector2Array([tip, back + side * 2.7, back - side * 2.7]), Color(1.0, 0.98, 0.92, 0.92))
