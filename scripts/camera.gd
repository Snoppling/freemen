extends Camera2D

var scroll_speed: float = 700.0

const WORLD_WIDTH: float = 3840.0
const WORLD_Y_MIN: float = -140.0
const WORLD_Y_MAX: float = 1060.0


func _ready() -> void:
	limit_left = 0
	limit_right = int(WORLD_WIDTH)
	limit_top = int(WORLD_Y_MIN)
	limit_bottom = int(WORLD_Y_MAX)
	position = Vector2(640, 460)


func _process(delta: float) -> void:
	var direction: Vector2 = Vector2.ZERO

	if Input.is_key_pressed(KEY_A) or Input.is_key_pressed(KEY_LEFT):
		direction.x -= 1.0
	if Input.is_key_pressed(KEY_D) or Input.is_key_pressed(KEY_RIGHT):
		direction.x += 1.0
	if Input.is_key_pressed(KEY_W) or Input.is_key_pressed(KEY_UP):
		direction.y -= 1.0
	if Input.is_key_pressed(KEY_S) or Input.is_key_pressed(KEY_DOWN):
		direction.y += 1.0

	if direction != Vector2.ZERO:
		direction = direction.normalized()
		position += direction * scroll_speed * delta
