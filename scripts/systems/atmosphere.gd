extends Node
## Atmosphere: the whole look of the world, scaled to the graphics tier and the renderer.
## What the big games stack, mapped to Godot 4.7 (researched 2026-11-15, docs "Overview of renderers"):
##   every tier   realistic night sky (night_sky_real.gdshader), filmic AgX tonemap, depth + height fog that follow the
##                area (forest road / petrol station / the colony / the captive house), indoors vs outdoors
##   Medium+      bloom (lamps, the moon, emissive signs), colour grade (contrast, saturation), fireflies outside,
##                ground mist cards where there is no volumetric fog
##   High+        SSAO contact shadows (Compatibility has it too), dust in the torch beam, Milky Way, cloud detail
##   PC Forward+  volumetric fog lit by every light (the torch cuts real beams through it), SSIL bounce light (Ultra),
##                screen-space reflections on wet / glossy floors (Ultra)
## Phones run Compatibility: no volumetric fog -> mist cards + height fog give the same read for almost nothing.
## Other systems may still own a moment (weather fog events, ending sequences): while the fog colour is not ours we
## leave the depth fog alone.
##   Created by house_model_setup.gd; GraphicsSettings.apply_all calls Atmosphere.refresh(tree) after a change.

const SKY_SHADER := "res://assets/shaders/night_sky_real.gdshader"
const GS := "res://scripts/systems/graphics_settings.gd"
const FogCardsScript := preload("res://scripts/fx/fog_cards.gd")       # [P2-02] window/door haze sheets
const BlobShadowScript := preload("res://scripts/fx/blob_shadow.gd")   # [P2-02] guest contact blobs
var _view_scale := -1.0   # graphics_settings.view_scale(), read once
const MOON_DIR := Vector3(0.36, 0.36, 0.86)   # [21 Nov] ~21 deg up (was 38): low enough to hang in the windscreen on the drive, long moon shadows

## per area: depth fog begin / end, height-fog density, volumetric density, fog colour, sky cloud cover
const ZONES := {
	"road":    {"begin": 10.0, "end": 95.0,  "hfog": 0.14, "vol": 0.010, "col": Color(0.060, 0.078, 0.112), "clouds": 0.55, "exp": 1.75},
	"colony":  {"begin": 20.0, "end": 105.0, "hfog": 0.10, "vol": 0.012, "col": Color(0.050, 0.068, 0.120), "clouds": 0.45, "exp": 1.3},
	"captive": {"begin": 10.0, "end": 82.0,  "hfog": 0.18, "vol": 0.022, "col": Color(0.040, 0.050, 0.075), "clouds": 0.62, "exp": 1.35},
}

var tier := 2
var fplus := false
var mobile := false
var env: Environment = null
var zone := "colony"
var _cur := {}
var _first_zone := true
var _tick := 0.0
var _indoor := 0.0
var _our_fog := Color(0.05, 0.068, 0.12)
var _fx: Node3D = null
var _mist: Array[MeshInstance3D] = []
var _flies: CPUParticles3D = null
var _dust: Variant = null # CPUParticles3D on phones, GPUParticles3D on PC
var _sqd_ref: Node = null
var _sqd_at: int = -5000
var _sun_light: DirectionalLight3D = null
var _fog = null                # [P2-02] FogCards node (untyped: created in _build_fx)
var _char_shadows := false     # [P2-02] real character shadows on: no guest blobs


static func refresh(tree: SceneTree) -> void:
	for n in tree.root.find_children("Atmosphere", "Node", true, false):
		n.call("apply_tier")


func _ready() -> void:
	name = "Atmosphere"
	var we := _find_env()
	if we == null:
		return
	env = we.environment
	fplus = RenderingServer.get_current_rendering_method() == "forward_plus"
	_install_sky()
	apply_tier()
	_cur = (ZONES["colony"] as Dictionary).duplicate()
	_fx = Node3D.new()
	_fx.name = "AtmosphereFX"
	add_child(_fx)
	_build_fx.call_deferred()
	if fplus:
		# Forward+ lights in linear space: the same lamp energy reads ~1.8x brighter than on Compatibility (where the
		# game was tuned). Lamps are scaled once as they enter the tree; the player's torch and the car lights are not.
		for n in get_tree().root.find_children("*", "Light3D", true, false):
			_tame(n)
		get_tree().node_added.connect(_tame)


