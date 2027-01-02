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
const SPAWN_CLEAR_OFFSET: float = 120.0
const SPAWN_Y_OFFSET: float = -35.0
const FORMATION_RANGE_OFFSET_MAX: float = 12.0
const FORMATION_LANE_OFFSET_MAX: float = 20.0
const FRIENDLY_SEPARATION_X: float = 24.0
const FRIENDLY_SEPARATION_Y: float = 20.0
const FRONT_LINE_BAND: float = 90.0
const TARGET_CROWD_PENALTY: float = 28.0
const TARGET_STICKINESS_BONUS: float = 12.0
const WALK_ANIMATION_HOLD: float = 0.12
const WORLD_MIN_X: float = 20.0
const WORLD_MAX_X: float = 3820.0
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
var enemy_building: Node2D = null
var spawn_building: Node2D = null
var has_cleared_spawn_building: bool = true
var is_dead: bool = false

@export var blood_particle_texture: Texture2D

const LANE_MIN_Y: float = 540.0
const LANE_MAX_Y: float = 600.0
const LANE_ATTACK_RANGE: float = 20.0
const ATTACK_RANGE_TOLERANCE: float = 0.75
const LANE_CHANGE_STEP: float = 14.0
const LANE_CHANGE_SPEED: float = 40.0

var lane_y: float = 0.0
var target_lane_y: float = 0.0
var formation_range_offset: float = 0.0
var formation_lane_offset: float = 0.0
var walk_hold_timer: float = 0.0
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
	lane_y = clampf(p_lane_y, LANE_MIN_Y, LANE_MAX_Y)
	target_lane_y = lane_y
	enemy_building = p_enemy_building
	spawn_building = p_spawn_building
	has_cleared_spawn_building = spawn_building == null
	if has_cleared_spawn_building:
		position.y = lane_y
	else:
		position.y = spawn_building.position.y + SPAWN_Y_OFFSET
		target_lane_y = position.y
	formation_range_offset = randf_range(0.0, FORMATION_RANGE_OFFSET_MAX)
	formation_lane_offset = randf_range(-FORMATION_LANE_OFFSET_MAX, FORMATION_LANE_OFFSET_MAX)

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
	_update_bleeding()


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
	var previous_position: Vector2 = position

	if has_cleared_spawn_building and (state == State.WALKING or state == State.FIGHTING) and abs(position.y - target_lane_y) > 0.5:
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
		walk_hold_timer = WALK_ANIMATION_HOLD
	else:
		walk_hold_timer = maxf(0.0, walk_hold_timer - delta)
	_update_animation(delta, walk_hold_timer > 0.0 and not is_engaging)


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
	var enemy = _find_frontmost_enemy()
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
	if not has_cleared_spawn_building or abs(position.y - target_lane_y) > 1.0:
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


func _get_formation_position(target: Node2D) -> Vector2:
	var forward_dir: float = 1.0 if team == 0 else -1.0
	return Vector2(
		target.position.x - forward_dir * (attack_range - formation_range_offset),
		clampf(target.position.y + formation_lane_offset, LANE_MIN_Y, LANE_MAX_Y)
	)


static func separate_pair(a, b) -> void:
	if not is_instance_valid(a) or not is_instance_valid(b) or a == b:
		return
	if a.is_dead or b.is_dead or a.team != b.team or not a.has_cleared_spawn_building or not b.has_cleared_spawn_building:
		return
	var offset: Vector2 = a.position - b.position
	if abs(offset.x) >= FRIENDLY_SEPARATION_X or abs(offset.y) >= FRIENDLY_SEPARATION_Y:
		return
	var forward_dir: float = 1.0 if a.team == 0 else -1.0
	var lane_direction: float = sign(offset.y)
	if is_zero_approx(lane_direction):
		lane_direction = -1.0 if a.get_instance_id() < b.get_instance_id() else 1.0
	var depth_correction: float = FRIENDLY_SEPARATION_X - abs(offset.x)
	var lane_correction: float = FRIENDLY_SEPARATION_Y - abs(offset.y)
	if a.state == State.FIGHTING or b.state == State.FIGHTING or lane_correction <= depth_correction:
		var half_lane_correction: float = lane_correction * 0.5
		a.position.y = clampf(a.position.y + lane_direction * half_lane_correction, LANE_MIN_Y, LANE_MAX_Y)
		b.position.y = clampf(b.position.y - lane_direction * half_lane_correction, LANE_MIN_Y, LANE_MAX_Y)
		if abs(a.position.y - b.position.y) >= FRIENDLY_SEPARATION_Y - 0.01:
			return
	if a.position.x * forward_dir < b.position.x * forward_dir:
		a.position.x -= forward_dir * depth_correction
	else:
		b.position.x -= forward_dir * depth_correction
	a.position.x = clampf(a.position.x, WORLD_MIN_X, WORLD_MAX_X)
	b.position.x = clampf(b.position.x, WORLD_MIN_X, WORLD_MAX_X)


