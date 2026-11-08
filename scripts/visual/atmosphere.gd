extends Node
class_name Atmosphere
## Atmosphere — ten ambient atmospheric effects layered on top of the room
## lighting built by LightArtist + house_builder.gd:
##
##   Core five (original):
##   1. Candlelight flicker — a dedicated OmniLight3D in the living room
##      flickers like a candle: noise-driven energy + tiny position jitter,
##      reads as a single warm source on the side table.
##   2. Window light shifting — the DirectionalLight3D representing the
##      moon / streetlight rotates slowly across the night, casting
##      moving shafts through the south-facing window backdrops.
##   3. Wall shadows from furniture — flat dark decals anchored on each
##      major furniture prop. They render as visible shadows against the
##      wall and shift with the moving sunlight so the player reads the
##      room as lit by an outside source.
##   4. Light dust streaks — bright GPUParticles3D beams with a soft
##      quad billboard per particle, drifting through the air, only
##      visible when the player's flashlight is on and nearby.
##   5. Steam breath in cold — when the player is in a "cold" room
##      (basement, bathroom, outside, or attic) AND the flashlight is on,
##      a small GPUParticles3D puff of breath appears in front of the
##      camera, fading over ~0.8s. Hidden otherwise.
##
##   Atmosphere-variation five (new):
##   6. Steam from kettle — a slow GPUParticles3D plume rising from the
##      kitchen counter "kettle" position. The plume breathes on a long
##      sine cycle so it reads as a kettle on a low burner, not a fire.
##   7. Candles flicker — two extra candle OmniLight3Ds in the dining room
##      and grandma's upstairs table. Each flickers on its own offset
##      phase, so the player sees multiple warm sources and reads the
##      house as lived-in by someone who keeps candles burning.
##   8. Mirror fog — two soft white MeshInstance3D quads overlaid on the
##      bathroom mirror. They oscillate their alpha up to ~0.6 and back
##      over ~6s, faking the glass fogging as the bathroom cools.
##   9. Light through blinds — vertical stripe decals anchored on the
##      dining-room south window. They drift sideways +/- 0.15m and
##      slowly pulse their brightness with the moving "sun", so the
##      player sees the cast shape of the blinds on the floor.
##  10. Dust falls — a slow GPUParticles3D emitter that drops tiny motes
##      from the ceiling in the living room. Only visible when the
##      player's flashlight is on and the player is nearby, so the
##      downward-drifting motes look lit by the flashlight beam.
##
## All ten effects are gated by Night.survived so the post-game state
## stays quiet, just like the rest of the ambient systems.

const ROOM := 4.0  # RoomBuilder.ROOM_SIZE

# --- 1. Candle -------------------------------------------------------------
# Living room side table at the south end of the room. Candle sits on
# the table — light a bit lower than the ceiling omni so it casts upward.
const CANDLE_POS := Vector3(ROOM * 2.0, 1.05, ROOM * 1.65)
const CANDLE_BASE_ENERGY := 1.1
const CANDLE_BASE_COLOR := Color(1.0, 0.62, 0.28)
const CANDLE_NOISE_FREQ := 22.0  # Hz-ish — candle flicker
const CANDLE_POS_JITTER := 0.012

# --- 2. Window light shift -------------------------------------------------
const SUN_ROT_PER_S := 0.012  # rad/sec — slow drift across the night
const SUN_ENERGY_FLOOR := 0.12

# --- 3. Wall shadows -------------------------------------------------------
const SHADOW_ANCHORS: Array = [
	# Sofa against west wall of living room
	{"pos": Vector3(ROOM * 0.98, 0.5, ROOM * 1.5), "size": Vector2(1.6, 0.7), "wall_rot": deg_to_rad(90.0)},
	# TV against north wall of living room (z = ROOM*2 wall)
	{"pos": Vector3(ROOM * 2.0, 1.0, ROOM * 2.02), "size": Vector2(0.8, 0.7), "wall_rot": 0.0},
	# Bookshelf against east wall of bedroom
	{"pos": Vector3(ROOM * 1.05, 4.2, 0.5), "size": Vector2(0.5, 1.7), "wall_rot": deg_to_rad(-90.0)},
	# Fridge against south wall of kitchen
	{"pos": Vector3(ROOM * 3.3, 1.5, ROOM * 1.38), "size": Vector2(0.7, 1.0), "wall_rot": 0.0},
	# Dresser against east wall of grandma's room
	{"pos": Vector3(ROOM * 4.98, 3.8, ROOM * 0.4), "size": Vector2(0.8, 1.0), "wall_rot": deg_to_rad(-90.0)},
]

# --- 4. Dust streaks -------------------------------------------------------
const STREAK_PARTICLE_COUNT := 22
const STREAK_LIFETIME := 3.5
const STREAK_DETECT_RANGE := 9.0

# --- 5. Steam breath -------------------------------------------------------
const BREATH_LIFETIME := 0.8
const BREATH_PUFFS_PER_BURST := 6
const BREATH_INTERVAL := 1.6

# --- 6. Kettle steam -------------------------------------------------------
# Sits on the kitchen counter (counter at (ROOM*4.5, 0, ROOM*1.7), top
# surface ~0.9m). Kettle assumed at the east end of the counter.
const KETTLE_POS := Vector3(ROOM * 4.4, 0.95, ROOM * 1.7)
const KETTLE_PARTICLE_COUNT := 18
const KETTLE_LIFETIME := 2.6

