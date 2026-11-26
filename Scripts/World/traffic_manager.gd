class_name TrafficManager
extends Node
## Civilian traffic: sixteen cars of different bodies, paints, sizes and lanes,
## looping the avenue grid with the same route driver the races use, spread over
## several blocks.

const CAR_SCENE := preload("res://Scenes/Vehicles/player_car.tscn")
const SPECS := ["neon_compact", "midnight_v8", "stalker_gt"]
const CAR_COUNT := 16
const PAINTS := [
	"c8102e", "e8eef6", "141821", "2f6bff", "ffb01a", "4dffb0",
	"a44bff", "ff3ea5", "1fb5c9", "f2541a", "8f97a6", "6b8f2a",
	"d9c6a0", "3b2a55", "5c6672", "b03a2e",
]
## Spawn cells around the player, in chunks (120 m each), so the traffic is spread
## down the avenues instead of bunched in four corners.
const OFFSETS := [
	Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1),
	Vector2i(1, 1), Vector2i(-1, 1), Vector2i(1, -1), Vector2i(-1, -1),
	Vector2i(2, 0), Vector2i(-2, 0), Vector2i(0, 2), Vector2i(0, -2),
	Vector2i(1, 2), Vector2i(-1, -2), Vector2i(2, 1), Vector2i(-2, -1),
]
## Distance from the avenue centre line every civilian rides: the right-hand lane of
## the direction it is driving, never the middle of the road.
const LANE_INSET := 2.6
const RETARGET_DISTANCE := 520.0
const CHECK_INTERVAL := 2.5

var physics_root: Node2D
var player: Node2D
var _cars: Array = []
var _drivers: Array = []
var _centers: Array = []
var _halves: Array = []
var _timer := 0.0

func setup(p_physics: Node2D, p_player: Node2D = null) -> void:
	physics_root = p_physics
	player = p_player
	var center := CityChunks.chunk_of(player.position if player != null else Vector2.ZERO)
	var rng := RandomNumberGenerator.new()
	rng.seed = 90210
	for i in CAR_COUNT:
		var spot := center + _offset(i)
		var halves := 1 + i % 3
		var route := CityChunks.lane_route(CityChunks.loop_route(spot, halves), LANE_INSET)
		if route.size() < 2:
			continue
		# Start each car at a different point of its loop, so they do not travel as a
		# convoy down the same avenue.
		var start := rng.randi_range(0, route.size() - 1)
		route = route.slice(start) + route.slice(0, start)
		var car := CAR_SCENE.instantiate()
		var spec := _traffic_spec(SPECS[i % SPECS.size()], rng)
		if spec != null:
			car.spec = spec
		car.paint_color = Color(PAINTS[i % PAINTS.size()])
		car.player_controlled = false
		car.position = route[0]
		car.rotation = (route[1] as Vector2 - route[0]).angle()
		physics_root.add_child(car)
		var driver := AiDriver.new()
		driver.name = "TrafficDriver%d" % i
		driver.loop_route = true
		add_child(driver)
		driver.setup(car, route, 0.22 + rng.randf_range(0.0, 0.16), 0.0)
		_cars.append(car)
		_drivers.append(driver)
		_centers.append(spot)
		_halves.append(halves)

## One private spec per car: the same three bodies show up a little longer, wider or
## taller from one car to the next, so a street of traffic never looks cloned.
func _traffic_spec(path: String, rng: RandomNumberGenerator) -> VehicleSpec:
	var base := load("res://Data/vehicles/%s.tres" % path) as VehicleSpec
	if base == null:
		return null
	var spec := base.duplicate() as VehicleSpec
	spec.length = maxf(3.2, spec.length * rng.randf_range(0.94, 1.08))
	spec.width = maxf(1.5, spec.width * rng.randf_range(0.96, 1.06))
	spec.cabin_height = maxf(0.35, spec.cabin_height * rng.randf_range(0.88, 1.14))
	return spec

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
		var route := CityChunks.lane_route(CityChunks.loop_route(spot, int(_halves[i])), LANE_INSET)
		if route.size() < 2:
			continue
		(_drivers[i] as AiDriver).retarget(route)
		car.position = route[0]
		car.rotation = (route[1] as Vector2 - route[0]).angle()
		car.velocity = Vector2.ZERO
		car.slip = 0.0
		_centers[i] = spot

func _offset(index: int) -> Vector2i:
	return OFFSETS[index % OFFSETS.size()]
