extends Camera2D

var scroll_speed: float = 700.0

const WORLD_WIDTH: float = 3840.0
const WORLD_Y_MIN: float = -380.0
const WORLD_Y_MAX: float = 1060.0


func _ready() -> void:
	limit_left = 0
	limit_right = int(WORLD_WIDTH)
	limit_top = int(WORLD_Y_MIN)
	limit_bottom = int(WORLD_Y_MAX)
	position = Vector2(640, 340)
	_clamp_to_limits()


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

	_clamp_to_limits()


func _clamp_to_limits() -> void:
	var viewport_size: Vector2 = get_viewport_rect().size
	var half_view: Vector2 = Vector2(
		viewport_size.x / (2.0 * zoom.x),
		viewport_size.y / (2.0 * zoom.y)
	)
	var min_x: float = limit_left + half_view.x
	var max_x: float = limit_right - half_view.x
	var min_y: float = limit_top + half_view.y
	var max_y: float = limit_bottom - half_view.y

	position.x = clampf(position.x, min_x, max_x) if min_x <= max_x else (limit_left + limit_right) * 0.5
	position.y = clampf(position.y, min_y, max_y) if min_y <= max_y else (limit_top + limit_bottom) * 0.5
