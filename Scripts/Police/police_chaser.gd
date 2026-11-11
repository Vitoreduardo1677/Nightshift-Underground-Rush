class_name PoliceChaser
extends Node
## Police pursuit driver: follows the street grid towards the player instead of
## driving straight through buildings, and reverses out when wedged.

var vehicle: Vehicle
var target: Vehicle
var avenues_x: Array = []
var avenues_y: Array = []
var skill := 0.9

var _stuck := 0.0
var _reverse := 0.0
var _delay := 0.0

func setup(v: Vehicle, p_target: Vehicle, p_avenues_x: Array, p_avenues_y: Array, p_skill: float, delay: float = 0.0) -> void:
	vehicle = v
	target = p_target
	avenues_x = p_avenues_x
	avenues_y = p_avenues_y
	skill = p_skill
	_delay = delay

func _process(delta: float) -> void:
	if vehicle == null or not is_instance_valid(vehicle) or target == null or not is_instance_valid(target):
		return
	if _delay > 0.0:
		_delay -= delta
		vehicle.throttle = 0.0
		vehicle.brake_input = 1.0
		return
	var pos := vehicle.position
	var goal := target.position
	var aim := goal if pos.distance_to(goal) < 34.0 else _road_target(pos, goal)
	var fwd := Vector2.RIGHT.rotated(vehicle.rotation)
	var angle := fwd.angle_to((aim - pos).normalized())
	vehicle.steer_input = clampf(angle * 2.8, -1.0, 1.0)

	var want: float = vehicle.spec.max_speed * skill * clampf(1.15 - absf(angle) * 0.95, 0.42, 1.0)
	var speed := vehicle.velocity.length()
	var close := pos.distance_to(goal)
	if close < 7.0 and speed > target.velocity.length() + 3.0:
		want = maxf(2.0, target.velocity.length())
	if speed < want * 0.96:
		vehicle.throttle = 1.0
		vehicle.brake_input = 0.0
	elif speed > want * 1.12:
		vehicle.throttle = 0.0
		vehicle.brake_input = 0.55
	else:
		vehicle.throttle = 0.45
		vehicle.brake_input = 0.0

	if speed < 1.5 and _reverse <= 0.0:
		_stuck += delta
		if _stuck > 1.2:
			_reverse = 0.9
			_stuck = 0.0
	else:
		_stuck = 0.0
	if _reverse > 0.0:
		_reverse -= delta
		vehicle.throttle = 0.0
		vehicle.brake_input = 1.0
		vehicle.steer_input = -vehicle.steer_input

func _road_target(pos: Vector2, goal: Vector2) -> Vector2:
	var ax := _nearest(pos.x, avenues_x)
	var ay := _nearest(pos.y, avenues_y)
	var on_v := absf(pos.x - ax) < 9.0
	var on_h := absf(pos.y - ay) < 9.0
	if on_v and not on_h:
		return Vector2(ax, goal.y)
	if on_h and not on_v:
		return Vector2(goal.x, ay)
	if on_v and on_h:
		return Vector2(goal.x, ay) if absf(goal.x - pos.x) > absf(goal.y - pos.y) else Vector2(ax, goal.y)
	return Vector2(ax, ay)

func _nearest(value: float, options: Array) -> float:
	var best := value
	var best_d := INF
	for o in options:
		var v := float(o)
		var d := absf(value - v)
		if d < best_d:
			best_d = d
			best = v
	return best
