extends SceneTree
func _init() -> void:
	var ps: PackedScene = load("res://assets/characters/police/Character_17_Police.fbx")
	var n := ps.instantiate()
	root.add_child(n)
	var sk: Skeleton3D = n.find_children("*", "Skeleton3D", true, false)[0]
	print("POLICE skeleton path: ", n.get_path_to(sk), " root xform: ", n.transform, " hips pos ", sk.global_transform * sk.get_bone_global_pose(0).origin, " head ", sk.global_transform * sk.get_bone_global_pose(sk.find_bone("mixamorig_Head")).origin)
	var ap: AnimationPlayer = n.find_children("*", "AnimationPlayer", true, false)[0]
	print("POLICE ap root ", ap.root_node, " path ", n.get_path_to(ap))
	var a := ap.get_animation("mixamo_com")
	print("POLICE anim len ", a.length, " tracks ", a.get_track_count(), " t0=", a.track_get_path(0), " t1=", a.track_get_path(1))
	var g: PackedScene = load("res://assets/animations/guest_idle.glb")
	var gi := g.instantiate()
	root.add_child(gi)
	var gsk: Skeleton3D = gi.find_children("*", "Skeleton3D", true, false)[0]
	print("GUEST skeleton path: ", gi.get_path_to(gsk), " root xform ", gi.transform, " head ", gsk.global_transform * gsk.get_bone_global_pose(gsk.find_bone("mixamorig_Head")).origin)
	var gap: AnimationPlayer = gi.find_children("*", "AnimationPlayer", true, false)[0]
	var ga := gap.get_animation("guest_idle")
	print("GUEST anim len ", ga.length, " tracks ", ga.get_track_count(), " t0=", ga.track_get_path(0), " ap path ", gi.get_path_to(gap))
	var m := n.find_children("*", "MeshInstance3D", true, false)[0] as MeshInstance3D
	print("POLICE mesh parent ", m.get_parent().name, " xf ", m.global_transform)
	var gm := gi.find_children("*", "MeshInstance3D", true, false)[0] as MeshInstance3D
	print("GUEST mesh xf ", gm.global_transform)
	quit()
