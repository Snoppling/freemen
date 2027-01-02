extends SceneTree

const TROOP_SCENE: PackedScene = preload("res://scenes/troop.tscn")
const MAIN_SCENE: PackedScene = preload("res://scenes/main.tscn")
const TROOP_SCRIPT = preload("res://scripts/troop.gd")
const LANE_VALUES: Array[float] = [540.0, 560.0, 580.0, 600.0]

var failures: int = 0


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	seed(73021)
	_test_fixed_lane_geometry()
	_test_spawn_spreads_to_assigned_lane_without_stopping()
	_test_unobstructed_troop_stays_in_lane()
	_test_stationary_blocker_uses_deterministic_adjacent_lane()
	_test_no_adjacent_space_means_waiting_in_lane()
	_test_walking_ally_does_not_trigger_lane_change()
	_test_spacing_boundary_is_blocked()
	_test_stationary_waiting_suppresses_walk_animation()
	_test_walk_restart_preserves_animation_phase()
	_test_walk_speed_variation_preserves_restart_phase()
	_test_adjacent_lane_enemy_is_attacked_without_movement()
	_test_distant_lane_enemy_does_not_trigger_combat()
	_test_blocked_fighter_does_not_attack_through_ally()
	_test_main_spawn_lanes_and_queue()
	_test_large_battle_obeys_lane_and_combat_rules()
	if failures == 0:
		print("All fixed-lane movement checks passed.")
	else:
		printerr("%d fixed-lane check(s) failed." % failures)
	quit(0 if failures == 0 else 1)


func _check(condition: bool, message: String) -> void:
	if condition:
		print("PASS: ", message)
	else:
		failures += 1
		printerr("FAIL: ", message)


func _make_world() -> Node2D:
	var world: Node2D = Node2D.new()
	root.add_child(world)
	var building: Node2D = Node2D.new()
	world.add_child(building)
	building.position = Vector2(2000, 590)
	return world


func _make_troop(world: Node2D, team: int, at: Vector2) -> CharacterBody2D:
	var troop: CharacterBody2D = TROOP_SCENE.instantiate()
	world.add_child(troop)
	troop.set_physics_process(false)
	troop.setup(team, at.y, null)
	troop.position.x = at.x
	troop.target_lane_y = troop.lane_y
	return troop


func _test_fixed_lane_geometry() -> void:
	var valid: bool = true
	for i in range(TROOP_SCRIPT.LANE_COUNT):
		if not is_equal_approx(TROOP_SCRIPT.get_lane_y(i), LANE_VALUES[i]):
			valid = false
		if TROOP_SCRIPT.get_lane_index(LANE_VALUES[i]) != i:
			valid = false
	_check(valid, "four fixed lane centers map to stable lane indices")
	var world: Node2D = _make_world()
	var troop: CharacterBody2D = _make_troop(world, 0, Vector2(100, 573))
	_check(is_equal_approx(troop.lane_y, 580.0) and is_equal_approx(troop.position.y, 580.0), "setup assigns and occupies a fixed lane without random offsets")
	world.free()


func _test_spawn_spreads_to_assigned_lane_without_stopping() -> void:
	var world: Node2D = _make_world()
	var spawn_building: Node2D = world.get_child(0)
	spawn_building.position = Vector2(200, 590)
	var troop: CharacterBody2D = TROOP_SCENE.instantiate()
	world.add_child(troop)
	troop.set_physics_process(false)
	troop.setup(0, 600.0, null, spawn_building)
	troop.position = Vector2(320, 555)
	troop.target_lane_y = 555.0
	troop._physics_process(1.0 / 60.0)
	_check(troop.has_cleared_spawn_building and is_equal_approx(troop.target_lane_y, 600.0), "clearing the building assigns the predetermined fixed lane")
	var previous_x: float = troop.position.x
	var stalled: bool = false
	for frame in range(90):
		previous_x = troop.position.x
		troop._physics_process(1.0 / 60.0)
		if troop._is_changing_lane() and is_equal_approx(previous_x, troop.position.x):
			stalled = true
	_check(not stalled and troop.position.x > 320.0, "spreading into a clear lane does not stop forward movement")
	_check(is_equal_approx(troop.position.y, 600.0) and is_equal_approx(troop.target_lane_y, 600.0), "spawn spreading finishes exactly on the assigned lane")
	world.free()