# --- 7. Candles flicker ----------------------------------------------------
# Two extra candle OmniLight3Ds: one on the dining table, one on the small
# table in grandma's room (which has the music box). Each has its own
# base energy + phase so the flicker reads as independent flames.
const CANDLE2_POS := Vector3(ROOM * 4.0, 0.86, ROOM * 0.5)  # dining table
const CANDLE2_BASE_ENERGY := 0.55
const CANDLE2_COLOR := Color(1.0, 0.55, 0.20)
const CANDLE3_POS := Vector3(ROOM * 4.25, 3.75, ROOM * 0.5)  # grandma table
const CANDLE3_BASE_ENERGY := 0.45
const CANDLE3_COLOR := Color(1.0, 0.60, 0.25)

# --- 8. Mirror fog ---------------------------------------------------------
# Bathroom mirror lives on the west wall (x=0) of the bathroom cell
# (x in [0..ROOM], z in [0..ROOM]). The mirror face is at x ~= 0.04
# facing east (+X), centred around y=1.55, z=ROOM*0.5.
const MIRROR_CENTER := Vector3(0.05, 1.55, ROOM * 0.5)
const MIRROR_NORMAL_DIR := Vector3(1, 0, 0)  # +X
const MIRROR_FOG_SIZE := Vector2(0.46, 0.56)
const MIRROR_FOG_PERIOD := 6.0  # seconds for a full breath cycle

# --- 9. Light through blinds ----------------------------------------------
# The dining-room south window has a backdrop at (ROOM*4.5, window_y, ROOM*2+0.02).
# We drop a few vertical "stripe" quads on the floor in front of it, and
# slowly slide them sideways + pulse their alpha to fake sunlight shafts.
const BLINDS_BAND_Y := 0.02  # sits just above the floor
const BLINDS_BAND_Z := ROOM * 1.85
const BLINDS_BAND_X_MIN := ROOM * 3.6
const BLINDS_BAND_X_MAX := ROOM * 5.4
const BLINDS_STRIPE_COUNT := 5
const BLINDS_STRIPE_WIDTH := 0.10
const BLINDS_DRIFT_AMPL := 0.15  # metres
const BLINDS_DRIFT_PERIOD := 8.0  # seconds

# --- 10. Dust falls -------------------------------------------------------
# Slow downward motes near the living-room side table so they look like
# they fall through the room light. Visible only when the flashlight is
# on and the player is within range.
const DUSTFALL_POS := Vector3(ROOM * 2.2, 2.6, ROOM * 1.5)
const DUSTFALL_PARTICLE_COUNT := 24
const DUSTFALL_LIFETIME := 5.0
const DUSTFALL_DETECT_RANGE := 7.0

# State ----------------------------------------------------------------------

var _candle_light: OmniLight3D = null
var _candle_noise_t: float = 0.0
var _candle_base_pos: Vector3 = Vector3.ZERO

var _sun: DirectionalLight3D = null
var _sun_base_rotation: Vector3 = Vector3.ZERO
var _sun_base_energy: float = 0.3

var _shadow_decals: Array[MeshInstance3D] = []

var _streak_emitter: GPUParticles3D = null
var _streak_visible_cached: bool = false
var _streak_poll_acc: float = 0.0
const STREAK_POLL_INTERVAL := 0.4

var _breath_emitter: GPUParticles3D = null
var _breath_acc: float = 0.0
var _breath_attached_to_cam: bool = false
var _cam: Camera3D = null

# --- 6. Kettle steam state
var _kettle_emitter: GPUParticles3D = null

# --- 7. Candles flicker state
var _candle2_light: OmniLight3D = null
var _candle3_light: OmniLight3D = null
var _candle2_noise_t: float = 0.0
var _candle3_noise_t: float = 0.0
var _candle2_base_pos: Vector3 = Vector3.ZERO
var _candle3_base_pos: Vector3 = Vector3.ZERO

# --- 8. Mirror fog state
var _mirror_fog_quads: Array[MeshInstance3D] = []

# --- 9. Light through blinds state
var _blind_stripes: Array[MeshInstance3D] = []
var _blind_stripe_bases: Array[Vector3] = []

# --- 10. Dust falls state
var _dustfall_emitter: GPUParticles3D = null
var _dustfall_visible_cached: bool = false
var _dustfall_poll_acc: float = 0.0
const DUSTFALL_POLL_INTERVAL := 0.4

func _ready() -> void:
	# Always process so candle flicker + steam breath keep ticking when the
	# game is paused for a note overlay.
	process_mode = Node.PROCESS_MODE_ALWAYS
	call_deferred("_initialize")

func _initialize() -> void:
	_build_candle()
	_bind_sun()
	_build_wall_shadows()
	_build_dust_streaks()
	_build_breath_steam()
	# --- Atmosphere variations ---
	_build_kettle_steam()
	_build_candles_flicker()
	_build_mirror_fog()
	_build_blinds_light()
	_build_dust_falls()

