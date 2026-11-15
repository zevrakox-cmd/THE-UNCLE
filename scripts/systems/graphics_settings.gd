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
## PSX strength: Low keeps the full PS1 look (half-res 3D, hard vertex snap, warped textures); every step up keeps less of
## it, so High / Ultra are sharp and stable and only keep a hint of the style.
const PSX_LEVELS := ["Strong", "Medium", "Light", "Minimal"]
const PSX_RES_FACTOR := [0.5, 0.7, 0.85, 1.0]
const PSX_SNAP := [Vector2(640, 360), Vector2(960, 540), Vector2(1920, 1080), Vector2(3840, 2160)]
const PSX_AFFINE := [0.12, 0.05, 0.0, 0.0]
const PSX_POST := [1.0, 0.6, 0.3, 0.12]   # dither / grain / pixel grid of the post pass
const PRESET_VALUES := {
	0: {"shadows": 1, "aa": 0, "tex": 0, "scale": 3, "psx": 0},
	1: {"shadows": 1, "aa": 0, "tex": 1, "scale": 5, "psx": 1},
	2: {"shadows": 2, "aa": 1, "tex": 1, "scale": 5, "psx": 2},
	3: {"shadows": 2, "aa": 2, "tex": 2, "scale": 5, "psx": 3},
}

static var d: Dictionary = {}


static func _defaults() -> Dictionary:
	return {"window_mode": 0, "resolution": 0, "vsync": true, "preset": 2, "shadows": 2, "aa": 1, "aa_schema": 2, "tex": 1, "scale": 5, "psx": 2, "auto_tuned": false}


static func load_cfg() -> Dictionary:
	if not d.is_empty():
		return d
	d = _defaults()
	var cf := ConfigFile.new()
	var loaded := cf.load(CFG) == OK
	if is_mobile() and not (loaded and bool(cf.get_value("video", "auto_tuned", false))):
		# First start on a phone: pick the preset from the device itself (the player can still change it in Settings).
		var tier := phone_preset()
		d["preset"] = tier
		for k in PRESET_VALUES[tier].keys():
			d[k] = PRESET_VALUES[tier][k]
		d["auto_tuned"] = true
		print("[Graphics] auto-tuned for %s: %s" % [device_summary(), PRESETS[tier]])
		save_cfg()
		return d
	if loaded:
		for k in d.keys():
			d[k] = cf.get_value("video", k, d[k])
		if int(cf.get_value("video", "aa_schema", 1)) < 2:
			d["aa"] = [0, 0, 1, 2][clampi(int(cf.get_value("video", "aa", 2)), 0, 3)]
			d["aa_schema"] = 2
		# older builds stored a bool "fullscreen"
		if cf.has_section_key("video", "fullscreen") and not cf.has_section_key("video", "window_mode"):
			d["window_mode"] = 1 if bool(cf.get_value("video", "fullscreen", false)) else 0
	return d


static func is_mobile() -> bool:
	return OS.get_name() == "Android" or OS.get_name() == "iOS"


## 0 = Low, 1 = Medium, 2 = High (phones never start on Ultra). GPU family first, then RAM and CPU cores.
## Low: Mali-G5x/G3x/T, PowerVR, Adreno 3xx-5xx and 60x-62x, or under 4 GB RAM / 4 cores (e.g. Helio G81 + Mali-G52 MC2).
## High: Adreno 66x+/7xx/8xx, Mali-G71x+/Immortalis, Xclipse, Apple. Everything else Medium.
static func device_tier() -> int:
	if not is_mobile():
		return 2
	var gpu := RenderingServer.get_video_adapter_name().to_lower()
	var ram_gb := float(OS.get_memory_info().get("physical", 0)) / 1073741824.0
	var cores := OS.get_processor_count()
	var low := ["mali-g5", "mali-g3", "mali-t", "powervr", "adreno (tm) 3", "adreno (tm) 4", "adreno (tm) 5", "adreno (tm) 60",
		"adreno (tm) 61", "adreno (tm) 62"]
	var high := ["adreno (tm) 66", "adreno (tm) 68", "adreno (tm) 69", "adreno (tm) 7", "adreno (tm) 8", "mali-g71", "mali-g72",
		"immortalis", "xclipse", "apple"]
	for k in low:
		if gpu.contains(k):
			return 0
	if (ram_gb > 0.0 and ram_gb < 3.6) or cores <= 4:
		return 0
	for k in high:
		if gpu.contains(k):
			return 2 if ram_gb >= 5.5 or ram_gb == 0.0 else 1
	return 1


