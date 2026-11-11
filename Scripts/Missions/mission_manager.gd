class_name MissionManager
extends Node
## Open-world missions from Data/missions.json: delivery, speed, drift, escape
## and exploration. Uses the shared prompt hub so races and missions never clash.

enum State { FREE, ACTIVE, DONE }

const MISSIONS_PATH := "res://Data/missions.json"
const START_RADIUS := 18.0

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
		var marker := MissionMarker.new()
		marker.name = "Mission_" + m.id
		ground.add_child(marker)
		marker.setup(m.start_position, m.color, m.category)
		marker.done = GameState.mission_done(m.id)
		_markers.append({"mission": m, "node": marker})
	if police != null:
		police.busted.connect(_on_police_busted)
		police.escaped.connect(_on_police_escaped)

func is_busy() -> bool:
	return state != State.FREE

func near_distance() -> float:
	if state != State.FREE or _near == null:
		return INF
	return player.position.distance_to(_near.start_position)

func _process(delta: float) -> void:
	if player == null or not is_instance_valid(player):
		return
	match state:
		State.FREE:
			_check_proximity()
		State.ACTIVE:
			_tick(delta)
		State.DONE:
			_done_wait += delta
			if _done_wait > 0.8 and (Input.is_action_just_pressed("interact") or _done_wait > 4.0):
				_close()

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
			if drift != null and drift.total - _drift_start >= active.drift_target:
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
	var text := active.label() + "  " + active.mission_name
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
		out.append({"pos": m.start_position, "color": m.color, "done": GameState.mission_done(m.id)})
	if state == State.ACTIVE and active != null and active.category != "escape":
		out.append({"pos": active.target_position, "color": active.color, "done": false, "target": true})
	return out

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
