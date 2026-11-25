extends CanvasLayer

const INK := Color("f2f4f8")
const DIM := Color("8e97a6")
const RED := Color("ff2d55")
const BLUE := Color("6f9bff")

var vehicle: Vehicle
var drift: DriftScorer
var races: RaceManager
var missions: MissionManager
var police: PoliceManager
var district := "NIGHT CITY"

var _painter: HudPainter
var _speed: Label
var _unit: Label
var _gear: Label
var _money: Label
var _rep: Label
var _district: Label
var _hint: Label
var _toast_label: Label
var _toast_time := 0.0
var _nitro_title: Label
var _launch: Label
var _drift_label: Label
var _drift_popup: Label
var _objective: Label
var _heat: Label
var _bust_label: Label
var _minimap: Minimap
var _last_drift_total := -1
var _popup_time := 0.0
var _last_speed := -1
var _last_gear := ""
var _last_heat := -1
var _last_chain := -1
var _speed_hot := false
var _bust_shown := false

## Name of the neighbourhood the player is in; the city is endless, so it changes.
func set_district(text: String) -> void:
	district = text
	if _district != null:
		_district.text = text

func _ready() -> void:
	layer = 6
	_painter = HudPainter.new()
	_painter.name = "Gauges"
	add_child(_painter)
	_painter.vehicle = vehicle
	_build_labels()
	_minimap = Minimap.new()
	_minimap.name = "Minimap"
	_minimap.player = vehicle
	add_child(_minimap)
	_layout()
	get_viewport().size_changed.connect(_layout)
	_update_money(GameState.money)
	_update_rep(GameState.reputation)
	GameState.money_changed.connect(_update_money)
	GameState.reputation_changed.connect(_update_rep)

func _build_labels() -> void:
	_speed = _label("0", 52, INK)
	_unit = _label("KM/H", 13, DIM)
	_gear = _label("N", 22, BLUE)
	_money = _label("R$ 0", 26, INK)
	_rep = _label("REP 0", 17, DIM)
	_district = _label(district, 16, DIM)
	_nitro_title = _label("NITRO", 12, DIM)
	_launch = _label("", 13, DIM)
	_drift_label = _label("", 22, Color("58c2ff"))
	_drift_popup = _label("", 26, Color("ffd166"))
	_objective = _label("", 17, Color("ffd166"))
	_heat = _label("", 16, RED)
	_bust_label = _label("PRENDENDO", 15, RED)
	_bust_label.visible = false
	_hint = _label("W ACELERAR    S FREAR    A / D VIRAR    ESPACO FREIO DE MAO    SHIFT NITRO    S+W LAUNCH    H FAROIS    E INTERAGIR    ESC PAUSA", 11, Color(0.78, 0.83, 0.92, 0.62))
	_toast_label = _label("", 20, RED)
	_toast_label.modulate.a = 0.0

func _label(text: String, font_size: int, color: Color) -> Label:
	var l := Label.new()
	l.text = text
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.add_theme_font_size_override("font_size", font_size)
	l.add_theme_color_override("font_color", color)
	l.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.75))
	l.add_theme_constant_override("outline_size", 6)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(l)
	return l

func _layout() -> void:
	var vs := get_viewport().get_visible_rect().size
	var c := Vector2(vs.x - 152.0, vs.y - 140.0)
	_place(_speed, Rect2(c.x - 100.0, c.y - 34.0, 200.0, 56.0))
	_place(_unit, Rect2(c.x - 60.0, c.y + 18.0, 120.0, 18.0))
	_place(_gear, Rect2(c.x - 60.0, c.y + 40.0, 120.0, 28.0))
	_place(_nitro_title, Rect2(44.0, vs.y - 78.0, 120.0, 18.0))
	_place(_launch, Rect2(44.0, vs.y - 118.0, 258.0, 18.0))
	_place(_money, Rect2(40.0, 24.0, 320.0, 34.0))
	_place(_rep, Rect2(40.0, 58.0, 320.0, 24.0))
	_place(_district, Rect2(vs.x - 380.0, 24.0, 340.0, 24.0))
	_place(_hint, Rect2(vs.x * 0.5 - 420.0, vs.y - 30.0, 840.0, 20.0))
	_place(_toast_label, Rect2(vs.x * 0.5 - 320.0, vs.y * 0.18, 640.0, 34.0))
	_place(_drift_label, Rect2(vs.x * 0.5 - 300.0, vs.y - 132.0, 600.0, 32.0))
	_place(_drift_popup, Rect2(vs.x * 0.5 - 300.0, vs.y - 168.0, 600.0, 34.0))
	_place(_objective, Rect2(40.0, 86.0, 620.0, 26.0))
	_place(_heat, Rect2(40.0, 112.0, 320.0, 24.0))
	_place(_bust_label, Rect2(vs.x * 0.5 - 150.0, vs.y - 96.0, 300.0, 18.0))
	_money.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	_rep.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	_nitro_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	_launch.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	_district.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_objective.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	_heat.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT

