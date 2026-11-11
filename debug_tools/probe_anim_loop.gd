extends SceneTree

func _init():
	var scene: PackedScene = load("res://assets/animations/guest_idle.glb")
	var uncle = scene.instantiate()
	var ap: AnimationPlayer = uncle.find_child("AnimationPlayer", true, false)
	if ap:
		var a = ap.get_animation("guest_idle")
		print("guest_idle loop_mode: ", a.loop_mode)
		
	var walk_scene: PackedScene = load("res://assets/animations/guest_walk.glb")
	var walk_temp = walk_scene.instantiate()
	var walk_ap: AnimationPlayer = walk_temp.find_child("AnimationPlayer", true, false)
	if walk_ap:
		var w = walk_ap.get_animation("guest_walk")
		print("guest_walk loop_mode: ", w.loop_mode)
		
	quit(0)
