class_name CarGroundFx
extends Node2D
## Shadow, headlight cone and underglow drawn on the isometric ground plane.

var vehicle: Vehicle
var _skid: Node2D
var _glow: Sprite2D
var _last_skid := [Vector2.INF, Vector2.INF]
var _last_rot := 0.0
var _lit := -1.0
var _lift := -1.0

## Below walking pace a tyre cannot leave rubber on the road.
const SKID_MIN_SPEED := 3.4
## A respawn or ramp snap moves the car across the map in one frame; that span is
## not a skid, so a segment longer than this is never drawn.
const SKID_MAX_SPAN := 6.0

func setup(v: Vehicle) -> void:
	vehicle = v
	_skid = get_tree().get_first_node_in_group("skid_marks")
	if v.player_controlled:
		_glow = FxTextures.light_sprite(Color(v.spec.accent_color.r, v.spec.accent_color.g, v.spec.accent_color.b, 0.55), 3.4)
		_glow.position = Vector2.ZERO
		add_child(_glow)
	position = v.position
	rotation = v.rotation
	z_index = 3

func _process(delta: float) -> void:
	if vehicle == null or not is_instance_valid(vehicle):
		return
	position = vehicle.position
	rotation = vehicle.rotation
	if _glow != null:
		_glow.modulate.a = 0.22 + 0.45 * DayLight.headlight_level()
	var lit := vehicle.headlight_power * DayLight.headlight_level()
	if absf(lit - _lit) > 0.01 or absf(vehicle.air_height - _lift) > 0.01:
		_lit = lit
		_lift = vehicle.air_height
		queue_redraw()
	_update_skid(delta)

## Scrub is the rule the tyre squeal already uses, so the rubber on the road always
## matches the noise the tyres make: sliding, spin-up, lockup and handbrake slides.
func _update_skid(delta: float) -> void:
	if _skid == null:
		return
	var speed := vehicle.velocity.length()
	var rot := vehicle.rotation
	var yaw_rate := absf(angle_difference(_last_rot, rot)) / maxf(delta, 0.0001)
	_last_rot = rot
	if yaw_rate > 9.0:
		yaw_rate = 0.0
	var v_forward := vehicle.velocity.dot(Vector2.RIGHT.rotated(rot))
	var slip_angle := atan2(vehicle.slip, maxf(absf(v_forward), 0.5))
	var scrub := clampf((vehicle.slip - 0.55) / 4.0, 0.0, 1.0)
	scrub = maxf(scrub, clampf((slip_angle - 0.05) / 0.30, 0.0, 1.0))
	scrub = maxf(scrub, clampf((yaw_rate * speed - 6.0) / 12.0, 0.0, 1.0))
	# Lockup only counts going forward, at speed: rolling back out of a parking spot
	# must not paint rubber.
	if v_forward > 10.0:
		scrub = maxf(scrub, clampf((vehicle.brake_input - 0.65) / 0.35, 0.0, 1.0) * clampf((v_forward - 10.0) / 12.0, 0.0, 1.0) * 0.75)
	# Wheelspin is the launch and low-speed burnout: same speed window as the physics.
	if speed < 18.0:
		scrub = maxf(scrub, clampf(vehicle.wheelspin, 0.0, 1.0))
	if vehicle.handbrake and speed > 4.0:
		scrub = maxf(scrub, 0.55)
	if vehicle.launch_timer > 0.0:
		scrub = maxf(scrub, 0.85)
	if vehicle.airborne or speed < SKID_MIN_SPEED:
		scrub = 0.0
	if scrub <= 0.04:
		_last_skid[0] = Vector2.INF
		_last_skid[1] = Vector2.INF
		return
	var spec := vehicle.spec
	var strength := clampf(0.30 + scrub * 0.60, 0.30, 0.9)
	var index := 0
	for side in [-1.0, 1.0]:
		var local := Vector3(-spec.length * 0.30, 0.0, side * spec.width * 0.42)
		var world := IsoSpace.local_to_world(local, vehicle.rotation)
		var plan: Vector2 = vehicle.position + Vector2(world.x, world.y)
		var previous: Vector2 = _last_skid[index]
		if previous != Vector2.INF and previous.distance_to(plan) < SKID_MAX_SPAN:
			_skid.add_segment(previous, plan, spec.width * 0.16, strength)
		_last_skid[index] = plan
		index += 1

func _draw() -> void:
	if vehicle == null:
		return
	var spec := vehicle.spec
	var half_l := spec.length * 0.5
	var half_w := spec.width * 0.5
	# Shadow, cone and core in one triangle array: one command per car instead of
	# three, for every car on screen, every frame.
	var pts := PackedVector2Array()
	var cols := PackedColorArray()
	var idx := PackedInt32Array()

	# shadow on the ground
	var lift := clampf(vehicle.air_height, 0.0, 6.0)
	var shrink := 1.0 / (1.0 + lift * 0.42)
	_add_ellipse(pts, cols, idx, Vector2.ZERO, half_l * 1.04 * shrink, half_w * 1.08 * shrink, Color(0, 0, 0, 0.3 - lift * 0.03))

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
	_add_poly(pts, cols, idx, cone, Color(0.92, 0.95, 1.0, 0.085 * lit))
	var core := PackedVector2Array([
		Vector2(half_l - 0.2, -half_w * 0.5),
		Vector2(half_l + 8.0, -2.6),
		Vector2(half_l + 8.0, 2.6),
		Vector2(half_l - 0.2, half_w * 0.5),
	])
	_add_poly(pts, cols, idx, core, Color(0.98, 0.99, 1.0, 0.075 * lit))
	if not idx.is_empty():
		RenderingServer.canvas_item_add_triangle_array(get_canvas_item(), idx, pts, cols)

func _add_poly(pts: PackedVector2Array, cols: PackedColorArray, idx: PackedInt32Array, shape: PackedVector2Array, color: Color) -> void:
	if shape.size() < 3:
		return
	var base := pts.size()
	for p in shape:
		pts.append(p)
		cols.append(color)
	for i in range(1, shape.size() - 1):
		idx.append(base)
		idx.append(base + i)
		idx.append(base + i + 1)

func _add_ellipse(pts: PackedVector2Array, cols: PackedColorArray, idx: PackedInt32Array, centre: Vector2, rx: float, ry: float, color: Color) -> void:
	var ring := PackedVector2Array()
	var steps := 18
	for i in steps:
		var a := TAU * float(i) / float(steps)
		ring.append(centre + Vector2(cos(a) * rx, sin(a) * ry))
	_add_poly(pts, cols, idx, ring, color)
