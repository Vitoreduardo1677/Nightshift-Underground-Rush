@tool
class_name GroundFeature
extends Node2D
## Plan-space decoration for special cells: a roundabout mark or a jump ramp pad.
## One canvas item with a handful of draw calls, hidden with the rest of its cell.

var kind := ""
var radius := 16.0
var pad := Rect2()
var arc_centre := Vector2.ZERO
var arc_road := 22.0
var arc_radius := 45.0

func setup_rotary(at: Vector2, p_radius: float) -> void:
	position = at
	kind = "rotary"
	radius = p_radius
	z_index = 1
	queue_redraw()

func setup_ramp(at: Vector2, p_rect: Rect2) -> void:
	position = at
	kind = "ramp"
	pad = p_rect
	z_index = 1
	queue_redraw()

func setup_curve(at: Vector2, centre: Vector2, p_radius: float, p_road: float) -> void:
	position = at
	kind = "curve"
	arc_centre = centre
	arc_radius = p_radius
	arc_road = p_road
	z_index = 1
	queue_redraw()

func _draw() -> void:
	if kind == "rotary":
		draw_circle(Vector2.ZERO, radius, Color("585d66"))
		draw_arc(Vector2.ZERO, radius - 0.8, 0.0, TAU, 44, Color(1, 1, 1, 0.22), 0.6, true)
		draw_circle(Vector2.ZERO, 7.0, Color("9a9b95"))
		draw_arc(Vector2.ZERO, 7.0, 0.0, TAU, 36, Color("c4c3b9"), 0.9, true)
		draw_circle(Vector2.ZERO, 3.2, Color("6f8f5a"))
		for i in 3:
			var a := -PI * 0.35 + float(i) * TAU / 3.0
			var dir := Vector2(cos(a), sin(a))
			var side := dir.orthogonal()
			var tip := dir * (radius - 2.5)
			draw_colored_polygon(PackedVector2Array([tip, tip - dir * 3.0 + side * 1.7, tip - dir * 3.0 - side * 1.7]), Color(1, 1, 1, 0.5))
	elif kind == "ramp":
		# A painted launch ramp across the avenue: hazard edges, big chevrons and a
		# bright lip at the take-off end, so it reads before the car reaches it.
		draw_rect(pad, Color("23262c"))
		draw_rect(pad.grow(-1.2), Color("2f343c"))
		for side in [pad.position.x + 0.6, pad.end.x - 1.6]:
			draw_rect(Rect2(Vector2(side, pad.position.y), Vector2(0.8, pad.size.y)), Color(1.0, 0.69, 0.1, 0.8))
		var cx := pad.get_center().x
		var y := pad.position.y + 6.0
		while y < pad.end.y - 5.0:
			var t := clampf((y - pad.position.y) / maxf(pad.size.y, 1.0), 0.0, 1.0)
			var half := pad.size.x * 0.2
			draw_colored_polygon(PackedVector2Array([
				Vector2(cx - half, y), Vector2(cx + half, y),
				Vector2(cx, y + 2.6),
			]), Color(1.0, 0.74, 0.14, lerpf(0.3, 0.9, t)))
			y += 7.0
		# Both ends get the bright lip: the ramp launches from either direction.
		draw_rect(Rect2(pad.position, Vector2(pad.size.x, 1.8)), Color(1.0, 0.88, 0.4, 0.9))
		draw_rect(Rect2(Vector2(pad.position.x, pad.end.y - 1.8), Vector2(pad.size.x, 1.8)), Color(1.0, 0.88, 0.4, 0.9))
	elif kind == "curve":
		var a0 := PI
		var a1 := PI * 1.5
		var outer := arc_radius + arc_road * 0.5
		var inner := arc_radius - arc_road * 0.5
		draw_arc(arc_centre, arc_radius, a0, a1, 40, Color("585d66"), arc_road, true)
		draw_arc(arc_centre, outer, a0, a1, 40, Color("9a9b95"), 4.0, true)
		draw_arc(arc_centre, inner, a0, a1, 40, Color("9a9b95"), 4.0, true)
		draw_arc(arc_centre, outer - 2.1, a0, a1, 40, Color("c4c3b9"), 0.8, true)
		draw_arc(arc_centre, inner + 2.1, a0, a1, 40, Color("c4c3b9"), 0.8, true)
		var dashes := PackedVector2Array()
		var ang := a0 + 0.02
		while ang < a1 - 0.04:
			var a_end := minf(ang + 0.045, a1)
			dashes.append(arc_centre + Vector2(cos(ang), sin(ang)) * arc_radius)
			dashes.append(arc_centre + Vector2(cos(a_end), sin(a_end)) * arc_radius)
			ang += 0.108
		draw_multiline(dashes, Color(1, 1, 1, 0.5), 0.5, true)
