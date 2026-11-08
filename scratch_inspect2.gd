extends SceneTree

func _init() -> void:
	var fl = load("res://assets/player/flashlight/FlashLight_001.glb") as PackedScene
	var inst = fl.instantiate()
	var mi: MeshInstance3D = inst.find_child("Flashlight001_002", true, false)
	var mesh = mi.mesh
	var mdt = MeshDataTool.new()
	mdt.create_from_surface(mesh, 0)
	var min_x = 999.0
	var max_x = -999.0
	var min_x_r = 0.0
	var max_x_r = 0.0
	for i in range(mdt.get_vertex_count()):
		var v = mdt.get_vertex(i)
		var r = sqrt(v.y * v.y + v.z * v.z)
		if v.x < min_x:
			min_x = v.x
			min_x_r = r
		if v.x > max_x:
			max_x = v.x
			max_x_r = r
	print("Flashlight along X: min_x=", min_x, " radius=", min_x_r, " | max_x=", max_x, " radius=", max_x_r)
	quit(0)
