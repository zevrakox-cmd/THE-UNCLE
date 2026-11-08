extends SceneTree

func _init() -> void:
	var fbx_scene: PackedScene = load("res://assets/environment/house/Models/House.fbx")
	if fbx_scene == null:
		var fa = FileAccess.open("res://debug_tools/dump_out.txt", FileAccess.WRITE)
		fa.store_string("ERROR: Could not load House.fbx\n")
		fa.close()
		quit(1)
		return
	var inst = fbx_scene.instantiate()
	var lines: Array[String] = []
	for child in inst.get_children():
		var n = child.name
		if "door" in n.to_lower() or "gate" in n.to_lower() or "table" in n.to_lower() or "chair" in n.to_lower():
			lines.append("Child: %s | pos: %s | rot: %s" % [n, str(child.position), str(child.rotation_degrees)])
	inst.free()
	var fa = FileAccess.open("res://debug_tools/dump_out.txt", FileAccess.WRITE)
	fa.store_string("\n".join(lines))
	fa.close()
	quit(0)
