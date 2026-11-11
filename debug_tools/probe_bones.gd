@tool
extends SceneTree

func _init() -> void:
	var s: PackedScene = load("res://assets/animations/guest_idle.glb")
	var uncle: Node3D = s.instantiate()
	var sk: Skeleton3D = uncle.find_children("*", "Skeleton3D", true, false)[0]
	var l_fa = sk.find_bone("mixamorig_LeftForeArm")
	var r_fa = sk.find_bone("mixamorig_RightForeArm")
	print("LeftForeArm rest basis: ", sk.get_bone_rest(l_fa).basis)
	print("RightForeArm rest basis: ", sk.get_bone_rest(r_fa).basis)
	quit(0)



