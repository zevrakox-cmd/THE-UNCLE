extends SceneTree

func _init() -> void:
	var path := "res://assets/animations/guest_idle.glb"
	var inst = load(path).instantiate()
	root.add_child(inst)
	
	var ap = inst.find_children("*", "AnimationPlayer", true, false)[0] as AnimationPlayer
	var sk = inst.find_children("*", "Skeleton3D", true, false)[0] as Skeleton3D
	
	print("Animation list: ", ap.get_animation_list())
	ap.play("guest_idle")
	
	# Advance 0.5 seconds
	ap.seek(0.5, true)
	
	var hips = sk.find_bone("mixamorig_Hips")
	var foot = sk.find_bone("mixamorig_LeftFoot")
	var head = sk.find_bone("mixamorig_Head")
	
	print("Hips pose: ", sk.get_bone_pose(hips))
	print("Hips global pose: ", sk.get_bone_global_pose(hips))
	print("Foot global pose: ", sk.get_bone_global_pose(foot))
	print("Head global pose: ", sk.get_bone_global_pose(head))
	
	for c in inst.find_children("*", "MeshInstance3D", true, false):
		print("MeshInstance3D: ", c.name, " transform: ", c.transform)
		
	for c in inst.find_children("*", "Node3D", true, false):
		if c != inst:
			print("Child Node3D: ", c.name, " class: ", c.get_class(), " pos: ", c.position, " rot: ", c.rotation_degrees, " scale: ", c.scale)
	
	quit(0)
