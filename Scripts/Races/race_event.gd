class_name RaceEvent
extends RefCounted
## One race definition. Built from Data/races.json so new events are data only.

var id := ""
var event_name := ""
var category := "circuit"
var start_position := Vector2.ZERO
var start_heading := 0.0
var checkpoints: Array = []
var laps := 1
var time_limit := 0.0
var difficulty := 1
var reward_money := 500
var reward_rep := 25
var required_rep := 0
var opponents := 3
var color := Color("ff2d55")

static func from_dict(d: Dictionary) -> RaceEvent:
	var e := RaceEvent.new()
	e.id = str(d.get("id", ""))
	e.event_name = str(d.get("name", e.id)).to_upper()
	e.category = str(d.get("category", "circuit"))
	var sp: Array = d.get("start", [0.0, 0.0])
	e.start_position = Vector2(float(sp[0]), float(sp[1]))
	e.start_heading = deg_to_rad(float(d.get("heading", 0.0)))
	for c in d.get("checkpoints", []):
		var p: Array = c
		e.checkpoints.append(Vector2(float(p[0]), float(p[1])))
	e.laps = int(d.get("laps", 1))
	e.time_limit = float(d.get("time_limit", 0.0))
	e.difficulty = int(d.get("difficulty", 1))
	e.reward_money = int(d.get("reward_money", 500))
	e.reward_rep = int(d.get("reward_rep", 25))
	e.required_rep = int(d.get("required_rep", 0))
	e.opponents = int(d.get("opponents", 3))
	e.color = Color(str(d.get("color", "ff2d55")))
	return e

static func load_catalog(path: String) -> Array:
	var out: Array = []
	if not FileAccess.file_exists(path):
		return out
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null:
		return out
	var parsed = JSON.parse_string(f.get_as_text())
	f.close()
	if typeof(parsed) != TYPE_ARRAY:
		return out
	for item in parsed:
		if typeof(item) == TYPE_DICTIONARY:
			out.append(from_dict(item))
	return out

func route() -> Array:
	var points: Array = [start_position]
	for c in checkpoints:
		points.append(c)
	return points

func label() -> String:
	match category:
		"circuit":
			return "CIRCUITO"
		"sprint":
			return "SPRINT"
		"drag":
			return "ARRANCADA"
		"time_attack":
			return "CONTRA O RELOGIO"
		"drift":
			return "DRIFT CHALLENGE"
	return "CORRIDA"
