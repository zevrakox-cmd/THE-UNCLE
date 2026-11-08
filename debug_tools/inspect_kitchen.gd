extends Node

var frame := 0

func _physics_process(_delta: float) -> void:
	frame += 1
	if frame < 5:
		return
	var house_scene: PackedScene = load("res://scenes/environment/house.tscn")
	var house = house_scene.instantiate()
	add_child(house)

	var house_model = house.get_node("HouseModel")
	var out: Array[String] = []

	for child in house_model.get_children():
		if child is MeshInstance3D and child.mesh:
			var wb = child.global_transform * child.mesh.get_aabb()
			if wb.position.x > 4.5 and wb.position.x < 9.5 and wb.position.z < -8.0 and wb.position.z > -14.5:
				out.append("%s: pos=%s wb=%s size=%s" % [child.name, str(child.position), str(wb.position), str(wb.size)])

	var fa = FileAccess.open("res://debug_tools/kitchen_meshes.txt", FileAccess.WRITE)
	if fa:
		fa.store_string("\n".join(out))
		fa.close()
	print("SAVED kitchen_meshes.txt WITH %d MESHES" % out.size())
	get_tree().quit(0)
