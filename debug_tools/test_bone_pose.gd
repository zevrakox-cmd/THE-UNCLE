extends SceneTree

func _init() -> void:
	var f := FileAccess.open("res://evidence/baseline/anim_test.txt", FileAccess.WRITE)
	var uncle_scene: PackedScene = load("res://assets/animations/guest_idle.glb")
	var uncle: Node3D = uncle_scene.instantiate()
	root.add_child(uncle)

	var ap: AnimationPlayer = null
	for a in uncle.find_children("*", "AnimationPlayer", true, false):
		ap = a
		break

	f.store_line("AnimationPlayer: " + str(ap))
	if ap:
		f.store_line("Existing anims: " + str(ap.get_animation_list()))
		var lib_name := ""
		var lib: AnimationLibrary = ap.get_animation_library("")
		if lib == null and ap.has_animation_library(""):
			lib = ap.get_animation_library("")
		f.store_line("Lib: " + str(lib))

		# Create procedural look_player animation
		var anim := Animation.new()
		anim.length = 1.2
		anim.loop_mode = Animation.LOOP_NONE
		var t := anim.add_track(Animation.TYPE_ROTATION_3D)
		anim.track_set_path(t, "Armature/Skeleton3D:mixamorig_Head")
		anim.rotation_track_insert_key(t, 0.0, Quaternion.IDENTITY)
		anim.rotation_track_insert_key(t, 0.6, Quaternion(Vector3.UP, deg_to_rad(30.0)))
		anim.rotation_track_insert_key(t, 1.2, Quaternion(Vector3.UP, deg_to_rad(30.0)))
		
		# Add to library
		if lib:
			lib.add_animation("look_player", anim)
			f.store_line("Added look_player to default lib!")
		else:
			var new_lib := AnimationLibrary.new()
			new_lib.add_animation("look_player", anim)
			ap.add_animation_library("reactions", new_lib)
			f.store_line("Added reactions lib!")
		f.store_line("All anims now: " + str(ap.get_animation_list()))
	f.close()
	uncle.free()
	quit()
