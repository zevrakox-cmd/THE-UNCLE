extends SceneTree
func _initialize():
	var s = load('res://assets/animations/guest_idle.glb').instantiate()
	var ap = s.find_child('AnimationPlayer', true, false)
	var sw = load('res://assets/animations/guest_walk.glb').instantiate()
	var apw = sw.find_child('AnimationPlayer', true, false)
	var f = FileAccess.open('G:/Games For Playstore/the-uncle/debug_tools/anim_names.txt', FileAccess.WRITE)
	f.store_line('idle anims: ' + str(ap.get_animation_list()))
	f.store_line('walk anims: ' + str(apw.get_animation_list()))
	f.close()
	quit(0)
