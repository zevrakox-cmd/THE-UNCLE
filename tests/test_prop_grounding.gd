extends SceneTree

func _init() -> void:
	_run.call_deferred()

func _run() -> void:
	var packed := load("res://scenes/environment/house.tscn") as PackedScene
	root.add_child(packed.instantiate())
	await process_frame
	for frame in 40:
		await physics_frame
	var builder := root.get_node("House/RoomBuilder")
	var offenders: Array = []
	for child in builder.get_children():
		var body := child as StaticBody3D
		if body == null or not String(body.name).ends_with("Prop"):
			continue
		var col: CollisionShape3D = null
		var mesh_bottom := INF
		var stack: Array[Node] = [body]
		while not stack.is_empty():
			var n: Node = stack.pop_back()
			for c in n.get_children():
				stack.append(c)
			if n is CollisionShape3D:
				col = n as CollisionShape3D
			elif n is MeshInstance3D:
				var mi := n as MeshInstance3D
				var a: AABB = mi.global_transform * mi.get_aabb()
				mesh_bottom = minf(mesh_bottom, a.position.y)
		if col == null or not is_finite(mesh_bottom):
			continue
		var box := col.shape as BoxShape3D
		var collider_bottom: float = col.global_position.y - box.size.y * 0.5
		var gap: float = mesh_bottom - collider_bottom
		if absf(gap) > 0.06:
			offenders.append([body.name, mesh_bottom, collider_bottom, gap])
	for o in offenders:
		print("GROUNDING: %s mesh_bottom=%.3f collider_bottom=%.3f gap=%.3f" % o)
	print("GROUNDING: checked=", builder.get_child_count(), " offenders=", offenders.size())
	quit(0)
