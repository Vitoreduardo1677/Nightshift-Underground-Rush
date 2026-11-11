class_name HudPainter
extends Node2D
## Gauges drawn in screen space: tachometer-style speedometer and the nitro bar.

const A0 := 2.4783675378319482
const A1 := 6.946462525413448
const INK := Color("f2f4f8")
const RED := Color("ff2d55")
const BLUE := Color("2f6bff")

var vehicle: Vehicle
var police: PoliceManager

func _process(_delta: float) -> void:
	queue_redraw()

func _draw() -> void:
	if vehicle == null or not is_instance_valid(vehicle):
		return
	var vs := get_viewport_rect().size
	_speedo(Vector2(vs.x - 152.0, vs.y - 140.0), 92.0)
	_nitro(Rect2(44.0, vs.y - 52.0, 258.0, 16.0))
	_bust_bar(Rect2(vs.x * 0.5 - 160.0, vs.y - 76.0, 320.0, 14.0))

func _bust_bar(bar: Rect2) -> void:
	if police == null or not is_instance_valid(police):
		return
	var value := clampf(police.bust_progress, 0.0, 1.0)
	if value <= 0.001:
		return
	draw_rect(Rect2(bar.position - Vector2(2, 2), bar.size + Vector2(4, 4)), Color(0.03, 0.02, 0.03, 0.8))
	draw_rect(bar, Color(0.18, 0.03, 0.05, 0.9))
	var pulse := 0.75 + 0.25 * absf(sin(Time.get_ticks_msec() / 140.0))
	var col := Color(1.0, 0.16, 0.28, pulse)
	draw_rect(Rect2(bar.position, Vector2(bar.size.x * value, bar.size.y)), col)
	for i in 10:
		var x := bar.position.x + bar.size.x * float(i) / 10.0
		draw_line(Vector2(x, bar.position.y), Vector2(x, bar.position.y + bar.size.y), Color(0, 0, 0, 0.35), 1.0)
	draw_rect(bar, Color(1, 1, 1, 0.3), false, 1.0)

func _speedo(c: Vector2, r: float) -> void:
	_circle(c, r + 7.0, Color(0.02, 0.03, 0.05, 0.45))
	_circle(c, r, Color(0.05, 0.06, 0.09, 0.8))
	draw_arc(c, r - 4.0, A0, A1, 64, Color(1, 1, 1, 0.10), 2.0, true)

	for i in 11:
		var a := lerpf(A0, A1, float(i) / 10.0)
		var dir := Vector2(cos(a), sin(a))
		var inner := r - (10.0 if i % 5 == 0 else 6.0)
		draw_line(c + dir * inner, c + dir * (r - 20.0), Color(1, 1, 1, 0.35 if i % 5 == 0 else 0.2), 2.0, true)

	var ratio := vehicle.speed_ratio()
	var boost := 1.0 if vehicle.boosting else 0.0
	if ratio > 0.015:
		var col := BLUE.lerp(RED, clampf(ratio * 1.15, 0.0, 1.0))
		if boost > 0.0:
			col = col.lerp(Color("a44bff"), 0.5)
		draw_arc(c, r - 16.0, A0, lerpf(A0, A1, ratio), 48, col, 7.0, true)

	var na := lerpf(A0, A1, clampi(vehicle.gear_number(), 0, 6) as float / 6.0)
	draw_line(c, c + Vector2(cos(na), sin(na)) * (r - 30.0), RED, 3.0, true)
	_circle(c, 5.0, RED)

func _nitro(bar: Rect2) -> void:
	draw_rect(Rect2(bar.position - Vector2(2, 2), bar.size + Vector2(4, 4)), Color(0.05, 0.06, 0.09, 0.75))
	draw_rect(bar, Color(1, 1, 1, 0.07))
	var fill := clampf(vehicle.nitro, 0.0, 1.0)
	if fill > 0.001:
		var col := BLUE.lerp(Color("a44bff"), 1.0 - fill * 0.4)
		if vehicle.boosting:
			col = col.lerp(Color.WHITE, 0.35)
		draw_rect(Rect2(bar.position, Vector2(bar.size.x * fill, bar.size.y)), col)
	for i in 9:
		var x := bar.position.x + bar.size.x * float(i) / 8.0
		draw_line(Vector2(x, bar.position.y), Vector2(x, bar.position.y + bar.size.y), Color(0, 0, 0, 0.35), 1.0)
	draw_rect(bar, Color(1, 1, 1, 0.22), false, 1.0)

func _circle(c: Vector2, r: float, color: Color) -> void:
	var pts := PackedVector2Array()
	var steps := 40
	for i in steps:
		var a := TAU * float(i) / float(steps)
		pts.append(c + Vector2(cos(a) * r, sin(a) * r))
	draw_colored_polygon(pts, color)
