extends Node

func _ready() -> void:
	var house_scene: PackedScene = load("res://scenes/environment/house.tscn")
	var house = house_scene.instantiate()
	add_child(house)

	var house_model = house.get_node("HouseModel")
	var l0 = house_model.get_node("Ladders") as MeshInstance3D
	var l1 = house_model.get_node("Ladders_01") as MeshInstance3D
	var out: Array[String] = []

	for m in [l0, l1]:
		var gt = m.global_transform
		var arrays = m.mesh.surface_get_arrays(0)
		var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		var min_p = Vector3(INF, INF, INF)
		var max_p = Vector3(-INF, -INF, -INF)
		for v in verts:
			var wv = gt * v
			min_p.x = minf(min_p.x, wv.x)
			min_p.y = minf(min_p.y, wv.y)
			min_p.z = minf(min_p.z, wv.z)
			max_p.x = maxf(max_p.x, wv.x)
			max_p.y = maxf(max_y_or(max_p.y, wv.y), wv.y)
			max_p.z = maxf(max_p.z, wv.z)
		out.append("%s: min=%s max=%s" % [m.name, str(min_p), str(max_p)])

	var fa = FileAccess.open("res://debug_tools/ladders_bounds.txt", FileAccess.WRITE)
	if fa:
		fa.store_string("\n".join(out))
		fa.close()
	print("SAVED ladders_bounds.txt")
	get_tree().quit(0)

func max_y_or(a: float, b: float) -> float:
	return maxf(a, b)
