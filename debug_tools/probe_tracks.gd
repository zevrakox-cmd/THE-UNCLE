extends SceneTree
func _initialize():
	var s = load('res://assets/animations/guest_idle.glb').instantiate()
	var ap = s.find_child('AnimationPlayer', true, false)
	var anim = ap.get_animation('guest_idle')
	var f = FileAccess.open('G:/Games For Playstore/the-uncle/debug_tools/anim_tracks.txt', FileAccess.WRITE)
	for t in range(anim.get_track_count()):
		f.store_line(str(t) + ': ' + anim.track_get_path(t) + ' type=' + str(anim.track_get_type(t)))
	f.close()
	quit(0)
