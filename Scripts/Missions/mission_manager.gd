class_name MissionManager
extends Node
## Open-world missions: the fixed catalog from Data/missions.json plus generated
## jobs spread across the endless city. Delivery-style jobs carry a street route
## that the minimap draws while the job is active.

enum State { FREE, ACTIVE, DONE }

const MISSIONS_PATH := "res://Data/missions.json"
const START_RADIUS := 18.0
const GEN_MAX := 9
const GEN_RING := 3
const GEN_KEEP := 5

var player: Vehicle
var ground: Node2D
var objects: Node2D
var physics_root: Node2D
var hud: Node
var races: RaceManager
var drift: DriftScorer
var police: PoliceManager
var prompt_hub: Node
var missions: Array = []

var state: State = State.FREE
var active: Mission
var timer := 0.0
var progress_text := ""

var _near: Mission
var _markers: Array = []
var _target_marker: MissionMarker
var _speed_hold := 0.0
var _drift_start := 0
var _done_wait := 0.0
var _last_center := Vector2i(999999, 999999)
var _gen_clock := 0.0
var _route_cache: Array = []
var _route_from := Vector2.INF
var _route_target := Vector2.INF

func setup(p_player: Vehicle, p_ground: Node2D, p_physics: Node2D, p_hud: Node, p_races: RaceManager, p_drift: DriftScorer, p_police: PoliceManager, p_hub: Node) -> void:
	player = p_player
	ground = p_ground
	physics_root = p_physics
	hud = p_hud
	races = p_races
	drift = p_drift
	police = p_police
	prompt_hub = p_hub
	missions = Mission.load_catalog(MISSIONS_PATH)
	for item in missions:
		var m := item as Mission
		m.start_position = _off_island(m.start_position)
		m.target_position = _off_island(m.target_position)
		_add_marker(m)
	if police != null:
		police.busted.connect(_on_police_busted)
		police.escaped.connect(_on_police_escaped)
	if player != null:
		_last_center = CityChunks.chunk_of(player.position)
		_ensure_generated(_last_center)
		_prune_generated(_last_center)

func is_busy() -> bool:
	return state != State.FREE

func near_distance() -> float:
	if state != State.FREE or _near == null:
		return INF
	return player.position.distance_to(_near.start_position)

func _process(delta: float) -> void:
	if player == null or not is_instance_valid(player):
		return
	_gen_clock += delta
	if _gen_clock >= 0.5:
		_gen_clock = 0.0
		_refresh_generated()
	match state:
		State.FREE:
			_check_proximity()
		State.ACTIVE:
			_tick(delta)
		State.DONE:
			_done_wait += delta
			if _done_wait > 0.8 and (Input.is_action_just_pressed("interact") or _done_wait > 4.0):
				_close()

func _refresh_generated() -> void:
	var center := CityChunks.chunk_of(player.position)
	if center == _last_center:
		return
	_last_center = center
	_ensure_generated(center)
	_prune_generated(center)

## Jobs are seeded per cell, so the same corner always offers the same job.
func _ensure_generated(center: Vector2i) -> void:
	var count := _generated_count()
	for dy in range(-GEN_RING, GEN_RING + 1):
		for dx in range(-GEN_RING, GEN_RING + 1):
			if count >= GEN_MAX:
				return
			if absi(dx) < 1 and absi(dy) < 1:
				continue
			var key := center + Vector2i(dx, dy)
			if _has_mission_at(key):
				continue
			if CityChunks.hash01(key, 7070) > 0.30:
				continue
			var m := _make_generated(key)
			if m == null:
				continue
			missions.append(m)
			_add_marker(m)
			count += 1

