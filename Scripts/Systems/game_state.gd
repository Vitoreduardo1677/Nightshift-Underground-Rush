extends Node
## Autoload: persistent player progression. Owns money, reputation, garage assets.

signal money_changed(amount: int)
signal reputation_changed(amount: int)

const SAVE_PATH := "user://nightshift_save.json"
const UPGRADE_MAX := 5
const UPGRADE_KEYS := ["engine", "nitro", "turbo", "tires"]
const UPGRADE_NAMES := {
	"engine": "MOTOR",
	"nitro": "NITRO",
	"turbo": "TURBO",
	"tires": "PNEUS",
}
## Price of the first level; each next level costs base * (level + 1).
const UPGRADE_BASE := {
	"engine": 900,
	"nitro": 700,
	"turbo": 1300,
	"tires": 600,
}
## Garage paints, chosen by index and applied to the player's body only.
const PAINTS := [
	{"name": "SANGUE", "color": "c8102e"},
	{"name": "MEIA-NOITE", "color": "141821"},
	{"name": "PRATA CROMO", "color": "c9d2dc"},
	{"name": "AZUL NEON", "color": "2f6bff"},
	{"name": "AMARELO TAXI", "color": "ffb01a"},
	{"name": "VERDE ACIDO", "color": "4dffb0"},
	{"name": "ROXO PULSE", "color": "a44bff"},
	{"name": "ROSA CHICLETE", "color": "ff3ea5"},
	{"name": "CIANO CIRCUITO", "color": "1fb5c9"},
	{"name": "LARANJA CANDENTE", "color": "f2541a"},
]

var money: int = 2500
var reputation: int = 0
var selected_car: String = "stalker_gt"
var owned_cars: Array = ["stalker_gt"]
var best_times: Dictionary = {}
var completed_missions: Array = []
var upgrades := {"engine": 0, "nitro": 0, "turbo": 0, "tires": 0}
var paint_index := 0

func _ready() -> void:
	load_game()

func add_money(amount: int) -> void:
	money = maxi(0, money + amount)
	money_changed.emit(money)
	save_game()

func add_reputation(amount: int) -> void:
	reputation = maxi(0, reputation + amount)
	reputation_changed.emit(reputation)
	save_game()

## Takes money for a garage purchase. Returns false (and spends nothing) when the
## player cannot afford it.
func spend_money(amount: int) -> bool:
	if amount <= 0:
		return true
	if money < amount:
		return false
	money -= amount
	money_changed.emit(money)
	save_game()
	return true

func upgrade_level(key: String) -> int:
	return clampi(int(upgrades.get(key, 0)), 0, UPGRADE_MAX)

func upgrade_cost(key: String) -> int:
	var base := int(UPGRADE_BASE.get(key, 1000))
	return base * (upgrade_level(key) + 1)

## Buys the next level of one part. False when it is maxed or too expensive.
func buy_upgrade(key: String) -> bool:
	if not upgrades.has(key) or upgrade_level(key) >= UPGRADE_MAX:
		return false
	if not spend_money(upgrade_cost(key)):
		return false
	upgrades[key] = upgrade_level(key) + 1
	save_game()
	return true

func paint_color() -> Color:
	return Color(str(PAINTS[clampi(paint_index, 0, PAINTS.size() - 1)]["color"]))

func paint_name() -> String:
	return str(PAINTS[clampi(paint_index, 0, PAINTS.size() - 1)]["name"])

func cycle_paint(step: int) -> void:
	paint_index = posmod(paint_index + step, PAINTS.size())
	save_game()

## Tuning applied on a private copy of the car spec, so traffic and police cars
## keep their stock numbers.
func apply_upgrades(spec: VehicleSpec) -> void:
	if spec == null:
		return
	var e := float(upgrade_level("engine"))
	var n := float(upgrade_level("nitro"))
	var t := float(upgrade_level("turbo"))
	var g := float(upgrade_level("tires"))
	spec.accel *= 1.0 + 0.06 * e
	spec.max_speed *= 1.0 + 0.025 * e
	spec.nitro_capacity *= 1.0 + 0.12 * n
	spec.nitro_recharge *= 1.0 + 0.12 * n
	spec.nitro_accel_mult *= 1.0 + 0.045 * n
	spec.nitro_accel_mult *= 1.0 + 0.07 * t
	spec.nitro_speed_bonus += 0.02 * t
	spec.grip *= 1.0 + 0.05 * g
	spec.drift_grip *= 1.0 + 0.04 * g
	spec.turn_rate_low *= 1.0 + 0.03 * g
	spec.turn_rate_high *= 1.0 + 0.03 * g

func save_game() -> void:
	var file := FileAccess.open(SAVE_PATH, FileAccess.WRITE)
	if file == null:
		return
	var payload := {
		"money": money,
		"reputation": reputation,
		"selected_car": selected_car,
		"owned_cars": owned_cars,
		"best_times": best_times,
		"completed_missions": completed_missions,
		"upgrades": upgrades,
		"paint_index": paint_index,
	}
	file.store_string(JSON.stringify(payload, "\t"))
	file.close()

func load_game() -> void:
	if not FileAccess.file_exists(SAVE_PATH):
		return
	var file := FileAccess.open(SAVE_PATH, FileAccess.READ)
	if file == null:
		return
	var parsed = JSON.parse_string(file.get_as_text())
	file.close()
	if typeof(parsed) != TYPE_DICTIONARY:
		return
	var d: Dictionary = parsed
	money = int(d.get("money", money))
	reputation = int(d.get("reputation", reputation))
	selected_car = str(d.get("selected_car", selected_car))
	var cars = d.get("owned_cars", owned_cars)
	if typeof(cars) == TYPE_ARRAY and (cars as Array).size() > 0:
		owned_cars = cars
	var times = d.get("best_times", {})
	if typeof(times) == TYPE_DICTIONARY:
		best_times = times
	var missions = d.get("completed_missions", [])
	if typeof(missions) == TYPE_ARRAY:
		completed_missions = missions
	var saved_upgrades = d.get("upgrades", {})
	if typeof(saved_upgrades) == TYPE_DICTIONARY:
		for key in UPGRADE_KEYS:
			upgrades[key] = clampi(int(saved_upgrades.get(key, 0)), 0, UPGRADE_MAX)
	paint_index = posmod(int(d.get("paint_index", paint_index)), PAINTS.size())
	money_changed.emit(money)
	reputation_changed.emit(reputation)

func mission_done(id: String) -> bool:
	return completed_missions.has(id)

func complete_mission(id: String) -> void:
	if not completed_missions.has(id):
		completed_missions.append(id)
		save_game()
