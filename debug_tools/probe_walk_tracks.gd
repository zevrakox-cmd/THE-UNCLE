extends SceneTree

func _init():
	var scene: PackedScene = load("res://assets/animations/guest_walk.glb")
	var uncle = scene.instantiate()
	root.add_child(uncle)
	
	var ap: AnimationPlayer = uncle.find_child("AnimationPlayer", true, false)
	var sk: Skeleton3D = uncle.find_child("GeneralSkeleton", true, false)
	if sk == null:
		sk = uncle.find_child("Skeleton3D", true, false)
	if sk == null:
		for c in uncle.find_children("*", "Skeleton3D", true, false):
			sk = c
			break
			
	print("Skeleton: ", sk.name if sk else "NULL")
	var b_hips = sk.find_bone("mixamorig_Hips") if sk else -1
	print("Hips bone index: ", b_hips)
	if sk and b_hips != -1:
		print("Rest Hips pos: ", sk.get_bone_rest(b_hips).origin)
		
	if ap and ap.has_animation("guest_walk"):
		var a = ap.get_animation("guest_walk")
		print("guest_walk track count: ", a.get_track_count())
		for t in range(a.get_track_count()):
			if a.track_get_type(t) == Animation.TYPE_POSITION_3D:
				print("Pos track: ", a.track_get_path(t), " keys: ", a.track_get_key_count(t))
				if a.track_get_key_count(t) > 0:
					print("  key 0: ", a.track_get_key_value(t, 0))
					
	quit(0)
