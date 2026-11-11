extends RefCounted
## GraphicsSettings: every option on the Display tab is real and persisted (user://video.cfg).
##   window mode / resolution / vsync          -> DisplayServer
##   shadow quality                            -> shadow atlas sizes + soft-shadow filter + every Light3D's shadow flag
##   anti-aliasing                             -> root viewport MSAA 3D / FXAA
##   texture filtering                         -> anisotropic filtering level
##   render scale                              -> 3D render scale (multiplied by the PSX look's own low-res factor)
##   quality preset                            -> sets the four above at once ("Custom" once any is changed by hand)
##   brightness / scanlines / vignette         -> A11y values, applied here to the Environment and the PSX post effect
## Call GraphicsSettings.apply_all(tree) at startup and after any change; apply_lights(tree) after a scene loads.

const CFG := "user://video.cfg"
const RESOLUTIONS: Array[Vector2i] = [Vector2i(1280, 720), Vector2i(1600, 900), Vector2i(1920, 1080), Vector2i(2560, 1440)]
const WINDOW_MODES := ["Windowed", "Fullscreen", "Borderless"]
const PRESETS := ["Low", "Medium", "High", "Ultra", "Custom"]
const SHADOWS := ["Off", "Low", "High"]
const AA := ["Off", "MSAA 2x", "MSAA 4x"]
const TEXTURES := ["Standard", "Filtered 4x", "Filtered 16x"]
const SCALES := [50, 60, 70, 80, 90, 100]
const PRESET_VALUES := {
	0: {"shadows": 1, "aa": 0, "tex": 0, "scale": 3},
	1: {"shadows": 1, "aa": 0, "tex": 1, "scale": 5},
	2: {"shadows": 2, "aa": 1, "tex": 1, "scale": 5},
	3: {"shadows": 2, "aa": 2, "tex": 2, "scale": 5},
}

static var d: Dictionary = {}


static func _defaults() -> Dictionary:
	return {"window_mode": 0, "resolution": 0, "vsync": true, "preset": 2, "shadows": 2, "aa": 1, "aa_schema": 2, "tex": 1, "scale": 5}


static func load_cfg() -> Dictionary:
	if not d.is_empty():
		return d
	d = _defaults()
	var cf := ConfigFile.new()
	if cf.load(CFG) == OK:
		for k in d.keys():
			d[k] = cf.get_value("video", k, d[k])
		if int(cf.get_value("video", "aa_schema", 1)) < 2:
			d["aa"] = [0, 0, 1, 2][clampi(int(cf.get_value("video", "aa", 2)), 0, 3)]
			d["aa_schema"] = 2
		# older builds stored a bool "fullscreen"
		if cf.has_section_key("video", "fullscreen") and not cf.has_section_key("video", "window_mode"):
			d["window_mode"] = 1 if bool(cf.get_value("video", "fullscreen", false)) else 0
	return d


static func save_cfg() -> void:
	var cf := ConfigFile.new()
	for k in d.keys():
		cf.set_value("video", k, d[k])
	cf.set_value("video", "fullscreen", int(d["window_mode"]) == 1)   # kept for the legacy reader
	cf.save(CFG)


## Set one option; detail options flip the preset to Custom, the preset option applies its bundle.
static func set_option(key: String, value: Variant, tree: SceneTree) -> void:
	load_cfg()
	if key == "preset":
		d["preset"] = int(value)
		if PRESET_VALUES.has(int(value)):
			for k in PRESET_VALUES[int(value)].keys():
				d[k] = PRESET_VALUES[int(value)][k]
	else:
		d[key] = value
		if key in ["shadows", "aa", "tex", "scale"]:
			d["preset"] = 4
	save_cfg()
	apply_all(tree)


static func render_scale() -> float:
	load_cfg()
	return float(SCALES[clampi(int(d["scale"]), 0, SCALES.size() - 1)]) / 100.0

