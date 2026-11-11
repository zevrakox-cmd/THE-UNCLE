extends SceneTree
func _init() -> void:
	for path in ["res://assets/characters/police/Character_17_Police.fbx", "res://assets/characters/aarav/Character_12.fbx"]:
		var n: Node3D = (load(path) as PackedScene).instantiate()
		root.add_child(n)
		var sk: Skeleton3D = n.find_children("*", "Skeleton3D", true, false)[0]
		var mi: MeshInstance3D = n.find_children("*", "MeshInstance3D", true, false)[0]
		var hi := sk.find_bone("mixamorig_Head")
		var hrest: Transform3D = sk.get_bone_global_rest(hi)
		var head_pos: Vector3 = hrest.origin
		var arr := mi.mesh.surface_get_arrays(0)
		var verts: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
		var bones: PackedInt32Array = arr[Mesh.ARRAY_BONES]
		var weights: PackedFloat32Array = arr[Mesh.ARRAY_WEIGHTS]
		var per := bones.size() / verts.size()
		var pts := []
		for i in verts.size():
			var best := -1; var bw := 0.0
			for k in per:
				if weights[i * per + k] > bw: bw = weights[i * per + k]; best = bones[i * per + k]
			if best == hi or best == sk.find_bone("mixamorig_HeadTop_End") or best == sk.find_bone("mixamorig_Neck"):
				pts.append(verts[i] - head_pos)
		var maxx := -9.0; var nose: Vector3
		var miny := 9.0; var maxy := -9.0
		for p in pts:
			if p.x > maxx: maxx = p.x; nose = p
			miny = minf(miny, p.y); maxy = maxf(maxy, p.y)
		print(path.get_file(), " head_rest=", head_pos, " nverts=", pts.size(), " nose(rel head)=", nose, " y range ", miny, " ", maxy)
		# front-facing vertices (x > 0.05): print by y bands
		var bands := {}
		for p in pts:
			if p.x > 0.04:
				var by := snappedf(p.y, 0.02)
				if not bands.has(by): bands[by] = []
				bands[by].append(p.x)
		var keys := bands.keys(); keys.sort()
		for k in keys:
			var xs: Array = bands[k]; xs.sort()
			print("  y=%.2f n=%d xmax=%.3f xmin=%.3f" % [k, xs.size(), xs[-1], xs[0]])
	quit()
