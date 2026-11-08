extends SceneTree

func _initialize() -> void:
	var res: PackedScene = load("res://assets/animations/guest_idle.glb")
	var inst = res.instantiate()
	root.add_child(inst)
	
	var mi: MeshInstance3D = inst.find_child("Character_01", true, false)
	var mat: StandardMaterial3D = mi.mesh.surface_get_material(0)
	
	var f = FileAccess.open("G:/Games For Playstore/the-uncle/debug_tools/mat_debug.txt", FileAccess.WRITE)
	f.store_line("Material: %s" % str(mat))
	if mat:
		f.store_line("albedo_color: %s" % str(mat.albedo_color))
		f.store_line("albedo_texture: %s" % str(mat.albedo_texture))
		f.store_line("transparency: %d" % mat.transparency)
		f.store_line("shading_mode: %d" % mat.shading_mode)
		f.store_line("cull_mode: %d" % mat.cull_mode)
	f.close()
	quit(0)
