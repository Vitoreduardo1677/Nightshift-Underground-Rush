class_name HudPainter
extends Node2D
## Gauges drawn in screen space: a spring-driven speedometer, its smaller rpm dial,
## the nitro bar and the launch-control charge bar.

const A0 := 2.4783675378319482
const A1 := 6.946462525413448
const INK := Color("f2f4f8")
const RED := Color("ff2d55")
const BLUE := Color("2f6bff")
const AMBER := Color("ffb01a")
const MINT := Color("4dffb0")
const VIOLET := Color("a44bff")

var vehicle: Vehicle
var police: PoliceManager

var _needle := 0.0
var _needle_vel := 0.0
var _rpm := 0.0
var _rpm_vel := 0.0
var _tick := 0.0

func _process(delta: float) -> void:
	if vehicle != null and is_instance_valid(vehicle):
		var steps := clampi(int(ceilf(delta / 0.008)), 1, 4)
		var dt := delta / float(steps)
		for i in steps:
			_advance(dt)
	_tick += delta
	if _tick < 0.03:
		return
	_tick = 0.0
	queue_redraw()

## Underdamped spring: the pointer eases in, overshoots a little while the car is
## still accelerating and settles once the speed stops changing.
func _advance(dt: float) -> void:
	var target := clampf(vehicle.speed_ratio(), 0.0, 1.0)
	var pull := (target - _needle) * 190.0 - _needle_vel * 17.0
	_needle_vel += pull * dt
	_needle += _needle_vel * dt
	if _needle > 1.045:
		_needle = 1.045
		_needle_vel = minf(_needle_vel, 0.0)
	elif _needle < -0.02:
		_needle = -0.02
		_needle_vel = maxf(_needle_vel, 0.0)
	var rpm_target := clampf(vehicle.rpm_ratio(), 0.0, 1.0)
	var rpm_pull := (rpm_target - _rpm) * 430.0 - _rpm_vel * 25.0
	_rpm_vel += rpm_pull * dt
	_rpm = clampf(_rpm + _rpm_vel * dt, 0.0, 1.02)

func _draw() -> void:
	if vehicle == null or not is_instance_valid(vehicle):
		return
	var vs := get_viewport_rect().size
	_speedo(Vector2(vs.x - 152.0, vs.y - 140.0), 92.0)
	_rpm_gauge(Vector2(vs.x - 326.0, vs.y - 140.0), 56.0)
	_launch(Rect2(44.0, vs.y - 98.0, 258.0, 10.0))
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
	var seps := PackedVector2Array()
	for i in 10:
		var x := bar.position.x + bar.size.x * float(i) / 10.0
		seps.append(Vector2(x, bar.position.y))
		seps.append(Vector2(x, bar.position.y + bar.size.y))
	draw_multiline(seps, Color(0, 0, 0, 0.35), 1.0)
	draw_rect(bar, Color(1, 1, 1, 0.3), false, 1.0)

