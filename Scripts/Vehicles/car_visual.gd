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
var _visible: Array = []
var _depth := PackedFloat32Array()
var _mm: MultiMesh
var _xf: Array = []
var _col: Array = []

static var _unit_triangle: ArrayMesh

func setup(v: Vehicle) -> void:
	vehicle = v
	faces = CarModel.build(v.spec, v.paint_color)
	# Only the car you drive gets the particle-heavy effects; traffic and police keep
	# the plain body, which is what saves dozens of draw calls in busy streets.
	if v.player_controlled:
		var fx := CarFx.new()
		fx.name = "CarFx"
		add_child(fx)
		fx.setup(v)
	snap()

## Static preview used by the editor: draws the car without a physics body.
func setup_preview(spec: VehicleSpec, plan_position: Vector2, heading: float, paint: Color = Color(0, 0, 0, 0)) -> void:
	vehicle = null
	faces = CarModel.build(spec, paint) if spec != null else []
	position = IsoSpace.from_plan(plan_position)
	_heading = heading
	queue_redraw()

func snap() -> void:
	if vehicle == null:
		return
	position = IsoSpace.from_plan(vehicle.position, vehicle.air_height)
	_heading = vehicle.rotation
	queue_redraw()

func _process(_delta: float) -> void:
	if vehicle == null or not is_instance_valid(vehicle):
		return
	position = IsoSpace.from_plan(vehicle.position, vehicle.air_height)
	_heading = vehicle.rotation
	_steer = vehicle.steer_input
	# A car behind the camera is still moved so the cull can find it again, but its
	# polygons are only rebuilt when the car is actually on screen.
	if is_visible_in_tree():
		queue_redraw()

func _draw() -> void:
	var light := DayLight.car_light_dir()
	var ambient := DayLight.car_ambient()
	var c := cos(_heading)
	var s := sin(_heading)
	_visible.clear()
	if _depth.size() < faces.size():
		_depth.resize(faces.size())
	var slot := 0
	for f in faces:
		var face: CarModel.Face = f
		var n := face.normal
		var nv := Vector3(n.x * c - n.z * s, n.y, n.x * s + n.z * c).normalized()
		if nv.dot(IsoSpace.VIEW) <= 0.0 and not face.emissive:
			continue
		var w := face.centre
		var wx := w.x * c - w.z * s
		var wz := w.x * s + w.z * c
		_visible.append(face)
		_depth[slot] = wx + w.y + wz * IsoSpace.DEPTH_UP
		slot += 1

	if _visible.is_empty():
		return

	# Insertion sort: a dozen faces, in place, with no per-frame Array or lambda.
	for i in range(1, _visible.size()):
		var di := _depth[i]
		var fi: CarModel.Face = _visible[i]
		var j := i - 1
		while j >= 0 and _depth[j] > di:
			_depth[j + 1] = _depth[j]
			_visible[j + 1] = _visible[j]
			j -= 1
		_depth[j + 1] = di
		_visible[j + 1] = fi

	var braking: bool = vehicle != null and (vehicle.brake_input > 0.05 or vehicle.handbrake)
	var boost: bool = vehicle != null and vehicle.boosting

	if _mm == null:
		_mm = MultiMesh.new()
		_mm.transform_format = MultiMesh.TRANSFORM_2D
		_mm.use_colors = true
		_mm.mesh = _triangle_mesh()
	_xf.clear()
	_col.clear()
	for item in _visible:
		var face: CarModel.Face = item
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
		# Two triangles reproduce any quad exactly, so the whole car is one mesh.
		var p0 := pts[0]
		var p1 := pts[1]
		var p2 := pts[2]
		var p3 := pts[3]
		_xf.append(Transform2D(p1 - p0, p3 - p0, p0))
		_col.append(color)
		_xf.append(Transform2D(p3 - p2, p1 - p2, p2))
		_col.append(color)
	_mm.instance_count = _xf.size()
	for i in _xf.size():
		_mm.set_instance_transform_2d(i, _xf[i])
		_mm.set_instance_color(i, _col[i])
	draw_multimesh(_mm, null)

static func _triangle_mesh() -> ArrayMesh:
	if _unit_triangle != null:
		return _unit_triangle
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = PackedVector3Array([Vector3(0, 0, 0), Vector3(1, 0, 0), Vector3(0, 1, 0)])
	arrays[Mesh.ARRAY_TEX_UV] = PackedVector2Array([Vector2(0, 0), Vector2(1, 0), Vector2(0, 1)])
	_unit_triangle = ArrayMesh.new()
	_unit_triangle.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return _unit_triangle
