extends SceneTree
func _init() -> void:
	var house: Node = (load("res://scenes/environment/house.tscn") as PackedScene).instantiate()
	root.add_child(house)
	for i in 6: await process_frame
	for d in get_nodes_in_group("front_door"):
		print("front_door ", d.name, " gpos=", (d as Node3D).global_position, " rot=", (d as Node3D).global_rotation_degrees)
	var pl = house.find_child("Player", true, false)
	print("Player start ", pl.global_position, " yaw ", pl.rotation_degrees.y)
	var ss: PhysicsDirectSpaceState3D = house.get_world_3d().direct_space_state
	# floor profile along z at x=2.04 (foyer centre line) from porch to foyer
	var z := 4.0
	while z > -5.0:
		var r := PhysicsRayQueryParameters3D.create(Vector3(2.04, 3, z), Vector3(2.04, -1, z), 1)
		var h = ss.intersect_ray(r)
		print("z=%.1f floorY=%s" % [z, str(snappedf(h.position.y, 0.001)) if h else "none"])
		z -= 0.5
	# walls/obstruction heading from player start to door
	var sqd = house.find_child("StoryQuestDirector", true, false)
	print("knock interactable ", sqd.knock_interactable.global_position if sqd.knock_interactable else null)
	quit()