static func reset_to_defaults(tree: SceneTree) -> void:
	d = _defaults()
	save_cfg()
	apply_all(tree)


static func apply_all(tree: SceneTree) -> void:
	load_cfg()
	_apply_window()
	if tree == null:
		return
	var vp := tree.root
	vp.msaa_3d = [Viewport.MSAA_DISABLED, Viewport.MSAA_2X, Viewport.MSAA_4X][clampi(int(d["aa"]), 0, 2)]
	vp.screen_space_aa = Viewport.SCREEN_SPACE_AA_DISABLED
	vp.anisotropic_filtering_level = [Viewport.ANISOTROPY_DISABLED, Viewport.ANISOTROPY_4X, Viewport.ANISOTROPY_16X][clampi(int(d["tex"]), 0, 2)]
	var sh := int(d["shadows"])
	vp.positional_shadow_atlas_size = [1024, 2048, 4096][clampi(sh, 0, 2)]
	RenderingServer.directional_shadow_atlas_set_size([1024, 2048, 4096][clampi(sh, 0, 2)], true)
	RenderingServer.directional_soft_shadow_filter_set_quality(RenderingServer.SHADOW_QUALITY_SOFT_LOW if sh < 2 else RenderingServer.SHADOW_QUALITY_SOFT_HIGH)
	RenderingServer.positional_soft_shadow_filter_set_quality(RenderingServer.SHADOW_QUALITY_SOFT_LOW if sh < 2 else RenderingServer.SHADOW_QUALITY_SOFT_HIGH)
	apply_lights(tree)
	apply_texture_filter(tree)
	apply_scale(tree)
	apply_display_look(tree)


static func apply_scale(tree: SceneTree) -> void:
	load_cfg()
	var psx := true
	var a := tree.root.get_node_or_null("A11y")
	if a != null and a.get("psx_effects_enabled") != null:
		psx = bool(a.get("psx_effects_enabled"))
	# PSX: render the 3D view at low resolution and upscale with NEAREST (Godot 4.7) so pixels stay crisp blocks,
	# while the UI stays full resolution. Off: native resolution, bilinear.
	tree.root.scaling_3d_mode = Viewport.SCALING_3D_MODE_NEAREST if psx else Viewport.SCALING_3D_MODE_BILINEAR
	tree.root.scaling_3d_scale = (0.5 if psx else 1.0) * render_scale()

static func apply_texture_filter(tree: SceneTree) -> void:
	# Anisotropy only works when the material enables anisotropic mipmaps.
	# Retain nearest texels so selecting 4x/16x does not blur PSX character art.
	var filtered := int(d.get("tex", 0)) > 0
	var mode := BaseMaterial3D.TEXTURE_FILTER_NEAREST_WITH_MIPMAPS_ANISOTROPIC if filtered else BaseMaterial3D.TEXTURE_FILTER_NEAREST_WITH_MIPMAPS
	var seen := {}
	for node in tree.root.find_children("*", "GeometryInstance3D", true, false):
		var geometry := node as GeometryInstance3D
		var materials: Array[Material] = [geometry.material_override]
		var mesh: Mesh = null
		if geometry is MeshInstance3D:
			mesh = geometry.mesh
			if mesh != null:
				for surface in mesh.get_surface_count(): materials.append(geometry.get_surface_override_material(surface))
		elif geometry is MultiMeshInstance3D and geometry.multimesh != null:
			mesh = geometry.multimesh.mesh
		if mesh != null:
			for surface in mesh.get_surface_count(): materials.append(mesh.surface_get_material(surface))
		for material in materials:
			if material is BaseMaterial3D and not seen.has(material.get_instance_id()):
				seen[material.get_instance_id()] = true
				material.texture_filter = mode


