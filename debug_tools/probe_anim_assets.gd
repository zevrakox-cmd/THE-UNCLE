@tool
extends SceneTree

func _init() -> void:
	print("--- Probing guest_uncle.glb ---")
	if ResourceLoader.exists("res://assets/models/enemy/guest_uncle.glb"):
		var s: PackedScene = load("res://assets/models/enemy/guest_uncle.glb")
		var inst = s.instantiate()
		for a in inst.find_children("*", "AnimationPlayer", true, false):
			print("guest_uncle AnimationPlayer anims: ", a.get_animation_list())
		for sk in inst.find_children("*", "Skeleton3D", true, false):
			print("guest_uncle Skeleton bones: ", sk.get_bone_count())

	print("--- Probing raw_animations ---")
	for anim_file in ["Breathing_Idle.fbx", "Reaching_Out.fbx", "Standard_Walk.fbx"]:
		var path = "res://assets/raw_animations/" + anim_file
		if ResourceLoader.exists(path):
			var s: PackedScene = load(path)
			var inst = s.instantiate()
			for a in inst.find_children("*", "AnimationPlayer", true, false):
				print(anim_file, " anims: ", a.get_animation_list())
			for sk in inst.find_children("*", "Skeleton3D", true, false):
				print(anim_file, " bones: ", sk.get_bone_count())
	quit(0)
