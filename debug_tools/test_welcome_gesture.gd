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

	var b_hips = sk.find_bone("mixamorig_Hips")
	var b_spine = sk.find_bone("mixamorig_Spine")
	var b_spine1 = sk.find_bone("mixamorig_Spine1")
	var b_spine2 = sk.find_bone("mixamorig_Spine2")
	var b_neck = sk.find_bone("mixamorig_Neck")
	var b_head = sk.find_bone("mixamorig_Head")
	var b_r_arm = sk.find_bone("mixamorig_RightArm")
	var b_r_fa = sk.find_bone("mixamorig_RightForeArm")

	var r_hips_pos = sk.get_bone_rest(b_hips).origin
	var r_hips_rot = sk.get_bone_rest(b_hips).basis.get_rotation_quaternion()
	var r_spine1 = sk.get_bone_rest(b_spine1).basis.get_rotation_quaternion()
	var r_spine2 = sk.get_bone_rest(b_spine2).basis.get_rotation_quaternion()
	var r_neck = sk.get_bone_rest(b_neck).basis.get_rotation_quaternion()
	var r_head = sk.get_bone_rest(b_head).basis.get_rotation_quaternion()
	var r_r_arm = sk.get_bone_rest(b_r_arm).basis.get_rotation_quaternion()
	var r_r_fa = sk.get_bone_rest(b_r_fa).basis.get_rotation_quaternion()

	# Welcoming gesture toward hallway door on right:
	# Upper torso rotates slightly right (+12 deg), right arm extends open palm towards the door
	sk.set_bone_pose_position(b_hips, r_hips_pos + Vector3(0.008, 0.0, 0.0))
	sk.set_bone_pose_rotation(b_hips, r_hips_rot * Quaternion(Vector3.UP, deg_to_rad(6.0)))
	sk.set_bone_pose_rotation(b_spine1, r_spine1 * Quaternion(Vector3.UP, deg_to_rad(10.0)))
	sk.set_bone_pose_rotation(b_spine2, r_spine2 * Quaternion(Vector3.UP, deg_to_rad(14.0)))
	# Neck and head turn to look at player/camera with warm welcoming expression
	sk.set_bone_pose_rotation(b_neck, r_neck * Quaternion(Vector3.UP, deg_to_rad(-8.0)))
	sk.set_bone_pose_rotation(b_head, r_head * Quaternion(Vector3.UP, deg_to_rad(-16.0)) * Quaternion(Vector3.RIGHT, deg_to_rad(4.0)))
	# Right arm gestures open towards hallway door behind him
	sk.set_bone_pose_rotation(b_r_arm, r_r_arm * Quaternion(Vector3.FORWARD, deg_to_rad(24.0)) * Quaternion(Vector3.RIGHT, deg_to_rad(15.0)))
	sk.set_bone_pose_rotation(b_r_fa, r_r_fa * Quaternion(Vector3.RIGHT, deg_to_rad(28.0)))

	var cam := Camera3D.new()
	cam.fov = 43.0
	cam.position = Vector3(0.0, 1.15, 2.65)
	cam.current = true
	vp.add_child(cam)

	var light := DirectionalLight3D.new()
	light.position = Vector3(1, 2, 2)
	vp.add_child(light)

	for i in range(15): await process_frame
	vp.get_texture().get_image().save_png("res://evidence/baseline/test_welcome_gesture.png")
	print("Saved test_welcome_gesture.png")
	quit(0)
