@tool
extends SceneTree

func _init() -> void:
	for f in ["guest_idle.glb", "guest_walk.glb", "guest_grab.glb", "guest_chase.glb"]:
		var path = "res://assets/animations/" + f
		var s: PackedScene = load(path)
		var inst = s.instantiate()
		var anims = []
		for a in inst.find_children("*", "AnimationPlayer", true, false):
			anims = a.get_animation_list()
		var bone_count = 0
		for sk in inst.find_children("*", "Skeleton3D", true, false):
			bone_count = sk.get_bone_count()
		print(f, " -> bones:", bone_count, " anims:", anims)
	quit(0)
