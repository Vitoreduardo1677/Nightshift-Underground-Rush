extends Node2D
## Entry point: shows the title screen, then hands over to Night City.

const MENU_SCENE := preload("res://Scenes/UI/main_menu.tscn")
const WORLD_SCENE := preload("res://Scenes/World/night_city.tscn")

var _starting := false
var _menu_layer: CanvasLayer

func _ready() -> void:
	# Arcade cabinet: the exported game owns the whole screen. Debug runs and the
	# editor keep a window, so the game stays easy to work on.
	if not OS.is_debug_build() and DisplayServer.get_name() != "headless":
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN)
	_menu_layer = CanvasLayer.new()
	_menu_layer.name = "MenuLayer"
	add_child(_menu_layer)
	var menu := MENU_SCENE.instantiate()
	_menu_layer.add_child(menu)
	menu.start_requested.connect(_on_start)
	menu.quit_requested.connect(_on_quit)

func _on_start() -> void:
	if _starting:
		return
	_starting = true
	get_tree().paused = false
	# Build the city while the menu is still on screen and drop the menu in the same
	# frame, so the swap goes straight from the title to the map with no black frame
	# and no fade in between.
	var world := WORLD_SCENE.instantiate()
	world.name = "NightCity"
	add_child(world)
	if _menu_layer != null:
		_menu_layer.queue_free()
		_menu_layer = null

func _on_quit() -> void:
	get_tree().quit()