## Shadow quality "Off" switches every light's shadow off; the original flag is remembered so it can come back.
static func apply_lights(tree: SceneTree) -> void:
	load_cfg()
	var off := int(d["shadows"]) == 0
	for n in tree.root.find_children("*", "Light3D", true, false):
		var l := n as Light3D
		if not l.has_meta("gs_shadow_orig"):
			l.set_meta("gs_shadow_orig", l.shadow_enabled)
		l.shadow_enabled = false if off else bool(l.get_meta("gs_shadow_orig"))


## Brightness (Environment adjustment on every WorldEnvironment), scanlines and vignette (PSX post effect).
static func apply_display_look(tree: SceneTree) -> void:
	var a := tree.root.get_node_or_null("A11y")
	if a == null:
		return
	var br: float = float(a.get("brightness")) if a.get("brightness") != null else 1.0
	# Environment color adjustments are unavailable in GL Compatibility.
	# A canvas pass below the HUD keeps brightness functional with PSX on or off.
	var layer := tree.root.get_node_or_null("WorldBrightness") as CanvasLayer
	if layer == null and tree.has_meta("world_brightness_pending"):
		layer = tree.get_meta("world_brightness_pending") as CanvasLayer
	if layer == null:
		layer = CanvasLayer.new()
		layer.name = "WorldBrightness"
		layer.layer = -1
		var rect := ColorRect.new()
		rect.name = "Pass"
		rect.set_anchors_preset(Control.PRESET_FULL_RECT)
		rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var material := ShaderMaterial.new()
		var shader := Shader.new()
		shader.code = "shader_type canvas_item; uniform sampler2D screen_tex : hint_screen_texture, filter_linear; uniform float brightness = 1.0; void fragment() { vec4 c = texture(screen_tex, SCREEN_UV); COLOR = vec4(clamp(c.rgb * brightness, vec3(0.0), vec3(1.0)), c.a); }"
		material.shader = shader
		rect.material = material
		layer.add_child(rect)
		# May be called from a child scene's _ready while root is adding it.
		# Keep the pending instance so repeated calls do not create duplicate passes.
		tree.set_meta("world_brightness_pending", layer)
		layer.tree_entered.connect(func() -> void: tree.remove_meta("world_brightness_pending"), CONNECT_ONE_SHOT)
		tree.root.add_child.call_deferred(layer)
	layer.visible = absf(br - 1.0) > 0.01
	((layer.get_node("Pass") as ColorRect).material as ShaderMaterial).set_shader_parameter("brightness", br)
	for n in tree.root.find_children("*", "CanvasLayer", true, false):
		if n.has_method("set_dread_level") and "scanline_strength" in n:
			n.set("scanline_strength", float(a.get("scanline_intensity")) if a.get("scanline_intensity") != null else 0.0)
			n.set("vignette_strength", 0.38 if bool(a.get("vignette_enabled")) else 0.0)


static func _apply_window() -> void:
	if "qa-background" in OS.get_cmdline_user_args():
		return # respect CLI offscreen geometry throughout background captures
	var mode := int(d["window_mode"])
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_ENABLED if bool(d["vsync"]) else DisplayServer.VSYNC_DISABLED)
	match mode:
		1:
			DisplayServer.window_set_flag(DisplayServer.WINDOW_FLAG_BORDERLESS, false)
			DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_EXCLUSIVE_FULLSCREEN)
		2:
			DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
			DisplayServer.window_set_flag(DisplayServer.WINDOW_FLAG_BORDERLESS, true)
			DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN)
		_:
			DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
			DisplayServer.window_set_flag(DisplayServer.WINDOW_FLAG_BORDERLESS, false)
			var size: Vector2i = RESOLUTIONS[clampi(int(d["resolution"]), 0, RESOLUTIONS.size() - 1)]
			var screen := DisplayServer.screen_get_size()
			size = Vector2i(mini(size.x, screen.x), mini(size.y, screen.y - 40))
			DisplayServer.window_set_size(size)
			DisplayServer.window_set_position(DisplayServer.screen_get_position() + (screen - size) / 2)
