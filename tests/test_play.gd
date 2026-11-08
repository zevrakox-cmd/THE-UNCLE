extends SceneTree

func _init() -> void:
	print("--- TEST PLAY RUNNER INITIALIZED ---")
	print("Godot version: ", Engine.get_version_info()["string"])
	print("Testing scene loading...")
	var house_scene = load("res://scenes/environment/house.tscn")
	if house_scene:
		print("SUCCESS: house.tscn loaded cleanly!")
		var house = house_scene.instantiate()
		print("SUCCESS: house.tscn instantiated cleanly!")
		house.free()
	else:
		print("ERROR: Failed to load house.tscn")
	
	print("--- TEST PLAY RUNNER FINISHED ---")
	quit(0)
