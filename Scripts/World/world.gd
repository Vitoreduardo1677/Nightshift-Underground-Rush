@tool
extends Node2D
## Night City explorer mode: builds layers, city, player car, camera and HUD.

const CITY_DATA := "res://Data/world_nightcity.json"
const PLAYER_SCENE := preload("res://Scenes/Vehicles/player_car.tscn")
const HUD_SCENE := preload("res://Scenes/UI/hud.tscn")
const PAUSE_SCENE := preload("res://Scenes/UI/pause_menu.tscn")
const DEFAULT_CAR := "res://Data/vehicles/stalker_gt.tres"

var ground: Node2D
var objects: Node2D
var physics_root: Node2D
var chunks: CityChunks
var camera: ChaseCamera
var player: Vehicle
var hud: CanvasLayer
var drift: DriftScorer
var speed_fx: Node2D
var audio: GameAudio
var races: RaceManager
var missions: MissionManager
var police: PoliceManager
var traffic: TrafficManager
var prompt_hub: PromptHub
var data: Dictionary = {}
var spawn_position := Vector2.ZERO
var spawn_heading := 0.0
var _pause_menu: CanvasLayer
var _cull_timer := 0.0
var _district_chunk := Vector2i(999999, 999999)

func _ready() -> void:
	if Engine.is_editor_hint():
		_build_editor_preview()
		return
	data = _read_city()
	_build_layers()
	RenderingServer.set_default_clear_color(Color("3c4149"))
	var spawn: Dictionary = data.get("spawn", {})
	var pos: Array = spawn.get("pos", [0.0, 0.0])
	chunks = CityChunks.new()
	chunks.name = "CityChunks"
	add_child(chunks)
	chunks.setup(ground, objects, physics_root, Vector2(float(pos[0]), float(pos[1])))
	_add_skid_layer()
	_spawn_player()
	chunks.attach_player(player)
	_setup_camera()
	chunks.attach_camera(camera)
	_build_overlay()
	_build_drift()
	_build_hud()
	_build_audio()

## The city is generated, so the same build runs in the editor to preview it there.
## Preview nodes have no owner, so they are never saved into the .tscn.
func _build_editor_preview() -> void:
	for old_name in ["Ground", "Objects", "Physics", "CityChunks", "ChaseCamera", "ScreenFX", "HUD"]:
		var old := get_node_or_null(old_name)
		if old != null:
			remove_child(old)
			old.free()
	data = _read_city()
	ground = null
	objects = null
	physics_root = null
	_build_layers()
	var spawn: Dictionary = data.get("spawn", {})
	var pos: Array = spawn.get("pos", [0.0, 0.0])
	var plan := Vector2(float(pos[0]), float(pos[1]))
	var heading := deg_to_rad(float(spawn.get("rotation", 0.0)))
	chunks = CityChunks.new()
	chunks.name = "CityChunks"
	add_child(chunks)
	chunks.setup(ground, objects, physics_root, plan)
	var spec := load(DEFAULT_CAR) as VehicleSpec
	var preview := CarVisual.new()
	preview.name = "CarPreview"
	objects.add_child(preview)
	preview.setup_preview(spec, plan, heading)

func _add_skid_layer() -> void:
	var skids: Node2D = load("res://Scripts/Systems/skid_marks.gd").new()
	skids.name = "SkidMarks"
	ground.add_child(skids)

func _read_city() -> Dictionary:
	var file := FileAccess.open(CITY_DATA, FileAccess.READ)
	if file == null:
		push_error("Night City data missing: %s" % CITY_DATA)
		return {}
	var parsed = JSON.parse_string(file.get_as_text())
	file.close()
	if typeof(parsed) != TYPE_DICTIONARY:
		push_error("Night City data is not a dictionary")
		return {}
	return parsed

