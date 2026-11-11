class_name Vehicle
extends CharacterBody2D
## Arcade car on the flat plan plane. The visible car is a CarVisual living in the
## isometric object layer; this node is physics only.

signal crashed(strength: float)
signal nitro_changed(ratio: float)
signal hit_vehicle(other: Node, strength: float)

@export var spec: VehicleSpec
@export var player_controlled := false

var throttle := 0.0
var brake_input := 0.0
var steer_input := 0.0
var handbrake := false
var nitro_held := false
var boosting := false

var nitro := 1.0
var slip := 0.0
var headlights_on := true
var headlight_power := 1.0
var input_locked := false
var visual: CarVisual
var ground_fx: CarGroundFx

var _crash_cd := 0.0
var _bump_cd := 0.0
var _nitro_reported := 1.0

func _ready() -> void:
	if spec == null:
		spec = VehicleSpec.new()
	motion_mode = CharacterBody2D.MOTION_MODE_FLOATING
	var shape_node := get_node_or_null("Shape") as CollisionShape2D
	if shape_node == null:
		shape_node = CollisionShape2D.new()
		shape_node.name = "Shape"
		add_child(shape_node)
	var rect := shape_node.shape as RectangleShape2D
	if rect == null:
		rect = RectangleShape2D.new()
		shape_node.shape = rect
	rect.size = Vector2(spec.length, spec.width)
	add_to_group("vehicles")
	if player_controlled:
		add_to_group("player")
	_build_visuals()

func _build_visuals() -> void:
	var object_layer := get_tree().get_first_node_in_group("iso_objects")
	var ground_layer := get_tree().get_first_node_in_group("iso_ground")
	if object_layer != null:
		var vis := CarVisual.new()
		vis.name = "CarVisual_%d" % get_instance_id()
		object_layer.add_child(vis)
		vis.setup(self)
		visual = vis
	if ground_layer != null:
		var fx := CarGroundFx.new()
		fx.name = "CarGroundFx_%d" % get_instance_id()
		ground_layer.add_child(fx)
		fx.setup(self)
		ground_fx = fx

## Visuals live in the screen layers, outside this node, so they must go with it.
func _exit_tree() -> void:
	if visual != null and is_instance_valid(visual):
		visual.queue_free()
	if ground_fx != null and is_instance_valid(ground_fx):
		ground_fx.queue_free()

func _process(delta: float) -> void:
	if player_controlled:
		_read_input()
	var want := 1.0 if headlights_on else 0.0
	headlight_power = move_toward(headlight_power, want, delta * 3.2)
	_physics(delta)

