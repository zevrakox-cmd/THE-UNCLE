extends SceneTree

func _init():
	var scene: PackedScene = load("res://assets/animations/guest_idle.glb")
	var uncle = scene.instantiate()
	root.add_child(uncle)
	
	var ap: AnimationPlayer = uncle.find_child("AnimationPlayer", true, false)
	print("--- UNCLE ANIMATION PLAYER ---")
	if ap:
		for lib_name in ap.get_animation_library_list():
			var lib = ap.get_animation_library(lib_name)
			for anim_name in lib.get_animation_list():
				print("Anim: [%s] %s (len: %0.2fs)" % [lib_name, anim_name, lib.get_animation(anim_name).length])
				
		# Check walk glb
		var walk_scene: PackedScene = load("res://assets/animations/guest_walk.glb")
		var walk_temp = walk_scene.instantiate()
		var walk_ap: AnimationPlayer = walk_temp.find_child("AnimationPlayer", true, false)
		if walk_ap:
			for lib_name in walk_ap.get_animation_library_list():
				var lib = walk_ap.get_animation_library(lib_name)
				for anim_name in lib.get_animation_list():
					print("Walk Anim: [%s] %s (len: %0.2fs)" % [lib_name, anim_name, lib.get_animation(anim_name).length])
					
	quit(0)
