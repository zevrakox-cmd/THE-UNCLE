extends Node
class_name MoreParticles
## MoreParticles — five additional particle effects layered on top of the
## existing atmosphere / ambient system:
##
##   1. Cigarette smoke — a thin trail of grey wisps rising from an ashtray
##      on the living-room side table. The trail curls slowly, with longer
##      lifetime than the kettle steam so it reads as a single lit cigarette
##      still smouldering when the player walks in.
##   2. Dust in flashlight — slow white motes that only appear when the
##      player's flashlight is on AND the player is within range. They
##      spawn at the flashlight's source and drift on its cone axis so
##      the player reads them as being lit by the beam, not by the room.
##   3. Fire embers — bright orange sparks rising from a fireplace in the
##      living room. Sparks have a strong upward initial velocity + drag,
##      fade from yellow to red to dark orange, and pulse amount_ratio
##      with a long sine so the fire reads as a low log burn.
##   4. Snow — white flakes drifting down across the backyard / back porch
##      area. Larger and slower than the dust, with a strong horizontal
##      swirl. Only emitted after the rain kicks in (Night.elapsed >
##      1800s) so the player sees the weather transition.
##   5. Ash — grey flecks falling from above the living room, simulating
##      fine ash drifting down from ceiling damage in the upstairs
##      bedroom. They have a slow downward velocity + sideways drift, low
##      alpha, and only become visible when the flashlight is on.
##
## All five systems are gated by Night.survived (existing pattern) so the
## post-game state stays quiet.

const ROOM := 4.0  # RoomBuilder.ROOM_SIZE

# --- 1. Cigarette smoke ---------------------------------------------------
# Ashtray sits on the living-room side table, which is near the candle at
# (ROOM*2.0, 1.05, ROOM*1.65). We offset the ashtray ~0.25m east of the
# candle so the two lights don't visually merge.
const CIGARETTE_POS := Vector3(ROOM * 2.0 + 0.25, 1.07, ROOM * 1.65)
const CIGARETTE_PARTICLE_COUNT := 14
const CIGARETTE_LIFETIME := 4.5

# --- 2. Dust in flashlight -----------------------------------------------
# A second dust system that lives at the camera and only emits while the
# flashlight is on + the player is in any room. We reparent it to the
# camera lazily (same pattern as Atmosphere.steam_breath).
const FLASH_DUST_PARTICLE_COUNT := 18
const FLASH_DUST_LIFETIME := 1.8

# --- 3. Fire embers -------------------------------------------------------
# Fireplace against the north wall of the living room. Centre at
# (ROOM*2.0, 0.6, ROOM*1.05) — the embers shoot up from inside the
# firebox and curl out over the mantel.
const FIRE_POS := Vector3(ROOM * 2.0, 0.55, ROOM * 1.05)
const FIRE_PARTICLE_COUNT := 26
const FIRE_LIFETIME := 2.2
const FIRE_PULSE_PERIOD := 4.5  # seconds per "log pop" cycle

# --- 4. Snow --------------------------------------------------------------
# Backyard / back porch is the south-east cell of the ground floor
# footprint (x in [ROOM*5, ROOM*6], z in [ROOM*1, ROOM*2]). The emitter
# is high in the air above this cell and the snow drifts down. We also
# turn it on only after the rain kicks in (see _tick_snow).
const SNOW_POS := Vector3(ROOM * 5.5, 4.5, ROOM * 1.5)
const SNOW_PARTICLE_COUNT := 80
const SNOW_LIFETIME := 5.5
const SNOW_DRIFT := Vector3(0.6, 0.0, 0.3)  # base drift in m/s

# --- 5. Ash ---------------------------------------------------------------
# Ceiling damage over the living room — flecks fall from above the candle
# area, with a slight sideways drift. They only become visible when the
# flashlight is on (so they read as caught in the beam).
const ASH_POS := Vector3(ROOM * 2.2, 3.0, ROOM * 1.5)
const ASH_PARTICLE_COUNT := 30
const ASH_LIFETIME := 4.0
const ASH_DETECT_RANGE := 7.5

# State ----------------------------------------------------------------------

# 1. Cigarette smoke
var _cig_emitter: GPUParticles3D = null

# 2. Flashlight dust
var _flash_dust_emitter: GPUParticles3D = null
var _flash_dust_attached_to_cam: bool = false
var _flash_cam: Camera3D = null

