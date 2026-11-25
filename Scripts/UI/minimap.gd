class_name Minimap
extends Control
## Radar-style map centred on the car: district blocks, canals, curved avenues,
## ramps, mission markers and the street route of the active job.

const REDRAW_INTERVAL := 0.05
const RANGE := 300.0
const PITCH := 120.0
const ROAD := 22.0
const CURVE_R := 45.0

const PANEL_BG := Color(0.035, 0.045, 0.062, 0.93)
const HEADER_BG := Color(0.07, 0.085, 0.115, 0.96)
const ROAD_COL := Color(0.29, 0.32, 0.37)
const INK := Color("eef3ff")
const DIM := Color("93a0b5")
const WATER := Color("1b3a50")
const RAMP := Color("ffb01a")

var player: Vehicle
var races: RaceManager
var missions: MissionManager
var police: PoliceManager

var _size := Vector2(200.0, 238.0)
var _map_rect := Rect2(7.0, 32.0, 186.0, 186.0)
var _origin := Vector2(-400.0, -400.0)
var _clock := 0.0
var _px := 0.31
var _blocks: MultiMesh
var _marks: MultiMesh
var _font: Font
var _cells := {}

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_font = ThemeDB.fallback_font
	var quad := QuadMesh.new()
	quad.size = Vector2(1.0, 1.0)
	_blocks = MultiMesh.new()
	_blocks.transform_format = MultiMesh.TRANSFORM_2D
	_blocks.use_colors = true
	_blocks.mesh = quad
	_marks = MultiMesh.new()
	_marks.transform_format = MultiMesh.TRANSFORM_2D
	_marks.use_colors = true
	_marks.mesh = quad
	move_to_front()

func _process(delta: float) -> void:
	var vs := get_viewport_rect().size
	var want := Vector2(vs.x - _size.x - 26.0, 54.0)
	if want != _origin:
		_origin = want
		_clock = REDRAW_INTERVAL
	_clock += delta
	if _clock < REDRAW_INTERVAL:
		return
	_clock = 0.0
	queue_redraw()

func _draw() -> void:
	var ci := get_canvas_item()
	RenderingServer.canvas_item_set_custom_rect(ci, true, Rect2(_origin, _size))
	RenderingServer.canvas_item_set_clip(ci, true)

	draw_rect(Rect2(_origin + Vector2(0, 3), _size), Color(0, 0, 0, 0.38))
	draw_rect(Rect2(_origin, _size), PANEL_BG)
	draw_rect(Rect2(_origin, Vector2(_size.x, 26.0)), HEADER_BG)
	draw_rect(Rect2(_origin + Vector2(0, 26), Vector2(_size.x, 1.0)), Color(1, 1, 1, 0.10))
	draw_rect(_map_area(), Color(0.02, 0.03, 0.045, 1.0))

	var center := Vector2.ZERO
	if player != null and is_instance_valid(player):
		center = player.position
	_px = _map_rect.size.x / (RANGE * 2.0)

	_cells_in(center)
	_draw_blocks(center)
	_draw_roads(center)
	_draw_features(center)
	_draw_route(center)
	_draw_race_route(center)
	_draw_marks(center)
	_draw_player()

	draw_rect(Rect2(_origin, _size), Color(1, 1, 1, 0.16), false, 1.0)
	draw_rect(Rect2(_origin + Vector2(2, 2), _size - Vector2(4, 4)), Color(1, 1, 1, 0.05), false, 1.0)
	_draw_header()
	_draw_footer()

func _map_area() -> Rect2:
	return Rect2(_origin + _map_rect.position, _map_rect.size)

func _draw_header() -> void:
	var pos := _origin + Vector2(9.0, 18.0)
	draw_string(_font, pos, "RADAR", HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Color(0.74, 0.81, 0.94, 0.95))
	var north := _origin + Vector2(_size.x - 22.0, 13.0)
	draw_colored_polygon(PackedVector2Array([north + Vector2(0, -5), north + Vector2(4.6, 4), north + Vector2(-4.6, 4)]), Color(1, 1, 1, 0.55))
	draw_string(_font, _origin + Vector2(_size.x - 42.0, 18.0), "N", HORIZONTAL_ALIGNMENT_LEFT, -1, 11, DIM)
	draw_string(_font, _origin + Vector2(74.0, 18.0), "MISSOES", HORIZONTAL_ALIGNMENT_LEFT, -1, 10, Color(0.55, 0.62, 0.74, 0.75))