# --- 1. Candlelight flicker -----------------------------------------------
## Build a candle-shaped OmniLight3D in the living room. The flicker is
## driven by overlapping sine waves + small random drops, so it never
## looks periodic. Tiny per-frame position jitter fakes the flame moving.
func _build_candle() -> void:
	_candle_light = OmniLight3D.new()
	_candle_light.name = "CandleLight"
	_candle_light.position = CANDLE_POS
	_candle_light.light_color = CANDLE_BASE_COLOR
	_candle_light.light_energy = CANDLE_BASE_ENERGY
	_candle_light.omni_range = 4.5
	_candle_light.shadow_enabled = false  # candles don't pay real shadow cost
	_candle_light.light_bake_mode = Light3D.BAKE_DISABLED
	# Attach to whichever node holds the rest of the house.
	var host := _find_room_builder()
	if host != null:
		host.add_child(_candle_light)
	else:
		add_child(_candle_light)
	_candle_base_pos = _candle_light.position
	_candle_noise_t = randf() * 100.0  # desync the noise phase

func _tick_candle(delta: float) -> void:
	if _candle_light == null or not is_instance_valid(_candle_light):
		return
	# Don't burn when the player has already won — survival flips a global
	# elsewhere, mirror that here.
	if Night and Night.survived:
		_candle_light.light_energy = 0.0
		return
	_candle_noise_t += delta
	var t: float = _candle_noise_t
	# Compound sines so it doesn't read as a perfect oscillation. Add a
	# rare high-frequency spike (sine of 22Hz -> short bright pops).
	var k: float = (
		0.85
		+ 0.10 * sin(t * 6.7)
		+ 0.06 * sin(t * 11.3 + 1.3)
		+ 0.04 * sin(t * CANDLE_NOISE_FREQ)
	)
	# Occasional bigger drop ~once every 4s — a "gust of wind".
	var gust: float = sin(t * 0.31)
	if gust > 0.96:
		k *= 0.6
	# Floor at 0.55 so we never fully extinguish (this is a candle that's
	# been burning the whole house's lifetime).
	k = clampf(k, 0.55, 1.18)
	_candle_light.light_energy = CANDLE_BASE_ENERGY * k
	# Tiny position jitter (flame leaning).
	var jitter := Vector3(
		sin(t * 7.1) * CANDLE_POS_JITTER,
		cos(t * 9.3) * CANDLE_POS_JITTER * 0.6,
		sin(t * 5.7 + 0.7) * CANDLE_POS_JITTER
	)
	_candle_light.position = _candle_base_pos + jitter

# --- 2. Window light shifting ---------------------------------------------
## Rotate the existing DirectionalLight3D ("Sunlight") over the night so
## the moon-side shafts slowly sweep the floor. We don't touch the sun
## itself — only its rotation + energy.
func _bind_sun() -> void:
	var root := get_tree().get_root()
	if root == null:
		return
	_sun = root.find_child("Sunlight", true, false) as DirectionalLight3D
	if _sun == null:
		return
	_sun_base_rotation = _sun.rotation
	_sun_base_energy = _sun.light_energy

func _tick_window_light(delta: float) -> void:
	if _sun == null or not is_instance_valid(_sun):
		return
	if Night and Night.survived:
		# Collapse the sun once we win — it's a "night is over" cue.
		_sun.light_energy = lerpf(_sun.light_energy, 0.0, clampf(delta * 2.0, 0.0, 1.0))
		return
	# Modulate so the cast never goes fully dark / fully bright (we just
	# want it to read as the same window of light drifting).
	var t: float = Time.get_ticks_msec() / 1000.0
	var rot_y: float = sin(t * SUN_ROT_PER_S) * deg_to_rad(20.0)
	var rot_x: float = sin(t * SUN_ROT_PER_S * 0.6) * deg_to_rad(4.0)
	_sun.rotation = _sun_base_rotation + Vector3(rot_x, rot_y, 0.0)
	# Pulse energy between 0.7x and 1.3x — slow, drift-y.
	var k: float = 1.0 + 0.25 * sin(t * 0.13)
	_sun.light_energy = clampf(_sun_base_energy * k, SUN_ENERGY_FLOOR, _sun_base_energy * 1.4)

# --- 3. Wall shadows from furniture ---------------------------------------
## Build flat, dark quad decals at the base of each major furniture prop.
## They live on the wall surface (offset 1cm inward) and rotate slowly
## so they read as cast shadows moving with the sun.
func _build_wall_shadows() -> void:
	for d in SHADOW_ANCHORS:
		var mi := MeshInstance3D.new()
		var q := QuadMesh.new()
		q.size = d["size"]
		mi.mesh = q
		mi.position = d["pos"]
		mi.rotation.y = d["wall_rot"]
		# Nudge the quad 1cm off the wall (along its local -Z) so it doesn't
		# z-fight with the wall surface. Build the rotated -Z forward by
		# applying the same Y rotation to the local -Z axis.
		var fwd := Vector3(-sin(d["wall_rot"]), 0.0, -cos(d["wall_rot"]))
		mi.position += fwd * 0.01
		var mat := StandardMaterial3D.new()
		mat.albedo_color = Color(0.02, 0.02, 0.04, 0.78)
		mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		mat.no_depth_test = false
		mi.material_override = mat
		var host := _find_room_builder()
		if host != null:
			host.add_child(mi)
		else:
			add_child(mi)
		_shadow_decals.append(mi)

