extends SceneTree

func _init():
	var h_scene = load("res://scenes/environment/house.tscn")
	var h = h_scene.instantiate()
	var hm = h.get_node("HouseModel")
	print("--- HOUSEMODEL MESH WORLD BOUNDS ---")
	_scan_home(hm, hm.global_transform)
	quit(0)

func _scan_home(node: Node, parent_xf: Transform3D):
	var cur_xf = parent_xf
	if node is Node3D:
		cur_xf = parent_xf * (node as Node3D).transform
	if node is MeshInstance3D:
		var lname = node.name.to_lower()
		if "home" in lname or "ladder" in lname or "railing" in lname or "garage" in lname or "floor" in lname:
			var aabb = node.mesh.get_aabb()
			var wb = cur_xf * aabb
			print(node.name, " | Y:[", "%.2f" % wb.position.y, ", ", "%.2f" % wb.end.y, "] X:[", "%.2f" % wb.position.x, ", ", "%.2f" % wb.end.x, "] Z:[", "%.2f" % wb.position.z, ", ", "%.2f" % wb.end.z, "] size=", wb.size)
	for c in node.get_children():
		_scan_home(c, cur_xf)
