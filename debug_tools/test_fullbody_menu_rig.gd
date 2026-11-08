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

	# Bone indices
	var b_hips = sk.find_bone("mixamorig_Hips")
	var b_spine = sk.find_bone("mixamorig_Spine")
	var b_spine1 = sk.find_bone("mixamorig_Spine1")
	var b_spine2 = sk.find_bone("mixamorig_Spine2")
	var b_neck = sk.find_bone("mixamorig_Neck")
	var b_head = sk.find_bone("mixamorig_Head")
	var b_l_shoulder = sk.find_bone("mixamorig_LeftShoulder")
	var b_r_shoulder = sk.find_bone("mixamorig_RightShoulder")
	var b_l_arm = sk.find_bone("mixamorig_LeftArm")
	var b_r_arm = sk.find_bone("mixamorig_RightArm")
	var b_l_fa = sk.find_bone("mixamorig_LeftForeArm")
	var b_r_fa = sk.find_bone("mixamorig_RightForeArm")
	var b_l_hand = sk.find_bone("mixamorig_LeftHand")
	var b_r_hand = sk.find_bone("mixamorig_RightHand")

	# Cache rest rotations & rest positions
	var r_hips_pos = sk.get_bone_rest(b_hips).origin
	var r_hips_rot = sk.get_bone_rest(b_hips).basis.get_rotation_quaternion()
	var r_spine = sk.get_bone_rest(b_spine).basis.get_rotation_quaternion()
	var r_spine1 = sk.get_bone_rest(b_spine1).basis.get_rotation_quaternion()
	var r_spine2 = sk.get_bone_rest(b_spine2).basis.get_rotation_quaternion()
	var r_neck = sk.get_bone_rest(b_neck).basis.get_rotation_quaternion()
	var r_head = sk.get_bone_rest(b_head).basis.get_rotation_quaternion()
	var r_l_sh = sk.get_bone_rest(b_l_shoulder).basis.get_rotation_quaternion()
	var r_r_sh = sk.get_bone_rest(b_r_shoulder).basis.get_rotation_quaternion()
	var r_l_arm = sk.get_bone_rest(b_l_arm).basis.get_rotation_quaternion()
	var r_r_arm = sk.get_bone_rest(b_r_arm).basis.get_rotation_quaternion()
	var r_l_fa = sk.get_bone_rest(b_l_fa).basis.get_rotation_quaternion()
	var r_r_fa = sk.get_bone_rest(b_r_fa).basis.get_rotation_quaternion()

	# Add camera and light
	var cam := Camera3D.new()
	cam.fov = 43.0
	cam.position = Vector3(0.0, 1.15, 2.65)
	cam.current = true
	vp.add_child(cam)

	var light := DirectionalLight3D.new()
	light.position = Vector3(1, 2, 2)
	vp.add_child(light)

	# Test 1: IDLE posture with weight shift & breathing
	var t := 2.5
	var breath := sin(t * 1.5)
	var sway := sin(t * 0.75)

	# Pelvis sway
	sk.set_bone_pose_position(b_hips, r_hips_pos + Vector3(sway * 0.015, breath * 0.005, 0.0))
	sk.set_bone_pose_rotation(b_hips, r_hips_rot * Quaternion(Vector3.FORWARD, deg_to_rad(sway * 1.5)))

	# Spine counter-balance and breath
	sk.set_bone_pose_rotation(b_spine, r_spine * Quaternion(Vector3.FORWARD, deg_to_rad(-sway * 1.2)) * Quaternion(Vector3.RIGHT, deg_to_rad(breath * 0.8)))
	sk.set_bone_pose_rotation(b_spine2, r_spine2 * Quaternion(Vector3.RIGHT, deg_to_rad(breath * 1.2)))
	sk.set_bone_pose_rotation(b_neck, r_neck * Quaternion(Vector3.RIGHT, deg_to_rad(-breath * 0.5)))
	sk.set_bone_pose_rotation(b_head, r_head * Quaternion(Vector3.UP, deg_to_rad(sway * 2.0)))

	# Natural arms swaying subtly with breath
	sk.set_bone_pose_rotation(b_l_arm, r_l_arm * Quaternion(Vector3.FORWARD, deg_to_rad(breath * 1.0)))
	sk.set_bone_pose_rotation(b_r_arm, r_r_arm * Quaternion(Vector3.FORWARD, deg_to_rad(-breath * 1.0)))
	sk.set_bone_pose_rotation(b_l_fa, r_l_fa)
	sk.set_bone_pose_rotation(b_r_fa, r_r_fa)

	for i in range(15):
		await process_frame

	var img := vp.get_texture().get_image()
	img.save_png("res://evidence/baseline/test_rig_idle.png")
	print("Saved test_rig_idle.png!")

	# Test 2: NEW GAME Welcoming gesture (turns upper torso and gestures toward hallway)
	sk.set_bone_pose_position(b_hips, r_hips_pos + Vector3(-0.012, 0.0, 0.0))
	sk.set_bone_pose_rotation(b_hips, r_hips_rot * Quaternion(Vector3.UP, deg_to_rad(-6.0)))
	sk.set_bone_pose_rotation(b_spine1, r_spine1 * Quaternion(Vector3.UP, deg_to_rad(-12.0)))
	sk.set_bone_pose_rotation(b_spine2, r_spine2 * Quaternion(Vector3.UP, deg_to_rad(-14.0)))
	sk.set_bone_pose_rotation(b_neck, r_neck * Quaternion(Vector3.UP, deg_to_rad(-10.0)))
	sk.set_bone_pose_rotation(b_head, r_head * Quaternion(Vector3.UP, deg_to_rad(-15.0)))
	# Right arm welcomes toward hallway (lifts forearm, opens palm)
	sk.set_bone_pose_rotation(b_r_arm, r_r_arm * Quaternion(Vector3.FORWARD, deg_to_rad(-22.0)) * Quaternion(Vector3.UP, deg_to_rad(12.0)))
	sk.set_bone_pose_rotation(b_r_fa, r_r_fa * Quaternion(Vector3.FORWARD, deg_to_rad(-35.0)))

	for i in range(15):
		await process_frame

	img = vp.get_texture().get_image()
	img.save_png("res://evidence/baseline/test_rig_newgame.png")
	print("Saved test_rig_newgame.png!")

	# Test 3: SETTINGS (turns toward radio on right, reaches arm toward table)
	sk.set_bone_pose_position(b_hips, r_hips_pos + Vector3(0.015, 0.0, 0.0))
	sk.set_bone_pose_rotation(b_hips, r_hips_rot * Quaternion(Vector3.UP, deg_to_rad(8.0)))
	sk.set_bone_pose_rotation(b_spine1, r_spine1 * Quaternion(Vector3.UP, deg_to_rad(16.0)))
	sk.set_bone_pose_rotation(b_spine2, r_spine2 * Quaternion(Vector3.UP, deg_to_rad(20.0)))
	sk.set_bone_pose_rotation(b_neck, r_neck * Quaternion(Vector3.UP, deg_to_rad(14.0)))
	sk.set_bone_pose_rotation(b_head, r_head * Quaternion(Vector3.UP, deg_to_rad(18.0)))
	# Right arm extends toward radio table
	sk.set_bone_pose_rotation(b_r_arm, r_r_arm * Quaternion(Vector3.FORWARD, deg_to_rad(18.0)) * Quaternion(Vector3.RIGHT, deg_to_rad(25.0)))
	sk.set_bone_pose_rotation(b_r_fa, r_r_fa * Quaternion(Vector3.RIGHT, deg_to_rad(30.0)))

	for i in range(15):
		await process_frame

	img = vp.get_texture().get_image()
	img.save_png("res://evidence/baseline/test_rig_settings.png")
	print("Saved test_rig_settings.png!")

	quit(0)
