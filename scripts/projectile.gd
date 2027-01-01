extends Area2D

var target: Node2D = null
var damage: int = 10
var speed: float = 400.0

@onready var sprite: ColorRect = $ColorRect


func setup(p_target: Node2D, p_damage: int) -> void:
	target = p_target
	damage = p_damage


func _ready() -> void:
	body_entered.connect(_on_body_entered)


func _physics_process(delta: float) -> void:
	if not is_instance_valid(target) or target.is_dead:
		queue_free()
		return

	var direction: Vector2 = (target.global_position - global_position).normalized()
	global_position += direction * speed * delta
	rotation = direction.angle()

	if global_position.distance_to(target.global_position) < 12.0:
		_hit_target()


func _on_body_entered(body: Node2D) -> void:
	if body.is_in_group("enemies"):
		_hit_target()


func _hit_target() -> void:
	if is_instance_valid(target) and not target.is_dead:
		target.take_damage(damage)
	queue_free()
