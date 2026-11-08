extends SceneTree

func _initialize() -> void:
	var res: PackedScene = load("res://assets/animations/guest_idle.glb")
	var inst = res.instantiate()
	root.add_child(inst)
	
	var ap: AnimationPlayer = inst.find_child("AnimationPlayer", true, false)
	var anim: Animation = ap.get_animation("guest_idle")
	
	var f = FileAccess.open("G:/Games For Playstore/the-uncle/debug_tools/anim_tracks.txt", FileAccess.WRITE)
	f.store_line("Animation: %s, length: %f, tracks: %d" % [anim.resource_name, anim.length, anim.get_track_count()])
	for t in range(anim.get_track_count()):
		var path = str(anim.track_get_path(t))
		var type = anim.track_get_type(t)
		f.store_line("Track %d: path='%s', type=%d, keys=%d" % [t, path, type, anim.track_get_key_count(t)])
		if anim.track_get_key_count(t) > 0:
			var val0 = anim.track_get_key_value(t, 0)
			f.store_line("   key 0: %s" % str(val0))
	f.close()
	quit(0)
