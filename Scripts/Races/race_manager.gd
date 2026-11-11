class_name RaceManager
extends Node
## Open-world race events: markers, start, countdown, checkpoints, laps, opponents,
## timer, classification, results and rewards. Events come from Data/races.json.

enum State { FREE, COUNTDOWN, RUNNING, DONE }

const RACES_PATH := "res://Data/races.json"
const CP_RADIUS := 24.0
const START_RADIUS := 20.0
const DISTANCE_WEIGHT := 4000.0
const CAR_SCENE := preload("res://Scenes/Vehicles/player_car.tscn")
const RIVALS := ["midnight_v8", "neon_compact", "midnight_v8"]
const RIVAL_NAMES := ["VULTURE", "KIRA", "BRAVO"]

var player: Vehicle
var ground: Node2D
var objects: Node2D
var physics_root: Node2D
var hud: Node
var prompt_hub: Node
var mission_manager: Node
var events: Array = []

var state: State = State.FREE
var active: RaceEvent
var time := 0.0
var progress := 0
var lap := 0
var position_now := 1

var _countdown := 0.0
var _last_cd := -1
var _near: RaceEvent
var _prompt := ""
var _gates: Array = []
var _rivals: Array = []
var _markers: Array = []
var _route: RaceRoute

func setup(p_player: Vehicle, p_ground: Node2D, p_objects: Node2D, p_physics: Node2D, p_hud: Node, p_hub: Node = null) -> void:
	player = p_player
	ground = p_ground
	objects = p_objects
	physics_root = p_physics
	hud = p_hud
	prompt_hub = p_hub
	events = RaceEvent.load_catalog(RACES_PATH)
	for ev in events:
		var marker := EventMarker.new()
		marker.name = "Marker_" + (ev as RaceEvent).id
		ground.add_child(marker)
		marker.setup((ev as RaceEvent).start_position, (ev as RaceEvent).color)
		_markers.append(marker)

func _process(delta: float) -> void:
	if player == null:
		return
	if state == State.FREE:
		_check_proximity()
	elif state == State.COUNTDOWN:
		_tick_countdown(delta)
	elif state == State.RUNNING:
		_tick_race(delta)
	elif state == State.DONE:
		if Input.is_action_just_pressed("interact") or Input.is_action_just_pressed("ui_accept"):
			close_race()

func _check_proximity() -> void:
	if mission_manager != null and mission_manager.has_method("is_busy") and mission_manager.is_busy():
		_near = null
		_set_prompt("")
		return
	var best: RaceEvent = null
	var best_d := START_RADIUS
	for ev in events:
		var e := ev as RaceEvent
		if GameState.reputation < e.required_rep:
			continue
		var d := player.position.distance_to(e.start_position)
		if d < best_d:
			best = e
			best_d = d
	_near = best
	var text := "" if best == null else "E   INICIAR   " + best.event_name
	if prompt_hub != null and prompt_hub.has_method("request"):
		prompt_hub.request("race", text, best_d if best != null else INF)
	else:
		_set_prompt(text)
	if _near != null and Input.is_action_just_pressed("interact"):
		var mission_closer: bool = mission_manager != null and mission_manager.has_method("near_distance") and mission_manager.near_distance() < best_d
		if not mission_closer:
			begin(_near)

func is_busy() -> bool:
	return state != State.FREE

func _set_prompt(text: String) -> void:
	if text == _prompt:
		return
	_prompt = text
	if hud != null and hud.has_method("set_prompt"):
		hud.set_prompt(text)

func begin(ev: RaceEvent) -> void:
	if state != State.FREE:
		return
	active = ev
	state = State.COUNTDOWN
	_countdown = 3.9
	_last_cd = -1
	time = 0.0
	progress = 0
	lap = 0
	player.respawn(ev.start_position, ev.start_heading)
	player.velocity = Vector2.ZERO
	player.input_locked = true
	_spawn_rivals(ev)
	_build_gates(ev)
	_build_route(ev)
	_set_start_markers_visible(false)
	_clear_prompt()
	if hud != null and hud.has_method("begin_race"):
		hud.begin_race(ev)

func start_event_by_id(id: String) -> void:
	for ev in events:
		if (ev as RaceEvent).id == id:
			begin(ev)
			return

