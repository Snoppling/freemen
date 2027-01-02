extends Node2D

enum TerrainType { PINE_FOREST, SPARSE_FOREST }

const GAME_STATS = preload("res://scripts/game_stats.gd")
const TROOP_SCRIPT = preload("res://scripts/troop.gd")
const TROOP_SCENE: PackedScene = preload("res://scenes/troop.tscn")
const BUILDING_SCENE: PackedScene = preload("res://scenes/building.tscn")
const BUSH_VARIANTS: Array[Texture2D] = [
	preload("res://assets/terrain/background_terrain/bush1.png"),
	preload("res://assets/terrain/background_terrain/bush2.png"),
	preload("res://assets/terrain/background_terrain/bush3.png"),
]
const PINE_VARIANTS: Array[Texture2D] = [
	preload("res://assets/terrain/background_terrain/pine1.png"),
	preload("res://assets/terrain/background_terrain/pine2.png"),
	preload("res://assets/terrain/background_terrain/pine3.png"),
]
const SIDE_BUSH_TEXTURE: Texture2D = preload("res://assets/terrain/ground_terrain/bush_ground1.png")

const STARTING_MONEY: int = 0

const SPRITE_SCALE: float = 0.32
const WORLD_WIDTH: float = 3840.0
const GROUND_Y: float = 570.0
const GROUND_LINE_Y: float = 500.0
const PATH_Y_MIN: float = GROUND_Y - 40.0
const PATH_Y_MAX: float = GROUND_Y + 40.0
const BUSH_SPACING: float = 320.0
const BUSH_Y: float = GROUND_LINE_Y
const PINE_BACK_SCALE: float = SPRITE_SCALE * 0.9
const PINE_BACK_TINT: Color = Color(0.8, 0.8, 0.8, 1.0)
const PINE_BACK_PARALLAX: float = 0.94
const PINE_Y_OFFSET: float = 10.0
const SPARSE_PINE_CLUSTER_DIVISOR: int = 4
const PINE_CLUSTER_MIN_TREES: int = 1
const PINE_CLUSTER_MAX_TREES: int = 9
const PINE_SPACING_MIN: float = 100.0
const PINE_SPACING_MAX: float = 150.0
const PINE_CLUSTER_JITTER: float = 30.0
const PINE_CLEARING_MIN: float = 180.0
const PINE_CLEARING_MAX: float = 600.0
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
const BUILDING_Z_INDEX: int = 10
const SPAWN_BEHIND_BUILDING_OFFSET: float = 80.0
const SPAWN_TROOP_SPACING: float = 24.0
const WORLD_EDGE_MARGIN: float = 20.0

@export var terrain_type: TerrainType = TerrainType.PINE_FOREST

var current_level_index: int = 0
var player_money: float = STARTING_MONEY
var player_income: float = GAME_STATS.PLAYER_INCOME
var game_active: bool = true
var player_building: Node2D = null
var enemy_building: Node2D = null
var recruit_cooldown_timer: float = 0.0
var parallax_origin_x: float = 0.0
var pending_spawns: Array[Dictionary] = []

@onready var meta_progression = get_node("/root/MetaProgression")
@onready var scene_router: Node = get_node("/root/SceneRouter")
@onready var ui: CanvasLayer = $UI
@onready var pine_back_container: Node2D = $PineBackContainer
@onready var pine_front_container: Node2D = $PineFrontContainer
@onready var bush_container: Node2D = $BushContainer
@onready var side_bush_container: Node2D = $SideBushContainer
@onready var troop_container: Node2D = $TroopContainer
@onready var camera_2d: Camera2D = $Camera2D
@onready var money_label: Label = $UI/MoneyLabel
@onready var gem_label: Label = $UI/GemLabel
@onready var settings_button: TextureButton = $UI/SettingsButton
@onready var settings_panel: Panel = $UI/SettingsPanel
@onready var resume_button: Button = $UI/SettingsPanel/ResumeButton
@onready var surrender_button: Button = $UI/SettingsPanel/SurrenderButton
@onready var settings_main_menu_button: Button = $UI/SettingsPanel/MainMenuButton
@onready var quit_game_button: Button = $UI/SettingsPanel/QuitGameButton
@onready var recruit_button: TextureButton = $UI/RecruitButton
@onready var recruit_cooldown_overlay: ColorRect = $UI/RecruitButton/CooldownOverlay
@onready var recruit_cost_label: Label = $UI/RecruitCostLabel
@onready var income_upgrade_button: TextureButton = $UI/IncomeUpgradeButton
@onready var income_upgrade_cost_label: Label = $UI/IncomeUpgradeCostLabel
@onready var income_label: Label = $UI/IncomeLabel
@onready var message_label: Label = $UI/MessageLabel
@onready var game_over_panel: Panel = $UI/GameOverPanel
@onready var game_over_label: Label = $UI/GameOverPanel/GameOverLabel
@onready var level_map_button: Button = $UI/GameOverPanel/LevelMapButton
@onready var main_menu_button: Button = $UI/GameOverPanel/MainMenuButton
@onready var enemy_ai: Node = $EnemyAI


