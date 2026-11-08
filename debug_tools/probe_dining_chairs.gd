extends SceneTree

func _initialize() -> void:
	var house_scene: PackedScene = load("res://scenes/environment/house.tscn")
	var f = FileAccess.open("G:/Games For Playstore/the-uncle/debug_tools/dining_chairs_out.txt", FileAccess.WRITE)
	if house_scene:
		var inst = house_scene.instantiate()
		root.add_child(inst)
		f.store_line("=== Dining Room Furniture in house.tscn ===")
		for n in inst.find_children("*", "", true, false):
			var lower = n.name.to_lower()
			if "chair_01" in lower or "chair_02" in lower or "chair_03" in lower or "table_01" in lower:
				if n is Node3D:
					f.store_line("Node: %s (%s) | parent: %s | pos: %s | global_pos: %s" % [
						n.name, n.get_class(), n.get_parent().name, str(n.position), str(n.global_position)
					])
		inst.free()
	f.close()
	quit(0)
