extends Control

const GAME_STATS = preload("res://scripts/game_stats.gd")
const TROOP_SIZE_UPGRADE_ICON: Texture2D = preload("res://assets/HUD/unit_upgrade_icons/troop_size_upgrade_button.png")
const TROOP_SIZE_UPGRADE_ICON_SELECTED: Texture2D = preload("res://assets/HUD/unit_upgrade_icons/troop_size_upgrade_button_selected.png")

@onready var meta_progression = get_node("/root/MetaProgression")
@onready var scene_router: Node = get_node("/root/SceneRouter")
@onready var start_game_button: Button = $StartGameButton
@onready var stats_button: Button = $StatsButton
@onready var gem_label: Label = $GemLabel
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
@onready var troop_upgrade_icon: TextureRect = $StatsWindow/TroopUpgradeNode/TroopUpgradeIcon
@onready var upgrade_level_label: Label = $StatsWindow/UpgradeLevelLabel
@onready var upgrade_message_label: Label = $StatsWindow/UpgradeMessageLabel
@onready var upgrade_gem_label: Label = $StatsWindow/UpgradeGemLabel
@onready var buy_upgrade_button: Button = $StatsWindow/UpgradeDetails/BuyUpgradeButton


func _ready() -> void:
	start_game_button.pressed.connect(_on_start_game_pressed)
	stats_button.pressed.connect(_on_stats_pressed)
	close_stats_button.pressed.connect(_on_close_stats_pressed)
	buy_upgrade_button.pressed.connect(_on_buy_upgrade_pressed)
	pine_forest_button.pressed.connect(_on_terrain_selected.bind(&"pine_forest"))
	sparse_forest_button.pressed.connect(_on_terrain_selected.bind(&"sparse_forest"))
	start_game_button.visible = true
	stats_button.visible = true
	terrain_popup.visible = false
	stats_window.visible = false
	cost_value.text = ": %d" % GAME_STATS.HALFLING_COST
	cooldown_value.text = ": %.1f" % GAME_STATS.RECRUIT_COOLDOWN
	hp_value.text = ": %d" % GAME_STATS.HALFLING_HP
	defence_value.text = ": %d" % GAME_STATS.HALFLING_DEFENCE
	attack_value.text = ": %d" % GAME_STATS.HALFLING_ATTACK
	_update_meta_ui()


func _update_meta_ui() -> void:
	var level: int = meta_progression.troop_size_level
	gem_label.text = ": %d" % meta_progression.gems
	amount_value.text = ": %d" % meta_progression.get_troop_count()
	upgrade_gem_label.text = "Gems: %d" % meta_progression.gems
	upgrade_level_label.text = "Troop Size: Level %d/%d" % [level, GAME_STATS.TROOP_SIZE_MAX_LEVEL]
	buy_upgrade_button.disabled = level >= GAME_STATS.TROOP_SIZE_MAX_LEVEL
	buy_upgrade_button.text = "Max" if level >= GAME_STATS.TROOP_SIZE_MAX_LEVEL else "Buy"
	troop_upgrade_icon.texture = TROOP_SIZE_UPGRADE_ICON_SELECTED if level > 0 else TROOP_SIZE_UPGRADE_ICON
	for i in range(GAME_STATS.TROOP_SIZE_MAX_LEVEL):
		var node: Panel = get_node("StatsWindow/TroopLevel%d" % (i + 1)) as Panel
		node.modulate = Color(0.55, 0.85, 0.55) if level > i else Color(1, 1, 1)


func _on_start_game_pressed() -> void:
	start_game_button.visible = false
	stats_button.visible = false
	stats_window.visible = false
	terrain_popup.visible = true


func _on_stats_pressed() -> void:
	upgrade_message_label.text = ""
	_update_meta_ui()
	stats_window.visible = true


func _on_close_stats_pressed() -> void:
	stats_window.visible = false


func _on_buy_upgrade_pressed() -> void:
	if meta_progression.purchase_troop_size():
		upgrade_message_label.text = "Troop Size upgraded!"
	elif meta_progression.troop_size_level >= GAME_STATS.TROOP_SIZE_MAX_LEVEL:
		upgrade_message_label.text = "Maximum level reached"
	else:
		upgrade_message_label.text = "Not enough gems! Need %d" % GAME_STATS.TROOP_SIZE_UPGRADE_COST
	_update_meta_ui()


func _on_terrain_selected(terrain: StringName) -> void:
	scene_router.call("start_level", terrain)
