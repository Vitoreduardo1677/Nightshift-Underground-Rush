class_name Minimap
extends Control
## Compact top-right city map: streets, water, player heading, race and mission
## markers and police units. Drawn from the same plan data the city builder uses.

const CITY_DATA := "res://Data/world_nightcity.json"
const INK := Color("f4f6f8")

var player: Vehicle
var races: RaceManager
var missions: MissionManager
var police: PoliceManager

var _size := Vector2(176, 176)
var _origin := Vector2.ZERO
var _bounds := 420.0
var _x_roads: Array = []
var _y_roads: Array = []
var _road_width := 22.0
var _water := Rect2()

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_load_city()
	move_to_front()

func _load_city() -> void:
	if not FileAccess.file_exists(CITY_DATA):
		return
	var f := FileAccess.open(CITY_DATA, FileAccess.READ)
	if f == null:
		return
	var parsed = JSON.parse_string(f.get_as_text())
	f.close()
	if typeof(parsed) != TYPE_DICTIONARY:
		return
	var d: Dictionary = parsed
	_bounds = float(d.get("bounds", 420.0))
	_road_width = float(d.get("road_width", 22.0))
	_x_roads = d.get("avenues_x", [])
	_y_roads = d.get("avenues_y", [])
	var w: Dictionary = d.get("water", {})
	var r: Array = w.get("rect", [])
	if r.size() == 4:
		_water = Rect2(float(r[0]), float(r[1]), float(r[2]), float(r[3]))

func _process(_delta: float) -> void:
	queue_redraw()

func _draw() -> void:
	var vs := get_viewport_rect().size
	_origin = Vector2(vs.x - _size.x - 30.0, 58.0)
	draw_rect(Rect2(_origin - Vector2(4, 4), _size + Vector2(8, 8)), Color(0.03, 0.05, 0.08, 0.62))
	draw_rect(Rect2(_origin, _size), Color(0.10, 0.11, 0.13, 0.92))

	if _water.has_area():
		var world_bounds := Rect2(-_bounds, -_bounds, _bounds * 2.0, _bounds * 2.0)
		var clipped := _water.intersection(world_bounds)
		if clipped.has_area():
			draw_rect(Rect2(_to_map(clipped.position), clipped.size * _scale()), Color("1d3d5c"))

	for x in _x_roads:
		var px := _to_map(Vector2(float(x), 0.0)).x
		draw_line(Vector2(px, _origin.y), Vector2(px, _origin.y + _size.y), Color(0.34, 0.36, 0.39), maxf(2.0, _road_width * _scale()))
	for y in _y_roads:
		var py := _to_map(Vector2(0.0, float(y))).y
		draw_line(Vector2(_origin.x, py), Vector2(_origin.x + _size.x, py), Color(0.34, 0.36, 0.39), maxf(2.0, _road_width * _scale()))

	if races != null and races.has_method("map_route"):
		var route: Array = races.map_route()
		if route.size() > 1:
			var pts := PackedVector2Array()
			for p in route:
				pts.append(_to_map(p))
			var tint: Color = races.route_tint() if races.has_method("route_tint") else Color.WHITE
			draw_polyline(pts, Color(tint.r, tint.g, tint.b, 0.85), 2.4, true)

	if races != null and races.has_method("map_points"):
		for item in races.map_points():
			var e: Dictionary = item
			_circle(_to_map(e["pos"]), 3.0 if not bool(e.get("target", false)) else 4.5, Color(e["color"]))
	if missions != null and missions.has_method("map_points"):
		for item2 in missions.map_points():
			var e2: Dictionary = item2
			var c := Color(e2["color"])
			c.a = 0.35 if bool(e2.get("done", false)) else 1.0
			_diamond(_to_map(e2["pos"]), 4.2, c)
	if police != null and police.has_method("map_points"):
		for item3 in police.map_points():
			var e3: Dictionary = item3
			_circle(_to_map(e3["pos"]), 2.6, Color("ff3355") if bool(e3.get("pursuit", false)) else Color("5b8cff"))

	if player != null and is_instance_valid(player):
		var c2 := _to_map(player.position)
		var fwd := Vector2.RIGHT.rotated(player.rotation)
		var perp := fwd.orthogonal()
		var tri := PackedVector2Array([c2 + fwd * 6.5, c2 - fwd * 3.5 + perp * 4.0, c2 - fwd * 3.5 - perp * 4.0])
		draw_colored_polygon(tri, Color("ffffff"))
		draw_polyline(PackedVector2Array([tri[0], tri[1], tri[2], tri[0]]), Color(0.1, 0.1, 0.12, 0.9), 1.0, true)

	draw_rect(Rect2(_origin, _size), Color(1, 1, 1, 0.18), false, 1.0)
	draw_string(ThemeDB.fallback_font, _origin + Vector2(6, 13), "N", HORIZONTAL_ALIGNMENT_LEFT, -1, 11, Color(1, 1, 1, 0.45))

func _scale() -> float:
	return _size.x / (_bounds * 2.0)

func _to_map(p: Vector2) -> Vector2:
	return _origin + Vector2((p.x + _bounds) / (_bounds * 2.0), (p.y + _bounds) / (_bounds * 2.0)) * _size

func _circle(c: Vector2, r: float, color: Color) -> void:
	var pts := PackedVector2Array()
	for i in 14:
		var a := TAU * float(i) / 14.0
		pts.append(c + Vector2(cos(a) * r, sin(a) * r))
	draw_colored_polygon(pts, color)

func _diamond(c: Vector2, r: float, color: Color) -> void:
	draw_colored_polygon(PackedVector2Array([c + Vector2(0, -r), c + Vector2(r, 0), c + Vector2(0, r), c + Vector2(-r, 0)]), color)
