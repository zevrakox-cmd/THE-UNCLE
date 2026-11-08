extends Node

func _ready() -> void:
	var fbx_scene: PackedScene = load("res://assets/environment/house/Models/House.fbx")
	var root = fbx_scene.instantiate()
	var mi = root.find_child("Home_016", true, false) as MeshInstance3D
	var out: Array[String] = []
	if mi:
		out.append("Found Home_016:")
		out.append("  Transform: %s" % str(mi.transform))
		out.append("  Visible: %s" % str(mi.visible))
		if mi.mesh:
			out.append("  Mesh: %s" % str(mi.mesh))
			out.append("  AABB: %s" % str(mi.mesh.get_aabb()))
			out.append("  Surface count: %d" % mi.mesh.get_surface_count())
			for s in range(mi.mesh.get_surface_count()):
				out.append("  Surface %d mat: %s" % [s, str(mi.mesh.surface_get_material(s))])
	else:
		out.append("Home_016 not found!")
	
	# Also find all Home_0XX meshes near X=2.5, Z=-1.2
	for child in root.get_children():
		if child is MeshInstance3D and child.name.begins_with("Home_"):
			var a = child.mesh.get_aabb() if child.mesh else AABB()
			if abs(child.position.x - 2.5) < 3.0 or abs(a.position.z) < 5.0:
				out.append("Near door mesh: %s pos=%s aabb=%s" % [child.name, str(child.position), str(a)])

	var fa = FileAccess.open("res://debug_tools/home_016_info.txt", FileAccess.WRITE)
	if fa:
		fa.store_string("\n".join(out))
		fa.close()
	get_tree().quit(0)
