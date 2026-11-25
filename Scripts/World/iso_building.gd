@tool
class_name IsoBuilding
extends MultiMeshInstance2D
## One isometric building: two visible facades, a roof, window bands, lit rooms and neon.
## Static geometry, built once as one quad multimesh: the whole building is a single
## draw call, which matters a lot for the software-angled GLES3 path.

static var _unit_quad: QuadMesh

var rect := Rect2()
var height := 20.0
var style := "commercial"
var facade := Color("1b1e26")
var roof := Color("14161b")
var neon := Color("ff2d55")
var seed_value := 0

var _origin := Vector2.ZERO
var _bands: Array = []
var _lit: Array = []
var _neon_quads: Array = []
var _roof_boxes: Array = []
var _silhouette := Rect2()
var _near_depth := 0.0
var _focus: Node
var _quads: Array = []
var _cols: Array = []

func setup(p_rect: Rect2, p_height: float, p_style: String, p_seed: int) -> void:
	rect = p_rect
	height = p_height
	style = p_style
	seed_value = p_seed
	var rng := RandomNumberGenerator.new()
	rng.seed = p_seed
	_pick_colors(rng)
	_origin = IsoSpace.from_plan(Vector2(rect.end.x, rect.end.y))
	position = _origin
	_build_windows(rng)
	_build_neon(rng)
	_build_roof(rng)
	_measure_silhouette()
	_commit_mesh()

func _measure_silhouette() -> void:
	_near_depth = rect.end.x + rect.end.y
	var bmin := Vector2(INF, INF)
	var bmax := Vector2(-INF, -INF)
	var lift := Vector2(0.0, -height * IsoSpace.UP * IsoSpace.SCALE)
	for c in [rect.position, Vector2(rect.end.x, rect.position.y), rect.end, Vector2(rect.position.x, rect.end.y)]:
		var s: Vector2 = IsoSpace.from_plan(c) - _origin
		for p in [s, s + lift]:
			bmin = Vector2(minf(bmin.x, p.x), minf(bmin.y, p.y))
			bmax = Vector2(maxf(bmax.x, p.x), maxf(bmax.y, p.y))
	_silhouette = Rect2(bmin, bmax - bmin)

func _process(delta: float) -> void:
	if _focus == null or not is_instance_valid(_focus):
		_focus = get_tree().get_first_node_in_group("player")
		return
	var car := _focus as Vehicle
	if car == null:
		return
	var want := 1.0
	var local := IsoSpace.from_plan(car.position) - position
	if _silhouette.has_point(local) and IsoSpace.depth(car.position) < _near_depth:
		if car.position.distance_to(rect.get_center()) < 78.0:
			want = 0.18
	if absf(modulate.a - want) > 0.002:
		modulate.a = move_toward(modulate.a, want, delta * (1.6 if want < modulate.a else 2.4))

func _pick_colors(rng: RandomNumberGenerator) -> void:
	var neons := [Color("ff2d55"), Color("2f6bff"), Color("a44bff"), Color("f2f4f8"), Color("ff7a1a")]
	neon = neons[rng.randi_range(0, neons.size() - 1)]
	var i := rng.randi_range(0, 2)
	if DayLight.is_day():
		match style:
			"residential":
				facade = [Color("b7ab99"), Color("a89c8a"), Color("c0b4a2")][i]
				roof = Color("6f6a62")
			"industrial":
				facade = [Color("8b8d88"), Color("7c7f7a"), Color("96958c")][i]
				roof = Color("5f625f")
			"port":
				facade = [Color("7e8386"), Color("8b8f90"), Color("73787b")][i]
				roof = Color("5a5f62")
			"downtown":
				facade = [Color("8a939e"), Color("7d8794"), Color("97a0aa")][i]
				roof = Color("5c636c")
			"garage":
				facade = Color("6f7276")
				roof = Color("4e5155")
				neon = Color("ff2d55")
			_:
				facade = [Color("9aa0a8"), Color("8f959d"), Color("a6a9ad")][i]
				roof = Color("6b7078")
		if rng.randf() < 0.34:
			roof = [Color("806c5c"), Color("6c7364"), Color("58626d")][i]
	else:
		match style:
			"residential":
				facade = [Color("232732"), Color("2a2f3b"), Color("1f232c")][i]
				roof = Color("181c24")
			"industrial":
				facade = [Color("22262e"), Color("2a2f38"), Color("1d2129")][i]
				roof = Color("191d24")
			"garage":
				facade = Color("262a34")
				roof = Color("171a21")
				neon = Color("ff2d55")
			_:
				facade = [Color("272c37"), Color("2d3340"), Color("232833")][i]
				roof = Color("1a1e26")

func _p(px: float, py: float, h: float) -> Vector2:
	return IsoSpace.to_screen(Vector3(px, py, h)) - _origin