func _tick_wall_shadows(_delta: float) -> void:
	if _shadow_decals.is_empty():
		return
	# Slowly rotate each decal +/- 1.5 degrees around its own Y so it
	# looks like the cast angle is changing with the moving sun.
	var t: float = Time.get_ticks_msec() / 1000.0
	for i in _shadow_decals.size():
		var mi: MeshInstance3D = _shadow_decals[i]
		if mi == null or not is_instance_valid(mi):
			continue
		var d: Dictionary = SHADOW_ANCHORS[i]
		var k: float = sin(t * 0.07 + float(i) * 0.9) * deg_to_rad(1.5)
		mi.rotation.y = d["wall_rot"] + k

# --- 4. Light dust streaks ------------------------------------------------
## A small GPUParticles3D emitter that lives near the player's typical
## dining-room position. Particles are visible ONLY when the flashlight is
## ON and the player is close. We poll the flashlight state at
## STREAK_POLL_INTERVAL seconds (cheap) and toggle emission.
func _build_dust_streaks() -> void:
	_streak_emitter = GPUParticles3D.new()
	_streak_emitter.amount = STREAK_PARTICLE_COUNT
	_streak_emitter.lifetime = STREAK_LIFETIME
	_streak_emitter.preprocess = 1.0
	_streak_emitter.explosiveness = 0.0
	_streak_emitter.randomness = 0.9
	_streak_emitter.fixed_fps = 24
	_streak_emitter.local_coords = true
	_streak_emitter.emitting = false
	_streak_emitter.one_shot = false
	_streak_emitter.visibility_aabb = AABB(Vector3(-2.0, -1.0, -2.0), Vector3(4.0, 3.0, 4.0))
	# Position it slightly above floor level in the dining area where the
	# player walks most often.
	_streak_emitter.position = Vector3(ROOM * 4.0, 1.6, ROOM * 0.5)
	var mat := ParticleProcessMaterial.new()
	mat.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	mat.emission_box_extents = Vector3(2.5, 0.05, 1.5)
	mat.spread = 12.0
	mat.direction = Vector3(0, 0.7, 0.2)
	mat.initial_velocity_min = 0.04
	mat.initial_velocity_max = 0.12
	mat.gravity = Vector3(0, 0.015, 0)
	mat.scale_min = 0.008
	mat.scale_max = 0.022
	mat.color = Color(1.0, 0.95, 0.8, 1.0)
	mat.color_ramp = _build_streak_alpha_ramp()
	_streak_emitter.process_material = mat
	var quad := QuadMesh.new()
	quad.size = Vector2(0.018, 0.05)  # tall streak shape
	var dm := StandardMaterial3D.new()
	dm.albedo_color = Color(1.0, 0.95, 0.8, 0.55)
	dm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	dm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	dm.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	_streak_emitter.draw_pass_1 = quad
	_streak_emitter.material_override = dm
	var host := _find_room_builder()
	if host != null:
		host.add_child(_streak_emitter)
	else:
		add_child(_streak_emitter)

func _build_streak_alpha_ramp() -> GradientTexture1D:
	var g := Gradient.new()
	g.add_point(0.0, Color(1.0, 0.95, 0.8, 0.0))
	g.add_point(0.2, Color(1.0, 0.95, 0.8, 0.6))
	g.add_point(0.7, Color(1.0, 0.95, 0.8, 0.45))
	g.add_point(1.0, Color(1.0, 0.95, 0.8, 0.0))
	var gt := GradientTexture1D.new()
	gt.gradient = g
	return gt

func _tick_dust_streaks(delta: float) -> void:
	if _streak_emitter == null:
		return
	_streak_poll_acc += delta
	if _streak_poll_acc < STREAK_POLL_INTERVAL:
		return
	_streak_poll_acc = 0.0
	if Night and Night.survived:
		if _streak_visible_cached:
			_streak_emitter.emitting = false
			_streak_emitter.visible = false
			_streak_visible_cached = false
		return
	var show: bool = _flashlight_nearby(_streak_emitter.global_position)
	if show != _streak_visible_cached:
		_streak_visible_cached = show
		_streak_emitter.emitting = show
		_streak_emitter.visible = show

func _flashlight_nearby(pos: Vector3) -> bool:
	var player = Game.player if Game else null
	if player == null:
		return false
	if not player.has_method("is_flashlight_on"):
		return false
	if not player.is_flashlight_on():
		return false
	return player.global_position.distance_to(pos) < STREAK_DETECT_RANGE

