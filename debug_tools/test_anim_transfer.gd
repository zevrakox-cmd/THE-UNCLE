extends Node

func _ready() -> void:
	var idle_p: PackedScene = load("res://assets/animations/guest_idle.glb")
	var walk_p: PackedScene = load("res://assets/animations/guest_walk.glb")
	var idle = idle_p.instantiate()
	var walk = walk_p.instantiate()
	var ap_idle: AnimationPlayer = idle.find_child("AnimationPlayer", true, false)
	var ap_walk: AnimationPlayer = walk.find_child("AnimationPlayer", true, false)
	print("Idle anims: ", ap_idle.get_animation_list() if ap_idle else "none")
	print("Walk anims: ", ap_walk.get_animation_list() if ap_walk else "none")
	
	# Can we transfer guest_walk animation from walk to idle?
	if ap_walk and ap_idle:
		var anim: Animation = ap_walk.get_animation("guest_walk")
		if anim:
			print("guest_walk length: ", anim.length, " track_count: ", anim.get_track_count())
			for i in range(min(5, anim.get_track_count())):
				print("Track ", i, ": ", anim.track_get_path(i))
	idle.free()
	walk.free()
	get_tree().quit(0)
