class_name CarModel
extends RefCounted
## Procedural low-poly car in vehicle space: x = forward, y = up, z = right.
## The same faces are projected by CarVisual, so every car in the game shares one
## perspective and one lighting rule.

class Face:
	var pts: PackedVector3Array = PackedVector3Array()
	var color: Color = Color.WHITE
	var normal: Vector3 = Vector3.UP
	var centre: Vector3 = Vector3.ZERO
	var emissive := false
	var head := false
	var tail := false
	var steerable := false
	var pivot: Vector3 = Vector3.ZERO

const ORIGIN := Vector3(0.0, 0.45, 0.0)

static func build(spec: VehicleSpec, body_paint: Color = Color(0, 0, 0, 0)) -> Array:
	var faces: Array = []
	var half_l: float = spec.length * 0.5
	var half_w: float = spec.width * 0.5
	var sill := 0.15
	var belt := 0.58
	var body: Color = spec.body_color if body_paint.a <= 0.0 else body_paint
	var glass := Color("0a1622")
	var tyre := Color("08090c")
	var rim := Color("aeb6c4")

	# --- lower body, tapered towards the belt line
	_tapered(faces,
		[Vector3(half_l, sill, half_w), Vector3(half_l, sill, -half_w),
		Vector3(-half_l, sill, -half_w), Vector3(-half_l, sill, half_w)],
		[Vector3(half_l - 0.32, belt, half_w - 0.10), Vector3(half_l - 0.32, belt, -half_w + 0.10),
		Vector3(-half_l + 0.20, belt, -half_w + 0.10), Vector3(-half_l + 0.20, belt, half_w - 0.10)],
		body, body.lightened(0.08))

	# --- cabin: glass sides, painted roof
	var top_y := belt + spec.cabin_height
	var cab_w := half_w - 0.14
	var top_w := half_w - 0.30
	_tapered(faces,
		[Vector3(0.62, belt, cab_w), Vector3(0.62, belt, -cab_w),
		Vector3(-1.34, belt, -cab_w), Vector3(-1.34, belt, cab_w)],
		[Vector3(0.10, top_y, top_w), Vector3(0.10, top_y, -top_w),
		Vector3(-1.02, top_y, -top_w), Vector3(-1.02, top_y, top_w)],
		glass, body.darkened(0.25))

	# --- wheels
	var wheel_x: float = half_l - 0.92
	var wheel_z: float = half_w - 0.02
	for sx in [1.0, -1.0]:
		for sz in [1.0, -1.0]:
			var centre := Vector3(wheel_x * sx, 0.35, wheel_z * sz)
			_wheel(faces, centre, 0.35, 0.26, tyre, rim, sx > 0.0)

	# --- headlights
	var lamp_z0: float = half_w * 0.40
	var lamp_z1: float = half_w * 0.86
	for sz in [1.0, -1.0]:
		var a := Vector3(half_l - 0.30, 0.46, lamp_z0 * sz)
		var b := Vector3(half_l - 0.30, 0.46, lamp_z1 * sz)
		var c := Vector3(half_l - 0.33, 0.56, lamp_z1 * sz)
		var d := Vector3(half_l - 0.33, 0.56, lamp_z0 * sz)
		var f := _add_quad(faces, [a, b, c, d], Color("eaf2ff"))
		f.emissive = true
		f.head = true

	# --- taillights
	for sz in [1.0, -1.0]:
		var a2 := Vector3(-half_l + 0.19, 0.44, lamp_z0 * sz)
		var b2 := Vector3(-half_l + 0.19, 0.44, lamp_z1 * sz)
		var c2 := Vector3(-half_l + 0.21, 0.56, lamp_z1 * sz)
		var d2 := Vector3(-half_l + 0.21, 0.56, lamp_z0 * sz)
		var f2 := _add_quad(faces, [a2, b2, c2, d2], Color("ff2233"))
		f2.emissive = true
		f2.tail = true

	# --- rear wing (accent)
	var wing_y := belt + 0.34
	_add_box(faces, Vector3(-half_l + 0.10, wing_y, 0.0), Vector3(0.16, 0.06, half_w * 1.55), spec.accent_color.lightened(0.15))

	# --- police light bar
	if spec.catalog_id == "police_interceptor":
		var bar_y := top_y + 0.10
		var first := faces.size()
		_add_box(faces, Vector3(-0.40, bar_y, 0.36), Vector3(0.46, 0.14, 0.5), Color("1f5bff"))
		for i in range(first, faces.size()):
			(faces[i] as Face).emissive = true
		first = faces.size()
		_add_box(faces, Vector3(-0.40, bar_y, -0.36), Vector3(0.46, 0.14, 0.5), Color("ff2233"))
		for i in range(first, faces.size()):
			(faces[i] as Face).emissive = true

	return faces

