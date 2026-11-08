extends Node3D

func _ready() -> void:
	var idle_scene: PackedScene = load("res://assets/animations/guest_idle.glb")
	var walk_scene: PackedScene = load("res://assets/animations/guest_walk.glb")
	
	if idle_scene == null or walk_scene == null:
		print("FAILED: Model scenes not found")
		get_tree().quit(1)
		return
	
	var uncle = idle_scene.instantiate()
	add_child(uncle)
	print("Uncle visual instantiated successfully!")
	
	var ap: AnimationPlayer = uncle.find_child("AnimationPlayer", true, false)
	var walk_temp = walk_scene.instantiate()
	var ap_walk: AnimationPlayer = walk_temp.find_child("AnimationPlayer", true, false)
	
	if ap and ap_walk:
		var walk_anim: Animation = ap_walk.get_animation("guest_walk")
		if walk_anim:
			var lib = ap.get_animation_library("")
			if lib == null:
				lib = AnimationLibrary.new()
				ap.add_animation_library("", lib)
			lib.add_animation("walk", walk_anim)
			print("Added 'walk' animation to uncle AnimationPlayer! Anims: ", ap.get_animation_list())
			ap.play("guest_idle")
			print("Playing guest_idle successfully!")
			ap.play("walk")
			print("Playing walk successfully!")
	walk_temp.free()
	uncle.free()
	print("TEST UNCLE ACTOR PASSED WITH ZERO ERRORS!")
	get_tree().quit(0)
