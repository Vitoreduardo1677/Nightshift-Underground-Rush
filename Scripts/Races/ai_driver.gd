class_name AiDriver
extends Node
## Simple, readable arcade racing AI: follows the event route, slows into bends,
## reverses out when stuck. Difficulty only scales speed and corner entry.

## How close the car must come to a waypoint before it turns for the next one. Long
## avenue legs keep the wide swing; a tight, hand-built path (the ring of a
## roundabout) is followed almost point by point so the car stays on the lane.
const REACH_MIN := 3.0
const REACH_MAX := 17.0
## A ring turns far more than an avenue corner in the same space, so the car looks
## this far along the route and brakes before the island instead of at it.
const TIGHT_LOOKAHEAD := 26.0
## Loop traffic looks further down the avenue for a bend, because civilians cruise
## faster than a race driver lining up a corner and need the warning sooner.
const LOOP_LOOKAHEAD := 42.0
## Distance from the avenue centre line that loop traffic keeps to (its right lane).
const LANE := 2.6

var vehicle: Vehicle
var route: Array = []
var index := 0
var skill := 1.0
var finished := false
var loop_route := false

var _stuck := 0.0
var _reverse := 0.0
var _start_delay := 0.0
var _reach := PackedFloat32Array()
var _scan_cd := 0.0
var _blocked := false

func setup(v: Vehicle, points: Array, p_skill: float, delay: float = 0.0) -> void:
	vehicle = v
	route = points
	skill = p_skill
	_start_delay = delay
	index = 1 if route.size() > 1 else 0
	_refresh_reach()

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
	_refresh_reach()
	set_process(true)

## One reach per waypoint, from the shorter of its two legs: 17 m on the avenues,
## a few metres on a dense arc.
func _refresh_reach() -> void:
	var n := route.size()
	_reach = PackedFloat32Array()
	_reach.resize(n)
	if n < 2:
		return
	for i in n:
		var j: int = (i - 1 + n) % n if loop_route else maxi(i - 1, 0)
		var k: int = (i + 1) % n if loop_route else mini(i + 1, n - 1)
		var leg_in: float = (route[i] as Vector2).distance_to(route[j] as Vector2)
		var leg_out: float = (route[i] as Vector2).distance_to(route[k] as Vector2)
		if leg_in < 1.0:
			leg_in = leg_out
		if leg_out < 1.0:
			leg_out = leg_in
		var reach := minf(leg_in, leg_out) * 0.5
		# A loop is a lane, not a racing line: come all the way to the corner waypoint
		# instead of turning 17 m early and cutting across the two lanes.
		_reach[i] = clampf(reach, 2.5, 6.0) if loop_route else clampf(reach, REACH_MIN, REACH_MAX)

func _reach_for(i: int) -> float:
	if i < 0 or i >= _reach.size():
		return REACH_MAX
	return _reach[i]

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
	var fwd := Vector2.RIGHT.rotated(vehicle.rotation)
	var to_target := target - pos
	# Passed the waypoint but still beside it: turn for the next one instead of
	# driving back to it.
	var missed := to_target.dot(fwd) < 0.0 and to_target.length() < 14.0
	if to_target.length() < _reach_for(index) or missed:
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
		to_target = target - pos

	if to_target.length() > 0.01:
		var aim := _aim_point(pos, to_target)
		aim = _lane_fix(pos, aim)
		var to_aim := aim - pos
		var angle := fwd.angle_to(to_aim.normalized()) if to_aim.length_squared() > 0.0001 else 0.0
		var steer := clampf(angle * 2.6, -1.0, 1.0)
		# Easing the wheel is what stops a lane keeper weaving across the centre line
		# between two waypoints a block apart.
		if loop_route:
			vehicle.steer_input = lerpf(vehicle.steer_input, steer, 1.0 - exp(-16.0 * delta))
		else:
			vehicle.steer_input = steer

	var bend := _bend_ahead(pos)
	var want: float = vehicle.spec.max_speed * skill * clampf(1.2 - bend * 1.05, 0.42, 1.0)
	var speed := vehicle.velocity.length()
	_scan_traffic(delta)
	if _blocked:
		# Somebody is holding the lane ahead: roll off and brake like a real driver
		# instead of driving through them.
		vehicle.throttle = 0.0
		vehicle.brake_input = clampf(0.15 + speed * 0.06, 0.0, 0.75)
		_stuck = 0.0
		_reverse = 0.0
		return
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