# 3. Fire embers
var _fire_emitter: GPUParticles3D = null
var _fire_light: OmniLight3D = null
var _fire_light_noise_t: float = 0.0
const FIRE_LIGHT_BASE_ENERGY := 0.9
const FIRE_LIGHT_COLOR := Color(1.0, 0.5, 0.18)

# 4. Snow
var _snow_emitter: GPUParticles3D = null
var _snow_acc: float = 0.0
const SNOW_POLL_INTERVAL := 0.5

# 5. Ash
var _ash_emitter: GPUParticles3D = null
var _ash_visible_cached: bool = false
var _ash_poll_acc: float = 0.0
const ASH_POLL_INTERVAL := 0.4

func _ready() -> void:
	set_process(false)
	return

func _initialize() -> void:
	_build_cigarette_smoke()
	_build_flashlight_dust()
	_build_fire_embers()
	_build_snow()
	_build_ash()
	print("[MoreParticles] 5 particle effects built")

# --- 1. Cigarette smoke ---------------------------------------------------
## A thin, slow trail of wisps rising from the ashtray. Long lifetime +
## strong upward velocity + spread = a smoke wisp that curls visibly
## above the table instead of disappearing in a frame.
func _build_cigarette_smoke() -> void:
	_cig_emitter = GPUParticles3D.new()
	_cig_emitter.name = "CigaretteSmoke"
	_cig_emitter.amount = CIGARETTE_PARTICLE_COUNT
	_cig_emitter.lifetime = CIGARETTE_LIFETIME
	_cig_emitter.preprocess = 1.5
	_cig_emitter.explosiveness = 0.0
	_cig_emitter.randomness = 0.85
	_cig_emitter.fixed_fps = 24
	_cig_emitter.local_coords = false
	_cig_emitter.emitting = true
	_cig_emitter.one_shot = false
	_cig_emitter.visibility_aabb = AABB(Vector3(-0.4, -0.2, -0.4), Vector3(0.8, 2.0, 0.8))
	_cig_emitter.position = CIGARETTE_POS
	var mat := ParticleProcessMaterial.new()
	mat.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_POINT
	mat.direction = Vector3(0, 1, 0)
	mat.spread = 22.0
	mat.initial_velocity_min = 0.18
	mat.initial_velocity_max = 0.32
	mat.gravity = Vector3(0, 0.04, 0)  # slight buoyancy
	mat.scale_min = 0.04
	mat.scale_max = 0.10
	mat.color = Color(0.78, 0.78, 0.78, 1.0)
	mat.color_ramp = _build_smoke_alpha_ramp()
	_cig_emitter.process_material = mat
	var quad := QuadMesh.new()
	quad.size = Vector2(0.08, 0.08)
	var dm := StandardMaterial3D.new()
	dm.albedo_color = Color(0.78, 0.78, 0.78, 0.55)
	dm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	dm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	dm.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	_cig_emitter.draw_pass_1 = quad
	_cig_emitter.material_override = dm
	_attach_to_room_builder(_cig_emitter)

func _build_smoke_alpha_ramp() -> GradientTexture1D:
	var g := Gradient.new()
	g.add_point(0.0, Color(0.78, 0.78, 0.78, 0.0))
	g.add_point(0.15, Color(0.78, 0.78, 0.78, 0.55))
	g.add_point(0.6, Color(0.78, 0.78, 0.78, 0.40))
	g.add_point(1.0, Color(0.78, 0.78, 0.78, 0.0))
	var gt := GradientTexture1D.new()
	gt.gradient = g
	return gt

func _tick_cigarette_smoke(_delta: float) -> void:
	if _cig_emitter == null or not is_instance_valid(_cig_emitter):
		return
	if Night and Night.survived:
		if _cig_emitter.emitting:
			_cig_emitter.emitting = false
		return
	if not _cig_emitter.emitting:
		_cig_emitter.emitting = true