# --- 5. Steam breath in cold ----------------------------------------------
## When the player is in a "cold" room (basement, bathroom, outside, or
## attic) AND the flashlight is on, a soft puff of GPUParticles3D appears
## in front of the camera and fades over BREATH_LIFETIME. We trigger a
## burst every BREATH_INTERVAL seconds so the cadence is gentle.
func _build_breath_steam() -> void:
	_breath_emitter = GPUParticles3D.new()
	_breath_emitter.amount = BREATH_PUFFS_PER_BURST
	_breath_emitter.lifetime = BREATH_LIFETIME
	_breath_emitter.preprocess = 0.0
	_breath_emitter.explosiveness = 0.4
	_breath_emitter.randomness = 0.6
	_breath_emitter.fixed_fps = 30
	_breath_emitter.local_coords = true
	_breath_emitter.emitting = false
	_breath_emitter.one_shot = true  # we trigger by hand
	_breath_emitter.visibility_aabb = AABB(Vector3(-0.4, -0.4, -0.4), Vector3(0.8, 0.8, 0.8))
	var mat := ParticleProcessMaterial.new()
	mat.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_SPHERE
	mat.emission_sphere_radius = 0.05
	mat.direction = Vector3(0, 0.0, -1.0)  # forward in local coords (camera looks -Z)
	mat.spread = 20.0
	mat.initial_velocity_min = 0.3
	mat.initial_velocity_max = 0.6
	mat.gravity = Vector3(0, 0.05, 0)
	mat.scale_min = 0.05
	mat.scale_max = 0.12
	mat.color = Color(0.95, 0.96, 1.0, 1.0)
	mat.color_ramp = _build_breath_alpha_ramp()
	_breath_emitter.process_material = mat
	var quad := QuadMesh.new()
	quad.size = Vector2(0.08, 0.08)
	var dm := StandardMaterial3D.new()
	dm.albedo_color = Color(0.95, 0.96, 1.0, 0.7)
	dm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	dm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	dm.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	_breath_emitter.draw_pass_1 = quad
	_breath_emitter.material_override = dm
	# Stash on self; we reparent to the camera lazily in _ensure_breath_parented_to_cam.
	add_child(_breath_emitter)
	_breath_emitter.position = Vector3(0, 0, -0.45)  # 45cm in front of the parent

func _build_breath_alpha_ramp() -> GradientTexture1D:
	var g := Gradient.new()
	g.add_point(0.0, Color(0.95, 0.96, 1.0, 0.0))
	g.add_point(0.15, Color(0.95, 0.96, 1.0, 0.85))
	g.add_point(0.7, Color(0.95, 0.96, 1.0, 0.4))
	g.add_point(1.0, Color(0.95, 0.96, 1.0, 0.0))
	var gt := GradientTexture1D.new()
	gt.gradient = g
	return gt

func _ensure_breath_parented_to_cam() -> void:
	if _breath_attached_to_cam:
		return
	if Game == null or Game.player == null:
		return
	var cam: Camera3D = Game.player.get_node_or_null("Head/Camera3D") as Camera3D
	if cam == null:
		return
	# Move from "self" to "cam" without snapping the transform visibly.
	if _breath_emitter.get_parent() != cam:
		var xform: Transform3D = _breath_emitter.global_transform
		_breath_emitter.get_parent().remove_child(_breath_emitter)
		cam.add_child(_breath_emitter)
		_breath_emitter.global_transform = xform
		# Local: in front of the camera, ~45cm forward (camera looks -Z).
		_breath_emitter.position = Vector3(0.04, -0.06, -0.45)
	_cam = cam
	_breath_attached_to_cam = true

func _tick_steam_breath(delta: float) -> void:
	if _breath_emitter == null:
		return
	_ensure_breath_parented_to_cam()
	if _cam == null:
		return
	if Night and Night.survived:
		_breath_emitter.emitting = false
		return
	var player = Game.player if Game else null
	if player == null:
		return
	if not player.has_method("is_flashlight_on"):
		return
	if not player.is_flashlight_on():
		return
	if not _is_in_cold_room(player.global_position):
		return
	_breath_acc += delta
	if _breath_acc < BREATH_INTERVAL:
		return
	_breath_acc = 0.0
	# Fire a one-shot burst.
	_breath_emitter.emitting = false  # restart
	_breath_emitter.restart()

func _is_in_cold_room(pos: Vector3) -> bool:
	# Cold = below ground-floor ceiling OR outside the main house footprint
	# (backyard/back porch are also considered cold). Basement is y < -0.5.
	if pos.y < -0.5:
		return true
	# Outside the 6-room wide footprint (x outside [0, ROOM*6] = [0, 24])
	# OR z outside the main 2-row band [0, ROOM*2] = [0, 8].
	if pos.x < -0.5 or pos.x > ROOM * 6 + 0.5:
		return true
	if pos.z < -0.5 or pos.z > ROOM * 2 + 0.5:
		return true
	# Bathroom (x in [0, ROOM]) is also flagged cold — no real heater.
	if pos.x < ROOM and pos.z > 0 and pos.z < ROOM * 2:
		return true
	return false

# --- 6. Kettle steam -------------------------------------------------------
## A slow GPUParticles3D plume rising from the kitchen counter "kettle".
## The plume is always on but pulses its amount rate with a long sine so it
## reads as a kettle on a low burner — never a fire. White-grey particles
## with low alpha so the player sees a soft column of steam.
func _build_kettle_steam() -> void:
	_kettle_emitter = GPUParticles3D.new()
	_kettle_emitter.name = "KettleSteam"
	_kettle_emitter.amount = KETTLE_PARTICLE_COUNT
	_kettle_emitter.lifetime = KETTLE_LIFETIME
	_kettle_emitter.preprocess = 1.2
	_kettle_emitter.explosiveness = 0.0
	_kettle_emitter.randomness = 0.4
	_kettle_emitter.fixed_fps = 24
	_kettle_emitter.local_coords = false
	_kettle_emitter.emitting = true
	_kettle_emitter.one_shot = false
	_kettle_emitter.visibility_aabb = AABB(Vector3(-0.5, -0.2, -0.5), Vector3(1.0, 1.6, 1.0))
	_kettle_emitter.position = KETTLE_POS
	var mat := ParticleProcessMaterial.new()
	mat.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_SPHERE
	mat.emission_sphere_radius = 0.06
	mat.direction = Vector3(0, 1, 0)
	mat.spread = 18.0
	mat.initial_velocity_min = 0.18
	mat.initial_velocity_max = 0.32
	mat.gravity = Vector3(0, 0.08, 0)
	mat.scale_min = 0.06
	mat.scale_max = 0.14
	mat.color = Color(0.92, 0.94, 0.98, 0.55)
	mat.color_ramp = _build_steam_alpha_ramp()
	_kettle_emitter.process_material = mat
	var quad := QuadMesh.new()
	quad.size = Vector2(0.10, 0.10)
	var dm := StandardMaterial3D.new()
	dm.albedo_color = Color(0.92, 0.94, 0.98, 0.6)
	dm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	dm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	dm.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	_kettle_emitter.draw_pass_1 = quad
	_kettle_emitter.material_override = dm
	var host := _find_room_builder()
	if host != null:
		host.add_child(_kettle_emitter)
	else:
		add_child(_kettle_emitter)

