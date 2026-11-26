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
const PSX_RES_FACTOR := [0.5, 1.0, 1.0, 1.0]   # the low-res PS1 look is the Low preset only: Medium and up render native
# vertex snap / affine warp made books, cups and furniture visibly "move" as the view turned: only the Low (retro) preset
# keeps them; Medium and up hold every vertex still (0,0 = no snapping).
const PSX_SNAP := [Vector2(640, 360), Vector2.ZERO, Vector2.ZERO, Vector2.ZERO]
const PSX_AFFINE := [0.12, 0.0, 0.0, 0.0]
const PSX_POST := [1.0, 0.6, 0.3, 0.12]   # dither / grain / pixel grid of the post pass
const PRESET_VALUES := {
	0: {"shadows": 0, "aa": 0, "tex": 0, "scale": 2, "psx": 0},   # 20 Nov: no shadows, 70 % (budget phones start here)
	1: {"shadows": 1, "aa": 0, "tex": 1, "scale": 5, "psx": 1},
	2: {"shadows": 2, "aa": 1, "tex": 1, "scale": 5, "psx": 2},
	3: {"shadows": 2, "aa": 2, "tex": 2, "scale": 5, "psx": 3},
}

static var d: Dictionary = {}


static func _defaults() -> Dictionary:
	var mobile := is_mobile()
	return {"window_mode": 0, "resolution": 0, "vsync": true, "preset": 2, "shadows": 2, "aa": 1, "aa_schema": 2, "tex": 1, "scale": 5, "psx": 2, "auto_tuned": false, "auto_tuned_v2": false,
		"fps_cap": 1 if mobile else 2, "view": 1, "trees": 1 if mobile else 2}


static func load_cfg() -> Dictionary:
	if not d.is_empty():
		return d
	d = _defaults()
	var cf := ConfigFile.new()
	var loaded := cf.load(CFG) == OK
	# auto_tuned_v2 (20 Nov): phones tuned by the old table (a Helio G81 started on Medium at 100 %) are tuned again once
	if is_mobile() and not (loaded and bool(cf.get_value("video", "auto_tuned_v2", false))):
		# First start on a phone: pick the preset from the device itself (the player can still change it in Settings).
		var tier := phone_preset()
		d["preset"] = tier
		for k in PRESET_VALUES[tier].keys():
			d[k] = PRESET_VALUES[tier][k]
		# The preset migration must not overwrite unrelated, already saved user choices.
		if loaded:
			for k in ["fps_cap", "view", "trees"]:
				d[k] = cf.get_value("video", k, d[k])
		d["auto_tuned"] = true
		d["auto_tuned_v2"] = true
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
	if OS.get_name() == "Android" or OS.get_name() == "iOS":
		return true
	# debug runs only: measure the phone path on a PC (c1_harness `as_mobile`, with --rendering-method gl_compatibility)
	return OS.is_debug_build() and "as_mobile" in OS.get_cmdline_user_args()


## 0 = Low, 1 = Medium, 2 = High (phones never start on Ultra). GPU family first, then RAM and CPU cores.
## Low: Mali-G5x/G3x/T, PowerVR, Adreno 3xx-5xx and 60x-62x, or under 4 GB RAM / 4 cores (e.g. Helio G81 + Mali-G52 MC2).
## High: Adreno 66x+/7xx/8xx, Mali-G71x+/Immortalis, Xclipse, Apple. Everything else Medium.
static func device_tier() -> int:
	if not is_mobile():
		return 2
	if OS.is_debug_build():
		for a in OS.get_cmdline_user_args():
			if String(a).begins_with("as_tier="):
				return clampi(int(String(a).substr(8)), 0, 2)   # harness: pose as a phone of this tier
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


## The preset a phone starts on: a budget phone (Helio G81 / Mali-G52, tier 0) Medium, mid and high-end phones High.
## (Tier 0 on High = 2048 shadow atlas, soft shadows, MSAA 2x: the POCO C75 crash audit, 2026-11-13.) Players can step up.
static func phone_preset() -> int:
	# 20 Nov: Medium / High kept (the developer: optimise, don't downgrade) - the phone path is now much cheaper (no baked
	# subdivided meshes, PSX off, light / prop / far budgets) and dynamic_resolution.gd holds the frame rate on top
	return [1, 2, 2][clampi(device_tier(), 0, 2)]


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


## [20 Nov] frame-rate cap, as big mobile games offer: 0 = 30 (battery / heat), 1 = 60 (default), 2 = the screen's own
## rate (90 / 120 Hz phones; unlimited with vsync off on PC). Engine.max_fps; the phone governor aims just under it.
const FPS_CAPS := [30, 60, 0]

