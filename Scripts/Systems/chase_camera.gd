class_name ChaseCamera
extends Camera2D
## Semi-fixed isometric camera: never rotates with the car, leads the road ahead,
## pulls back with speed, shakes on impacts.

@export var target: Vehicle
@export var follow_speed := 7.5
@export var look_ahead := 0.22
@export var zoom_idle := 0.94
@export var zoom_fast := 0.76
@export var vertical_bias := 62.0

var _shake := 0.0
var _drift := 0.0
var _placed := false
var _was_boosting := false
var _kick := 0.0

func _ready() -> void:
	process_priority = 100
	anchor_mode = Camera2D.ANCHOR_MODE_DRAG_CENTER
	position_smoothing_enabled = false
	rotation = 0.0

func set_target(v: Vehicle) -> void:
	target = v
	if v != null and not v.crashed.is_connected(_on_crash):
		v.crashed.connect(_on_crash)
	_placed = false

## Puts the camera straight on the target. Used when the car spawns, so the very
## first drawn frame is already framed on it instead of waiting for `_process`.
func snap() -> void:
	if target == null or not is_instance_valid(target):
		return
	position = IsoSpace.from_plan(target.position) + Vector2(0.0, -vertical_bias)
	zoom = Vector2(zoom_idle, zoom_idle)
	_placed = true

func _on_crash(strength: float) -> void:
	_shake = maxf(_shake, strength * 18.0)

func _process(delta: float) -> void:
	if target == null or not is_instance_valid(target):
		return
	var car := IsoSpace.from_plan(target.position)
	var vel := IsoSpace.to_screen(Vector3(target.velocity.x, target.velocity.y, 0.0))
	var desired := car + vel * look_ahead + Vector2(0.0, -vertical_bias)
	if not _placed:
		position = desired
		_placed = true
	else:
		position = position.lerp(desired, 1.0 - exp(-follow_speed * delta))

	var speed_t := target.speed_ratio()
	if target.boosting and not _was_boosting:
		_kick = 1.0
	_was_boosting = target.boosting
	_kick = maxf(0.0, _kick - delta * 2.2)
	var wanted := lerpf(zoom_idle, zoom_fast, speed_t) - 0.045 * _kick
	var z := lerpf(zoom.x, wanted, 1.0 - exp(-2.4 * delta))
	zoom = Vector2(z, z)

	_shake = maxf(0.0, _shake - delta * 70.0)
	# Only a real slide moves the camera: a lane change keeps the frame steady.
	var drift_target := 0.0
	if target.drifting:
		drift_target = clampf((target.slip - 2.0) / 12.0, 0.0, 1.0) * 2.2
	_drift = lerpf(_drift, drift_target, 1.0 - exp(-5.0 * delta))
	var amount := _shake + _drift
	if amount > 0.05:
		offset = Vector2(randf_range(-amount, amount), randf_range(-amount, amount))
	else:
		offset = Vector2.ZERO
