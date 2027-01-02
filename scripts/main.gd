extends Node2D

const TROOP_SCENE: PackedScene = preload("res://scenes/troop.tscn")
const BUILDING_SCENE: PackedScene = preload("res://scenes/building.tscn")
const BUSH_VARIANTS: Array[Texture2D] = [
	preload("res://assets/terrain/background_terrain/bush1.png"),
	preload("res://assets/terrain/background_terrain/bush2.png"),
	preload("res://assets/terrain/background_terrain/bush3.png"),
]
const SIDE_BUSH_TEXTURE: Texture2D = preload("res://assets/terrain/ground_terrain/bush_ground1.png")

const HALFLING_COST: int = 20
const HALFLINGS_PER_RECRUIT: int = 3
const STARTING_MONEY: int = 0
const PLAYER_INCOME: float = 2.5
const RECRUIT_COOLDOWN: float = 3.0

const SPRITE_SCALE: float = 0.32
const WORLD_WIDTH: float = 3840.0
const GROUND_Y: float = 570.0
const GROUND_LINE_Y: float = 500.0
const PATH_Y_MIN: float = GROUND_Y - 40.0
const PATH_Y_MAX: float = GROUND_Y + 40.0
const BUSH_SPACING: float = 320.0
const BUSH_Y: float = GROUND_LINE_Y
const SIDE_BUSHES_PER_SIDE: int = 9
const UPPER_SIDE_BUSH_BASE_MIN: float = GROUND_Y - 40.0
const UPPER_SIDE_BUSH_BASE_MAX: float = GROUND_Y -40.0
const LOWER_SIDE_BUSH_BASE_MIN: float = PATH_Y_MAX + 40.0
const LOWER_SIDE_BUSH_BASE_MAX: float = PATH_Y_MAX + 40.0
const LOWER_SIDE_BUSH_Z_INDEX: int = 100
const LANE_Y_MIN: float = PATH_Y_MIN + 10.0
const LANE_Y_MAX: float = PATH_Y_MAX - 10.0
const PLAYER_BUILDING_X: float = 200.0
const ENEMY_BUILDING_X: float = WORLD_WIDTH - 200.0
const BUILDING_Y: float = GROUND_Y + 20.0

var player_money: float = STARTING_MONEY
var game_active: bool = true
var player_building: Node2D = null
var enemy_building: Node2D = null
var recruit_cooldown_timer: float = 0.0

@onready var bush_container: Node2D = $BushContainer
@onready var side_bush_container: Node2D = $SideBushContainer
@onready var troop_container: Node2D = $TroopContainer
@onready var money_label: Label = $UI/MoneyLabel
@onready var recruit_button: TextureButton = $UI/RecruitButton
@onready var recruit_cooldown_overlay: ColorRect = $UI/RecruitButton/CooldownOverlay
@onready var recruit_cost_label: Label = $UI/RecruitCostLabel
@onready var message_label: Label = $UI/MessageLabel
@onready var game_over_panel: Panel = $UI/GameOverPanel
@onready var game_over_label: Label = $UI/GameOverPanel/GameOverLabel
@onready var enemy_ai: Node = $EnemyAI


func _ready() -> void:
	_spawn_bushes()
	_spawn_side_bushes()
	_spawn_buildings()
	enemy_ai.setup(self)
	enemy_ai.spawn_troop.connect(_on_ai_spawn_troop)
	recruit_button.pressed.connect(_on_recruit_pressed)
	game_over_panel.visible = false
	recruit_cost_label.text = ": %d" % HALFLING_COST
	_update_money_label()
	message_label.text = "Recruit halfling militia to defend your longhouse!"


func _process(delta: float) -> void:
	if not game_active:
		return
	player_money += PLAYER_INCOME * delta
	_update_money_label()

	if recruit_cooldown_timer > 0.0:
		recruit_cooldown_timer = max(recruit_cooldown_timer - delta, 0.0)
		recruit_button.disabled = recruit_cooldown_timer > 0.0
		_update_cooldown_overlay()


func _update_cooldown_overlay() -> void:
	var cooldown_progress: float = 1.0 - recruit_cooldown_timer / RECRUIT_COOLDOWN
	recruit_cooldown_overlay.visible = recruit_cooldown_timer > 0.0
	recruit_cooldown_overlay.offset_top = recruit_button.size.y * cooldown_progress


