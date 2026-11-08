extends SceneTree

func _init() -> void:
	var uncle_scene: PackedScene = load("res://assets/animations/guest_idle.glb")
	var uncle: Node3D = uncle_scene.instantiate()
	root.add_child(uncle)

	var skeleton: Skeleton3D = null
	for s in uncle.find_children("*", "Skeleton3D", true, false):
		skeleton = s
		break

	var anim_player: AnimationPlayer = null
	for ap in uncle.find_children("*", "AnimationPlayer", true, false):
		anim_player = ap
		break

	var head_bone := skeleton.find_bone("mixamorig_Head")
	var hips_bone := skeleton.find_bone("mixamorig_Hips")

	print("--- REST POSE ---")
	print("Hips bone rest: ", skeleton.get_bone_rest(hips_bone).origin)
	print("Head bone rest: ", skeleton.get_bone_rest(head_bone).origin)
	print("Hips bone global pose: ", skeleton.get_bone_global_pose(hips_bone).origin)
	print("Head bone global pose: ", skeleton.get_bone_global_pose(head_bone).origin)

	# Now load and retarget Breathing_Idle
	var fbx_scene: PackedScene = load("res://assets/raw_animations/Breathing_Idle.fbx")
	var fbx_inst: Node = fbx_scene.instantiate()
	var fbx_anim: Animation = null
	for ap in fbx_inst.find_children("*", "AnimationPlayer", true, false):
		if ap.has_animation("mixamo_com"):
			fbx_anim = ap.get_animation("mixamo_com").duplicate()
			break
	fbx_inst.free()

	var skel_path := str(anim_player.get_node(anim_player.root_node).get_path_to(skeleton))
	for i in range(fbx_anim.get_track_count()):
		var track_path := str(fbx_anim.track_get_path(i))
		var colon_idx := track_path.find(":")
		if colon_idx != -1:
			var subpath := track_path.substr(colon_idx)
			fbx_anim.track_set_path(i, NodePath(skel_path + subpath))

	var lib: AnimationLibrary = anim_player.get_animation_library("")
	lib.add_animation("breathing_idle", fbx_anim)
	anim_player.play("breathing_idle")
	anim_player.advance(0.1)

	print("--- AFTER BREATHING IDLE ---")
	print("Hips bone pose: ", skeleton.get_bone_pose_position(hips_bone))
	print("Hips bone global pose: ", skeleton.get_bone_global_pose(hips_bone).origin)
	print("Head bone global pose: ", skeleton.get_bone_global_pose(head_bone).origin)

	uncle.free()
	quit()
