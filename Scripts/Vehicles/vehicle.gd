class_name Vehicle
extends CharacterBody2D
## Arcade car on the flat plan plane. The visible car is a CarVisual living in the
## isometric object layer; this node is physics only.

signal crashed(strength: float)
signal nitro_changed(ratio: float)
signal hit_vehicle(other: Node, strength: float)

const LAUNCH_CHARGE := 1.6
const LAUNCH_TIME := 1.1
## Speed ratio where each gear ends. Six gears, the low ones wider so the car still
## pulls hard off the line and every shift stays far enough apart to be heard.
const GEAR_BANDS := [0.22, 0.42, 0.60, 0.76, 0.90]
## Seconds of torque cut right after an upshift: the gear change is felt and heard
## instead of the needle jumping straight into the next gear.
const SHIFT_CUT := 0.18
## Speed-ratio margin the car must fall below before it shifts back down, so a
## gear does not flicker back and forth around its change point.
const SHIFT_HYST := 0.045
## A real slide: at speed, the body off its path by a real angle, held a moment.
## A lane change or a fast corner never reaches these, so it is not a drift. The
## angle to enter is well above the angle to leave, so the flag cannot flutter.
const DRIFT_MIN_SPEED := 8.0
const DRIFT_MIN_SLIP := 3.0
const DRIFT_ENTER_ANGLE := 0.23
const DRIFT_EXIT_ANGLE := 0.13
const DRIFT_HOLD := 0.18

@export var spec: VehicleSpec
@export var player_controlled := false
## Body paint chosen in the garage. Alpha 0 keeps the spec's own colour.
var paint_color := Color(0, 0, 0, 0)

var throttle := 0.0
var brake_input := 0.0
var steer_input := 0.0
var handbrake := false
var nitro_held := false
var boosting := false

var nitro := 1.0
var slip := 0.0
var slide_angle := 0.0
var drifting := false
var headlights_on := true
var headlight_power := 1.0
var input_locked := false
var visual: CarVisual
var ground_fx: CarGroundFx

var _crash_cd := 0.0
var _bump_cd := 0.0
var _nitro_reported := 1.0

var mass := 1200.0
var launch_charge := 0.0
var launch_armed := false
var launch_timer := 0.0
var launch_hold := false
var wheelspin := 0.0
var air_height := 0.0
var airborne := false
var bump_hits := 0
var ramp_hits := 0

var _air_vel := 0.0
var _launch_boost := 0.0
var _ramp_cd := 0.0
var _base_mask := 3
var _contact_frame := -1
var _shift_cut := 0.0
var _gear_live := 0
var _drift_hold := 0.0

func _ready() -> void:
	if spec == null:
		spec = VehicleSpec.new()
	motion_mode = CharacterBody2D.MOTION_MODE_FLOATING
	mass = maxf(spec.length * spec.width * 150.0, 700.0)
	_base_mask = collision_mask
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

func _physics_process(delta: float) -> void:
	if player_controlled:
		_read_input()
	var want := 1.0 if headlights_on else 0.0
	headlight_power = move_toward(headlight_power, want, delta * 3.2)
	_physics(delta)

