extends Node2D
## Tyre trails on the isometric ground plane: a bounded ring of flat segments drawn
## with additive blending, so damp asphalt lights up where the car slid.

const MAX_MARKS := 420

var _marks: Array = []
var _head := 0
var _fade_clock := 0.0

func _ready() -> void:
	add_to_group("skid_marks")
	var mat := CanvasItemMaterial.new()
	mat.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	material = mat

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
		v["a"] = float(v["a"]) - 0.012
		if float(v["a"]) > 0.02:
			alive.append(v)
	_marks = alive
	_head = 0
	queue_redraw()

func _draw() -> void:
	for m in _marks:
		var v: Dictionary = m
		var alpha: float = clampf(float(v["a"]), 0.0, 1.0)
		draw_colored_polygon(v["q"], Color(0.40, 0.46, 0.58, alpha * 0.38))
