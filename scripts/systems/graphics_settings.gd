extends RefCounted
## GraphicsSettings: every option on the Display tab is real and persisted (user://video.cfg).
##   window mode / resolution / vsync          -> DisplayServer
##   shadow quality                            -> shadow atlas sizes + soft-shadow filter + every Light3D's shadow flag
##   anti-aliasing                             -> root viewport MSAA 3D / FXAA
##   texture filtering                         -> anisotropic filtering level
##   render scale                              -> 3D render scale
##   quality preset                            -> sets the four above at once ("Custom" once any is changed by hand)
##   brightness                                -> A11y value, applied here as a full-screen pass below the HUD
## Call GraphicsSettings.apply_all(tree) at startup and after any change; apply_lights(tree) after a scene loads.

const CFG := "user://video.cfg"
const RESOLUTIONS: Array[Vector2i] = [Vector2i(1280, 720), Vector2i(1600, 900), Vector2i(1920, 1080), Vector2i(2560, 1440)]
const WINDOW_MODES := ["Windowed", "Fullscreen", "Borderless"]
const PRESETS := ["Low", "Medium", "High", "Ultra", "Custom"]
const SHADOWS := ["Off", "Low", "High"]
const AA := ["Off", "MSAA 2x", "MSAA 4x"]
const TEXTURES := ["Standard", "Filtered 4x", "Filtered 16x"]
const SCALES := [50, 60, 70, 80, 90, 100]
## "tier" is the quality tier (0 Low .. 3 Ultra) the Custom preset keeps: the one of the last preset picked.
## (Older configs also stored a "psx" key for the removed PSX look; it is no longer read and drops out on the next save.)
const PRESET_VALUES := {
	# Low (P0-04): no longer the PSX look - smooth (linear, mipmapped) textures, no shadows, 70 % 3D scale (2-3 GB phones)
	0: {"shadows": 0, "aa": 0, "tex": 0, "scale": 2, "tier": 0},
	1: {"shadows": 1, "aa": 0, "tex": 1, "scale": 5, "tier": 1},
	2: {"shadows": 2, "aa": 1, "tex": 1, "scale": 5, "tier": 2},
	3: {"shadows": 2, "aa": 2, "tex": 2, "scale": 5, "tier": 3},
}

static var d: Dictionary = {}


## [P0-07] A preset's values for this platform: phones never get MSAA from a preset (the resolve costs a tile GPU its
## bandwidth); a player can still opt in under Custom.
static func preset_values(tier: int, mobile: bool) -> Dictionary:
	var v: Dictionary = (PRESET_VALUES[clampi(tier, 0, 3)] as Dictionary).duplicate()
	if mobile:
		v["aa"] = 0
	return v


static func _apply_preset(tier: int) -> void:
	var v := preset_values(tier, is_mobile())
	for k in v.keys():
		d[k] = v[k]


## [P0-07] Frame-rate cap index (see FPS_CAPS): phones 30 (even 33.3 ms pacing, less heat), PCs the screen's rate.
static func default_fps_cap_index(mobile: bool) -> int:
	return 0 if mobile else 2


static func _defaults() -> Dictionary:
	var mobile := is_mobile()
	return {"window_mode": 0, "resolution": 0, "vsync": true, "preset": 2, "shadows": 2, "aa": 0 if mobile else 1, "aa_schema": 2, "tex": 1, "scale": 5, "tier": 2, "auto_tuned": false, "auto_tuned_v2": false,
		"auto_tuned_v3": false, "bench_preset": -1, "fps_cap": default_fps_cap_index(mobile), "view": 1, "trees": 1 if mobile else 2}


static func load_cfg() -> Dictionary:
	if not d.is_empty():
		return d
	d = _defaults()
	var cf := ConfigFile.new()
	var loaded := cf.load(CFG) == OK
	# auto_tuned_v3 (P0-05/P0-07, 28 Nov): phones tuned by the old GPU table are tuned again once with the GPU x RAM
	# profile, and move to the 30 fps cap (the old 60 was the default, not a choice). View / tree distance are kept.
	if is_mobile() and not (loaded and bool(cf.get_value("video", "auto_tuned_v3", false))):
		# First start on a phone: pick the preset from the device itself (the player can still change it in Settings).
		if loaded:
			d["bench_preset"] = int(cf.get_value("video", "bench_preset", -1))
		var tier := phone_preset()
		d["preset"] = tier
		_apply_preset(tier)
		# The preset migration must not overwrite unrelated, already saved user choices.
		if loaded:
			for k in ["view", "trees"]:
				d[k] = cf.get_value("video", k, d[k])
		d["fps_cap"] = default_fps_cap_index(true)
		d["auto_tuned"] = true
		d["auto_tuned_v2"] = true
		d["auto_tuned_v3"] = true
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