const FPLUS_LAMP := 0.55

func _tame(n: Node) -> void:
	if not (n is OmniLight3D or n is SpotLight3D) or n.has_meta("atm_tamed"):
		return
	n.set_meta("atm_tamed", true)
	var path := String(n.get_path()).to_lower()
	if path.contains("player") or path.contains("flashlight") or path.contains("torch") or path.contains("head") or path.contains("car") or path.contains("wagon"):
		return
	# a light that is created and THEN given its energy would be missed: scale on the next frame too
	(func() -> void:
		if is_instance_valid(n):
			(n as Light3D).light_energy *= FPLUS_LAMP).call_deferred()


func _find_env() -> WorldEnvironment:
	var p := get_parent()
	if p != null:
		var we := p.get_node_or_null("Environment") as WorldEnvironment
		if we != null:
			return we
	for n in get_tree().root.find_children("*", "WorldEnvironment", true, false):
		return n as WorldEnvironment
	return null


func _gs() -> GDScript:
	return load(GS) as GDScript


func _tier() -> int:
	var cfg: Dictionary = _gs().call("load_cfg")
	var pr := int(cfg.get("preset", 2))
	if pr >= 0 and pr <= 3:
		return pr
	return clampi(int(cfg.get("tier", 2)), 0, 3)   # Custom: the tier of the last preset picked


## The Accessibility brightness value (1.0 = neutral). Read here so every apply_tier keeps the player's choice.
func _brightness() -> float:
	var a := get_tree().root.get_node_or_null("A11y") if is_inside_tree() else null
	var v: Variant = a.get("brightness") if a != null else null
	return clampf(float(v), 0.5, 1.8) if v != null else 1.0


func _install_sky() -> void:
	if env.sky == null or not ResourceLoader.exists(SKY_SHADER):
		return
	var old := env.sky.sky_material as ShaderMaterial
	var mat := ShaderMaterial.new()
	mat.shader = load(SKY_SHADER)
	if old != null and old.get_shader_parameter("moon_dir") != null:
		mat.set_shader_parameter("moon_dir", old.get_shader_parameter("moon_dir"))
	mat.set_shader_parameter("moon_dir", MOON_DIR.normalized())   # [21 Nov] the sky's moon and the moonlight agree
	env.sky.sky_material = mat
	env.sky.radiance_size = Sky.RADIANCE_SIZE_64
	env.sky.process_mode = Sky.PROCESS_MODE_INCREMENTAL if fplus else Sky.PROCESS_MODE_QUALITY


