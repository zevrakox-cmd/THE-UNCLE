extends Node

func _ready() -> void:
	var house_scene: PackedScene = load("res://scenes/environment/house.tscn")
	var house = house_scene.instantiate()
	add_child(house)

	var house_model = house.get_node("HouseModel")
	var out: Array[String] = []

	for child in house_model.get_children():
		var n = child.name.to_lower()
		if n.contains("kitchen") or n.contains("stair") or n.contains("garage") or n.contains("door") or n.contains("step"):
			var aabb_str = ""
			if child is MeshInstance3D and child.mesh:
				var aabb = child.mesh.get_aabb()
				var wb = child.global_transform * aabb
				aabb_str = "local_aabb=%s world_aabb=%s" % [str(aabb), str(wb)]
			out.append("%s (type %s) pos=%s rot=%s %s" % [child.name, child.get_class(), str(child.position), str(child.rotation_degrees), aabb_str])

	var fa = FileAccess.open("res://debug_tools/problem_areas.txt", FileAccess.WRITE)
	if fa:
		fa.store_string("\n".join(out))
		fa.close()
	print("SAVED problem_areas.txt WITH %d ENTRIES" % out.size())
	get_tree().quit(0)
