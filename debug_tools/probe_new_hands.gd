extends SceneTree
func _initialize() -> void:
	var inst := (load("res://assets/player/hands_v2/Fp hands.fbx") as PackedScene).instantiate()
	for sk in inst.find_children("*", "Skeleton3D", true, false):
		var names := []
		for b in sk.get_bone_count():
			names.append(sk.get_bone_name(b))
		print("[HANDS] bones ", names)
	for ap in inst.find_children("*", "AnimationPlayer", true, false):
		for name in ap.get_animation_list():
			var a: Animation = ap.get_animation(name)
			print("[HANDS] clip ", name, " length ", a.length, " tracks ", a.get_track_count())
	for mi in inst.find_children("*", "MeshInstance3D", true, false):
		print("[HANDS] mesh ", mi.name, " bounds ", mi.mesh.get_aabb(), " skin ", mi.skin != null)
	inst.free()
	quit()
