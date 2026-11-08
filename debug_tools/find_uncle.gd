extends SceneTree
func _initialize():
	var h = load('res://scenes/environment/house.tscn').instantiate()
	root.add_child(h)
	await process_frame
	await process_frame
	var uncle = h.find_child('UncleRaviActor', true, false)
	var f = FileAccess.open('G:/Games For Playstore/the-uncle/debug_tools/where_is_uncle.txt', FileAccess.WRITE)
	if uncle:
		f.store_line('global_position: ' + str(uncle.global_position))
		f.store_line('position: ' + str(uncle.position))
		f.store_line('rotation_degrees: ' + str(uncle.rotation_degrees))
		f.store_line('scale: ' + str(uncle.scale))
		f.store_line('visible: ' + str(uncle.visible))
		var mi = uncle.find_child('Character_01', true, false)
		if mi:
			f.store_line('mi global_position: ' + str(mi.global_position))
			f.store_line('mi visible: ' + str(mi.visible))
			f.store_line('mi aabb: ' + str(mi.get_aabb()))
	else:
		f.store_line('NO UNCLE')
	f.close()
	quit(0)
