extends SceneTree

func _init():
	var h_scene = load("res://scenes/environment/house.tscn")
	var h = h_scene.instantiate()
	var hm = h.get_node("HouseModel")
	# Find Home_016
	var m = hm.find_child("Home_016", true, false) as MeshInstance3D
	if m and m.mesh:
		var xf = hm.global_transform * m.transform
		var arrays = m.mesh.surface_get_arrays(0)
		var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		print("Total verts in Home_016: ", verts.size())
		var porch_verts: Array[Vector3] = []
		for v in verts:
			var wv = xf * v
			if wv.x >= 2.0 and wv.x <= 5.5 and wv.z >= 0.0 and wv.z <= 3.0 and wv.y >= 0.0 and wv.y <= 1.5:
				porch_verts.append(wv)
		print("Porch verts found: ", porch_verts.size())
		if porch_verts.size() > 0:
			var min_v = porch_verts[0]
			var max_v = porch_verts[0]
			for pv in porch_verts:
				min_v = min_v.min(pv)
				max_v = max_v.max(pv)
			print("Porch bounds: min=", min_v, " max=", max_v)
	quit(0)
