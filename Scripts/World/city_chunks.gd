@tool
class_name CityChunks
extends Node2D
## Endless Night City. The map is a deterministic grid of 120 m cells: a cell is
## built from its coordinates alone, so driving back finds the same streets.
## Cells stream around the car with a per-frame budget and free everything when out
## of range, which keeps both memory and draw calls flat. A few cells carry special
## street features: roundabouts, canal bridges and jump ramps.

const PITCH := 120.0
const ROAD := 22.0
const CURVE_R := 45.0
const LOAD_RADIUS := 2
const KEEP_RADIUS := 2
const EDITOR_RADIUS := 1
const MAX_BUILDS_PER_FRAME := 2
const BUILD_BUDGET_USEC := 3500
## Lane radius used to drive around a roundabout island (island is 7 m, ring is 16 m).
const ROTARY_RING := 15.0

var ground: Node2D
var objects: Node2D
var physics_root: Node2D
var player: Node2D
var camera: Camera2D

var _body: StaticBody2D
var _chunks := {}
var _queue: Array = []
var _center := Vector2i(999999, 999999)
var _plan_inverse := Transform2D.IDENTITY
var _cull_timer := 0.0

func setup(p_ground: Node2D, p_objects: Node2D, p_physics: Node2D, spawn: Vector2) -> void:
	ground = p_ground
	objects = p_objects
	physics_root = p_physics
	_body = StaticBody2D.new()
	_body.name = "CityCollision"
	physics_root.add_child(_body)
	_plan_inverse = ground.get_global_transform().affine_inverse()
	_center = chunk_of(spawn)
	# A small ring exists before the first frame so the car never spawns in a void.
	var radius := EDITOR_RADIUS if Engine.is_editor_hint() else 1
	for dy in range(-radius, radius + 1):
		for dx in range(-radius, radius + 1):
			_create_chunk(_center + Vector2i(dx, dy))
	if not Engine.is_editor_hint():
		_refresh(_center)

func attach_player(p: Node2D) -> void:
	player = p

func attach_camera(c: Camera2D) -> void:
	camera = c

func loaded_count() -> int:
	return _chunks.size()

func _process(delta: float) -> void:
	if Engine.is_editor_hint():
		return
	if player == null or not is_instance_valid(player):
		return
	var lead := Vector2.ZERO
	var car := player as Vehicle
	if car != null:
		lead = car.velocity * 1.6
	var key := chunk_of(player.position + lead)
	if key != _center:
		_center = key
		_refresh(key)
	_drain()
	_unload_far()
	_cull_timer += delta
	if _cull_timer >= 0.2:
		_cull_timer = 0.0
		_cull_grounds()

## Plan-space helpers shared with the police AI, minimap, missions and car reset.
static func chunk_of(plan: Vector2) -> Vector2i:
	return Vector2i(int(floor(plan.x / PITCH)), int(floor(plan.y / PITCH)))

static func nearest_road(value: float) -> float:
	return roundf(value / PITCH) * PITCH

static func snap_to_road(p: Vector2) -> Vector2:
	var ax := nearest_road(p.x)
	var ay := nearest_road(p.y)
	if absf(p.x - ax) <= absf(p.y - ay):
		return Vector2(ax, p.y)
	return Vector2(p.x, ay)

static func hash01(key: Vector2i, salt: int) -> float:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(Vector3i(key.x, key.y, salt))
	return rng.randf()

## District style of a cell, also used by the minimap to colour its blocks.
static func style_for(key: Vector2i) -> String:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(Vector3i(key.x, key.y, 7717))
	return _style_from(key, rng)

## Human name of the neighbourhood, shown on the HUD as the car crosses blocks.
func district_name(key: Vector2i) -> String:
	match style_for(key):
		"residential":
			return "BAIRRO RESIDENCIAL"
		"commercial":
			return "DISTRITO COMERCIAL"
		"industrial":
			return "DISTRITO INDUSTRIAL"
		"port":
			return "AREA PORTUARIA"
		"downtown":
			return "CENTRO"
		"park":
			return "PARQUE"
		"plaza":
			return "PRACA"
		_:
			return "NIGHT CITY"