## The tier bundle. Called at start and after any graphics change.
func apply_tier() -> void:
	if env == null:
		return
	tier = _tier()
	mobile = bool(_gs().call("is_mobile"))
	var mat := env.sky.sky_material as ShaderMaterial if env.sky != null else null
	if mat != null:
		# [20 Nov perf] phones: star layers / cloud octaves of quality 1 at most (the sky runs ~20 noise calls per pixel)
		mat.set_shader_parameter("quality", mini(tier, 1) if mobile else tier)
	# filmic tonemap: AgX keeps the lamps from clipping to flat white and the dark from going muddy
	env.tonemap_mode = Environment.TONE_MAPPER_AGX
	env.tonemap_exposure = 1.3
	env.tonemap_white = 6.0
	# bloom: lamps, emissive signs and the moon
	# [P1-18] phones: glow only on Ultra (three levels), it copies the frame on Mali
	var glow_on := tier >= (3 if mobile else 1)
	env.glow_enabled = glow_on
	if glow_on:
		env.glow_intensity = 0.55
		env.glow_strength = 1.0
		env.glow_bloom = 0.02
		env.glow_hdr_threshold = 0.95
		env.glow_hdr_scale = 2.0
		env.glow_blend_mode = Environment.GLOW_BLEND_MODE_SOFTLIGHT
		for i in 7:
			env.set_glow_level(i, 1.0 if i in [2, 3, 4] else (0.5 if i == 5 else 0.0))
	# colour grade: a little contrast, a little less colour (night vision is desaturated)
	# [P1-18] brightness is this Environment adjustment (the one post pass), on every renderer
	var br := _brightness()
	env.adjustment_enabled = tier >= 1 or absf(br - 1.0) > 0.01
	env.adjustment_contrast = 1.07
	env.adjustment_saturation = 0.86
	env.adjustment_brightness = br
	# contact shadows in corners and under furniture (Forward+ only: GL Compatibility has no SSAO)
	var ssao_on := fplus and tier >= 2
	env.ssao_enabled = ssao_on
	if ssao_on:
		env.ssao_radius = 1.1
		env.ssao_intensity = 1.8
		env.ssao_power = 1.4
		env.ssao_detail = 0.5
		env.ssao_horizon = 0.06
		env.ssao_light_affect = 0.15
	# Forward+ only: volumetric fog (torch beams, lamp halos), bounce light, reflections
	if fplus:
		env.volumetric_fog_enabled = tier >= 2
		if tier >= 2:
			env.volumetric_fog_albedo = Color(0.62, 0.66, 0.74)
			env.volumetric_fog_emission = Color(0.010, 0.013, 0.020)   # moonlit haze: glows faintly, never just a dark veil
			env.volumetric_fog_emission_energy = 1.0
			env.volumetric_fog_anisotropy = 0.55
			env.volumetric_fog_length = 64.0 if tier >= 3 else 40.0
			env.volumetric_fog_detail_spread = 2.0
			env.volumetric_fog_ambient_inject = 0.6
			env.volumetric_fog_sky_affect = 0.0
			env.volumetric_fog_temporal_reprojection_enabled = true
		env.ssil_enabled = tier >= 3
		if tier >= 3:
			env.ssil_radius = 4.0
			env.ssil_intensity = 0.8
		env.ssr_enabled = tier >= 3
		if tier >= 3:
			env.ssr_max_steps = 48
			env.ssr_fade_in = 0.2
			env.ssr_fade_out = 2.0
			env.ssr_depth_tolerance = 0.3
	env.fog_enabled = true
	# the cost knobs of the screen-space effects, by tier (half resolution below Ultra)
	RenderingServer.environment_set_ssao_quality(RenderingServer.ENV_SSAO_QUALITY_MEDIUM if tier >= 3 else RenderingServer.ENV_SSAO_QUALITY_LOW, tier < 3, 0.5, 2, 50.0, 300.0)
	if fplus:
		RenderingServer.environment_set_ssil_quality(RenderingServer.ENV_SSIL_QUALITY_LOW, true, 0.5, 2, 50.0, 300.0)
		RenderingServer.environment_set_volumetric_fog_volume_size(64 if tier >= 3 else 48, 64 if tier >= 3 else 40)
		RenderingServer.environment_set_volumetric_fog_filter_active(tier >= 3)
	if _fx != null:
		_apply_fx_tier()
	var ind := _is_indoors()
	_indoor = 1.0 if ind else _indoor   # a load inside the house starts indoors (no moonlit walls for the first second)
	_sync_moonlight(ind)


