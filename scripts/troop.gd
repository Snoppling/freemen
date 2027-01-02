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
const WALK_SPEED_VARIATION: float = 0.1
const SPAWN_CLEAR_OFFSET: float = 120.0
const SPAWN_Y_OFFSET: float = -35.0
const WALK_ANIMATION_HOLD: float = 0.12
const ENEMY_CROSSING_BUFFER: float = 2.0

var max_hp: int = GAME_STATS.HALFLING_HP
var hp: int = GAME_STATS.HALFLING_HP
var damage: int = GAME_STATS.HALFLING_ATTACK
var attack_interval: float = 1.0
var attack_timer: float = 0.0
var move_speed: float = 60.0
var attack_range: float = 36.0
var friendly_spacing: float = 23.0
var team: int = 0
var troop_name: String = "Halfling Militia"
var state: State = State.WALKING
var target_troop: Node2D = null
var is_engaging: bool = false
var is_waiting: bool = false
var enemy_building: Node2D = null
var spawn_building: Node2D = null
var has_cleared_spawn_building: bool = true
var is_dead: bool = false

@export var blood_particle_texture: Texture2D

const LANE_MIN_Y: float = 540.0
const LANE_MAX_Y: float = 600.0
const LANE_SPACING: float = 20.0
const LANE_COUNT: int = int((LANE_MAX_Y - LANE_MIN_Y) / LANE_SPACING) + 1
const LANE_ATTACK_RANGE: float = LANE_SPACING
const ATTACK_RANGE_TOLERANCE: float = 0.75
const LANE_CHANGE_SPEED: float = 40.0
const LANE_ARRIVAL_TOLERANCE: float = 0.01
const LANE_CLEARANCE_X_BUFFER: float = 8.0
const MOVEMENT_EPSILON: float = 0.001
const SPACING_EPSILON: float = 0.05


static func get_lane_y(lane_index: int) -> float:
	return LANE_MIN_Y + float(clampi(lane_index, 0, LANE_COUNT - 1)) * LANE_SPACING


static func get_lane_index(y_position: float) -> int:
	return clampi(roundi((y_position - LANE_MIN_Y) / LANE_SPACING), 0, LANE_COUNT - 1)


var lane_y: float = 0.0
var target_lane_y: float = 0.0
var walk_hold_timer: float = 0.0
var walk_frame: int = 0
var walk_frame_progress: float = 0.0
var walk_animation_speed: float = HALFLING_WALK_FPS
var bob_timer: float = 0.0
var bob_phase: float = 0.0
var bob_amplitude: float = 1.5
var bob_frequency: float = 14.0
var sprite_base_y: float = 0.0

@onready var body_sprite: AnimatedSprite2D = $Body
@onready var hit_blood: CPUParticles2D = $HitBlood
@onready var bleeding_blood: CPUParticles2D = $BleedingBlood


func _ready() -> void:
	_configure_blood_particles()


func setup(p_team: int, p_lane_y: float, p_enemy_building: Node2D, p_spawn_building: Node2D = null) -> void:
	team = p_team
	lane_y = get_lane_y(get_lane_index(p_lane_y))
	target_lane_y = lane_y
	enemy_building = p_enemy_building
	spawn_building = p_spawn_building
	has_cleared_spawn_building = spawn_building == null
	if has_cleared_spawn_building:
		position.y = lane_y
	else:
		position.y = spawn_building.position.y + SPAWN_Y_OFFSET
		target_lane_y = position.y

	bob_phase = randf() * TAU
	bob_timer = randf() * TAU
	walk_frame = randi() % HALFLING_WALK_FRAME_COUNT
	walk_frame_progress = randf()
	walk_animation_speed = HALFLING_WALK_FPS * randf_range(1.0 - WALK_SPEED_VARIATION, 1.0 + WALK_SPEED_VARIATION)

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
	_update_bleeding()


func _add_walk_animation(frames: SpriteFrames, walk_sheet: Texture2D, frame_size: Vector2) -> void:
	frames.add_animation(&"walk")
	frames.set_animation_speed(&"walk", walk_animation_speed)
	frames.set_animation_loop(&"walk", true)

	var sheet_size: Vector2 = walk_sheet.get_size()
	for frame_index in range(HALFLING_WALK_FRAME_COUNT):
		var atlas := AtlasTexture.new()
		atlas.atlas = walk_sheet
		var x_offset: int = roundi(float(frame_index) * (sheet_size.x - frame_size.x) / float(HALFLING_WALK_FRAME_COUNT - 1))
		atlas.region = Rect2(Vector2(x_offset, 0), frame_size)
		frames.add_frame(&"walk", atlas)


