@tool
extends SceneTree

func _init():
	var packed = load("res://assets/environment/house/Models/House.fbx")
	var inst = packed.instantiate()
	var report = []
	for name in ["Door", "Door_frame", "Floor_01", "Ceiling_01", "Table_35", "TV_03", "bed_01", "Ladders", "Toilet_01", "Phone"]:
		var node = inst.find_child(name, true, false)
		if node and node is MeshInstance3D and node.mesh:
			var aabb: AABB = node.mesh.get_aabb()
			var s: Vector3 = node.scale
			var world_size = Vector3(abs(aabb.size.x * s.x), abs(aabb.size.y * s.y), abs(aabb.size.z * s.z))
			report.append("%s: pos=%s, world_size=%s" % [name, str(node.position), str(world_size)])
		else:
			report.append("%s: not found" % name)
	
	var f = FileAccess.open("G:/Games For Playstore/the-uncle/house_sizes.txt", FileAccess.WRITE)
	for line in report:
		f.store_line(line)
	f.close()
	quit(0)
