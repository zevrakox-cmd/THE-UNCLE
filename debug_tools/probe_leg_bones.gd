extends SceneTree

func _init():
	var scene: PackedScene = load("res://assets/animations/guest_idle.glb")
	var uncle = scene.instantiate()
	root.add_child(uncle)
	
	var sk: Skeleton3D = null
	for c in uncle.find_children("*", "Skeleton3D", true, false):
		sk = c
		break
		
	print("--- SKELETON BONES FOR SEATING ---")
	var bones = [
		"mixamorig_Hips",
		"mixamorig_LeftUpLeg", "mixamorig_RightUpLeg",
		"mixamorig_LeftLeg", "mixamorig_RightLeg",
		"mixamorig_LeftFoot", "mixamorig_RightFoot",
		"mixamorig_Spine", "mixamorig_Spine1", "mixamorig_Spine2",
		"mixamorig_Neck", "mixamorig_Head",
		"mixamorig_LeftArm", "mixamorig_RightArm",
		"mixamorig_LeftForeArm", "mixamorig_RightForeArm"
	]
	for bname in bones:
		var idx = sk.find_bone(bname)
		if idx != -1:
			var rest = sk.get_bone_rest(idx)
			print("%s (idx %d): rest pos=%s rot_euler_deg=%s" % [
				bname, idx, rest.origin, rest.basis.get_euler() * (180.0 / PI)
			])
			
	quit(0)
