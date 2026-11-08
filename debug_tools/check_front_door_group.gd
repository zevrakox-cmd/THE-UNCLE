extends SceneTree

func _init() -> void:
	var house_packed := load("res://scenes/environment/house.tscn") as PackedScene
	var house := house_packed.instantiate()
	root.add_child(house)
	
	print("--- CHECKING FRONT DOORS ---")
	var doors := root.get_nodes_in_group("front_door")
	print("Found front doors count: ", doors.size())
	for d in doors:
		print("Door node: ", d.name, " class: ", d.get_class(), " path: ", d.get_path(), " is_open: ", d.get("is_open"))
	quit(0)
