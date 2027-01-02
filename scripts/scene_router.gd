extends Node

const MAIN_MENU_SCENE_PATH: String = "res://scenes/menu.tscn"
const LEVEL_MAP_SCENE_PATH: String = "res://scenes/level_map.tscn"
const MAIN_SCENE_PATH: String = "res://scenes/main.tscn"


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS


func show_main_menu() -> void:
	var packed_scene: PackedScene = load(MAIN_MENU_SCENE_PATH) as PackedScene
	_replace_current_scene(packed_scene.instantiate())


func show_level_map() -> void:
	var packed_scene: PackedScene = load(LEVEL_MAP_SCENE_PATH) as PackedScene
	_replace_current_scene(packed_scene.instantiate())


func start_level(level_index: int) -> void:
	var packed_scene: PackedScene = load(MAIN_SCENE_PATH) as PackedScene
	var game: Node = packed_scene.instantiate()
	game.call("configure_level", level_index)
	_replace_current_scene(game)


func _replace_current_scene(next_scene: Node) -> void:
	var tree: SceneTree = get_tree()
	tree.paused = false
	var previous_scene: Node = tree.current_scene
	if previous_scene != null and previous_scene != next_scene:
		tree.root.remove_child(previous_scene)
		previous_scene.queue_free()
	tree.root.add_child(next_scene)
	tree.current_scene = next_scene
