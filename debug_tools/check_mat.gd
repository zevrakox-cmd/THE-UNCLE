extends SceneTree
func _initialize():
	var h = load('res://scenes/environment/house.tscn').instantiate()
	root.add_child(h)
	await process_frame
	var uncle = h.find_child('UncleRaviActor', true, false)
	var mi = uncle.find_child('Character_01', true, false) as MeshInstance3D
	var f = FileAccess.open('G:/Games For Playstore/the-uncle/debug_tools/uncle_mat.txt', FileAccess.WRITE)
	if mi:
		f.store_line('mesh: ' + str(mi.mesh))
		f.store_line('skin: ' + str(mi.skin))
		f.store_line('skeleton: ' + str(mi.skeleton))
		f.store_line('material_override: ' + str(mi.material_override))
		for s in range(mi.mesh.get_surface_count()):
			var mat = mi.get_surface_override_material(s)
			if mat == null: mat = mi.mesh.surface_get_material(s)
			f.store_line('surf ' + str(s) + ' mat: ' + str(mat))
			if mat is StandardMaterial3D:
				f.store_line('  albedo: ' + str(mat.albedo_color) + ' tex=' + str(mat.albedo_texture != null))
				f.store_line('  transp: ' + str(mat.transparency))
	f.close()
	quit(0)
