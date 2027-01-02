extends Node

const GAME_STATS = preload("res://scripts/game_stats.gd")
const SAVE_PATH: String = "user://meta_progression.cfg"

var gems: int = 0
var troop_size_level: int = 0
var highest_unlocked_level: int = 0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	load_progress()


func load_progress() -> void:
	var config: ConfigFile = ConfigFile.new()
	if config.load(SAVE_PATH) != OK:
		return
	gems = maxi(0, int(config.get_value("progress", "gems", 0)))
	troop_size_level = clampi(
		int(config.get_value("progress", "troop_size_level", 0)),
		0,
		GAME_STATS.TROOP_SIZE_MAX_LEVEL
	)
	highest_unlocked_level = clampi(
		int(config.get_value("progress", "highest_unlocked_level", 0)),
		0,
		GAME_STATS.LEVEL_COUNT - 1
	)


func save_progress() -> void:
	var config: ConfigFile = ConfigFile.new()
	config.set_value("progress", "gems", gems)
	config.set_value("progress", "troop_size_level", troop_size_level)
	config.set_value("progress", "highest_unlocked_level", highest_unlocked_level)
	var error: int = config.save(SAVE_PATH)
	if error != OK:
		push_warning("Could not save meta progression: %s" % error_string(error))


func add_gems(amount: int) -> void:
	gems += amount
	save_progress()


func reward_win(level_index: int) -> void:
	gems += GAME_STATS.WIN_GEM_REWARD
	if level_index >= highest_unlocked_level:
		highest_unlocked_level = mini(level_index + 1, GAME_STATS.LEVEL_COUNT - 1)
	save_progress()


func is_level_unlocked(level_index: int) -> bool:
	return level_index >= 0 and level_index < GAME_STATS.LEVEL_COUNT and level_index <= highest_unlocked_level


func get_troop_count() -> int:
	return GAME_STATS.HALFLINGS_PER_RECRUIT + troop_size_level


func purchase_troop_size() -> bool:
	if troop_size_level >= GAME_STATS.TROOP_SIZE_MAX_LEVEL:
		return false
	if gems < GAME_STATS.TROOP_SIZE_UPGRADE_COST:
		return false
	gems -= GAME_STATS.TROOP_SIZE_UPGRADE_COST
	troop_size_level += 1
	save_progress()
	return true
