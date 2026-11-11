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
	if ap: ap.stop()

	var b_l_arm = sk.find_bone("mixamorig_LeftArm")
	var b_l_fa = sk.find_bone("mixamorig_LeftForeArm")
	var b_r_arm = sk.find_bone("mixamorig_RightArm")
	var b_r_fa = sk.find_bone("mixamorig_RightForeArm")
	var b_neck = sk.find_bone("mixamorig_Neck")
	var b_head = sk.find_bone("mixamorig_Head")

	var r_l_arm = sk.get_bone_rest(b_l_arm).basis.get_rotation_quaternion()
	var r_l_fa = sk.get_bone_rest(b_l_fa).basis.get_rotation_quaternion()
	var r_r_arm = sk.get_bone_rest(b_r_arm).basis.get_rotation_quaternion()
	var r_r_fa = sk.get_bone_rest(b_r_fa).basis.get_rotation_quaternion()
	var r_neck = sk.get_bone_rest(b_neck).basis.get_rotation_quaternion()
	var r_head = sk.get_bone_rest(b_head).basis.get_rotation_quaternion()

	# Test Left ForeArm elbow bend (X axis positive vs negative)
	# For Left ForeArm in Mixamo, positive X bends elbow forward/inward!
	sk.set_bone_pose_rotation(b_l_arm, r_l_arm * Quaternion(Vector3.UP, deg_to_rad(20.0)))
	sk.set_bone_pose_rotation(b_l_fa, r_l_fa * Quaternion(Vector3.RIGHT, deg_to_rad(65.0)))
	sk.set_bone_pose_rotation(b_neck, r_neck * Quaternion(Vector3.RIGHT, deg_to_rad(8.0)) * Quaternion(Vector3.UP, deg_to_rad(12.0)))
	sk.set_bone_pose_rotation(b_head, r_head * Quaternion(Vector3.RIGHT, deg_to_rad(15.0)) * Quaternion(Vector3.UP, deg_to_rad(16.0)))

	var cam := Camera3D.new()
	cam.fov = 43.0
	cam.position = Vector3(0.0, 1.15, 2.65)
	cam.current = true
	vp.add_child(cam)

	var light := DirectionalLight3D.new()
	light.position = Vector3(1, 2, 2)
	vp.add_child(light)

	for i in range(15): await process_frame
	vp.get_texture().get_image().save_png("res://evidence/baseline/test_watch_check.png")
	print("Saved test_watch_check.png")
	quit(0)
