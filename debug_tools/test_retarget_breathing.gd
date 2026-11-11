@tool
extends SceneTree

func _init() -> void:
	var vp := SubViewport.new()
	vp.size = Vector2i(1280, 720)
	vp.own_world_3d = true
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(vp)

	var s_guest: PackedScene = load("res://assets/animations/guest_idle.glb")
	var uncle: Node3D = s_guest.instantiate()
	uncle.position = Vector3(0.55, 0.0, 0.1)
	uncle.rotation_degrees = Vector3(0.0, -92.0, 0.0)
	vp.add_child(uncle)

	var sk: Skeleton3D = uncle.find_children("*", "Skeleton3D", true, false)[0]
	var ap: AnimationPlayer = uncle.find_children("*", "AnimationPlayer", true, false)[0]

	var s_raw: PackedScene = load("res://assets/raw_animations/Breathing_Idle.fbx")
	var inst_raw = s_raw.instantiate()
	var ap_raw: AnimationPlayer = inst_raw.find_children("*", "AnimationPlayer", true, false)[0]
	var anim_src: Animation = ap_raw.get_animation("mixamo_com")

	var new_anim := Animation.new()
	new_anim.length = anim_src.length
	new_anim.loop_mode = Animation.LOOP_LINEAR

	var root_node = ap.get_node(ap.root_node)
	var sk_path := str(root_node.get_path_to(sk))

	var h_idx = sk.find_bone("mixamorig_Hips")
	var hips_rest_pos = sk.get_bone_rest(h_idx).origin

	var skip_arm_bones = [
		"mixamorig_LeftArm", "mixamorig_LeftForeArm", "mixamorig_LeftHand",
		"mixamorig_RightArm", "mixamorig_RightForeArm", "mixamorig_RightHand",
		"mixamorig_LeftShoulder", "mixamorig_RightShoulder"
	]

	for t in range(anim_src.get_track_count()):
		var track_path := str(anim_src.track_get_path(t))
		var colon_idx := track_path.find(":")
		if colon_idx != -1:
			var bone_name := track_path.substr(colon_idx + 1)
			var b_idx = sk.find_bone(bone_name)
			if b_idx != -1:
				var t_type = anim_src.track_get_type(t)
				if t_type == Animation.TYPE_POSITION_3D and "Hips" in bone_name:
					var new_t = new_anim.add_track(Animation.TYPE_POSITION_3D)
					new_anim.track_set_path(new_t, NodePath(sk_path + ":" + bone_name))
					for k in range(anim_src.track_get_key_count(t)):
						var time = anim_src.track_get_key_time(t, k)
						new_anim.track_insert_key(new_t, time, hips_rest_pos)
				elif t_type == Animation.TYPE_ROTATION_3D:
					if bone_name in skip_arm_bones:
						# Keep natural rest pose for arms with subtle breath
						continue
					var new_t = new_anim.add_track(Animation.TYPE_ROTATION_3D)
					new_anim.track_set_path(new_t, NodePath(sk_path + ":" + bone_name))
					for k in range(anim_src.track_get_key_count(t)):
						var time = anim_src.track_get_key_time(t, k)
						var val: Quaternion = anim_src.track_get_key_value(t, k)
						if bone_name == "mixamorig_Hips":
							val = Quaternion(Vector3.RIGHT, deg_to_rad(-90.0)) * val
						new_anim.track_insert_key(new_t, time, val)

	var lib = ap.get_animation_library("")
	if lib == null:
		lib = AnimationLibrary.new()
		ap.add_animation_library("", lib)
	lib.add_animation("breathing_retargeted", new_anim)
	ap.play("breathing_retargeted")

	# Add camera and light
	var cam := Camera3D.new()
	cam.fov = 43.0
	cam.position = Vector3(0.0, 1.15, 2.65)
	cam.current = true
	vp.add_child(cam)

	var light := DirectionalLight3D.new()
	light.position = Vector3(1, 2, 2)
	vp.add_child(light)

	for i in range(25):
		await process_frame

	var img := vp.get_texture().get_image()
	img.save_png("res://evidence/baseline/test_retarget_breathing4.png")
	print("Saved test_retarget_breathing4.png!")
	quit(0)
