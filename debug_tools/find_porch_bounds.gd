extends SceneTree

func _initialize() -> void:
	var house_scene = load("res://scenes/environment/house.tscn")
	var inst = house_scene.instantiate()
	root.add_child(inst)
	
	print("Scanning house.tscn for porch, stairs, car, doors...")
	var meshes: Array[MeshInstance3D] = []
	_find_meshes(inst, meshes)
	for m in meshes:
		var lname = m.name.to_lower()
		if "porch" in lname or "step" in lname or "stair" in lname or "door" in lname:
			var g_aabb = m.global_transform * m.mesh.get_aabb()
			print("%s: min=%s, max=%s, center=%s, size=%s" % [m.name, g_aabb.position, g_aabb.end, g_aabb.get_center(), g_aabb.size])
	quit(0)

func _find_meshes(node: Node, res: Array[MeshInstance3D]):
	if node is MeshInstance3D and node.mesh != null:
		res.append(node)
	for c in node.get_children():
		_find_meshes(c, res)
