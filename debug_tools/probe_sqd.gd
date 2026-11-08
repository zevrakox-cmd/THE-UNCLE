extends SceneTree
func _initialize():
	var h = load('res://scenes/environment/house.tscn').instantiate()
	root.add_child(h)
	await process_frame
	await process_frame
	var sqd = h.find_child('StoryQuestDirector', true, false)
	var f = FileAccess.open('G:/Games For Playstore/the-uncle/debug_tools/sqd_probe.txt', FileAccess.WRITE)
	f.store_line('SQD found: ' + str(sqd != null))
	if sqd:
		f.store_line('SQD type: ' + sqd.get_class())
		var uncle = sqd.get('uncle_actor')
		f.store_line('uncle_actor: ' + str(uncle != null))
		if uncle:
			f.store_line('uncle parent: ' + str(uncle.get_parent().name))
			f.store_line('uncle pos: ' + str(uncle.global_position))
			f.store_line('uncle visible: ' + str(uncle.visible))
			f.store_line('uncle is_inside_tree: ' + str(uncle.is_inside_tree()))
			for c in uncle.get_children():
				f.store_line('uncle child: ' + c.name + ' (' + c.get_class() + ') vis=' + str(c.get('visible')))
	f.close()
	quit(0)
