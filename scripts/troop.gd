extends CharacterBody2D

signal died(troop: Node2D)

enum State { WALKING, FIGHTING, ATTACKING_BUILDING }

const GAME_STATS = preload("res://scripts/game_stats.gd")
const HALFLING_VARIANTS: Array[Texture2D] = [
	preload("res://assets/units/player_units/halflings/halfling_militia/halfling_militia_bare_v1_1.png"),
	preload("res://assets/units/player_units/halflings/halfling_militia/halfling_militia_bare_v2_1.png"),
	preload("res://assets/units/player_units/halflings/halfling_militia/halfling_militia_bare_v3_1.png"),
	preload("res://assets/units/player_units/halflings/halfling_militia/halfling_militia_bare_v4_1.png"),
]

const HALFLING_WALK_VARIANTS: Array[Texture2D] = [
	preload("res://assets/units/player_units/halflings/halfling_militia/halfling_militia_bare_v1_walk1.png"),
	preload("res://assets/units/player_units/halflings/halfling_militia/halfling_militia_bare_v2_walk1.png"),
	preload("res://assets/units/player_units/halflings/halfling_militia/halfling_militia_bare_v3_walk1.png"),
	preload("res://assets/units/player_units/halflings/halfling_militia/halfling_militia_bare_v4_walk1.png"),
]

const GOBLIN_TEXTURE: Texture2D = preload("res://assets/units/enemy_units/goblins/goblin_scavenger/goblin_scavenger_v1_1.png")

const UNIT_SPRITE_SCALE: float = 0.32
const HALFLING_WALK_FRAME_COUNT: int = 6
const HALFLING_WALK_FPS: float = 12.0

var max_hp: int = GAME_STATS.HALFLING_HP
var hp: int = GAME_STATS.HALFLING_HP
var damage: int = GAME_STATS.HALFLING_ATTACK
var attack_interval: float = 1.0
var attack_timer: float = 0.0
var move_speed: float = 60.0
var attack_range: float = 24.0
var detection_range: float = 50.0
var friendly_spacing: float = 23.0
var team: int = 0
var troop_name: String = "Halfling Militia"
var state: State = State.WALKING
var target_troop: Node2D = null
var enemy_building: Node2D = null
var is_dead: bool = false

const LANE_MIN_Y: float = 577.0
const LANE_MAX_Y: float = 606.0
const LANE_CHANGE_STEP: float = 14.0
const LANE_CHANGE_SPEED: float = 40.0

var lane_y: float = 0.0
var target_lane_y: float = 0.0
var bob_timer: float = 0.0
var bob_phase: float = 0.0
var bob_amplitude: float = 1.5
var bob_frequency: float = 14.0
var sprite_base_y: float = 0.0

@onready var body_sprite: AnimatedSprite2D = $Body


func setup(p_team: int, p_lane_y: float, p_enemy_building: Node2D) -> void:
	team = p_team
	lane_y = p_lane_y
	target_lane_y = p_lane_y
	position.y = p_lane_y
	enemy_building = p_enemy_building

	bob_phase = randf() * TAU
	bob_timer = randf() * TAU

	var frames := SpriteFrames.new()
	frames.add_animation(&"idle")
	if team == 0 and HALFLING_VARIANTS.size() > 0:
		var variant_index: int = randi() % HALFLING_VARIANTS.size()
		var idle_texture: Texture2D = HALFLING_VARIANTS[variant_index]
		frames.add_frame(&"idle", idle_texture)
		_add_walk_animation(frames, HALFLING_WALK_VARIANTS[variant_index], idle_texture.get_size())
	else:
		frames.add_frame(&"idle", GOBLIN_TEXTURE)

	body_sprite.sprite_frames = frames
	body_sprite.scale = Vector2(UNIT_SPRITE_SCALE, UNIT_SPRITE_SCALE)
	body_sprite.modulate = Color(1, 1, 1)
	body_sprite.play(&"idle")

	sprite_base_y = body_sprite.position.y

	add_to_group("troops")
	add_to_group("team_%d" % team)


func _add_walk_animation(frames: SpriteFrames, walk_sheet: Texture2D, frame_size: Vector2) -> void:
	frames.add_animation(&"walk")
	frames.set_animation_speed(&"walk", HALFLING_WALK_FPS)
	frames.set_animation_loop(&"walk", true)

	var sheet_size: Vector2 = walk_sheet.get_size()
	for frame_index in range(HALFLING_WALK_FRAME_COUNT):
		var atlas := AtlasTexture.new()
		atlas.atlas = walk_sheet
		var x_offset: int = roundi(float(frame_index) * (sheet_size.x - frame_size.x) / float(HALFLING_WALK_FRAME_COUNT - 1))
		atlas.region = Rect2(Vector2(x_offset, 0), frame_size)
		frames.add_frame(&"walk", atlas)


func _physics_process(delta: float) -> void:
	if is_dead:
		return

	if attack_timer > 0.0:
		attack_timer -= delta

	var previous_position: Vector2 = position

	if state == State.WALKING and abs(position.y - target_lane_y) > 0.5:
		position.y = move_toward(position.y, target_lane_y, LANE_CHANGE_SPEED * delta)

	match state:
		State.WALKING:
			_walk(delta)
		State.FIGHTING:
			_fight(delta)
		State.ATTACKING_BUILDING:
			_attack_building(delta)

	var is_moving: bool = position.distance_squared_to(previous_position) > 0.0001
	_update_animation(delta, is_moving)


func _update_animation(delta: float, is_moving: bool) -> void:
	if team != 0:
		_update_bob(delta, is_moving)
		return

	var next_animation: StringName = &"walk" if is_moving else &"idle"
	if body_sprite.animation != next_animation:
		body_sprite.play(next_animation)
		if next_animation == &"walk":
			body_sprite.frame = randi() % HALFLING_WALK_FRAME_COUNT
			body_sprite.frame_progress = randf()


func _update_bob(delta: float, is_moving: bool) -> void:
	if is_moving:
		bob_timer += delta * bob_frequency
		body_sprite.position.y = sprite_base_y + sin(bob_timer + bob_phase) * bob_amplitude
	else:
		body_sprite.position.y = lerp(body_sprite.position.y, sprite_base_y, delta * 10.0)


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
		_try_change_lane()
		return

	_move_forward(delta)


func _try_change_lane() -> void:
	if abs(position.y - target_lane_y) > 1.0:
		return

	var directions: Array[float] = [-1.0, 1.0]
	directions.shuffle()

	for dir in directions:
		var new_y: float = position.y + dir * LANE_CHANGE_STEP
		if new_y < LANE_MIN_Y or new_y > LANE_MAX_Y:
			continue
		if _is_lane_clear(new_y):
			target_lane_y = new_y
			return


func _is_lane_clear(check_y: float) -> bool:
	var allies: Array = get_tree().get_nodes_in_group("team_%d" % team)
	var forward_dir: float = 1.0 if team == 0 else -1.0

	for ally in allies:
		if ally == self or not is_instance_valid(ally) or ally.is_dead:
			continue
		var dy: float = abs(ally.position.y - check_y)
		if dy > 12.0:
			continue
		var dx: float = ally.position.x - position.x
		if sign(dx) == forward_dir and abs(dx) < friendly_spacing + 8.0:
			return false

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
	if hp <= 0:
		_die()


func _die() -> void:
	is_dead = true
	died.emit(self)
	queue_free()
