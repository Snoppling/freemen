extends Control

const MAIN_SCENE: PackedScene = preload("res://scenes/main.tscn")

@onready var start_game_button: Button = $StartGameButton
@onready var terrain_popup: Panel = $TerrainPopup
@onready var pine_forest_button: Button = $TerrainPopup/PineForestButton
@onready var sparse_forest_button: Button = $TerrainPopup/SparseForestButton


func _ready() -> void:
	start_game_button.pressed.connect(_on_start_game_pressed)
	pine_forest_button.pressed.connect(_on_terrain_selected.bind(&"pine_forest"))
	sparse_forest_button.pressed.connect(_on_terrain_selected.bind(&"sparse_forest"))
	start_game_button.visible = true
	terrain_popup.visible = false


func _on_start_game_pressed() -> void:
	start_game_button.visible = false
	terrain_popup.visible = true


func _on_terrain_selected(terrain: StringName) -> void:
	visible = false
	var game: Node = MAIN_SCENE.instantiate()
	game.call("configure_terrain", terrain)
	get_tree().root.add_child(game)
	get_tree().current_scene = game
	queue_free()
