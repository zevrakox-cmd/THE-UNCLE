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
const PBR_SURFACES := [
	{"keys": ["asphalt", "road", "carretera", "paving", "driveway"], "n": "res://assets/textures/pbr/asphalt_normal.png", "r": "res://assets/textures/pbr/asphalt_roughness.png", "scale": 0.65, "outdoor": 1.0},
	{"keys": ["acera", "banqueta", "patio", "pisina", "sidewalk", "curb"], "n": "res://assets/textures/pbr/tile_normal.png", "r": "res://assets/textures/pbr/tile_roughness.png", "scale": 0.55, "outdoor": 1.0},
	{"keys": ["tile", "marble", "piso_cocina", "piso_piscina", "piso2", "azulejo"], "n": "res://assets/textures/pbr/tile_normal.png", "r": "res://assets/textures/pbr/tile_roughness.png", "scale": 0.55, "outdoor": 0.0},
	{"keys": ["wood", "plank", "madera", "piso"], "n": "res://assets/textures/pbr/wood_normal.png", "r": "res://assets/textures/pbr/wood_roughness.png", "scale": 0.55, "outdoor": 0.0},
	{"keys": ["brick", "plaster", "muro", "wall", "concrete", "archwallpaper", "ceiling", "casa", "stucco"], "n": "res://assets/textures/pbr/plaster_normal.png", "r": "res://assets/textures/pbr/plaster_roughness.png", "scale": 0.50, "outdoor": 0.0},
]
const META_ORIG := "psx_orig_mats"

static var pbr_enabled: bool = false
static var _shader_cache: Dictionary = {}
static var _mat_cache: Dictionary = {}   # "id|snap" -> ShaderMaterial (shared surfaces stay shared)
static var _tex_cache: Dictionary = {}


static func set_pbr_enabled(on: bool) -> void:
	pbr_enabled = on
	var val := 1.0 if on else 0.0
	for m in _mat_cache.values():
		if is_instance_valid(m) and m is ShaderMaterial:
			(m as ShaderMaterial).set_shader_parameter("pbr_enabled", val)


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
	var snap_off := false
	if gi.has_meta(META_ORIG):
		return false
	if _excluded(gi):
		if _allow_flat_ground_pbr(gi):
			snap_off = true
		else:
			return false
	var mi := gi as MeshInstance3D
	# small props (a telephone, cups, a clock, books): the vertex snap made them visibly slide as the view moved -
	# they keep the PS1 material but not the snap. Walls, floors and furniture keep the full retro wobble.
	if not snap_off and mi != null and mi.mesh != null:
		var sz := mi.mesh.get_aabb().size * mi.global_basis.get_scale()
		if maxf(sz.x, maxf(sz.y, sz.z)) < 0.9:
			snap_off = true
	var orig := {}
	if gi.material_override != null:
		var conv := _convert(gi.material_override, snap_off)
		if conv != null:
			orig["override"] = gi.material_override
			gi.material_override = conv
	elif mi != null and mi.mesh != null:
		for s in mi.mesh.get_surface_count():
			var src := mi.get_surface_override_material(s)
			var from_override := src != null
			if src == null:
				src = mi.mesh.surface_get_material(s)
			var conv := _convert(src, snap_off)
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


static func _allow_flat_ground_pbr(gi: GeometryInstance3D) -> bool:
	if gi is Label3D or gi is SpriteBase3D or gi is GPUParticles3D or gi is CPUParticles3D:
		return false
	if not gi.has_meta("psx_disable"):
		return false
	var mi := gi as MeshInstance3D
	if mi == null or mi.mesh == null:
		return false
	var nm := String(mi.name).to_lower()
	for k in ["asphalt", "road", "carretera", "ground", "terreno", "street", "patio"]:
		if nm.contains(k):
			return true
	for s in mi.mesh.get_surface_count():
		var mat := mi.get_active_material(s)
		if mat is StandardMaterial3D:
			var sm := mat as StandardMaterial3D
			var tp := sm.albedo_texture.resource_path.to_lower() if sm.albedo_texture != null else ""
			var mn := sm.resource_name.to_lower()
			for k in ["asphalt", "road", "carretera", "acera", "banqueta", "patio"]:
				if tp.contains(k) or mn.contains(k):
					return true
	return false


