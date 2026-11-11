@tool
extends SceneTree

func _init() -> void:
	var s_guest: PackedScene = load("res://assets/animations/guest_idle.glb")
	var uncle: Node3D = s_guest.instantiate()
	var sk: Skeleton3D = uncle.find_children("*", "Skeleton3D", true, false)[0]

	var b_l_arm = sk.find_bone("mixamorig_LeftArm")
	var b_l_fa = sk.find_bone("mixamorig_LeftForeArm")
	var b_r_arm = sk.find_bone("mixamorig_RightArm")
	var b_r_fa = sk.find_bone("mixamorig_RightForeArm")

	print("LeftArm rest basis: ", sk.get_bone_rest(b_l_arm).basis)
	print("LeftForeArm rest basis: ", sk.get_bone_rest(b_l_fa).basis)
	print("RightArm rest basis: ", sk.get_bone_rest(b_r_arm).basis)
	print("RightForeArm rest basis: ", sk.get_bone_rest(b_r_fa).basis)

	# In local space of LeftForeArm:
	# Let's find which axis is the hinge of the elbow
	var r_l_fa_basis = sk.get_bone_rest(b_l_fa).basis
	print("L_FA X: ", r_l_fa_basis.x, " Y: ", r_l_fa_basis.y, " Z: ", r_l_fa_basis.z)

	quit(0)