func _build_steam_alpha_ramp() -> GradientTexture1D:
	var g := Gradient.new()
	g.add_point(0.0, Color(0.92, 0.94, 0.98, 0.0))
	g.add_point(0.2, Color(0.92, 0.94, 0.98, 0.55))
	g.add_point(0.7, Color(0.92, 0.94, 0.98, 0.35))
	g.add_point(1.0, Color(0.92, 0.94, 0.98, 0.0))
	var gt := GradientTexture1D.new()
	gt.gradient = g
	return gt

func _tick_kettle_steam(_delta: float) -> void:
	if _kettle_emitter == null or not is_instance_valid(_kettle_emitter):
		return
	if Night and Night.survived:
		# Quiet the kettle once the night is survived.
		if _kettle_emitter.emitting:
			_kettle_emitter.emitting = false
		return
	if not _kettle_emitter.emitting:
		_kettle_emitter.emitting = true
	# Slow long-period breath: scale amount_ratio between 0.6 and 1.0 so the
	# plume thins and thickens over ~7s. A flat column would look mechanical.
	var t: float = Time.get_ticks_msec() / 1000.0
	var k: float = 0.8 + 0.20 * sin(t * 0.9)
	_kettle_emitter.amount_ratio = clampf(k, 0.4, 1.0)

# --- 7. Candles flicker ----------------------------------------------------
## Two extra candle OmniLight3Ds: dining table and grandma's upstairs
## table. Each has its own noise phase, base energy and base color so
## the player reads them as separate flames, not a single shared one.
func _build_candles_flicker() -> void:
	_candle2_light = OmniLight3D.new()
	_candle2_light.name = "CandleLight_Dining"
	_candle2_light.position = CANDLE2_POS
	_candle2_light.light_color = CANDLE2_COLOR
	_candle2_light.light_energy = CANDLE2_BASE_ENERGY
	_candle2_light.omni_range = 3.0
	_candle2_light.shadow_enabled = false
	_candle2_light.light_bake_mode = Light3D.BAKE_DISABLED
	_candle3_light = OmniLight3D.new()
	_candle3_light.name = "CandleLight_Grandma"
	_candle3_light.position = CANDLE3_POS
	_candle3_light.light_color = CANDLE3_COLOR
	_candle3_light.light_energy = CANDLE3_BASE_ENERGY
	_candle3_light.omni_range = 2.6
	_candle3_light.shadow_enabled = false
	_candle3_light.light_bake_mode = Light3D.BAKE_DISABLED
	var host := _find_room_builder()
	if host != null:
		host.add_child(_candle2_light)
		host.add_child(_candle3_light)
	else:
		add_child(_candle2_light)
		add_child(_candle3_light)
	_candle2_base_pos = _candle2_light.position
	_candle3_base_pos = _candle3_light.position
	# Desync the noise phases so the two flames don't pulse in lockstep.
	_candle2_noise_t = randf() * 50.0
	_candle3_noise_t = randf() * 50.0 + 25.0

func _tick_candles_flicker(delta: float) -> void:
	# Cheap helper: same compound-sine formula as the main candle, but on
	# two independent lights with their own phases. Avoids copy-pasting
	# the noise math three times.
	_tick_one_extra_candle(_candle2_light, delta, CANDLE2_BASE_ENERGY,
		CANDLE2_COLOR, "_candle2_noise_t", "_candle2_base_pos")
	_tick_one_extra_candle(_candle3_light, delta, CANDLE3_BASE_ENERGY,
		CANDLE3_COLOR, "_candle3_noise_t", "_candle3_base_pos")