static func fps_cap() -> int:
	load_cfg()
	var c := int(FPS_CAPS[clampi(int(d.get("fps_cap", 1 if is_mobile() else 2)), 0, 2)])   # PC default: no cap
	if c == 0 and is_mobile():
		c = maxi(60, int(round(DisplayServer.screen_get_refresh_rate())))
	return c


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
		d["auto_tuned_v2"] = true
	save_cfg()
	apply_all(tree)


static func _effective_tier() -> int:
	var pr := int(d.get("preset", 2))
	return pr if (pr >= 0 and pr <= 3) else psx_level()


## How far the world reaches per tier (fog end and every distance cull scale with it, so nothing pops in
## inside the fog): Low 1.0 .. Ultra 1.5.
## [21 Nov] developer: "there is no draw distance setting". View distance (Settings > Graphics) scales the fog end and
## everything culled against it (props, buildings, the forest); the fog always ends before the cull, so nothing pops.
## Tree distance draws the forest to a share of that (the trees are the biggest per-pixel cost on a phone).
## Both read when a scene is built: a change applies at the next load.
const VIEW_DISTANCES := ["Near", "Normal", "Far", "Very far"]
const VIEW_MULT := [0.75, 1.0, 1.3, 1.6]
const TREE_DISTANCES := ["Short", "Medium", "Full"]
const TREE_MULT := [0.6, 0.8, 1.0]

static func view_distance_index() -> int:
	load_cfg()
	return clampi(int(d.get("view", 1)), 0, VIEW_MULT.size() - 1)

static func tree_distance_index() -> int:
	load_cfg()
	return clampi(int(d.get("trees", 1 if is_mobile() else 2)), 0, TREE_MULT.size() - 1)

static func view_scale() -> float:
	return float([1.0, 1.15, 1.35, 1.5][clampi(current_tier(), 0, 3)]) * float(VIEW_MULT[view_distance_index()])

static func tree_scale() -> float:
	return view_scale() * float(TREE_MULT[tree_distance_index()])


static func current_tier() -> int:
	load_cfg()
	return _effective_tier()


static func apply_all(tree: SceneTree) -> void:
	load_cfg()
	_apply_window()
	if tree == null:
		return
	var t := _effective_tier()
	var vp := tree.root
	Engine.max_fps = fps_cap()
	var dr := vp.get_node_or_null("DynamicResolution")
	if dr != null:
		dr.call("refresh_target")
	# phones: hold the frame rate by the 3D resolution alone (scripts/systems/dynamic_resolution.gd), never the preset
	if is_mobile() and vp.get_node_or_null("DynamicResolution") == null:
		vp.add_child.call_deferred((load("res://scripts/systems/dynamic_resolution.gd") as GDScript).new())
	# phones: only the lights that matter for the view light it (scripts/systems/light_budget.gd), budget by preset
	if is_mobile():
		var lb := vp.get_node_or_null("LightBudget")
		if lb == null:
			vp.add_child.call_deferred((load("res://scripts/systems/light_budget.gd") as GDScript).new())
		else:
			lb.call("refresh_budget")
		# release phone builds: a three-finger tap shows fps / worst frame / 3D scale for testers (debug has Perf)
		if not OS.is_debug_build() and vp.get_node_or_null("FpsOverlay") == null:
			vp.add_child.call_deferred((load("res://scripts/ui/fps_overlay.gd") as GDScript).new())
	vp.msaa_3d = [Viewport.MSAA_DISABLED, Viewport.MSAA_2X, Viewport.MSAA_4X][clampi(int(d["aa"]), 0, 2)]
	vp.screen_space_aa = Viewport.SCREEN_SPACE_AA_DISABLED
	# PC Forward+ Ultra: temporal AA (the clean, film-like edge of modern games); never on the PSX-strong looks
	var fplus := RenderingServer.get_current_rendering_method() == "forward_plus"
	vp.use_taa = fplus and t == 3
	vp.anisotropic_filtering_level = [Viewport.ANISOTROPY_DISABLED, Viewport.ANISOTROPY_4X, Viewport.ANISOTROPY_16X][clampi(int(d["tex"]), 0, 2)]
	var sh := int(d["shadows"])
	var atlas_table: Array = [512, 1024, 2048, 2048] if is_mobile() else [1024, 2048, 4096, 4096]
	var atlas_sz := 512 if sh == 0 else int(atlas_table[t])
	vp.positional_shadow_atlas_size = atlas_sz
	RenderingServer.directional_shadow_atlas_set_size(atlas_sz, true)
	var filter_q := RenderingServer.SHADOW_QUALITY_HARD
	if sh > 0 and t == 1:
		filter_q = RenderingServer.SHADOW_QUALITY_SOFT_LOW
	elif sh == 1 and t >= 2:
		filter_q = RenderingServer.SHADOW_QUALITY_SOFT_LOW
	elif sh >= 2 and t == 2:
		filter_q = RenderingServer.SHADOW_QUALITY_SOFT_MEDIUM
	elif sh >= 2 and t >= 3:
		filter_q = RenderingServer.SHADOW_QUALITY_SOFT_HIGH
	RenderingServer.directional_soft_shadow_filter_set_quality(filter_q)
	RenderingServer.positional_soft_shadow_filter_set_quality(filter_q)
	apply_lights(tree)
	apply_texture_filter(tree)
	apply_scale(tree)
	apply_display_look(tree)
	var atm := load("res://scripts/systems/atmosphere.gd") as GDScript
	if atm != null:
		atm.call("refresh", tree)
	var lm := load("res://scripts/systems/lightmap_setup.gd") as GDScript
	if lm != null:
		lm.call("refresh_tree", tree)


