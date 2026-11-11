@tool
extends SceneTree

func _init() -> void:
	var s: PackedScene = load("res://assets/animations/guest_idle.glb")
	var inst = s.instantiate()
	var sk: Skeleton3D = inst.find_children("*", "Skeleton3D", true, false)[0]
	var h_idx = sk.find_bone("mixamorig_Hips")
	print("Hips bone rest: ", sk.get_bone_rest(h_idx))
	print("Hips bone pose pos: ", sk.get_bone_pose_position(h_idx))
	quit(0)
