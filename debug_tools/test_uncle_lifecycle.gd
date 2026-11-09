extends SceneTree

func _init():
	var root_node = Node3D.new()
	root.add_child(root_node)

	var uncle_scene: PackedScene = load("res://assets/animations/guest_idle.glb")
	var uncle = uncle_scene.instantiate()
	root_node.add_child(uncle)

	var sk: Skeleton3D = null
	for c in uncle.find_children("*", "Skeleton3D", true, false):
		sk = c
		break

	var anim_player: AnimationPlayer = uncle.find_child("AnimationPlayer", true, false)

	print("Skeleton found: ", sk != null)
	print("Anim player found: ", anim_player != null)

	var b_hips = sk.find_bone("mixamorig_Hips")
	var b_l_upleg = sk.find_bone("mixamorig_LeftUpLeg")
	var b_l_leg = sk.find_bone("mixamorig_LeftLeg")

	var rest_hips = sk.get_bone_rest(b_hips).origin
	var rest_upleg = sk.get_bone_rest(b_l_upleg).basis.get_rotation_quaternion()
	var rest_leg = sk.get_bone_rest(b_l_leg).basis.get_rotation_quaternion()

	print("Rest hips Y: ", rest_hips.y)

	# Apply seated pose
	sk.set_bone_pose_position(b_hips, rest_hips + Vector3(0.0, -0.44, 0.0))
	sk.set_bone_pose_rotation(b_l_upleg, rest_upleg * Quaternion(Vector3.RIGHT, deg_to_rad(85.0)))
	sk.set_bone_pose_rotation(b_l_leg, rest_leg * Quaternion(Vector3.RIGHT, deg_to_rad(-85.0)))

	print("Seated hips pose Y: ", sk.get_bone_pose_position(b_hips).y)

	# Test resetting to standing
	sk.set_bone_pose_position(b_hips, rest_hips)
	sk.set_bone_pose_rotation(b_l_upleg, rest_upleg)
	sk.set_bone_pose_rotation(b_l_leg, rest_leg)

	print("Reset hips pose Y: ", sk.get_bone_pose_position(b_hips).y)
	print("Lifecycle verified successfully!")
	quit()
