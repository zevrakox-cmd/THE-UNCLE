extends SceneTree

func _init():
	var fl = load("res://assets/player/flashlight/FlashLight_001.glb")
	var inst = fl.instantiate()
	var mi = inst.get_node("Flashlight001_002") as MeshInstance3D
	var arr = mi.mesh.surface_get_arrays(0)
	var verts: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
	var min_x = 999.0
	var max_x = -999.0
	var r_at_min = 0.0
	var r_at_max = 0.0
	for v in verts:
		if v.x < min_x: min_x = v.x
		if v.x > max_x: max_x = v.x
	for v in verts:
		var r = sqrt(v.y*v.y + v.z*v.z)
		if abs(v.x - min_x) < 0.02 and r > r_at_min: r_at_min = r
		if abs(v.x - max_x) < 0.02 and r > r_at_max: r_at_max = r
	print("min_x=", min_x, " radius_at_min=", r_at_min)
	print("max_x=", max_x, " radius_at_max=", r_at_max)
	if r_at_max > r_at_min:
		print("LENS IS AT +X! (Wide end)")
	else:
		print("LENS IS AT -X! (Wide end)")
	quit(0)
