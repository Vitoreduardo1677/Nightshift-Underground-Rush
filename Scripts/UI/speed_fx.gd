extends Node2D
## Radial speed streaks while boosting or at very high speed. Cheap 2D lines.

var vehicle: Vehicle
var _time := 0.0
var _drawing := false

func _process(delta: float) -> void:
	_time += delta
	# Only redraw while the effect can actually be seen.
	var active := vehicle != null and is_instance_valid(vehicle) and (vehicle.boosting or vehicle.speed_ratio() > 0.62)
	if active or _drawing:
		_drawing = active
		queue_redraw()

func _draw() -> void:
	if vehicle == null or not is_instance_valid(vehicle):
		return
	var vs := get_viewport_rect().size
	var c := vs * 0.5
	var ratio := vehicle.speed_ratio()
	var intensity := clampf((ratio - 0.62) / 0.38, 0.0, 1.0) * 0.45
	if vehicle.boosting:
		intensity = maxf(intensity, 0.95)
	if intensity < 0.03:
		return
	# One multiline command for the 30 streaks: a separate `draw_line` per streak was
	# a draw call per streak, every frame, exactly when the frame is already busy.
	var pts := PackedVector2Array()
	var cols := PackedColorArray()
	for i in 30:
		var a := TAU * float(i) / 30.0 + 0.11
		var t := fmod(_time * 1.35 + float(i) * 0.137, 1.0)
		var r0 := lerpf(vs.x * 0.28, vs.x * 0.58, t)
		var dir := Vector2(cos(a), sin(a) * 0.78)
		var length := (40.0 + 110.0 * intensity) * (0.4 + t)
		var alpha := (1.0 - t) * 0.3 * intensity
		var tint := Color(1.0, 0.95, 0.9, alpha)
		if vehicle.boosting:
			tint = Color(0.6, 0.84, 1.0, alpha * 1.2)
		pts.append(c + dir * r0)
		pts.append(c + dir * (r0 + length))
		cols.append(tint)
	if pts.is_empty():
		return
	draw_multiline_colors(pts, cols, 2.0)
