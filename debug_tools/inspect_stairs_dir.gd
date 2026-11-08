extends Node

func _ready() -> void:
	var house_scene: PackedScene = load("res://scenes/environment/house.tscn")
	var house = house_scene.instantiate()
	add_child(house)

	var house_model = house.get_node("HouseModel")
	var stairs_mesh: MeshInstance3D = house_model.get_node_or_null("railing_ladders") as MeshInstance3D
	var out: Array[String] = []

	if stairs_mesh and stairs_mesh.mesh:
		var gt = stairs_mesh.global_transform
		var arrays = stairs_mesh.mesh.surface_get_arrays(0)
		var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		var bot_verts: Array[Vector3] = []
		var top_verts: Array[Vector3] = []
		for v in verts:
			var wv = gt * v
			if wv.y < 0.8:
				bot_verts.append(wv)
			if wv.y > 3.5:
				top_verts.append(wv)
		out.append("Bottom verts (Y < 0.8) sample: count=%d" % bot_verts.size())
		for i in mini(5, bot_verts.size()):
			out.append("  bot[%d]: %s" % [i, str(bot_verts[i])])
		out.append("Top verts (Y > 3.5) sample: count=%d" % top_verts.size())
		for i in mini(5, top_verts.size()):
			out.append("  top[%d]: %s" % [i, str(top_verts[i])])

	var fa = FileAccess.open("res://debug_tools/stairs_direction.txt", FileAccess.WRITE)
	if fa:
		fa.store_string("\n".join(out))
		fa.close()
	print("SAVED stairs_direction.txt")
	get_tree().quit(0)
