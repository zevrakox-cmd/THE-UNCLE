extends SceneTree

func _init():
	var h_scene = load("res://assets/environment/house/Models/House.fbx")
	var h = h_scene.instantiate()
	var names: Array[String] = []
	_collect(h, names)
	names.sort()
	print("TOTAL MESHES: ", names.size())
	for n in names:
		print("MESH: ", n)
	quit(0)

func _collect(node: Node, names: Array[String]):
	if node is MeshInstance3D:
		names.append(node.name)
	for c in node.get_children():
		_collect(c, names)
