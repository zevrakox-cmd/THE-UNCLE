extends SceneTree
## Prints the audio buses the project loads at startup (checks project.godot's default_bus_layout).
func _init() -> void:
	for i in AudioServer.bus_count:
		print("BUS ", AudioServer.get_bus_name(i), " db=", AudioServer.get_bus_volume_db(i), " fx=", AudioServer.get_bus_effect_count(i))
	quit()
