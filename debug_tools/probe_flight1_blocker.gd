extends SceneTree

func _initialize() -> void:
	var house_scene: PackedScene = load("res://scenes/environment/house.tscn")
	var house: Node = house_scene.instantiate()
	root.add_child(house)
	
	# Wait 5 frames
	for i in range(5):
		await process_frame
	
	var world3d: World3D = root.get_world_3d()
	var space: PhysicsDirectSpaceState3D = world3d.direct_space_state
	var probe_pos := Vector3(2.98, 1.80, -6.65)
	print("Probing around ", probe_pos)
	
	# Raycast from (2.98, 1.80, -6.65) towards landing (1.40, 2.30, -6.65)
	var ray := PhysicsRayQueryParameters3D.create(probe_pos, Vector3(1.40, 2.30, -6.65))
	var hit: Dictionary = space.intersect_ray(ray)
	if not hit.is_empty():
		print("HIT along ray: ", hit["collider"].name, " at ", hit["position"])
		if hit["collider"] is CollisionObject3D:
			var co: CollisionObject3D = hit["collider"]
			print("Collider parent: ", co.get_parent().name)
	else:
		print("Ray is clear!")
	
	# Shape cast with sphere (radius 0.28)
	var shape := SphereShape3D.new()
	shape.radius = 0.28
	var shape_query := PhysicsShapeQueryParameters3D.new()
	shape_query.shape = shape
	shape_query.transform = Transform3D(Basis.IDENTITY, probe_pos)
	var hits: Array[Dictionary] = space.intersect_shape(shape_query)
	print("Sphere probe at probe_pos found %d colliders:" % hits.size())
	for h in hits:
		var c = h["collider"]
		print(" - ", c.name, " (parent: ", c.get_parent().name, ")")
	
	quit(0)