## [P0-05] Device profile = min(GPU preset, memory preset[, bench preset]). The GPU class comes from an exact model table
## (numbers parsed, not substrings: the old "mali-g71/g72" and "adreno (tm) 7" matches put 2016 Bifrost parts and the
## entry Adreno 702 on High, and "adreno (tm) 61" put the Adreno 618/619 on the budget row). Classes:
##   0 entry    Mali-T / Utgard (4xx) / G31, PowerVR Rogue, Adreno 3xx-505 and 702            -> Low
##   1 budget   Mali-G51/G52/G57/G71/G72/G310, PowerVR BXM, Adreno 506-540 and 605-614        -> Medium
##   2 mid      Mali-G68/G76/G77/G78/G510-G615, Adreno 615-649 (618, 619, 642L, 644), 710-722   -> High
##   3 flagship Mali-G710+ / Immortalis, Adreno 650-699 / 725+ / 8xx, Xclipse, Apple            -> High
## Unknown GPUs count as budget. 4 CPU cores or fewer cap the class at budget. The RAM class is memory_tier.gd.
const MemoryTier := preload("res://scripts/systems/memory_tier.gd")
const GPU_CLASS_NAMES := ["entry", "budget", "mid", "flagship"]
const GPU_CLASS_PRESET := [0, 1, 2, 2]


static func gpu_class(adapter: String) -> int:
	var g := adapter.to_lower()
	if g.contains("immortalis") or g.contains("xclipse") or g.contains("apple"):
		return 3
	var re := RegEx.new()
	if g.contains("adreno"):
		re.compile("adreno[^0-9]*([0-9]{3})")
		var m := re.search(g)
		if m == null:
			return 1
		var n := int(m.get_string(1))
		if n <= 505:
			return 0
		if n < 600:
			return 1
		if n < 615:
			return 1
		if n < 650:
			return 2
		if n < 700:
			return 3
		if n < 710:
			return 0          # Adreno 702 (Snapdragon 4xx class)
		if n < 725:
			return 2
		return 3
	if g.contains("mali"):
		re.compile("mali[- ]?(g|t)?([0-9]+)")
		var m := re.search(g)
		if m == null:
			return 1
		var fam := m.get_string(1)
		var n := int(m.get_string(2))
		if fam == "t" or fam == "":
			return 0          # Midgard (T6xx-T8xx) and Utgard (Mali-400/450/470)
		if n < 100:           # Bifrost / first Valhall names
			if n <= 31:
				return 0
			if n in [68, 76, 77, 78]:
				return 2
			return 1          # G51, G52, G57, G71, G72
		if n < 500:
			return 1          # G310
		if n < 700:
			return 2          # G510, G610, G615
		return 3              # G710, G715, G720, G925 ...
	if g.contains("powervr"):
		return 1 if (g.contains("bxm") or g.contains("dxt") or g.contains("cxt")) else 0
	if g.contains("nvidia") or g.contains("tegra"):
		return 2
	return 1


## The preset the GPU alone would start on (CPU cores cap a fast GPU on a weak SoC at budget).
static func gpu_preset(adapter: String, cores: int) -> int:
	var c := gpu_class(adapter)
	if cores > 0 and cores <= 4:
		c = mini(c, 1)
	return int(GPU_CLASS_PRESET[c])


## The whole decision as data (pure: used by the table test). bench_preset < 0 = no bench result yet.
static func profile_for(adapter: String, physical_bytes: int, cores: int, bench_preset: int = -1) -> Dictionary:
	var gp := gpu_preset(adapter, cores)
	var mt := MemoryTier.tier_from_bytes(physical_bytes)
	var mp := MemoryTier.preset_cap(mt)
	var pick := mini(gp, mp)
	if bench_preset >= 0:
		pick = mini(pick, bench_preset)
	return {"gpu_class": gpu_class(adapter), "gpu_preset": gp, "mem_tier": mt, "mem_label": MemoryTier.label(mt),
		"mem_preset": mp, "bench_preset": bench_preset, "preset": pick}


static func device_profile() -> Dictionary:
	var phys := int(MemoryTier.physical_gb() * MemoryTier.GB)
	var bench := int(d.get("bench_preset", -1)) if not d.is_empty() else -1
	return profile_for(RenderingServer.get_video_adapter_name(), phys, OS.get_processor_count(), bench)