func _configure_blood_particles() -> void:
	var texture: Texture2D = blood_particle_texture
	if texture == null:
		var image: Image = Image.create(4, 4, false, Image.FORMAT_RGBA8)
		image.fill(Color.WHITE)
		texture = ImageTexture.create_from_image(image)

	hit_blood.texture = texture
	hit_blood.emitting = false
	hit_blood.amount = 12
	hit_blood.lifetime = 0.45
	hit_blood.one_shot = true
	hit_blood.explosiveness = 1.0
	hit_blood.randomness = 0.35
	hit_blood.direction = Vector2(0, -1)
	hit_blood.spread = 55.0
	hit_blood.gravity = Vector2(0, 180)
	hit_blood.initial_velocity_min = 45.0
	hit_blood.initial_velocity_max = 95.0
	hit_blood.scale_amount_min = 0.5
	hit_blood.scale_amount_max = 1.25
	hit_blood.angular_velocity_min = -120.0
	hit_blood.angular_velocity_max = 120.0
	hit_blood.emission_shape = CPUParticles2D.EMISSION_SHAPE_SPHERE
	hit_blood.emission_sphere_radius = 5.0
	hit_blood.color = Color(0.65, 0.02, 0.02, 0.95)
	hit_blood.local_coords = false

	bleeding_blood.texture = texture
	bleeding_blood.emitting = false
	bleeding_blood.amount = 8
	bleeding_blood.lifetime = 0.75
	bleeding_blood.randomness = 0.4
	bleeding_blood.direction = Vector2(0, 1)
	bleeding_blood.spread = 20.0
	bleeding_blood.gravity = Vector2(0, 140)
	bleeding_blood.initial_velocity_min = 12.0
	bleeding_blood.initial_velocity_max = 28.0
	bleeding_blood.scale_amount_min = 0.35
	bleeding_blood.scale_amount_max = 0.75
	bleeding_blood.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
	bleeding_blood.emission_rect_extents = Vector2(4, 2)
	bleeding_blood.color = Color(0.45, 0.0, 0.0, 0.85)
	bleeding_blood.local_coords = false


func _physics_process(delta: float) -> void:
	if is_dead:
		return

	if attack_timer > 0.0:
		attack_timer -= delta

	_update_spawn_clearance()
	is_engaging = false
	is_waiting = false
	var previous_position: Vector2 = position

	if has_cleared_spawn_building and (state == State.WALKING or state == State.FIGHTING) and abs(position.y - target_lane_y) > LANE_ARRIVAL_TOLERANCE:
		position.y = move_toward(position.y, target_lane_y, LANE_CHANGE_SPEED * delta)

	match state:
		State.WALKING:
			_walk(delta)
		State.FIGHTING:
			_fight(delta)
		State.ATTACKING_BUILDING:
			_attack_building(delta)

	var intentional_movement: bool = position.distance_squared_to(previous_position) > 0.0025
	if intentional_movement:
		is_waiting = false
		walk_hold_timer = WALK_ANIMATION_HOLD
	else:
		walk_hold_timer = maxf(0.0, walk_hold_timer - delta)
		if is_waiting:
			walk_hold_timer = 0.0
	_update_animation(delta, walk_hold_timer > 0.0 and not is_engaging and not is_waiting)


func _update_spawn_clearance() -> void:
	if has_cleared_spawn_building:
		return
	if spawn_building == null or not is_instance_valid(spawn_building):
		has_cleared_spawn_building = true
		target_lane_y = lane_y
		return
	var forward_dir: float = 1.0 if team == 0 else -1.0
	var clearance_x: float = spawn_building.position.x + forward_dir * SPAWN_CLEAR_OFFSET
	if (position.x - clearance_x) * forward_dir >= 0.0:
		has_cleared_spawn_building = true
		target_lane_y = lane_y


