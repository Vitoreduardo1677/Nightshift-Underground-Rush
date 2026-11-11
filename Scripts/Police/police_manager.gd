class_name PoliceManager
extends Node
## Wanted level, patrol units, pursuit cars and the escape/busted rules.

signal busted
signal escaped
signal wanted_changed(level: int)
signal bust_progress_changed(value: float)

const CAR_SCENE := preload("res://Scenes/Vehicles/player_car.tscn")
const POLICE_SPEC := "res://Data/vehicles/police_interceptor.tres"
const MAX_WANTED := 5
const MAX_UNITS := 4
const ESCAPE_RADIUS := 150.0
const ESCAPE_TIME := 6.0
const BUST_RADIUS := 14.0
const BUST_FILL_NEAR := 0.42
const BUST_FILL_FAR := 0.14
const BUST_DECAY := 0.55

var player: Vehicle
var physics_root: Node2D
var hud: Node
var avenues_x: Array = []
var avenues_y: Array = []

var wanted := 0
var bust_progress := 0.0
var _units: Array = []
var _patrols: Array = []
var _far_time := 0.0
var _ram_cd := 0.0
var _spawn_cd := 0.0
var _grace := 0.0

func setup(p_player: Vehicle, p_physics: Node2D, p_hud: Node, x_roads: Array, y_roads: Array) -> void:
	player = p_player
	physics_root = p_physics
	hud = p_hud
	avenues_x = x_roads
	avenues_y = y_roads
	if player != null and player.has_signal("hit_vehicle"):
		player.hit_vehicle.connect(_on_player_hit_vehicle)
	_spawn_patrols()

func _spawn_patrols() -> void:
	var routes := [
		_rect_route(-240.0, -240.0, 240.0, 120.0),
		_rect_route(-120.0, 0.0, 240.0, 360.0),
	]
	for i in routes.size():
		var car := _make_police_car()
		var route: Array = routes[i]
		car.position = route[0]
		car.rotation = (route[1] as Vector2 - route[0]).angle()
		var driver := AiDriver.new()
		driver.name = "PatrolDriver"
		add_child(driver)
		driver.setup(car, route, 0.36, 0.0)
		driver.loop_route = true
		_patrols.append({"vehicle": car, "driver": driver})

func _rect_route(x0: float, y0: float, x1: float, y1: float) -> Array:
	var out: Array = []
	var step := 120.0
	var x := x0
	while x < x1:
		out.append(Vector2(x, y0))
		x += step
	out.append(Vector2(x1, y0))
	var y := y0
	while y < y1:
		out.append(Vector2(x1, y))
		y += step
	out.append(Vector2(x1, y1))
	x = x1
	while x > x0:
		out.append(Vector2(x, y1))
		x -= step
	out.append(Vector2(x0, y1))
	y = y1
	while y > y0:
		out.append(Vector2(x0, y))
		y -= step
	return out

func _make_police_car() -> Vehicle:
	var car := CAR_SCENE.instantiate()
	var spec := load(POLICE_SPEC) as VehicleSpec
	if spec != null:
		car.spec = spec
	car.player_controlled = false
	physics_root.add_child(car)
	return car

func is_pursuing() -> bool:
	return wanted > 0

func set_heat(level: int) -> void:
	wanted = clampi(level, 0, MAX_WANTED)
	_far_time = 0.0
	_set_bust_progress(0.0)
	_grace = 4.0 if wanted > 0 else 0.0
	wanted_changed.emit(wanted)
	if wanted == 0:
		_free_units()
	else:
		_ensure_units()

func add_heat(amount: int, message: String = "") -> void:
	if amount <= 0:
		return
	set_heat(mini(wanted + amount, MAX_WANTED))
	if message != "" and hud != null and hud.has_method("toast"):
		hud.toast(message)

func clear_wanted() -> void:
	if wanted == 0:
		return
	set_heat(0)

func _ensure_units() -> void:
	var desired := mini(wanted, MAX_UNITS)
	while _units.size() < desired:
		_spawn_unit(_units.size())
	while _units.size() > desired:
		var entry: Dictionary = _units.pop_back()
		_remove_entry(entry)

