class_name Mission
extends RefCounted
## One open-world mission. Built from Data/missions.json or generated per city cell.

var id := ""
var mission_name := ""
var category := "delivery"
var description := ""
var start_position := Vector2.ZERO
var target_position := Vector2.ZERO
var radius := 18.0
var time_limit := 0.0
var speed_target := 0.0
var drift_target := 0
var heat := 0
var reward_money := 500
var reward_rep := 25
var required_rep := 0
var color := Color("2f6bff")
var generated := false
var chunk_key := Vector2i.ZERO
var route: Array = []

static func from_dict(d: Dictionary) -> Mission:
	var m := Mission.new()
	m.id = str(d.get("id", ""))
	m.mission_name = str(d.get("name", m.id)).to_upper()
	m.category = str(d.get("category", "delivery"))
	m.description = str(d.get("description", ""))
	var s: Array = d.get("start", [0.0, 0.0])
	m.start_position = Vector2(float(s[0]), float(s[1]))
	var t: Array = d.get("target", d.get("start", [0.0, 0.0]))
	m.target_position = Vector2(float(t[0]), float(t[1]))
	m.radius = float(d.get("radius", 18.0))
	m.time_limit = float(d.get("time_limit", 0.0))
	m.speed_target = float(d.get("speed_target", 0.0))
	m.drift_target = int(d.get("drift_target", 0))
	m.heat = int(d.get("heat", 0))
	m.reward_money = int(d.get("reward_money", 500))
	m.reward_rep = int(d.get("reward_rep", 25))
	m.required_rep = int(d.get("required_rep", 0))
	m.color = Color(str(d.get("color", "2f6bff")))
	return m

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

func label() -> String:
	match category:
		"delivery":
			return "ENTREGA"
		"speed":
			return "VELOCIDADE"
		"drift":
			return "DRIFT"
		"escape":
			return "FUGA"
		"explore":
			return "EXPLORACAO"
	return "MISSAO"