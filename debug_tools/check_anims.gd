extends SceneTree

func _init() -> void:
	var f := FileAccess.open("res://evidence/baseline/anim_check.txt", FileAccess.WRITE)
	for path in [
		"res://assets/animations/guest_idle.glb",
		"res://assets/raw_animations/Breathing_Idle.fbx",
		"res://assets/animations/guest_walk.glb",
		"res://assets/characters/Uncle_Ravi.fbx"
	]:
		if ResourceLoader.exists(path):
			var res = load(path)
			f.store_line("Path: " + path + " loaded: " + str(res != null))
			if res is PackedScene:
				var inst: Node = res.instantiate()
				for ap in inst.find_children("*", "AnimationPlayer"):
					f.store_line("  AP: " + str(ap.get_animation_list()))
				inst.free()
	f.close()
	quit()
