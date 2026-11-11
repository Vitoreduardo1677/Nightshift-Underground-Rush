class_name TrafficManager
extends Node
## Light civilian traffic: a handful of cars looping the avenue grid with the same
## route driver the races use. Kept small on purpose for the arcade hardware.

const CAR_SCENE := preload("res://Scenes/Vehicles/player_car.tscn")
const SPECS := ["neon_compact", "midnight_v8", "stalker_gt", "neon_compact"]

var physics_root: Node2D
var _cars: Array = []
var _drivers: Array = []

func setup(p_physics: Node2D) -> void:
	physics_root = p_physics
	var loops := [
		[_loop_rect(-360.0, -360.0, 0.0, -120.0), 0.3],
		[_loop_rect(120.0, -240.0, 360.0, 120.0), 0.34],
		[_loop_rect(-240.0, 120.0, 120.0, 360.0), 0.28],
		[_loop_rect(-120.0, -360.0, 240.0, -120.0), 0.32],
	]
	for i in loops.size():
		var entry: Array = loops[i]
		var route: Array = entry[0]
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
		driver.setup(car, route, float(entry[1]), 0.0)
		driver.loop_route = true
		_cars.append(car)
		_drivers.append(driver)

func _loop_rect(x0: float, y0: float, x1: float, y1: float) -> Array:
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