static func _excluded(gi: GeometryInstance3D) -> bool:
	if gi is Label3D or gi is SpriteBase3D or gi is GPUParticles3D or gi is CPUParticles3D:
		return true
	var n: Node = gi
	while n != null:
		if n.has_meta("psx_disable"):
			return true
		n = n.get_parent()
	return false


static func _load_tex(path: String) -> Texture2D:
	if path == "":
		return null
	if _tex_cache.has(path):
		return _tex_cache[path] as Texture2D
	var tex: Texture2D = null
	if ResourceLoader.exists(path):
		tex = load(path) as Texture2D
	elif FileAccess.file_exists(path):
		var img := Image.load_from_file(ProjectSettings.globalize_path(path))
		if img != null:
			img.generate_mipmaps()
			tex = ImageTexture.create_from_image(img)
	_tex_cache[path] = tex
	return tex


static func _bind_pbr(m: ShaderMaterial, sm: StandardMaterial3D) -> void:
	var raw_path := sm.albedo_texture.resource_path if sm.albedo_texture != null else ""
	var lp := raw_path.to_lower()
	var ln := sm.resource_name.to_lower()
	if lp.contains("character") or lp.contains("face") or lp.contains("arms") or lp.contains("glove") or lp.contains("phone_wallpaper"):
		return
	var r_tex: Texture2D = sm.roughness_texture
	if r_tex == null and "_albedo." in raw_path:
		var cand := raw_path.replace("_albedo.", "_roughness.")
		if ResourceLoader.exists(cand):
			r_tex = _load_tex(cand)
	var n_tex: Texture2D = sm.normal_texture
	var n_scale: float = sm.normal_scale if n_tex != null else 0.55
	var outdoor := 0.0
	for entry in PBR_SURFACES:
		var matched := false
		for k in (entry["keys"] as Array):
			if lp.contains(k) or ln.contains(k):
				matched = true
				break
		if matched:
			if n_tex == null:
				n_tex = _load_tex(String(entry["n"]))
				n_scale = float(entry["scale"])
			if r_tex == null:
				r_tex = _load_tex(String(entry["r"]))
			outdoor = float(entry["outdoor"])
			break
	if r_tex != null:
		m.set_shader_parameter("roughness_tex", r_tex)
		m.set_shader_parameter("has_roughness_tex", true)
	if n_tex != null:
		m.set_shader_parameter("normal_tex", n_tex)
		m.set_shader_parameter("has_normal_tex", true)
		m.set_shader_parameter("normal_scale", n_scale)
	m.set_shader_parameter("is_outdoor_ground", outdoor)


static func _convert(src: Material, snap_off: bool = false) -> ShaderMaterial:
	var sm := src as StandardMaterial3D
	if sm == null:
		return null
	var key := "%d|%d" % [sm.get_instance_id(), 0 if snap_off else 1]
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
		m.set_shader_parameter("albedo_tex_smooth", sm.albedo_texture)
	m.set_shader_parameter("use_vertex_color", sm.vertex_color_use_as_albedo)
	m.set_shader_parameter("uv_scale", sm.uv1_scale)
	m.set_shader_parameter("uv_offset", sm.uv1_offset)
	m.set_shader_parameter("roughness_v", sm.roughness)
	m.set_shader_parameter("psx_factor", 0.0 if snap_off else 1.0)
	m.set_shader_parameter("pbr_enabled", 1.0 if pbr_enabled else 0.0)
	_bind_pbr(m, sm)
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