func _physics(delta: float) -> void:
	_crash_cd = maxf(0.0, _crash_cd - delta)
	_bump_cd = maxf(0.0, _bump_cd - delta)

	var fwd_old := Vector2.RIGHT.rotated(rotation)
	var speed_abs := absf(velocity.dot(fwd_old))
	var plan_speed := velocity.length()

	# --- nitro meter
	boosting = nitro_held and nitro > 0.0 and throttle > 0.35 and speed_abs > 1.0
	if boosting:
		nitro = maxf(0.0, nitro - delta / maxf(spec.nitro_capacity, 0.1))
	elif not nitro_held:
		nitro = minf(1.0, nitro + spec.nitro_recharge * delta)
	if absf(nitro - _nitro_reported) > 0.002:
		_nitro_reported = nitro
		nitro_changed.emit(nitro)

	# --- steering (authority scales with speed, reversed in reverse gear).
	# Authority uses the full planar speed so a sliding car can still be steered.
	var dir_sign := 1.0 if velocity.dot(fwd_old) >= 0.0 else -1.0
	var ratio := clampf(speed_abs / maxf(spec.turn_speed_ref, 1.0), 0.0, 1.0)
	var rate := lerpf(spec.turn_rate_low, spec.turn_rate_high, ratio) * (1.0 + 0.18 * ratio)
	var authority := clampf((plan_speed + 0.8) / 3.4, 0.0, 1.0)
	if handbrake:
		rate *= 1.6
	rotation += steer_input * rate * authority * dir_sign * delta

	var fwd := Vector2.RIGHT.rotated(rotation)
	var right := fwd.orthogonal()
	var v_long := velocity.dot(fwd)
	var v_lat := velocity.dot(right)

	# --- engine
	var max_speed := spec.max_speed * (1.0 + spec.nitro_speed_bonus if boosting else 1.0)
	var engine := spec.accel * (spec.nitro_accel_mult if boosting else 1.0)
	if throttle > 0.01 and v_long < max_speed:
		v_long = minf(max_speed, v_long + engine * throttle * delta)

	# --- brake / reverse
	if brake_input > 0.01:
		if v_long > 0.35:
			v_long = maxf(0.0, v_long - spec.brake_force * brake_input * delta)
		else:
			v_long = maxf(-spec.reverse_max_speed, v_long - spec.accel * 0.5 * brake_input * delta)

	# --- drag
	v_long -= v_long * absf(v_long) * spec.air_drag * delta
	var roll := spec.rolling_resist * (1.5 if handbrake else 1.0)
	if absf(v_long) <= roll * delta:
		v_long = 0.0
	else:
		v_long -= signf(v_long) * roll * delta

	# --- lateral grip (low grip = drift)
	var grip := spec.drift_grip if handbrake else spec.grip
	if handbrake and absf(steer_input) > 0.15 and speed_abs > 10.0:
		grip *= 0.45
	v_lat *= exp(-grip * delta)

	# --- slip-angle cap: keeps a slide stable instead of spinning the car to a stop
	if v_long > 1.0:
		var planar := sqrt(v_long * v_long + v_lat * v_lat)
		var max_slip := deg_to_rad(58.0 if handbrake else 22.0)
		var angle := atan2(v_lat, v_long)
		# Counter-steering bites: the tyres recover grip when the player steers out of the slide.
		if handbrake and absf(angle) > 0.25 and steer_input * signf(angle) < 0.0:
			v_lat *= exp(-2.4 * delta)
		if absf(angle) > max_slip:
			var clamped := max_slip * signf(angle)
			v_long = cos(clamped) * planar
			v_lat = sin(clamped) * planar
	slip = absf(v_lat)

	velocity = fwd * v_long + right * v_lat

	var pre := velocity
	move_and_slide()
	if get_slide_collision_count() > 0:
		var worst_into := 0.0
		var worst_n := Vector2.ZERO
		var hit_car: Vehicle = null
		var car_into := 0.0
		for i in get_slide_collision_count():
			var col := get_slide_collision(i)
			if col == null:
				continue
			var normal := col.get_normal()
			var into := -pre.dot(normal)
			var collider := col.get_collider()
			if collider is Vehicle and into > car_into:
				car_into = into
				hit_car = collider as Vehicle
			if into > worst_into:
				worst_into = into
				worst_n = normal
		if hit_car != null and _bump_cd <= 0.0 and car_into > 1.0:
			_bump_cd = 0.35
			hit_vehicle.emit(hit_car, clampf(car_into / 20.0, 0.2, 1.0))
		if worst_into > 2.0:
			var head := clampf(worst_into / maxf(pre.length(), 0.001), 0.0, 1.0)
			if hit_car != null:
				velocity *= lerpf(0.94, 0.68, head)
				velocity += worst_n * minf(worst_into * 0.08, 1.6)
			else:
				velocity *= lerpf(0.97, 0.45, head)
				velocity += worst_n * minf(worst_into * 0.18, 4.0)
			if worst_into > 6.0 and _crash_cd <= 0.0:
				_crash_cd = 0.35
				crashed.emit(clampf(worst_into / 24.0, 0.2, 1.0))

func _read_input() -> void:
	if input_locked:
		throttle = 0.0
		brake_input = 0.0
		steer_input = 0.0
		handbrake = false
		nitro_held = false
		return
	throttle = Input.get_action_strength("accelerate")
	brake_input = Input.get_action_strength("brake")
	steer_input = Input.get_action_strength("steer_right") - Input.get_action_strength("steer_left")
	handbrake = Input.is_action_pressed("handbrake")
	nitro_held = Input.is_action_pressed("nitro")
	if Input.is_action_just_pressed("headlights"):
		headlights_on = not headlights_on

func respawn(plan_position: Vector2, heading: float) -> void:
	position = plan_position
	rotation = heading
	velocity = Vector2.ZERO
	slip = 0.0
	if visual != null:
		visual.snap()

func speed_kmh() -> float:
	return absf(velocity.dot(Vector2.RIGHT.rotated(rotation))) * 3.6

func speed_ratio() -> float:
	return clampf(absf(velocity.dot(Vector2.RIGHT.rotated(rotation))) / maxf(spec.max_speed, 1.0), 0.0, 1.0)

func gear_number() -> int:
	var forward_speed := velocity.dot(Vector2.RIGHT.rotated(rotation))
	if forward_speed < -0.6:
		return 0
	if absf(forward_speed) < 0.3:
		return 0 if throttle <= 0.0 and brake_input <= 0.0 else 1
	return clampi(1 + int(speed_ratio() * 5.99), 1, 6)
