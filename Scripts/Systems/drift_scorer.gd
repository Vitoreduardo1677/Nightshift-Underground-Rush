class_name DriftScorer
extends Node
## Drift chain scoring. Values are tunable here so events can reuse the same rules.

signal banked(score: int, total: int, multiplier: float)
signal lost(score: int)

@export var min_slip := 2.6
@export var min_speed := 8.0
@export var points_per_unit := 0.95
@export var combo_step := 0.4
@export var combo_interval := 1.4
@export var max_multiplier := 6.0
@export var bank_delay := 1.0
@export var lose_chain_on_crash := true

var vehicle: Vehicle
var total: int = 0
var chain: float = 0.0
var multiplier: float = 1.0

var _chain_time := 0.0
var _clean_time := 0.0
var _sliding := false

func _ready() -> void:
	set_process(true)

func _process(delta: float) -> void:
	if vehicle == null or not is_instance_valid(vehicle):
		return
	var speed := vehicle.velocity.length()
	# Vehicle.drifting already requires a real slide angle, sustained: a lane change
	# or a gentle corner never starts a drift chain.
	var sliding := vehicle.drifting and speed > min_speed and vehicle.slip > min_slip
	if sliding:
		_sliding = true
		_clean_time = 0.0
		_chain_time += delta
		chain += vehicle.slip * speed * delta * points_per_unit
		multiplier = minf(max_multiplier, 1.0 + floorf(_chain_time / combo_interval) * combo_step)
	else:
		if _sliding:
			_clean_time += delta
			if _clean_time >= bank_delay:
				_bank()

func _bank() -> void:
	_sliding = false
	if chain < 1.0:
		_reset_chain()
		return
	var score := int(round(chain * multiplier))
	total += score
	banked.emit(score, total, multiplier)
	_reset_chain()

func _reset_chain() -> void:
	chain = 0.0
	multiplier = 1.0
	_chain_time = 0.0
	_clean_time = 0.0
	_sliding = false

func on_crash() -> void:
	if lose_chain_on_crash and chain > 1.0:
		lost.emit(int(round(chain * multiplier)))
		_reset_chain()

func chain_score() -> int:
	return int(round(chain * multiplier))