func _test_unobstructed_troop_stays_in_lane() -> void:
	var world: Node2D = _make_world()
	var troop: CharacterBody2D = _make_troop(world, 0, Vector2(100, 560))
	for frame in range(120):
		troop._physics_process(1.0 / 60.0)
	_check(troop.position.x > 200.0, "an unobstructed troop advances normally")
	_check(is_equal_approx(troop.position.y, 560.0) and is_equal_approx(troop.target_lane_y, 560.0), "an unobstructed troop never changes lanes randomly")
	world.free()


func _test_stationary_blocker_uses_deterministic_adjacent_lane() -> void:
	var world: Node2D = _make_world()
	var back: CharacterBody2D = _make_troop(world, 0, Vector2(100, 560))
	var front: CharacterBody2D = _make_troop(world, 0, Vector2(120, 560))
	front.state = TROOP_SCRIPT.State.FIGHTING
	front.is_engaging = true
	back._walk(1.0 / 60.0)
	_check(is_equal_approx(back.target_lane_y, 540.0) and is_equal_approx(back.lane_y, 540.0), "a stationary blocker triggers the deterministic upper adjacent lane first")
	var pushed_while_changing: bool = false
	for frame in range(30):
		var previous_x: float = back.position.x
		back._physics_process(1.0 / 60.0)
		if back._is_changing_lane() and not is_equal_approx(back.position.x, previous_x):
			pushed_while_changing = true
	_check(not pushed_while_changing, "a blocked troop does not push forward while changing lanes")
	_check(is_equal_approx(back.position.y, 540.0), "a clear adjacent-lane move finishes on the fixed lane center")
	world.free()


func _test_no_adjacent_space_means_waiting_in_lane() -> void:
	var world: Node2D = _make_world()
	var back: CharacterBody2D = _make_troop(world, 0, Vector2(100, 560))
	var front: CharacterBody2D = _make_troop(world, 0, Vector2(120, 560))
	var upper: CharacterBody2D = _make_troop(world, 0, Vector2(100, 540))
	var lower: CharacterBody2D = _make_troop(world, 0, Vector2(100, 580))
	for troop in [front, upper, lower]:
		troop.state = TROOP_SCRIPT.State.FIGHTING
		troop.is_engaging = true
	for frame in range(60):
		back._physics_process(1.0 / 60.0)
	_check(is_equal_approx(back.position.x, 100.0) and is_equal_approx(back.position.y, 560.0), "a troop with no adjacent space waits without pushing or drifting")
	_check(is_equal_approx(back.target_lane_y, 560.0), "failed lane checks leave the current lane reservation unchanged")
	world.free()


func _test_walking_ally_does_not_trigger_lane_change() -> void:
	var world: Node2D = _make_world()
	var back: CharacterBody2D = _make_troop(world, 0, Vector2(100, 560))
	var front: CharacterBody2D = _make_troop(world, 0, Vector2(120, 560))
	front.state = TROOP_SCRIPT.State.WALKING
	back._walk(1.0 / 60.0)
	_check(is_equal_approx(back.target_lane_y, 560.0) and is_equal_approx(back.position.x, 100.0), "a walking ally causes waiting rather than a random lane change")
	world.free()