## 0 = Low, 1 = Medium, 2 = High: the preset this phone starts on (PCs: High). `as_tier=N` poses as a phone of that preset.
static func device_tier() -> int:
	if not is_mobile():
		return 2
	if OS.is_debug_build():
		for a in OS.get_cmdline_user_args():
			if String(a).begins_with("as_tier="):
				return clampi(int(String(a).substr(8)), 0, 2)   # harness: pose as a phone of this preset
	return int(device_profile()["preset"])


## The preset a phone starts on (players can step up in Settings). Since P0-05 this is the device tier itself:
## the POCO C75 (Mali-G52 MC2, 4 GB) -> Medium; a 3 GB phone -> Low; a 6 GB Adreno 618+ phone -> High.
static func phone_preset() -> int:
	return device_tier()


## The line Settings shows next to the preset, e.g. "Recommended: Medium (Mali-G52 MC2, 4 GB)".
static func recommendation_text() -> String:
	var p := device_profile()
	var preset := device_tier()
	return "Recommended: %s (%s, %s)" % [PRESETS[preset], RenderingServer.get_video_adapter_name(), String(p["mem_label"])]


## [P0-05] Re-check available RAM when the app returns to the front: under MemoryTier.LOW_AVAILABLE_GB the rest of the
## session runs one preset rung lower (logged). Called by LightBudget on NOTIFICATION_APPLICATION_FOCUS_IN (phones).
static var _session_drop := 0

static func recheck_memory(tree: SceneTree) -> void:
	var avail := MemoryTier.available_gb()
	if avail < 0.0 or avail >= MemoryTier.LOW_AVAILABLE_GB or _session_drop > 0:
		return
	_session_drop = 1
	print("[Graphics] low available RAM (%.2f GB): one preset rung lower for this session" % avail)
	apply_all(tree)


## The quality tier the Custom preset uses (the tier of the last preset picked).
static func custom_tier() -> int:
	load_cfg()
	return clampi(int(d.get("tier", 2)), 0, 3)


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
			_apply_preset(int(value))
	else:
		d[key] = value
		if key in ["shadows", "aa", "tex", "scale"]:
			d["preset"] = 4
	save_cfg()
	apply_all(tree)


## [20 Nov] frame-rate cap, as big mobile games offer: 0 = 30 (phone default since P0-07), 1 = 60 (opt-in), 2 = the
## screen's own rate (90 / 120 Hz phones; unlimited with vsync off on PC), 3 = 40 (only offered on 120 Hz screens, where
## 40 divides the refresh evenly; elsewhere it falls back to 30). Engine.max_fps; the phone governor aims just under it.
## Index 3 is appended so saved indices 0-2 keep their meaning.
const FPS_CAPS := [30, 60, 0, 40]

static func supports_40() -> bool:
	return DisplayServer.screen_get_refresh_rate() >= 119.0

static func fps_cap() -> int:
	load_cfg()
	return fps_cap_for(int(d.get("fps_cap", default_fps_cap_index(is_mobile()))), is_mobile(), DisplayServer.screen_get_refresh_rate())

## Pure: the cap for an index on a screen of refresh_hz (used by the table test).
static func fps_cap_for(index: int, mobile: bool, refresh_hz: float) -> int:
	var c := int(FPS_CAPS[clampi(index, 0, FPS_CAPS.size() - 1)])   # PC default: no cap
	if c == 40 and refresh_hz < 119.0:
		c = 30
	if c == 0 and mobile:
		c = maxi(60, int(round(refresh_hz)))
	return c


static func render_scale() -> float:
	load_cfg()
	return float(SCALES[clampi(int(d["scale"]), 0, SCALES.size() - 1)]) / 100.0

static func reset_to_defaults(tree: SceneTree) -> void:
	var bench := int(d.get("bench_preset", -1))
	d = _defaults()
	d["bench_preset"] = bench   # a measured device result, not a choice: survives a reset
	if is_mobile():   # "defaults" on a phone means the preset that fits this phone
		var tier := phone_preset()
		d["preset"] = tier
		_apply_preset(tier)
		d["auto_tuned"] = true
		d["auto_tuned_v2"] = true
		d["auto_tuned_v3"] = true
	save_cfg()
	apply_all(tree)


