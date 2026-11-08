extends SceneTree

func _init() -> void:
	var arms_scene = load("res://assets/player/arms/arms_rig.glb") as PackedScene
	var arms = arms_scene.instantiate()
	var mi: MeshInstance3D = arms.find_child("ArmsMesh", true, false)
	print("ArmsMesh:")
	print("  Mesh: ", mi.mesh)
	print("  Surface count: ", mi.mesh.get_surface_count())
	for i in range(mi.mesh.get_surface_count()):
		var mat = mi.get_surface_override_material(i)
		if not mat:
			mat = mi.mesh.surface_get_material(i)
		print("  Surface ", i, " material: ", mat)
		if mat is StandardMaterial3D:
			print("    albedo_texture: ", mat.albedo_texture)
			print("    albedo_color: ", mat.albedo_color)
	quit(0)