func _physics(delta: float) -> void:
	_crash_cd = maxf(0.0, _crash_cd - delta)
	_bump_cd = maxf(0.0, _bump_cd - delta)
	_ramp_cd = maxf(0.0, _ramp_cd - delta)
	_shift_cut = maxf(0.0, _shift_cut - delta)
	_update_air(delta)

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

	_update_launch(delta, speed_abs)

	# --- engine
	var max_speed := spec.max_speed * (1.0 + spec.nitro_speed_bonus if boosting else 1.0)
	var engine := spec.accel * (spec.nitro_accel_mult if boosting else 1.0)
	# Tall gears pull softer than first, so the needle still hangs a moment in each
	# ratio: six gears stay audible instead of machine-gunning through the box.
	engine *= lerpf(1.10, 0.78, clampf(float(maxi(gear_number(), 1) - 1) / 5.0, 0.0, 1.0))
	if launch_timer > 0.0:
		engine *= 1.0 + 0.9 * _launch_boost
	if _shift_cut > 0.0 and not boosting:
		engine *= 0.1
	if throttle > 0.01 and v_long < max_speed and not launch_hold:
		v_long = minf(max_speed, v_long + engine * throttle * delta)

	# --- brake / reverse
	if brake_input > 0.01 and not launch_hold:
		if v_long > 0.35:
			v_long = maxf(0.0, v_long - spec.brake_force * brake_input * delta)
		else:
			v_long = maxf(-spec.reverse_max_speed, v_long - spec.accel * 0.85 * brake_input * delta)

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
	# Slide angle measured on the tyres alone, before launch wheelspin inflates slip:
	# a spinning wheel on a straight line is not a drift.
	slide_angle = atan2(slip, maxf(absf(v_long), 0.5))
	if wheelspin > 0.04 and speed_abs < 18.0:
		slip = maxf(slip, wheelspin * 6.5)
	# Planar speed, not the forward part: a car sliding deep sideways is still fast,
	# and the drift must not switch off halfway through it.
	var sliding_now := slide_now(plan_speed, slip, slide_angle, handbrake)
	_drift_hold = _drift_hold + delta if sliding_now else 0.0
	drifting = _drift_hold >= DRIFT_HOLD

	# --- gearbox: shifts up at a band, drops back only clearly below it, and cuts
	# torque for a moment so every change is felt and heard.
	var ratio_now := clampf(absf(v_long) / maxf(spec.max_speed, 1.0), 0.0, 1.0)
	if v_long > 0.3:
		var gear_now := maxi(_gear_live, 1)
		while gear_now - 1 < GEAR_BANDS.size() and ratio_now >= float(GEAR_BANDS[gear_now - 1]):
			gear_now += 1
		while gear_now > 1 and ratio_now < float(GEAR_BANDS[gear_now - 2]) - SHIFT_HYST:
			gear_now -= 1
		if gear_now > _gear_live and _gear_live > 0:
			_shift_cut = SHIFT_CUT
		_gear_live = gear_now
	else:
		_gear_live = 0

	velocity = fwd * v_long + right * v_lat

	var pre := velocity
	move_and_slide()
	var count := get_slide_collision_count()
	if count == 0:
		return
	var worst_into := 0.0
	var worst_n := Vector2.ZERO
	var car_into := 0.0
	var hit_car: Vehicle = null
	for i in count:
		var col := get_slide_collision(i)
		if col == null:
			continue
		var normal := col.get_normal()
		var into := -pre.dot(normal)
		var collider := col.get_collider()
		if collider is Vehicle and is_instance_valid(collider):
			var other := collider as Vehicle
			_bounce_off_car(other, normal, into)
			if into > car_into:
				car_into = into
				hit_car = other
		elif into > worst_into:
			worst_into = into
			worst_n = normal
	if hit_car != null and car_into > 0.6:
		if _bump_cd <= 0.0:
			_bump_cd = 0.22
			hit_vehicle.emit(hit_car, clampf(car_into / 18.0, 0.15, 1.0))
		if car_into > 7.0 and _crash_cd <= 0.0:
			_crash_cd = 0.3
			crashed.emit(clampf(car_into / 22.0, 0.2, 1.0))
	if worst_into > 2.0:
		var head := clampf(worst_into / maxf(pre.length(), 0.001), 0.0, 1.0)
		velocity *= lerpf(0.97, 0.45, head)
		velocity += worst_n * minf(worst_into * 0.18, 4.0)
		if worst_into > 6.0 and _crash_cd <= 0.0:
			_crash_cd = 0.35
			crashed.emit(clampf(worst_into / 24.0, 0.2, 1.0))

