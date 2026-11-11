extends Node2D
## Entry point: shows the title screen, then hands over to Night City.

const MENU_SCENE := preload("res://Scenes/UI/main_menu.tscn")
const WORLD_SCENE := "res://Scenes/World/night_city.tscn"

func _ready() -> void:
	var layer := CanvasLayer.new()
	layer.name = "MenuLayer"
	add_child(layer)
	var menu := MENU_SCENE.instantiate()
	layer.add_child(menu)
	menu.start_requested.connect(_on_start)
	menu.quit_requested.connect(_on_quit)

func _on_start() -> void:
	get_tree().paused = false
	get_tree().change_scene_to_file(WORLD_SCENE)

func _on_quit() -> void:
	get_tree().quit()