func _spawn_rivals(ev: RaceEvent) -> void:
	_clear_rivals()
	if ev.opponents <= 0:
		return
	var fwd := Vector2.RIGHT.rotated(ev.start_heading)
	var right := fwd.orthogonal()
	for i in ev.opponents:
		var car := CAR_SCENE.instantiate()
		var spec_path := "res://Data/vehicles/%s.tres" % RIVALS[i % RIVALS.size()]
		var spec := load(spec_path) as VehicleSpec
		if spec != null:
			car.spec = spec
		var row := float(i) * 0.5
		var side := -1.0 if i % 2 == 0 else 1.0
		car.position = ev.start_position - fwd * (9.0 + row * 9.0) + right * side * 4.2
		car.rotation = ev.start_heading
		physics_root.add_child(car)
		var driver := AiDriver.new()
		driver.name = "AiDriver"
		add_child(driver)
		var route: Array = [car.position]
		for l in ev.laps:
			for cp in ev.checkpoints:
				route.append(cp)
		var skill := 0.86 + float(ev.difficulty) * 0.03 - float(i) * 0.05
		driver.setup(car, route, skill, 3.9)
		_rivals.append({"vehicle": car, "driver": driver, "name": RIVAL_NAMES[i % RIVAL_NAMES.size()], "finished": false, "time": 0.0})

func _clear_rivals() -> void:
	for r in _rivals:
		var entry: Dictionary = r
		var v: Vehicle = entry["vehicle"]
		if is_instance_valid(v):
			v.queue_free()
		var d: AiDriver = entry["driver"]
		if is_instance_valid(d):
			d.queue_free()
	_rivals.clear()

func _build_gates(ev: RaceEvent) -> void:
	_clear_gates()
	var prev := ev.start_position
	var count := ev.checkpoints.size()
	for i in count:
		var cp: Vector2 = ev.checkpoints[i]
		var heading := (cp - prev).angle()
		var gate := RaceGate.new()
		gate.name = "Gate_%d" % i
		ground.add_child(gate)
		gate.setup(cp, heading, ev.color, i == count - 1)
		gate.set_active(i == 0)
		_gates.append(gate)
		prev = cp

func _clear_gates() -> void:
	for g in _gates:
		if is_instance_valid(g):
			g.queue_free()
	_gates.clear()

func _build_route(ev: RaceEvent) -> void:
	_clear_route()
	if ev.checkpoints.is_empty():
		return
	var pts: Array = [ev.start_position]
	for cp in ev.checkpoints:
		pts.append(cp)
	if ev.category == "circuit":
		pts.append(ev.checkpoints[0])
	_route = RaceRoute.new()
	_route.name = "RaceRoute"
	ground.add_child(_route)
	ground.move_child(_route, 1)
	_route.setup(pts, ev.color)
	_route.set_next(1)

func _clear_route() -> void:
	if _route != null and is_instance_valid(_route):
		_route.queue_free()
	_route = null

func _set_start_markers_visible(value: bool) -> void:
	for m in _markers:
		if is_instance_valid(m):
			(m as Node2D).visible = value

func _tick_countdown(delta: float) -> void:
	_countdown -= delta
	var n := int(ceil(_countdown))
	if n != _last_cd:
		_last_cd = n
		if hud != null and hud.has_method("set_countdown"):
			hud.set_countdown(maxi(n, 0))
	if _countdown <= 0.0:
		state = State.RUNNING
		player.input_locked = false

func _tick_race(delta: float) -> void:
	time += delta
	var ev := active
	if ev == null or ev.checkpoints.is_empty():
		return
	var target: Vector2 = ev.checkpoints[progress]
	if player.position.distance_to(target) < CP_RADIUS:
		progress += 1
		if progress >= ev.checkpoints.size():
			lap += 1
			if lap >= ev.laps:
				_finish(true)
				return
			progress = 0
		for i in _gates.size():
			(_gates[i] as RaceGate).set_active(i == progress)
		if _route != null:
			_route.set_next(progress + 1)
	if ev.time_limit > 0.0 and time > ev.time_limit:
		_finish(false)
		return
	_update_positions()
	if hud != null and hud.has_method("update_race"):
		hud.update_race(lap + 1, ev.laps, progress, ev.checkpoints.size(), time, position_now, _rivals.size() + 1, ev.time_limit)

