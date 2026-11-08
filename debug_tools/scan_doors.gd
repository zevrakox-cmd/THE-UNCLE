extends SceneTree
func _initialize():
	var h = load('res://scenes/environment/house.tscn').instantiate()
	root.add_child(h)
	await process_frame
	var f = FileAccess.open('G:/Games For Playstore/the-uncle/debug_tools/find_doors.txt', FileAccess.WRITE)
	_scan(h, f)
	f.close()
	quit(0)

func _scan(n: Node, f: FileAccess):
	if n is Node3D:
		var p = n.global_position
		if abs(p.x - 2.04) < 2.0 and p.z < 0 and p.z > -5.0:
			f.store_line(n.name + ' [' + n.get_class() + '] pos=' + str(p) + ' vis=' + str(n.get('visible')))
	for c in n.get_children():
		_scan(c, f)