# --- 2. Dust in flashlight ------------------------------------------------
## A short-lived dust emitter that we reparent to the player's camera so
## the motes spawn at the flashlight source and drift forward along the
## camera's -Z. We only enable emission when the flashlight is on so the
## dust reads as being lit by the beam, not as ambient room motes.
func _build_flashlight_dust() -> void:
	_flash_dust_emitter = GPUParticles3D.new()
	_flash_dust_emitter.name = "FlashlightDust"
	_flash_dust_emitter.amount = FLASH_DUST_PARTICLE_COUNT
	_flash_dust_emitter.lifetime = FLASH_DUST_LIFETIME
	_flash_dust_emitter.preprocess = 0.2
	_flash_dust_emitter.explosiveness = 0.0
	_flash_dust_emitter.randomness = 0.6
	_flash_dust_emitter.fixed_fps = 30
	_flash_dust_emitter.local_coords = true
	_flash_dust_emitter.emitting = false
	_flash_dust_emitter.one_shot = false
	_flash_dust_emitter.visibility_aabb = AABB(Vector3(-0.6, -0.6, -1.5), Vector3(1.2, 1.2, 3.0))
	var mat := ParticleProcessMaterial.new()
	mat.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_SPHERE
	mat.emission_sphere_radius = 0.04
	mat.direction = Vector3(0, 0, -1)  # forward along the camera -Z
	mat.spread = 30.0
	mat.initial_velocity_min = 0.4
	mat.initial_velocity_max = 0.9
	mat.gravity = Vector3(0, -0.05, 0)  # very gentle settle
	mat.scale_min = 0.006
	mat.scale_max = 0.015
	mat.color = Color(1.0, 0.97, 0.88, 1.0)
	mat.color_ramp = _build_flash_dust_alpha_ramp()
	_flash_dust_emitter.process_material = mat
	var quad := QuadMesh.new()
	quad.size = Vector2(0.012, 0.012)
	var dm := StandardMaterial3D.new()
	dm.albedo_color = Color(1.0, 0.97, 0.88, 0.75)
	dm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	dm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	dm.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	_flash_dust_emitter.draw_pass_1 = quad
	_flash_dust_emitter.material_override = dm
	# Stash on self; reparent to the camera lazily in _process.
	add_child(_flash_dust_emitter)
	_flash_dust_emitter.position = Vector3(0, 0, -0.35)

func _build_flash_dust_alpha_ramp() -> GradientTexture1D:
	var g := Gradient.new()
	g.add_point(0.0, Color(1.0, 0.97, 0.88, 0.0))
	g.add_point(0.15, Color(1.0, 0.97, 0.88, 0.85))
	g.add_point(0.7, Color(1.0, 0.97, 0.88, 0.45))
	g.add_point(1.0, Color(1.0, 0.97, 0.88, 0.0))
	var gt := GradientTexture1D.new()
	gt.gradient = g
	return gt

func _ensure_flash_dust_parented_to_cam() -> void:
	if _flash_dust_attached_to_cam:
		return
	if Game == null or Game.player == null:
		return
	var cam: Camera3D = Game.player.get_node_or_null("Head/Camera3D") as Camera3D
	if cam == null:
		return
	if _flash_dust_emitter.get_parent() != cam:
		var xform: Transform3D = _flash_dust_emitter.global_transform
		_flash_dust_emitter.get_parent().remove_child(_flash_dust_emitter)
		cam.add_child(_flash_dust_emitter)
		_flash_dust_emitter.global_transform = xform
		# Local: just in front of the camera so the motes spawn inside the
		# flashlight cone and drift forward.
		_flash_dust_emitter.position = Vector3(0.0, -0.04, -0.30)
	_flash_cam = cam
	_flash_dust_attached_to_cam = true

func _tick_flashlight_dust(_delta: float) -> void:
	if _flash_dust_emitter == null:
		return
	_ensure_flash_dust_parented_to_cam()
	if _flash_cam == null:
		return
	if Night and Night.survived:
		_flash_dust_emitter.emitting = false
		return
	var player = Game.player if Game else null
	if player == null:
		return
	if not player.has_method("is_flashlight_on"):
		return
	var want: bool = player.is_flashlight_on()
	if _flash_dust_emitter.emitting != want:
		_flash_dust_emitter.emitting = want