## Special street feature of a cell: none, rotary, bridge, ramp or curve.
static func feature_for(key: Vector2i) -> String:
	if absi(key.x) <= 2 and absi(key.y) <= 2:
		return "none"
	var n := hash01(key, 5150)
	if n < 0.06:
		return "rotary"
	if n < 0.13:
		return "bridge"
	if n < 0.21:
		return "ramp"
	if n < 0.33:
		return "curve"
	return "none"

## Rectangle loop along the avenues around a cell, used by traffic and patrols.
static func loop_route(center: Vector2i, half: int) -> Array:
	var h := maxi(half, 1)
	var x0 := float(center.x - h) * PITCH
	var x1 := float(center.x + h) * PITCH
	var y0 := float(center.y - h) * PITCH
	var y1 := float(center.y + h) * PITCH
	var out: Array = []
	var x := x0
	while x < x1:
		out.append(Vector2(x, y0))
		x += PITCH
	out.append(Vector2(x1, y0))
	var y := y0
	while y < y1:
		out.append(Vector2(x1, y))
		y += PITCH
	out.append(Vector2(x1, y1))
	x = x1
	while x > x0:
		out.append(Vector2(x, y1))
		x -= PITCH
	out.append(Vector2(x0, y1))
	y = y1
	while y > y0:
		out.append(Vector2(x0, y))
		y -= PITCH
	return _avoid_rotaries(out)

## A roundabout puts a solid island on the middle of the avenue, so a straight route
## through that intersection would ram it. Every rotary waypoint becomes an arc around
## the island, entered and left on the avenue the route already uses.
static func _avoid_rotaries(points: Array) -> Array:
	var n := points.size()
	if n < 3:
		return points
	var out: Array = []
	for i in n:
		var p: Vector2 = points[i]
		if feature_for(chunk_of(p)) != "rotary":
			out.append(p)
			continue
		var prev: Vector2 = points[(i - 1 + n) % n]
		var next: Vector2 = points[(i + 1) % n]
		for q in _rotary_arc(p, (p - prev).normalized(), (next - p).normalized()):
			if out.is_empty() or out[out.size() - 1].distance_to(q) > 1.0:
				out.append(q)
	return out

## Points on the lane ring: the arc starts before the island, sweeps the short way to
## the outgoing avenue and keeps every straight leg outside the island plus a car.
static func _rotary_arc(p: Vector2, dir_in: Vector2, dir_out: Vector2) -> Array:
	var a0 := (-dir_in).angle()
	var a1 := dir_out.angle()
	var sweep := wrapf(a1 - a0, -PI, PI)
	if absf(sweep) < 0.35:
		sweep = PI
	var steps := maxi(1, int(ceil(absf(sweep) / (PI * 0.5))))
	var pts: Array = []
	for k in steps + 1:
		var ang := a0 + sweep * float(k) / float(steps)
		pts.append(p + Vector2(cos(ang), sin(ang)) * ROTARY_RING)
	return pts

func _refresh(center: Vector2i) -> void:
	_queue.clear()
	for dy in range(-LOAD_RADIUS, LOAD_RADIUS + 1):
		for dx in range(-LOAD_RADIUS, LOAD_RADIUS + 1):
			var key := center + Vector2i(dx, dy)
			if not _chunks.has(key):
				_queue.append(key)
	# Nearest cells first, hand sorted: the queue is tiny and this never allocates.
	var ordered: Array = []
	while not _queue.is_empty():
		var best_i := 0
		var best_d := INF
		for i in _queue.size():
			var d := (Vector2(_queue[i]) - Vector2(center)).length_squared()
			if d < best_d:
				best_d = d
				best_i = i
		ordered.append(_queue[best_i])
		_queue.remove_at(best_i)
	_queue = ordered

func _drain() -> void:
	var start := Time.get_ticks_usec()
	var built := 0
	while not _queue.is_empty() and built < MAX_BUILDS_PER_FRAME:
		var key: Vector2i = _queue.pop_front()
		if not _chunks.has(key):
			_create_chunk(key)
			built += 1
		if Time.get_ticks_usec() - start > BUILD_BUDGET_USEC:
			break

func _unload_far() -> void:
	for key in _chunks.keys():
		var k: Vector2i = key
		if maxi(absi(k.x - _center.x), absi(k.y - _center.y)) > KEEP_RADIUS:
			_destroy_chunk(k)
			return