func configure_terrain(value: StringName) -> void:
	match value:
		&"pine_forest":
			terrain_type = TerrainType.PINE_FOREST
		&"sparse_forest":
			terrain_type = TerrainType.SPARSE_FOREST


func configure_level(level_index: int) -> void:
	current_level_index = clampi(level_index, 0, GAME_STATS.LEVEL_COUNT - 1)
	configure_terrain(GAME_STATS.LEVEL_TERRAINS[current_level_index])


func _ready() -> void:
	process_physics_priority = -100
	ui.process_mode = Node.PROCESS_MODE_ALWAYS
	parallax_origin_x = camera_2d.position.x
	_spawn_pines()
	_spawn_bushes()
	_spawn_side_bushes()
	_spawn_buildings()
	enemy_ai.setup(self)
	enemy_ai.spawn_troop.connect(_on_ai_spawn_troop)
	recruit_button.pressed.connect(_on_recruit_pressed)
	income_upgrade_button.pressed.connect(_on_income_upgrade_pressed)
	settings_button.pressed.connect(_on_settings_pressed)
	resume_button.pressed.connect(_on_resume_pressed)
	surrender_button.pressed.connect(_on_surrender_pressed)
	settings_main_menu_button.pressed.connect(_on_main_menu_pressed)
	quit_game_button.pressed.connect(_on_quit_game_pressed)
	level_map_button.pressed.connect(_on_level_map_pressed)
	main_menu_button.pressed.connect(_on_main_menu_pressed)
	game_over_panel.visible = false
	settings_panel.visible = false
	gem_label.text = ": %d" % meta_progression.gems
	recruit_cost_label.text = ": %d" % GAME_STATS.HALFLING_COST
	income_upgrade_cost_label.text = ": %d" % GAME_STATS.INCOME_UPGRADE_COST
	income_label.text = "Income: %.1f/s" % player_income
	_update_money_label()
	message_label.text = "Recruit halfling militia to defend your longhouse!"


func _physics_process(_delta: float) -> void:
	if not game_active:
		return
	_process_pending_spawns()
	var team_troops: Array = [[], []]
	for troop in get_tree().get_nodes_in_group("troops"):
		if not is_instance_valid(troop) or troop.is_dead or troop.team < 0 or troop.team > 1:
			continue
		team_troops[troop.team].append(troop)
	for team in range(2):
		var attacker_counts: Dictionary = TROOP_SCRIPT.count_target_attackers(team_troops[team])
		for troop in team_troops[team]:
			troop.set_movement_context(team_troops[team], team_troops[1 - team], attacker_counts)


func _process(delta: float) -> void:
	_update_pine_parallax()
	if not game_active:
		return
	player_money += player_income * delta
	_update_money_label()

	if recruit_cooldown_timer > 0.0:
		recruit_cooldown_timer = max(recruit_cooldown_timer - delta, 0.0)
		recruit_button.disabled = recruit_cooldown_timer > 0.0
		_update_cooldown_overlay()


func _update_cooldown_overlay() -> void:
	var cooldown_progress: float = 1.0 - recruit_cooldown_timer / GAME_STATS.RECRUIT_COOLDOWN
	recruit_cooldown_overlay.visible = recruit_cooldown_timer > 0.0
	recruit_cooldown_overlay.offset_top = recruit_button.size.y * cooldown_progress


