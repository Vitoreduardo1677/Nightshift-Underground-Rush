class_name CityBuilder
extends RefCounted
## Turns Data/world_nightcity.json into ground art, isometric buildings, street
## furniture and collision. Two passes: plan every block (so building shadows can be
## drawn under the street art), then create the nodes.

var data: Dictionary = {}
var ground: Node2D
var objects: Node2D
var physics_root: Node2D

var _collision_body: StaticBody2D
var _rng := RandomNumberGenerator.new()
var _plan: Array = []

func build(p_data: Dictionary, p_ground: Node2D, p_objects: Node2D, p_physics: Node2D) -> void:
	data = p_data
	ground = p_ground
	objects = p_objects
	physics_root = p_physics

	_collision_body = StaticBody2D.new()
	_collision_body.name = "CityCollision"
	physics_root.add_child(_collision_body)

	_plan.clear()
	for b in data.get("blocks", []):
		_plan_block(b)

	var painter := GroundPainter.new()
	painter.name = "GroundPainter"
	ground.add_child(painter)
	painter.setup(data, _shadow_polygons())

	for entry in _plan:
		_create_building(entry)

	_build_lamps()
	_build_trees()
	_build_perimeter()

func _plan_block(b: Dictionary) -> void:
	var rect := _rect_from(b)
	var style := str(b.get("style", "commercial"))
	if style == "plaza":
		_plan_plaza(rect)
		return

	_add_collision(rect)
	if style == "park":
		return
	if rect.size.x < 62.0 or rect.size.y < 62.0:
		var fp := rect.grow(-6.5)
		if fp.size.x > 6.0 and fp.size.y > 6.0:
			_plan_building(fp, style)
		return

	var inset := 6.5
	var inner := Rect2(rect.position + Vector2(inset, inset), rect.size - Vector2(inset * 2.0, inset * 2.0))
	var lot_w := inner.size.x * 0.5
	var lot_h := inner.size.y * 0.5
	for i in 2:
		for j in 2:
			var lot := Rect2(inner.position + Vector2(float(i) * lot_w, float(j) * lot_h), Vector2(lot_w, lot_h))
			_rng.seed = hash(Vector2i(lot.position * 10.0)) + 7717
			var pad := _rng.randf_range(1.8, 4.4)
			var fp2 := lot.grow(-pad)
			if fp2.size.x > 8.0 and fp2.size.y > 8.0:
				_plan_building(fp2, style)

func _plan_plaza(rect: Rect2) -> void:
	var garage := Rect2(rect.position.x + 10.0, rect.position.y + 6.0, rect.size.x - 20.0, 27.0)
	_plan_building(garage, "garage", 11.0)
	_add_collision(garage)
	for i in 3:
		_add_lamp(Vector2(rect.position.x + 20.0 + float(i) * 26.0, rect.end.y - 12.0))

func _plan_building(fp: Rect2, style: String, forced_height: float = 0.0) -> void:
	_rng.seed = hash(Vector2i(fp.position * 10.0)) + hash(style)
	var h := forced_height
	if h <= 0.0:
		match style:
			"residential":
				h = _rng.randf_range(7.0, 14.0)
			"industrial":
				h = _rng.randf_range(5.0, 11.0)
			"port":
				h = _rng.randf_range(8.0, 14.0)
			"downtown":
				h = _rng.randf_range(17.0, 30.0)
				if _rng.randf() < 0.3:
					h = _rng.randf_range(34.0, 44.0)
			_:
				h = _rng.randf_range(10.0, 20.0)
				if _rng.randf() < 0.14:
					h = _rng.randf_range(24.0, 32.0)
	_plan.append({"rect": fp, "style": style, "height": h, "seed": hash(Vector2i(fp.position * 10.0)) + 31})

func _shadow_polygons() -> Array:
	var out: Array = []
	for entry in _plan:
		var rect: Rect2 = entry["rect"]
		var off := DayLight.shadow_offset(float(entry["height"]))
		var pts := PackedVector2Array()
		for c in [rect.position, Vector2(rect.end.x, rect.position.y), rect.end, Vector2(rect.position.x, rect.end.y)]:
			pts.append(c)
			pts.append(c + off)
		out.append(Geometry2D.convex_hull(pts))
	return out

