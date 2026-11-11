@tool
class_name GroundPainter
extends Node2D
## Paints roads, sidewalks, markings, crosswalks and puddles in plan coordinates.
## It lives inside the isometric ground layer, so everything lands on the street plane.

const ASPHALT := Color("191d25")
const SIDEWALK := Color("121419")
const CONCRETE := Color("1b1f27")
const CURB := Color("39414f")
const LINE := Color("8f98a8")
const LINE_DIM := Color("5f6675")
const PLAZA_LINE := Color("3c4354")

var data: Dictionary = {}
var _plazas: Array = []

func setup(p_data: Dictionary) -> void:
	data = p_data
	for b in data.get("blocks", []):
		if str(b.get("style", "")) == "plaza":
			_plazas.append(_rect_from(b))
	queue_redraw()

func _draw() -> void:
	var bounds := float(data.get("bounds", 180.0))
	var road_w := float(data.get("road_width", 22.0))
	var half := road_w * 0.5
	var xs: Array = data.get("avenues_x", [])
	var ys: Array = data.get("avenues_y", [])

	draw_rect(Rect2(-bounds - 90.0, -bounds - 90.0, (bounds + 90.0) * 2.0, (bounds + 90.0) * 2.0), Color("08090d"))

	for b in data.get("blocks", []):
		var r := _rect_from(b)
		var style := str(b.get("style", ""))
		draw_rect(r, CONCRETE if style == "plaza" else SIDEWALK)

	for x in xs:
		draw_rect(Rect2(float(x) - half, -bounds, road_w, bounds * 2.0), ASPHALT)
	for y in ys:
		draw_rect(Rect2(-bounds, float(y) - half, bounds * 2.0, road_w), ASPHALT)

	# curbs just outside the asphalt
	for x in xs:
		var fx := float(x)
		draw_rect(Rect2(fx - half - 0.7, -bounds, 0.7, bounds * 2.0), CURB)
		draw_rect(Rect2(fx + half, -bounds, 0.7, bounds * 2.0), CURB)
	for y in ys:
		var fy := float(y)
		draw_rect(Rect2(-bounds, fy - half - 0.7, bounds * 2.0, 0.7), CURB)
		draw_rect(Rect2(-bounds, fy + half, bounds * 2.0, 0.7), CURB)

	# edge lines and centre dashes, skipping intersections
	var skip_y: Array = []
	for y in ys:
		skip_y.append(float(y))
	var skip_x: Array = []
	for x in xs:
		skip_x.append(float(x))
	for x in xs:
		var fx2 := float(x)
		draw_rect(Rect2(fx2 - half + 1.4, -bounds, 0.28, bounds * 2.0), Color(1, 1, 1, 0.12))
		draw_rect(Rect2(fx2 + half - 1.7, -bounds, 0.28, bounds * 2.0), Color(1, 1, 1, 0.12))
		_dashes(true, fx2, -bounds + 4.0, bounds - 4.0, skip_y, half)
	for y in ys:
		var fy2 := float(y)
		draw_rect(Rect2(-bounds, fy2 - half + 1.4, bounds * 2.0, 0.28), Color(1, 1, 1, 0.12))
		draw_rect(Rect2(-bounds, fy2 + half - 1.7, bounds * 2.0, 0.28), Color(1, 1, 1, 0.12))
		_dashes(false, fy2, -bounds + 4.0, bounds - 4.0, skip_x, half)

	for x in xs:
		for y in ys:
			_crosswalks(float(x), float(y), half)

	_plaza_floor()
	_puddles(bounds, road_w, xs, ys)

func _dashes(vertical: bool, line_pos: float, from_pos: float, to_pos: float, skip: Array, half: float) -> void:
	var p := from_pos
	while p < to_pos:
		var blocked := false
		for c in skip:
			if absf(p - float(c)) < half + 2.5:
				blocked = true
				break
		if not blocked:
			if vertical:
				draw_rect(Rect2(line_pos - 0.16, p, 0.32, 4.4), Color(1, 1, 1, 0.22))
			else:
				draw_rect(Rect2(p, line_pos - 0.16, 4.4, 0.32), Color(1, 1, 1, 0.22))
		p += 9.0

func _crosswalks(cx: float, cy: float, half: float) -> void:
	var span := half - 2.0
	var mouth := half + 3.2
	for i in 5:
		var off := -span + float(i) * (span * 2.0 / 4.0)
		draw_rect(Rect2(cx + off - 0.8, cy - mouth - 3.6, 1.6, 3.6), Color(0.85, 0.88, 0.95, 0.26))
		draw_rect(Rect2(cx + off - 0.8, cy + mouth, 1.6, 3.6), Color(0.85, 0.88, 0.95, 0.26))
		draw_rect(Rect2(cx - mouth - 3.6, cy + off - 0.8, 3.6, 1.6), Color(0.85, 0.88, 0.95, 0.26))
		draw_rect(Rect2(cx + mouth, cy + off - 0.8, 3.6, 1.6), Color(0.85, 0.88, 0.95, 0.26))

func _plaza_floor() -> void:
	for r in _plazas:
		var rect: Rect2 = r
		draw_rect(Rect2(rect.position + Vector2(3, 3), rect.size - Vector2(6, 6)), Color("1a1d24"))
		draw_rect(Rect2(rect.position + Vector2(3, 3), rect.size - Vector2(6, 6)), CONCRETE, false, 0.5)
		var y := rect.position.y + 10.0
		while y < rect.end.y - 8.0:
			draw_rect(Rect2(rect.position.x + 8.0, y, rect.size.x - 16.0, 0.3), PLAZA_LINE)
			y += 7.5
		for i in 4:
			var px: float = rect.position.x + 12.0 + float(i) * 10.0
			draw_rect(Rect2(px, rect.end.y - 24.0, 0.3, 8.0), PLAZA_LINE)

func _puddles(bounds: float, road_w: float, xs: Array, ys: Array) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 20261111
	for i in 90:
		var plan: Vector2
		if rng.randf() < 0.5 and not xs.is_empty():
			plan = Vector2(float(xs[rng.randi_range(0, xs.size() - 1)]) + rng.randf_range(-road_w * 0.42, road_w * 0.42), rng.randf_range(-bounds, bounds))
		elif not ys.is_empty():
			plan = Vector2(rng.randf_range(-bounds, bounds), float(ys[rng.randi_range(0, ys.size() - 1)]) + rng.randf_range(-road_w * 0.42, road_w * 0.42))
		else:
			continue
		var rx := rng.randf_range(1.8, 5.5)
		var ry := rng.randf_range(0.8, 2.2)
		_ellipse(plan, rx, ry, Color(0.02, 0.03, 0.05, 0.28))
		_ellipse(plan + Vector2(-rx * 0.2, -ry * 0.25), rx * 0.5, ry * 0.4, Color(0.42, 0.56, 0.85, 0.07))

func _ellipse(centre: Vector2, rx: float, ry: float, color: Color) -> void:
	var pts := PackedVector2Array()
	var steps := 14
	for i in steps:
		var a := TAU * float(i) / float(steps)
		pts.append(centre + Vector2(cos(a) * rx, sin(a) * ry))
	draw_colored_polygon(pts, color)

func _rect_from(b: Dictionary) -> Rect2:
	var a: Array = b.get("rect", [0, 0, 1, 1])
	return Rect2(float(a[0]), float(a[1]), float(a[2]), float(a[3]))