func _sync_moonlight(indoor_now: bool) -> void:
	if _sun_light == null or not is_instance_valid(_sun_light):
		if get_tree() != null and get_tree().root != null:
			_sun_light = get_tree().root.find_child("Sunlight", true, false) as DirectionalLight3D
	if _sun_light == null or not _sun_light.is_inside_tree():
		return
	_sun_light.global_basis = Basis.looking_at((-MOON_DIR).normalized(), Vector3.UP)
	# [21 Nov] "no moonlight on the drive": outdoors on the phone renderer the moon lights the road and the tree line
	# (1.8x the scene value, cold blue); indoors it stays the scene's own
	if not _sun_light.has_meta("moon_base"):
		_sun_light.set_meta("moon_base", _sun_light.light_energy)
	var mb := float(_sun_light.get_meta("moon_base"))
	# [21 Nov] indoors the moon casts no shadow (off for cost, and never on phones), so at full strength it lit every
	# wall through the roof: measured at the dinner table it was the biggest light on the walls (0.55 luminance, brighter
	# than Chachu's face) and flattened the house into a sitcom set. Indoors it is a faint cool spill (0.2), eased with
	# the indoor blend so walking through the door does not pop.
	# In the blackout the moon through the windows is the house's light: at 0.2 the PC blackout read pure black (kitchen
	# 0.000 mean luminance, measured), and the route must stay readable without the torch.
	var outdoor_k := 1.8 if not fplus else 1.0
	var indoor_k := 0.55 if bool(Engine.get_meta("blackout_active", false)) else 0.2
	_sun_light.light_energy = mb * lerpf(outdoor_k, indoor_k, clampf(_indoor, 0.0, 1.0))
	_sun_light.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
	_sun_light.directional_shadow_max_distance = 90.0 if tier >= 3 else 65.0
	_sun_light.shadow_blur = 2.4 if tier >= 3 else 1.8
	_sun_light.shadow_bias = 0.03
	var cfg: Dictionary = _gs().call("load_cfg")
	var sh_on := int(cfg.get("shadows", 2)) > 0
	var allow_sun := fplus and not mobile and tier >= 2 and not indoor_now and sh_on
	_sun_light.set_meta("atm_indoor_off", indoor_now)
	_sun_light.set_meta("gs_shadow_orig", fplus and not mobile and tier >= 2 and sh_on)
	_sun_light.shadow_enabled = allow_sun


func _process(delta: float) -> void:
	if env == null:
		return
	_tick -= delta
	if _tick <= 0.0:
		_tick = 0.5
		zone = _zone()
		var indoor_now := _is_indoors()
		_indoor = lerpf(_indoor, 1.0 if indoor_now else 0.0, 0.6)
		_sync_moonlight(indoor_now)
		_sync_blobs()   # [P2-02] guests can spawn at any time: checked every 0.5 s
	var target: Dictionary = ZONES[zone]
	# [priority 18 Nov, task 1] the first processed frame is already at this zone's settled exposure instead of ramping
	# up from the colony value (the "ground goes black" report). Later zone changes still blend as before.
	if _first_zone:
		_first_zone = false
		_cur = (target as Dictionary).duplicate()
	var k := clampf(delta * 0.6, 0.0, 1.0)
	if _view_scale <= 0.0:
		_view_scale = float((load(GS) as GDScript).call("view_scale"))
	for key in ["begin", "end", "hfog", "vol", "clouds", "exp"]:
		var tv: float = float(target[key]) * (_view_scale if key == "end" else 1.0)
		_cur[key] = lerpf(float(_cur.get(key, tv)), tv, k)
	_cur["col"] = (_cur.get("col", target["col"]) as Color).lerp(target["col"], k)
	# depth fog only while nobody else (weather event, an ending) has taken it over
	var ours := env.fog_light_color.is_equal_approx(_our_fog) or env.fog_light_color.r < 0.12
	if ours:
		_our_fog = (_cur["col"] as Color) if fplus else (_cur["col"] as Color) * 1.35
		env.fog_light_color = _our_fog
		env.fog_depth_begin = float(_cur["begin"])
		env.fog_depth_end = float(_cur["end"])
	env.tonemap_exposure = float(_cur["exp"]) * (1.0 if fplus else 1.12)   # Compatibility read near-black on the road
	# a faint sky / moon fill outdoors so the wet road reads as dark grey, not black (Compatibility has no volumetric
	# fog or GI to lift it); indoors the rooms keep their own low ambient
	if not fplus:
		env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
		env.ambient_light_energy = lerpf(0.45, 0.12, _indoor)
	var ground := _ground_y()
	env.fog_height = ground + 1.2
	# Compatibility fogs in sRGB space: the same density reads much thicker (and darker) there
	env.fog_height_density = float(_cur["hfog"]) * (1.0 - _indoor * 0.8) * (1.0 if fplus else 0.35)
	if fplus and env.volumetric_fog_enabled:
		env.volumetric_fog_density = float(_cur["vol"]) * (0.45 if _indoor > 0.5 else 1.0)
	var mat := env.sky.sky_material as ShaderMaterial if env.sky != null else null
	if mat != null:
		var storm_on := bool(Engine.get_meta("storm_active", false))
		mat.set_shader_parameter("cloud_cover", maxf(float(_cur["clouds"]), 0.93) if storm_on else float(_cur["clouds"]))
		mat.set_shader_parameter("storm", 1.0 if storm_on else 0.0)
		mat.set_shader_parameter("fog_col", env.fog_light_color)
	_apply_dawn()
	_tick_fx()


