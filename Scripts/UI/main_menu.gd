extends Control

signal start_requested
signal quit_requested

const INK := Color("f2f4f8")
const RED := Color("ff2d55")
const BLUE := Color("2f6bff")

func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	_build()
	queue_redraw()

## On an arcade cabinet the Start button (and the action button) begin the run, so the
## player never has to reach the focused JOGAR button with the stick.
func _unhandled_input(event: InputEvent) -> void:
	if (event.is_action_pressed("pause_menu")
			or event.is_action_pressed("interact")
			or event.is_action_pressed("accelerate")):
		get_viewport().set_input_as_handled()
		start_requested.emit()

func _draw() -> void:
	var s := size
	draw_rect(Rect2(Vector2.ZERO, s), Color("05060a"))
	for i in 26:
		var t := float(i)
		var a := 0.05 * (1.0 - t / 26.0)
		draw_line(Vector2(-160.0 + t * 96.0, s.y + 120.0), Vector2(-160.0 + t * 96.0 + 780.0, s.y + 120.0 - 430.0), Color(0.45, 0.6, 1.0, a), 2.0, true)
		draw_line(Vector2(s.x + 160.0 - t * 96.0, s.y + 120.0), Vector2(s.x + 160.0 - t * 96.0 - 780.0, s.y + 120.0 - 430.0), Color(1.0, 0.35, 0.5, a * 0.8), 2.0, true)
	var glow_c := Vector2(s.x * 0.5, s.y * 0.52)
	for i in 18:
		var rr := 420.0 - float(i) * 22.0
		var k := float(i) / 18.0
		_circle(glow_c, rr, Color(0.75, 0.1, 0.25, 0.012 + k * 0.01))
	_circle(glow_c, 150.0, Color(0.1, 0.05, 0.1, 0.55))
	var rng := RandomNumberGenerator.new()
	rng.seed = 99117
	for i in 22:
		var w := rng.randf_range(40.0, 110.0)
		var h := rng.randf_range(60.0, 230.0)
		var x := rng.randf_range(-40.0, s.x)
		var y := s.y * 0.5 - h
		draw_rect(Rect2(x, y, w, h), Color(0.03, 0.035, 0.05, 0.95))
		for k in 5:
			if rng.randf() < 0.5:
				continue
			var wx := x + rng.randf_range(4.0, w - 10.0)
			var wy := y + rng.randf_range(4.0, h - 10.0)
			var c := Color("ffd9a0") if rng.randf() < 0.7 else BLUE
			c.a = rng.randf_range(0.25, 0.7)
			draw_rect(Rect2(wx, wy, 6.0, 8.0), c)
	for i in 6:
		draw_rect(Rect2(0.0, s.y - float(i) * 26.0, s.x, 26.0), Color(0.02, 0.02, 0.03, 0.12))
	draw_line(Vector2(s.x * 0.5 - 210.0, s.y * 0.4), Vector2(s.x * 0.5 + 210.0, s.y * 0.4), Color(1.0, 0.18, 0.34, 0.55), 2.0, true)

func _circle(c: Vector2, r: float, color: Color) -> void:
	var pts := PackedVector2Array()
	for i in 44:
		var a := TAU * float(i) / 44.0
		pts.append(c + Vector2(cos(a) * r, sin(a) * r))
	draw_colored_polygon(pts, color)

func _build() -> void:
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(center)

	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 10)
	box.alignment = BoxContainer.ALIGNMENT_CENTER
	center.add_child(box)

	var title := Label.new()
	title.text = "NIGHTSHIFT"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 86)
	title.add_theme_color_override("font_color", INK)
	title.add_theme_color_override("font_shadow_color", Color(1.0, 0.1, 0.3, 0.42))
	title.add_theme_constant_override("shadow_offset_x", 0)
	title.add_theme_constant_override("shadow_offset_y", 3)
	title.add_theme_constant_override("shadow_outline_size", 10)
	box.add_child(title)

	var sub := Label.new()
	sub.text = "U N D E R G R O U N D   R U S H"
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	sub.add_theme_font_size_override("font_size", 22)
	sub.add_theme_color_override("font_color", RED)
	box.add_child(sub)

	var tag := Label.new()
	tag.text = "A CIDADE NAO DORME. NEM VOCE."
	tag.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	tag.add_theme_font_size_override("font_size", 13)
	tag.add_theme_color_override("font_color", Color(0.65, 0.7, 0.8, 0.65))
	box.add_child(tag)

	var spacer := Control.new()
	spacer.custom_minimum_size = Vector2(0, 46)
	box.add_child(spacer)

	var play := _button("JOGAR", true)
	play.pressed.connect(func(): start_requested.emit())
	box.add_child(play)

	var quit := _button("SAIR", false)
	quit.pressed.connect(func(): quit_requested.emit())
	box.add_child(quit)

	var foot := Label.new()
	foot.text = "JOYSTICK DIRECAO   B1 GAS   B2 FREIO   B3 NITRO   B4 ACAO   B5 MAO   B6 RESET   PAUSA DEDICADO"
	foot.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	foot.add_theme_font_size_override("font_size", 11)
	foot.add_theme_color_override("font_color", Color(0.6, 0.65, 0.75, 0.45))
	var foot_wrap := Control.new()
	foot_wrap.custom_minimum_size = Vector2(0, 24)
	box.add_child(foot_wrap)
	foot.position = Vector2(0, 2)
	foot_wrap.add_child(foot)

	play.grab_focus()

func _button(text: String, primary: bool) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = Vector2(300, 50)
	b.focus_mode = Control.FOCUS_ALL
	var normal := StyleBoxFlat.new()
	normal.bg_color = Color(0.04, 0.05, 0.08, 0.85)
	normal.border_width_left = 2
	normal.border_width_right = 2
	normal.border_width_top = 2
	normal.border_width_bottom = 2
	normal.border_color = RED if primary else Color(0.35, 0.4, 0.5, 0.6)
	normal.set_corner_radius_all(1)
	var hot := normal.duplicate()
	hot.bg_color = Color(0.9, 0.1, 0.22, 0.22)
	hot.border_color = Color(1.0, 0.35, 0.5, 1.0)
	b.add_theme_stylebox_override("normal", normal)
	b.add_theme_stylebox_override("hover", hot)
	b.add_theme_stylebox_override("focus", hot)
	b.add_theme_stylebox_override("pressed", hot)
	b.add_theme_color_override("font_color", INK)
	b.add_theme_color_override("font_hover_color", Color.WHITE)
	b.add_theme_color_override("font_focus_color", Color.WHITE)
	b.add_theme_color_override("font_pressed_color", Color.WHITE)
	b.add_theme_font_size_override("font_size", 22)
	return b
