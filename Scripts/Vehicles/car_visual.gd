@tool
class_name CarVisual
extends Node2D
## Draws one car in screen space, sorted with the buildings (y-sort) so it can hide
## behind them. Reads the Vehicle physics node every frame.

const LIGHT := Vector3(0.42, 0.34, 0.84)

var vehicle: Vehicle
var faces: Array = []
var _heading := 0.0
var _steer := 0.0

func setup(v: Vehicle) -> void:
	vehicle = v
	faces = CarModel.build(v.spec)
	var fx := CarFx.new()
	fx.name = "CarFx"
	add_child(fx)
	fx.setup(v)
	snap()

## Static preview used by the editor: draws the car without a physics body.
func setup_preview(spec: VehicleSpec, plan_position: Vector2, heading: float) -> void:
	vehicle = null
	faces = CarModel.build(spec) if spec != null else []
	position = IsoSpace.from_plan(plan_position)
	_heading = heading
	queue_redraw()

func snap() -> void:
	if vehicle == null:
		return
	position = IsoSpace.from_plan(vehicle.position)
	_heading = vehicle.rotation
	queue_redraw()

func _process(_delta: float) -> void:
	if vehicle == null or not is_instance_valid(vehicle):
		return
	position = IsoSpace.from_plan(vehicle.position)
	_heading = vehicle.rotation
	_steer = vehicle.steer_input
	queue_redraw()

func _draw() -> void:
	var light := DayLight.car_light_dir()
	var ambient := DayLight.car_ambient()
	var visible_faces: Array = []
	var depths: Array = []
	for f in faces:
		var face: CarModel.Face = f
		var n := IsoSpace.local_to_world(face.normal, _heading)
		var nv := Vector3(n.x, n.y, n.z).normalized()
		if nv.dot(IsoSpace.VIEW) <= 0.0 and not face.emissive:
			continue
		var centre := Vector3.ZERO
		for p in face.pts:
			centre += p
		centre /= float(face.pts.size())
		var world := IsoSpace.local_to_world(centre, _heading)
		visible_faces.append(face)
		depths.append(world.x + world.y + world.z * IsoSpace.DEPTH_UP)

	if visible_faces.is_empty():
		return

	var order: Array = range(visible_faces.size())
	order.sort_custom(func(a, b): return depths[a] < depths[b])

	var braking: bool = vehicle != null and (vehicle.brake_input > 0.05 or vehicle.handbrake)
	var boost: bool = vehicle != null and vehicle.boosting

	for index in order:
		var face: CarModel.Face = visible_faces[index]
		var shade := 1.0
		if not face.emissive:
			var nn := IsoSpace.local_to_world(face.normal, _heading)
			shade = ambient + (1.14 - ambient) * maxf(0.0, Vector3(nn.x, nn.y, nn.z).normalized().dot(light))
		var base: Color = face.color
		var color := Color(base.r * shade, base.g * shade, base.b * shade, base.a)
		if face.tail:
			color = Color("ff3344") if braking else Color("8f1220")
			if braking and Time.get_ticks_msec() % 240 < 120:
				color = Color("ff8899")
		elif face.head:
			color = Color("eaf4ff")
			if boost:
				color = Color("cfe4ff")
		var pts := PackedVector2Array()
		for p in face.pts:
			var local: Vector3 = p
			if face.steerable:
				var rel := local - face.pivot
				var a := _steer * 0.5
				var ca := cos(a)
				var sa := sin(a)
				rel = Vector3(rel.x * ca - rel.z * sa, rel.y, rel.x * sa + rel.z * ca)
				local = rel + face.pivot
			var world := IsoSpace.local_to_world(local, _heading)
			pts.append(IsoSpace.to_screen(world))
		draw_colored_polygon(pts, color)
