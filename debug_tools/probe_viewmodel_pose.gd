extends SceneTree
func _initialize() -> void:
	call_deferred("probe")
func probe() -> void:
	var model := (load("res://assets/player/arms/arms_rig.glb") as PackedScene).instantiate() as Node3D
	root.add_child(model)
	var sk := model.find_children("*", "Skeleton3D", true, false)[0] as Skeleton3D
	var ap := model.find_children("*", "AnimationPlayer", true, false)[0] as AnimationPlayer
	ap.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
	for clip in ["grab_R", "rest", "relax", "guard_idle"]:
		ap.play(clip)
		ap.seek(ap.get_animation(clip).length, true)
		ap.advance(0)
		print("[VM-POSE] ", clip)
		for b in sk.get_bone_count():
			var nm := sk.get_bone_name(b)
			if String(nm) in ["upper_arm.R", "forearm.R", "hand.R", "upper_arm.L", "forearm.L", "hand.L"]:
				print(nm, " = ", model.to_local(sk.global_transform * sk.get_bone_global_pose(b).origin))
	model.free()
	quit()