func _build_layers() -> void:
	ground = Node2D.new()
	ground.name = "Ground"
	ground.transform = IsoSpace.ground_basis()
	ground.add_to_group("iso_ground")
	add_child(ground)

	objects = Node2D.new()
	objects.name = "Objects"
	objects.y_sort_enabled = true
	# The street layer paints its own details at z 1-4 (ramps, curves, skid marks,
	# markers). Lifting the whole object layer above it keeps cars and buildings on
	# top of those marks instead of letting the ground cover the car.
	objects.z_index = 10
	objects.add_to_group("iso_objects")
	add_child(objects)

	physics_root = Node2D.new()
	physics_root.name = "Physics"
	add_child(physics_root)

func _spawn_player() -> void:
	var car := PLAYER_SCENE.instantiate()
	# A private copy per run: garage upgrades must never leak into the traffic and
	# police cars that share the same .tres.
	var spec := (load(DEFAULT_CAR) as VehicleSpec).duplicate() as VehicleSpec
	if spec != null:
		GameState.apply_upgrades(spec)
		car.spec = spec
		car.paint_color = GameState.paint_color()
	car.player_controlled = true
	var spawn: Dictionary = data.get("spawn", {})
	var pos: Array = spawn.get("pos", [0.0, 0.0])
	spawn_position = Vector2(float(pos[0]), float(pos[1]))
	spawn_heading = deg_to_rad(float(spawn.get("rotation", 0.0)))
	car.position = spawn_position
	car.rotation = spawn_heading
	physics_root.add_child(car)
	player = car

func _setup_camera() -> void:
	camera = ChaseCamera.new()
	camera.name = "ChaseCamera"
	add_child(camera)
	camera.make_current()
	camera.set_target(player)

func _build_overlay() -> void:
	var layer := CanvasLayer.new()
	layer.name = "ScreenFX"
	layer.layer = 8
	add_child(layer)
	var tint := ColorRect.new()
	tint.color = DayLight.ambient_tint()
	tint.set_anchors_preset(Control.PRESET_FULL_RECT)
	tint.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(tint)
	var vignette := TextureRect.new()
	vignette.texture = FxTextures.vignette()
	vignette.stretch_mode = TextureRect.STRETCH_SCALE
	vignette.set_anchors_preset(Control.PRESET_FULL_RECT)
	vignette.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(vignette)

func _build_hud() -> void:
	hud = HUD_SCENE.instantiate()
	add_child(hud)
	hud.vehicle = player
	hud.district = str(data.get("district", "NIGHT CITY"))
	hud.drift = drift
	speed_fx.vehicle = player
	var race_hud: CanvasLayer = load("res://Scripts/Races/race_hud.gd").new()
	race_hud.name = "RaceHUD"
	add_child(race_hud)
	prompt_hub = PromptHub.new()
	prompt_hub.name = "PromptHub"
	add_child(prompt_hub)
	prompt_hub.setup(race_hud)
	races = RaceManager.new()
	races.name = "RaceManager"
	add_child(races)
	races.setup(player, ground, objects, physics_root, race_hud, prompt_hub)
	police = PoliceManager.new()
	police.name = "PoliceManager"
	add_child(police)
	police.setup(player, physics_root, hud)
	traffic = TrafficManager.new()
	traffic.name = "TrafficManager"
	add_child(traffic)
	traffic.setup(physics_root, player)
	missions = MissionManager.new()
	missions.name = "MissionManager"
	add_child(missions)
	missions.setup(player, ground, physics_root, hud, races, drift, police, prompt_hub)
	races.mission_manager = missions
	hud.races = races
	hud.missions = missions
	hud.police = police

func _build_drift() -> void:
	drift = DriftScorer.new()
	drift.name = "DriftScorer"
	drift.vehicle = player
	add_child(drift)
	player.crashed.connect(func(_s): drift.on_crash())
	var layer := CanvasLayer.new()
	layer.name = "SpeedFX"
	layer.layer = 7
	add_child(layer)
	speed_fx = load("res://Scripts/UI/speed_fx.gd").new()
	speed_fx.name = "SpeedLines"
	layer.add_child(speed_fx)

func _build_audio() -> void:
	audio = GameAudio.new()
	audio.name = "Audio"
	add_child(audio)
	audio.setup(player)

