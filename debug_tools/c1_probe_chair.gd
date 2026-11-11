extends SceneTree
func _init() -> void:
	var house: Node = (load("res://scenes/environment/house.tscn") as PackedScene).instantiate()
	root.add_child(house)
	for i in 4: await process_frame
	for nm in ["Chair_04", "Chair_01", "Table"]:
		var n: Node3D = house.find_child(nm, true, false)
		print(nm, " class=", n.get_class(), " gpos=", n.global_position, " rot=", n.global_rotation_degrees, " children=", n.get_child_count(), " scale=", n.scale)
		var meshes := n.find_children("*", "MeshInstance3D", true, false)
		if n is MeshInstance3D: meshes.append(n)
		for m in meshes:
			var mi := m as MeshInstance3D
			print("   mesh ", mi.name, " world aabb ", mi.global_transform * mi.get_aabb())
	var cam = house.find_child("Camera3D", true, false)
	var pl = house.find_child("Player", true, false)
	print("Player gpos ", pl.global_position, " head gpos ", pl.get_node("Head").global_position, " cam gpos ", cam.global_position, " fov ", cam.fov, " near ", cam.near)
	var floorray := PhysicsRayQueryParameters3D.create(Vector3(8.7, 3, -6.89), Vector3(8.7, -1, -6.89))
	var h = house.get_world_3d().direct_space_state.intersect_ray(floorray)
	print("dining floor hit @(8.7,-6.89): ", h.get("position"), " collider ", h.get("collider"))
	for p in [Vector3(2.04,3,-2.2), Vector3(2.04,3,-0.5), Vector3(2.04,3,1.0), Vector3(3.0,3,-3.5)]:
		var r := PhysicsRayQueryParameters3D.create(p, p + Vector3(0,-4,0))
		var hh = house.get_world_3d().direct_space_state.intersect_ray(r)
		print("floor @", p, " -> ", hh.get("position"), " ", hh.get("collider"))
	quit()
