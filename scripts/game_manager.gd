extends Node2D

signal gold_changed(amount: int)
signal lives_changed(amount: int)
signal wave_changed(wave: int)
signal game_over

const STARTING_GOLD := 200
const STARTING_LIVES := 20

var gold: int = STARTING_GOLD
var lives: int = STARTING_LIVES
var current_wave: int = 0
var enemies_alive: int = 0
var wave_in_progress: bool = false
var game_active: bool = true

var enemy_scene: PackedScene = preload("res://scenes/enemy.tscn")
var spawn_point: Vector2 = Vector2(-50, 360)
var path_points: PackedVector2Array = PackedVector2Array()

@onready var enemy_container: Node2D = $EnemyContainer
@onready var tower_container: Node2D = $TowerContainer
@onready var projectile_container: Node2D = $ProjectileContainer


func _ready() -> void:
	_setup_path()
	gold_changed.emit(gold)
	lives_changed.emit(lives)
	wave_changed.emit(current_wave)


func _setup_path() -> void:
	path_points = PackedVector2Array([
		Vector2(-50, 360),
		Vector2(200, 360),
		Vector2(200, 150),
		Vector2(500, 150),
		Vector2(500, 550),
		Vector2(800, 550),
		Vector2(800, 250),
		Vector2(1100, 250),
		Vector2(1100, 360),
		Vector2(1330, 360),
	])


func _process(_delta: float) -> void:
	if not game_active:
		return
	if wave_in_progress and enemies_alive <= 0:
		_end_wave()


func start_next_wave() -> void:
	if wave_in_progress or not game_active:
		return
	current_wave += 1
	wave_in_progress = true
	wave_changed.emit(current_wave)
	_spawn_wave(current_wave)


func _spawn_wave(wave: int) -> void:
	var enemy_count: int = 5 + wave * 2
	var hp: int = 30 + wave * 15
	var speed: float = 60.0 + wave * 5.0
	var reward: int = 10 + wave * 2

	for i in range(enemy_count):
		var timer := get_tree().create_timer(i * 0.8)
		await timer.timeout
		if not game_active:
			return
		_spawn_enemy(hp, speed, reward)


func _spawn_enemy(hp: int, speed: float, reward: int) -> void:
	var enemy := enemy_scene.instantiate()
	enemy_container.add_child(enemy)
	enemy.setup(hp, speed, reward, path_points)
	enemies_alive += 1
	enemy.died.connect(_on_enemy_died)
	enemy.reached_end.connect(_on_enemy_reached_end)


func _on_enemy_died(reward: int) -> void:
	enemies_alive -= 1
	add_gold(reward)


func _on_enemy_reached_end() -> void:
	enemies_alive -= 1
	lives -= 1
	lives_changed.emit(lives)
	if lives <= 0:
		_trigger_game_over()


func _end_wave() -> void:
	wave_in_progress = false
	add_gold(25 + current_wave * 5)


func add_gold(amount: int) -> void:
	gold += amount
	gold_changed.emit(gold)


func spend_gold(amount: int) -> bool:
	if gold >= amount:
		gold -= amount
		gold_changed.emit(gold)
		return true
	return false


func _trigger_game_over() -> void:
	game_active = false
	game_over.emit()


func get_path_points() -> PackedVector2Array:
	return path_points
