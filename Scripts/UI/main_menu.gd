extends Control

signal start_requested
signal quit_requested

const INK := Color("f2f4f8")
const RED := Color("ff2d55")
const BLUE := Color("2f6bff")

var _play_button: Button
var _garage: Control
var _garage_open := false
var _money_label: Label
var _color_swatch: ColorRect
var _color_name: Label
var _preview_holder: Control
var _preview_root: Node2D
var _preview: CarVisual
var _upgrade_rows := {}
var _status: Label

func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	_build()
	GameState.money_changed.connect(_on_money_changed)
	queue_redraw()

## On an arcade cabinet the Start button (and the action button) begin the run, so the
## player never has to reach the focused JOGAR button with the stick.
func _unhandled_input(event: InputEvent) -> void:
	if _garage_open:
		if event.is_action_pressed("pause_menu"):
			_close_garage()
			get_viewport().set_input_as_handled()
		elif event.is_action_pressed("interact"):
			var focused := get_viewport().gui_get_focus_owner()
			if focused is Button and not (focused as Button).disabled:
				(focused as Button).emit_signal("pressed")
			get_viewport().set_input_as_handled()
		return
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
	_play_button = play

	var garage := _button("GARAGEM", false)
	garage.pressed.connect(_open_garage)
	box.add_child(garage)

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

	_build_garage()
	play.grab_focus()

## --- Garage ---------------------------------------------------------------

func _build_garage() -> void:
	_garage = Control.new()
	_garage.name = "Garage"
	_garage.set_anchors_preset(Control.PRESET_FULL_RECT)
	_garage.mouse_filter = Control.MOUSE_FILTER_STOP
	_garage.visible = false
	add_child(_garage)

	var dim := ColorRect.new()
	dim.color = Color(0.012, 0.016, 0.026, 0.94)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_garage.add_child(dim)

	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_garage.add_child(center)

	var panel := PanelContainer.new()
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.032, 0.038, 0.052, 0.97)
	style.border_color = Color(1.0, 0.18, 0.34, 0.8)
	style.set_border_width_all(2)
	style.set_corner_radius_all(2)
	style.set_content_margin_all(24)
	panel.add_theme_stylebox_override("panel", style)
	center.add_child(panel)

	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 14)
	panel.add_child(col)

	var head := HBoxContainer.new()
	col.add_child(head)
	var title := Label.new()
	title.text = "GARAGEM"
	title.add_theme_font_size_override("font_size", 42)
	title.add_theme_color_override("font_color", INK)
	head.add_child(title)
	var gap := Control.new()
	gap.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(gap)
	_money_label = Label.new()
	_money_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_money_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_money_label.add_theme_font_size_override("font_size", 24)
	_money_label.add_theme_color_override("font_color", Color("4dffb0"))
	head.add_child(_money_label)

	var sub := Label.new()
	sub.text = "COR   •   MOTOR   •   NITRO   •   TURBO   •   PNEUS"
	sub.add_theme_font_size_override("font_size", 13)
	sub.add_theme_color_override("font_color", Color(0.65, 0.7, 0.8, 0.6))
	col.add_child(sub)

	var rule := ColorRect.new()
	rule.color = Color(1.0, 0.18, 0.34, 0.35)
	rule.custom_minimum_size = Vector2(0, 2)
	col.add_child(rule)

	var body := HBoxContainer.new()
	body.add_theme_constant_override("separation", 30)
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	col.add_child(body)

	var left := VBoxContainer.new()
	left.add_theme_constant_override("separation", 10)
	left.custom_minimum_size = Vector2(380, 0)
	body.add_child(left)

	_preview_holder = Control.new()
	_preview_holder.custom_minimum_size = Vector2(380, 250)
	left.add_child(_preview_holder)
	_preview_root = Node2D.new()
	_preview_root.position = Vector2(190, 158)
	_preview_root.scale = Vector2(2.35, 2.35)
	_preview_holder.add_child(_preview_root)

	var color_row := HBoxContainer.new()
	color_row.alignment = BoxContainer.ALIGNMENT_CENTER
	color_row.add_theme_constant_override("separation", 10)
	left.add_child(color_row)
	var color_prev := _button("<", false)
	color_prev.custom_minimum_size = Vector2(46, 42)
	color_prev.pressed.connect(func(): _cycle_paint(-1))
	color_row.add_child(color_prev)
	var swatch_panel := PanelContainer.new()
	var swatch_style := StyleBoxFlat.new()
	swatch_style.bg_color = Color(0, 0, 0, 0)
	swatch_style.border_color = Color(1, 1, 1, 0.25)
	swatch_style.set_border_width_all(1)
	swatch_panel.add_theme_stylebox_override("panel", swatch_style)
	swatch_panel.custom_minimum_size = Vector2(96, 42)
	color_row.add_child(swatch_panel)
	_color_swatch = ColorRect.new()
	_color_swatch.set_anchors_preset(Control.PRESET_FULL_RECT)
	_color_swatch.offset_left = 6.0
	_color_swatch.offset_top = 6.0
	_color_swatch.offset_right = -6.0
	_color_swatch.offset_bottom = -6.0
	swatch_panel.add_child(_color_swatch)
	_color_name = Label.new()
	_color_name.custom_minimum_size = Vector2(150, 0)
	_color_name.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_color_name.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_color_name.add_theme_font_size_override("font_size", 15)
	_color_name.add_theme_color_override("font_color", INK)
	color_row.add_child(_color_name)
	var color_next := _button(">", false)
	color_next.custom_minimum_size = Vector2(46, 42)
	color_next.pressed.connect(func(): _cycle_paint(1))
	color_row.add_child(color_next)

	var right := VBoxContainer.new()
	right.add_theme_constant_override("separation", 10)
	right.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body.add_child(right)
	for key in GameState.UPGRADE_KEYS:
		right.add_child(_upgrade_row(key))
	var share := Control.new()
	share.size_flags_vertical = Control.SIZE_EXPAND_FILL
	right.add_child(share)
	_status = Label.new()
	_status.add_theme_font_size_override("font_size", 14)
	_status.add_theme_color_override("font_color", Color("ffb01a"))
	right.add_child(_status)

	var foot := HBoxContainer.new()
	col.add_child(foot)
	var help := Label.new()
	help.text = "SETAS NAVEGAM   •   ENTER COMPRA   •   ESC VOLTA"
	help.add_theme_font_size_override("font_size", 11)
	help.add_theme_color_override("font_color", Color(0.6, 0.65, 0.75, 0.45))
	foot.add_child(help)
	var fgap := Control.new()
	fgap.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	foot.add_child(fgap)
	var back := _button("VOLTAR", false)
	back.custom_minimum_size = Vector2(160, 44)
	back.add_theme_font_size_override("font_size", 18)
	back.pressed.connect(_close_garage)
	foot.add_child(back)

	_refresh_garage()

