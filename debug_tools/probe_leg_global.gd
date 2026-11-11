extends SceneTree

func _init():
	var scene: PackedScene = load("res://assets/animations/guest_idle.glb")
	var uncle = scene.instantiate()
	var sk: Skeleton3D = null
	for c in uncle.find_children("*", "Skeleton3D", true, false):
		sk = c
		break
		
	var b_hips = sk.find_bone("mixamorig_Hips")
	var b_l_upleg = sk.find_bone("mixamorig_LeftUpLeg")
	var b_l_leg = sk.find_bone("mixamorig_LeftLeg")
	var b_l_foot = sk.find_bone("mixamorig_LeftFoot")
	
	print("--- REST GLOBAL POSES ---")
	print("Hips: ", sk.get_bone_global_pose(b_hips).origin)
	print("LeftUpLeg: ", sk.get_bone_global_pose(b_l_upleg).origin)
	print("LeftLeg: ", sk.get_bone_global_pose(b_l_leg).origin)
	print("LeftFoot: ", sk.get_bone_global_pose(b_l_foot).origin)
	
	# Try different rotations on UpLeg to see which one moves LeftLeg to (+Z, same Y as UpLeg)
	var rest_q = sk.get_bone_rest(b_l_upleg).basis.get_rotation_quaternion()
	for axis_name in ["X+", "X-", "Y+", "Y-", "Z+", "Z-"]:
		var axis = Vector3.ZERO
		var sign = 1.0
		if axis_name == "X+": axis = Vector3.RIGHT
		elif axis_name == "X-": axis = Vector3.LEFT
		elif axis_name == "Y+": axis = Vector3.UP
		elif axis_name == "Y-": axis = Vector3.DOWN
		elif axis_name == "Z+": axis = Vector3.FORWARD
		elif axis_name == "Z-": axis = Vector3.BACK
		
		sk.set_bone_pose_rotation(b_l_upleg, rest_q * Quaternion(axis, deg_to_rad(90.0)))
		# Force update
		var leg_glob = sk.get_bone_global_pose(b_l_leg).origin
		var upleg_glob = sk.get_bone_global_pose(b_l_upleg).origin
		var delta = leg_glob - upleg_glob
		print("UpLeg rot %s -> Knee delta from hip: X=%0.3f, Y=%0.3f, Z=%0.3f" % [axis_name, delta.x, delta.y, delta.z])
		
	quit(0)
