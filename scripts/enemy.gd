extends CharacterBody2D

signal died(reward: int)
signal reached_end

var max_hp: int = 50
var hp: int = 50
var speed: float = 80.0
var reward: int = 15
var path: PackedVector2Array = PackedVector2Array()
var path_index: int = 0
var is_dead: bool = false

@onready var sprite: ColorRect = $ColorRect
@onready var hp_bar_bg: ColorRect = $HPBarBG
@onready var hp_bar_fill: ColorRect = $HPBarFill


func setup(p_hp: int, p_speed: float, p_reward: int, p_path: PackedVector2Array) -> void:
	max_hp = p_hp
	hp = p_hp
	speed = p_speed
	reward = p_reward
	path = p_path
	path_index = 0
	if path.size() > 0:
		global_position = path[0]
		path_index = 1
	_update_hp_bar()


func _ready() -> void:
	add_to_group("enemies")


func _physics_process(delta: float) -> void:
	if is_dead or path.size() == 0 or path_index >= path.size():
		return

	var target: Vector2 = path[path_index]
	var direction: Vector2 = (target - global_position).normalized()
	velocity = direction * speed
	move_and_slide()

	if global_position.distance_to(target) < 5.0:
		path_index += 1
		if path_index >= path.size():
			_reach_end()


func take_damage(amount: int) -> void:
	if is_dead:
		return
	hp -= amount
	_update_hp_bar()
	if hp <= 0:
		_die()


func _update_hp_bar() -> void:
	var ratio: float = float(hp) / float(max_hp)
	hp_bar_fill.size.x = 40.0 * ratio
	hp_bar_fill.color = Color.GREEN if ratio > 0.5 else (Color.YELLOW if ratio > 0.25 else Color.RED)


func _die() -> void:
	is_dead = true
	died.emit(reward)
	queue_free()


func _reach_end() -> void:
	is_dead = true
	reached_end.emit()
	queue_free()
