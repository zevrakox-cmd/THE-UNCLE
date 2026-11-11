extends Node
## Loads Guest.tscn WITHOUT the house/story director so nothing else sanitises the shared clips.
func _ready() -> void:
	var g: Node3D = (load("res://scenes/enemy/Guest.tscn") as PackedScene).instantiate()
	add_child(g)
	for i in 10: await get_tree().process_frame
	g.set_physics_process(false); g.set_process(false)
	var ap: AnimationPlayer = g._anim_player
	var sk: Skeleton3D = g.find_children("*", "Skeleton3D", true, false)[0]
	for clip in ["idle", "walk"]:
		ap.play(clip); ap.seek(0.5, true)
		await get_tree().process_frame
		var hy: float = (sk.global_transform * sk.get_bone_global_pose(sk.find_bone("mixamorig_Hips")).origin).y - g.global_position.y
		var ft: float = (sk.global_transform * sk.get_bone_global_pose(sk.find_bone("mixamorig_LeftFoot")).origin).y - g.global_position.y
		print("[GUESTONLY] %s hips %.2f above origin, left ankle %.2f" % [clip, hy, ft])
	var L: Vector3 = sk.global_transform * sk.get_bone_global_pose(sk.find_bone("mixamorig_LeftUpLeg")).origin
	var R: Vector3 = sk.global_transform * sk.get_bone_global_pose(sk.find_bone("mixamorig_RightUpLeg")).origin
	print("[GUESTONLY] body yaw 0 (body forward = -Z): model faces ", ((L - R).cross(Vector3.UP)).normalized())
	get_tree().quit()