func _update_positions() -> void:
	if active == null or active.checkpoints.is_empty():
		position_now = 1
		return
	var count := active.checkpoints.size()
	var my_total := lap * count + progress
	var my_next: Vector2 = active.checkpoints[mini(progress, count - 1)]
	var my_metric := float(my_total) * DISTANCE_WEIGHT - player.position.distance_to(my_next)
	var ahead := 0
	for r in _rivals:
		var entry: Dictionary = r
		var driver: AiDriver = entry["driver"]
		var v: Vehicle = entry["vehicle"]
		if not is_instance_valid(v) or not is_instance_valid(driver):
			continue
		if driver.finished:
			if not bool(entry["finished"]):
				entry["finished"] = true
				entry["time"] = time
			ahead += 1
			continue
		var rival_metric := float(driver.completed_points()) * DISTANCE_WEIGHT - v.position.distance_to(driver.next_point())
		if rival_metric > my_metric:
			ahead += 1
	position_now = 1 + ahead

## How close the player is to a race start, used so races and missions share one prompt.
func near_distance() -> float:
	if state != State.FREE or _near == null or player == null:
		return INF
	return player.position.distance_to(_near.start_position)

## Race starts and the next checkpoint, for the minimap.
func map_points() -> Array:
	var out: Array = []
	for item in events:
		var e := item as RaceEvent
		out.append({"pos": e.start_position, "color": e.color, "target": false})
	if (state == State.RUNNING or state == State.COUNTDOWN) and active != null and not active.checkpoints.is_empty():
		var next: Vector2 = active.checkpoints[mini(progress, active.checkpoints.size() - 1)]
		out.append({"pos": next, "color": active.color, "target": true})
	return out

## Route polyline for the minimap (empty when no race is active).
func map_route() -> Array:
	if _route == null or not is_instance_valid(_route) or state == State.FREE:
		return []
	return _route.points

func route_tint() -> Color:
	return active.color if active != null else Color("ff2d55")

func _finish(success: bool) -> void:
	state = State.DONE
	player.input_locked = false
	if _route != null and is_instance_valid(_route):
		_route.clear_arrow()
	var ev := active
	var rows: Array = [{"name": "VOCE", "time": time, "finished": success}]
	for r in _rivals:
		var entry: Dictionary = r
		rows.append({"name": entry["name"], "time": float(entry["time"]), "finished": bool(entry["finished"])})
	rows.sort_custom(func(a, b):
		if bool(a["finished"]) != bool(b["finished"]):
			return bool(a["finished"])
		return float(a["time"]) < float(b["time"]))
	var place := 1
	for i in rows.size():
		rows[i]["pos"] = i + 1
		if rows[i]["name"] == "VOCE":
			place = i + 1
	var money := 0
	var rep := 0
	if success:
		var factor := 0.35
		if place == 1:
			factor = 1.0
		elif place == 2:
			factor = 0.6
		money = int(float(ev.reward_money) * factor)
		rep = int(float(ev.reward_rep) * factor)
		GameState.add_money(money)
		GameState.add_reputation(rep)
		GameState.best_times[ev.id] = minf(float(GameState.best_times.get(ev.id, 99999.0)), time)
		GameState.save_game()
	if hud != null and hud.has_method("end_race"):
		hud.end_race(rows, money, rep, success, ev)

func close_race() -> void:
	_clear_rivals()
	_clear_gates()
	_clear_route()
	_set_start_markers_visible(true)
	state = State.FREE
	active = null
	if hud != null and hud.has_method("close_race"):
		hud.close_race()
	_near = null
	_clear_prompt()

func _clear_prompt() -> void:
	_prompt = ""
	if prompt_hub != null and prompt_hub.has_method("clear"):
		prompt_hub.clear("race")
	elif hud != null and hud.has_method("set_prompt"):
		hud.set_prompt("")

func abort(reason: String) -> void:
	if state == State.FREE:
		return
	if hud != null and hud.has_method("toast"):
		hud.toast(reason)
	close_race()
