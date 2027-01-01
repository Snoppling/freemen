extends StaticBody2D

const PROJECTILE_SCENE: PackedScene = preload("res://scenes/projectile.tscn")

var range_radius: float = 150.0
var fire_rate: float = 1.0
var damage: int = 10
var cost: int = 50
var cooldown: float = 0.0
var target: Node2D = null

@onready var range_circle: Node2D = $RangeCircle
@onready var muzzle: Node2D = $Muzzle


func _ready() -> void:
	add_to_group("towers")
	range_circle.scale = Vector2(range_radius / 32.0, range_radius / 32.0)


func setup(p_range: float, p_fire_rate: float, p_damage: int, p_cost: int) -> void:
	range_radius = p_range
	fire_rate = p_fire_rate
	damage = p_damage
	cost = p_cost


func _physics_process(delta: float) -> void:
	if cooldown > 0.0:
		cooldown -= delta
		return

	if not is_instance_valid(target) or not _is_in_range(target):
		target = _find_target()

	if target != null:
		_shoot()
		cooldown = 1.0 / fire_rate


func _find_target() -> Node2D:
	var enemies: Array = get_tree().get_nodes_in_group("enemies")
	var closest: Node2D = null
	var closest_dist: float = range_radius

	for enemy in enemies:
		if not is_instance_valid(enemy) or enemy.is_dead:
			continue
		var dist: float = global_position.distance_to(enemy.global_position)
		if dist <= range_radius and dist < closest_dist:
			closest = enemy
			closest_dist = dist

	return closest


func _is_in_range(node: Node2D) -> bool:
	return global_position.distance_to(node.global_position) <= range_radius


func _shoot() -> void:
	var projectile := PROJECTILE_SCENE.instantiate()
	get_tree().current_scene.get_node("ProjectileContainer").add_child(projectile)
	projectile.global_position = muzzle.global_position
	projectile.setup(target, damage)
