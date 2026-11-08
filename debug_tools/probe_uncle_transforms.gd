extends SceneTree

func _initialize() -> void:
	var res: PackedScene = load("res://assets/animations/guest_idle.glb")
	var inst = res.instantiate()
	root.add_child(inst)
	inst.position = Vector3.ZERO
	
	var f = FileAccess.open("G:/Games For Playstore/the-uncle/debug_tools/uncle_transforms.txt", FileAccess.WRITE)
	_dump(inst, 0, f)
	f.close()
	quit(0)

func _dump(n: Node, depth: int, f: FileAccess) -> void:
	var prefix = "  ".repeat(depth)
	if n is Node3D:
		var n3d := n as Node3D
		f.store_line("%s%s (%s) | pos: %s | rot_deg: %s | scale: %s | global_pos: %s" % [
			prefix, n.name, n.get_class(), str(n3d.position), str(n3d.rotation_degrees), str(n3d.scale), str(n3d.global_position)
		])
	else:
		f.store_line("%s%s (%s)" % [prefix, n.name, n.get_class()])
	for c in n.get_children():
		_dump(c, depth + 1, f)
