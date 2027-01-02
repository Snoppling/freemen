extends Node

const GAME_STATS = preload("res://scripts/game_stats.gd")
const SAVE_PATH_FORMAT: String = "user://save_slot_%d.cfg"
const LEGACY_SAVE_PATH: String = "user://meta_progression.cfg"

var gems: int = 0
var troop_size_level: int = 0
var highest_unlocked_level: int = 0
var active_slot: int = -1


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_migrate_legacy_save()


func _migrate_legacy_save() -> void:
	if not FileAccess.file_exists(LEGACY_SAVE_PATH) or slot_exists(0):
		return
	var error: int = DirAccess.rename_absolute(LEGACY_SAVE_PATH, get_save_path(0))
	if error != OK:
		push_warning("Could not migrate the existing save into Slot 1: %s" % error_string(error))


func is_valid_slot(slot_index: int) -> bool:
	return slot_index >= 0 and slot_index < GAME_STATS.SAVE_SLOT_COUNT


func get_save_path(slot_index: int) -> String:
	return SAVE_PATH_FORMAT % (slot_index + 1)


func slot_exists(slot_index: int) -> bool:
	return is_valid_slot(slot_index) and FileAccess.file_exists(get_save_path(slot_index))


func has_active_save() -> bool:
	return is_valid_slot(active_slot) and slot_exists(active_slot)


func get_slot_summary(slot_index: int) -> Dictionary:
	if not slot_exists(slot_index):
		return {"exists": false}
	var progress: Dictionary = _read_progress(get_save_path(slot_index))
	return progress if not progress.is_empty() else {"exists": false}


func _read_progress(path: String) -> Dictionary:
	var config: ConfigFile = ConfigFile.new()
	if config.load(path) != OK:
		return {}
	return {
		"exists": true,
		"gems": maxi(0, int(config.get_value("progress", "gems", 0))),
		"troop_size_level": clampi(
			int(config.get_value("progress", "troop_size_level", 0)),
			0,
			GAME_STATS.TROOP_SIZE_MAX_LEVEL
		),
		"highest_unlocked_level": clampi(
			int(config.get_value("progress", "highest_unlocked_level", 0)),
			0,
			GAME_STATS.LEVEL_COUNT - 1
		),
	}


func _apply_progress(progress: Dictionary) -> void:
	gems = int(progress.get("gems", 0))
	troop_size_level = int(progress.get("troop_size_level", 0))
	highest_unlocked_level = int(progress.get("highest_unlocked_level", 0))


func _reset_progress() -> void:
	gems = 0
	troop_size_level = 0
	highest_unlocked_level = 0


func create_new_save(slot_index: int) -> bool:
	if not is_valid_slot(slot_index):
		return false
	active_slot = slot_index
	_reset_progress()
	if save_progress():
		return true
	active_slot = -1
	_reset_progress()
	return false


func load_progress(slot_index: int) -> bool:
	if not slot_exists(slot_index):
		return false
	var progress: Dictionary = _read_progress(get_save_path(slot_index))
	if progress.is_empty():
		return false
	_apply_progress(progress)
	active_slot = slot_index
	return true


func save_progress() -> bool:
	if not is_valid_slot(active_slot):
		return false
	var config: ConfigFile = ConfigFile.new()
	config.set_value("progress", "gems", gems)
	config.set_value("progress", "troop_size_level", troop_size_level)
	config.set_value("progress", "highest_unlocked_level", highest_unlocked_level)
	var error: int = config.save(get_save_path(active_slot))
	if error != OK:
		push_warning("Could not save meta progression: %s" % error_string(error))
		return false
	return true


func delete_save(slot_index: int) -> bool:
	if not slot_exists(slot_index):
		return false
	var error: int = DirAccess.remove_absolute(get_save_path(slot_index))
	if error != OK:
		push_warning("Could not delete save slot %d: %s" % [slot_index + 1, error_string(error)])
		return false
	if active_slot == slot_index:
		active_slot = -1
		_reset_progress()
	return true


func add_gems(amount: int) -> void:
	if not has_active_save():
		return
	gems += amount
	save_progress()


func reward_win(level_index: int) -> void:
	if not has_active_save():
		return
	gems += GAME_STATS.WIN_GEM_REWARD
	if level_index >= highest_unlocked_level:
		highest_unlocked_level = mini(level_index + 1, GAME_STATS.LEVEL_COUNT - 1)
	save_progress()


func is_level_unlocked(level_index: int) -> bool:
	return level_index >= 0 and level_index < GAME_STATS.LEVEL_COUNT and level_index <= highest_unlocked_level


func get_troop_count() -> int:
	return GAME_STATS.HALFLINGS_PER_RECRUIT + troop_size_level


func purchase_troop_size() -> bool:
	if not has_active_save() or troop_size_level >= GAME_STATS.TROOP_SIZE_MAX_LEVEL:
		return false
	if gems < GAME_STATS.TROOP_SIZE_UPGRADE_COST:
		return false
	gems -= GAME_STATS.TROOP_SIZE_UPGRADE_COST
	troop_size_level += 1
	save_progress()
	return true