func _spawn_bushes() -> void:
	var bush_count: int = int(WORLD_WIDTH / BUSH_SPACING)
	for i in range(bush_count):
		var texture: Texture2D = BUSH_VARIANTS[randi() % BUSH_VARIANTS.size()]
		var texture_size: Vector2 = texture.get_size()
		var half_width: float = texture_size.x * SPRITE_SCALE * 0.5
		var slot_start: float = float(i) * BUSH_SPACING
		var x_pos: float = randf_range(slot_start + half_width, slot_start + BUSH_SPACING - half_width)
		var bush := Sprite2D.new()
		bush.texture = texture
		bush.scale = Vector2(SPRITE_SCALE, SPRITE_SCALE)
		bush.position = Vector2(x_pos, BUSH_Y)
		bush_container.add_child(bush)


func _spawn_side_bushes() -> void:
	var texture_size: Vector2 = SIDE_BUSH_TEXTURE.get_size()
	var half_width: float = texture_size.x * SPRITE_SCALE * 0.5
	var half_height: float = texture_size.y * SPRITE_SCALE * 0.5
	var slot_width: float = WORLD_WIDTH / float(SIDE_BUSHES_PER_SIDE)
	for side in range(2):
		for i in range(SIDE_BUSHES_PER_SIDE):
			var slot_start: float = float(i) * slot_width
			var x_pos: float = randf_range(slot_start + half_width, slot_start + slot_width - half_width)
			var base_y: float = 0.0
			if side == 0:
				base_y = randf_range(UPPER_SIDE_BUSH_BASE_MIN, UPPER_SIDE_BUSH_BASE_MAX)
			else:
				base_y = randf_range(LOWER_SIDE_BUSH_BASE_MIN, LOWER_SIDE_BUSH_BASE_MAX)
			var bush := Sprite2D.new()
			bush.texture = SIDE_BUSH_TEXTURE
			bush.scale = Vector2(SPRITE_SCALE, SPRITE_SCALE)
			if side == 1:
				bush.z_index = LOWER_SIDE_BUSH_Z_INDEX
			bush.position = Vector2(x_pos, base_y - half_height)
			side_bush_container.add_child(bush)


func _spawn_buildings() -> void:
	player_building = BUILDING_SCENE.instantiate()
	add_child(player_building)
	move_child(player_building, troop_container.get_index())
	player_building.position = Vector2(PLAYER_BUILDING_X, BUILDING_Y)
	player_building.setup(0, 500)
	player_building.destroyed.connect(_on_building_destroyed)

	enemy_building = BUILDING_SCENE.instantiate()
	add_child(enemy_building)
	move_child(enemy_building, troop_container.get_index())
	enemy_building.position = Vector2(ENEMY_BUILDING_X, BUILDING_Y)
	enemy_building.setup(1, 500)
	enemy_building.destroyed.connect(_on_building_destroyed)


func _on_recruit_pressed() -> void:
	if not game_active:
		return
	if recruit_cooldown_timer > 0.0:
		return
	if player_money < HALFLING_COST:
		message_label.text = "Not enough money! Need %dg" % HALFLING_COST
		return

	player_money -= HALFLING_COST
	recruit_cooldown_timer = RECRUIT_COOLDOWN
	recruit_button.disabled = true
	_update_cooldown_overlay()
	_update_money_label()
	message_label.text = "Halfling militia recruited!"

	for i in range(HALFLINGS_PER_RECRUIT):
		var offset: float = (i - 1) * 25.0
		var lane_y: float = randf_range(LANE_Y_MIN, LANE_Y_MAX)
		_spawn_troop(0, PLAYER_BUILDING_X + 60 + offset, lane_y)


func _on_ai_spawn_troop(team: int) -> void:
	if not game_active:
		return
	var offset: float = randf_range(-30.0, 30.0)
	var lane_y: float = randf_range(LANE_Y_MIN, LANE_Y_MAX)
	_spawn_troop(team, ENEMY_BUILDING_X - 60 + offset, lane_y)


func _spawn_troop(team: int, x_pos: float, lane_y: float) -> void:
	var troop := TROOP_SCENE.instantiate()
	troop_container.add_child(troop)
	troop.position.x = x_pos
	var target_building: Node2D = enemy_building if team == 0 else player_building
	troop.setup(team, lane_y, target_building)


func _update_money_label() -> void:
	money_label.text = ": %d" % int(player_money)


func _on_building_destroyed(building: Node2D) -> void:
	if not game_active:
		return
	game_active = false
	enemy_ai.ai_active = false
	game_over_panel.visible = true

	if building == enemy_building:
		game_over_label.text = "VICTORY!\nThe enemy camp is destroyed!"
		game_over_label.add_theme_color_override("font_color", Color.GREEN)
	else:
		game_over_label.text = "DEFEAT...\nYour longhouse has fallen."
		game_over_label.add_theme_color_override("font_color", Color.RED)