func _test_spacing_boundary_is_blocked() -> void:
	for gap in [23.0, 23.01]:
		var world: Node2D = _make_world()
		var back: CharacterBody2D = _make_troop(world, 0, Vector2(100, 560))
		var front: CharacterBody2D = _make_troop(world, 0, Vector2(100.0 + gap, 560))
		front.state = TROOP_SCRIPT.State.FIGHTING
		back._walk(1.0 / 60.0)
		_check(back._get_blocking_ally() != null and back.is_waiting, "a stationary ally at gap %.2f counts as blocking" % gap)
		_check(is_equal_approx(back.position.x, 100.0) and is_equal_approx(back.target_lane_y, 540.0), "gap %.2f triggers a lane check without micro-movement" % gap)
		world.free()
	var world: Node2D = _make_world()
	var back: CharacterBody2D = _make_troop(world, 0, Vector2(100, 560))
	var front: CharacterBody2D = _make_troop(world, 0, Vector2(123.10, 560))
	front.state = TROOP_SCRIPT.State.FIGHTING
	var initially_blocked: bool = back._get_blocking_ally() != null
	back._walk(1.0 / 60.0)
	_check(not initially_blocked and back.position.x > 100.0 and not back.is_waiting, "an ally beyond the spacing tolerance does not cause waiting")
	world.free()


func _test_stationary_waiting_suppresses_walk_animation() -> void:
	var world: Node2D = _make_world()
	var back: CharacterBody2D = _make_troop(world, 0, Vector2(100, 560))
	var front: CharacterBody2D = _make_troop(world, 0, Vector2(123, 560))
	var upper: CharacterBody2D = _make_troop(world, 0, Vector2(100, 540))
	var lower: CharacterBody2D = _make_troop(world, 0, Vector2(100, 580))
	for troop in [front, upper, lower]:
		troop.state = TROOP_SCRIPT.State.FIGHTING
	back.walk_hold_timer = TROOP_SCRIPT.WALK_ANIMATION_HOLD
	back.body_sprite.play(&"walk")
	back._physics_process(1.0 / 60.0)
	_check(back.is_waiting and back.body_sprite.animation == &"idle", "a stationary waiting troop immediately leaves the walk animation")
	_check(is_equal_approx(back.walk_hold_timer, 0.0), "waiting clears the walk hold instead of animating in place")
	world.free()
	var moving_world: Node2D = _make_world()
	var moving: CharacterBody2D = _make_troop(moving_world, 0, Vector2(100, 560))
	var blocker: CharacterBody2D = _make_troop(moving_world, 0, Vector2(123, 560))
	blocker.state = TROOP_SCRIPT.State.FIGHTING
	moving._physics_process(1.0 / 60.0)
	moving._physics_process(1.0 / 60.0)
	_check(moving._is_changing_lane() and not moving.is_waiting and moving.body_sprite.animation == &"walk", "real lane movement still plays the walk animation")
	moving_world.free()


func _test_walk_restart_preserves_animation_phase() -> void:
	var world: Node2D = _make_world()
	var troop: CharacterBody2D = _make_troop(world, 0, Vector2(100, 560))
	troop._update_animation(0.0, true)
	troop.body_sprite.frame = 3
	troop.body_sprite.frame_progress = 0.25
	troop._update_animation(0.0, false)
	_check(troop.body_sprite.animation == &"idle" and troop.walk_frame == 3 and is_equal_approx(troop.walk_frame_progress, 0.25), "leaving walk stores the current animation phase")
	troop._update_animation(0.0, true)
	_check(troop.body_sprite.animation == &"walk" and troop.body_sprite.frame == 3 and is_equal_approx(troop.body_sprite.frame_progress, 0.25), "restarting walk restores the phase instead of randomizing it")
	world.free()


