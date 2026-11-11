extends SceneTree

func _init() -> void:
	var scene: PackedScene = load("res://assets/animations/guest_idle.glb")
	var uncle: Node3D = scene.instantiate()
	root.add_child(uncle)
	uncle.position = Vector3(2.04, 0.678, -2.4)
	
	for c in uncle.find_children("*", "VisualInstance3D", true, false):
		if c is MeshInstance3D:
			var aabb = c.get_aabb()
			print("Mesh: ", c.name, " local aabb: ", aabb)
			print("  global aabb min: ", c.to_global(aabb.position))
			print("  global aabb max: ", c.to_global(aabb.end))
			
	var sk: Skeleton3D = uncle.find_children("*", "Skeleton3D", true, false)[0]
	if sk:
		var foot_l = sk.find_bone("mixamorig_LeftFoot")
		var foot_r = sk.find_bone("mixamorig_RightFoot")
		var hips = sk.find_bone("mixamorig_Hips")
		var head = sk.find_bone("mixamorig_Head")
		print("Hips bone rest origin: ", sk.get_bone_rest(hips).origin)
		print("Foot bone rest origin: ", sk.get_bone_rest(foot_l).origin)
		print("Head bone rest origin: ", sk.get_bone_rest(head).origin)
		
	quit(0)
