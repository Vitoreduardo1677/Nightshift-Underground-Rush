extends Node
## Autoload: persistent player progression. Owns money, reputation, garage assets.

signal money_changed(amount: int)
signal reputation_changed(amount: int)

const SAVE_PATH := "user://nightshift_save.json"

var money: int = 2500
var reputation: int = 0
var selected_car: String = "stalker_gt"
var owned_cars: Array = ["stalker_gt"]
var best_times: Dictionary = {}
var completed_missions: Array = []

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
	money_changed.emit(money)
	reputation_changed.emit(reputation)

func mission_done(id: String) -> bool:
	return completed_missions.has(id)

func complete_mission(id: String) -> void:
	if not completed_missions.has(id):
		completed_missions.append(id)
		save_game()
