extends SceneTree

func _initialize() -> void:
	var house_scene: PackedScene = load("res://scenes/environment/house.tscn")
	var root_node = house_scene.instantiate()
	root.add_child(root_node)
	
	var hm = root_node.find_child("HouseModel", true, false)
	var f = FileAccess.open("G:/Games For Playstore/the-uncle/debug_tools/chairs_detailed.txt", FileAccess.WRITE)
	if hm:
		for c in hm.get_children():
			if "Chair" in c.name or "Table" in c.name:
				f.store_line("%-15s | pos: %-30s | rot: %-25s" % [c.name, str(c.position), str(c.rotation_degrees)])
	f.close()
	quit(0)
