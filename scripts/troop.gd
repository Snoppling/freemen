extends CharacterBody2D

signal died(troop: Node2D)

enum State { WALKING, FIGHTING, ATTACKING_BUILDING }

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

@onready var body_rect: ColorRect = $Body
@onready var hp_bar_bg: ColorRect = $HPBarBG
@onready var hp_bar_fill: ColorRect = $HPBarFill


func setup(p_team: int, p_lane_y: float, p_enemy_building: Node2D) -> void:
	team = p_team
	position.y = p_lane_y
	enemy_building = p_enemy_building
	if team == 0:
		body_rect.color = Color(0.4, 0.7, 0.3)
	else:
		body_rect.color = Color(0.7, 0.3, 0.3)
	add_to_group("troops")
	add_to_group("team_%d" % team)
	_update_hp_bar()


func _physics_process(delta: float) -> void:
	if is_dead:
		return

	if attack_timer > 0.0:
		attack_timer -= delta

	match state:
		State.WALKING:
			_walk(delta)
		State.FIGHTING:
			_fight(delta)
		State.ATTACKING_BUILDING:
			_attack_building(delta)


func _walk(delta: float) -> void:
	var enemy = _find_enemy_in_range()
	if enemy != null:
		target_troop = enemy
		state = State.FIGHTING
		return

	if enemy_building != null and is_instance_valid(enemy_building):
		var dist_to_building: float = abs(position.x - enemy_building.position.x)
		if dist_to_building < 70.0:
			state = State.ATTACKING_BUILDING
			return

	if _is_blocked_by_friendly():
		return

	_move_forward(delta)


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
