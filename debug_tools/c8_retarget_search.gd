extends SceneTree
func _rots() -> Array:
	var out := []
	var axes := [Vector3.RIGHT, Vector3.UP, Vector3.BACK]
	for ax in axes:
		for k in 4:
			out.append(Basis(ax, k * PI * 0.5))
	for a in axes:
		for b in axes:
			for i in range(1, 4):
				for j in range(1, 4):
					out.append(Basis(a, i * PI * 0.5) * Basis(b, j * PI * 0.5))
	return out
func _init() -> void:
	var police: Node3D = (load("res://assets/characters/police/Character_17_Police.fbx") as PackedScene).instantiate()
	root.add_child(police)
	var ap: AnimationPlayer = police.find_children("*", "AnimationPlayer", true, false)[0]
	var sk: Skeleton3D = police.find_children("*", "Skeleton3D", true, false)[0]
	var src: Node = (load("res://assets/animations/guest_walk.glb") as PackedScene).instantiate()
	var sap: AnimationPlayer = src.find_children("*", "AnimationPlayer", true, false)[0]
	var base: Animation = sap.get_animation(sap.get_animation_list()[0])
	var hips_rot_track := -1
	var hips_pos_track := -1
	for t in base.get_track_count():
		var p := String(base.track_get_path(t))
		if p.ends_with("mixamorig_Hips"):
			if base.track_get_type(t) == Animation.TYPE_ROTATION_3D: hips_rot_track = t
			if base.track_get_type(t) == Animation.TYPE_POSITION_3D: hips_pos_track = t
	print("hips tracks ", hips_rot_track, " ", hips_pos_track, " types ", base.track_get_type(0), base.track_get_type(1))
	print("hips rot k0 ", base.track_get_key_value(hips_rot_track, 0), " pos k0 ", base.track_get_key_value(hips_pos_track, 0) if hips_pos_track >= 0 else "none")
	var cands := _rots()
	var hb := sk.find_bone("mixamorig_Hips")
	var hd := sk.find_bone("mixamorig_Head")
	var best := -1.0
	var bi := -1
	for ci in cands.size():
		var C: Basis = cands[ci]
		var a: Animation = base.duplicate()
		for t in a.get_track_count():
			a.track_set_path(t, NodePath(String(a.track_get_path(t)).replace("Armature/Skeleton3D", "Skeleton3D")))
		if hips_rot_track >= 0:
			for k in a.track_get_key_count(hips_rot_track):
				var q: Quaternion = a.track_get_key_value(hips_rot_track, k)
				a.track_set_key_value(hips_rot_track, k, (C * Basis(q)).get_rotation_quaternion())
		if hips_pos_track >= 0:
			for k in a.track_get_key_count(hips_pos_track):
				a.track_set_key_value(hips_pos_track, k, C * (a.track_get_key_value(hips_pos_track, k) as Vector3))
		var lib := ap.get_animation_library("")
		if lib.has_animation("t"): lib.remove_animation("t")
		lib.add_animation("t", a)
		ap.play("t")
		ap.seek(0.3, true)
		ap.advance(0.0)
		var hp: Vector3 = sk.get_bone_global_pose(hb).origin
		var hdp: Vector3 = sk.get_bone_global_pose(hd).origin
		var up := hdp - hp
		var score := up.normalized().dot(Vector3.UP) - absf(hp.y - 1.0) * 0.3
		if score > best:
			best = score; bi = ci
			print("cand ", ci, " score ", score, " hips ", hp, " head ", hdp)
	print("BEST ", bi, " C=", cands[bi])
	quit()