func _destroy_chunk(key: Vector2i) -> void:
	var entry: Dictionary = _chunks[key]
	for node in entry["nodes"]:
		if is_instance_valid(node):
			(node as Node).queue_free()
	for shape in entry["shapes"]:
		if is_instance_valid(shape):
			(shape as Node).queue_free()
	var cell: Node = entry["ground"]
	if is_instance_valid(cell):
		cell.queue_free()
	_chunks.erase(key)

## Only cells inside the camera view keep their ground canvas item active.
func _cull_grounds() -> void:
	if camera == null or not is_instance_valid(camera):
		return
	var span := get_viewport().get_visible_rect().size / camera.zoom
	var screen := Rect2(camera.position - span * 0.5, span)
	var corners := [screen.position, Vector2(screen.end.x, screen.position.y), screen.end, Vector2(screen.position.x, screen.end.y)]
	var lo := Vector2(INF, INF)
	var hi := Vector2(-INF, -INF)
	for corner in corners:
		var plan: Vector2 = _plan_inverse * (corner as Vector2)
		lo = Vector2(minf(lo.x, plan.x), minf(lo.y, plan.y))
		hi = Vector2(maxf(hi.x, plan.x), maxf(hi.y, plan.y))
	var area := Rect2(lo, hi - lo).grow(40.0)
	for key in _chunks.keys():
		var k: Vector2i = key
		var cell: Node = (_chunks[key] as Dictionary)["ground"]
		if is_instance_valid(cell):
			(cell as Node2D).visible = area.intersects(Rect2(Vector2(k) * PITCH, Vector2(PITCH, PITCH)))

func _create_chunk(key: Vector2i) -> void:
	var origin := Vector2(key) * PITCH
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(Vector3i(key.x, key.y, 991))
	var style := style_for(key)
	var feature := feature_for(key)
	var entry := {"ground": null, "nodes": [], "shapes": [], "origin": origin}

	var plans: Array = []
	if feature == "curve":
		plans = _plan_curve_buildings(origin, style, rng)
	elif feature != "bridge":
		plans = _plan_buildings(origin, style, rng)
	var shadows: Array = []
	for plan in plans:
		var rect: Rect2 = plan["rect"]
		var off := DayLight.shadow_offset(float(plan["height"]))
		shadows.append({"rect": Rect2(rect.position - origin, rect.size), "offset": off})

	var cell := ChunkGround.new()
	cell.name = "Cell_%d_%d" % [key.x, key.y]
	cell.position = origin
	cell.z_index = 0
	cell.setup(style, rng.randi(), PITCH, ROAD, shadows, feature)
	ground.add_child(cell)
	entry["ground"] = cell

	_add_feature(key, origin, feature, entry)

	for plan in plans:
		var rect2: Rect2 = plan["rect"]
		var building := IsoBuilding.new()
		building.name = "B_%d_%d" % [int(rect2.position.x), int(rect2.position.y)]
		objects.add_child(building)
		building.setup(rect2, float(plan["height"]), str(plan["style"]), int(plan["seed"]))
		entry["nodes"].append(building)
		_add_box_collision(rect2, entry)
		var bstyle := str(plan["style"])
		if bstyle == "commercial" or bstyle == "garage" or bstyle == "downtown":
			var alpha := DayLight.neon_pool_alpha()
			if alpha > 0.02:
				var neon: Color = building.neon
				var pool := FxTextures.light_sprite(Color(neon.r, neon.g, neon.b, alpha), 11.0)
				pool.scale.x *= 2.7
				pool.scale.y *= 1.15
				pool.position = Vector2(rect2.end.x + 3.0, rect2.end.y + 3.0) - origin
				cell.add_child(pool)

	if feature == "curve":
		_add_lamp(origin + Vector2(PITCH * 0.5, 14.0), entry)
		_add_lamp(origin + Vector2(14.0, PITCH * 0.5), entry)
	elif feature != "bridge":
		_add_furniture(origin, style, rng, entry)
	_chunks[key] = entry