func _build_windows(rng: RandomNumberGenerator) -> void:
	var x0 := rect.position.x
	var y0 := rect.position.y
	var x1 := rect.end.x
	var y1 := rect.end.y
	var floors := clampi(int((height - 4.0) / 3.4), 2, 13)
	var spacing := (height - 5.0) / float(floors)
	for f in floors:
		var h0 := 3.0 + float(f) * spacing
		var h1 := h0 + (1.1 if style == "residential" else 1.8)
		# facade +X (lower right)
		_bands.append([_p(x1 + 0.12, y0 + 1.3, h0), _p(x1 + 0.12, y1 - 1.3, h0), _p(x1 + 0.12, y1 - 1.3, h1), _p(x1 + 0.12, y0 + 1.3, h1)])
		# facade +Y (lower left)
		_bands.append([_p(x0 + 1.3, y1 + 0.12, h0), _p(x1 - 1.3, y1 + 0.12, h0), _p(x1 - 1.3, y1 + 0.12, h1), _p(x0 + 1.3, y1 + 0.12, h1)])
		if style == "industrial":
			continue
		var lit_chance := DayLight.window_lit_chance() * (1.25 if style == "residential" else 1.0)
		for side in 2:
			if rng.randf() > lit_chance:
				continue
			var count := rng.randi_range(1, 4)
			for i in count:
				var warm := rng.randf() < 0.72
				var col := Color("ffd9a0") if warm else Color(neon.r, neon.g, neon.b, 1.0)
				col.a = 0.85 if DayLight.preset == DayLight.Preset.NIGHT else 0.6
				if side == 0:
					var a := rng.randf_range(y0 + 2.0, y1 - 5.0)
					var b := a + rng.randf_range(1.4, 2.6)
					_lit.append([_p(x1 + 0.16, a, h0 + 0.15), _p(x1 + 0.16, b, h0 + 0.15), _p(x1 + 0.16, b, h1 - 0.15), _p(x1 + 0.16, a, h1 - 0.15), col])
				else:
					var a2 := rng.randf_range(x0 + 2.0, x1 - 5.0)
					var b2 := a2 + rng.randf_range(1.4, 2.6)
					_lit.append([_p(a2, y1 + 0.16, h0 + 0.15), _p(b2, y1 + 0.16, h0 + 0.15), _p(b2, y1 + 0.16, h1 - 0.15), _p(a2, y1 + 0.16, h1 - 0.15), col])

func _build_neon(rng: RandomNumberGenerator) -> void:
	var x1 := rect.end.x
	var y1 := rect.end.y
	var x0 := rect.position.x
	var y0 := rect.position.y
	if style != "industrial":
		var shop_a := Color("ffd9a0") if rng.randf() < 0.55 else Color(neon.r, neon.g, neon.b, 1.0)
		shop_a.a = 0.5
		var shop_b := Color("bfe0ff") if rng.randf() < 0.5 else Color(neon.r, neon.g, neon.b, 1.0)
		shop_b.a = 0.42
		_neon_quads.append([_p(x1 + 0.14, y0 + 2.0, 0.4), _p(x1 + 0.14, y1 - 2.0, 0.4), _p(x1 + 0.14, y1 - 2.0, 2.3), _p(x1 + 0.14, y0 + 2.0, 2.3), shop_a])
		_neon_quads.append([_p(x0 + 2.0, y1 + 0.14, 0.4), _p(x1 - 2.0, y1 + 0.14, 0.4), _p(x1 - 2.0, y1 + 0.14, 2.3), _p(x0 + 2.0, y1 + 0.14, 2.3), shop_b])
	if style == "commercial" or style == "garage":
		var top := height - rng.randf_range(4.0, 9.0)
		var a := rng.randf_range(rect.position.y + 3.0, y1 - 9.0)
		var b := a + rng.randf_range(4.0, 7.0)
		var sign_top := top + rng.randf_range(2.4, 4.2)
		_neon_quads.append([_p(x1 + 0.2, a, top), _p(x1 + 0.2, b, top), _p(x1 + 0.2, b, sign_top), _p(x1 + 0.2, a, sign_top), neon])
		var glow := Color(neon.r, neon.g, neon.b, 0.16)
		_neon_quads.append([_p(x1 + 0.05, a - 1.4, top - 1.4), _p(x1 + 0.05, b + 1.4, top - 1.4), _p(x1 + 0.05, b + 1.4, sign_top + 1.6), _p(x1 + 0.05, a - 1.4, sign_top + 1.6), glow])
	if style == "garage":
		var g0 := rect.position.x + 3.0
		var g1 := rect.end.x - 3.0
		_neon_quads.append([_p(g0, y1 + 0.2, height - 1.6), _p(g1, y1 + 0.2, height - 1.6), _p(g1, y1 + 0.2, height - 0.5), _p(g0, y1 + 0.2, height - 0.5), neon])

