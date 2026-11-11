extends SceneTree

func _init() -> void:
	var house_res: PackedScene = load("res://scenes/environment/house.tscn")
	var house = house_res.instantiate()
	root.add_child(house)
	
	for i in range(5):
		await process_frame
		
	var hm = house.find_child("HouseModel", true, false)
	if hm:
		var ch4: MeshInstance3D = hm.find_child("Chair_04", true, false)
		var tbl: MeshInstance3D = hm.find_child("Table", true, false)
		if ch4:
			print("Chair_04 transform: ", ch4.global_transform)
			if ch4.mesh:
				var aabb = ch4.mesh.get_aabb()
				print("Chair_04 mesh aabb: ", aabb)
				print("Chair_04 world aabb min: ", ch4.to_global(aabb.position))
				print("Chair_04 world aabb max: ", ch4.to_global(aabb.end))
		if tbl:
			print("Table transform: ", tbl.global_transform)
			if tbl.mesh:
				var aabb = tbl.mesh.get_aabb()
				print("Table mesh aabb: ", aabb)
				print("Table world aabb min: ", tbl.to_global(aabb.position))
				print("Table world aabb max: ", tbl.to_global(aabb.end))
	quit(0)