func _add_feature(_key: Vector2i, origin: Vector2, feature: String, entry: Dictionary) -> void:
	match feature:
		"rotary":
			var mark := GroundFeature.new()
			mark.name = "Rotary"
			ground.add_child(mark)
			mark.setup_rotary(origin, 16.0)
			entry["nodes"].append(mark)
			# A ilha central e solida: o carro contorna a rotatoria pela pista.
			_add_circle_collision(origin, 7.0, entry)
		"bridge":
			var half := ROAD * 0.5
			var water_top := Rect2(origin + Vector2(half, half), Vector2(PITCH - ROAD, PITCH * 0.5 - half - half))
			var water_bottom := Rect2(origin + Vector2(half, PITCH * 0.5 + half), Vector2(PITCH - ROAD, PITCH * 0.5 - half - half))
			_add_box_collision(water_top, entry)
			_add_box_collision(water_bottom, entry)
			_add_lamp(origin + Vector2(half + 1.2, PITCH * 0.5 - ROAD * 0.5 - 3.0), entry)
			_add_lamp(origin + Vector2(PITCH - half - 1.2, PITCH * 0.5 + ROAD * 0.5 + 3.0), entry)
		"ramp":
			# The whole avenue is the ramp, so both lanes launch instead of only one.
			var pad := Rect2(-ROAD * 0.5 + 1.0, 44.0, ROAD - 2.0, 34.0)
			var mark2 := GroundFeature.new()
			mark2.name = "Ramp"
			ground.add_child(mark2)
			mark2.setup_ramp(origin, pad)
			entry["nodes"].append(mark2)
			_add_ramp_area(Rect2(origin + pad.position, pad.size), entry)
		"curve":
			var bend := GroundFeature.new()
			bend.name = "Curve"
			ground.add_child(bend)
			bend.setup_curve(origin, Vector2(CURVE_R + ROAD * 0.5, CURVE_R + ROAD * 0.5), CURVE_R, ROAD)
			entry["nodes"].append(bend)

func _add_ramp_area(rect: Rect2, entry: Dictionary) -> void:
	var area := Area2D.new()
	area.name = "RampTrigger"
	area.collision_layer = 0
	area.collision_mask = 2
	var shape := RectangleShape2D.new()
	shape.size = rect.size
	var cs := CollisionShape2D.new()
	cs.shape = shape
	cs.position = rect.get_center()
	area.add_child(cs)
	physics_root.add_child(area)
	area.body_entered.connect(func(body):
		if body is Vehicle:
			(body as Vehicle).hit_ramp())
	entry["nodes"].append(area)

func _add_furniture(origin: Vector2, style: String, rng: RandomNumberGenerator, entry: Dictionary) -> void:
	var half := ROAD * 0.5
	var edge := half + 2.8
	_add_lamp(origin + Vector2(edge, edge), entry)
	_add_lamp(origin + Vector2(PITCH - edge, PITCH - edge), entry)
	if style == "park":
		for i in 3:
			for j in 3:
				var spot := origin + Vector2(28.0 + float(i) * 32.0 + rng.randf_range(-4.0, 4.0), 28.0 + float(j) * 32.0 + rng.randf_range(-4.0, 4.0))
				_add_tree(spot, rng, entry)
	elif style == "residential":
		_add_tree(origin + Vector2(17.0, 17.0), rng, entry)
		_add_tree(origin + Vector2(PITCH - 17.0, PITCH - 19.0), rng, entry)

func _add_lamp(plan_position: Vector2, entry: Dictionary) -> void:
	var pole := StreetPole.new()
	pole.name = "Lamp"
	objects.add_child(pole)
	pole.setup(plan_position, 8.5, Color("e8eef8"))
	entry["nodes"].append(pole)
	_add_circle_collision(plan_position, 0.5, entry)
	var alpha := DayLight.lamp_pool_alpha()
	if alpha > 0.02:
		var pool := FxTextures.light_sprite(Color(0.86, 0.9, 1.0, alpha), 15.0)
		pool.position = plan_position - Vector2(entry["origin"])
		(entry["ground"] as Node2D).add_child(pool)

func _add_tree(plan_position: Vector2, rng: RandomNumberGenerator, entry: Dictionary) -> void:
	var tree := StreetTree.new()
	tree.name = "Tree"
	objects.add_child(tree)
	var greens := [Color("4d7a45"), Color("47713f"), Color("5a8a4c"), Color("3f6a3d")]
	tree.setup(plan_position, rng.randf_range(5.5, 8.0), greens[rng.randi_range(0, greens.size() - 1)])
	entry["nodes"].append(tree)
	_add_circle_collision(plan_position, 0.9, entry)

