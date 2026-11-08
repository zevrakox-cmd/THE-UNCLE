extends SceneTree
func _initialize():
	var h = load('res://scenes/environment/house.tscn').instantiate()
	root.add_child(h)
	await process_frame
	await process_frame
	var sqd = h.find_child('StoryQuestDirector', true, false)
	var uncle = sqd.get('uncle_actor')
	var f = FileAccess.open('G:/Games For Playstore/the-uncle/debug_tools/sqd_tree.txt', FileAccess.WRITE)
	_dump(uncle, '', f)
	f.close()
	quit(0)

func _dump(n: Node, prefix: String, f: FileAccess):
	if n == null: return
	f.store_line(prefix + n.name + ' [' + n.get_class() + '] vis=' + str(n.get('visible')))
	if n is VisualInstance3D:
		f.store_line(prefix + '  layers=' + str(n.layers))
	for c in n.get_children():
		_dump(c, prefix + '  ', f)