func _update_animation(delta: float, is_moving: bool) -> void:
	if team != 0:
		_update_bob(delta, is_moving)
		return

	var next_animation: StringName = &"walk" if is_moving else &"idle"
	if body_sprite.animation != next_animation:
		if body_sprite.animation == &"walk":
			walk_frame = body_sprite.frame
			walk_frame_progress = body_sprite.frame_progress
		body_sprite.play(next_animation)
		if next_animation == &"walk":
			body_sprite.frame = walk_frame
			body_sprite.frame_progress = walk_frame_progress


func _update_bob(delta: float, is_moving: bool) -> void:
	if is_moving:
		bob_timer += delta * bob_frequency
		body_sprite.position.y = sprite_base_y + sin(bob_timer + bob_phase) * bob_amplitude
	else:
		body_sprite.position.y = lerp(body_sprite.position.y, sprite_base_y, delta * 10.0)


func _walk(delta: float) -> void:
	var enemy: Node2D = _find_frontmost_enemy()
	if enemy != null:
		target_troop = enemy
		state = State.FIGHTING
		return

	if enemy_building != null and is_instance_valid(enemy_building):
		var dist_to_building: float = abs(position.x - enemy_building.position.x)
		if dist_to_building < 70.0:
			state = State.ATTACKING_BUILDING
			return

	if _get_blocking_ally() != null:
		is_waiting = true
		if _get_blocking_ally(true) != null:
			_try_change_lane()
		return

	var allowed_distance: float = _move_forward(delta)
	if allowed_distance <= MOVEMENT_EPSILON:
		is_waiting = true


func _is_changing_lane() -> bool:
	return has_cleared_spawn_building and abs(position.y - target_lane_y) > LANE_ARRIVAL_TOLERANCE


func _try_change_lane() -> void:
	if not has_cleared_spawn_building or _is_changing_lane():
		return

	var current_lane: int = get_lane_index(position.y)
	var directions: Array[int] = [-1, 1]
	for direction in directions:
		var new_lane: int = current_lane + direction
		if new_lane < 0 or new_lane >= LANE_COUNT:
			continue
		var new_y: float = get_lane_y(new_lane)
		if _is_lane_clear(new_y):
			lane_y = new_y
			target_lane_y = new_y
			return


func _is_lane_clear(check_y: float) -> bool:
	var check_lane: int = get_lane_index(check_y)
	for ally in get_tree().get_nodes_in_group("team_%d" % team):
		if ally == self or not is_instance_valid(ally) or ally.is_dead:
			continue
		if abs(ally.position.x - position.x) >= friendly_spacing + LANE_CLEARANCE_X_BUFFER:
			continue
		if get_lane_index(ally.position.y) == check_lane:
			return false
		if get_lane_index(ally.target_lane_y) == check_lane:
			return false
	return true


func _fight(_delta: float) -> void:
	var enemy: Node2D = _find_frontmost_enemy()
	if enemy == null:
		target_troop = null
		state = State.WALKING
		return

	target_troop = enemy
	if _get_blocking_ally() != null:
		is_waiting = true
		if _get_blocking_ally(true) != null:
			_try_change_lane()
		return

	is_engaging = true
	if attack_timer <= 0.0:
		attack_timer = attack_interval
		var forward_dir: float = 1.0 if team == 0 else -1.0
		var hit_direction: float = sign(enemy.position.x - position.x)
		if is_zero_approx(hit_direction):
			hit_direction = forward_dir
		enemy.take_damage(damage, hit_direction)


func _attack_building(_delta: float) -> void:
	if enemy_building == null or not is_instance_valid(enemy_building):
		state = State.WALKING
		return

	if attack_timer <= 0.0:
		attack_timer = attack_interval
		enemy_building.take_damage(damage)


func _move_forward_checked(distance: float) -> float:
	var forward_dir: float = 1.0 if team == 0 else -1.0
	var allowed_distance: float = distance
	for enemy in get_tree().get_nodes_in_group("team_%d" % (1 - team)):
		if not is_instance_valid(enemy) or enemy.is_dead or not _is_enemy_in_movement_corridor(enemy):
			continue
		var forward_dist: float = (enemy.position.x - position.x) * forward_dir
		if forward_dist >= 0.0:
			allowed_distance = minf(allowed_distance, maxf(0.0, forward_dist - ENEMY_CROSSING_BUFFER))
	for ally in get_tree().get_nodes_in_group("team_%d" % team):
		if ally == self or not is_instance_valid(ally) or ally.is_dead:
			continue
		if not _is_ally_in_movement_corridor(ally) or not _is_ally_in_front(ally, forward_dir):
			continue
		var forward_dist: float = (ally.position.x - position.x) * forward_dir
		allowed_distance = minf(allowed_distance, maxf(0.0, forward_dist - friendly_spacing))
	return maxf(0.0, allowed_distance)


