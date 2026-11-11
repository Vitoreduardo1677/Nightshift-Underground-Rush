extends CanvasLayer
## Race overlay: prompt, countdown, live info panel and results.

const INK := Color("f4f6f8")
const DIM := Color("cfd6e0")
const RED := Color("ff2d55")
const CYAN := Color("58c2ff")

var _prompt: Label
var _countdown: Label
var _panel: Label
var _panel_bg: ColorRect
var _results_bg: ColorRect
var _results_title: Label
var _results_body: Label
var _toast_label: Label
var _toast_time := 0.0

func _ready() -> void:
	layer = 9
	var root := Control.new()
	root.name = "RaceUI"
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(root)

	_panel_bg = ColorRect.new()
	_panel_bg.color = Color(0.03, 0.05, 0.08, 0.55)
	_panel_bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_panel_bg.visible = false
	root.add_child(_panel_bg)

	_results_bg = ColorRect.new()
	_results_bg.color = Color(0.02, 0.03, 0.05, 0.82)
	_results_bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_results_bg.visible = false
	root.add_child(_results_bg)

	_prompt = _label(root, "", 20, INK)
	_countdown = _label(root, "", 96, RED)
	_panel = _label(root, "", 18, INK)
	_results_title = _label(root, "", 38, RED)
	_results_body = _label(root, "", 20, INK)
	_toast_label = _label(root, "", 20, Color("ffd166"))
	_toast_label.modulate.a = 0.0
	_layout()
	get_viewport().size_changed.connect(_layout)

func _label(parent: Control, text: String, size: int, color: Color) -> Label:
	var l := Label.new()
	l.text = text
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	l.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.8))
	l.add_theme_constant_override("outline_size", 8)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(l)
	return l

func _layout() -> void:
	var vs := get_viewport().get_visible_rect().size
	_place(_panel_bg, Rect2(vs.x * 0.5 - 190.0, 16.0, 380.0, 96.0))
	_place(_panel, Rect2(vs.x * 0.5 - 190.0, 16.0, 380.0, 96.0))
	_place(_countdown, Rect2(vs.x * 0.5 - 200.0, vs.y * 0.34, 400.0, 130.0))
	_place(_prompt, Rect2(vs.x * 0.5 - 320.0, vs.y - 96.0, 640.0, 30.0))
	_place(_results_bg, Rect2(vs.x * 0.5 - 300.0, vs.y * 0.5 - 190.0, 600.0, 380.0))
	_place(_results_title, Rect2(vs.x * 0.5 - 300.0, vs.y * 0.5 - 176.0, 600.0, 60.0))
	_place(_results_body, Rect2(vs.x * 0.5 - 280.0, vs.y * 0.5 - 100.0, 560.0, 260.0))
	_place(_toast_label, Rect2(vs.x * 0.5 - 320.0, vs.y * 0.22, 640.0, 30.0))

func _place(c: Control, r: Rect2) -> void:
	c.position = r.position
	c.size = r.size

func _process(delta: float) -> void:
	if _toast_time > 0.0:
		_toast_time -= delta
		_toast_label.modulate.a = clampf(_toast_time, 0.0, 1.0)

func set_prompt(text: String) -> void:
	_prompt.text = text

func begin_race(ev: RaceEvent) -> void:
	results(false)
	_panel_bg.visible = true
	_countdown.text = "3"
	_toast_label.text = ""
	_update_panel(ev, 1, ev.laps, 0, ev.checkpoints.size(), 0.0, 1, ev.opponents + 1, ev.time_limit)

func set_countdown(value: int) -> void:
	_countdown.text = "GO" if value <= 0 else str(value)
	if value <= 0:
		_countdown.modulate.a = 1.0

func update_race(lap: int, laps: int, cp: int, total: int, time: float, pos: int, racers: int, limit: float) -> void:
	if active_event == null:
		return
	_update_panel(active_event, lap, laps, cp, total, time, pos, racers, limit)

var active_event: RaceEvent

func _update_panel(ev: RaceEvent, lap: int, laps: int, cp: int, total: int, time: float, pos: int, racers: int, limit: float) -> void:
	active_event = ev
	var head := "%s  ·  %s" % [ev.event_name, ev.label()]
	var mid := ""
	if laps > 1:
		mid = "VOLTA %d/%d     CP %d/%d" % [lap, laps, cp, total]
	else:
		mid = "CP %d/%d" % [cp, total]
	var timer := _fmt(time)
	if limit > 0.0:
		timer += "  /  " + _fmt(limit)
	var placing := "%d/%d" % [pos, racers] if racers > 1 else "SOLO"
	_panel.text = "%s\n%s\n%s          %s" % [head, mid, timer, placing]
	_countdown.modulate.a = maxf(0.0, _countdown.modulate.a - 0.03)

func end_race(rows: Array, money: int, rep: int, success: bool, _ev: RaceEvent) -> void:
	_countdown.text = ""
	_results_title.text = "CHEGADA" if success else "DESISTIU"
	var lines: Array = []
	for i in rows.size():
		var row: Dictionary = rows[i]
		var t := _fmt(float(row["time"])) if bool(row["finished"]) else "—"
		lines.append("%d.  %-8s  %s" % [int(row["pos"]), str(row["name"]), t])
	if success:
		lines.append("")
		lines.append("R$ %d     +%d REP" % [money, rep])
	else:
		lines.append("")
		lines.append("SEM RECOMPENSA")
	lines.append("")
	lines.append("E / ENTER para voltar a rua")
	_results_body.text = "\n".join(lines)
	results(true)

func results(on: bool) -> void:
	_results_bg.visible = on
	_results_title.visible = on
	_results_body.visible = on
	_panel_bg.visible = not on
	_panel.visible = not on
	if not on:
		_results_body.text = ""
		_results_title.text = ""

func close_race() -> void:
	results(false)
	_panel_bg.visible = false
	_panel.text = ""
	_countdown.text = ""
	active_event = null
	_prompt.text = ""

func toast(message: String) -> void:
	_toast_label.text = message
	_toast_time = 2.2
	_toast_label.modulate.a = 1.0

func _fmt(t: float) -> String:
	var m := int(t / 60.0)
	var s := int(t) % 60
	var ms := int(round((t - floor(t)) * 100.0))
	return "%02d:%02d.%02d" % [m, s, ms]
