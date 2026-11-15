extends SceneTree
## Prints every mesh, surface, material name and texture of a model: godot --headless --path . -s tools/build/list_glb_surfaces.gd -- res://x.glb
func _init() -> void:
	var root := (load(OS.get_cmdline_user_args()[0]) as PackedScene).instantiate()
	for n in root.find_children("*", "MeshInstance3D", true, false):
		var mi := n as MeshInstance3D
		print("MESH ", mi.name, " aabb=", mi.get_aabb())
		for s in mi.mesh.get_surface_count():
			var m := mi.mesh.surface_get_material(s) as BaseMaterial3D
			print("  surf ", s, " mat=", m.resource_name if m else "-", " tex=", m.albedo_texture.get_size() if m and m.albedo_texture else "-")
	root.free()
	quit()
