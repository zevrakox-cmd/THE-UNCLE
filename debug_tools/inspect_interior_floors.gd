extends Node

func _ready() -> void:
	var house_scene: PackedScene = load("res://scenes/environment/house.tscn")
	var house = house_scene.instantiate()
	add_child(house)

	var house_model = house.get_node("HouseModel")
	var mi = house_model.find_child("Home_016", true, false) as MeshInstance3D

	var out: Array[String] = []
	if mi and mi.mesh:
		var xf: Transform3D = mi.global_transform
		for s in range(mi.mesh.get_surface_count()):
			var arrays = mi.mesh.surface_get_arrays(s)
			var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
			var indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
			
			for i in range(0, indices.size(), 3):
				var v0 := xf * verts[indices[i]]
				var v1 := xf * verts[indices[i + 1]]
				var v2 := xf * verts[indices[i + 2]]
				
				var norm := (v1 - v0).cross(v2 - v0).normalized()
				# Floor triangles pointing UP
				if norm.y > 0.8:
					var min_x = min(v0.x, min(v1.x, v2.x))
					var max_x = max(v0.x, max(v1.x, v2.x))
					var min_z = min(v0.z, min(v1.z, v2.z))
					var max_z = max(v0.z, max(v1.z, v2.z))
					var avg_y = (v0.y + v1.y + v2.y) / 3.0
					if max_x >= 1.5 and min_x <= 3.5 and min_z >= -6.0 and max_z <= -1.0:
						out.append("Floor S%d Tri#%d: Y=%.3f X=[%.2f, %.2f] Z=[%.2f, %.2f]" % [
							s, i / 3, avg_y, min_x, max_x, min_z, max_z
						])

	var fa = FileAccess.open("res://debug_tools/interior_floor_tris.txt", FileAccess.WRITE)
	if fa:
		fa.store_string("\n".join(out))
		fa.close()
	get_tree().quit(0)