func _spawn_unit(index: int) -> void:
	var car := _make_police_car()
	var fwd := Vector2.RIGHT.rotated(player.rotation)
	var side := fwd.orthogonal() * (14.0 if index % 2 == 0 else -14.0)
	var spot := player.position - fwd * (88.0 + float(index) * 18.0) + side
	spot = _snap_to_road(spot)
	car.position = spot
	car.rotation = (player.position - spot).angle()
	var chaser := PoliceChaser.new()
	chaser.name = "Chaser"
	add_child(chaser)
	chaser.setup(car, player, avenues_x, avenues_y, 0.82 + float(index) * 0.05, 1.0)
	_units.append({"vehicle": car, "driver": chaser})

func _snap_to_road(p: Vector2) -> Vector2:
	if avenues_x.is_empty() or avenues_y.is_empty():
		return p
	var ax := _nearest(p.x, avenues_x)
	var ay := _nearest(p.y, avenues_y)
	if absf(p.x - ax) < absf(p.y - ay):
		return Vector2(ax, clampf(p.y, -380.0, 380.0))
	return Vector2(clampf(p.x, -380.0, 380.0), ay)

func _nearest(value: float, options: Array) -> float:
	var best := value
	var best_d := INF
	for o in options:
		var d := absf(value - float(o))
		if d < best_d:
			best_d = d
			best = float(o)
	return best

func _remove_entry(entry: Dictionary) -> void:
	var v: Vehicle = entry["vehicle"]
	if is_instance_valid(v):
		v.queue_free()
	var d: Node = entry["driver"]
	if is_instance_valid(d):
		d.queue_free()

func _free_units() -> void:
	for entry in _units:
		_remove_entry(entry)
	_units.clear()

func _process(delta: float) -> void:
	if player == null or not is_instance_valid(player):
		return
	_ram_cd = maxf(0.0, _ram_cd - delta)
	_grace = maxf(0.0, _grace - delta)
	if wanted == 0:
		return
	_spawn_cd = maxf(0.0, _spawn_cd - delta)
	if _units.size() < mini(wanted, MAX_UNITS) and _spawn_cd <= 0.0:
		_spawn_cd = 2.2
		_spawn_unit(_units.size())

	var nearest := INF
	for entry in _units:
		var v: Vehicle = entry["vehicle"]
		if is_instance_valid(v):
			nearest = minf(nearest, player.position.distance_to(v.position))

	if nearest > ESCAPE_RADIUS:
		_far_time += delta
		if _far_time >= ESCAPE_TIME:
			set_heat(0)
			escaped.emit()
			return
	else:
		_far_time = 0.0

	var closing := nearest < BUST_RADIUS and _grace <= 0.0
	if closing:
		var closeness := clampf(1.0 - nearest / BUST_RADIUS, 0.0, 1.0)
		var slow := clampf(1.0 - player.velocity.length() / 22.0, 0.2, 1.0)
		var rate := lerpf(BUST_FILL_FAR, BUST_FILL_NEAR, closeness) * slow
		_set_bust_progress(bust_progress + rate * delta)
		if bust_progress >= 1.0:
			_bust()
			return
	else:
		_set_bust_progress(bust_progress - BUST_DECAY * delta)

func _set_bust_progress(value: float) -> void:
	var clamped := clampf(value, 0.0, 1.0)
	if is_equal_approx(clamped, bust_progress):
		return
	bust_progress = clamped
	bust_progress_changed.emit(bust_progress)

## Only a real hit on a police car starts a pursuit: seeing the player is not enough.
func _on_player_hit_vehicle(other: Node, _strength: float) -> void:
	if _ram_cd > 0.0:
		return
	var car := other as Vehicle
	if car == null or car.spec == null or car.spec.catalog_id != "police_interceptor":
		return
	_ram_cd = 4.0
	add_heat(1, "VOCE BATEU NA POLICIA")

func _bust() -> void:
	_set_bust_progress(0.0)
	set_heat(0)
	GameState.add_money(-200)
	if hud != null and hud.has_method("toast"):
		hud.toast("VOCE FOI PRESO   -R$ 200")
	busted.emit()

## Patrol and pursuit cars for the minimap.
func map_points() -> Array:
	var out: Array = []
	for entry in _patrols:
		var v: Vehicle = entry["vehicle"]
		if is_instance_valid(v):
			out.append({"pos": v.position, "pursuit": false})
	for entry in _units:
		var v2: Vehicle = entry["vehicle"]
		if is_instance_valid(v2):
			out.append({"pos": v2.position, "pursuit": true})
	return out
