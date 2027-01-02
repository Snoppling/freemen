extends SceneTree

const TROOP_SCENE: PackedScene = preload("res://scenes/troop.tscn")
const MAIN_SCENE: PackedScene = preload("res://scenes/main.tscn")
const TROOP_SCRIPT = preload("res://scripts/troop.gd")

var failures: int = 0


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	seed(73021)
	_test_blocked_fighter_waits_when_lanes_are_full()
	_test_blocked_fighter_uses_clear_adjacent_lane()
	_test_unobstructed_lane_change_keeps_forward_momentum()
	_test_lane_change_checks_destination_lane()
	_test_lane_clearance_checks_behind_and_reservations()
	_test_forward_movement_respects_friendly_and_lane_clearance()
	_test_blocked_fighter_attacks_when_in_range()
	_test_attacker_counts_exclude_dead_troops()
	_test_main_scene_builds_team_scoped_context()
	_test_large_spawn_queue_avoids_edge_stacking()
	_test_large_battle_has_no_teleports_or_hard_overlaps()
	if failures == 0:
		print("All troop movement checks passed.")
	else:
		printerr("%d troop movement check(s) failed." % failures)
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
	var building: Node2D = world.get_child(0)
	troop.setup(team, at.y, building)
	troop.position = at
	troop.lane_y = at.y
	troop.target_lane_y = at.y
	troop.formation_range_offset = 0.0
	troop.formation_lane_offset = 0.0
	return troop


func _update_context(troops: Array) -> void:
	var team_troops: Array = [[], []]
	for troop in troops:
		if not is_instance_valid(troop) or troop.is_dead:
			continue
		team_troops[troop.team].append(troop)
	for team in range(2):
		var attacker_counts: Dictionary = TROOP_SCRIPT.count_target_attackers(team_troops[team])
		for troop in team_troops[team]:
			troop.set_movement_context(team_troops[team], team_troops[1 - team], attacker_counts)


func _test_blocked_fighter_waits_when_lanes_are_full() -> void:
	var world: Node2D = _make_world()
	var back: CharacterBody2D = _make_troop(world, 0, Vector2(100, 560))
	var front: CharacterBody2D = _make_troop(world, 0, Vector2(120, 560))
	var upper_blocker: CharacterBody2D = _make_troop(world, 0, Vector2(100, 540))
	var lower_blocker: CharacterBody2D = _make_troop(world, 0, Vector2(100, 580))
	var enemy: CharacterBody2D = _make_troop(world, 1, Vector2(300, 560))
	var troops: Array = [back, front, upper_blocker, lower_blocker, enemy]
	back.state = TROOP_SCRIPT.State.FIGHTING
	_update_context(troops)
	var initial_position: Vector2 = back.position
	for frame in range(60):
		_update_context(troops)
		back._physics_process(1.0 / 60.0)
	_check(back.position.is_equal_approx(initial_position), "a blocked fighter waits without jitter when adjacent lanes are full")
	world.free()


func _test_blocked_fighter_uses_clear_adjacent_lane() -> void:
	var world: Node2D = _make_world()
	var back: CharacterBody2D = _make_troop(world, 0, Vector2(100, 560))
	var front: CharacterBody2D = _make_troop(world, 0, Vector2(120, 560))
	var enemy: CharacterBody2D = _make_troop(world, 1, Vector2(300, 560))
	var troops: Array = [back, front, enemy]
	back.state = TROOP_SCRIPT.State.FIGHTING
	_update_context(troops)
	back._fight(1.0)
	_check(is_equal_approx(back.position.x, 100.0), "a blocked fighter does not walk through the ally in front")
	_check(is_equal_approx(abs(back.target_lane_y - 560.0), TROOP_SCRIPT.LANE_CHANGE_STEP), "a blocked fighter reserves a clear adjacent lane")
	var reserved_lane: float = back.target_lane_y
	back._physics_process(0.25)
	_check(is_equal_approx(back.position.x, 100.0), "a blocked fighter does not advance during its lane change")
	_check(is_equal_approx(back.target_lane_y, reserved_lane), "a fighter keeps its reserved lane while changing lanes")
	_check(back.position.y < 560.0 or back.position.y > 560.0, "a fighter moves smoothly toward the reserved lane")
	world.free()