static func _tapered(faces: Array, bottom: Array, top: Array, side_color: Color, top_color: Color) -> void:
	for i in 4:
		var j: int = (i + 1) % 4
		_add_quad(faces, [bottom[i], bottom[j], top[j], top[i]], side_color)
	_add_quad(faces, [top[0], top[1], top[2], top[3]], top_color)

static func _add_box(faces: Array, centre: Vector3, size: Vector3, color: Color) -> void:
	var hx := size.x * 0.5
	var hy := size.y * 0.5
	var hz := size.z * 0.5
	var p := [
		centre + Vector3(hx, hy, hz), centre + Vector3(hx, hy, -hz),
		centre + Vector3(-hx, hy, -hz), centre + Vector3(-hx, hy, hz),
	]
	var q := [
		centre + Vector3(hx, -hy, hz), centre + Vector3(hx, -hy, -hz),
		centre + Vector3(-hx, -hy, -hz), centre + Vector3(-hx, -hy, hz),
	]
	for i in 4:
		var j: int = (i + 1) % 4
		_add_quad(faces, [q[i], q[j], p[j], p[i]], color)
	_add_quad(faces, [p[0], p[1], p[2], p[3]], color.lightened(0.1))

static func _wheel(faces: Array, centre: Vector3, radius: float, width: float, tyre: Color, rim: Color, steerable: bool) -> void:
	var sides := 4
	var ring: Array = []
	for i in sides:
		var a := TAU * float(i) / float(sides)
		ring.append(Vector3(cos(a) * radius, sin(a) * radius, 0.0))
	for i in sides:
		var j: int = (i + 1) % sides
		var p0: Vector3 = centre + ring[i] + Vector3(0.0, 0.0, -width * 0.5)
		var p1: Vector3 = centre + ring[j] + Vector3(0.0, 0.0, -width * 0.5)
		var p2: Vector3 = centre + ring[j] + Vector3(0.0, 0.0, width * 0.5)
		var p3: Vector3 = centre + ring[i] + Vector3(0.0, 0.0, width * 0.5)
		var f := _add_quad(faces, [p0, p1, p2, p3], tyre)
		f.steerable = steerable
		f.pivot = centre
	var side := 1.0 if centre.z > 0.0 else -1.0
	var cap: Array = []
	for i in sides:
		cap.append(centre + ring[i] + Vector3(0.0, 0.0, width * 0.5 * side))
	var cap_face := _add_face(faces, cap, rim)
	cap_face.steerable = steerable
	cap_face.pivot = centre

static func _add_quad(faces: Array, pts: Array, color: Color) -> Face:
	return _add_face(faces, pts, color)

static func _add_face(faces: Array, pts: Array, color: Color) -> Face:
	if pts.size() < 3:
		return null
	var packed := PackedVector3Array()
	var sum := Vector3.ZERO
	for p in pts:
		var v: Vector3 = p
		packed.append(v)
		sum += v
	var centroid := sum / float(pts.size())
	var a := packed[0]
	var b := packed[1]
	var c := packed[2]
	var normal := (b - a).cross(c - a)
	if normal.length_squared() < 0.0000001:
		normal = Vector3.UP
	normal = normal.normalized()
	if normal.dot(centroid - ORIGIN) < 0.0:
		normal = -normal
	var f := Face.new()
	f.pts = packed
	f.color = color
	f.normal = normal
	f.centre = centroid
	faces.append(f)
	return f