func _make_generated(key: Vector2i) -> Mission:
	var m := Mission.new()
	m.generated = true
	m.chunk_key = key
	m.id = "gen_%d_%d" % [key.x, key.y]
	if GameState.mission_done(m.id):
		return null
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(Vector3i(key.x, key.y, 9090))
	var base := Vector2(key) * CityChunks.PITCH
	match rng.randi_range(0, 3):
		0:
			m.start_position = base + Vector2(0.0, CityChunks.PITCH * 0.5)
		1:
			m.start_position = base + Vector2(CityChunks.PITCH, CityChunks.PITCH * 0.5)
		2:
			m.start_position = base + Vector2(CityChunks.PITCH * 0.5, 0.0)
		_:
			m.start_position = base + Vector2(CityChunks.PITCH * 0.5, CityChunks.PITCH)
	var tdx := 0
	var tdy := 0
	while tdx == 0 and tdy == 0:
		tdx = rng.randi_range(-3, 3)
		tdy = rng.randi_range(-3, 3)
	var tkey := key + Vector2i(tdx, tdy)
	m.target_position = Vector2(float(tkey.x) * CityChunks.PITCH + CityChunks.PITCH * 0.5, float(tkey.y) * CityChunks.PITCH)
	m.start_position = _off_island(m.start_position)
	m.target_position = _off_island(m.target_position)
	var dist := m.start_position.distance_to(m.target_position)
	m.required_rep = 0
	m.heat = 0
	match rng.randi_range(0, 3):
		0:
			m.category = "delivery"
			m.mission_name = "ENTREGA EXPRESSA"
			m.description = "Leve a encomenda ao ponto marcado."
			m.radius = 16.0
			m.time_limit = dist / 17.0 + 14.0
			m.color = Color("2f6bff")
		1:
			m.category = "explore"
			m.mission_name = "RECONHECIMENTO"
			m.description = "Chegue ao ponto marcado do outro lado do bairro."
			m.radius = 18.0
			m.color = Color("4fd1ff")
		2:
			m.category = "speed"
			m.mission_name = "ZONA DE VELOCIDADE"
			m.description = "Passe pela zona a mais de 150 km/h."
			m.radius = 95.0
			m.speed_target = 150.0
			m.color = Color("ffb01a")
		_:
			m.category = "drift"
			m.mission_name = "ENCONTRO DE DRIFT"
			m.description = "Some 6.000 pontos de derrapagem perto do ponto marcado."
			m.radius = 130.0
			m.drift_target = 6000
			m.time_limit = 60.0
			m.color = Color("a44bff")
	m.reward_money = int(220.0 + dist * 1.5)
	m.reward_rep = int(10.0 + dist * 0.06)
	return m

## A job point that lands in the middle of a roundabout island moves to the ring
## lane, so the marker and its beam stay on the tarmac.
func _off_island(p: Vector2) -> Vector2:
	if CityChunks.feature_for(CityChunks.chunk_of(p)) != "rotary":
		return p
	var node := Vector2(CityChunks.nearest_road(p.x), CityChunks.nearest_road(p.y))
	if p.distance_to(node) < CityChunks.ROTARY_RING * 0.7:
		return p + Vector2(0.0, CityChunks.ROTARY_RING)
	return p

func _generated_count() -> int:
	var n := 0
	for item in missions:
		if (item as Mission).generated:
			n += 1
	return n

func _has_mission_at(key: Vector2i) -> bool:
	for item in missions:
		var m := item as Mission
		if m.generated and m.chunk_key == key:
			return true
	return false

func _prune_generated(center: Vector2i) -> void:
	var kept: Array = []
	for item in missions:
		var m := item as Mission
		if not m.generated or m == active:
			kept.append(m)
			continue
		var far := maxi(absi(m.chunk_key.x - center.x), absi(m.chunk_key.y - center.y)) > GEN_KEEP
		if far:
			_remove_marker(m.id)
		else:
			kept.append(m)
	missions = kept

func _add_marker(m: Mission) -> void:
	var marker := MissionMarker.new()
	marker.name = "Mission_" + m.id
	ground.add_child(marker)
	marker.setup(m.start_position, m.color, m.category)
	marker.done = GameState.mission_done(m.id)
	_markers.append({"mission": m, "node": marker})