## The morning after (dawn_epilogue.gd, Engine meta "dawn" 0..1): the rain is over, an overcast grey-blue morning - the
## sky closes over, fog and ambient go pale, the exposure opens up. Applied on top of the zone values every frame.
var _dawn_sky: ProceduralSkyMaterial = null
var _night_sky: Material = null

func _apply_dawn() -> void:
	var dawn := clampf(float(Engine.get_meta("dawn", 0.0)), 0.0, 1.0)
	if dawn <= 0.0:
		if _dawn_sky != null and env.sky != null and env.sky.sky_material == _dawn_sky:
			env.sky.sky_material = _night_sky
			_dawn_sky = null
		return
	env.tonemap_exposure *= lerpf(1.0, 1.15, dawn)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.05, 0.06, 0.1).lerp(Color(0.56, 0.6, 0.68), dawn)
	env.ambient_light_energy = lerpf(env.ambient_light_energy, lerpf(0.6, 0.32, _indoor), dawn)
	env.fog_light_color = _our_fog.lerp(Color(0.38, 0.41, 0.46), dawn)
	# no stars: an overcast morning sky in place of the night sky shader (the night one comes back if dawn ends)
	if env.sky != null and _dawn_sky == null:
		_night_sky = env.sky.sky_material
		_dawn_sky = ProceduralSkyMaterial.new()
		_dawn_sky.sky_top_color = Color(0.36, 0.4, 0.46)
		_dawn_sky.sky_horizon_color = Color(0.6, 0.6, 0.6)
		_dawn_sky.ground_horizon_color = Color(0.5, 0.5, 0.5)
		_dawn_sky.ground_bottom_color = Color(0.16, 0.17, 0.18)
		_dawn_sky.sun_angle_max = 0.0
		_dawn_sky.sky_cover_modulate = Color(0.7, 0.7, 0.72)
		env.sky.sky_material = _dawn_sky


func _player() -> Node3D:
	var cam := get_viewport().get_camera_3d()
	return cam


func _zone() -> String:
	var now_ms := Time.get_ticks_msec()
	if (_sqd_ref == null or not is_instance_valid(_sqd_ref)) and now_ms - _sqd_at >= 2000:
		_sqd_at = now_ms
		_sqd_ref = get_tree().root.find_child("StoryQuestDirector", true, false)
	if _sqd_ref != null and is_instance_valid(_sqd_ref):
		var cap = _sqd_ref.get("captive")
		if cap != null and is_instance_valid(cap) and bool(cap.get("active")):
			return "captive"
	var c := _player()
	if c == null:
		return zone
	var p := c.global_position
	return "colony" if Vector2(p.x, p.z).length() < 95.0 else "road"


func _ground_y() -> float:
	var c := _player()
	return c.global_position.y - 1.6 if c != null else 0.0


## A roof right above the camera = indoors (less fog, more dust).
func _is_indoors() -> bool:
	var c := _player()
	if c == null:
		return false
	# a roof AND walls (storm.gd): under the station canopy or a porch the moonlight keeps its shadows
	var ex: Array[RID] = []
	if c is CollisionObject3D:
		ex.append((c as CollisionObject3D).get_rid())
	return (load("res://scripts/world/storm.gd") as GDScript).call("is_enclosed", c.get_world_3d(), c.global_position, ex)


