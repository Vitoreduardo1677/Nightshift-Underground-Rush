extends Node2D
## Radial speed streaks while boosting or at very high speed. Cheap 2D lines.

var vehicle: Vehicle
var _time := 0.0

func _process(delta: float) -> void:
	_time += delta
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
		draw_line(c + dir * r0, c + dir * (r0 + length), tint, 2.0, true)
