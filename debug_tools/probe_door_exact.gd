extends SceneTree

func _init() -> void:
	var house_packed := load("res://scenes/environment/house.tscn") as PackedScene
	var house := house_packed.instantiate()
	root.add_child(house)
	
	var door_mesh = house.find_child("Door", true, false)
	if door_mesh:
		print("Door mesh: ", door_mesh.name)
		print("  gpos: ", door_mesh.global_position)
		print("  grot: ", door_mesh.global_rotation_degrees)
		if door_mesh is MeshInstance3D and door_mesh.mesh:
			print("  aabb: ", door_mesh.mesh.get_aabb())
	
	var front_doors = get_nodes_in_group("front_door")
	for fd in front_doors:
		print("FrontDoor node: ", fd.get_path(), " gpos: ", fd.global_position)

	quit(0)
