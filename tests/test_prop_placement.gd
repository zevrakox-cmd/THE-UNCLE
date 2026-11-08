extends SceneTree

## Props whose GLB geometry is not centred on its own origin (doorWood.glb keeps
## its mesh at z≈2.0) must still land where the level author placed the node.

func _init() -> void:
	_run.call_deferred()

func _run() -> void:
	var packed := load("res://scenes/environment/house.tscn") as PackedScene
	var house := packed.instantiate()
	root.add_child(house)
	current_scene = house
	for frame in 120:
		await physics_frame
	var cases := [
		["RoomBuilder/FrontDoorVisual", Vector3(6.0, 0.0, 0.05)],
		["RoomBuilder/BackDoorVisual", Vector3(18.0, 0.0, 7.95)],
	]
	for c in cases:
		var body := house.get_node_or_null(NodePath(c[0])) as StaticBody3D
		if body == null:
			_fail("%s is missing" % c[0])
			return
		var mesh_bottom := INF
		var mesh_top := -INF
		var mesh_min := Vector3(INF, INF, INF)
		var mesh_max := Vector3(-INF, -INF, -INF)
		var stack: Array[Node] = [body]
		while not stack.is_empty():
			var node: Node = stack.pop_back()
			for child in node.get_children():
				stack.append(child)
			var mi := node as MeshInstance3D
			if mi != null:
				var a: AABB = mi.global_transform * mi.get_aabb()
				mesh_bottom = minf(mesh_bottom, a.position.y)
				mesh_top = maxf(mesh_top, a.end.y)
				mesh_min = mesh_min.min(a.position)
				mesh_max = mesh_max.max(a.end)
		var mesh_centre := (mesh_min + mesh_max) * 0.5
		var drift: float = Vector2(mesh_centre.x - c[1].x, mesh_centre.z - c[1].z).length()
		print("PLACE: %s mesh_centre=%s requested=%s drift=%.3f mesh_y=%.2f..%.2f" % [c[0], mesh_centre, c[1], drift, mesh_bottom, mesh_top])
		if drift > 0.15:
			_fail("%s geometry sits %.2f m from where the node was placed" % [c[0], drift])
			return
		if mesh_bottom < -0.05 or mesh_bottom > 0.05:
			_fail("%s does not rest on the floor (bottom=%.2f)" % [c[0], mesh_bottom])
			return
		if mesh_top < 1.9 or mesh_top > 2.5:
			_fail("%s door height is wrong (top=%.2f)" % [c[0], mesh_top])
			return
	var door := house.get_node_or_null("RoomBuilder/FrontDoorVisual") as StaticBody3D
	var player := house.get_node("Player") as CharacterBody3D
	var door_col: CollisionShape3D = null
	for c2 in door.get_children():
		if c2 is CollisionShape3D:
			door_col = c2
			break
	var door_box := door_col.shape as BoxShape3D
	var door_centre: Vector3 = door_col.global_transform.origin
	var gap: float = absf(player.global_position.z - door_centre.z)
	print("PLACE: player_to_door_collider_z=%.2f door_size=%s" % [gap, door_box.size])
	if gap < 0.6:
		_fail("player spawns flush against the front door (gap %.2f m)" % gap)
		return
	print("PLACE: PASS")
	quit(0)

func _fail(message: String) -> void:
	push_error("PLACE: " + message)
	quit(1)