func _test_unobstructed_lane_change_keeps_forward_momentum() -> void:
	var world: Node2D = _make_world()
	var troop: CharacterBody2D = _make_troop(world, 0, Vector2(100, 540))
	var enemy: CharacterBody2D = _make_troop(world, 1, Vector2(400, 600))
	troop.state = TROOP_SCRIPT.State.FIGHTING
	troop.target_troop = enemy
	troop.target_lane_y = 600.0
	troop.enemy_building = null
	enemy.enemy_building = null
	_update_context([troop, enemy])
	var stalled: bool = false
	for frame in range(120):
		var previous_x: float = troop.position.x
		troop._physics_process(1.0 / 60.0)
		if troop._is_changing_lane() and is_equal_approx(troop.position.x, previous_x):
			stalled = true
	_check(not stalled, "an unobstructed troop keeps advancing while changing lanes")
	_check(troop.position.x > 200.0, "lane alignment does not cause a random forward stop")
	world.free()


func _test_lane_change_checks_destination_lane() -> void:
	var world: Node2D = _make_world()
	var troop: CharacterBody2D = _make_troop(world, 0, Vector2(100, 560))
	var destination_blocker: CharacterBody2D = _make_troop(world, 0, Vector2(120, 580))
	troop.target_lane_y = 580.0
	_update_context([troop, destination_blocker])
	_check(troop._is_blocked_by_friendly(), "a destination-lane obstacle blocks forward movement during a lane change")
	world.free()


func _test_lane_clearance_checks_behind_and_reservations() -> void:
	var world: Node2D = _make_world()
	var walker: CharacterBody2D = _make_troop(world, 0, Vector2(500, 560))
	var blocker: CharacterBody2D = _make_troop(world, 0, Vector2(520, 560))
	var behind: CharacterBody2D = _make_troop(world, 0, Vector2(490, 580))
	_update_context([walker, blocker, behind])
	_check(not walker._is_lane_clear(580.0), "an adjacent lane is not clear when an ally behind occupies it")
	behind.position = Vector2(490, 560)
	behind.target_lane_y = 580.0
	_check(not walker._is_lane_clear(580.0), "an adjacent lane reservation blocks another fighter from taking it")
	world.free()


func _test_forward_movement_respects_friendly_and_lane_clearance() -> void:
	var world: Node2D = _make_world()
	var troop: CharacterBody2D = _make_troop(world, 0, Vector2(100, 560))
	var ally: CharacterBody2D = _make_troop(world, 0, Vector2(130, 560))
	var other_lane_enemy: CharacterBody2D = _make_troop(world, 1, Vector2(300, 600))
	_update_context([troop, ally, other_lane_enemy])
	_check(is_equal_approx(troop._move_forward_checked(60.0), 7.0), "forward movement stops at friendly spacing")
	world.remove_child(ally)
	ally.queue_free()
	_update_context([troop, other_lane_enemy])
	_check(is_equal_approx(troop._move_forward_checked(60.0), 60.0), "an enemy in another lane does not block forward movement")
	world.free()


func _test_blocked_fighter_attacks_when_in_range() -> void:
	var world: Node2D = _make_world()
	var back: CharacterBody2D = _make_troop(world, 0, Vector2(270, 560))
	var front: CharacterBody2D = _make_troop(world, 0, Vector2(285, 560))
	var enemy: CharacterBody2D = _make_troop(world, 1, Vector2(300, 560))
	back.state = TROOP_SCRIPT.State.FIGHTING
	back.target_troop = enemy
	back.formation_range_offset = 12.0
	_update_context([back, front, enemy])
	back._fight(1.0)
	_check(enemy.hp == 25, "a blocked fighter still attacks when its target is in range")
	_check(is_equal_approx(back.position.x, 270.0), "attacking in range does not push a blocked fighter forward")
	world.free()


func _test_attacker_counts_exclude_dead_troops() -> void:
	var world: Node2D = _make_world()
	var first: CharacterBody2D = _make_troop(world, 0, Vector2(100, 540))
	var second: CharacterBody2D = _make_troop(world, 0, Vector2(100, 560))
	var dead: CharacterBody2D = _make_troop(world, 0, Vector2(100, 580))
	var unassigned: CharacterBody2D = _make_troop(world, 0, Vector2(120, 600))
	var enemy: CharacterBody2D = _make_troop(world, 1, Vector2(300, 560))
	first.target_troop = enemy
	second.target_troop = enemy
	dead.target_troop = enemy
	dead.is_dead = true
	var counts: Dictionary = TROOP_SCRIPT.count_target_attackers([first, second, dead, unassigned, enemy])
	_check(int(counts.get(enemy.get_instance_id(), 0)) == 2, "target attacker counts are precomputed and exclude dead troops")
	world.free()


