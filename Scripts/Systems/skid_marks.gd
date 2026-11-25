extends Node2D
## Tyre trails on the isometric ground plane: a bounded ring of flat rubber marks.

const MAX_MARKS := 640

var _marks: Array = []
var _head := 0
var _fade_clock := 0.0

func _ready() -> void:
	add_to_group("skid_marks")
	z_index = 2

func add_segment(from_plan: Vector2, to_plan: Vector2, half_width: float, strength: float) -> void:
	var span := to_plan - from_plan
	if span.length_squared() < 0.0009:
		return
	var dir := span.normalized()
	var side := dir.orthogonal() * half_width
	var quad := PackedVector2Array([
		from_plan + side, to_plan + side, to_plan - side, from_plan - side,
	])
	var mark := {"q": quad, "a": clampf(strength, 0.15, 1.0)}
	if _marks.size() < MAX_MARKS:
		_marks.append(mark)
	else:
		_marks[_head] = mark
		_head = (_head + 1) % MAX_MARKS
	queue_redraw()

func _process(delta: float) -> void:
	if _marks.is_empty():
		return
	_fade_clock += delta
	if _fade_clock < 0.15:
		return
	_fade_clock = 0.0
	var alive: Array = []
	for m in _marks:
		var v: Dictionary = m
		v["a"] = float(v["a"]) - 0.009
		if float(v["a"]) > 0.02:
			alive.append(v)
	_marks = alive
	_head = 0
	queue_redraw()

func _draw() -> void:
	# Every rubber mark goes into one triangle array: a drift keeps up to 420 of them
	# alive, and one draw call per mark was the most expensive part of a drift frame.
	var pts := PackedVector2Array()
	var cols := PackedColorArray()
	var idx := PackedInt32Array()
	for m in _marks:
		var v: Dictionary = m
		var quad: PackedVector2Array = v["q"]
		var alpha: float = clampf(float(v["a"]), 0.0, 1.0)
		var tint := Color(0.038, 0.042, 0.05, alpha * 0.82)
		var base := pts.size()
		for p in quad:
			pts.append(p)
			cols.append(tint)
		idx.append(base)
		idx.append(base + 1)
		idx.append(base + 2)
		idx.append(base)
		idx.append(base + 2)
		idx.append(base + 3)
	if idx.is_empty():
		return
	RenderingServer.canvas_item_add_triangle_array(get_canvas_item(), idx, pts, cols)
