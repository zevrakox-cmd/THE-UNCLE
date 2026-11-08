extends SceneTree

func _initialize() -> void:
	var res: PackedScene = load("res://assets/animations/guest_idle.glb")
	var inst = res.instantiate()
	root.add_child(inst)
	inst.global_position = Vector3(6.39, 0.45, -6.89)
	
	var skel: Skeleton3D = inst.find_child("Skeleton3D", true, false)
	var mi: MeshInstance3D = inst.find_child("Character_01", true, false)
	var ap: AnimationPlayer = inst.find_child("AnimationPlayer", true, false)
	
	var f = FileAccess.open("G:/Games For Playstore/the-uncle/debug_tools/skel_debug.txt", FileAccess.WRITE)
	f.store_line("Skeleton bone count: %d" % skel.get_bone_count())
	for b in range(min(5, skel.get_bone_count())):
		f.store_line("Bone %d (%s) rest: %s | pose: %s" % [b, skel.get_bone_name(b), str(skel.get_bone_rest(b).origin), str(skel.get_bone_pose_position(b))])
	
	f.store_line("AnimationPlayer current: %s, is_playing: %s" % [ap.current_animation, str(ap.is_playing())])
	if ap.has_animation("guest_idle"):
		ap.play("guest_idle")
		f.store_line("Played guest_idle. anim length: %f" % ap.get_animation("guest_idle").length)
	
	# Let animation process 1 frame
	await process_frame
	
	f.store_line("After 1 frame:")
	f.store_line("Bone 0 (%s) global_pose: %s" % [skel.get_bone_name(0), str(skel.get_bone_global_pose(0).origin)])
	f.store_line("Mesh global_position: %s" % str(mi.global_position))
	
	inst.free()
	f.close()
	quit(0)