func _speedo(c: Vector2, r: float) -> void:
	draw_circle(c, r + 9.0, Color(0.02, 0.03, 0.05, 0.40))
	_circle(c, r, Color(0.05, 0.06, 0.09, 0.86))
	draw_arc(c, r - 1.5, A0, A1, 72, Color(1, 1, 1, 0.09), 1.5, true)
	draw_arc(c, r - 7.0, A0, A1, 72, Color(1, 1, 1, 0.07), 6.0, true)
	draw_arc(c, r - 31.0, A0, A1, 48, Color(1, 1, 1, 0.06), 1.0, true)

	# redline zone behind the ticks
	draw_arc(c, r - 7.0, lerpf(A0, A1, 0.86), A1, 18, Color(RED.r, RED.g, RED.b, 0.30), 6.0, true)

	var major := PackedVector2Array()
	var minor := PackedVector2Array()
	for i in 11:
		var a := lerpf(A0, A1, float(i) / 10.0)
		var dir := Vector2(cos(a), sin(a))
		if i % 5 == 0:
			major.append(c + dir * (r - 13.0))
			major.append(c + dir * (r - 23.0))
		else:
			minor.append(c + dir * (r - 13.0))
			minor.append(c + dir * (r - 20.0))
	draw_multiline(major, Color(1, 1, 1, 0.42), 2.4, true)
	draw_multiline(minor, Color(1, 1, 1, 0.20), 2.0, true)

	var shown := clampf(_needle, 0.0, 1.0)
	if shown > 0.012:
		var col := BLUE.lerp(RED, clampf(shown * 1.15, 0.0, 1.0))
		if vehicle.boosting or vehicle.launch_timer > 0.0:
			col = col.lerp(VIOLET, 0.55)
		draw_arc(c, r - 7.0, A0, lerpf(A0, A1, shown), 56, col, 5.2, true)

	var na := lerpf(A0, A1, shown)
	var ndir := Vector2(cos(na), sin(na))
	draw_line(c - ndir * 12.0, c + ndir * (r - 26.0), Color(0, 0, 0, 0.5), 6.0, true)
	draw_line(c - ndir * 10.0, c + ndir * (r - 27.0), RED, 3.6, true)

	_circle(c, 6.0, Color(0.93, 0.95, 0.99, 1.0))
	_circle(c, 3.0, RED)

## Compact tachometer that sits beside the speedometer: its own needle, scale
## numbered every 2000 rpm and a redline sector from 7000 to 8000.
func _rpm_gauge(c: Vector2, r: float) -> void:
	draw_circle(c, r + 7.0, Color(0.02, 0.03, 0.05, 0.40))
	_circle(c, r, Color(0.05, 0.06, 0.09, 0.86))
	draw_arc(c, r - 1.5, A0, A1, 64, Color(1, 1, 1, 0.09), 1.4, true)
	draw_arc(c, r - 6.0, A0, A1, 64, Color(1, 1, 1, 0.06), 4.0, true)

	# redline sector behind the ticks
	draw_arc(c, r - 6.0, lerpf(A0, A1, 0.875), A1, 18, Color(RED.r, RED.g, RED.b, 0.34), 4.0, true)

	var major := PackedVector2Array()
	var minor := PackedVector2Array()
	for i in 17:
		var t := float(i) / 16.0
		var dir := Vector2(cos(lerpf(A0, A1, t)), sin(lerpf(A0, A1, t)))
		if i % 4 == 0:
			major.append(c + dir * (r - 9.0))
			major.append(c + dir * (r - 17.0))
		else:
			minor.append(c + dir * (r - 9.0))
			minor.append(c + dir * (r - 14.0))
	draw_multiline(major, Color(1, 1, 1, 0.42), 2.0, true)
	draw_multiline(minor, Color(1, 1, 1, 0.20), 1.6, true)

	var font := ThemeDB.fallback_font
	for i in 5:
		var t := float(i) / 4.0
		var pos := c + Vector2(cos(lerpf(A0, A1, t)), sin(lerpf(A0, A1, t))) * (r - 24.0)
		var text := str(i * 2)
		var size := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, 9)
		var at := pos + Vector2(-size.x * 0.5, size.y * 0.28)
		draw_string_outline(font, at, text, HORIZONTAL_ALIGNMENT_LEFT, -1, 9, 3, Color(0, 0, 0, 0.65))
		draw_string(font, at, text, HORIZONTAL_ALIGNMENT_LEFT, -1, 9, Color(1, 1, 1, 0.55))
	var caption := "RPM x1000"
	var cap_size := font.get_string_size(caption, HORIZONTAL_ALIGNMENT_LEFT, -1, 9)
	var cap_at := c + Vector2(-cap_size.x * 0.5, 40.0)
	draw_string_outline(font, cap_at, caption, HORIZONTAL_ALIGNMENT_LEFT, -1, 9, 3, Color(0, 0, 0, 0.6))
	draw_string(font, cap_at, caption, HORIZONTAL_ALIGNMENT_LEFT, -1, 9, Color(0.78, 0.83, 0.92, 0.55))

	var shown := clampf(_rpm, 0.0, 1.0)
	if shown > 0.012:
		var col := BLUE.lerp(RED, clampf(shown * 1.1, 0.0, 1.0))
		if vehicle.boosting or vehicle.launch_timer > 0.0:
			col = col.lerp(VIOLET, 0.55)
		draw_arc(c, r - 6.0, A0, lerpf(A0, A1, shown), 48, col, 3.6, true)

	var na := lerpf(A0, A1, shown)
	var ndir := Vector2(cos(na), sin(na))
	var ncol := Color("dff0ff").lerp(RED, clampf((shown - 0.86) / 0.14, 0.0, 1.0))
	draw_line(c - ndir * 8.0, c + ndir * (r - 19.0), Color(0, 0, 0, 0.5), 5.0, true)
	draw_line(c - ndir * 7.0, c + ndir * (r - 20.0), ncol, 3.0, true)
	_circle(c, 4.5, Color(0.93, 0.95, 0.99, 1.0))
	_circle(c, 2.2, RED)