func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("pause_menu"):
		_set_paused(true)
	if event.is_action_pressed("reset_car") and player != null:
		_reset_car()

## Only the street furniture and buildings around the camera keep drawing: the city
## is far larger than the screen area it needs to submit.
func _process(delta: float) -> void:
	_cull_timer += delta
	if player != null and is_instance_valid(player) and hud != null and chunks != null:
		var here := CityChunks.chunk_of(player.position)
		if here != _district_chunk:
			_district_chunk = here
			hud.set_district(chunks.district_name(here))
	if _cull_timer < 0.2 or objects == null or camera == null:
		return
	_cull_timer = 0.0
	var zoom := maxf(camera.zoom.x, 0.01)
	var span := get_viewport_rect().size / zoom
	var view := Rect2(camera.position - span * 0.5, span).grow(800.0)
	for child in objects.get_children():
		if child is Node2D:
			var item := child as Node2D
			var shown := view.has_point(item.position)
			if item.visible != shown:
				item.visible = shown
				# A car visual must keep tracking its physics body while hidden, otherwise
				# it would freeze off screen and never come back into view.
				if not (item is CarVisual):
					item.set_process(shown)

func _set_paused(paused: bool) -> void:
	if paused and _pause_menu == null:
		get_tree().paused = true
		_pause_menu = PAUSE_SCENE.instantiate()
		add_child(_pause_menu)
		_pause_menu.resume_requested.connect(_on_resume)
		_pause_menu.quit_requested.connect(_on_quit_to_menu)
	elif not paused and _pause_menu != null:
		get_tree().paused = false
		_pause_menu.queue_free()
		_pause_menu = null

func _on_resume() -> void:
	_set_paused(false)

func _on_quit_to_menu() -> void:
	get_tree().paused = false
	get_tree().change_scene_to_file("res://Scenes/Main/main.tscn")

func _reset_car() -> void:
	if player == null:
		return
	if races != null:
		races.abort("CORRIDA ABANDONADA")
	if missions != null:
		missions.abort("MISSAO ABANDONADA")
	if police != null:
		police.clear_wanted()
	var p := player.position
	var ax := CityChunks.nearest_road(p.x)
	var ay := CityChunks.nearest_road(p.y)
	var best := p
	var heading := player.rotation
	if absf(p.x - ax) <= absf(p.y - ay):
		best = Vector2(ax, p.y)
		heading = -PI * 0.5
	else:
		best = Vector2(p.x, ay)
		heading = 0.0
	player.respawn(best, heading)
	if hud != null:
		hud.toast("CARRO RE COLOCADO NA RUA")

## Runtime numbers for tuning the streaming and draw cost.
func perf_report() -> Dictionary:
	return {
		"fps": Engine.get_frames_per_second(),
		"process_ms": Performance.get_monitor(Performance.TIME_PROCESS) * 1000.0,
		"physics_ms": Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS) * 1000.0,
		"draw_calls": Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME),
		"primitives": Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME),
		"objects_in_frame": Performance.get_monitor(Performance.RENDER_TOTAL_OBJECTS_IN_FRAME),
		"nodes": Performance.get_monitor(Performance.OBJECT_NODE_COUNT),
		"chunks": chunks.loaded_count() if chunks != null else 0,
		"plan": [player.position.x, player.position.y] if player != null and is_instance_valid(player) else [],
		"speed_kmh": player.speed_kmh() if player != null and is_instance_valid(player) else 0.0,
		"visible": _visible_counts(),
	}

func _visible_counts() -> Dictionary:
	var out := {"buildings": 0, "lamps": 0, "trees": 0, "cars": 0, "other": 0}
	if objects == null:
		return out
	for child in objects.get_children():
		var item := child as CanvasItem
		if item == null or not item.visible:
			continue
		if child is IsoBuilding:
			out["buildings"] += 1
		elif child is StreetPole:
			out["lamps"] += 1
		elif child is StreetTree:
			out["trees"] += 1
		elif child is CarVisual:
			out["cars"] += 1
		else:
			out["other"] += 1
	return out

