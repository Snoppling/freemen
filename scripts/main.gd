extends Node2D

const TOWER_SCENE: PackedScene = preload("res://scenes/tower.tscn")
const TOWER_COST := 50

var selected_tower_type: String = "basic"
var placing_tower: bool = false
var ghost_tower: Node2D = null

@onready var game_manager: Node2D = $GameManager
@onready var gold_label: Label = $UI/HUD/GoldLabel
@onready var lives_label: Label = $UI/HUD/LivesLabel
@onready var wave_label: Label = $UI/HUD/WaveLabel
@onready var next_wave_button: Button = $UI/HUD/NextWaveButton
@onready var build_button: Button = $UI/HUD/BuildButton
@onready var game_over_panel: Panel = $UI/GameOverPanel
@onready var final_wave_label: Label = $UI/GameOverPanel/VBox/FinalWaveLabel


func _ready() -> void:
	game_manager.gold_changed.connect(_on_gold_changed)
	game_manager.lives_changed.connect(_on_lives_changed)
	game_manager.wave_changed.connect(_on_wave_changed)
	game_manager.game_over.connect(_on_game_over)
	next_wave_button.pressed.connect(_on_next_wave_pressed)
	build_button.pressed.connect(_on_build_pressed)
	game_over_panel.visible = false
	_on_gold_changed(game_manager.gold)
	_on_lives_changed(game_manager.lives)
	_on_wave_changed(game_manager.current_wave)


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed:
		if event.button_index == MOUSE_BUTTON_LEFT and placing_tower:
			_try_place_tower(get_global_mouse_position())
		elif event.button_index == MOUSE_BUTTON_RIGHT and placing_tower:
			_cancel_placement()


func _process(_delta: float) -> void:
	if placing_tower and is_instance_valid(ghost_tower):
		ghost_tower.global_position = get_global_mouse_position()


func _on_next_wave_pressed() -> void:
	game_manager.start_next_wave()


func _on_build_pressed() -> void:
	if game_manager.gold < TOWER_COST:
		return
	placing_tower = true
	ghost_tower = TOWER_SCENE.instantiate()
	ghost_tower.modulate = Color(1, 1, 1, 0.5)
	add_child(ghost_tower)


func _try_place_tower(pos: Vector2) -> void:
	if not game_manager.spend_gold(TOWER_COST):
		_cancel_placement()
		return
	var tower := TOWER_SCENE.instantiate()
	game_manager.tower_container.add_child(tower)
	tower.global_position = pos
	_cancel_placement()


func _cancel_placement() -> void:
	placing_tower = false
	if is_instance_valid(ghost_tower):
		ghost_tower.queue_free()
		ghost_tower = null


func _on_gold_changed(amount: int) -> void:
	gold_label.text = "Gold: %d" % amount


func _on_lives_changed(amount: int) -> void:
	lives_label.text = "Lives: %d" % amount


func _on_wave_changed(wave: int) -> void:
	wave_label.text = "Wave: %d" % wave


func _on_game_over() -> void:
	final_wave_label.text = "You survived %d waves!" % game_manager.current_wave
	game_over_panel.visible = true