# ---- particles and mist ---------------------------------------------------------------------------------------------
func _build_fx() -> void:
	# fireflies: a few slow green-gold sparks near the ground, outdoors only
	_flies = CPUParticles3D.new()
	_flies.name = "Fireflies"
	_flies.amount = 36
	_flies.lifetime = 7.0
	_flies.preprocess = 7.0
	_flies.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	_flies.emission_box_extents = Vector3(11.0, 0.9, 11.0)
	_flies.direction = Vector3(0, 1, 0)
	_flies.spread = 180.0
	_flies.gravity = Vector3.ZERO
	_flies.initial_velocity_min = 0.03
	_flies.initial_velocity_max = 0.12
	_flies.local_coords = false
	var fq := QuadMesh.new()
	fq.size = Vector2(0.022, 0.022)
	var fm := StandardMaterial3D.new()
	fm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	fm.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	fm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	fm.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	fm.vertex_color_use_as_albedo = true
	fm.albedo_color = Color(0.82, 1.0, 0.45) * 1.25
	# a soft round glow, never a hard square
	var glow := GradientTexture2D.new()
	glow.fill = GradientTexture2D.FILL_RADIAL
	glow.fill_from = Vector2(0.5, 0.5)
	glow.fill_to = Vector2(1.0, 0.5)
	glow.width = 32
	glow.height = 32
	var gg := Gradient.new()
	gg.set_color(0, Color(1, 1, 1, 1))
	gg.add_point(0.35, Color(1, 1, 1, 0.45))
	gg.set_color(gg.get_point_count() - 1, Color(1, 1, 1, 0))
	glow.gradient = gg
	fm.albedo_texture = glow
	fq.material = fm
	_flies.mesh = fq
	var ramp := Gradient.new()
	ramp.set_color(0, Color(1, 1, 1, 0))
	ramp.add_point(0.15, Color(1, 1, 1, 1))
	ramp.add_point(0.3, Color(1, 1, 1, 0.1))
	ramp.add_point(0.55, Color(1, 1, 1, 0.9))
	ramp.add_point(0.7, Color(1, 1, 1, 0.0))
	ramp.set_color(ramp.get_point_count() - 1, Color(1, 1, 1, 0))
	_flies.color_ramp = ramp
	_flies.set_meta("psx_disable", true)
	_fx.add_child(_flies)
	# Dust only: Compatibility phones avoid GPU turbulence and shaded particles.
	var mobile_dust: bool = (load(GS) as GDScript).is_mobile()
	if mobile_dust:
		var cpu_dust: CPUParticles3D = CPUParticles3D.new()
		cpu_dust.amount = 40
		cpu_dust.lifetime = 10.0
		cpu_dust.preprocess = 1.0
		cpu_dust.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
		cpu_dust.emission_box_extents = Vector3(3.5, 1.6, 3.5)
		cpu_dust.gravity = Vector3(0, -0.004, 0)
		cpu_dust.initial_velocity_min = 0.0
		cpu_dust.initial_velocity_max = 0.03
		cpu_dust.direction = Vector3.UP
		cpu_dust.spread = 180.0
		_dust = cpu_dust
	else:
		var gpu_dust: GPUParticles3D = GPUParticles3D.new()
		gpu_dust.amount = 160
		gpu_dust.lifetime = 10.0
		gpu_dust.preprocess = 10.0
		var pm: ParticleProcessMaterial = ParticleProcessMaterial.new()
		pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
		pm.emission_box_extents = Vector3(3.5, 1.6, 3.5)
		pm.gravity = Vector3(0, -0.004, 0)
		pm.initial_velocity_min = 0.0
		pm.initial_velocity_max = 0.03
		pm.direction = Vector3.UP
		pm.spread = 180.0
		pm.turbulence_enabled = true
		pm.turbulence_noise_strength = 0.15
		pm.turbulence_noise_scale = 2.0
		gpu_dust.process_material = pm
		_dust = gpu_dust
	_dust.name = "Dust"
	_dust.local_coords = false
	var dq := QuadMesh.new()
	dq.size = Vector2(0.008, 0.008)
	var dm := StandardMaterial3D.new()
	dm.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	dm.albedo_color = Color(0.9, 0.86, 0.8)
	dm.roughness = 1.0
	dm.emission_enabled = false
	if mobile_dust:
		dm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	dq.material = dm
	if mobile_dust:
		(_dust as CPUParticles3D).mesh = dq
	else:
		(_dust as GPUParticles3D).draw_pass_1 = dq
	if not mobile_dust:
		(_dust as GPUParticles3D).visibility_aabb = AABB(Vector3(-5, -3, -5), Vector3(10, 6, 10))
	_dust.set_meta("psx_disable", true)
	_fx.add_child(_dust)
	# ground mist cards (no volumetric fog on this renderer / tier)
	var mq := QuadMesh.new()
	mq.size = Vector2(9.0, 2.6)
	var ms := ShaderMaterial.new()
	ms.shader = _mist_shader()
	mq.material = ms
	for i in 18:
		var mi := MeshInstance3D.new()
		mi.mesh = mq
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.set_meta("psx_disable", true)
		mi.set_instance_shader_parameter("seed", float(i) * 1.37)
		_fx.add_child(mi)
		_mist.append(mi)
	# [P2-02] cheap fog sheets at the windows and doors: the stand-in for volumetric fog (see _apply_fog_tier)
	_fog = FogCardsScript.new()
	_fog.name = "FogCards"
	_fx.add_child(_fog)
	_fog.setup(FogCardsScript.anchors(get_tree(), 8))
	_apply_fx_tier()


