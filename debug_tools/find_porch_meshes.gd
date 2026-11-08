extends Node

func _ready() -> void:
	var house_scene: PackedScene = load("res://scenes/environment/house.tscn")
	var house = house_scene.instantiate()
	add_child(house)

	var house_model = house.get_node("HouseModel")
	var out: Array[String] = []

	for child in house_model.get_children():
		var n = child.name.to_lower()
		if n.contains("porch") or n.contains("step") or n.contains("stair") or n.contains("ladder") or n.contains("entry"):
			out.append("Mesh %s: pos=%s aabb=%s" % [child.name, str(child.position), str(child.mesh.get_aabb() if child is MeshInstance3D and child.mesh else "no mesh")])

	var fa = FileAccess.open("res://debug_tools/porch_meshes.txt", FileAccess.WRITE)
	if fa:
		fa.store_string("\n".join(out))
		fa.close()
	get_tree().quit(0)