func _upgrade_row(key: String) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	var name_label := Label.new()
	name_label.text = str(GameState.UPGRADE_NAMES[key])
	name_label.custom_minimum_size = Vector2(120, 0)
	name_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	name_label.add_theme_font_size_override("font_size", 19)
	name_label.add_theme_color_override("font_color", INK)
	row.add_child(name_label)
	var pips := Label.new()
	pips.custom_minimum_size = Vector2(130, 0)
	pips.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	pips.add_theme_font_size_override("font_size", 18)
	pips.add_theme_color_override("font_color", RED)
	row.add_child(pips)
	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(spacer)
	var buy := _button("", false)
	buy.custom_minimum_size = Vector2(210, 42)
	buy.add_theme_font_size_override("font_size", 16)
	buy.pressed.connect(func(): _buy_upgrade(key))
	row.add_child(buy)
	_upgrade_rows[key] = {"pips": pips, "buy": buy}
	return row

func _open_garage() -> void:
	_garage_open = true
	_garage.visible = true
	_status.text = ""
	_refresh_garage()
	var first: Dictionary = _upgrade_rows.get(GameState.UPGRADE_KEYS[0], {})
	if first.has("buy"):
		(first["buy"] as Button).grab_focus()

func _close_garage() -> void:
	_garage_open = false
	_garage.visible = false
	if _play_button != null:
		_play_button.grab_focus()

func _cycle_paint(step: int) -> void:
	GameState.cycle_paint(step)
	_status.text = ""
	_refresh_garage()

func _buy_upgrade(key: String) -> void:
	if GameState.upgrade_level(key) >= GameState.UPGRADE_MAX:
		_status.text = "%s JA ESTA NO MAXIMO" % GameState.UPGRADE_NAMES[key]
		_status.add_theme_color_override("font_color", Color(0.62, 0.66, 0.74))
	elif GameState.buy_upgrade(key):
		_status.text = "%s NO NIVEL %d" % [GameState.UPGRADE_NAMES[key], GameState.upgrade_level(key)]
		_status.add_theme_color_override("font_color", Color("4dffb0"))
	else:
		_status.text = "DINHEIRO INSUFICIENTE"
		_status.add_theme_color_override("font_color", RED)
	_refresh_garage()

func _refresh_garage() -> void:
	if _garage == null:
		return
	_money_label.text = "R$ " + _group(GameState.money)
	_color_swatch.color = GameState.paint_color()
	_color_name.text = GameState.paint_name()
	for key in GameState.UPGRADE_KEYS:
		var row: Dictionary = _upgrade_rows.get(key, {})
		if row.is_empty():
			continue
		var level := GameState.upgrade_level(key)
		(row["pips"] as Label).text = "#".repeat(level) + "-".repeat(GameState.UPGRADE_MAX - level)
		var buy: Button = row["buy"]
		if level >= GameState.UPGRADE_MAX:
			buy.text = "MAXIMO"
			buy.add_theme_color_override("font_color", INK)
		else:
			var cost := GameState.upgrade_cost(key)
			buy.text = "MELHORAR  R$ " + _group(cost)
			buy.add_theme_color_override("font_color", INK if GameState.money >= cost else Color(0.62, 0.66, 0.74, 0.85))
	_refresh_preview()

func _refresh_preview() -> void:
	if _preview != null and is_instance_valid(_preview):
		_preview.queue_free()
	var spec := (load("res://Data/vehicles/stalker_gt.tres") as VehicleSpec).duplicate() as VehicleSpec
	GameState.apply_upgrades(spec)
	_preview = CarVisual.new()
	_preview.setup_preview(spec, Vector2.ZERO, deg_to_rad(38.0), GameState.paint_color())
	_preview_root.add_child(_preview)

func _on_money_changed(_value: int) -> void:
	if _garage_open:
		_refresh_garage()

func _group(value: int) -> String:
	var s := str(absi(value))
	var out := ""
	var count := 0
	for i in range(s.length() - 1, -1, -1):
		out = s[i] + out
		count += 1
		if count % 3 == 0 and i > 0:
			out = "." + out
	return out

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