func _remove_marker(id: String) -> void:
	for i in range(_markers.size() - 1, -1, -1):
		var entry: Dictionary = _markers[i]
		if (entry["mission"] as Mission).id == id:
			var node := entry["node"] as Node
			if is_instance_valid(node):
				node.queue_free()
			_markers.remove_at(i)

func _check_proximity() -> void:
	if races != null and races.is_busy():
		_near = null
		_clear_prompt()
		return
	var best: Mission = null
	var best_d := START_RADIUS
	for item in missions:
		var m := item as Mission
		if GameState.mission_done(m.id) or GameState.reputation < m.required_rep:
			continue
		var d := player.position.distance_to(m.start_position)
		if d < best_d:
			best = m
			best_d = d
	_near = best
	var text := ""
	if best != null:
		text = "E   INICIAR   " + best.mission_name + "  (" + best.label() + ")"
	if prompt_hub != null and prompt_hub.has_method("request"):
		prompt_hub.request("mission", text, best_d if best != null else INF)
	if best != null and Input.is_action_just_pressed("interact"):
		var race_closer := races != null and races.near_distance() < best_d
		if not race_closer:
			begin(best)

func begin(m: Mission) -> void:
	if state != State.FREE:
		return
	active = m
	state = State.ACTIVE
	timer = 0.0
	_done_wait = 0.0
	_speed_hold = 0.0
	_drift_start = drift.total if drift != null else 0
	_clear_prompt()
	_spawn_target(m)
	if m.category == "escape" and police != null:
		police.set_heat(maxi(m.heat, 1))
	if hud != null and hud.has_method("toast"):
		hud.toast(m.label() + "   " + m.mission_name)
	_update_objective()

func start_by_id(id: String) -> void:
	for item in missions:
		if (item as Mission).id == id:
			begin(item)
			return

func _spawn_target(m: Mission) -> void:
	if _target_marker != null and is_instance_valid(_target_marker):
		_target_marker.queue_free()
		_target_marker = null
	if m.category == "escape" or m.target_position == m.start_position:
		return
	_target_marker = MissionMarker.new()
	_target_marker.name = "MissionTarget"
	ground.add_child(_target_marker)
	_target_marker.setup(m.target_position, m.color, m.category, true)

func _tick(delta: float) -> void:
	if active == null:
		return
	timer += delta
	if active.time_limit > 0.0 and timer >= active.time_limit and active.category != "escape":
		_finish(false, "TEMPO ESGOTADO")
		return
	var result := _check_goal(delta)
	if result == 1:
		_finish(true, "MISSAO COMPLETA")
		return
	if result == -1:
		_finish(false, "MISSAO FALHOU")
		return
	_update_objective()

## 1 = success, -1 = failure, 0 = still running.
func _check_goal(delta: float) -> int:
	var to_target := player.position.distance_to(active.target_position)
	match active.category:
		"delivery", "explore":
			if to_target < active.radius:
				return 1
		"speed":
			if to_target < active.radius and player.speed_kmh() >= active.speed_target:
				_speed_hold += delta
				if _speed_hold >= 2.0:
					return 1
			else:
				_speed_hold = 0.0
		"drift":
			if to_target < active.radius and drift != null and drift.total - _drift_start >= active.drift_target:
				return 1
		"escape":
			if police != null and police.wanted == 0:
				return 1
			if active.time_limit > 0.0 and timer >= active.time_limit:
				return -1
	return 0

