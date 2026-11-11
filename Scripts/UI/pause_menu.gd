extends CanvasLayer

signal resume_requested
signal quit_requested

const INK := Color("f2f4f8")
const RED := Color("ff2d55")

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	layer = 20
	_build()

func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("pause_menu"):
		resume_requested.emit()
		get_viewport().set_input_as_handled()

func _build() -> void:
	var dim := ColorRect.new()
	dim.color = Color(0.01, 0.01, 0.02, 0.72)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(dim)

	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(center)

	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 12)
	center.add_child(box)

	var title := Label.new()
	title.text = "PAUSA"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 46)
	title.add_theme_color_override("font_color", INK)
	box.add_child(title)

	var spacer := Control.new()
	spacer.custom_minimum_size = Vector2(0, 18)
	box.add_child(spacer)

	var resume := _button("CONTINUAR", true)
	resume.pressed.connect(func(): resume_requested.emit())
	box.add_child(resume)

	var quit := _button("SAIR PARA O MENU", false)
	quit.pressed.connect(func(): quit_requested.emit())
	box.add_child(quit)

	resume.grab_focus()

func _button(text: String, primary: bool) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = Vector2(320, 48)
	var normal := StyleBoxFlat.new()
	normal.bg_color = Color(0.04, 0.05, 0.08, 0.9)
	normal.border_width_left = 2
	normal.border_width_right = 2
	normal.border_width_top = 2
	normal.border_width_bottom = 2
	normal.border_color = RED if primary else Color(0.35, 0.4, 0.5, 0.6)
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
	b.add_theme_font_size_override("font_size", 20)
	return b