# --- 3. Fire embers -------------------------------------------------------
## Bright orange sparks rising from a fireplace. We pair the GPU emitter
## with a small OmniLight3D that flickers on a slow noise so the room
## reads as having a fire going — without paying for a real Shadow.
func _build_fire_embers() -> void:
	_fire_emitter = GPUParticles3D.new()
	_fire_emitter.name = "FireEmbers"
	_fire_emitter.amount = FIRE_PARTICLE_COUNT
	_fire_emitter.lifetime = FIRE_LIFETIME
	_fire_emitter.preprocess = 1.5
	_fire_emitter.explosiveness = 0.0
	_fire_emitter.randomness = 0.9
	_fire_emitter.fixed_fps = 30
	_fire_emitter.local_coords = false
	_fire_emitter.emitting = true
	_fire_emitter.one_shot = false
	_fire_emitter.visibility_aabb = AABB(Vector3(-0.6, -0.2, -0.6), Vector3(1.2, 2.4, 1.2))
	_fire_emitter.position = FIRE_POS
	var mat := ParticleProcessMaterial.new()
	mat.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	mat.emission_box_extents = Vector3(0.12, 0.05, 0.08)
	mat.direction = Vector3(0, 1, 0)
	mat.spread = 18.0
	mat.initial_velocity_min = 0.5
	mat.initial_velocity_max = 0.95
	mat.gravity = Vector3(0, -0.18, 0)  # drag — sparks slow as they rise
	mat.scale_min = 0.012
	mat.scale_max = 0.028
	mat.color = Color(1.0, 0.7, 0.25, 1.0)
	mat.color_ramp = _build_ember_color_ramp()
	_fire_emitter.process_material = mat
	var quad := QuadMesh.new()
	quad.size = Vector2(0.025, 0.025)
	var dm := StandardMaterial3D.new()
	dm.albedo_color = Color(1.0, 0.75, 0.30, 0.9)
	dm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	dm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	dm.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	dm.emission_enabled = true
	dm.emission = Color(1.0, 0.55, 0.20)
	dm.emission_energy_multiplier = 1.6
	_fire_emitter.draw_pass_1 = quad
	_fire_emitter.material_override = dm
	_attach_to_room_builder(_fire_emitter)
	# Companion flicker light — same pattern as the candle in atmosphere.gd
	# but tuned to a fire's longer, calmer flicker.
	_fire_light = OmniLight3D.new()
	_fire_light.name = "FireLight"
	_fire_light.position = FIRE_POS + Vector3(0, 0.15, 0)
	_fire_light.light_color = FIRE_LIGHT_COLOR
	_fire_light.light_energy = FIRE_LIGHT_BASE_ENERGY
	_fire_light.omni_range = 3.8
	_fire_light.shadow_enabled = false
	_fire_light.light_bake_mode = Light3D.BAKE_DISABLED
	_attach_to_room_builder(_fire_light)
	_fire_light_noise_t = randf() * 100.0

func _build_ember_color_ramp() -> GradientTexture1D:
	var g := Gradient.new()
	# Sparks fade from hot yellow -> orange -> dim red -> black as they cool.
	g.add_point(0.0, Color(1.0, 0.95, 0.55, 1.0))
	g.add_point(0.25, Color(1.0, 0.7, 0.25, 0.95))
	g.add_point(0.6, Color(0.95, 0.35, 0.12, 0.7))
	g.add_point(1.0, Color(0.15, 0.05, 0.02, 0.0))
	var gt := GradientTexture1D.new()
	gt.gradient = g
	return gt

func _tick_fire_embers(delta: float) -> void:
	if _fire_emitter == null or not is_instance_valid(_fire_emitter):
		return
	if Night and Night.survived:
		# Once the night is survived, the fire goes out.
		if _fire_emitter.emitting:
			_fire_emitter.emitting = false
		if _fire_light != null and is_instance_valid(_fire_light):
			_fire_light.light_energy = lerpf(_fire_light.light_energy, 0.0, clampf(delta * 2.0, 0.0, 1.0))
		return
	if not _fire_emitter.emitting:
		_fire_emitter.emitting = true
	# Slow breath: amount_ratio between 0.5 and 1.0 so the fire pops and
	# settles like a log catching + dying back.
	var t: float = Time.get_ticks_msec() / 1000.0
	var phase: float = t * TAU / FIRE_PULSE_PERIOD
	var k: float = 0.75 + 0.25 * sin(phase) + 0.10 * sin(phase * 2.7 + 0.5)
	_fire_emitter.amount_ratio = clampf(k, 0.5, 1.0)
	# Companion light flicker. Same compound-sine approach as the candle
	# in atmosphere.gd, but slower and with a wider range.
	if _fire_light != null and is_instance_valid(_fire_light):
		_fire_light_noise_t += delta
		var nt: float = _fire_light_noise_t
		var fk: float = (
			0.85
			+ 0.10 * sin(nt * 3.2)
			+ 0.06 * sin(nt * 5.7 + 1.1)
			+ 0.04 * sin(nt * 9.1)
		)
		# Occasional gust: every ~5s the fire pops down briefly.
		var gust: float = sin(nt * 0.21)
		if gust > 0.94:
			fk *= 0.7
		fk = clampf(fk, 0.55, 1.15)
		_fire_light.light_energy = FIRE_LIGHT_BASE_ENERGY * fk
		var c: Color = FIRE_LIGHT_COLOR.lerp(Color(1.0, 0.35, 0.10), 1.0 - fk)
		_fire_light.light_color = c