func _test_walk_speed_variation_preserves_restart_phase() -> void:
	var world: Node2D = _make_world()
	var troops: Array = []
	var speeds: Dictionary = {}
	var phases: Dictionary = {}
	var valid_speeds: bool = true
	var minimum_speed: float = TROOP_SCRIPT.HALFLING_WALK_FPS * (1.0 - TROOP_SCRIPT.WALK_SPEED_VARIATION)
	var maximum_speed: float = TROOP_SCRIPT.HALFLING_WALK_FPS * (1.0 + TROOP_SCRIPT.WALK_SPEED_VARIATION)
	for i in range(12):
		var troop: CharacterBody2D = _make_troop(world, 0, Vector2(100.0 + float(i) * 30.0, 560))
		troops.append(troop)
		var speed: float = troop.walk_animation_speed
		speeds[speed] = true
		phases["%d:%f" % [troop.walk_frame, troop.walk_frame_progress]] = true
		if speed < minimum_speed or speed > maximum_speed:
			valid_speeds = false
		if not is_equal_approx(troop.body_sprite.sprite_frames.get_animation_speed(&"walk"), speed):
			valid_speeds = false
	_check(valid_speeds, "per-troop walk speeds stay within variation bounds and apply to SpriteFrames")
	_check(speeds.size() > 1 and phases.size() > 1, "troops receive varied walk speeds and initial phases")
	var first: CharacterBody2D = troops[0]
	var initial_speed: float = first.walk_animation_speed
	var initial_frame: int = first.walk_frame
	var initial_progress: float = first.walk_frame_progress
	first._update_animation(0.0, true)
	first._update_animation(0.0, false)
	first._update_animation(0.0, true)
	_check(is_equal_approx(first.walk_animation_speed, initial_speed) and first.body_sprite.frame == initial_frame and is_equal_approx(first.body_sprite.frame_progress, initial_progress), "speed variation does not change phase preservation across restarts")
	world.free()


func _test_adjacent_lane_enemy_is_attacked_without_movement() -> void:
	var world: Node2D = _make_world()
	var troop: CharacterBody2D = _make_troop(world, 0, Vector2(300, 540))
	var enemy: CharacterBody2D = _make_troop(world, 1, Vector2(330, 560))
	troop.state = TROOP_SCRIPT.State.FIGHTING
	troop._fight(1.0 / 60.0)
	_check(enemy.hp == 25 and troop.is_engaging, "a troop attacks an enemy in the adjacent lane")
	_check(is_equal_approx(troop.position.x, 300.0) and is_equal_approx(troop.position.y, 540.0), "adjacent-lane combat does not move the attacker")
	_check(is_equal_approx(troop.target_lane_y, 540.0), "adjacent-lane combat does not reassign the attacker lane")
	world.free()


func _test_distant_lane_enemy_does_not_trigger_combat() -> void:
	var world: Node2D = _make_world()
	var troop: CharacterBody2D = _make_troop(world, 0, Vector2(300, 540))
	var enemy: CharacterBody2D = _make_troop(world, 1, Vector2(330, 580))
	troop._walk(1.0 / 60.0)
	_check(troop.state == TROOP_SCRIPT.State.WALKING and troop.position.x > 300.0, "an enemy two lanes away does not cause random combat or lane changes")
	world.free()


func _test_blocked_fighter_does_not_attack_through_ally() -> void:
	var world: Node2D = _make_world()
	var back: CharacterBody2D = _make_troop(world, 0, Vector2(300, 560))
	var front: CharacterBody2D = _make_troop(world, 0, Vector2(315, 560))
	var upper: CharacterBody2D = _make_troop(world, 0, Vector2(300, 540))
	var lower: CharacterBody2D = _make_troop(world, 0, Vector2(300, 580))
	var enemy: CharacterBody2D = _make_troop(world, 1, Vector2(330, 560))
	for troop in [back, front, upper, lower]:
		troop.state = TROOP_SCRIPT.State.FIGHTING
	back._fight(1.0 / 60.0)
	_check(enemy.hp == 30 and not back.is_engaging, "a blocked fighter waits instead of attacking through a stationary ally")
	_check(is_equal_approx(back.position.x, 300.0) and is_equal_approx(back.target_lane_y, 560.0), "a blocked fighter stays in place when every adjacent lane is full")
	world.free()


