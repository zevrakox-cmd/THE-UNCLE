extends SceneTree
## Lists every texture path used by the materials of a scene whose case differs from the file on disk
## (works on Windows, breaks on Android). Usage: godot --headless --path . -s tools/build/list_tex_case.gd -- res://scene
func _init() -> void:
	var path: String = OS.get_cmdline_user_args()[0]
	var root := (load(path) as PackedScene).instantiate()
	var seen := {}
	for n in root.find_children("*", "MeshInstance3D", true, false):
		var mi := n as MeshInstance3D
		if mi.mesh == null:
			continue
		for s in mi.mesh.get_surface_count():
			var m := mi.mesh.surface_get_material(s) as BaseMaterial3D
			if m == null:
				continue
			for t in [m.albedo_texture, m.normal_texture, m.roughness_texture, m.metallic_texture, m.emission_texture]:
				var tex := t as Texture2D
				if tex != null and not seen.has(tex.resource_path):
					seen[tex.resource_path] = true
					print("TEX ", tex.resource_path)
	root.free()
	quit()
