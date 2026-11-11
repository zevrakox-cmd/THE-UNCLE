@tool
extends SceneTree

func _init() -> void:
	var s: PackedScene = load("res://assets/animations/guest_idle.glb")
	var node: Node3D = s.instantiate()
	var ap: AnimationPlayer = node.find_children("*", "AnimationPlayer", true, false)[0]
	var sk: Skeleton3D = node.find_children("*", "Skeleton3D", true, false)[0]
	ap.play("guest_idle")
	ap.advance(1.0)
	print("At t=1.0s:")
	for b_name in ["mixamorig_Hips", "mixamorig_Spine", "mixamorig_Head", "mixamorig_RightArm", "mixamorig_LeftArm"]:
		var idx = sk.find_bone(b_name)
		var p_rot = sk.get_bone_pose_rotation(idx)
		var p_pos = sk.get_bone_pose_position(idx)
		print(" ", b_name, " pos: ", p_pos, " rot euler: ", p_rot.get_euler())
	quit(0)