## The preset a phone starts on: a budget phone (Helio G81 / Mali-G52, tier 0) Medium, mid phones High, high-end Ultra.
## (Tier 0 on High = 2048 shadow atlas, soft shadows, MSAA 2x: the POCO C75 crash audit, 2026-11-13.) Players can step up.
static func phone_preset() -> int:
	return [1, 2, 3][clampi(device_tier(), 0, 2)]


static func psx_level() -> int:
	load_cfg()
	return clampi(int(d.get("psx", 2)), 0, 3)


static func device_summary() -> String:
	return "%s | %.1f GB | %d cores | %s" % [RenderingServer.get_video_adapter_name(), float(OS.get_memory_info().get("physical", 0)) / 1073741824.0,
		OS.get_processor_count(), OS.get_model_name()]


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
		if key in ["shadows", "aa", "tex", "scale", "psx"]:
			d["preset"] = 4
	save_cfg()
	apply_all(tree)


static func render_scale() -> float:
	load_cfg()
	return float(SCALES[clampi(int(d["scale"]), 0, SCALES.size() - 1)]) / 100.0

static func reset_to_defaults(tree: SceneTree) -> void:
	d = _defaults()
	if is_mobile():   # "defaults" on a phone means the preset that fits this phone
		var tier := phone_preset()
		d["preset"] = tier
		for k in PRESET_VALUES[tier].keys():
			d[k] = PRESET_VALUES[tier][k]
		d["auto_tuned"] = true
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
	var atlas: Array = [1024, 1024, 2048] if is_mobile() else [1024, 2048, 4096]   # a 4096 depth map is 64 MB: too much for phones
	vp.positional_shadow_atlas_size = int(atlas[clampi(sh, 0, 2)])
	RenderingServer.directional_shadow_atlas_set_size(int(atlas[clampi(sh, 0, 2)]), true)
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
	var lv := psx_level() if psx else 3
	tree.root.scaling_3d_mode = Viewport.SCALING_3D_MODE_NEAREST if (psx and lv == 0) else Viewport.SCALING_3D_MODE_BILINEAR
	tree.root.scaling_3d_scale = minf(1.0, (float(PSX_RES_FACTOR[lv]) if psx else 1.0) * render_scale())
	RenderingServer.global_shader_parameter_set("psx_snap_res", PSX_SNAP[lv] if psx else Vector2(3840, 2160))
	RenderingServer.global_shader_parameter_set("psx_affine", float(PSX_AFFINE[lv]) if psx else 0.0)
	# the post pass (dither / grain / pixel grid): base values remembered once, then scaled by the level
	for n in tree.root.find_children("*", "CanvasLayer", true, false):
		var sc := n.get_script() as Script
		if sc == null or not sc.resource_path.ends_with("psx_effects.gd"):
			continue
		for k in ["dither_strength", "grain_strength", "pixel_grid_strength", "glitch_pixel_strength", "wobble_strength", "phosphor_strength"]:
			var mk: String = "psx_base_" + String(k)
			if not n.has_meta(mk):
				n.set_meta(mk, float(n.get(k)))
			n.set(k, float(n.get_meta(mk)) * float(PSX_POST[lv]))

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
		# (a budgeted light - PerfTuner / the phone budget - keeps its decision: it was re-enabled here before)
		l.shadow_enabled = false if off else bool(l.get_meta("gs_shadow_orig"))
	if is_mobile():
		mobile_light_budget(tree.root)


## Phones: GL Compatibility renders every omni shadow as six extra views and the sun as cascades - with ~12 shadowed
## lights in view at the start that was the most likely cause of the POCO C75 crash. Only spot shadows (the torch, a
## few story spots) stay; omni and directional shadows go, from the first frame, and stay off (meta updated).
static func mobile_light_budget(root: Node) -> int:
	var n_off := 0
	if root == null:
		return 0
	for n in root.find_children("*", "Light3D", true, false):
		var l := n as Light3D
		if l is SpotLight3D:
			continue
		if l.shadow_enabled:
			l.shadow_enabled = false
			n_off += 1
		l.set_meta("gs_shadow_orig", false)
	# the night sky shader animates: its reflection cubemap was re-rendered every frame
	for we in root.find_children("*", "WorldEnvironment", true, false):
		var env := (we as WorldEnvironment).environment
		if env != null:
			env.reflected_light_source = Environment.REFLECTION_SOURCE_DISABLED
	return n_off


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
	if is_mobile():
		# a phone is always full screen (immersive: no status / navigation bars); window modes are a PC thing.
		# The saved default "windowed" put the Android build in a window with the system bars showing.
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN)
		return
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
