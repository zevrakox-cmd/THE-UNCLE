extends SceneTree

func _initialize() -> void:
	var packed: PackedScene = load("res://assets/animations/guest_idle.glb")
	var inst = packed.instantiate()
	root.add_child(inst)
	
	for c in inst.find_children("*", "VisualInstance3D", true, false):
		if c is MeshInstance3D and c.mesh:
			var aabb = c.mesh.get_aabb()
			print("Visual: %s, aabb min=%s, max=%s, center=%s, size=%s" % [c.name, aabb.position, aabb.end, aabb.get_center(), aabb.size])
	
	quit(0)
