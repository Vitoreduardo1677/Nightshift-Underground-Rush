class_name TrafficManager
extends Node
## Light civilian traffic: a handful of cars looping the avenue grid with the same
## route driver the races use. Kept small on purpose for the arcade hardware.

const CAR_SCENE := preload("res://Scenes/Vehicles/player_car.tscn")
const SPECS := ["neon_compact", "midnight_v8", "stalker_gt", "neon_compact"]
const HALVES := [2, 2, 3, 1]
const RETARGET_DISTANCE := 520.0
const CHECK_INTERVAL := 2.5

var physics_root: Node2D
var player: Node2D
var _cars: Array = []
var _drivers: Array = []
var _centers: Array = []
var _timer := 0.0

func setup(p_physics: Node2D, p_player: Node2D = null) -> void:
	physics_root = p_physics
	player = p_player
	var center := CityChunks.chunk_of(player.position if player != null else Vector2.ZERO)
	for i in SPECS.size():
		var spot := center + _offset(i)
		var route := CityChunks.loop_route(spot, HALVES[i])
		if route.size() < 2:
			continue
		var car := CAR_SCENE.instantiate()
		var spec := load("res://Data/vehicles/%s.tres" % SPECS[i % SPECS.size()]) as VehicleSpec
		if spec != null:
			car.spec = spec
		car.player_controlled = false
		car.position = route[0]
		car.rotation = (route[1] as Vector2 - route[0]).angle()
		physics_root.add_child(car)
		var driver := AiDriver.new()
		driver.name = "TrafficDriver"
		add_child(driver)
		driver.setup(car, route, 0.3 + float(i) * 0.015, 0.0)
		driver.loop_route = true
		_cars.append(car)
		_drivers.append(driver)
		_centers.append(spot)

## Traffic stays around the car: once the player leaves an area, vehicles that are
## already far away are moved onto a fresh loop near the car instead of driving an
## empty part of the city forever.
func _process(delta: float) -> void:
	if player == null or not is_instance_valid(player):
		return
	_timer += delta
	if _timer < CHECK_INTERVAL:
		return
	_timer = 0.0
	var center := CityChunks.chunk_of(player.position)
	for i in _cars.size():
		var car: Vehicle = _cars[i]
		if not is_instance_valid(car):
			continue
		var old: Vector2i = _centers[i]
		if Vector2(old - center).length() < 3.0:
			continue
		if car.position.distance_to(player.position) < RETARGET_DISTANCE:
			continue
		var spot := center + _offset(i)
		var route := CityChunks.loop_route(spot, HALVES[i])
		if route.size() < 2:
			continue
		(_drivers[i] as AiDriver).retarget(route)
		car.position = route[0]
		car.rotation = (route[1] as Vector2 - route[0]).angle()
		car.velocity = Vector2.ZERO
		car.slip = 0.0
		_centers[i] = spot

func _offset(index: int) -> Vector2i:
	return Vector2i((index % 2) * 2 - 1, (index >> 1) * 2 - 1)