func _test_main_spawn_lanes_and_queue() -> void:
	var game: Node2D = MAIN_SCENE.instantiate()
	root.add_child(game)
	game.set_physics_process(false)
	game.enemy_ai.ai_active = false
	var assigned_lanes: Array[float] = []
	for i in range(4):
		assigned_lanes.append(game._next_lane_y(0))
	_check(assigned_lanes == LANE_VALUES, "main assigns spawn lanes round-robin across all four fixed lanes")
	for i in range(16):
		game._spawn_troop(0, game._next_lane_y(0))
	_check(game.troop_container.get_child_count() < 16 and not game.pending_spawns.is_empty(), "recruits wait behind the building when no nonoverlapping spawn point exists")
	var delta: float = 1.0 / 60.0
	var overlapped: bool = false
	var all_cleared: bool = false
	for frame in range(60 * 15):
		game._physics_process(delta)
		var troops: Array = game.troop_container.get_children()
		for troop in troops:
			troop.set_physics_process(false)
			troop._physics_process(delta)
		for i in range(troops.size()):
			for j in range(i + 1, troops.size()):
				if abs(troops[i].position.x - troops[j].position.x) < 12.0 and abs(troops[i].position.y - troops[j].position.y) < 12.0:
					overlapped = true
		all_cleared = game.troop_container.get_child_count() == 16 and game.pending_spawns.is_empty()
		if all_cleared:
			for troop in troops:
				if not troop.has_cleared_spawn_building:
					all_cleared = false
		if all_cleared:
			break
	_check(not overlapped, "queued spawns never create hard overlaps")
	_check(all_cleared, "all queued recruits eventually spawn and clear the building")
	game.free()


func _test_large_battle_obeys_lane_and_combat_rules() -> void:
	var world: Node2D = _make_world()
	var troops: Array = []
	for lane in range(4):
		for rank in range(3):
			troops.append(_make_troop(world, 0, Vector2(400.0 - float(rank) * 23.0, LANE_VALUES[lane])))
			troops.append(_make_troop(world, 1, Vector2(600.0 + float(rank) * 23.0, LANE_VALUES[lane])))
	var delta: float = 1.0 / 60.0
	var overlapped: bool = false
	var unexpected_lane_change: bool = false
	var fighting_movement: bool = false
	var waiting_animation: bool = false
	var battle_resolved: bool = false
	for frame in range(60 * 45):
		for troop in troops:
			if troop.is_dead:
				continue
			var previous_position: Vector2 = troop.position
			var previous_target_lane: float = troop.target_lane_y
			var previous_state: int = troop.state
			var stationary_block: bool = troop._get_blocking_ally(true) != null
			troop._physics_process(delta)
			if not is_equal_approx(previous_target_lane, troop.target_lane_y) and not stationary_block:
				unexpected_lane_change = true
			if previous_state == TROOP_SCRIPT.State.FIGHTING and troop.state == TROOP_SCRIPT.State.FIGHTING and not is_equal_approx(previous_position.x, troop.position.x):
				fighting_movement = true
			if troop.is_waiting and troop.team == 0 and troop.body_sprite.animation == &"walk":
				waiting_animation = true
			if abs(troop.position.x - previous_position.x) > 1.001 or abs(troop.position.y - previous_position.y) > 0.668:
				fighting_movement = true
		for i in range(troops.size()):
			var first: CharacterBody2D = troops[i]
			if first.is_dead:
				continue
			for j in range(i + 1, troops.size()):
				var second: CharacterBody2D = troops[j]
				if second.is_dead or first.team != second.team:
					continue
				if abs(first.position.x - second.position.x) < 12.0 and abs(first.position.y - second.position.y) < 12.0:
					overlapped = true
		var players_alive: bool = false
		var enemies_alive: bool = false
		for troop in troops:
			if not troop.is_dead:
				if troop.team == 0:
					players_alive = true
				else:
					enemies_alive = true
		if not players_alive or not enemies_alive:
			battle_resolved = true
			break
	_check(not unexpected_lane_change, "24-troop battle changes lanes only for a stationary blocker")
	_check(not fighting_movement, "24-troop battle has no fighting movement, pushing, or teleports")
	_check(not waiting_animation, "24-troop battle never plays walk animation while explicitly waiting")
	_check(not overlapped, "24-troop battle has no hard friendly overlaps")
	_check(battle_resolved, "24-troop battle resolves without deadlocking")
	world.free()