func _place(l: Label, r: Rect2) -> void:
	l.position = r.position
	l.size = r.size

func _process(delta: float) -> void:
	if vehicle == null or not is_instance_valid(vehicle):
		return
	_painter.vehicle = vehicle
	_painter.police = police
	_minimap.player = vehicle
	_minimap.races = races
	_minimap.missions = missions
	_minimap.police = police
	var speed_value := int(round(vehicle.speed_kmh()))
	if speed_value != _last_speed:
		_last_speed = speed_value
		_speed.text = str(speed_value)
	# Theme overrides restyle and re-shape the label, so only touch them on change.
	var hot := vehicle.speed_ratio() > 0.86
	if hot != _speed_hot:
		_speed_hot = hot
		_speed.add_theme_color_override("font_color", RED if hot else INK)
	_update_launch()
	var g := vehicle.gear_number()
	var gear_text := "R" if g == 0 and vehicle.velocity.dot(Vector2.RIGHT.rotated(vehicle.rotation)) < -0.5 else ("N" if g == 0 else str(g))
	if gear_text != _last_gear:
		_last_gear = gear_text
		_gear.text = gear_text
	if _toast_time > 0.0:
		_toast_time -= delta
		_toast_label.modulate.a = clampf(_toast_time, 0.0, 1.0)
		if _toast_time <= 0.0:
			_toast_label.text = ""
	_update_drift(delta)
	var level := police.wanted if police != null and is_instance_valid(police) else 0
	if level != _last_heat:
		_last_heat = level
		_heat.text = ("PROCURADO  " + "#".repeat(level) + "-".repeat(5 - level)) if level > 0 else ""
	if level > 0:
		_heat.modulate.a = 0.65 + 0.35 * absf(sin(Time.get_ticks_msec() / 220.0))
	var bust := police != null and is_instance_valid(police) and police.bust_progress > 0.01
	if bust != _bust_shown:
		_bust_shown = bust
		_bust_label.visible = bust

func _update_launch() -> void:
	var text := "LAUNCH   SEGURE S+W"
	var tint := DIM
	if vehicle.launch_timer > 0.0:
		text = "LAUNCH!"
		tint = Color("d9b6ff")
	elif vehicle.launch_armed:
		text = "LAUNCH PRONTO   SOLTE O FREIO"
		tint = Color("4dffb0")
	elif vehicle.launch_charge > 0.02:
		text = "CARREGANDO  %d%%" % int(vehicle.launch_charge * 100.0)
		tint = Color("ffb01a")
	if _launch.text != text:
		_launch.text = text
		_launch.add_theme_color_override("font_color", tint)

func set_objective(text: String) -> void:
	if _objective != null:
		_objective.text = text

func _update_drift(delta: float) -> void:
	if drift == null or not is_instance_valid(drift):
		return
	var current := drift.chain_score()
	if current > 0:
		if current != _last_chain:
			_last_chain = current
			_drift_label.text = "DRIFT %s   x%.1f" % [_group(current), drift.multiplier]
		_drift_label.modulate.a = 1.0
	else:
		_last_chain = 0
		_drift_label.modulate.a = maxf(0.0, _drift_label.modulate.a - delta * 1.6)
		if _drift_label.modulate.a <= 0.0:
			_drift_label.text = ""
	if _last_drift_total < 0:
		_last_drift_total = drift.total
	elif drift.total != _last_drift_total:
		_drift_popup.text = "+" + _group(drift.total - _last_drift_total)
		_drift_popup.modulate.a = 1.0
		_popup_time = 1.1
		_last_drift_total = drift.total
	if _popup_time > 0.0:
		_popup_time -= delta
		_drift_popup.modulate.a = clampf(_popup_time, 0.0, 1.0)
	elif _drift_popup.modulate.a > 0.0:
		_drift_popup.text = ""
		_drift_popup.modulate.a = 0.0

func toast(message: String) -> void:
	_toast_label.text = message
	_toast_time = 2.6
	_toast_label.modulate.a = 1.0

func _update_money(value: int) -> void:
	_money.text = "R$ " + _group(value)

func _update_rep(value: int) -> void:
	_rep.text = "REPUTACAO " + _group(value)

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
