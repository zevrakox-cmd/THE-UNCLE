extends SceneTree
func _initialize():
	var s = load('res://assets/animations/guest_idle.glb').instantiate()
	root.add_child(s)
	await process_frame
	var ap = s.find_child('AnimationPlayer', true, false)
	var sk = s.find_child('Skeleton3D', true, false)
	var f = FileAccess.open('G:/Games For Playstore/the-uncle/debug_tools/bone_probe.txt', FileAccess.WRITE)
	f.store_line('Before anim root bone pos: ' + str(sk.get_bone_global_pose(0).origin))
	ap.play('guest_idle')
	ap.advance(0.1)
	await process_frame
	f.store_line('After anim root bone pos: ' + str(sk.get_bone_global_pose(0).origin))
	f.close()
	quit(0)
