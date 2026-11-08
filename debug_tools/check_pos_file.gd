extends SceneTree
func _initialize():
	var s = load('res://assets/animations/guest_idle.glb').instantiate()
	root.add_child(s)
	await process_frame
	var ap = s.find_child('AnimationPlayer', true, false)
	var anim = ap.get_animation('guest_idle')
	var f = FileAccess.open('G:/Games For Playstore/the-uncle/debug_tools/tracks_file.txt', FileAccess.WRITE)
	f.store_line('Track count: ' + str(anim.get_track_count()))
	for t in range(anim.get_track_count()):
		var p = str(anim.track_get_path(t))
		if anim.track_get_type(t) == Animation.TYPE_POSITION_3D:
			f.store_line('POS track ' + str(t) + ': ' + p + ' k0: ' + str(anim.track_get_key_value(t, 0)))
	f.close()
	quit(0)
