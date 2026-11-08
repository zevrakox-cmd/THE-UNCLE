@tool
extends SceneTree

func _init() -> void:
	print("--- TESTING DOOR SCRIPTS ---")
	var paths = [
		"res://scripts/interactables/front_door.gd",
		"res://scripts/interactables/house_door.gd",
		"res://scripts/interactables/knocking_door.gd",
		"res://scripts/interactables/door.gd",
		"res://scripts/interactables/doorbell.gd",
		"res://scripts/interactables/door_knocker.gd",
		"res://scripts/systems/house_door_rig.gd",
		"res://scripts/ambient/random_door_creak.gd",
		"res://scripts/easter_eggs/door_stop.gd"
	]
	for p in paths:
		var scr = ResourceLoader.load(p)
		if scr == null:
			printerr("FAILED to load: ", p)
		else:
			print("OK: ", p)
	print("--- DONE ---")
	quit(0)