func _update_pine_parallax() -> void:
	pine_back_container.position.x = (camera_2d.position.x - parallax_origin_x) * (1.0 - PINE_BACK_PARALLAX)


func _spawn_pines() -> void:
	_spawn_pine_layer(pine_back_container, PINE_BACK_SCALE, PINE_BACK_TINT)
	_spawn_pine_layer(pine_front_container, SPRITE_SCALE, Color.WHITE)


func _spawn_pine_layer(container: Node2D, layer_scale: float, tint: Color) -> void:
	var half_width: float = 0.0
	for texture in PINE_VARIANTS:
		half_width = maxf(half_width, texture.get_size().x * layer_scale * 0.5)
	var cluster_divisor: int = SPARSE_PINE_CLUSTER_DIVISOR if terrain_type == TerrainType.SPARSE_FOREST else 1
	var min_cursor: float = half_width + PINE_CLUSTER_JITTER
	var max_cursor: float = WORLD_WIDTH - half_width - PINE_CLUSTER_JITTER
	var cursor: float = randf_range(min_cursor, PINE_CLEARING_MAX + half_width)
	var clusters: Array = []
	while cursor < max_cursor:
		var cluster: Array[float] = []
		var tree_count: int = randi_range(PINE_CLUSTER_MIN_TREES, PINE_CLUSTER_MAX_TREES)
		for i in range(tree_count):
			if cursor > max_cursor:
				break
			cluster.append(cursor + randf_range(-PINE_CLUSTER_JITTER, PINE_CLUSTER_JITTER))
			if i < tree_count - 1:
				cursor += randf_range(PINE_SPACING_MIN, PINE_SPACING_MAX)
		clusters.append(cluster)
		cursor += randf_range(PINE_CLEARING_MIN, PINE_CLEARING_MAX)
	var cluster_target: int = maxi(1, roundi(float(clusters.size()) / float(cluster_divisor)))
	if cluster_target < clusters.size():
		clusters.shuffle()
		clusters.resize(cluster_target)
	for cluster in clusters:
		for x_pos in cluster:
			_spawn_pine(container, x_pos, layer_scale, tint)


func _spawn_pine(container: Node2D, x_pos: float, layer_scale: float, tint: Color) -> void:
	var texture: Texture2D = PINE_VARIANTS[randi() % PINE_VARIANTS.size()]
	var texture_size: Vector2 = texture.get_size()
	var half_size: Vector2 = texture_size * layer_scale * 0.5
	var pine := Sprite2D.new()
	pine.texture = texture
	pine.scale = Vector2(layer_scale, layer_scale)
	pine.modulate = tint
	pine.flip_h = randf() < 0.5
	pine.position = Vector2(
		clampf(x_pos, half_size.x, WORLD_WIDTH - half_size.x),
		BUSH_Y + PINE_Y_OFFSET - half_size.y
	)
	container.add_child(pine)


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
	player_building.z_index = BUILDING_Z_INDEX
	add_child(player_building)
	move_child(player_building, troop_container.get_index())
	player_building.position = Vector2(PLAYER_BUILDING_X, BUILDING_Y)
	player_building.setup(0, 500)
	player_building.destroyed.connect(_on_building_destroyed)

	enemy_building = BUILDING_SCENE.instantiate()
	enemy_building.z_index = BUILDING_Z_INDEX
	add_child(enemy_building)
	move_child(enemy_building, troop_container.get_index())
	enemy_building.position = Vector2(ENEMY_BUILDING_X, BUILDING_Y)
	enemy_building.setup(1, 500)
	enemy_building.destroyed.connect(_on_building_destroyed)


func _on_settings_pressed() -> void:
	if game_over_panel.visible:
		return
	settings_panel.visible = true
	settings_button.disabled = true
	game_active = false
	enemy_ai.ai_active = false
	get_tree().paused = true


func _on_resume_pressed() -> void:
	get_tree().paused = false
	settings_panel.visible = false
	settings_button.disabled = false
	game_active = true
	enemy_ai.ai_active = true


func _on_surrender_pressed() -> void:
	scene_router.call("show_level_map")


func _on_quit_game_pressed() -> void:
	get_tree().quit()


func _on_level_map_pressed() -> void:
	scene_router.call("show_level_map")