## Where down the lane to aim: a little past the next waypoint, so the car starts the
## turn before the corner and stays on its side of the avenue.
func _aim_point(pos: Vector2, fallback: Vector2) -> Vector2:
	if not loop_route or route.size() < 2:
		return fallback
	var n := route.size()
	var look := clampf(7.0 + vehicle.velocity.length() * 0.5, 7.0, 18.0)
	var remain := look
	var from := pos
	var i := index
	for k in n:
		var to: Vector2 = route[i % n]
		var leg := from.distance_to(to)
		if leg >= remain:
			return from + (to - from) / maxf(leg, 0.001) * remain
		remain -= leg
		from = to
		i += 1
	return from

## Between intersections the loop driver is pulled back onto its lane: if the car has
## widened out towards the crown of the avenue, the aim point is shifted so it eases
## back instead of riding the middle of the road until the next corner.
func _lane_fix(pos: Vector2, aim: Vector2) -> Vector2:
	if not loop_route:
		return aim
	var to := aim - pos
	if to.length_squared() < 0.04:
		return aim
	var dir := to.normalized()
	var right := Vector2(-dir.y, dir.x)
	var line_x := roundf(pos.x / CityChunks.PITCH) * CityChunks.PITCH
	var line_y := roundf(pos.y / CityChunks.PITCH) * CityChunks.PITCH
	# Inside an intersection or a rotary the path itself owns the shape: no lane here.
	if absf(pos.x - line_x) < 16.0 and absf(pos.y - line_y) < 16.0:
		return aim
	var want := pos
	if absf(dir.x) >= absf(dir.y):
		want.y = line_y + right.y * LANE
	else:
		want.x = line_x + right.x * LANE
	var err := (pos - want).limit_length(3.5)
	if err.length_squared() < 0.36:
		return aim
	return aim - err * 0.55

## Cars ahead in the same lane: civilians queue behind traffic instead of piling into
## it. Scanned a few times a second, which is all it takes at street speed.
func _scan_traffic(delta: float) -> void:
	_scan_cd -= delta
	if _scan_cd > 0.0:
		return
	_scan_cd = 0.12
	_blocked = false
	if not loop_route:
		return
	var fwd := Vector2.RIGHT.rotated(vehicle.rotation)
	var reach := 8.0 + vehicle.velocity.length() * 0.5
	for node in get_tree().get_nodes_in_group("vehicles"):
		var other := node as Vehicle
		if other == null or other == vehicle or not is_instance_valid(other):
			continue
		var to := other.position - vehicle.position
		var dist := to.length()
		if dist < 0.01 or dist > reach:
			continue
		if to.dot(fwd) / dist < 0.72:
			continue
		if other.velocity.dot(fwd) > vehicle.velocity.dot(fwd) + 0.5:
			continue
		_blocked = true
		return

## Turn waiting at the current waypoint, plus whatever the tight section just ahead
## adds. On the avenues the second part is zero, so corners still read exactly as
## they did; on a roundabout ring it is what makes the car slow for the island.
func _bend_ahead(pos: Vector2) -> float:
	var target: Vector2 = route[index]
	var bend := 0.0
	var n := route.size()
	if n > 1:
		var next_i: int = (index + 1) % n if loop_route else mini(index + 1, n - 1)
		if next_i != index:
			bend = absf((target - pos).angle_to((route[next_i] as Vector2) - target))
	return maxf(bend, _tight_bend(pos))

func _tight_bend(pos: Vector2) -> float:
	var n := route.size()
	if n < 3:
		return 0.0
	var p0 := pos
	var p1: Vector2 = route[index]
	var travelled := p0.distance_to(p1)
	var total := 0.0
	var k := 1
	var lookahead := LOOP_LOOKAHEAD if loop_route else TIGHT_LOOKAHEAD
	while travelled < lookahead and k < n:
		var j: int = index + k
		if loop_route:
			j = j % n
		elif j >= n:
			break
		var p2: Vector2 = route[j]
		total += absf((p1 - p0).angle_to(p2 - p1))
		travelled += p1.distance_to(p2)
		p0 = p1
		p1 = p2
		k += 1
	return total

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
