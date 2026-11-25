@tool
class_name StreetPole
extends MultiMeshInstance2D
## Simple isometric street lamp post. Four flat quads in one multimesh, so a lamp
## costs one draw call instead of five.

static var _unit_quad: QuadMesh

var pole_height := 8.0
var lamp_color := Color("cfe0ff")

func setup(plan_position: Vector2, p_height: float, p_color: Color) -> void:
	position = IsoSpace.from_plan(plan_position)
	pole_height = p_height
	lamp_color = p_color
	z_index = 0
	_build()

func _build() -> void:
	var top := Vector2(0.0, -pole_height * IsoSpace.UP * IsoSpace.SCALE)
	var quads: Array = []
	var cols: Array = []
	quads.append(Transform2D(Vector2(1.6, 0.0), Vector2(0.0, top.y), Vector2(-0.8, top.y * 0.5)))
	cols.append(Color(0.08, 0.09, 0.11))
	quads.append(Transform2D(Vector2(1.2, 0.0), Vector2(0.0, top.y), Vector2(0.8, top.y * 0.5)))
	cols.append(Color(0.28, 0.31, 0.37))
	var arm := Vector2(6.0, -2.6)
	var a := top + Vector2(0.6, 0.0)
	var b := top + arm
	var span := b - a
	quads.append(Transform2D(span, span.normalized().orthogonal() * 2.4, a + span * 0.5))
	cols.append(Color(0.2, 0.22, 0.27))
	var head := top + arm + Vector2(-3.0, -1.4)
	quads.append(Transform2D(Vector2(6.4, 0.0), Vector2(1.0, 2.4), head + Vector2(3.2, 1.2)))
	cols.append(Color(lamp_color.r, lamp_color.g, lamp_color.b, 0.95))
	if _unit_quad == null:
		_unit_quad = QuadMesh.new()
		_unit_quad.size = Vector2(1.0, 1.0)
	var mesh := MultiMesh.new()
	mesh.transform_format = MultiMesh.TRANSFORM_2D
	mesh.use_colors = true
	mesh.mesh = _unit_quad
	mesh.instance_count = quads.size()
	for i in quads.size():
		mesh.set_instance_transform_2d(i, quads[i])
		mesh.set_instance_color(i, cols[i])
	multimesh = mesh
