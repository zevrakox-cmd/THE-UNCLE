extends SceneTree

func _initialize() -> void:
	var root_3d = Node3D.new()
	root.add_child(root_3d)
	
	var plain_node = Node.new()
	root_3d.add_child(plain_node)
	
	var mesh_inst = MeshInstance3D.new()
	plain_node.add_child(mesh_inst)
	
	print("mesh_inst is_inside_tree: ", mesh_inst.is_inside_tree())
	print("mesh_inst get_world_3d: ", mesh_inst.get_world_3d())
	print("mesh_inst global_transform: ", mesh_inst.global_transform)
	
	quit(0)
