extends SceneTree

func _init():
	var house_scene: PackedScene = load("res://scenes/environment/house.tscn")
	var house = house_scene.instantiate()
	root.add_child(house)
	
	for i in range(10):
		await process_frame
		
	var space_state = house.get_world_3d().direct_space_state
	var test_points = [
		Vector3(2.04, 1.0, -2.4),  # Foyer
		Vector3(3.2, 1.0, -3.2),   # Step aside
		Vector3(3.4, 1.0, -4.8),   # Hallway
		Vector3(5.2, 1.0, -6.89),  # Dining entry
		Vector3(6.39, 1.0, -6.89), # Under Uncle chair
		Vector3(8.70, 1.0, -6.89), # Under Aarav chair
		Vector3(7.57, 1.0, -6.89), # Under Table center
		Vector3(2.04, 1.0, 1.5),   # Front Porch
		Vector3(0.0, 1.0, 6.0),    # Driveway / Car
	]
	
	print("--- FLOOR RAYCAST RESULTS ---")
	for pt in test_points:
		var query = PhysicsRayQueryParameters3D.create(pt, pt + Vector3.DOWN * 10.0)
		var res = space_state.intersect_ray(query)
		if res:
			print("From %s -> Hit at Y=%0.4f (collider: %s)" % [pt, res.position.y, res.collider.name])
		else:
			print("From %s -> NO HIT" % [pt])
			
	quit(0)