func _draw_footer() -> void:
	var bar := Rect2(_origin + Vector2(0, _size.y - 20.0), Vector2(_size.x, 20.0))
	draw_rect(bar, HEADER_BG)
	var text := ""
	var tint := DIM
	if missions != null and is_instance_valid(missions) and missions.active != null:
		var m: Mission = missions.active
		text = "%s   %d M" % [m.label(), int(player.position.distance_to(m.target_position))] if player != null else m.label()
		tint = m.color
	elif races != null and is_instance_valid(races) and races.is_busy():
		text = "CORRIDA EM ANDAMENTO"
		tint = Color("ffd166")
	else:
		var near := _nearest_mission()
		text = "PROCURE UM MARCADOR" if near == null else "%s  %d M" % [near.label(), int(player.position.distance_to(near.target_position))]
	draw_string(_font, bar.position + Vector2(9.0, 14.0), text, HORIZONTAL_ALIGNMENT_LEFT, -1, 11, tint)

func _nearest_mission() -> Mission:
	if missions == null or not is_instance_valid(missions) or player == null:
		return null
	var best: Mission = null
	var best_d := RANGE
	for item in missions.missions:
		var m := item as Mission
		if m == null:
			continue
		var d := player.position.distance_to(m.start_position)
		if d < best_d:
			best_d = d
			best = m
	return best

func _cells_in(center: Vector2) -> void:
	_cells.clear()
	var first := CityChunks.chunk_of(center - Vector2(RANGE, RANGE))
	var last := CityChunks.chunk_of(center + Vector2(RANGE, RANGE))
	for cy in range(first.y, last.y + 1):
		for cx in range(first.x, last.x + 1):
			var key := Vector2i(cx, cy)
			var feature := CityChunks.feature_for(key)
			var color := WATER if feature == "bridge" else _style_color(CityChunks.style_for(key))
			_cells[key] = {"feature": feature, "color": color}

func _style_color(style: String) -> Color:
	match style:
		"park":
			return Color("24463a")
		"plaza":
			return Color("343841")
		"port":
			return Color("22384a")
		"industrial":
			return Color("292d33")
		"downtown":
			return Color("363146")
		"commercial":
			return Color("302e3d")
	return Color("262b35")

func _draw_blocks(center: Vector2) -> void:
	_blocks.instance_count = _cells.size()
	var slot := 0
	var side := (PITCH - ROAD) * _px
	for key in _cells.keys():
		var k: Vector2i = key
		var cell: Dictionary = _cells[key]
		var origin := Vector2(k) * PITCH + Vector2(ROAD, ROAD) * 0.5
		var mid := _to_map(origin + Vector2(PITCH - ROAD, PITCH - ROAD) * 0.5, center)
		_blocks.set_instance_transform_2d(slot, Transform2D(Vector2(side, 0.0), Vector2(0.0, side), mid))
		_blocks.set_instance_color(slot, cell["color"])
		slot += 1
	draw_multimesh(_blocks, null)

func _draw_roads(center: Vector2) -> void:
	var area := _map_area()
	var gx := ceilf((center.x - RANGE) / PITCH) * PITCH
	var vertices := PackedVector2Array()
	while gx <= center.x + RANGE:
		var px := _to_map(Vector2(gx, center.y), center).x
		vertices.append(Vector2(px, area.position.y))
		vertices.append(Vector2(px, area.end.y))
		gx += PITCH
	var gy := ceilf((center.y - RANGE) / PITCH) * PITCH
	while gy <= center.y + RANGE:
		var py := _to_map(Vector2(center.x, gy), center).y
		vertices.append(Vector2(area.position.x, py))
		vertices.append(Vector2(area.end.x, py))
		gy += PITCH
	draw_multiline(vertices, ROAD_COL, maxf(2.0, ROAD * _px), true)

func _draw_features(center: Vector2) -> void:
	for key in _cells.keys():
		var k: Vector2i = key
		var feature := str(_cells[key]["feature"])
		if feature == "none":
			continue
		var origin := Vector2(k) * PITCH
		match feature:
			"bridge":
				var deck := Rect2(_to_map(origin + Vector2(0.0, PITCH * 0.5 - ROAD * 0.5), center), Vector2(PITCH, ROAD) * _px)
				draw_rect(deck, ROAD_COL)
			"rotary":
				var c := _to_map(origin, center)
				draw_circle(c, 15.0 * _px, Color(0.36, 0.38, 0.42))
				draw_circle(c, 6.5 * _px, Color(0.55, 0.56, 0.52))
			"ramp":
				var p := _to_map(origin + Vector2(ROAD * 0.5, PITCH * 0.5), center)
				draw_colored_polygon(PackedVector2Array([p + Vector2(0, -4.2), p + Vector2(3.8, 3.2), p + Vector2(-3.8, 3.2)]), RAMP)
			"curve":
				var c2 := _to_map(origin + Vector2(CURVE_R + ROAD * 0.5, CURVE_R + ROAD * 0.5), center)
				draw_arc(c2, CURVE_R * _px, PI, PI * 1.5, 14, ROAD_COL, maxf(2.0, ROAD * _px), true)
				draw_arc(c2, CURVE_R * _px, PI, PI * 1.5, 14, Color(1, 1, 1, 0.22), 1.0, true)

