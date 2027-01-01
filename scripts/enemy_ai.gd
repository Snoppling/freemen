extends Node

signal spawn_troop(team: int)

var money: float = 30.0
var money_per_second: float = 10.0
var save_threshold: float = 60.0
var troop_cost: float = 20.0
var ai_active: bool = true
var save_mode: bool = true
var save_timer: float = 0.0
var max_save_time: float = 6.0
var troops_per_attack: int = 3

var main: Node = null


func setup(p_main: Node) -> void:
	main = p_main


func _process(delta: float) -> void:
	if not ai_active or main == null:
		return

	money += money_per_second * delta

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
	var spawned: int = 0
	while money >= troop_cost and spawned < troops_per_attack:
		spawn_troop.emit(1)
		money -= troop_cost
		spawned += 1
	save_timer = 0.0


func set_difficulty(p_money_per_sec: float, p_save_threshold: float, p_max_save: float, p_troops_per_attack: int) -> void:
	money_per_second = p_money_per_sec
	save_threshold = p_save_threshold
	max_save_time = p_max_save
	troops_per_attack = p_troops_per_attack
