extends SceneTree

func _initialize() -> void:
	print("Booting persistent SceneTree harness...")
	var runner = load("res://debug_tools/test_persistent_runner.gd").new()
	root.add_child(runner)
	change_scene_to_file("res://scenes/ui/main_menu.tscn")
