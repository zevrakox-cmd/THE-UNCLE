@tool
extends SceneTree

func _init() -> void:
	var s: PackedScene = load("res://assets/animations/guest_idle.glb")
	var inst = s.instantiate()
	var sk: Skeleton3D = inst.find_children("*", "Skeleton3D", true, false)[0]
	var ap: AnimationPlayer = inst.find_children("*", "AnimationPlayer", true, false)[0]
	var anim: Animation = ap.get_animation("guest_idle")

	for b_name in ["mixamorig_Hips", "mixamorig_Spine", "mixamorig_LeftArm", "mixamorig_RightArm"]:
		var b_idx = sk.find_bone(b_name)
		var rest_q = sk.get_bone_rest(b_idx).basis.get_rotation_quaternion()
		print(b_name, " REST Q: ", rest_q)
		for t in range(anim.get_track_count()):
			if anim.track_get_path(t) == NodePath("Armature/Skeleton3D:" + b_name):
				print("  TRACK Q key 0: ", anim.track_get_key_value(t, 0))
	quit(0)