func _update_objective() -> void:
	if active == null or hud == null or not hud.has_method("set_objective"):
		return
	var text := active.mission_name
	var to_target := player.position.distance_to(active.target_position)
	match active.category:
		"delivery", "explore":
			text += "   %d m" % int(to_target)
			if active.time_limit > 0.0:
				text += "   %ds" % int(maxf(active.time_limit - timer, 0.0))
		"speed":
			text += "   %d / %d KM/H" % [int(player.speed_kmh()), int(active.speed_target)]
			if to_target > active.radius:
				text += "   VA PARA A ZONA"
		"drift":
			var gained := (drift.total - _drift_start) if drift != null else 0
			text += "   %s / %s" % [_group(gained), _group(active.drift_target)]
			if to_target > active.radius:
				text += "   VA PARA A AREA"
			if active.time_limit > 0.0:
				text += "   %ds" % int(maxf(active.time_limit - timer, 0.0))
		"escape":
			var level := police.wanted if police != null else 0
			text += "   PROCURADO %d" % level
	progress_text = text
	hud.set_objective(text)

func _finish(success: bool, reason: String) -> void:
	var m := active
	state = State.DONE
	_done_wait = 0.0
	if _target_marker != null and is_instance_valid(_target_marker):
		_target_marker.queue_free()
		_target_marker = null
	if m.category == "escape" and police != null:
		police.clear_wanted()
	if hud != null and hud.has_method("set_objective"):
		hud.set_objective("")
	if success and m != null:
		GameState.complete_mission(m.id)
		GameState.add_money(m.reward_money)
		GameState.add_reputation(m.reward_rep)
		_mark_done(m.id)
		if hud != null and hud.has_method("toast"):
			hud.toast("%s   +R$ %d   +%d REP   [E]" % [reason, m.reward_money, m.reward_rep])
	else:
		if hud != null and hud.has_method("toast"):
			hud.toast(reason + "   [E]")
	active = null

func _mark_done(id: String) -> void:
	for item in _markers:
		var entry: Dictionary = item
		var m: Mission = entry["mission"]
		if m.id == id:
			(entry["node"] as MissionMarker).done = true

func _close() -> void:
	state = State.FREE
	_near = null
	_clear_prompt()

func abort(reason: String) -> void:
	if state == State.FREE:
		return
	if active != null and active.category == "escape" and police != null:
		police.clear_wanted()
	if _target_marker != null and is_instance_valid(_target_marker):
		_target_marker.queue_free()
		_target_marker = null
	state = State.FREE
	active = null
	_near = null
	if hud != null and hud.has_method("set_objective"):
		hud.set_objective("")
	_clear_prompt()
	if hud != null and hud.has_method("toast"):
		hud.toast(reason)

func _clear_prompt() -> void:
	if prompt_hub != null and prompt_hub.has_method("clear"):
		prompt_hub.clear("mission")

func _on_police_busted() -> void:
	if state == State.ACTIVE and active != null and active.category == "escape":
		_finish(false, "VOCE FOI PRESO")

func _on_police_escaped() -> void:
	if state == State.ACTIVE and active != null and active.category == "escape":
		_finish(true, "FUGA CONCLUIDA")

## Marker positions and colors for the minimap.
func map_points() -> Array:
	var out: Array = []
	for item in _markers:
		var entry: Dictionary = item
		var m: Mission = entry["mission"]
		out.append({"pos": m.start_position, "color": m.color, "done": GameState.mission_done(m.id), "generated": m.generated})
	if state == State.ACTIVE and active != null and active.category != "escape":
		out.append({"pos": active.target_position, "color": active.color, "done": false, "target": true, "generated": active.generated})
	return out

## Street route of the active mission, starting at the car, for the minimap.
func map_route() -> Array:
	if state != State.ACTIVE or active == null or active.category == "escape":
		return []
	if player == null or not is_instance_valid(player):
		return []
	var target := active.target_position
	if target == _route_target and not _route_cache.is_empty() and player.position.distance_squared_to(_route_from) < 36.0:
		var cached: Array = [player.position]
		for i in range(1, _route_cache.size()):
			cached.append(_route_cache[i])
		return cached
	_route_target = target
	_route_from = player.position
	_route_cache = CityChunks.street_path(player.position, target)
	var out: Array = [player.position]
	for p in _route_cache:
		out.append(p)
	return out

func route_tint() -> Color:
	if active != null:
		return active.color
	return Color("ffd166")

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
