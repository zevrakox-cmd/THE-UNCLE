extends Node3D

func _ready() -> void:
	var uncle_scene: PackedScene = load("res://assets/animations/guest_idle.glb")
	var uncle: Node3D = uncle_scene.instantiate()
	uncle.position = Vector3(0.55, 0.0, 0.1)
	uncle.rotation_degrees = Vector3(0, -92.0, 0)
	add_child(uncle)

	var skeleton: Skeleton3D = uncle.find_children("*", "Skeleton3D", true, false)[0]
	var head_bone = skeleton.find_bone("mixamorig_Head")
	var neck_bone = skeleton.find_bone("mixamorig_Neck")
	var l_arm = skeleton.find_bone("mixamorig_LeftArm")
	var l_forearm = skeleton.find_bone("mixamorig_LeftForeArm")

	var rest_head = skeleton.get_bone_rest(head_bone).basis.get_rotation_quaternion()
	var rest_neck = skeleton.get_bone_rest(neck_bone).basis.get_rotation_quaternion()
	var rest_l_arm = skeleton.get_bone_rest(l_arm).basis.get_rotation_quaternion()
	var rest_l_forearm = skeleton.get_bone_rest(l_forearm).basis.get_rotation_quaternion()

	# Test 1: Head nod down towards his chest/wrist
	# In mixamorig bone local space:
	# Let's inspect local bone rest basis
	var b_head: Basis = skeleton.get_bone_rest(head_bone).basis
	print("Head basis: X=", b_head.x, " Y=", b_head.y, " Z=", b_head.z)
	var b_forearm: Basis = skeleton.get_bone_rest(l_forearm).basis
	print("Forearm basis: X=", b_forearm.x, " Y=", b_forearm.y, " Z=", b_forearm.z)

	get_tree().quit()