static func _effective_tier() -> int:
	var pr := int(d.get("preset", 2))
	var t := pr if (pr >= 0 and pr <= 3) else custom_tier()
	return maxi(0, t - _session_drop)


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
	# PC Forward+ Ultra: temporal AA (the clean, film-like edge of modern games)
	var fplus := RenderingServer.get_current_rendering_method() == "forward_plus"
	vp.use_taa = fplus and t == 3
	vp.anisotropic_filtering_level = anisotropy_level(int(d["tex"]), is_mobile(), gpu_class(RenderingServer.get_video_adapter_name()) if is_mobile() else 3)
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
	var tier := _effective_tier()
	# the 3D view renders at the Render scale option (the UI stays full resolution), upscaled bilinear
	tree.root.scaling_3d_mode = Viewport.SCALING_3D_MODE_BILINEAR
	tree.root.scaling_3d_scale = minf(1.0, render_scale())
	# PC Forward+: below native resolution use AMD FSR 1 (sharp upscale) instead of bilinear - the "free" fps of big games
	if RenderingServer.get_current_rendering_method() == "forward_plus" and tree.root.scaling_3d_scale < 0.99:
		tree.root.scaling_3d_mode = Viewport.SCALING_3D_MODE_FSR
		tree.root.fsr_sharpness = 0.35
	# mesh LOD: the imported meshes carry automatic LODs; lower presets switch to them sooner (fewer triangles)
	tree.root.mesh_lod_threshold = [4.0, 2.0, 1.0, 0.5][tier]

static var _filter_mode := -1


static func _on_node_added_filter(n: Node) -> void:
	if _filter_mode < 0 or not (n is GeometryInstance3D):
		return
	_filter_node.call_deferred(n)   # their scripts assign materials right after adding them
	# some (the station, set dressing) rebuild their materials a little later: a second pass after a second
	if n.is_inside_tree():
		n.get_tree().create_timer(1.0).timeout.connect(_filter_node.bind(n))


static func _filter_node(n) -> void:   # untyped: it may arrive already freed
	if not is_instance_valid(n) or _filter_mode < 0:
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


## [P0-04] The material filter for a tier and Texture filtering option. Never a NEAREST mode (the PSX look is gone):
## Low and Medium get trilinear (LINEAR_WITH_MIPMAPS); High and Ultra add anisotropy when the option asks for it.
static func texture_filter_mode(tier: int, tex_opt: int) -> int:
	if tier >= 2 and tex_opt > 0:
		return BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	return BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS


## [P0-04] Viewport anisotropy for the Texture filtering option. Entry and budget phone GPUs (Mali-G5x, Adreno 61x)
## are held at 2x: each extra tap costs bandwidth they do not have.
static func anisotropy_level(tex_opt: int, mobile: bool, gpu_cls: int) -> int:
	var lv: int = [Viewport.ANISOTROPY_DISABLED, Viewport.ANISOTROPY_4X, Viewport.ANISOTROPY_16X][clampi(tex_opt, 0, 2)]
	if mobile and gpu_cls <= 1:
		lv = mini(lv, Viewport.ANISOTROPY_2X)
	return lv


static func apply_texture_filter(tree: SceneTree) -> void:
	load_cfg()
	var mode := texture_filter_mode(_effective_tier(), int(d.get("tex", 0)))
	_filter_mode = mode
	# meshes built later (the car, the captive house, props) set their own NEAREST filter: lift them to the tier's mode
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


## Brightness: a full-screen canvas pass below the HUD (the world only, never the UI).
static func apply_display_look(tree: SceneTree) -> void:
	var a := tree.root.get_node_or_null("A11y")
	if a == null:
		return
	var br: float = float(a.get("brightness")) if a.get("brightness") != null else 1.0
	# [P1-18] one post pass: with a WorldEnvironment in the scene, brightness is its Environment adjustment (set here and in
	# atmosphere.gd's apply_tier, so a tier change keeps it). A full-screen canvas copy costs a whole-frame copy on Mali, so
	# it is only the fallback for a scene with no Environment (menus without one).
	var layer := tree.root.get_node_or_null("WorldBrightness") as CanvasLayer
	var we := _world_environment(tree)
	if we != null:
		var env := we.environment
		env.adjustment_brightness = clampf(br, 0.5, 1.8)
		env.adjustment_enabled = env.adjustment_enabled or absf(br - 1.0) > 0.01
		if layer != null:
			layer.visible = false
		return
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


static func _world_environment(tree: SceneTree) -> WorldEnvironment:
	for n in tree.root.find_children("*", "WorldEnvironment", true, false):
		var we := n as WorldEnvironment
		if we != null and we.environment != null:
			return we
	return null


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
