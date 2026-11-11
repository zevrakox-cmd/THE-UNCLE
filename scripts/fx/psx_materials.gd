extends RefCounted
## PS1 world materials: converts StandardMaterial3D surfaces into the psx_* shaders (vertex wobble + affine warp,
## nearest texels, no specular) and back. Driven by PSXEffects (scripts/ui/psx_effects.gd) when the PSX look is on.
##
## Skipped on purpose: blended transparency (glass), triplanar materials (cellar boxes), ShaderMaterials (the ground
## hole, TV screens), Label3D / sprites / particles, and anything with meta "psx_disable" on itself or an ancestor.
##   PsxMaterials.apply_tree(get_tree().root)
##   PsxMaterials.revert_tree(get_tree().root)

const SHADERS := {
	"opaque": "res://assets/shaders/psx/psx_opaque.gdshader",
	"opaque_2s": "res://assets/shaders/psx/psx_opaque_2s.gdshader",
	"cutout": "res://assets/shaders/psx/psx_cutout.gdshader",
	"cutout_2s": "res://assets/shaders/psx/psx_cutout_2s.gdshader",
}
const META_ORIG := "psx_orig_mats"

static var _shader_cache: Dictionary = {}
static var _mat_cache: Dictionary = {}   # source material instance id -> ShaderMaterial (shared surfaces stay shared)


static func apply_tree(root: Node) -> int:
	var n := 0
	for g in root.find_children("*", "GeometryInstance3D", true, false):
		if apply_node(g):
			n += 1
	return n


static func revert_tree(root: Node) -> void:
	for g in root.find_children("*", "GeometryInstance3D", true, false):
		revert_node(g as GeometryInstance3D)


static func apply_node(obj) -> bool:
	# untyped on purpose: deferred calls may arrive after the node was freed
	if obj == null or not is_instance_valid(obj) or not (obj is GeometryInstance3D):
		return false
	var gi := obj as GeometryInstance3D
	if gi.has_meta(META_ORIG) or _excluded(gi):
		return false
	var mi := gi as MeshInstance3D
	var orig := {}
	if gi.material_override != null:
		var conv := _convert(gi.material_override)
		if conv != null:
			orig["override"] = gi.material_override
			gi.material_override = conv
	elif mi != null and mi.mesh != null:
		for s in mi.mesh.get_surface_count():
			var src := mi.get_surface_override_material(s)
			var from_override := src != null
			if src == null:
				src = mi.mesh.surface_get_material(s)
			var conv := _convert(src)
			if conv == null:
				continue
			orig[s] = src if from_override else null
			mi.set_surface_override_material(s, conv)
	if orig.is_empty():
		return false
	gi.set_meta(META_ORIG, orig)
	return true


static func revert_node(gi: GeometryInstance3D) -> void:
	if gi == null or not is_instance_valid(gi) or not gi.has_meta(META_ORIG):
		return
	var orig: Dictionary = gi.get_meta(META_ORIG)
	if orig.has("override"):
		gi.material_override = orig["override"]
	var mi := gi as MeshInstance3D
	if mi != null:
		for k in orig:
			if typeof(k) == TYPE_INT:
				mi.set_surface_override_material(k, orig[k])
	gi.remove_meta(META_ORIG)


static func _excluded(gi: GeometryInstance3D) -> bool:
	if gi is Label3D or gi is SpriteBase3D or gi is GPUParticles3D or gi is CPUParticles3D:
		return true
	var n: Node = gi
	while n != null:
		if n.has_meta("psx_disable"):
			return true
		n = n.get_parent()
	return false


static func _convert(src: Material) -> ShaderMaterial:
	var sm := src as StandardMaterial3D
	if sm == null:
		return null
	var key := sm.get_instance_id()
	if _mat_cache.has(key):
		var cached: ShaderMaterial = _mat_cache[key]
		if is_instance_valid(cached):
			return cached
	if sm.transparency == BaseMaterial3D.TRANSPARENCY_ALPHA or sm.transparency == BaseMaterial3D.TRANSPARENCY_ALPHA_DEPTH_PRE_PASS \
			or sm.transparency == BaseMaterial3D.TRANSPARENCY_ALPHA_HASH:
		return null   # glass / fades keep their own blending
	if sm.blend_mode != BaseMaterial3D.BLEND_MODE_MIX or sm.no_depth_test or sm.depth_draw_mode == BaseMaterial3D.DEPTH_DRAW_DISABLED:
		return null   # additive / multiply glows (headlight beams, light cones) would turn into solid opaque shapes
	if sm.uv1_triplanar or sm.shading_mode == BaseMaterial3D.SHADING_MODE_UNSHADED:
		return null   # triplanar boxes and self-lit (unshaded) surfaces such as road markings, screens and signs stay as they are
	var cut := sm.transparency == BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
	var two := sm.cull_mode == BaseMaterial3D.CULL_DISABLED
	var kind := ("cutout" if cut else "opaque") + ("_2s" if two else "")
	var m := ShaderMaterial.new()
	m.shader = _shader(kind)
	m.resource_name = sm.resource_name
	m.set_shader_parameter("albedo_color", sm.albedo_color)
	m.set_shader_parameter("has_albedo_tex", sm.albedo_texture != null)
	if sm.albedo_texture != null:
		m.set_shader_parameter("albedo_tex", sm.albedo_texture)
	m.set_shader_parameter("use_vertex_color", sm.vertex_color_use_as_albedo)
	m.set_shader_parameter("uv_scale", sm.uv1_scale)
	m.set_shader_parameter("uv_offset", sm.uv1_offset)
	m.set_shader_parameter("roughness_v", sm.roughness)
	if sm.emission_enabled:
		m.set_shader_parameter("emission_color", sm.emission)
		m.set_shader_parameter("emission_energy", sm.emission_energy_multiplier)
		m.set_shader_parameter("has_emission_tex", sm.emission_texture != null)
		if sm.emission_texture != null:
			m.set_shader_parameter("emission_tex", sm.emission_texture)
	if cut:
		m.set_shader_parameter("alpha_cut", sm.alpha_scissor_threshold)
	m.render_priority = sm.render_priority
	_mat_cache[key] = m
	return m


static func _shader(kind: String) -> Shader:
	if not _shader_cache.has(kind):
		_shader_cache[kind] = load(SHADERS[kind]) as Shader
	return _shader_cache[kind]
