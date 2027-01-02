extends Control

const GAME_STATS = preload("res://scripts/game_stats.gd")
const MAIN_SCENE: PackedScene = preload("res://scenes/main.tscn")

@onready var start_game_button: Button = $StartGameButton
@onready var stats_button: Button = $StatsButton
@onready var terrain_popup: Panel = $TerrainPopup
@onready var pine_forest_button: Button = $TerrainPopup/PineForestButton
@onready var sparse_forest_button: Button = $TerrainPopup/SparseForestButton
@onready var stats_window: Panel = $StatsWindow
@onready var close_stats_button: Button = $StatsWindow/CloseStatsButton
@onready var cost_value: Label = $StatsWindow/CostValue
@onready var amount_value: Label = $StatsWindow/AmountValue
@onready var cooldown_value: Label = $StatsWindow/CooldownValue
@onready var hp_value: Label = $StatsWindow/HPValue
@onready var defence_value: Label = $StatsWindow/DefenceValue
@onready var attack_value: Label = $StatsWindow/AttackValue


func _ready() -> void:
	start_game_button.pressed.connect(_on_start_game_pressed)
	stats_button.pressed.connect(_on_stats_pressed)
	close_stats_button.pressed.connect(_on_close_stats_pressed)
	pine_forest_button.pressed.connect(_on_terrain_selected.bind(&"pine_forest"))
	sparse_forest_button.pressed.connect(_on_terrain_selected.bind(&"sparse_forest"))
	start_game_button.visible = true
	stats_button.visible = true
	terrain_popup.visible = false
	stats_window.visible = false
	cost_value.text = ": %d" % GAME_STATS.HALFLING_COST
	amount_value.text = ": %d" % GAME_STATS.HALFLINGS_PER_RECRUIT
	cooldown_value.text = ": %.1f" % GAME_STATS.RECRUIT_COOLDOWN
	hp_value.text = ": %d" % GAME_STATS.HALFLING_HP
	defence_value.text = ": %d" % GAME_STATS.HALFLING_DEFENCE
	attack_value.text = ": %d" % GAME_STATS.HALFLING_ATTACK


func _on_start_game_pressed() -> void:
	start_game_button.visible = false
	stats_button.visible = false
	stats_window.visible = false
	terrain_popup.visible = true


func _on_stats_pressed() -> void:
	stats_window.visible = true


func _on_close_stats_pressed() -> void:
	stats_window.visible = false


func _on_terrain_selected(terrain: StringName) -> void:
	visible = false
	var game: Node = MAIN_SCENE.instantiate()
	game.call("configure_terrain", terrain)
	get_tree().root.add_child(game)
	get_tree().current_scene = game
	queue_free()