func _create_building(entry: Dictionary) -> void:
	var rect: Rect2 = entry["rect"]
	var style: String = entry["style"]
	var building := IsoBuilding.new()
	building.name = "Building_%d_%d" % [int(rect.position.x), int(rect.position.y)]
	objects.add_child(building)
	building.setup(rect, float(entry["height"]), style, int(entry["seed"]))
	if style == "commercial" or style == "garage" or style == "downtown":
		var c: Color = building.neon
		var alpha := DayLight.neon_pool_alpha()
		if alpha > 0.02:
			var pool := FxTextures.light_sprite(Color(c.r, c.g, c.b, alpha), 11.0)
			pool.scale.x *= 2.7
			pool.scale.y *= 1.15
			pool.position = Vector2(rect.end.x + 3.0, rect.end.y + 3.0)
			ground.add_child(pool)

func _build_lamps() -> void:
	var half := float(data.get("road_width", 22.0)) * 0.5
	var xs: Array = data.get("avenues_x", [])
	var ys: Array = data.get("avenues_y", [])
	for x in xs:
		for i in range(ys.size() - 1):
			var mid_y := (float(ys[i]) + float(ys[i + 1])) * 0.5
			_add_lamp(Vector2(float(x) - half - 2.8, mid_y))
			_add_lamp(Vector2(float(x) + half + 2.8, mid_y))
	for yy in ys:
		for i in range(xs.size() - 1):
			var mid_x := (float(xs[i]) + float(xs[i + 1])) * 0.5
			_add_lamp(Vector2(mid_x, float(yy) - half - 2.8))
			_add_lamp(Vector2(mid_x, float(yy) + half + 2.8))
	for x in xs:
		for y in ys:
			for sx in [-1.0, 1.0]:
				for sy in [-1.0, 1.0]:
					_add_lamp(Vector2(float(x) + sx * (half + 2.8), float(y) + sy * (half + 2.8)))

func _add_lamp(plan_position: Vector2) -> void:
	var pole := StreetPole.new()
	pole.name = "Lamp"
	objects.add_child(pole)
	pole.setup(plan_position, 8.5, Color("e8eef8"))
	var alpha := DayLight.lamp_pool_alpha()
	if alpha > 0.02:
		var pool := FxTextures.light_sprite(Color(0.86, 0.9, 1.0, alpha), 15.0)
		pool.position = plan_position
		ground.add_child(pool)

func _build_trees() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 4242
	var bounds := float(data.get("bounds", 180.0))
	var half := float(data.get("road_width", 22.0)) * 0.5
	for b in data.get("blocks", []):
		var style := str(b.get("style", ""))
		if style != "park" and style != "residential":
			continue
		var rect := _rect_from(b)
		var step := 13.0
		var x := rect.position.x + 5.0
		while x < rect.end.x - 4.0:
			if style == "park" or rng.randf() < 0.55:
				_add_tree(Vector2(x, rect.position.y + 4.0), rng)
				_add_tree(Vector2(x, rect.end.y - 4.0), rng)
			x += step
		var y := rect.position.y + 12.0
		while y < rect.end.y - 8.0:
			if style == "park" or rng.randf() < 0.5:
				_add_tree(Vector2(rect.position.x + 4.0, y), rng)
				_add_tree(Vector2(rect.end.x - 4.0, y), rng)
			y += step
	if bounds <= 0.0 or half <= 0.0:
		return

func _add_tree(plan_position: Vector2, rng: RandomNumberGenerator) -> void:
	var tree := StreetTree.new()
	tree.name = "Tree"
	objects.add_child(tree)
	var greens := [Color("4d7a45"), Color("47713f"), Color("5a8a4c"), Color("3f6a3d")]
	tree.setup(plan_position, rng.randf_range(5.5, 8.0), greens[rng.randi_range(0, greens.size() - 1)])

func _build_perimeter() -> void:
	var b := float(data.get("bounds", 180.0))
	_add_collision(Rect2(-b - 30.0, -b - 30.0, (b + 30.0) * 2.0, 30.0))
	_add_collision(Rect2(-b - 30.0, b, (b + 30.0) * 2.0, 30.0))
	_add_collision(Rect2(-b - 30.0, -b, 30.0, b * 2.0))
	_add_collision(Rect2(b, -b, 30.0, b * 2.0))

func _add_collision(rect: Rect2) -> void:
	var shape := RectangleShape2D.new()
	shape.size = rect.size
	var cs := CollisionShape2D.new()
	cs.shape = shape
	cs.position = rect.get_center()
	_collision_body.add_child(cs)

func _rect_from(b: Dictionary) -> Rect2:
	var a: Array = b.get("rect", [0, 0, 1, 1])
	return Rect2(float(a[0]), float(a[1]), float(a[2]), float(a[3]))
