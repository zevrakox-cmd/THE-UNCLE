extends SceneTree

func _initialize() -> void:
	var f = FileAccess.open("G:/Games For Playstore/the-uncle/debug_tools/probe_uncle_out.txt", FileAccess.WRITE)
	if f == null:
		print("ERROR OPENING FILE: ", FileAccess.get_open_error())
		quit(1)
		return
	for p in [
		"res://assets/animations/guest_idle.glb",
		"res://assets/models/enemy/guest_uncle.glb"
	]:
		var res: PackedScene = load(p)
		if res:
			var inst = res.instantiate()
			f.store_line("=== File: %s ===" % p)
			_dump_node(inst, 0, f)
			inst.free()
		else:
			f.store_line("FAILED to load %s" % p)
	f.close()
	quit(0)

func _dump_node(n: Node, depth: int, f: FileAccess) -> void:
	var prefix = "  ".repeat(depth)
	f.store_line("%s- %s (%s)" % [prefix, n.name, n.get_class()])
	if n is MeshInstance3D:
		var mi := n as MeshInstance3D
		f.store_line("%s  Mesh: %s, visible: %s, aabb: %s" % [prefix, str(mi.mesh), str(mi.visible), str(mi.get_aabb())])
	for c in n.get_children():
		_dump_node(c, depth + 1, f)