func _tick_one_extra_candle(light: OmniLight3D, delta: float,
		base_energy: float, base_color: Color,
		phase_field: String, base_pos_field: String) -> void:
	if light == null or not is_instance_valid(light):
		return
	if Night and Night.survived:
		light.light_energy = 0.0
		return
	# Read the noise phase + base pos through get() so we don't need to
	# write three nearly-identical tick functions.
	var nt: float = float(self.get(phase_field))
	nt += delta
	self.set(phase_field, nt)
	var bp: Vector3 = self.get(base_pos_field)
	# Slightly faster flicker than the main candle (smaller flame, more
	# sensitive to air). 7-13 Hz compound + 0.4Hz gust.
	var k: float = (
		0.80
		+ 0.13 * sin(nt * 7.4 + 0.4)
		+ 0.08 * sin(nt * 12.1 + 1.7)
		+ 0.05 * sin(nt * 19.0)
	)
	var gust: float = sin(nt * 0.42 + 1.2)
	if gust > 0.95:
		k *= 0.55
	k = clampf(k, 0.5, 1.2)
	light.light_energy = base_energy * k
	# Tiny position jitter, ~half the main candle's amplitude (smaller
	# flame = less sway).
	var jitter := Vector3(
		sin(nt * 8.0) * 0.008,
		cos(nt * 10.2) * 0.005,
		sin(nt * 6.1 + 0.5) * 0.008
	)
	light.position = bp + jitter
	# Color shifts very slightly with the flicker (warmer when dimmer).
	var c := base_color.lerp(Color(1.0, 0.45, 0.15), 1.0 - k)
	light.light_color = c

# --- 8. Mirror fog ---------------------------------------------------------
## Two soft white MeshInstance3D quads overlaid on the bathroom mirror.
## They oscillate their alpha up to ~0.6 and back over MIRROR_FOG_PERIOD
## seconds, faking the glass fogging as the bathroom cools. Quads are
## offset so they don't z-fight the mirror surface.
func _build_mirror_fog() -> void:
	for i in 2:
		var mi := MeshInstance3D.new()
		var q := QuadMesh.new()
		q.size = MIRROR_FOG_SIZE * (0.7 + 0.4 * float(i))
		mi.mesh = q
		mi.position = MIRROR_CENTER
		# Quads are created facing +Z by default. Rotate so the +X normal
		# of the quad lines up with the mirror normal (+X).
		mi.rotation.y = -PI * 0.5
		# Nudge slightly off the mirror surface (1cm along the normal).
		mi.position += MIRROR_NORMAL_DIR * 0.011 * (float(i) + 1.0)
		var mat := StandardMaterial3D.new()
		mat.albedo_color = Color(0.95, 0.96, 0.99, 0.0)
		mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		mat.no_depth_test = false
		mi.material_override = mat
		var host := _find_room_builder()
		if host != null:
			host.add_child(mi)
		else:
			add_child(mi)
		_mirror_fog_quads.append(mi)

func _tick_mirror_fog(_delta: float) -> void:
	if _mirror_fog_quads.is_empty():
		return
	if Night and Night.survived:
		# Once the night is over, slowly clear the fog.
		for mi in _mirror_fog_quads:
			if mi == null or not is_instance_valid(mi):
				continue
			var mat := mi.material_override as StandardMaterial3D
			if mat != null:
				mat.albedo_color.a = lerpf(mat.albedo_color.a, 0.0, 0.05)
		return
	# Two-phase oscillation per quad so the fog clouds drift independently.
	var t: float = Time.get_ticks_msec() / 1000.0
	for i in _mirror_fog_quads.size():
		var mi: MeshInstance3D = _mirror_fog_quads[i]
		if mi == null or not is_instance_valid(mi):
			continue
		var mat := mi.material_override as StandardMaterial3D
		if mat == null:
			continue
		var phase: float = t / MIRROR_FOG_PERIOD + float(i) * 0.33
		# Sine goes [-1, 1]; we want fog density in [0.05, 0.6].
		var a: float = 0.32 + 0.28 * sin(phase * TAU)
		mat.albedo_color.a = clampf(a, 0.05, 0.6)

# --- 9. Light through blinds ----------------------------------------------
## Vertical stripe decals laid flat on the floor in front of the
## dining-room south window. We drift them sideways + pulse their
## alpha so the cast shape of the blinds appears to shift as the
## "sun" rotates (the same way wall shadows do).
func _build_blinds_light() -> void:
	var span: float = BLINDS_BAND_X_MAX - BLINDS_BAND_X_MIN
	# Distribute stripes evenly across the band.
	for i in BLINDS_STRIPE_COUNT:
		var mi := MeshInstance3D.new()
		var q := QuadMesh.new()
		q.size = Vector2(BLINDS_STRIPE_WIDTH, 0.6)  # X = width, Y = length
		mi.mesh = q
		# Rotate so the long axis runs along the room depth (z direction).
		mi.rotation.x = -PI * 0.5
		var frac: float = (float(i) + 0.5) / float(BLINDS_STRIPE_COUNT)
		var x: float = BLINDS_BAND_X_MIN + frac * span
		var base_pos := Vector3(x, BLINDS_BAND_Y, BLINDS_BAND_Z)
		mi.position = base_pos
		var mat := StandardMaterial3D.new()
		mat.albedo_color = Color(1.0, 0.92, 0.7, 0.35)
		mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		mat.no_depth_test = false
		mi.material_override = mat
		var host := _find_room_builder()
		if host != null:
			host.add_child(mi)
		else:
			add_child(mi)
		_blind_stripes.append(mi)
		_blind_stripe_bases.append(base_pos)

