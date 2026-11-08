extends SceneTree

func _init() -> void:
	var p = load("res://assets/player/arms/arms_rig.glb") as PackedScene
	var inst = p.instantiate()
	root.add_child(inst)
	
	var ap: AnimationPlayer = inst.find_child("AnimationPlayer", true, false)
	var skel: Skeleton3D = inst.find_child("Skeleton3D", true, false)
	
	for anim_name in ["grab_R", "relax", "guard_idle"]:
		if not ap.has_animation(anim_name):
			continue
		ap.play(anim_name)
		ap.seek(0.3, true)
		print("\n--- Animation: ", anim_name, " at 0.3s ---")
		var r_idx = skel.find_bone("hand.R")
		var l_idx = skel.find_bone("hand.L")
		print("  hand.R global_pos: ", skel.get_bone_global_pose(r_idx).origin)
		print("  hand.L global_pos: ", skel.get_bone_global_pose(l_idx).origin)
		print("  root global_pos: ", skel.get_bone_global_pose(0).origin)
		
	quit(0)
