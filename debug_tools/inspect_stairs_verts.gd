extends Node

func _ready() -> void:
	var house_scene: PackedScene = load("res://scenes/environment/house.tscn")
	var house = house_scene.instantiate()
	add_child(house)

	var house_model = house.get_node("HouseModel")
	var stairs_mesh: MeshInstance3D = house_model.get_node_or_null("railing_ladders") as MeshInstance3D
	var out: Array[String] = []

	if stairs_mesh and stairs_mesh.mesh:
		var aabb = stairs_mesh.mesh.get_aabb()
		var gt = stairs_mesh.global_transform
		out.append("railing_ladders gt=%s aabb=%s" % [str(gt), str(aabb)])
		var arrays = stairs_mesh.mesh.surface_get_arrays(0)
		var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		var min_y := INF
		var max_y := -INF
		var min_x := INF
		var max_x := -INF
		var min_z := INF
		var max_z := -INF
		for v in verts:
			var wv = gt * v
			min_x = minf(min_x, wv.x)
			max_x = maxf(max_x, wv.x)
			min_y = minf(min_y, wv.y)
			max_y = maxf(max_y, wv.y)
			min_z = minf(min_z, wv.z)
			max_z = maxf(max_z, wv.z)
		out.append("World bounds: X=[%.2f, %.2f], Y=[%.2f, %.2f], Z=[%.2f, %.2f]" % [min_x, max_x, min_y, max_y, min_z, max_z])

	var fa = FileAccess.open("res://debug_tools/stairs_verts.txt", FileAccess.WRITE)
	if fa:
		fa.store_string("\n".join(out))
		fa.close()
	print("SAVED stairs_verts.txt")
	get_tree().quit(0)
