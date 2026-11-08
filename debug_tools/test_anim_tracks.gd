extends SceneTree

func _init() -> void:
	var uncle_scene: PackedScene = load("res://assets/animations/guest_idle.glb")
	var uncle: Node3D = uncle_scene.instantiate()
	root.add_child(uncle)

	for ap in uncle.find_children("*", "AnimationPlayer", true, false):
		if ap is AnimationPlayer:
			for anim_name in ap.get_animation_list():
				var anim: Animation = ap.get_animation(anim_name)
				print("Animation: ", anim_name, " tracks: ", anim.get_track_count())
				for i in range(anim.get_track_count()):
					var path := str(anim.track_get_path(i))
					var type := anim.track_get_type(i)
					if path.contains("Hips") or type == Animation.TYPE_POSITION_3D:
						print("  Track ", i, ": path=", path, " type=", type)
						# If it is position track on Hips, let's see its values
						if anim.track_get_type(i) == Animation.TYPE_POSITION_3D:
							print("    Key 0: ", anim.position_track_interpolate(i, 0.0))
							print("    Key mid: ", anim.position_track_interpolate(i, anim.length * 0.5))
	uncle.free()
	quit()
