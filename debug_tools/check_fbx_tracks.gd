extends SceneTree

func _init() -> void:
	var fbx_path := "res://assets/raw_animations/Breathing_Idle.fbx"
	var scene: PackedScene = load(fbx_path)
	var inst: Node = scene.instantiate()
	for ap in inst.find_children("*", "AnimationPlayer", true, false):
		if ap is AnimationPlayer:
			for anim_name in ap.get_animation_list():
				var anim: Animation = ap.get_animation(anim_name)
				print("FBX Animation: ", anim_name, " tracks: ", anim.get_track_count())
				for i in range(mini(5, anim.get_track_count())):
					print("  Track ", i, ": path=", anim.track_get_path(i), " type=", anim.track_get_type(i))
				for i in range(anim.get_track_count()):
					var p := str(anim.track_get_path(i))
					if anim.track_get_type(i) == Animation.TYPE_POSITION_3D:
						print("  Pos track: ", p, " k0=", anim.position_track_interpolate(i, 0.0), " k_mid=", anim.position_track_interpolate(i, anim.length * 0.5))
	inst.free()
	quit()