func _tick_blinds_light(_delta: float) -> void:
	if _blind_stripes.is_empty():
		return
	var t: float = Time.get_ticks_msec() / 1000.0
	# Sun-driven pulse: same slow period as the wall shadows so the
	# "outside light" reads as one coherent moving source.
	var sun_pulse: float = 0.8 + 0.2 * sin(t * 0.13)
	for i in _blind_stripes.size():
		var mi: MeshInstance3D = _blind_stripes[i]
		if mi == null or not is_instance_valid(mi):
			continue
		var base: Vector3 = _blind_stripe_bases[i]
		# Sideways drift: each stripe offset on a slightly different phase
		# so the band looks like multiple slats moving together.
		var drift: float = sin(t * TAU / BLINDS_DRIFT_PERIOD + float(i) * 0.5) * BLINDS_DRIFT_AMPL
		mi.position = base + Vector3(drift, 0, 0)
		var mat := mi.material_override as StandardMaterial3D
		if mat != null:
			mat.albedo_color.a = clampf(0.30 * sun_pulse, 0.05, 0.55)

# --- 10. Dust falls --------------------------------------------------------
## Slow downward motes near the living-room side table. The emitter runs
## always (so the dust is there) but is only VISIBLE when the flashlight
## is on and the player is close — that way the motes read as lit by the
## flashlight beam, not by some unseen source.
func _build_dust_falls() -> void:
	_dustfall_emitter = GPUParticles3D.new()
	_dustfall_emitter.name = "DustFalls"
	_dustfall_emitter.amount = DUSTFALL_PARTICLE_COUNT
	_dustfall_emitter.lifetime = DUSTFALL_LIFETIME
	_dustfall_emitter.preprocess = 1.0
	_dustfall_emitter.explosiveness = 0.0
	_dustfall_emitter.randomness = 0.7
	_dustfall_emitter.fixed_fps = 20
	_dustfall_emitter.local_coords = false
	_dustfall_emitter.emitting = true
	_dustfall_emitter.one_shot = false
	_dustfall_emitter.visibility_aabb = AABB(Vector3(-1.2, -3.0, -1.2), Vector3(2.4, 3.5, 2.4))
	_dustfall_emitter.position = DUSTFALL_POS
	_dustfall_emitter.visible = false  # gated on by flashlight + proximity
	var mat := ParticleProcessMaterial.new()
	mat.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	mat.emission_box_extents = Vector3(1.0, 0.05, 1.0)
	mat.direction = Vector3(0, -1, 0)
	mat.spread = 8.0
	mat.initial_velocity_min = 0.05
	mat.initial_velocity_max = 0.10
	mat.gravity = Vector3(0, -0.04, 0)  # gentle drift down
	mat.scale_min = 0.005
	mat.scale_max = 0.012
	mat.color = Color(1.0, 0.96, 0.85, 0.85)
	mat.color_ramp = _build_dustfall_alpha_ramp()
	_dustfall_emitter.process_material = mat
	var quad := QuadMesh.new()
	quad.size = Vector2(0.012, 0.012)
	var dm := StandardMaterial3D.new()
	dm.albedo_color = Color(1.0, 0.96, 0.85, 0.7)
	dm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	dm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	dm.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	_dustfall_emitter.draw_pass_1 = quad
	_dustfall_emitter.material_override = dm
	var host := _find_room_builder()
	if host != null:
		host.add_child(_dustfall_emitter)
	else:
		add_child(_dustfall_emitter)

func _build_dustfall_alpha_ramp() -> GradientTexture1D:
	var g := Gradient.new()
	g.add_point(0.0, Color(1.0, 0.96, 0.85, 0.0))
	g.add_point(0.15, Color(1.0, 0.96, 0.85, 0.85))
	g.add_point(0.85, Color(1.0, 0.96, 0.85, 0.55))
	g.add_point(1.0, Color(1.0, 0.96, 0.85, 0.0))
	var gt := GradientTexture1D.new()
	gt.gradient = g
	return gt

func _tick_dust_falls(delta: float) -> void:
	if _dustfall_emitter == null or not is_instance_valid(_dustfall_emitter):
		return
	_dustfall_poll_acc += delta
	if _dustfall_poll_acc < DUSTFALL_POLL_INTERVAL:
		return
	_dustfall_poll_acc = 0.0
	if Night and Night.survived:
		if _dustfall_visible_cached:
			_dustfall_emitter.visible = false
			_dustfall_visible_cached = false
		return
	var player = Game.player if Game else null
	if player == null:
		return
	if not player.has_method("is_flashlight_on"):
		return
	var show: bool = (
		player.is_flashlight_on()
		and player.global_position.distance_to(_dustfall_emitter.global_position) < DUSTFALL_DETECT_RANGE
	)
	if show != _dustfall_visible_cached:
		_dustfall_visible_cached = show
		_dustfall_emitter.visible = show

# --- Per-frame --------------------------------------------------------------

func _process(delta: float) -> void:
	_tick_candle(delta)
	_tick_window_light(delta)
	_tick_wall_shadows(delta)
	_tick_dust_streaks(delta)
	_tick_steam_breath(delta)
	# Atmosphere variations
	_tick_kettle_steam(delta)
	_tick_candles_flicker(delta)
	_tick_mirror_fog(delta)
	_tick_blinds_light(delta)
	_tick_dust_falls(delta)

# --- Helpers ---------------------------------------------------------------

func _find_room_builder() -> Node:
	var tree := get_tree()
	if tree == null:
		return null
	var root := tree.get_root()
	if root == null:
		return null
	return root.find_child("RoomBuilder", true, false)