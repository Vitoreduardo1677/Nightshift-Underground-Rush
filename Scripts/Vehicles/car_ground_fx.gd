class_name CarGroundFx
extends Node2D
## Shadow, headlight cone and underglow drawn on the isometric ground plane.

var vehicle: Vehicle
var _skid: Node2D
var _glow: Sprite2D
var _last_skid := [Vector2.INF, Vector2.INF]

func setup(v: Vehicle) -> void:
	vehicle = v
	_skid = get_tree().get_first_node_in_group("skid_marks")
	_glow = FxTextures.light_sprite(Color(v.spec.accent_color.r, v.spec.accent_color.g, v.spec.accent_color.b, 0.55), 3.4)
	_glow.position = Vector2.ZERO
	add_child(_glow)
	position = v.position
	rotation = v.rotation

func _process(delta: float) -> void:
	if vehicle == null or not is_instance_valid(vehicle):
		return
	position = vehicle.position
	rotation = vehicle.rotation
	if _glow != null:
		_glow.modulate.a = 0.22 + 0.45 * DayLight.headlight_level()
	queue_redraw()
	_update_skid(delta)

func _update_skid(_delta: float) -> void:
	if _skid == null:
		return
	var sliding: bool = vehicle.slip > 2.2 and vehicle.velocity.length() > 5.0
	if not sliding:
		_last_skid[0] = Vector2.INF
		_last_skid[1] = Vector2.INF
		return
	var spec := vehicle.spec
	var strength := clampf(vehicle.slip / 12.0, 0.25, 0.9)
	var index := 0
	for side in [-1.0, 1.0]:
		var local := Vector3(-spec.length * 0.30, 0.0, side * spec.width * 0.42)
		var world := IsoSpace.local_to_world(local, vehicle.rotation)
		var plan: Vector2 = vehicle.position + Vector2(world.x, world.y)
		var previous: Vector2 = _last_skid[index]
		if previous != Vector2.INF:
			_skid.add_segment(previous, plan, spec.width * 0.14, strength)
		_last_skid[index] = plan
		index += 1

func _draw() -> void:
	if vehicle == null:
		return
	var spec := vehicle.spec
	var half_l := spec.length * 0.5
	var half_w := spec.width * 0.5

	# shadow on the ground
	_draw_ellipse(Vector2.ZERO, half_l * 1.04, half_w * 1.08, Color(0, 0, 0, 0.3))

	# headlight cone
	var cone := PackedVector2Array([
		Vector2(half_l - 0.2, -half_w * 0.55),
		Vector2(half_l + 15.0, -5.6),
		Vector2(half_l + 15.0, 5.6),
		Vector2(half_l - 0.2, half_w * 0.55),
	])
	var lit := 0.0
	if vehicle != null:
		lit = vehicle.headlight_power * DayLight.headlight_level()
	draw_colored_polygon(cone, Color(0.92, 0.95, 1.0, 0.085 * lit))
	var core := PackedVector2Array([
		Vector2(half_l - 0.2, -half_w * 0.5),
		Vector2(half_l + 8.0, -2.6),
		Vector2(half_l + 8.0, 2.6),
		Vector2(half_l - 0.2, half_w * 0.5),
	])
	draw_colored_polygon(core, Color(0.98, 0.99, 1.0, 0.075 * lit))

func _draw_ellipse(centre: Vector2, rx: float, ry: float, color: Color) -> void:
	var pts := PackedVector2Array()
	var steps := 18
	for i in steps:
		var a := TAU * float(i) / float(steps)
		pts.append(centre + Vector2(cos(a) * rx, sin(a) * ry))
	draw_colored_polygon(pts, color)
