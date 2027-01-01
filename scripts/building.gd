extends StaticBody2D

signal destroyed(building: Node2D)

var max_hp: int = 500
var hp: int = 500
var team: int = 0
var building_name: String = "Longhouse"
var is_destroyed: bool = false

@onready var body_sprite: Sprite2D = $Body
@onready var hp_bar_bg: ColorRect = $HPBarBG
@onready var hp_bar_fill: ColorRect = $HPBarFill
@onready var name_label: Label = $NameLabel


func setup(p_team: int, p_name: String, p_hp: int) -> void:
	team = p_team
	building_name = p_name
	max_hp = p_hp
	hp = p_hp
	if team == 0:
		body_sprite.modulate = Color(1, 1, 1)
	else:
		body_sprite.modulate = Color(0.8, 0.5, 0.5)
	name_label.text = p_name
	_update_hp_bar()


func take_damage(amount: int) -> void:
	if is_destroyed:
		return
	hp -= amount
	_update_hp_bar()
	if hp <= 0:
		_destroy()


func _update_hp_bar() -> void:
	var ratio: float = float(hp) / float(max_hp)
	hp_bar_fill.size.x = 120.0 * ratio
	hp_bar_fill.color = Color.GREEN if ratio > 0.5 else (Color.YELLOW if ratio > 0.25 else Color.RED)


func _destroy() -> void:
	is_destroyed = true
	destroyed.emit(self)
	body_sprite.modulate = Color(0.3, 0.3, 0.3)
