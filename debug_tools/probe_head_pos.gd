@tool
extends SceneTree

func _init() -> void:
	var scene: PackedScene = load("res://assets/animations/guest_idle.glb")
	var uncle: Node3D = scene.instantiate()
	root.add_child(uncle)

	var armature: Node3D = uncle.find_child("Armature", true, false)
	if armature:
		armature.transform = Transform3D.IDENTITY

	var sk: Skeleton3D = uncle.find_children("*", "Skeleton3D", true, false)[0]
	var ap: AnimationPlayer = uncle.find_children("*", "AnimationPlayer", true, false)[0]

	var fbx_scene: PackedScene = load("res://assets/raw_animations/Breathing_Idle.fbx")
	var fbx_inst: Node = fbx_scene.instantiate()
	var fbx_ap: AnimationPlayer = fbx_inst.find_children("*", "AnimationPlayer", true, false)[0]
	var raw_anim: Animation = fbx_ap.get_animation("mixamo_com").duplicate()

	var root_node := ap.get_node(ap.root_node)
	var skel_path := str(root_node.get_path_to(sk))
	for i in range(raw_anim.get_track_count()):
		var track_path := str(raw_anim.track_get_path(i))
		var colon_idx := track_path.find(":")
		if colon_idx != -1:
			var subpath := track_path.substr(colon_idx)
			raw_anim.track_set_path(i, NodePath(skel_path + subpath))
		if raw_anim.track_get_type(i) == Animation.TYPE_POSITION_3D:
			raw_anim.track_set_enabled(i, false)

	fbx_inst.free()

	var anim_lib := ap.get_animation_library("")
	if anim_lib != null:
		anim_lib.add_animation("breathing_idle", raw_anim)
	ap.play("breathing_idle")

	for i in range(5):
		await process_frame

	var head_idx := sk.find_bone("mixamorig_Head")
	var hips_idx := sk.find_bone("mixamorig_Hips")
	print("Hips global pose origin: ", sk.get_bone_global_pose(hips_idx).origin)
	print("Head global pose origin: ", sk.get_bone_global_pose(head_idx).origin)
	quit(0)