func _test_main_scene_builds_team_scoped_context() -> void:
	var game: Node2D = MAIN_SCENE.instantiate()
	root.add_child(game)
	game.enemy_ai.ai_active = false
	var players: Array = []
	var enemies: Array = []
	for i in range(3):
		game._spawn_troop(0, 540.0 + float(i) * 20.0)
		players.append(game.troop_container.get_child(game.troop_container.get_child_count() - 1))
		game._spawn_troop(1, 540.0 + float(i) * 20.0)
		enemies.append(game.troop_container.get_child(game.troop_container.get_child_count() - 1))
	players[0].target_troop = enemies[0]
	players[1].target_troop = enemies[0]
	enemies[0].target_troop = players[2]
	game._physics_process(0.0)
	_check(game.process_physics_priority < 0, "the main scene builds movement context before troop physics")
	_check(players[0].has_movement_context and players[0].movement_allies.size() == 3 and players[0].movement_enemies.size() == 3, "the main scene supplies cached ally and enemy arrays")
	_check(int(players[0].movement_attacker_counts.get(enemies[0].get_instance_id(), 0)) == 2, "the main scene precomputes friendly target attacker counts")
	_check(int(players[0].movement_attacker_counts.get(players[2].get_instance_id(), 0)) == 0, "opposing team targets do not contaminate attacker counts")
	game.free()


func _test_large_spawn_queue_avoids_edge_stacking() -> void:
	var game: Node2D = MAIN_SCENE.instantiate()
	root.add_child(game)
	game.set_physics_process(false)
	game.enemy_ai.ai_active = false
	for i in range(16):
		game._spawn_troop(0, 540.0 + float(i % 4) * 20.0)
	_check(game.troop_container.get_child_count() < 16 and not game.pending_spawns.is_empty(), "excess recruits wait instead of stacking at the world edge")
	var initial_overlap: bool = false
	var initial_troops: Array = game.troop_container.get_children()
	for i in range(initial_troops.size()):
		for j in range(i + 1, initial_troops.size()):
			if abs(initial_troops[i].position.x - initial_troops[j].position.x) < 23.0:
				initial_overlap = true
	_check(not initial_overlap, "initial spawn positions preserve friendly spacing")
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
	_check(not overlapped, "queued recruits enter without hard overlaps")
	_check(all_cleared, "all queued recruits spawn and clear their building")
	game.free()


func _test_large_battle_has_no_teleports_or_hard_overlaps() -> void:
	var world: Node2D = _make_world()
	var troops: Array = []
	for lane in range(4):
		var y: float = 540.0 + float(lane) * 20.0
		for rank in range(3):
			var ally: CharacterBody2D = _make_troop(world, 0, Vector2(400.0 - float(rank) * 23.0, y))
			var enemy: CharacterBody2D = _make_troop(world, 1, Vector2(600.0 + float(rank) * 23.0, y))
			ally.enemy_building = null
			enemy.enemy_building = null
			troops.append(ally)
			troops.append(enemy)
	var delta: float = 1.0 / 60.0
	var teleported: bool = false
	var overlapped: bool = false
	var battle_resolved: bool = false
	for frame in range(60 * 45):
		_update_context(troops)
		var previous_positions: Dictionary = {}
		for troop in troops:
			if not troop.is_dead:
				previous_positions[troop.get_instance_id()] = troop.position
		for troop in troops:
			if not troop.is_dead:
				troop._physics_process(delta)
		for troop in troops:
			if troop.is_dead:
				continue
			var previous: Vector2 = previous_positions[troop.get_instance_id()]
			if abs(troop.position.x - previous.x) > 1.001 or abs(troop.position.y - previous.y) > 0.668:
				teleported = true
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
	_check(not teleported, "24-troop battle has no separation teleports or speed spikes")
	_check(not overlapped, "24-troop battle has no hard friendly overlaps")
	_check(battle_resolved, "24-troop battle resolves instead of deadlocking")
	world.free()
