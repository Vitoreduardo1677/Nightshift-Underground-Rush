@tool
class_name GroundPainter
extends Node2D
## Paints roads, sidewalks, markings, crosswalks and building shadows in plan
## coordinates. Lives inside the isometric ground layer, so it lands on the street.

const ASPHALT := Color("585d66")
const ASPHALT_EDGE := Color("51565e")
const SIDEWALK := Color("9a9b95")
const CONCRETE := Color("8e9089")
const CURB := Color("c4c3b9")
const LINE := Color("f4f6f8")
const PLAZA_LINE := Color("71747c")
const BASE := Color("3c4149")
const PARK := Color("7c9560")

var data: Dictionary = {}
var shadows: Array = []
var _plazas: Array = []

func setup(p_data: Dictionary, p_shadows: Array = []) -> void:
	data = p_data
	shadows = p_shadows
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

	draw_rect(Rect2(-bounds - 140.0, -bounds - 140.0, (bounds + 140.0) * 2.0, (bounds + 140.0) * 2.0), BASE)
	draw_rect(Rect2(-bounds, -bounds, bounds * 2.0, bounds * 2.0), ASPHALT_EDGE)

	var water: Dictionary = data.get("water", {})
	if not water.is_empty():
		var wr: Array = water.get("rect", [0, 0, 0, 0])
		var wrect := Rect2(float(wr[0]), float(wr[1]), float(wr[2]), float(wr[3]))
		draw_rect(wrect.grow(6.0), Color("8d9a9e"))
		draw_rect(wrect, Color("3f6f8c"))
		var wy := wrect.position.y + 8.0
		while wy < wrect.end.y:
			draw_rect(Rect2(wrect.position.x + 6.0, wy, wrect.size.x - 12.0, 0.5), Color(0.75, 0.88, 0.95, 0.16))
			wy += 7.0

	for b in data.get("blocks", []):
		var r := _rect_from(b)
		var style := str(b.get("style", ""))
		if style == "plaza":
			draw_rect(r, CONCRETE)
		elif style == "park":
			draw_rect(r, PARK)
		else:
			draw_rect(r, SIDEWALK)

	for x in xs:
		draw_rect(Rect2(float(x) - half, -bounds, road_w, bounds * 2.0), ASPHALT)
	for y in ys:
		draw_rect(Rect2(-bounds, float(y) - half, bounds * 2.0, road_w), ASPHALT)

	# broad highways drawn wider than the grid streets
	for hw in data.get("highways", []):
		var axis := str(hw.get("axis", "x"))
		var line := float(hw.get("line", 0.0))
		var width := float(hw.get("width", 34.0))
		if axis == "x":
			draw_rect(Rect2(-bounds, line - width * 0.5, bounds * 2.0, width), ASPHALT)
		else:
			draw_rect(Rect2(line - width * 0.5, -bounds, width, bounds * 2.0), ASPHALT)

	for x in xs:
		var fx := float(x)
		draw_rect(Rect2(fx - half - 0.9, -bounds, 0.9, bounds * 2.0), CURB)
		draw_rect(Rect2(fx + half, -bounds, 0.9, bounds * 2.0), CURB)
	for y in ys:
		var fy := float(y)
		draw_rect(Rect2(-bounds, fy - half - 0.9, bounds * 2.0, 0.9), CURB)
		draw_rect(Rect2(-bounds, fy + half, bounds * 2.0, 0.9), CURB)

	var skip_y: Array = []
	for y in ys:
		skip_y.append(float(y))
	var skip_x: Array = []
	for x in xs:
		skip_x.append(float(x))
	for x in xs:
		var fx2 := float(x)
		draw_rect(Rect2(fx2 - half + 1.5, -bounds, 0.34, bounds * 2.0), Color(1, 1, 1, 0.28))
		draw_rect(Rect2(fx2 + half - 1.85, -bounds, 0.34, bounds * 2.0), Color(1, 1, 1, 0.28))
		_dashes(true, fx2, -bounds + 4.0, bounds - 4.0, skip_y, half)
	for y in ys:
		var fy2 := float(y)
		draw_rect(Rect2(-bounds, fy2 - half + 1.5, bounds * 2.0, 0.34), Color(1, 1, 1, 0.28))
		draw_rect(Rect2(-bounds, fy2 + half - 1.85, bounds * 2.0, 0.34), Color(1, 1, 1, 0.28))
		_dashes(false, fy2, -bounds + 4.0, bounds - 4.0, skip_x, half)

	for x in xs:
		for y in ys:
			_crosswalks(float(x), float(y), half)

	_plaza_floor()
	for poly in shadows:
		draw_colored_polygon(poly, DayLight.shadow_color())
	_wear(bounds, road_w, xs, ys)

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
				draw_rect(Rect2(line_pos - 0.18, p, 0.36, 4.6), Color(1, 1, 1, 0.5))
			else:
				draw_rect(Rect2(p, line_pos - 0.18, 4.6, 0.36), Color(1, 1, 1, 0.5))
		p += 9.0

func _crosswalks(cx: float, cy: float, half: float) -> void:
	var span := half - 2.0
	var mouth := half + 3.2
	for i in 5:
		var off := -span + float(i) * (span * 2.0 / 4.0)
		draw_rect(Rect2(cx + off - 0.85, cy - mouth - 3.8, 1.7, 3.8), Color(0.95, 0.96, 0.97, 0.72))
		draw_rect(Rect2(cx + off - 0.85, cy + mouth, 1.7, 3.8), Color(0.95, 0.96, 0.97, 0.72))
		draw_rect(Rect2(cx - mouth - 3.8, cy + off - 0.85, 3.8, 1.7), Color(0.95, 0.96, 0.97, 0.72))
		draw_rect(Rect2(cx + mouth, cy + off - 0.85, 3.8, 1.7), Color(0.95, 0.96, 0.97, 0.72))

func _plaza_floor() -> void:
	for r in _plazas:
		var rect: Rect2 = r
		draw_rect(Rect2(rect.position + Vector2(3, 3), rect.size - Vector2(6, 6)), CONCRETE)
		var y := rect.position.y + 10.0
		while y < rect.end.y - 8.0:
			draw_rect(Rect2(rect.position.x + 8.0, y, rect.size.x - 16.0, 0.35), PLAZA_LINE)
			y += 7.5
		for i in 4:
			var px: float = rect.position.x + 12.0 + float(i) * 10.0
			draw_rect(Rect2(px, rect.end.y - 24.0, 0.35, 8.0), PLAZA_LINE)

## Subtle asphalt wear so the street is not a flat colour block.
func _wear(bounds: float, road_w: float, xs: Array, ys: Array) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 20261111
	for i in 120:
		var plan: Vector2
		if rng.randf() < 0.5 and not xs.is_empty():
			plan = Vector2(float(xs[rng.randi_range(0, xs.size() - 1)]) + rng.randf_range(-road_w * 0.42, road_w * 0.42), rng.randf_range(-bounds, bounds))
		elif not ys.is_empty():
			plan = Vector2(rng.randf_range(-bounds, bounds), float(ys[rng.randi_range(0, ys.size() - 1)]) + rng.randf_range(-road_w * 0.42, road_w * 0.42))
		else:
			continue
		_ellipse(plan, rng.randf_range(2.0, 6.0), rng.randf_range(0.9, 2.4), Color(0.05, 0.06, 0.08, 0.06))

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
