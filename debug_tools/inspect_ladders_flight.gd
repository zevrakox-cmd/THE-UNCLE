extends SceneTree

func _initialize() -> void:
	var house_scene: PackedScene = load("res://scenes/environment/house.tscn")
	var house = house_scene.instantiate()
	root.add_child(house)

	var house_model = house.get_node("HouseModel")
	for mname in ["Ladders", "Ladders_01", "Home_010", "railing_ladders", "railing_ladders_01"]:
		var m = house_model.get_node_or_null(mname) as MeshInstance3D
		if m and m.mesh:
			var gt = m.global_transform
			var aabb = m.mesh.get_aabb()
			var wb = gt * aabb
			print("%s: min=%s, max=%s, center=%s, size=%s" % [mname, wb.position, wb.end, wb.get_center(), wb.size])
	quit(0)