func _fight(delta: float) -> void:
	var enemy: Node2D = _find_frontmost_enemy()
	if enemy == null:
		target_troop = null
		state = State.WALKING
		return

	target_troop = enemy
	var desired_position: Vector2 = _get_formation_position(target_troop)
	target_lane_y = desired_position.y
	var forward_dir: float = 1.0 if team == 0 else -1.0
	var desired_dx: float = desired_position.x - position.x
	var desired_forward_dx: float = desired_dx * forward_dir
	if desired_forward_dx > 0.5:
		_move_forward_checked(minf(move_speed * delta, desired_forward_dx))
		return

	var forward_dist: float = (target_troop.position.x - position.x) * forward_dir
	if forward_dist < -attack_range:
		target_troop = null
		state = State.WALKING
		return
	if forward_dist > attack_range + ATTACK_RANGE_TOLERANCE or abs(position.y - target_troop.position.y) > LANE_ATTACK_RANGE + ATTACK_RANGE_TOLERANCE:
		return

	is_engaging = true
	if attack_timer <= 0.0:
		attack_timer = attack_interval
		var hit_direction: float = sign(target_troop.position.x - position.x)
		if is_zero_approx(hit_direction):
			hit_direction = forward_dir
		target_troop.take_damage(damage, hit_direction)


func _attack_building(_delta: float) -> void:
	if enemy_building == null or not is_instance_valid(enemy_building):
		state = State.WALKING
		return

	if attack_timer <= 0.0:
		attack_timer = attack_interval
		enemy_building.take_damage(damage)


func _move_forward_checked(distance: float) -> void:
	var forward_dir: float = 1.0 if team == 0 else -1.0
	var allowed_distance: float = distance
	for enemy in get_tree().get_nodes_in_group("team_%d" % (1 - team)):
		if not is_instance_valid(enemy) or enemy.is_dead:
			continue
		var forward_dist: float = (enemy.position.x - position.x) * forward_dir
		if forward_dist >= 0.0:
			allowed_distance = minf(allowed_distance, maxf(0.0, forward_dist - ENEMY_CROSSING_BUFFER))
	position.x += forward_dir * allowed_distance


func _move_forward(delta: float) -> void:
	_move_forward_checked(move_speed * delta)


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


func _find_frontmost_enemy() -> Node2D:
	var candidates: Array[Dictionary] = []
	var front_dist: float = INF
	var forward_dir: float = 1.0 if team == 0 else -1.0
	for enemy in get_tree().get_nodes_in_group("team_%d" % (1 - team)):
		if not is_instance_valid(enemy) or enemy.is_dead:
			continue
		var forward_dist: float = (enemy.position.x - position.x) * forward_dir
		if forward_dist < 0.0:
			continue
		var ranked_dist: float = maxf(0.0, forward_dist)
		front_dist = minf(front_dist, ranked_dist)
		candidates.append({
			"enemy": enemy,
			"forward": ranked_dist,
			"lane": abs(position.y - enemy.position.y),
		})

	var closest: Node2D = null
	var best_score: float = INF
	var best_lane: float = INF
	for candidate in candidates:
		if float(candidate["forward"]) > front_dist + FRONT_LINE_BAND:
			continue
		var enemy: Node2D = candidate["enemy"]
		var attackers: int = 0
		for ally in get_tree().get_nodes_in_group("team_%d" % team):
			if ally == self or not is_instance_valid(ally) or ally.is_dead:
				continue
			if ally.target_troop == enemy:
				attackers += 1
		var crowd_penalty: float = float(maxi(0, attackers - 1)) * TARGET_CROWD_PENALTY
		var score: float = float(candidate["lane"]) + crowd_penalty + (float(candidate["forward"]) - front_dist) * 0.15
		if enemy == target_troop:
			score -= TARGET_STICKINESS_BONUS
		if score < best_score or (is_equal_approx(score, best_score) and float(candidate["lane"]) < best_lane):
			closest = enemy
			best_score = score
			best_lane = float(candidate["lane"])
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