static func apply_scale(tree: SceneTree) -> void:
	load_cfg()
	var psx := true
	var a := tree.root.get_node_or_null("A11y")
	if a != null and a.get("psx_effects_enabled") != null:
		psx = bool(a.get("psx_effects_enabled"))
	# PSX: render the 3D view at low resolution and upscale with NEAREST (Godot 4.7) so pixels stay crisp blocks,
	# while the UI stays full resolution. Off: native resolution, bilinear.
	var lv := psx_level() if psx else 3
	var tier := _effective_tier()
	tree.root.scaling_3d_mode = Viewport.SCALING_3D_MODE_NEAREST if (psx and lv == 0) else Viewport.SCALING_3D_MODE_BILINEAR
	tree.root.scaling_3d_scale = minf(1.0, (float(PSX_RES_FACTOR[lv]) if psx else 1.0) * render_scale())
	# PC Forward+: below native resolution use AMD FSR 1 (sharp upscale) instead of bilinear - the "free" fps of big games
	if RenderingServer.get_current_rendering_method() == "forward_plus" and not (psx and lv == 0) and tree.root.scaling_3d_scale < 0.99:
		tree.root.scaling_3d_mode = Viewport.SCALING_3D_MODE_FSR
		tree.root.fsr_sharpness = 0.35
	# mesh LOD: the imported meshes carry automatic LODs; lower presets switch to them sooner (fewer triangles)
	tree.root.mesh_lod_threshold = [4.0, 2.0, 1.0, 0.5][tier]
	RenderingServer.global_shader_parameter_set("psx_snap_res", PSX_SNAP[lv] if psx else Vector2.ZERO)
	RenderingServer.global_shader_parameter_set("psx_affine", float(PSX_AFFINE[lv]) if psx else 0.0)
	RenderingServer.global_shader_parameter_set("psx_smooth", 1.0 if tier >= 1 else 0.0)   # blocky texels on Low only
	var pm := load("res://scripts/fx/psx_materials.gd") as GDScript
	if pm != null:
		pm.call("set_pbr_enabled", tier >= 2)
	# the post pass (dither / grain / pixel grid): base values remembered once, then scaled by the level
	for n in tree.root.find_children("*", "CanvasLayer", true, false):
		var sc := n.get_script() as Script
		if sc == null or not sc.resource_path.ends_with("psx_effects.gd"):
			continue
		for k in ["dither_strength", "grain_strength", "pixel_grid_strength", "glitch_pixel_strength", "wobble_strength", "phosphor_strength"]:
			var mk: String = "psx_base_" + String(k)
			if not n.has_meta(mk):
				n.set_meta(mk, float(n.get(k)))
			var base_v := float(n.get_meta(mk))
			if k == "dither_strength":
				n.set(k, base_v * [1.0, 0.55, 0.12, 0.04][lv])
			elif k == "grain_strength":
				n.set(k, maxf(base_v, 0.032) * [1.0, 0.7, 0.6, 0.72][lv])
			elif k == "wobble_strength":
				n.set(k, base_v if lv == 0 else 0.0)   # the screen wobble also read as things moving
			else:
				n.set(k, base_v * float(PSX_POST[lv]))
		n.set("chromatic_aberration", [0.0, 0.0007, 0.0016, 0.0022][lv])
		n.set("quantize_mix", [1.0, 0.55, 0.0, 0.0][lv])

static var _filter_mode := -1


static func _on_node_added_filter(n: Node) -> void:
	if _filter_mode < 0 or not (n is GeometryInstance3D):
		return
	_filter_node.call_deferred(n)   # their scripts assign materials right after adding them
	# some (the station, set dressing) rebuild their materials a little later: a second pass after a second
	if n.is_inside_tree():
		n.get_tree().create_timer(1.0).timeout.connect(_filter_node.bind(n))


