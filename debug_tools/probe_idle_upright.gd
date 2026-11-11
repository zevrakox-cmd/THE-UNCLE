extends SceneTree

func _init():
	var scene: PackedScene = load("res://assets/animations/guest_idle.glb")
	var uncle = scene.instantiate()
	root.add_child(uncle)
	
	var ap: AnimationPlayer = uncle.find_child("AnimationPlayer", true, false)
	var sk: Skeleton3D = null
	for c in uncle.find_children("*", "Skeleton3D", true, false):
		sk = c
		break
		
	ap.play("guest_idle")
	# Advance 1 frame
	ap.advance(0.1)
	
	var b_hips = sk.find_bone("mixamorig_Hips")
	var b_head = sk.find_bone("mixamorig_Head")
	var b_foot = sk.find_bone("mixamorig_LeftFoot")
	
	print("--- WITH GUEST_IDLE PLAYING ---")
	print("Hips global pos: ", sk.get_bone_global_pose(b_hips).origin)
	print("Head global pos: ", sk.get_bone_global_pose(b_head).origin)
	print("Foot global pos: ", sk.get_bone_global_pose(b_foot).origin)
	quit(0)