func _draw_route(center: Vector2) -> void:
	if missions == null or not is_instance_valid(missions) or not missions.has_method("map_route"):
		return
	var route: Array = missions.map_route()
	if route.size() < 2:
		return
	var tint: Color = missions.route_tint()
	var pts := PackedVector2Array()
	for p in route:
		pts.append(_to_map(p, center))
	draw_polyline(pts, Color(tint.r, tint.g, tint.b, 0.16), 8.0, true)
	var dashes := PackedVector2Array()
	for i in range(1, pts.size()):
		_dash_segment(pts[i - 1], pts[i], dashes)
	draw_multiline(dashes, Color(tint.r, tint.g, tint.b, 0.95), 2.2, true)

func _draw_race_route(center: Vector2) -> void:
	if races == null or not is_instance_valid(races) or not races.has_method("map_route"):
		return
	var route: Array = races.map_route()
	if route.size() < 2:
		return
	var pts := PackedVector2Array()
	for p in route:
		pts.append(_to_map(p, center))
	var tint: Color = races.route_tint() if races.has_method("route_tint") else Color.WHITE
	draw_polyline(pts, Color(tint.r, tint.g, tint.b, 0.55), 2.0, true)

func _dash_segment(a: Vector2, b: Vector2, out: PackedVector2Array) -> void:
	var seg := a.distance_to(b)
	if seg < 0.5:
		return
	var dir := (b - a) / seg
	var d := 0.0
	while d < seg:
		var e := minf(d + 5.0, seg)
		out.append(a + dir * d)
		out.append(a + dir * e)
		d += 9.0

func _draw_marks(center: Vector2) -> void:
	var transforms: Array = []
	var colors: Array = []
	var area := _map_area()
	if missions != null and is_instance_valid(missions) and missions.has_method("map_points"):
		for item in missions.map_points():
			var e: Dictionary = item
			var p := _to_map(e["pos"], center)
			if not area.has_point(p):
				continue
			var c := Color(e["color"])
			var target := bool(e.get("target", false))
			c.a = 0.30 if bool(e.get("done", false)) else 1.0
			var s := 8.6 if target else 7.0
			transforms.append(Transform2D(PI * 0.25, Vector2(s, s), 0.0, p))
			colors.append(c)
	if races != null and is_instance_valid(races) and races.has_method("map_points"):
		for item2 in races.map_points():
			var e2: Dictionary = item2
			var p2 := _to_map(e2["pos"], center)
			if not area.has_point(p2):
				continue
			var s2 := 9.0 if bool(e2.get("target", false)) else 6.4
			transforms.append(Transform2D(0.0, Vector2(s2, s2), 0.0, p2))
			colors.append(Color(e2["color"]))
	if police != null and is_instance_valid(police) and police.has_method("map_points"):
		for item3 in police.map_points():
			var e3: Dictionary = item3
			var p3 := _to_map(e3["pos"], center)
			if not area.has_point(p3):
				continue
			var col := Color("ff3355") if bool(e3.get("pursuit", false)) else Color("5b8cff")
			transforms.append(Transform2D(0.0, Vector2(4.6, 4.6), 0.0, p3))
			colors.append(col)
	_marks.instance_count = transforms.size()
	for i in transforms.size():
		_marks.set_instance_transform_2d(i, transforms[i])
		_marks.set_instance_color(i, colors[i])
	if transforms.size() > 0:
		draw_multimesh(_marks, null)
	if missions != null and is_instance_valid(missions) and missions.active != null:
		var target_pos := _to_map(missions.active.target_position, center)
		if area.has_point(target_pos):
			var pulse := 0.5 + 0.5 * absf(sin(Time.get_ticks_msec() / 260.0))
			draw_arc(target_pos, 8.0 + 5.0 * pulse, 0.0, TAU, 22, Color(1, 1, 1, 0.35 + 0.35 * pulse), 1.4, true)

func _draw_player() -> void:
	if player == null or not is_instance_valid(player):
		return
	var c := _origin + _map_rect.get_center()
	var fwd := Vector2.RIGHT.rotated(player.rotation)
	var perp := fwd.orthogonal()
	draw_circle(c, 10.0, Color(0.55, 0.85, 1.0, 0.12))
	var tri := PackedVector2Array([c + fwd * 8.0, c - fwd * 4.6 + perp * 4.4, c - fwd * 4.6 - perp * 4.4])
	draw_colored_polygon(tri, Color("ffffff"))
	draw_polyline(PackedVector2Array([tri[0], tri[1], tri[2], tri[0]]), Color(0.08, 0.1, 0.14, 0.9), 1.2, true)

func _to_map(p: Vector2, center: Vector2) -> Vector2:
	return _origin + _map_rect.position + ((p - center) / (RANGE * 2.0) + Vector2(0.5, 0.5)) * _map_rect.size
