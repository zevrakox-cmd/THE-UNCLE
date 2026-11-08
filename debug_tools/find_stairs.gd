extends Node

func _ready() -> void:
	var house_scene: PackedScene = load("res://scenes/environment/house.tscn")
	var house = house_scene.instantiate()
	add_child(house)

	var house_model = house.get_node("HouseModel")
	var out: Array[String] = []

	for child in house_model.get_children():
		var n = child.name.to_lower()
		if child is MeshInstance3D and child.mesh:
			var aabb = child.mesh.get_aabb()
			var wb = child.global_transform * aabb
			# Look for anything connecting floor 1 (Y~0) to floor 2 (Y~3.5)
			if wb.position.y < 2.0 and (wb.position.y + wb.size.y) > 3.0:
				out.append("%s: pos=%s wb=%s size=%s" % [child.name, str(child.position), str(wb.position), str(wb.size)])

	var fa = FileAccess.open("res://debug_tools/vertical_connectors.txt", FileAccess.WRITE)
	if fa:
		fa.store_string("\n".join(out))
		fa.close()
	print("SAVED vertical_connectors.txt WITH %d MESHES" % out.size())
	get_tree().quit(0)
