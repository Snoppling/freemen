extends Control

@onready var meta_progression = get_node("/root/MetaProgression")
@onready var scene_router: Node = get_node("/root/SceneRouter")
@onready var play_button: Button = $PlayButton
@onready var quit_button: Button = $QuitButton
@onready var gem_label: Label = $GemLabel


func _ready() -> void:
	play_button.pressed.connect(_on_play_pressed)
	quit_button.pressed.connect(_on_quit_pressed)
	gem_label.text = ": %d" % meta_progression.gems


func _on_play_pressed() -> void:
	scene_router.call("show_level_map")


func _on_quit_pressed() -> void:
	get_tree().quit()