# --- 4. Snow --------------------------------------------------------------
## White flakes drifting down over the back porch / backyard cell. Slower
## + larger than the dust, with a sustained horizontal drift. Only emits
## after the rain kicks in (Night.elapsed > 1800s) so the player sees the
## weather ramp from rain to rain+snow.
func _build_snow() -> void:
	_snow_emitter = GPUParticles3D.new()
	_snow_emitter.name = "SnowDrift"
	_snow_emitter.amount = SNOW_PARTICLE_COUNT
	_snow_emitter.lifetime = SNOW_LIFETIME
	_snow_emitter.preprocess = 2.0
	_snow_emitter.explosiveness = 0.0
	_snow_emitter.randomness = 0.95
	_snow_emitter.fixed_fps = 24
	_snow_emitter.local_coords = false
	_snow_emitter.emitting = false  # gated on by rain timer
	_snow_emitter.one_shot = false
	_snow_emitter.visibility_aabb = AABB(Vector3(-1.6, -5.0, -1.6), Vector3(3.2, 6.0, 3.2))
	_snow_emitter.position = SNOW_POS
	var mat := ParticleProcessMaterial.new()
	mat.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	mat.emission_box_extents = Vector3(1.4, 0.1, 0.9)
	mat.direction = Vector3(0, -1, 0)
	mat.spread = 6.0
	mat.initial_velocity_min = 0.10
	mat.initial_velocity_max = 0.22
	mat.gravity = Vector3(SNOW_DRIFT.x, -0.6, SNOW_DRIFT.z)  # gravity + drift
	mat.scale_min = 0.018
	mat.scale_max = 0.040
	mat.color = Color(0.97, 0.98, 1.0, 1.0)
	mat.color_ramp = _build_snow_alpha_ramp()
	_snow_emitter.process_material = mat
	var quad := QuadMesh.new()
	quad.size = Vector2(0.035, 0.035)
	var dm := StandardMaterial3D.new()
	dm.albedo_color = Color(0.97, 0.98, 1.0, 0.92)
	dm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	dm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	dm.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	_snow_emitter.draw_pass_1 = quad
	_snow_emitter.material_override = dm
	_attach_to_room_builder(_snow_emitter)

func _build_snow_alpha_ramp() -> GradientTexture1D:
	var g := Gradient.new()
	g.add_point(0.0, Color(0.97, 0.98, 1.0, 0.0))
	g.add_point(0.1, Color(0.97, 0.98, 1.0, 0.9))
	g.add_point(0.85, Color(0.97, 0.98, 1.0, 0.85))
	g.add_point(1.0, Color(0.97, 0.98, 1.0, 0.0))
	var gt := GradientTexture1D.new()
	gt.gradient = g
	return gt

func _tick_snow(delta: float) -> void:
	if _snow_emitter == null or not is_instance_valid(_snow_emitter):
		return
	_snow_acc += delta
	if _snow_acc < SNOW_POLL_INTERVAL:
		return
	_snow_acc = 0.0
	if Night and Night.survived:
		if _snow_emitter.emitting:
			_snow_emitter.emitting = false
		return
	# Same gate as the rain in house_builder.gd: after 30 in-game minutes
	# (Night.elapsed > 1800s), turn snow on. Player sees the weather ramp.
	var want: bool = (Night != null and float(Night.elapsed) > 1800.0)
	if _snow_emitter.emitting != want:
		_snow_emitter.emitting = want