## Live car-to-car contact: the momentum of both bodies is exchanged along the
## contact normal, so a hit shoves the other car instead of just slowing this one.
func _bounce_off_car(other: Vehicle, normal: Vector2, into: float) -> void:
	if into <= 0.0:
		return
	# A contact is only resolved once per physics frame, whichever car reports it
	# first, so a parked player is still shoved by a car that drives into it.
	var frame := Engine.get_physics_frames()
	if _contact_frame == frame or other._contact_frame == frame:
		return
	_contact_frame = frame
	other._contact_frame = frame
	var rel := velocity - other.velocity
	var vn := rel.dot(normal)
	if vn >= 0.0:
		# Touching while already moving apart: only keep the bodies out of each other.
		_separate_from(other, normal, into)
		return
	var inv_a := 1.0 / maxf(mass, 1.0)
	var inv_b := 1.0 / maxf(other.mass, 1.0)
	var restitution := clampf(0.22 + into * 0.035, 0.22, 0.6)
	var impulse := -(1.0 + restitution) * vn / maxf(inv_a + inv_b, 0.00001)
	var dv_a := minf(impulse * inv_a, 30.0)
	var dv_b := minf(impulse * inv_b, 30.0)
	velocity += normal * dv_a
	other.velocity -= normal * dv_b
	# Tangential scrub: the two bodies grab instead of sliding past each other, so a
	# side swipe feels like sheet metal and not like ice.
	var tangent := rel - normal * vn
	var scrub_len := tangent.length()
	if scrub_len > 0.05:
		var grip := clampf(0.12 + into * 0.03, 0.12, 0.6)
		var dir := tangent / scrub_len
		var scrub := minf(scrub_len * grip * 0.5, 6.0)
		velocity -= dir * scrub
		other.velocity += dir * scrub
	slip = maxf(slip, absf(vn) * 0.35)
	other.slip = maxf(other.slip, absf(vn) * 0.3)
	# Spin both cars by where the hit landed across their width.
	var offset := other.position - position
	var side := offset.dot(Vector2.RIGHT.rotated(rotation).orthogonal())
	var kick := clampf(absf(side) * 0.03, 0.0, 0.26) * clampf(dv_a / 10.0, 0.0, 1.0)
	rotation += -signf(side) * kick
	other.rotation -= -signf(side) * kick * 0.7
	bump_hits += 1
	_separate_from(other, normal, into)

## Keeps the two bodies out of each other after a hit, sharing the shove between both:
## a parked car is pushed away instead of one of them sinking into the other.
func _separate_from(other: Vehicle, normal: Vector2, into: float) -> void:
	var push := clampf((into - 0.4) * 0.07, 0.0, 0.75)
	if push <= 0.0:
		return
	position -= normal * push * 0.5
	other.position += normal * push * 0.5

## Brake + throttle from a standstill charges the launch, releasing the brake fires
## a short boost that only the player car has.
func _update_launch(delta: float, speed_abs: float) -> void:
	launch_timer = maxf(0.0, launch_timer - delta)
	wheelspin = maxf(0.0, wheelspin - delta * 1.8)
	if not player_controlled:
		return
	if input_locked:
		launch_charge = 0.0
		launch_armed = false
		launch_hold = false
		return
	if brake_input > 0.45 and throttle > 0.45 and speed_abs < 2.4:
		launch_hold = true
		launch_charge = minf(1.0, launch_charge + delta / LAUNCH_CHARGE)
		launch_armed = launch_charge >= 0.995
		return
	launch_hold = false
	if launch_charge > 0.08 and brake_input < 0.25 and throttle > 0.45 and speed_abs < 6.0:
		_launch_boost = clampf(launch_charge, 0.15, 1.0)
		launch_timer = LAUNCH_TIME * lerpf(0.55, 1.0, _launch_boost)
		wheelspin = 1.0
		slip = maxf(slip, 3.5 + _launch_boost * 5.0)
		nitro = minf(1.0, nitro + 0.05)
		launch_charge = 0.0
		launch_armed = false
	else:
		launch_charge = maxf(0.0, launch_charge - delta * 1.8)
	if launch_charge <= 0.0:
		launch_armed = false

