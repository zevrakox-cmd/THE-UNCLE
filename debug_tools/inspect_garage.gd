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
			if wb.position.x < 1.0 and wb.position.y < 1.5:
				out.append("%s: pos=%s rot=%s wb=%s size=%s" % [child.name, str(child.position), str(child.rotation_degrees), str(wb.position), str(wb.size)])

	var fa = FileAccess.open("res://debug_tools/garage_meshes.txt", FileAccess.WRITE)
	if fa:
		fa.store_string("\n".join(out))
		fa.close()
	print("SAVED garage_meshes.txt WITH %d MESHES" % out.size())
	get_tree().quit(0)