# --- 5. Ash ---------------------------------------------------------------
## Grey flecks falling from above the living room, simulating fine ash
## drifting down from upstairs ceiling damage. Visible only when the
## flashlight is on (so they read as caught in the beam), and polling the
## flashlight state at a slow rate to keep the cost down.
func _build_ash() -> void:
	_ash_emitter = GPUParticles3D.new()
	_ash_emitter.name = "AshFall"
	_ash_emitter.amount = ASH_PARTICLE_COUNT
	_ash_emitter.lifetime = ASH_LIFETIME
	_ash_emitter.preprocess = 1.5
	_ash_emitter.explosiveness = 0.0
	_ash_emitter.randomness = 0.85
	_ash_emitter.fixed_fps = 24
	_ash_emitter.local_coords = false
	_ash_emitter.emitting = true
	_ash_emitter.one_shot = false
	_ash_emitter.visibility_aabb = AABB(Vector3(-1.2, -3.2, -1.2), Vector3(2.4, 3.5, 2.4))
	_ash_emitter.position = ASH_POS
	_ash_emitter.visible = false  # gated on by flashlight + proximity
	var mat := ParticleProcessMaterial.new()
	mat.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	mat.emission_box_extents = Vector3(1.0, 0.05, 1.0)
	mat.direction = Vector3(0, -1, 0)
	mat.spread = 14.0
	mat.initial_velocity_min = 0.05
	mat.initial_velocity_max = 0.12
	mat.gravity = Vector3(0.02, -0.05, -0.01)  # slow fall + slight sideways drift
	mat.scale_min = 0.006
	mat.scale_max = 0.014
	mat.color = Color(0.55, 0.55, 0.55, 1.0)
	mat.color_ramp = _build_ash_alpha_ramp()
	_ash_emitter.process_material = mat
	var quad := QuadMesh.new()
	quad.size = Vector2(0.014, 0.014)
	var dm := StandardMaterial3D.new()
	dm.albedo_color = Color(0.55, 0.55, 0.55, 0.6)
	dm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	dm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	dm.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	_ash_emitter.draw_pass_1 = quad
	_ash_emitter.material_override = dm
	_attach_to_room_builder(_ash_emitter)

func _build_ash_alpha_ramp() -> GradientTexture1D:
	var g := Gradient.new()
	g.add_point(0.0, Color(0.55, 0.55, 0.55, 0.0))
	g.add_point(0.15, Color(0.55, 0.55, 0.55, 0.7))
	g.add_point(0.8, Color(0.55, 0.55, 0.55, 0.5))
	g.add_point(1.0, Color(0.55, 0.55, 0.55, 0.0))
	var gt := GradientTexture1D.new()
	gt.gradient = g
	return gt

func _tick_ash(delta: float) -> void:
	if _ash_emitter == null or not is_instance_valid(_ash_emitter):
		return
	_ash_poll_acc += delta
	if _ash_poll_acc < ASH_POLL_INTERVAL:
		return
	_ash_poll_acc = 0.0
	if Night and Night.survived:
		if _ash_visible_cached:
			_ash_emitter.visible = false
			_ash_visible_cached = false
		return
	var player = Game.player if Game else null
	if player == null:
		return
	if not player.has_method("is_flashlight_on"):
		return
	var show: bool = (
		player.is_flashlight_on()
		and player.global_position.distance_to(_ash_emitter.global_position) < ASH_DETECT_RANGE
	)
	if show != _ash_visible_cached:
		_ash_visible_cached = show
		_ash_emitter.visible = show

# --- Per-frame ------------------------------------------------------------

func _process(delta: float) -> void:
	_tick_cigarette_smoke(delta)
	_tick_flashlight_dust(delta)
	_tick_fire_embers(delta)
	_tick_snow(delta)
	_tick_ash(delta)

# --- Helpers --------------------------------------------------------------

func _attach_to_room_builder(node: Node) -> void:
	var host := _find_room_builder()
	if host != null:
		host.add_child(node)
	else:
		add_child(node)

func _find_room_builder() -> Node:
	var tree := get_tree()
	if tree == null:
		return null
	var root := tree.get_root()
	if root == null:
		return null
	return root.find_child("RoomBuilder", true, false)