func _mist_shader() -> Shader:
	var sh := Shader.new()
	sh.code = """shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;
uniform sampler2D depth_tex : hint_depth_texture, filter_linear;
uniform vec3 tint : source_color = vec3(0.30, 0.34, 0.42);
uniform float strength = 0.22;
instance uniform float seed = 0.0;
float h(vec2 p){ return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float n(vec2 p){ vec2 i = floor(p); vec2 f = fract(p); f = f*f*(3.0-2.0*f);
	return mix(mix(h(i), h(i+vec2(1,0)), f.x), mix(h(i+vec2(0,1)), h(i+vec2(1,1)), f.x), f.y); }
void vertex(){ // face the camera around Y only (a standing sheet of mist)
	vec3 cam = (INV_VIEW_MATRIX * vec4(0,0,0,1)).xyz;
	vec3 wpos = (MODEL_MATRIX * vec4(0,0,0,1)).xyz;
	vec3 fwd = normalize(vec3(cam.x - wpos.x, 0.0, cam.z - wpos.z));
	vec3 right = normalize(cross(vec3(0,1,0), fwd));
	vec3 world = wpos + right * VERTEX.x + vec3(0,1,0) * VERTEX.y;
	VERTEX = (inverse(MODEL_MATRIX) * vec4(world, 1.0)).xyz;
}
void fragment(){
	vec2 uv = UV * vec2(2.5, 1.0) + vec2(TIME * 0.012 + seed, seed * 0.3);
	float m = n(uv * 2.0) * 0.6 + n(uv * 4.3) * 0.3 + n(uv * 9.1) * 0.1;
	float shape = smoothstep(0.0, 0.35, UV.y) * smoothstep(1.0, 0.25, UV.y) * smoothstep(0.0, 0.2, UV.x) * smoothstep(1.0, 0.8, UV.x);
	float depth = texture(depth_tex, SCREEN_UV).r;
#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
	vec4 ndc = vec4(SCREEN_UV * 2.0 - 1.0, depth * 2.0 - 1.0, 1.0);
#else
	vec4 ndc = vec4(SCREEN_UV * 2.0 - 1.0, depth, 1.0);
#endif
	vec4 v = INV_PROJECTION_MATRIX * ndc; v.xyz /= v.w;
	float soft = clamp((VERTEX.z - v.z) / 1.5, 0.0, 1.0);          // fade where it meets geometry
	float near = smoothstep(1.0, 5.0, -VERTEX.z);                  // and right in front of the camera
	ALBEDO = tint;
	ALPHA = clamp(m * shape * soft * near * strength * 2.0, 0.0, 1.0);
}
"""
	return sh