func _move_forward(delta: float) -> float:
	var forward_dir: float = 1.0 if team == 0 else -1.0
	var allowed_distance: float = _move_forward_checked(move_speed * delta)
	position.x += forward_dir * allowed_distance
	return allowed_distance


func _is_ally_in_front(ally: Node2D, forward_dir: float) -> bool:
	var forward_dist: float = (ally.position.x - position.x) * forward_dir
	if abs(forward_dist) <= MOVEMENT_EPSILON:
		return ally.get_instance_id() < get_instance_id()
	return forward_dist > 0.0


func _is_ally_in_movement_corridor(ally: Node2D) -> bool:
	if abs(ally.position.y - position.y) < LANE_SPACING:
		return true
	return _is_changing_lane() and abs(ally.position.y - target_lane_y) < LANE_SPACING


func _is_enemy_in_movement_corridor(enemy: Node2D) -> bool:
	var lane_range: float = LANE_ATTACK_RANGE + ATTACK_RANGE_TOLERANCE
	if abs(enemy.position.y - position.y) <= lane_range:
		return true
	return _is_changing_lane() and abs(enemy.position.y - target_lane_y) <= lane_range


func _get_blocking_ally(stationary_only: bool = false) -> Node2D:
	var forward_dir: float = 1.0 if team == 0 else -1.0
	for ally in get_tree().get_nodes_in_group("team_%d" % team):
		if ally == self or not is_instance_valid(ally) or ally.is_dead:
			continue
		if stationary_only and ally.state == State.WALKING:
			continue
		if not _is_ally_in_movement_corridor(ally) or not _is_ally_in_front(ally, forward_dir):
			continue
		var forward_dist: float = (ally.position.x - position.x) * forward_dir
		if forward_dist <= friendly_spacing + SPACING_EPSILON:
			return ally
	return null


func _find_frontmost_enemy() -> Node2D:
	var closest: Node2D = null
	var best_forward: float = INF
	var best_lane: float = INF
	var forward_dir: float = 1.0 if team == 0 else -1.0
	for enemy in get_tree().get_nodes_in_group("team_%d" % (1 - team)):
		if not is_instance_valid(enemy) or enemy.is_dead:
			continue
		var forward_dist: float = (enemy.position.x - position.x) * forward_dir
		var lane_dist: float = abs(position.y - enemy.position.y)
		if forward_dist < -ATTACK_RANGE_TOLERANCE or forward_dist > attack_range + ATTACK_RANGE_TOLERANCE:
			continue
		if lane_dist > LANE_ATTACK_RANGE + ATTACK_RANGE_TOLERANCE:
			continue
		if forward_dist < best_forward or (is_equal_approx(forward_dist, best_forward) and lane_dist < best_lane):
			closest = enemy
			best_forward = forward_dist
			best_lane = lane_dist
		elif is_equal_approx(forward_dist, best_forward) and is_equal_approx(lane_dist, best_lane) and enemy == target_troop:
			closest = enemy
	return closest


func take_damage(amount: int, hit_direction: float = 0.0) -> void:
	if is_dead or amount <= 0:
		return
	hp -= amount
	if is_zero_approx(hit_direction):
		hit_blood.direction = Vector2(0, -1)
	else:
		hit_blood.direction = Vector2(hit_direction, -0.65).normalized()
	hit_blood.restart()
	_update_bleeding()
	if hp <= 0:
		_die()


func _update_bleeding() -> void:
	bleeding_blood.emitting = not is_dead and hp > 0 and max_hp > 0 and float(hp) / float(max_hp) < 0.5


func _die() -> void:
	is_dead = true
	bleeding_blood.emitting = false
	body_sprite.visible = false
	set_physics_process(false)
	died.emit(self)
	var death_timer: SceneTreeTimer = get_tree().create_timer(hit_blood.lifetime)
	death_timer.timeout.connect(queue_free)
