extends SceneTree

func _init():
	var h_scene = load("res://scenes/environment/house.tscn")
	var h = h_scene.instantiate()
	var hm = h.get_node("HouseModel")
	print("--- PORCH AREA MESHES ---")
	_scan(hm, hm.transform)
	quit(0)

func _scan(node: Node, parent_xf: Transform3D):
	var cur_xf = parent_xf
	if node is Node3D:
		cur_xf = parent_xf * (node as Node3D).transform
	if node is MeshInstance3D:
		var aabb = node.mesh.get_aabb()
		var wb = cur_xf * aabb
		if wb.end.x >= 1.0 and wb.position.x <= 5.5 and wb.end.z >= -0.5 and wb.position.z <= 3.5 and wb.position.y <= 1.5:
			print(node.name, " -> Y:[", "%.2f" % wb.position.y, ", ", "%.2f" % wb.end.y, "] X:[", "%.2f" % wb.position.x, ", ", "%.2f" % wb.end.x, "] Z:[", "%.2f" % wb.position.z, ", ", "%.2f" % wb.end.z, "]")
	for c in node.get_children():
		_scan(c, cur_xf)
