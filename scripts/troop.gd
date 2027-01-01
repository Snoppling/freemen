extends CharacterBody2D

signal died(troop: Node2D)

enum State { WALKING, FIGHTING, ATTACKING_BUILDING }

const HALFLING_VARIANTS: Array[Texture2D] = [
	preload("res://assets/units/player_units/halflings/halfling_militia/halfling_militia_bare_v1_1.png"),
	preload("res://assets/units/player_units/halflings/halfling_militia/halfling_militia_bare_v2_1.png"),
	preload("res://assets/units/player_units/halflings/halfling_militia/halfling_militia_bare_v3_1.png"),
]

var max_hp: int = 30
var hp: int = 30
var damage: int = 5
var attack_interval: float = 1.0
var attack_timer: float = 0.0
var move_speed: float = 60.0
var attack_range: float = 24.0
var detection_range: float = 50.0
var friendly_spacing: float = 28.0
var team: int = 0
var troop_name: String = "Halfling Militia"
var state: State = State.WALKING
var target_troop: Node2D = null
var enemy_building: Node2D = null
var is_dead: bool = false

var lane_y: float = 0.0
var bob_timer: float = 0.0
var bob_phase: float = 0.0
var bob_amplitude: float = 3.0
var bob_frequency: float = 10.0
var sprite_base_y: float = 0.0

@onready var body_sprite: Sprite2D = $Body
@onready var hp_bar_bg: ColorRect = $HPBarBG
@onready var hp_bar_fill: ColorRect = $HPBarFill


func setup(p_team: int, p_lane_y: float, p_enemy_building: Node2D) -> void:
	team = p_team
	lane_y = p_lane_y
	position.y = p_lane_y
	enemy_building = p_enemy_building

	bob_phase = randf() * TAU
	bob_timer = randf() * TAU

	if team == 0 and HALFLING_VARIANTS.size() > 0:
		body_sprite.texture = HALFLING_VARIANTS[randi() % HALFLING_VARIANTS.size()]
		body_sprite.modulate = Color(1, 1, 1)
	else:
		body_sprite.modulate = Color(0.8, 0.4, 0.4)

	sprite_base_y = body_sprite.position.y

	add_to_group("troops")
	add_to_group("team_%d" % team)
	_update_hp_bar()


func _physics_process(delta: float) -> void:
	if is_dead:
		return

	if attack_timer > 0.0:
		attack_timer -= delta

	var is_moving: bool = false

	match state:
		State.WALKING:
			is_moving = _walk(delta)
		State.FIGHTING:
			_fight(delta)
		State.ATTACKING_BUILDING:
			_attack_building(delta)

	_update_bob(delta, is_moving)


func _update_bob(delta: float, is_moving: bool) -> void:
	if is_moving:
		bob_timer += delta * bob_frequency
		body_sprite.position.y = sprite_base_y + sin(bob_timer + bob_phase) * bob_amplitude
	else:
		body_sprite.position.y = lerp(body_sprite.position.y, sprite_base_y, delta * 10.0)


func _walk(delta: float) -> bool:
	var enemy = _find_enemy_in_range()
	if enemy != null:
		target_troop = enemy
		state = State.FIGHTING
		return false

	if enemy_building != null and is_instance_valid(enemy_building):
		var dist_to_building: float = abs(position.x - enemy_building.position.x)
		if dist_to_building < 70.0:
			state = State.ATTACKING_BUILDING
			return false

	if _is_blocked_by_friendly():
		return false

	_move_forward(delta)
	return true


func _fight(delta: float) -> void:
	if not is_instance_valid(target_troop) or target_troop.is_dead:
		target_troop = null
		state = State.WALKING
		return

	var dist: float = abs(position.x - target_troop.position.x)
	if dist > attack_range:
		var dir: float = sign(target_troop.position.x - position.x)
		position.x += dir * move_speed * delta
		return

	if attack_timer <= 0.0:
		attack_timer = attack_interval
		target_troop.take_damage(damage)


func _attack_building(_delta: float) -> void:
	if enemy_building == null or not is_instance_valid(enemy_building):
		state = State.WALKING
		return

	if attack_timer <= 0.0:
		attack_timer = attack_interval
		enemy_building.take_damage(damage)


func _move_forward(delta: float) -> void:
	var dir: float = 1.0 if team == 0 else -1.0
	position.x += dir * move_speed * delta


func _is_blocked_by_friendly() -> bool:
	var allies: Array = get_tree().get_nodes_in_group("team_%d" % team)
	var forward_dir: float = 1.0 if team == 0 else -1.0

	for ally in allies:
		if ally == self or not is_instance_valid(ally) or ally.is_dead:
			continue
		var dx: float = ally.position.x - position.x
		var dy: float = abs(ally.position.y - position.y)
		if dy > 20.0:
			continue
		if sign(dx) == forward_dir and abs(dx) < friendly_spacing:
			return true

	return false


func _find_enemy_in_range() -> Node2D:
	var enemies: Array = get_tree().get_nodes_in_group("team_%d" % (1 - team))
	var closest: Node2D = null
	var closest_dist: float = detection_range
	var forward_dir: float = 1.0 if team == 0 else -1.0

	for enemy in enemies:
		if not is_instance_valid(enemy) or enemy.is_dead:
			continue
		var dy: float = abs(position.y - enemy.position.y)
		if dy > 30.0:
			continue
		var dist: float = abs(position.x - enemy.position.x)
		if dist >= closest_dist:
			continue
		var enemy_dir: float = sign(enemy.position.x - position.x)
		if enemy_dir == forward_dir or dist <= attack_range:
			closest = enemy
			closest_dist = dist

	return closest


func take_damage(amount: int) -> void:
	if is_dead:
		return
	hp -= amount
	_update_hp_bar()
	if hp <= 0:
		_die()


func _update_hp_bar() -> void:
	var ratio: float = float(hp) / float(max_hp)
	hp_bar_fill.size.x = 30.0 * ratio
	hp_bar_fill.color = Color.GREEN if ratio > 0.5 else (Color.YELLOW if ratio > 0.25 else Color.RED)


func _die() -> void:
	is_dead = true
	died.emit(self)
	queue_free()
