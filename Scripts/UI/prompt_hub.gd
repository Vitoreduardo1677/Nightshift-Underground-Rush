class_name PromptHub
extends Node
## One shared interaction prompt: races and missions both request it and the
## nearest one wins, so two events never fight over the same label.

var hud: Node

var _requests: Dictionary = {}
var _shown := ""

func setup(p_hud: Node) -> void:
	hud = p_hud

func request(key: String, text: String, distance: float) -> void:
	_requests[key] = {"text": text, "distance": distance}

func clear(key: String) -> void:
	_requests.erase(key)

func _process(_delta: float) -> void:
	var best := ""
	var best_d := INF
	for key in _requests.keys():
		var entry: Dictionary = _requests[key]
		var text := str(entry["text"])
		if text.is_empty():
			continue
		var d := float(entry["distance"])
		if d < best_d:
			best_d = d
			best = text
	if best == _shown:
		return
	_shown = best
	if hud != null and hud.has_method("set_prompt"):
		hud.set_prompt(best)