## Called by a ramp trigger: the car hops, loses ground contact for a moment and
## lands with a small suspension hit.
func hit_ramp() -> void:
	if airborne or _ramp_cd > 0.0:
		return
	var speed := velocity.length()
	# The faster the car comes in, the bigger the jump: a crawl barely hops, a full
	# speed run leaves the road for over a second.
	_air_vel = 7.4 + minf(speed * 0.13, 6.6)
	air_height = 0.02
	airborne = true
	collision_mask = 0
	ramp_hits += 1

func _update_air(delta: float) -> void:
	if not airborne:
		return
	_air_vel -= 21.0 * delta
	air_height += _air_vel * delta
	if air_height > 0.0:
		return
	air_height = 0.0
	airborne = false
	collision_mask = _base_mask
	_ramp_cd = 0.7
	var impact := absf(_air_vel)
	_air_vel = 0.0
	velocity *= 0.965
	if impact > 5.0:
		slip = maxf(slip, impact * 0.7)
	if impact > 9.0 and _crash_cd <= 0.0:
		_crash_cd = 0.3
		crashed.emit(clampf(impact / 16.0, 0.15, 0.5))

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
	drifting = false
	_drift_hold = 0.0
	_shift_cut = 0.0
	_gear_live = 0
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
	if _gear_live > 0:
		return _gear_live
	var ratio := speed_ratio()
	var gear := 1
	for band in GEAR_BANDS:
		if ratio >= float(band):
			gear += 1
	return gear

## What counts as a drift, decided in one place: the score chain, the tyre smoke and
## the rubber on the road all ask this. A fast corner or a lane change keeps the car
## pointing where it is going, so it never qualifies.
func slide_now(plan_speed: float, slip_mps: float, slide_angle_rad: float, hb: bool) -> bool:
	if hb and plan_speed > 6.0 and slip_mps > 1.2:
		return true
	var enter := DRIFT_EXIT_ANGLE if drifting else DRIFT_ENTER_ANGLE
	return plan_speed > DRIFT_MIN_SPEED and slip_mps > DRIFT_MIN_SLIP and slide_angle_rad > enter

## Live numbers for the HUD, the tests and for tuning.
func state_report() -> Dictionary:
	return {
		"speed_kmh": speed_kmh(),
		"ratio": speed_ratio(),
		"throttle": throttle,
		"brake": brake_input,
		"launch_charge": launch_charge,
		"launch_armed": launch_armed,
		"launch_hold": launch_hold,
		"launch_timer": launch_timer,
		"air_height": air_height,
		"airborne": airborne,
		"wheelspin": wheelspin,
		"slip": slip,
		"slide_angle_deg": rad_to_deg(slide_angle),
		"drifting": drifting,
		"bump_hits": bump_hits,
		"ramp_hits": ramp_hits,
		"mass": mass,
	}

## Engine speed 0..1 for the tachometer and the engine sound. It climbs inside each
## gear and drops on a shift, exactly like the needle sweep the player sees.
func rpm_ratio() -> float:
	var forward := velocity.dot(Vector2.RIGHT.rotated(rotation))
	if forward < -0.6:
		return clampf(0.18 + absf(forward) / maxf(spec.reverse_max_speed, 1.0) * 0.42, 0.1, 0.62)
	var gear := gear_number()
	if gear <= 0:
		return clampf(0.08 + throttle * 0.1 + launch_charge * 0.4, 0.0, 0.95)
	var ratio := speed_ratio()
	var lo := 0.0
	for i in range(gear - 1):
		lo = float(GEAR_BANDS[i]) if i < GEAR_BANDS.size() else 1.0
	var hi := 1.0
	if gear - 1 < GEAR_BANDS.size():
		hi = float(GEAR_BANDS[gear - 1])
	var rel := clampf((ratio - lo) / maxf(hi - lo, 0.001), 0.0, 1.0)
	var out := 0.2 + rel * 0.8
	if wheelspin > 0.2:
		out = maxf(out, 0.72 + wheelspin * 0.28)
	if launch_timer > 0.0:
		out = maxf(out, 0.85)
	if boosting:
		out = maxf(out, 0.9)
	return clampf(out, 0.0, 1.0)
