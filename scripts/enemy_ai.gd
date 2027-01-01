extends Node

signal spawn_troop(team: int)

var money: int = 30
var money_per_second: float = 8.0
var save_threshold: int = 60
var troop_cost: int = 20
var ai_active: bool = true
var save_mode: bool = true
var save_timer: float = 0.0
var max_save_time: float = 8.0

var main: Node = null


func setup(p_main: Node) -> void:
	main = p_main


func _process(delta: float) -> void:
	if not ai_active or main == null:
		return

	money += int(money_per_second * delta * 10) / 10.0

	if save_mode:
		save_timer += delta
		if money >= save_threshold or save_timer >= max_save_time:
			_launch_attack()
			save_mode = false
			save_timer = 0.0
	else:
		if money >= troop_cost:
			spawn_troop.emit(1)
			money -= troop_cost
			if money < troop_cost:
				save_mode = true


func _launch_attack() -> void:
	while money >= troop_cost:
		spawn_troop.emit(1)
		money -= troop_cost
	save_timer = 0.0


func set_difficulty(p_money_per_sec: float, p_save_threshold: int, p_max_save: float) -> void:
	money_per_second = p_money_per_sec
	save_threshold = p_save_threshold
	max_save_time = p_max_save