func _apply_fx_tier() -> void:
	# [20 Nov] no floating specks anywhere (the developer: the particles are "bad and annoying"): fireflies and dust are
	# never shown; the ground mist cards (fog, not specks) stay
	if _flies != null:
		_flies.emitting = false
		_flies.visible = false
		_flies.amount = 8 if tier == 1 else (12 if tier == 2 else 18)
	if _dust != null:
		_dust.emitting = false
		_dust.visible = false
		_dust.amount = (40 if tier == 2 else 60) if _dust is CPUParticles3D else (90 if tier == 2 else 180)
	var mist_on := tier >= 1 and not (fplus and tier >= 2)
	_mist_count = 0 if not mist_on else (10 if tier == 1 else 18)
	for i in _mist.size():
		_mist[i].visible = i < _mist_count
	_apply_fog_tier()
	_apply_blob_tier()


## [P2-02] Cheap fog sheets at the windows and doors where the real volumetric fog is off. 0 on Forward+ volumetric
## tiers, 2 / 4 / 6 sheets on Low / Medium / High. Reduce Motion stops their drift (they never flash).
func _apply_fog_tier() -> void:
	if _fog == null:
		return
	var cards := 0 if (fplus and tier >= 2) else (2 if tier == 0 else (4 if tier == 1 else 6))
	var a11y = get_tree().root.get_node_or_null("A11y") if is_inside_tree() else null
	var rm: bool = a11y != null and a11y.get("reduce_motion") == true
	_fog.set_tier(cards, rm, 0.12 if mobile else 0.09)


## [P2-02] Blob shadows under the guests, only where there are no real character shadows (phones, Compatibility,
## shadows off). Real shadows on Forward+ High and up keep their own.
func _apply_blob_tier() -> void:
	var cfg: Dictionary = _gs().call("load_cfg")
	var sh_on := int(cfg.get("shadows", 2)) > 0
	_char_shadows = fplus and not mobile and tier >= 2 and sh_on
	_sync_blobs()


func _sync_blobs() -> void:
	if _fx == null or not is_inside_tree():
		return
	if _char_shadows:
		for b in _fx.get_children():
			if b.get_script() == BlobShadowScript:
				b.queue_free()
		return
	for g in get_tree().get_nodes_in_group("guest"):
		if not (g is Node3D):
			continue
		var key := "Blob_%d" % g.get_instance_id()
		if _fx.get_node_or_null(key) != null:
			continue
		var b = BlobShadowScript.new()
		b.name = key
		b.target = g
		_fx.add_child(b)


var _mist_t := 0.0
var _mist_count := 0

func _tick_fx() -> void:
	var c := _player()
	if c == null or _fx == null:
		return
	var p := c.global_position
	var outdoor := _indoor < 0.5
	if _flies != null and _flies.visible:
		_flies.global_position = Vector3(p.x, _ground_y() + 0.8, p.z)
		# only where they belong: the forest road and the overgrown captive yard - not the colony streets or indoors
		_flies.emitting = outdoor and (zone == "road" or zone == "captive") and not bool(Engine.get_meta("storm_active", false))   # no fireflies in a downpour
	if _dust != null and _dust.visible:
		_dust.global_position = p
	# mist cards: a ring around the player outdoors, re-placed as he walks
	_mist_t -= get_process_delta_time()
	if _mist_t > 0.0:
		return
	_mist_t = 1.0
	var gy := _ground_y()
	for i in _mist.size():
		var mi := _mist[i]
		mi.visible = i < _mist_count and outdoor
		if not mi.visible:
			continue
		var ang := float(i) * 2.39996
		var r := 8.0 + float(i % 6) * 4.0
		var want := Vector3(p.x + cos(ang) * r, gy + 0.6, p.z + sin(ang) * r)
		if mi.global_position.distance_to(want) > 6.0:
			mi.global_position = want