func _launch(bar: Rect2) -> void:
	var charge := 0.0
	var launch_ready := false
	var firing := 0.0
	if vehicle != null:
		charge = vehicle.launch_charge
		launch_ready = vehicle.launch_armed
		firing = vehicle.launch_timer
	draw_rect(Rect2(bar.position - Vector2(2, 2), bar.size + Vector2(4, 4)), Color(0.05, 0.06, 0.09, 0.75))
	draw_rect(bar, Color(1, 1, 1, 0.07))
	var fill := charge
	var col := AMBER
	if firing > 0.0:
		fill = clampf(firing / 1.15, 0.0, 1.0)
		col = VIOLET.lerp(Color.WHITE, 0.4)
	elif launch_ready:
		fill = 1.0
		col = MINT
		col.a = 0.72 + 0.28 * absf(sin(Time.get_ticks_msec() / 120.0))
	if fill > 0.001:
		draw_rect(Rect2(bar.position, Vector2(bar.size.x * fill, bar.size.y)), col)
	var marks := PackedVector2Array()
	for i in 9:
		var x := bar.position.x + bar.size.x * float(i) / 8.0
		marks.append(Vector2(x, bar.position.y))
		marks.append(Vector2(x, bar.position.y + bar.size.y))
	draw_multiline(marks, Color(0, 0, 0, 0.35), 1.0)
	draw_rect(bar, Color(1, 1, 1, 0.24), false, 1.0)

func _nitro(bar: Rect2) -> void:
	draw_rect(Rect2(bar.position - Vector2(2, 2), bar.size + Vector2(4, 4)), Color(0.05, 0.06, 0.09, 0.75))
	draw_rect(bar, Color(1, 1, 1, 0.07))
	var fill := clampf(vehicle.nitro, 0.0, 1.0)
	if fill > 0.001:
		var col := BLUE.lerp(Color("a44bff"), 1.0 - fill * 0.4)
		if vehicle.boosting:
			col = col.lerp(Color.WHITE, 0.35)
		draw_rect(Rect2(bar.position, Vector2(bar.size.x * fill, bar.size.y)), col)
	var marks := PackedVector2Array()
	for i in 9:
		var x := bar.position.x + bar.size.x * float(i) / 8.0
		marks.append(Vector2(x, bar.position.y))
		marks.append(Vector2(x, bar.position.y + bar.size.y))
	draw_multiline(marks, Color(0, 0, 0, 0.35), 1.0)
	draw_rect(bar, Color(1, 1, 1, 0.22), false, 1.0)

func _circle(c: Vector2, r: float, color: Color) -> void:
	var pts := PackedVector2Array()
	var steps := 40
	for i in steps:
		var a := TAU * float(i) / float(steps)
		pts.append(c + Vector2(cos(a) * r, sin(a) * r))
	draw_colored_polygon(pts, color)