static func _style_from(key: Vector2i, rng: RandomNumberGenerator) -> String:
	var dist := Vector2(key).length()
	var n := rng.randf()
	var n2 := rng.randf()
	if key.y >= 4:
		return "port" if n < 0.62 else "industrial"
	if key.y <= -4:
		return "industrial" if n < 0.7 else "residential"
	if dist < 2.2:
		if n < 0.04:
			return "plaza"
		if n < 0.10:
			return "park"
		return "downtown" if n2 < 0.5 else "commercial"
	if dist < 4.5:
		if n < 0.06:
			return "park"
		if n < 0.09:
			return "plaza"
		if n2 < 0.42:
			return "commercial"
		if n2 < 0.72:
			return "residential"
		return "downtown"
	if n < 0.12:
		return "park"
	if n2 < 0.3:
		return "industrial"
	return "residential"

func _plan_buildings(origin: Vector2, style: String, rng: RandomNumberGenerator) -> Array:
	var out: Array = []
	var half := ROAD * 0.5
	var block := Rect2(origin + Vector2(half, half), Vector2(PITCH - ROAD, PITCH - ROAD))
	if style == "park":
		return out
	if style == "plaza":
		var garage := Rect2(block.position.x + 10.0, block.position.y + 6.0, block.size.x - 20.0, 27.0)
		out.append(_make_building(garage, "garage", 11.0))
		return out
	var inner := block.grow(-6.5)
	var lot_w := inner.size.x * 0.5
	var lot_h := inner.size.y * 0.5
	for i in 2:
		for j in 2:
			var lot := Rect2(inner.position + Vector2(float(i) * lot_w, float(j) * lot_h), Vector2(lot_w, lot_h))
			var pad := rng.randf_range(1.8, 4.4)
			var fp := lot.grow(-pad)
			if fp.size.x > 8.0 and fp.size.y > 8.0:
				out.append(_make_building(fp, style, _height_for(style, rng)))
	return out

## A curve cell gives up its south-west corner to a round boulevard, so the three
## lots that survive sit in the other corners of the block.
func _plan_curve_buildings(origin: Vector2, style: String, rng: RandomNumberGenerator) -> Array:
	var out: Array = []
	var lots := [
		Rect2(66.0, 66.0, 34.0, 34.0),
		Rect2(66.0, 18.0, 34.0, 24.0),
		Rect2(18.0, 66.0, 24.0, 34.0),
	]
	for lot in lots:
		var base: Rect2 = lot
		var pad := rng.randf_range(0.5, 3.2)
		var rect := Rect2(origin + base.position + Vector2(pad, pad), base.size - Vector2(pad, pad) * 2.0)
		out.append(_make_building(rect, style, _height_for(style, rng) * 0.85))
	return out

func _make_building(rect: Rect2, style: String, height: float) -> Dictionary:
	return {"rect": rect, "style": style, "height": height, "seed": hash(Vector2i(rect.position * 10.0)) + 31}

func _height_for(style: String, rng: RandomNumberGenerator) -> float:
	match style:
		"residential":
			return rng.randf_range(7.0, 14.0)
		"industrial":
			return rng.randf_range(5.0, 11.0)
		"port":
			return rng.randf_range(8.0, 14.0)
		"downtown":
			if rng.randf() < 0.3:
				return rng.randf_range(34.0, 44.0)
			return rng.randf_range(17.0, 30.0)
		_:
			if rng.randf() < 0.14:
				return rng.randf_range(24.0, 32.0)
			return rng.randf_range(10.0, 20.0)

func _add_box_collision(rect: Rect2, entry: Dictionary) -> void:
	var shape := RectangleShape2D.new()
	shape.size = rect.size
	var cs := CollisionShape2D.new()
	cs.shape = shape
	cs.position = rect.get_center()
	_body.add_child(cs)
	entry["shapes"].append(cs)

func _add_circle_collision(centre: Vector2, radius: float, entry: Dictionary) -> void:
	var shape := CircleShape2D.new()
	shape.radius = radius
	var cs := CollisionShape2D.new()
	cs.shape = shape
	cs.position = centre
	_body.add_child(cs)
	entry["shapes"].append(cs)