func _on_main_menu_pressed() -> void:
	scene_router.call("show_main_menu")


func _on_income_upgrade_pressed() -> void:
	if not game_active:
		return
	if player_money < GAME_STATS.INCOME_UPGRADE_COST:
		message_label.text = "Not enough money! Need %dg" % GAME_STATS.INCOME_UPGRADE_COST
		return

	player_money -= GAME_STATS.INCOME_UPGRADE_COST
	player_income += GAME_STATS.INCOME_UPGRADE_AMOUNT
	income_label.text = "Income: %.1f/s" % player_income
	message_label.text = "Income increased to %.1f gold/sec!" % player_income
	_update_money_label()


func _on_recruit_pressed() -> void:
	if not game_active:
		return
	if recruit_cooldown_timer > 0.0:
		return
	if player_money < GAME_STATS.HALFLING_COST:
		message_label.text = "Not enough money! Need %dg" % GAME_STATS.HALFLING_COST
		return

	player_money -= GAME_STATS.HALFLING_COST
	recruit_cooldown_timer = GAME_STATS.RECRUIT_COOLDOWN
	recruit_button.disabled = true
	_update_cooldown_overlay()
	_update_money_label()
	message_label.text = "Halfling militia recruited!"

	var troop_count: int = meta_progression.get_troop_count()
	for _i in range(troop_count):
		var lane_y: float = randf_range(LANE_Y_MIN, LANE_Y_MAX)
		_spawn_troop(0, lane_y)


func _on_ai_spawn_troop(team: int) -> void:
	if not game_active:
		return
	var lane_y: float = randf_range(LANE_Y_MIN, LANE_Y_MAX)
	_spawn_troop(team, lane_y)


func _spawn_troop(team: int, lane_y: float) -> void:
	if not _try_spawn_troop(team, lane_y):
		pending_spawns.append({"team": team, "lane_y": lane_y})


func _try_spawn_troop(team: int, lane_y: float) -> bool:
	var own_building: Node2D = player_building if team == 0 else enemy_building
	var target_building: Node2D = enemy_building if team == 0 else player_building
	var forward_dir: float = 1.0 if team == 0 else -1.0
	var spawn_x: float = own_building.position.x - forward_dir * SPAWN_BEHIND_BUILDING_OFFSET
	for ally in get_tree().get_nodes_in_group("team_%d" % team):
		if not is_instance_valid(ally) or ally.is_dead or ally.has_cleared_spawn_building:
			continue
		if ally.spawn_building != own_building:
			continue
		if team == 0:
			spawn_x = minf(spawn_x, ally.position.x - SPAWN_TROOP_SPACING)
		else:
			spawn_x = maxf(spawn_x, ally.position.x + SPAWN_TROOP_SPACING)
	if spawn_x < WORLD_EDGE_MARGIN or spawn_x > WORLD_WIDTH - WORLD_EDGE_MARGIN:
		return false
	var troop := TROOP_SCENE.instantiate()
	troop_container.add_child(troop)
	troop.position.x = spawn_x
	troop.setup(team, lane_y, target_building, own_building)
	return true


func _process_pending_spawns() -> void:
	if pending_spawns.is_empty():
		return
	var requests: Array[Dictionary] = pending_spawns
	pending_spawns = []
	for request in requests:
		if not _try_spawn_troop(int(request["team"]), float(request["lane_y"])):
			pending_spawns.append(request)


func _update_money_label() -> void:
	money_label.text = ": %d" % int(player_money)


func _on_building_destroyed(building: Node2D) -> void:
	if not game_active:
		return
	game_active = false
	enemy_ai.ai_active = false
	var victory: bool = building == enemy_building

	if victory:
		meta_progression.reward_win(current_level_index)
		gem_label.text = ": %d" % meta_progression.gems
		game_over_label.text = "VICTORY!\n+%d gems" % GAME_STATS.WIN_GEM_REWARD
		game_over_label.add_theme_color_override("font_color", Color.GREEN)
	else:
		game_over_label.text = "DEFEAT...\nYour longhouse has fallen."
		game_over_label.add_theme_color_override("font_color", Color.RED)

	game_over_panel.visible = true
	get_tree().paused = true
