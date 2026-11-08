extends Node

func _ready() -> void:
	var house_scene: PackedScene = load("res://scenes/environment/house.tscn")
	var house = house_scene.instantiate()
	add_child(house)

	var house_model = house.get_node("HouseModel")
	var out: Array[String] = []

	for child in house_model.get_children():
		if child is MeshInstance3D and child.mesh:
			var wb = child.global_transform * child.mesh.get_aabb()
			# Check overlap with bounding box X=[1.0, 5.5], Z=[-9.0, -4.5], Y=[0.2, 4.5]
			if wb.position.x < 5.5 and (wb.position.x + wb.size.x) > 1.0 and wb.position.z < -4.5 and (wb.position.z + wb.size.z) > -9.0 and wb.position.y < 4.5 and (wb.position.y + wb.size.y) > 0.2:
				out.append("%s: pos=%s rot=%s wb=%s size=%s" % [child.name, str(child.position), str(child.rotation_degrees), str(wb.position), str(wb.size)])

	var fa = FileAccess.open("res://debug_tools/stairwell_all_meshes.txt", FileAccess.WRITE)
	if fa:
		fa.store_string("\n".join(out))
		fa.close()
	print("SAVED stairwell_all_meshes.txt WITH %d MESHES" % out.size())
	get_tree().quit(0)
