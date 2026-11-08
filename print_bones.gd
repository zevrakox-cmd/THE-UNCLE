@tool
extends SceneTree

func _init():
	var scene = load("res://assets/player/arms/arms_rig.glb")
	if scene:
		var root = scene.instantiate()
		var skel = root.find_child("Skeleton3D", true, false) as Skeleton3D
		if skel:
			print("SKELETON BONES (", skel.get_bone_count(), "):")
			for i in skel.get_bone_count():
				print("  ", i, ": ", skel.get_bone_name(i))
	quit(0)
