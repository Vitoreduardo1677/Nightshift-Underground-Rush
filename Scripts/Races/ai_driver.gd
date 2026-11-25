class_name AiDriver
extends Node
## Simple, readable arcade racing AI: follows the event route, slows into bends,
## reverses out when stuck. Difficulty only scales speed and corner entry.

var vehicle: Vehicle
var route: Array = []
var index := 0
var skill := 1.0
var finished := false
var loop_route := false

var _stuck := 0.0
var _reverse := 0.0
var _start_delay := 0.0

func setup(v: Vehicle, points: Array, p_skill: float, delay: float = 0.0) -> void:
	vehicle = v
	route = points
	skill = p_skill
	_start_delay = delay
	index = 1 if route.size() > 1 else 0

func stop() -> void:
	if vehicle != null:
		vehicle.throttle = 0.0
		vehicle.brake_input = 1.0
	set_process(false)

## Swap the driven loop, used when traffic is relocated near the player.
func retarget(points: Array) -> void:
	route = points
	index = 1 if route.size() > 1 else 0
	finished = false
	_stuck = 0.0
	_reverse = 0.0
	set_process(true)

func _process(delta: float) -> void:
	if finished:
		return
	if vehicle == null or not is_instance_valid(vehicle) or route.is_empty():
		return
	if _start_delay > 0.0:
		_start_delay -= delta
		vehicle.throttle = 0.0
		vehicle.brake_input = 1.0
		return

	var pos := vehicle.position
	var target: Vector2 = route[index]
	if pos.distance_to(target) < 17.0:
		index += 1
		if index >= route.size():
			if loop_route and route.size() > 2:
				index = 0
			else:
				finished = true
				vehicle.throttle = 0.0
				vehicle.brake_input = 0.7
				return
		target = route[index]

	var fwd := Vector2.RIGHT.rotated(vehicle.rotation)
	var angle := fwd.angle_to((target - pos).normalized())
	vehicle.steer_input = clampf(angle * 2.6, -1.0, 1.0)

	var next_i: int = mini(index + 1, route.size() - 1)
	var bend := 0.0
	if next_i != index:
		bend = absf((target - pos).angle_to((route[next_i] as Vector2) - target))
	var want: float = vehicle.spec.max_speed * skill * clampf(1.2 - bend * 1.05, 0.42, 1.0)
	var speed := vehicle.velocity.length()
	if speed < want * 0.96:
		vehicle.throttle = 1.0
		vehicle.brake_input = 0.0
	elif speed > want * 1.14:
		vehicle.throttle = 0.0
		vehicle.brake_input = 0.6
	else:
		vehicle.throttle = 0.4
		vehicle.brake_input = 0.0

	if speed < 1.6 and _reverse <= 0.0:
		_stuck += delta
		if _stuck > 1.3:
			_reverse = 0.8
			_stuck = 0.0
	else:
		_stuck = 0.0
	if _reverse > 0.0:
		_reverse -= delta
		vehicle.throttle = 0.0
		vehicle.brake_input = 1.0
		vehicle.steer_input = -vehicle.steer_input

func progress_hint() -> int:
	return index

## Checkpoints already reached by this driver, counted across every lap.
func completed_points() -> int:
	return maxi(index - 1, 0)

## Next point of the route, clamped so a finished driver never indexes past it.
func next_point() -> Vector2:
	if route.is_empty():
		return Vector2.ZERO
	return route[clampi(index, 0, route.size() - 1)]