static func _filter_node(n) -> void:   # untyped: it may arrive already freed
	if not is_instance_valid(n) or _filter_mode == BaseMaterial3D.TEXTURE_FILTER_NEAREST_WITH_MIPMAPS:
		return
	var g := n as GeometryInstance3D
	var mats: Array = [g.material_override]
	if g is MeshInstance3D and (g as MeshInstance3D).mesh != null:
		var mi := g as MeshInstance3D
		for i in mi.mesh.get_surface_count():
			mats.append(mi.get_surface_override_material(i))
			mats.append(mi.mesh.surface_get_material(i))
	for m in mats:
		if m is BaseMaterial3D and (m as BaseMaterial3D).texture_filter <= BaseMaterial3D.TEXTURE_FILTER_NEAREST_WITH_MIPMAPS_ANISOTROPIC 				and (m as BaseMaterial3D).texture_filter != BaseMaterial3D.TEXTURE_FILTER_LINEAR 				and (m as BaseMaterial3D).texture_filter != BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS:
			(m as BaseMaterial3D).texture_filter = _filter_mode


static func apply_texture_filter(tree: SceneTree) -> void:
	load_cfg()
	var t := _effective_tier()
	var tex_opt := int(d.get("tex", 0))
	# blocky PS1 texels only on Low (or when the player asks for them on Medium); smooth filtering everywhere else
	var mode := BaseMaterial3D.TEXTURE_FILTER_NEAREST_WITH_MIPMAPS
	if t >= 2:
		mode = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	elif t == 1 and tex_opt == 0:
		mode = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	_filter_mode = mode
	# meshes built later (the car, the captive house, props) set their own NEAREST filter: follow the tier for them too
	var cb := Callable(load("res://scripts/systems/graphics_settings.gd"), "_on_node_added_filter")
	if not tree.node_added.is_connected(cb):
		tree.node_added.connect(cb)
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


static func _is_flashlight(l: Light3D) -> bool:
	if not (l is SpotLight3D):
		return false
	var nm := String(l.name).to_lower()
	if nm.contains("flashlight") or nm.contains("torch"):
		return true
	return l.is_inside_tree() and String(l.get_path()).to_lower().contains("flashlight")


static func _light_shadow_priority(l: Light3D) -> int:
	if _is_flashlight(l):
		return 0
	var nm := String(l.name).to_lower()
	if nm == "sunlight":
		return 1
	if nm.contains("lightning"):
		return 2
	if nm.contains("cellarbulb"):
		return 3
	if l is SpotLight3D:
		return 4
	return 5


## Shadow quality and per-tier shadowed-light budget. PC High/Ultra allow capped shadowed lights; Low/Medium and
## Compatibility (mobile) stay shadow-free except the player's torch on High.
static func apply_lights(tree: SceneTree) -> void:
	load_cfg()
	if tree == null or tree.root == null:
		return
	var off := int(d["shadows"]) == 0
	var t := _effective_tier()
	var compat := RenderingServer.get_current_rendering_method() == "gl_compatibility"
	if is_mobile() or compat:
		mobile_light_budget(tree.root)
		return
	var candidates: Array[Light3D] = []
	for n in tree.root.find_children("*", "Light3D", true, false):
		var l := n as Light3D
		if not l.has_meta("gs_shadow_orig"):
			l.set_meta("gs_shadow_orig", l.shadow_enabled)
		if off or t < 2:
			l.shadow_enabled = false
		else:
			var wants := bool(l.get_meta("gs_shadow_orig")) and not bool(l.get_meta("atm_indoor_off", false))
			if wants:
				candidates.append(l)
			else:
				l.shadow_enabled = false
	if not off and t >= 2:
		candidates.sort_custom(func(a: Light3D, b: Light3D) -> bool: return _light_shadow_priority(a) < _light_shadow_priority(b))
		var budget := 3 if t == 2 else 5
		for i in candidates.size():
			candidates[i].shadow_enabled = i < budget


## Phones / GL Compatibility: zero shadows on Low/Medium, only the player's torch keeps shadows on High+,
## and disable sky reflection cubemap re-renders.
static func mobile_light_budget(root: Node) -> int:
	var n_off := 0
	if root == null:
		return 0
	load_cfg()
	var t := _effective_tier()
	var allow_torch := t >= 2 and int(d.get("shadows", 1)) > 0
	for n in root.find_children("*", "Light3D", true, false):
		var l := n as Light3D
		if not l.has_meta("gs_shadow_orig"):
			l.set_meta("gs_shadow_orig", l.shadow_enabled)
		var keep := allow_torch and _is_flashlight(l) and bool(l.get_meta("gs_shadow_orig"))
		if l.shadow_enabled and not keep:
			l.shadow_enabled = false
			n_off += 1
		elif keep:
			l.shadow_enabled = true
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
