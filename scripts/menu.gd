extends Control

const GAME_STATS = preload("res://scripts/game_stats.gd")

@onready var meta_progression = get_node("/root/MetaProgression")
@onready var scene_router: Node = get_node("/root/SceneRouter")
@onready var new_game_button: Button = $NewGameButton
@onready var continue_button: Button = $ContinueButton
@onready var quit_button: Button = $QuitButton
@onready var gem_icon: TextureRect = $GemIcon
@onready var gem_label: Label = $GemLabel
@onready var slot_panel_shade: ColorRect = $SlotPanelShade
@onready var save_slot_panel: Panel = $SaveSlotPanel
@onready var slot_panel_title: Label = $SaveSlotPanel/Title
@onready var slot_message_label: Label = $SaveSlotPanel/SlotMessageLabel
@onready var close_slot_panel_button: Button = $SaveSlotPanel/CloseButton
@onready var confirm_panel_shade: ColorRect = $ConfirmPanelShade
@onready var confirm_panel: Panel = $ConfirmPanel
@onready var confirm_message_label: Label = $ConfirmPanel/ConfirmMessageLabel
@onready var confirm_button: Button = $ConfirmPanel/ConfirmButton
@onready var cancel_button: Button = $ConfirmPanel/CancelButton

var new_game_mode: bool = true
var pending_slot: int = -1
var pending_action: StringName = &""


func _ready() -> void:
	new_game_button.pressed.connect(_on_new_game_pressed)
	continue_button.pressed.connect(_on_continue_pressed)
	quit_button.pressed.connect(_on_quit_pressed)
	close_slot_panel_button.pressed.connect(_close_slot_panel)
	confirm_button.pressed.connect(_on_confirm_pressed)
	cancel_button.pressed.connect(_close_confirmation)
	for i in range(GAME_STATS.SAVE_SLOT_COUNT):
		var select_button: Button = get_node("SaveSlotPanel/Slot%dSelectButton" % (i + 1)) as Button
		var delete_button: Button = get_node("SaveSlotPanel/Slot%dDeleteButton" % (i + 1)) as Button
		select_button.pressed.connect(_on_slot_selected.bind(i))
		delete_button.pressed.connect(_on_delete_pressed.bind(i))
	_close_slot_panel()
	_update_main_menu()


func _update_main_menu() -> void:
	var has_active_save: bool = meta_progression.has_active_save()
	gem_icon.visible = has_active_save
	gem_label.visible = has_active_save
	gem_label.text = ": %d" % meta_progression.gems
	continue_button.disabled = not _has_any_readable_save()


func _has_any_readable_save() -> bool:
	for i in range(GAME_STATS.SAVE_SLOT_COUNT):
		var summary: Dictionary = meta_progression.get_slot_summary(i)
		if bool(summary.get("exists", false)):
			return true
	return false


func _open_slot_panel(new_game: bool) -> void:
	new_game_mode = new_game
	slot_message_label.text = ""
	_close_confirmation()
	slot_panel_shade.visible = true
	save_slot_panel.visible = true
	_update_slot_panel()


func _close_slot_panel() -> void:
	slot_panel_shade.visible = false
	save_slot_panel.visible = false
	_close_confirmation()


func _update_slot_panel() -> void:
	slot_panel_title.text = "New Game - Choose a Save Slot" if new_game_mode else "Continue - Choose a Save Slot"
	for i in range(GAME_STATS.SAVE_SLOT_COUNT):
		var slot_number: int = i + 1
		var label: Label = get_node("SaveSlotPanel/Slot%dLabel" % slot_number) as Label
		var select_button: Button = get_node("SaveSlotPanel/Slot%dSelectButton" % slot_number) as Button
		var delete_button: Button = get_node("SaveSlotPanel/Slot%dDeleteButton" % slot_number) as Button
		var exists: bool = meta_progression.slot_exists(i)
		var summary: Dictionary = meta_progression.get_slot_summary(i)
		var readable: bool = bool(summary.get("exists", false))
		if not exists:
			label.text = "Slot %d\nEmpty" % slot_number
		elif not readable:
			label.text = "Slot %d\nUnreadable save" % slot_number
		else:
			label.text = "Slot %d\n%d gems | Levels unlocked: %d/%d\nTroop Size: %d/%d" % [
				slot_number,
				int(summary.get("gems", 0)),
				int(summary.get("highest_unlocked_level", 0)) + 1,
				GAME_STATS.LEVEL_COUNT,
				int(summary.get("troop_size_level", 0)),
				GAME_STATS.TROOP_SIZE_MAX_LEVEL,
			]
		select_button.disabled = not new_game_mode and not readable
		if new_game_mode:
			select_button.text = "Overwrite" if exists else "New Game"
		else:
			select_button.text = "Continue" if readable else "Empty"
		delete_button.visible = exists


func _on_new_game_pressed() -> void:
	_open_slot_panel(true)


func _on_continue_pressed() -> void:
	_open_slot_panel(false)


func _on_slot_selected(slot_index: int) -> void:
	var exists: bool = meta_progression.slot_exists(slot_index)
	if new_game_mode:
		if exists:
			_open_confirmation(slot_index, &"overwrite")
		else:
			_create_new_save(slot_index)
	elif exists:
		_continue_save(slot_index)


func _create_new_save(slot_index: int) -> void:
	if meta_progression.create_new_save(slot_index):
		scene_router.call("show_level_map")
	else:
		slot_message_label.text = "Could not create the save file."
		_update_slot_panel()


func _continue_save(slot_index: int) -> void:
	if meta_progression.load_progress(slot_index):
		scene_router.call("show_level_map")
	else:
		slot_message_label.text = "Could not load this save file."
		_update_slot_panel()
		_update_main_menu()


func _on_delete_pressed(slot_index: int) -> void:
	if meta_progression.slot_exists(slot_index):
		_open_confirmation(slot_index, &"delete")


func _open_confirmation(slot_index: int, action: StringName) -> void:
	pending_slot = slot_index
	pending_action = action
	if action == &"overwrite":
		confirm_message_label.text = "Overwrite Slot %d?\nIts current progress will be permanently replaced." % (slot_index + 1)
		confirm_button.text = "Overwrite"
	else:
		confirm_message_label.text = "Delete Slot %d?\nThis permanently removes its progress." % (slot_index + 1)
		confirm_button.text = "Delete"
	confirm_panel_shade.visible = true
	confirm_panel.visible = true


func _close_confirmation() -> void:
	confirm_panel_shade.visible = false
	confirm_panel.visible = false
	pending_slot = -1
	pending_action = &""


func _on_confirm_pressed() -> void:
	var slot_index: int = pending_slot
	var action: StringName = pending_action
	_close_confirmation()
	if action == &"overwrite":
		_create_new_save(slot_index)
	elif action == &"delete":
		if meta_progression.delete_save(slot_index):
			slot_message_label.text = "Slot %d deleted." % (slot_index + 1)
		else:
			slot_message_label.text = "Could not delete the save file."
		_update_slot_panel()
		_update_main_menu()


func _on_quit_pressed() -> void:
	get_tree().quit()
