extends SceneTree
func _init() -> void:
	var house: Node = (load("res://scenes/environment/house.tscn") as PackedScene).instantiate()
	root.add_child(house)
	for i in 6: await process_frame
	var ss: PhysicsDirectSpaceState3D = house.get_world_3d().direct_space_state
	for x in [1.2, 2.04, 3.0]:
		var line := "x=%.2f: " % x
		var z := 1.6
		while z > -0.8:
			var r := PhysicsRayQueryParameters3D.create(Vector3(x, 1.9, z), Vector3(x, -1, z), 1)
			var h = ss.intersect_ray(r)
			line += "%.2f:%s " % [z, str(snappedf(h.position.y, 0.001)) if h else "-"]
			z -= 0.2
		print(line)
	# visual meshes whose world AABB covers the porch threshold area
	var probe := AABB(Vector3(1.0, 0.3, -0.5), Vector3(2.5, 1.2, 2.0))
	for m in house.find_children("*", "MeshInstance3D", true, false):
		var a: AABB = (m as MeshInstance3D).global_transform * (m as MeshInstance3D).get_aabb()
		if a.intersects(probe):
			print("MESH ", m.name, " y=[%.3f..%.3f] x=[%.2f..%.2f] z=[%.2f..%.2f]" % [a.position.y, a.end.y, a.position.x, a.end.x, a.position.z, a.end.z])
	quit()
