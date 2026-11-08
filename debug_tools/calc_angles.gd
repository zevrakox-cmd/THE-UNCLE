extends SceneTree

func _initialize() -> void:
	var from_pos := Vector3(8.70, 0.95, -6.89)
	var to_pos := Vector3(7.51, 1.10, -7.54)
	var diff := to_pos - from_pos
	var flat_diff := Vector3(diff.x, 0, diff.z).normalized()
	
	var n := Node3D.new()
	root.add_child(n)
	n.global_position = from_pos
	n.look_at(to_pos, Vector3.UP)
	print("Transform looking at Uncle: rot_deg = ", n.rotation_degrees)
	
	var n_door := Node3D.new()
	root.add_child(n_door)
	n_door.global_position = Vector3(2.04, 1.4, -0.6)
	n_door.look_at(Vector3(2.04, 1.4, -2.4), Vector3.UP)
	print("Transform looking at Door: rot_deg = ", n_door.rotation_degrees)
	
	quit(0)
