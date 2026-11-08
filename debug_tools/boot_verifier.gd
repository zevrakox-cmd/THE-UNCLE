extends SceneTree

func _initialize() -> void:
	print("Booting persistent SceneTree verification harness for Scenes 1 to 3...")
	var verifier = load("res://debug_tools/persistent_scene_verifier.gd").new()
	root.add_child(verifier)
	change_scene_to_file("res://scenes/ui/main_menu.tscn")
