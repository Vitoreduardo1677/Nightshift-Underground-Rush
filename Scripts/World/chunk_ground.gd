@tool
class_name ChunkGround
extends MultiMeshInstance2D
## One city cell (pitch x pitch metres) painted in plan space: the two roads that
## run along its low edges, the block fill, curbs, lane paint and crosswalk.
## Every rectangle is one instance of a unit quad, so the whole cell is a single
## draw call instead of a hundred. A bridge cell turns the block into a canal with a
## deck crossing it.

const ASPHALT := Color("585d66")
const SIDEWALK := Color("9a9b95")
const CONCRETE := Color("8e9089")
const CURB := Color("c4c3b9")
const PARK := Color("7c9560")
const KERB_LIP := Color("7f8079")
const PARK_LIP := Color("637a49")
const WATER := Color("2f5873")
const WATER_EDGE := Color("24425a")
const LIP_DEPTH := 2.4

static var _unit_quad: QuadMesh

var pitch := 120.0
var road := 22.0
var style := "commercial"
var feature := "none"
var noise_seed := 1

var _rects: Array = []
var _colors: Array = []
var _shadows: Array = []

func setup(p_style: String, p_seed: int, p_pitch: float = 120.0, p_road: float = 22.0, p_shadows: Array = [], p_feature: String = "none") -> void:
	style = p_style
	noise_seed = p_seed
	pitch = p_pitch
	road = p_road
	_shadows = p_shadows
	feature = p_feature
	_build()

func _build() -> void:
	_rects.clear()
	_colors.clear()
	var half := road * 0.5
	var block := Rect2(half, half, pitch - road, pitch - road)
	_rect(Rect2(-1.0, -1.0, pitch + 2.0, half + 1.0), ASPHALT)
	_rect(Rect2(-1.0, pitch - half - 1.0, pitch + 2.0, half + 1.0), ASPHALT)
	_rect(Rect2(-1.0, half, half + 1.0, pitch - road), ASPHALT)
	_rect(Rect2(pitch - half, half, half + 1.0, pitch - road), ASPHALT)

	if feature == "bridge":
		_draw_bridge(block)
	else:
		_draw_block(block)

	var edge := Color(1.0, 1.0, 1.0, 0.26)
	_rect(Rect2(half - 1.85, 0.0, 0.34, pitch), edge)
	_rect(Rect2(pitch - half + 1.5, 0.0, 0.34, pitch), edge)
	_rect(Rect2(0.0, half - 1.85, pitch, 0.34), edge)
	_rect(Rect2(0.0, pitch - half + 1.5, pitch, 0.34), edge)

	_dashes(true)
	_dashes(false)
	_crosswalk(half)
	if feature != "bridge":
		_wear(half)
	for entry in _shadows:
		var rect: Rect2 = entry["rect"]
		var offset: Vector2 = entry["offset"]
		var u := Vector2(rect.size.x, 0.0)
		var v := Vector2(0.0, rect.size.y) + offset
		_rects.append(Transform2D(u, v, rect.position + (u + v) * 0.5))
		_colors.append(DayLight.shadow_color())
	_commit()

func _draw_block(block: Rect2) -> void:
	var fill := CONCRETE if style == "plaza" else (PARK if style == "park" else SIDEWALK)
	_rect(block, fill)
	if style != "plaza":
		var face := PARK_LIP if style == "park" else KERB_LIP
		_rect(Rect2(block.position.x, block.end.y, block.size.x, LIP_DEPTH), face)
		_rect(Rect2(block.end.x, block.position.y, LIP_DEPTH, block.size.y), face.darkened(0.14))
	_rect(Rect2(block.position.x, block.end.y, block.size.x, 0.8), CURB)
	_rect(Rect2(block.end.x, block.position.y, 0.8, block.size.y), CURB)
	_rect(Rect2(block.position.x, block.position.y, block.size.x, 0.8), CURB.darkened(0.08))
	_rect(Rect2(block.position.x, block.position.y, 0.8, block.size.y), CURB.darkened(0.08))

func _draw_bridge(block: Rect2) -> void:
	_rect(block.grow(1.0), WATER_EDGE)
	_rect(block, WATER)
	var wave := block.position.y + 6.0
	while wave < block.end.y - 4.0:
		_rect(Rect2(block.position.x + 6.0, wave, block.size.x - 12.0, 0.35), Color(0.75, 0.88, 0.95, 0.14))
		wave += 9.0
	var deck_y := pitch * 0.5 - road * 0.5
	_rect(Rect2(-1.0, deck_y, pitch + 2.0, road), ASPHALT)
	_rect(Rect2(0.0, deck_y - 1.4, pitch, 1.4), Color("d8d6cc"))
	_rect(Rect2(0.0, deck_y + road, pitch, 1.4), Color("d8d6cc"))
	var dash := 10.0
	while dash < pitch - 8.0:
		_rect(Rect2(dash, deck_y + road * 0.5 - 0.18, 4.6, 0.36), Color(1.0, 1.0, 1.0, 0.45))
		dash += 9.0

func _rect(r: Rect2, color: Color) -> void:
	_rects.append(r)
	_colors.append(color)

func _commit() -> void:
	if _unit_quad == null:
		_unit_quad = QuadMesh.new()
		_unit_quad.size = Vector2(1.0, 1.0)
	var mesh := MultiMesh.new()
	mesh.transform_format = MultiMesh.TRANSFORM_2D
	mesh.use_colors = true
	mesh.mesh = _unit_quad
	mesh.instance_count = _rects.size()
	for i in _rects.size():
		var entry = _rects[i]
		if entry is Transform2D:
			mesh.set_instance_transform_2d(i, entry)
		else:
			var r: Rect2 = entry
			mesh.set_instance_transform_2d(i, Transform2D(Vector2(r.size.x, 0.0), Vector2(0.0, r.size.y), r.get_center()))
		mesh.set_instance_color(i, _colors[i])
	multimesh = mesh

func _dashes(vertical: bool) -> void:
	var p := 16.0
	var ink := Color(1.0, 1.0, 1.0, 0.5)
	while p < pitch - 16.0:
		if vertical:
			_rect(Rect2(-0.18, p, 0.36, 4.6), ink)
		else:
			_rect(Rect2(p, -0.18, 4.6, 0.36), ink)
		p += 9.0

func _crosswalk(half: float) -> void:
	var span := half - 2.0
	var mouth := half + 3.2
	var ink := Color(0.95, 0.96, 0.97, 0.72)
	for i in 5:
		var off := -span + float(i) * (span * 2.0 / 4.0)
		_rect(Rect2(off - 0.85, -mouth - 3.8, 1.7, 3.8), ink)
		_rect(Rect2(off - 0.85, mouth, 1.7, 3.8), ink)
		_rect(Rect2(-mouth - 3.8, off - 0.85, 3.8, 1.7), ink)
		_rect(Rect2(mouth, off - 0.85, 3.8, 1.7), ink)

func _wear(half: float) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = noise_seed
	var ink := Color(0.05, 0.06, 0.08, 0.06)
	for i in 6:
		var plan := Vector2(rng.randf_range(0.0, pitch), rng.randf_range(0.0, pitch))
		if rng.randf() < 0.5:
			plan.x = rng.randf_range(1.0, maxf(half - 1.0, 1.5))
		else:
			plan.y = rng.randf_range(1.0, maxf(half - 1.0, 1.5))
		var rx := rng.randf_range(2.0, 6.0)
		var ry := rng.randf_range(0.9, 2.4)
		_rect(Rect2(plan - Vector2(rx, ry) * 0.5, Vector2(rx, ry)), ink)