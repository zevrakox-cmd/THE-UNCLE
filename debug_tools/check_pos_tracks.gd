extends SceneTree
func _initialize():
	var s = load('res://assets/animations/guest_idle.glb').instantiate()
	root.add_child(s)
	await process_frame
	var ap = s.find_child('AnimationPlayer', true, false)
	var anim = ap.get_animation('guest_idle')
	var sk = s.find_child('Skeleton3D', true, false)
	
	print('Track count: ', anim.get_track_count())
	for t in range(anim.get_track_count()):
		var p = str(anim.track_get_path(t))
		if anim.track_get_type(t) == Animation.TYPE_POSITION_3D:
			print('POS track ', t, ': ', p, ' keys: ', anim.track_get_key_count(t), ' k0: ', anim.track_get_key_value(t, 0))
	quit(0)