func _build_roof(rng: RandomNumberGenerator) -> void:
	var margin := 2.5
	var w := rect.size.x - margin * 2.0
	var d := rect.size.y - margin * 2.0
	if w <= 1.0 or d <= 1.0:
		return
	var count := rng.randi_range(1, 3)
	for i in count:
		var bw := rng.randf_range(2.5, minf(7.0, w * 0.4))
		var bd := rng.randf_range(2.5, minf(7.0, d * 0.4))
		var px := rect.position.x + rng.randf_range(margin, rect.size.x - margin - bw)
		var py := rect.position.y + rng.randf_range(margin, rect.size.y - margin - bd)
		var bh := rng.randf_range(1.0, 3.0)
		_roof_boxes.append([Rect2(px, py, bw, bd), bh])

func _commit_mesh() -> void:
	var x0 := rect.position.x
	var y0 := rect.position.y
	var x1 := rect.end.x
	var y1 := rect.end.y
	var h := height

	var kx := DayLight.facade_light(Vector2(1.0, 0.0))
	var ky := DayLight.facade_light(Vector2(0.0, 1.0)) * 0.93
	var side_x := Color(facade.r * kx, facade.g * kx, facade.b * kx * 1.02, 1.0)
	var side_y := Color(facade.r * ky, facade.g * ky, facade.b * ky * 1.04, 1.0)
	var roof_col := Color(roof.r * DayLight.roof_light(), roof.g * DayLight.roof_light(), roof.b * DayLight.roof_light() * 1.05, 1.0)

	_quads.clear()
	_cols.clear()
	_add([_p(x1, y0, 0), _p(x1, y1, 0), _p(x1, y1, h), _p(x1, y0, h)], side_x)
	_add([_p(x0, y1, 0), _p(x1, y1, 0), _p(x1, y1, h), _p(x0, y1, h)], side_y)

	for band in _bands:
		_add(band, DayLight.window_glass())
	for item in _lit:
		var pts := PackedVector2Array([item[0], item[1], item[2], item[3]])
		_add(pts, item[4])

	_add([_p(x0, y0, h), _p(x1, y0, h), _p(x1, y1, h), _p(x0, y1, h)], roof_col)

	for box in _roof_boxes:
		var br: Rect2 = box[0]
		var bh: float = box[1]
		_add_roof_box(br, bh, roof_col)

	var neon_edge := Color(neon.r, neon.g, neon.b, 0.5)
	_add_line(_p(x1, y0, h), _p(x1, y1, h), neon_edge, 1.6)
	_add_line(_p(x1, y1, h), _p(x0, y1, h), neon_edge, 1.6)

	for q in _neon_quads:
		var pts2 := PackedVector2Array([q[0], q[1], q[2], q[3]])
		_add(pts2, q[4])
	_flush()

func _add_roof_box(br: Rect2, bh: float, col: Color) -> void:
	var x0 := br.position.x
	var y0 := br.position.y
	var x1 := br.end.x
	var y1 := br.end.y
	var top := height + bh
	_add([_p(x1, y0, height), _p(x1, y1, height), _p(x1, y1, top), _p(x1, y0, top)], col.darkened(0.18))
	_add([_p(x0, y1, height), _p(x1, y1, height), _p(x1, y1, top), _p(x0, y1, top)], col.darkened(0.34))
	_add([_p(x0, y0, top), _p(x1, y0, top), _p(x1, y1, top), _p(x0, y1, top)], col.lightened(0.1))

## Every face of a building is a parallelogram in plan space, so one unit quad plus an
## affine transform reproduces it exactly.
func _add(points, color: Color) -> void:
	var p0: Vector2 = points[0]
	var u: Vector2 = (points[1] as Vector2) - p0
	var v: Vector2 = (points[3] as Vector2) - p0
	_quads.append(Transform2D(u, v, p0 + (u + v) * 0.5))
	_cols.append(color)

func _add_line(a: Vector2, b: Vector2, color: Color, width: float) -> void:
	var span := b - a
	if span.length_squared() < 0.0001:
		return
	var side := span.normalized().orthogonal() * width * 0.5
	_quads.append(Transform2D(span, side * 2.0, a + span * 0.5))
	_cols.append(color)

func _flush() -> void:
	if _unit_quad == null:
		_unit_quad = QuadMesh.new()
		_unit_quad.size = Vector2(1.0, 1.0)
	var mesh := MultiMesh.new()
	mesh.transform_format = MultiMesh.TRANSFORM_2D
	mesh.use_colors = true
	mesh.mesh = _unit_quad
	mesh.instance_count = _quads.size()
	for i in _quads.size():
		mesh.set_instance_transform_2d(i, _quads[i])
		mesh.set_instance_color(i, _cols[i])
	multimesh = mesh
