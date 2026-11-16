extends RefCounted
## Original UVs and skinning are retained. Overrides are per-instance, so
## normal Nadeem, transformed Nadeem and Arham never recolour one another.
static func apply(root: Node, texture_path: String) -> void:
	if "Uncle_Nadeem" in texture_path:
		for rig: Node in root.find_children("*", "Skeleton3D", true, false):
			preload("res://scripts/characters/uncle_posture.gd").install(rig as Skeleton3D)
	if not ResourceLoader.exists(texture_path):
		return
	var texture := load(texture_path) as Texture2D
	for node in root.find_children("*", "MeshInstance3D", true, false):
		var mi := node as MeshInstance3D
		if mi.mesh == null or mi.skin == null:
			continue
		for surface in mi.mesh.get_surface_count():
			var original := mi.get_active_material(surface)
			if original is StandardMaterial3D:
				var material := original.duplicate() as StandardMaterial3D
				material.albedo_texture = texture
				material.albedo_color = Color.WHITE
				material.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST_WITH_MIPMAPS
				material.roughness = 0.9
				mi.set_surface_override_material(surface, material)
			elif original is ShaderMaterial:
				# the PS1 look had already converted this surface: swap the texture in its shader instead (16 Nov: the
				# monster skin silently did nothing on converted rigs, so the catch scare showed the normal Chachu)
				var shader_mat := original.duplicate() as ShaderMaterial
				var set_any := false
				for param: String in ["albedo_tex", "albedo_tex_smooth", "albedo_texture"]:
					if shader_mat.get_shader_parameter(param) != null or param == "albedo_tex":
						shader_mat.set_shader_parameter(param, texture)
						set_any = true
				if set_any:
					shader_mat.set_shader_parameter("has_albedo_tex", true)
					shader_mat.set_shader_parameter("albedo_color", Color.WHITE)
					mi.set_surface_override_material(surface, shader_mat)
