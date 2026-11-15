extends Node
## LightArtist — enhances room lighting: subtle color breathing, pre-burnout
## drift, dust-in-light particle billboards, a visible flashlight cone,
## five atmospheric effects (strobe, candle flicker, lightning,
## color shift, shadow increase as night deepens), and five lighting
## variations (flickering chandelier, candle in window, strobe emergency
## light, lantern sway, TV glow).
##
## Hooks:
##   * `enhance_room_lights(lights: Array, name: String)`: tag each room's
##     lights so the per-room "personality" (breathing range, burnout style)
##     is applied. Called by house_builder.gd after place_light().
##   * `attach_flashlight_cone(spot: SpotLight3D)`: add a faint cone mesh in
##     front of the player's flashlight so the cone of light is visible.
##   * `trigger_strobe(duration := 1.0)`: rapid flashing of all lights.
##   * `trigger_lightning()`: sudden bright white flash + dark afterglow.
##   * `set_candle_light(light)`: mark a Light3D as a candle (warm flicker).
##   * `register_chandelier(lights)`: animate a 3-arm chandelier group.
##   * `set_window_candle(light)`: mark a window-side candle (slow warm flicker).
##   * `start_emergency_strobe(light)`: red 2 Hz strobe on a single light.
##   * `register_lantern(light, amp)`: gently sway a hanging lantern.
##   * `set_tv_glow(light)`: subtle cool blue/cyan screen glow.
##
## Performance: all hot loops are per-frame but allocate nothing; the dust
## particles are short-lived (4s lifetime) and use 6 quads each.

const DUST_PARTICLE_COUNT := 6
const DUST_LIFETIME := 4.0

# Per-room breathing ranges. Multiplied onto light_energy each cycle so the
# light "breathes" without going dark.
const ROOM_BREATH := {
	"entry": Vector2(0.96, 1.02),
	"dining": Vector2(0.99, 1.01),
	"kitchen": Vector2(0.85, 1.10),  # already flickers
	"living": Vector2(0.94, 1.04),
	"bathroom": Vector2(0.92, 1.05),
	"bedroom": Vector2(0.97, 1.03),
	"grandma": Vector2(1.00, 1.00),  # off; never breathes
	"basement": Vector2(1.00, 1.00),  # off
	"ravi": Vector2(0.93, 1.05),
}

# Room color tints that slowly drift; matches house_builder palette.
const ROOM_COLOR_BASE := {
	"entry":    Color(1.00, 0.85, 0.50),
	"dining":   Color(1.00, 0.78, 0.40),
	"kitchen":  Color(0.70, 0.85, 1.00),
	"living":   Color(0.50, 0.60, 0.90),
	"bathroom": Color(0.95, 0.95, 1.00),
	"bedroom":  Color(1.00, 0.70, 0.50),
	"grandma":  Color(0.80, 0.70, 0.55),
	"basement": Color(0.80, 0.70, 0.55),
	"ravi":     Color(0.60, 0.70, 0.80),
}

var _room_lights: Dictionary = {}      # room_name -> Array[Light3D]
var _room_phase: Dictionary = {}        # room_name -> float (phase accumulator)
var _dust_emitters: Array[GPUParticles3D] = []
var _flashlight_cone: MeshInstance3D = null
var _flashlight_cone_mat: StandardMaterial3D = null
var _attached_flashlight: SpotLight3D = null

# Pre-burnout state: lights that the LightBurnout system flagged will get a
#   color drift toward red over 30 seconds before dying.
var _pre_burnout: Dictionary = {}      # Light3D -> {t: float, base_color: Color}

# --- Feature state (5 atmospheric effects) ---------------------------------

# 1) Strobe: rapid flashing of all tracked lights for `duration` seconds.
#    Phase-driven: lights pulse between near-zero and 2x base at 12 Hz.
var _strobe_t: float = 0.0
var _strobe_dur: float = 0.0

# 2) Candle flicker: marked lights flicker in a warm orange band with
#    short per-light phase offsets so they don't pulse in unison.
var _candle_lights: Dictionary = {}    # Light3D -> {phase: float, base_energy: float}

# 3) Lightning flash: a brief, very bright white flash on all tracked
#    lights, then a short dark afterglow. Single-shot per call.
var _lightning_t: float = -1.0          # -1 = inactive; else seconds since trigger
var _lightning_dur: float = 0.6
var _lightning_hits: Array = []         # [{light, base_color}, ...] snapshot

# 4) Color shift: lights cycle their tint over a 60s period (very low
#    amplitude so it reads as a slight ambient drift, not a strobe).
var _color_shift_phase: float = 0.0

# 5) Shadow increase as night deepens: a 0..1 progress value drives
#    shadow softness/darkness on shadow-casting lights. Updated via
#    `set_night_progress(p)`. Defaults to 0 (no shadow boost).
var _night_progress: float = 0.0

# --- Feature 6: Flickering chandelier (3 arms) ------------------------------
# Chandeliers are a group of 3 OmniLight3D children of a single root. They
# flicker out-of-phase so the whole fixture reads as one organic flame
# pattern, not three synced lights. Tune `flicker_rate` for the family.
var _chandeliers: Array = []  # Array[Dictionary] {lights: Array[OmniLight3D], t: float}

# --- Feature 7: Candle in window --------------------------------------------
# A single Light3D visible from outside through a window plane. Uses a
# warmer tone than indoor candles and a slow breathing pattern (~1.5s)
# to read as a distant flicker seen from the yard.
var _window_candles: Dictionary = {}  # Light3D -> {phase: float, base_energy: float}

# --- Feature 8: Emergency strobe light (red) -------------------------------
# An emergency strobe: bright red flashes at ~2 Hz with short duty cycle,
# alternating with a very brief dark gap so it reads as a true warning
# beacon, not a continuous red light. Snapshot of original color is held
# so we can restore it when the strobe is disabled.
var _emergency_strobes: Dictionary = {}  # Light3D -> {t: float, base_color: Color}

# --- Feature 9: Lantern sway ------------------------------------------------
# Hanging lanterns swing gently (a slow lateral sway of the light's
# position). Each lantern has its own phase so a row of them doesn't move
# in lockstep. Energy also drifts very subtly to imply the flame inside
# being perturbed by motion.
var _lanterns: Dictionary = {}  # Light3D -> {phase: float, origin: Vector3, amp: float}

# --- Feature 10: TV glow (subtle colored glow) -----------------------------
# A subtle color-cycling tint meant for a screen in the dark. Hue drifts
# between cool blue and warm cyan over ~12s. Energy stays low so it never
# overpowers room lighting, but is enough to spill onto nearby walls.
var _tv_glows: Dictionary = {}  # Light3D -> {phase: float, base_energy: float, base_color: Color}

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS

# --- Public API -------------------------------------------------------------

## Tag lights by room so the per-room personality applies each frame.
func enhance_room_lights(lights: Array, room_name: String) -> void:
	if not ROOM_BREATH.has(room_name):
		return
	var existing: Array = _room_lights.get(room_name, [])
	for l in lights:
		if l is Light3D and not existing.has(l):
			existing.append(l)
			# Build a soft visible god-ray spot alongside each major omni.
			# SpotLight3D with high range + low energy reads as a soft cone of
			# light without paying real lighting cost on most surfaces.
			if l is OmniLight3D and lights.size() <= 2:
				_build_godray_for(l)
	_room_lights[room_name] = existing

## Build a small dust-mote particle system around the light's position.
func build_dust_around_light(pos: Vector3, parent: Node) -> void:
	if parent == null:
		return
	var emitter := GPUParticles3D.new()
	emitter.position = pos
	emitter.amount = DUST_PARTICLE_COUNT
	emitter.lifetime = DUST_LIFETIME
	emitter.preprocess = 1.0
	emitter.explosiveness = 0.0
	emitter.randomness = 0.7
	emitter.fixed_fps = 20
	emitter.local_coords = true
	emitter.emitting = true
	emitter.one_shot = false
	var mat := ParticleProcessMaterial.new()
	mat.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_SPHERE
	mat.emission_sphere_radius = 0.4
	mat.direction = Vector3(0, 1, 0)
	mat.spread = 30.0
	mat.initial_velocity_min = 0.02
	mat.initial_velocity_max = 0.06
	mat.gravity = Vector3(0, 0.01, 0)
	mat.scale_min = 0.01
	mat.scale_max = 0.025
	var ramp := GradientTexture1D.new()
	var g := Gradient.new()
	g.add_point(0.0, Color(1.0, 0.95, 0.8, 0.0))
	g.add_point(0.3, Color(1.0, 0.95, 0.8, 0.5))
	g.add_point(0.7, Color(1.0, 0.95, 0.8, 0.4))
	g.add_point(1.0, Color(1.0, 0.95, 0.8, 0.0))
	ramp.gradient = g
	mat.color_ramp = ramp
	mat.color = Color(1.0, 0.95, 0.8, 0.5)
	emitter.process_material = mat
	# Tiny soft billboard quad as the draw pass.
	var quad := QuadMesh.new()
	quad.size = Vector2(0.02, 0.02)
	var dm := StandardMaterial3D.new()
	dm.albedo_color = Color(1, 1, 1, 0.7)
	dm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	dm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	dm.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	emitter.draw_pass_1 = quad
	emitter.material_override = dm
	parent.add_child(emitter)
	_dust_emitters.append(emitter)

## Add a visible cone in front of the player's flashlight. Uses a simple cone
## mesh with a soft alpha — no new assets.
func attach_flashlight_cone(spot: SpotLight3D) -> void:
	if spot == null:
		return
	_attached_flashlight = spot
	# Cone mesh, ~1.4m long; radius matches the SpotLight full cone angle.
	var cone := MeshInstance3D.new()
	cone.name = "FlashlightCone"
	var cm := CylinderMesh.new()
	cm.top_radius = 0.0
	cm.bottom_radius = tan(deg_to_rad(spot.spot_angle * 0.5)) * cm.height
	cm.height = 1.4
	cone.mesh = cm
	# The cylinder default points along Y; we want it forward (-Z).
	cone.rotation.x = deg_to_rad(90.0)
	cone.position = Vector3(0, 0, -0.75)
	_flashlight_cone_mat = StandardMaterial3D.new()
	# Near-invisible: the visible cone mesh read as a bright washing wedge over
	# the dark scene. The actual SpotLight3D still lights the world; this mesh
	# is purely cosmetic and is now effectively invisible.
	_flashlight_cone_mat.albedo_color = Color(1.0, 0.96, 0.86, 0.0)
	_flashlight_cone_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_flashlight_cone_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_flashlight_cone_mat.no_depth_test = false
	_flashlight_cone_mat.vertex_color_use_as_albedo = false
	_flashlight_cone_mat.disable_receive_shadows = true
	_flashlight_cone_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	cone.material_override = _flashlight_cone_mat
	# ROUND 4 (live capture): the solid cylinder sits INSIDE its own light's
	# beam, and meshes cast shadows by default even at alpha 0.0 — its near
	# rim was biting a dark arc out of the pool centre on the door. It is
	# purely cosmetic, so it must never cast.
	cone.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# Lightweight — exclude from the frustum culling list when off-screen so
	# we don't pay extra cost; we add to the camera so it follows the player.
	spot.add_child(cone)
	_flashlight_cone = cone

## Mark a light as "pre-burnout" — over the next ~30 seconds its color will
## drift toward red and energy drop ~5%, hinting at imminent failure.
func mark_pre_burnout(light: Light3D, base_color: Color) -> void:
	if light == null:
		return
	if _pre_burnout.has(light):
		return
	_pre_burnout[light] = {"t": 0.0, "base_color": base_color}

# --- Feature 1: Strobe -----------------------------------------------------
## Rapidly flash all currently tracked room lights for `duration` seconds.
## Defaults to 1s as requested. Re-triggerable; restarts the timer.
func trigger_strobe(duration: float = 1.0) -> void:
	if A11y.reduce_flashing: return
	_strobe_t = 0.0
	_strobe_dur = max(0.05, duration)

# --- Feature 2: Candle flicker ---------------------------------------------
## Mark a Light3D as a candle: warm orange (1.0, 0.55, 0.20) with a small
## per-light phase so multiple candles desynchronize naturally.
func set_candle_light(light: Light3D) -> void:
	if light == null or _candle_lights.has(light):
		return
	var phase: float = randf() * TAU
	var be: float = light.light_energy
	_candle_lights[light] = {"phase": phase, "base_energy": be}

## Stop treating the light as a candle (e.g. on pickup/snuff).
func unset_candle_light(light: Light3D) -> void:
	if light == null:
		return
	_candle_lights.erase(light)

# --- Feature 3: Lightning flash -------------------------------------------
## Sudden bright white flash on every tracked light (~80ms), then a dark
## afterglow (~500ms) before everything returns to normal.
func trigger_lightning() -> void:
	if A11y.reduce_flashing: return
	_lightning_t = 0.0
	_lightning_dur = 0.6
	_lightning_hits.clear()
	# Snapshot every currently tracked light's base color so we can
	# restore accurately even if breathing/colors moved it.
	for room_name in _room_lights.keys():
		for l in _room_lights[room_name]:
			if l is Light3D and is_instance_valid(l):
				var bc: Color = Color(1, 1, 1)
				if l.has_meta("base_color"):
					bc = l.get_meta("base_color")
				_lightning_hits.append({"light": l, "base_color": bc})

# --- Feature 4: Color shift -----------------------------------------------
## Push the global ambient color shift forward by `dt` seconds. Mostly handled
## in `_tick_color_shift`; exposed for cutscene/pause fast-forwards.
func nudge_color_shift(dt: float) -> void:
	_color_shift_phase += dt

# --- Feature 5: Shadow increase (night deepens) ---------------------------
## Update the 0..1 night progress value. Shadows get darker/softer as it
## climbs: 0 = day baseline, 1 = deep night (most shadow softness gain).
func set_night_progress(p: float) -> void:
	_night_progress = clampf(p, 0.0, 1.0)

# --- Feature 6: Flickering chandelier --------------------------------------
## Register a 3-arm chandelier. Each call clears any prior registration so
## the chandelier list is canonical. `lights` should contain 3 OmniLight3D
## (or any Light3D) — fewer also works, but 3 is the design target.
func register_chandelier(lights: Array) -> void:
	# De-duplicate and validate.
	var cleaned: Array = []
	for l in lights:
		if l is Light3D and not cleaned.has(l):
			cleaned.append(l)
	if cleaned.is_empty():
		return
	_chandeliers.append({"lights": cleaned, "t": randf() * TAU})

## Stop animating this chandelier group (e.g. bulb blows, light switch off).
func unregister_chandelier(lights: Array) -> void:
	var cleaned: Array = []
	for l in lights:
		if l is Light3D and not cleaned.has(l):
			cleaned.append(l)
	var i: int = _chandeliers.size() - 1
	while i >= 0:
		var entry: Dictionary = _chandeliers[i]
		if entry.lights.size() == cleaned.size():
			var same: bool = true
			for l in cleaned:
				if not entry.lights.has(l):
					same = false
					break
			if same:
				_chandeliers.remove_at(i)
				return
		i -= 1

# --- Feature 7: Candle in window -------------------------------------------
## Mark a Light3D as a "candle in window" — a soft warm flicker visible
## from outside. Energy is multiplied and color drifts toward warm amber.
## Use for porch/upper-floor windows where a single light should read as
## a candle viewed from the yard.
func set_window_candle(light: Light3D) -> void:
	if light == null or _window_candles.has(light):
		return
	var phase: float = randf() * TAU
	var be: float = light.light_energy
	_window_candles[light] = {"phase": phase, "base_energy": be}

## Stop animating the window candle (e.g. snuffed out by wind).
func unset_window_candle(light: Light3D) -> void:
	if light == null:
		return
	_window_candles.erase(light)

# --- Feature 8: Emergency strobe (red flashing) ---------------------------
## Start a red emergency strobe on `light`. Flashing is unconditional until
## `stop_emergency_strobe` is called. Ideal for fire alarms / police beacons.
func start_emergency_strobe(light: Light3D) -> void:
	if light == null:
		return
	if not _emergency_strobes.has(light):
		_emergency_strobes[light] = {"t": 0.0, "base_color": light.light_color}

## Stop the strobe and the light's color will be left where it currently
## sits — typically you should follow up with a `light.light_color = base`
## at the call site if exact restoration matters.
func stop_emergency_strobe(light: Light3D) -> void:
	if light == null:
		return
	_emergency_strobes.erase(light)

# --- Feature 9: Lantern sway -----------------------------------------------
## Register a hanging lantern. The light's *position* will sway side-to-
## side with amplitude `amp` (defaults to 0.06m). Each lantern desyncs
## by its own random phase so a row of them feels alive.
func register_lantern(light: Light3D, amp: float = 0.06) -> void:
	if light == null or _lanterns.has(light):
		return
	_lanterns[light] = {
		"phase": randf() * TAU,
		"origin": light.position,
		"amp": max(0.0, amp),
	}

## Stop swaying (e.g. lantern set down on a table).
func unregister_lantern(light: Light3D) -> void:
	if light == null:
		return
	if _lanterns.has(light):
		# Restore origin so the lantern doesn't drift visually.
		light.position = _lanterns[light].origin
	_lanterns.erase(light)

# --- Feature 10: TV glow --------------------------------------------------
## Mark a light as a TV screen glow. Color hue drifts between cool blue
## and warm cyan over ~12s; energy has a very small breathing component
## so it reads as a screen, not a steady lamp. `base_color` is snapshotted
## from the current color on first registration so we don't fight any
## other system.
func set_tv_glow(light: Light3D) -> void:
	if light == null or _tv_glows.has(light):
		return
	_tv_glows[light] = {
		"phase": randf() * TAU,
		"base_energy": light.light_energy,
		"base_color": light.light_color,
	}

## Stop the TV glow (TV turned off).
func unset_tv_glow(light: Light3D) -> void:
	if light == null:
		return
	_tv_glows.erase(light)

# --- Per-frame --------------------------------------------------------------

func _process(delta: float) -> void:
	# Preferences can change while an effect is running (including from Pause).
	# Room breathing owns energy restoration; don't revive blackout-hidden lamps.
	if A11y.reduce_flashing:
		_strobe_dur = 0.0
		_strobe_t = 0.0
		if _lightning_t >= 0.0:
			for hit in _lightning_hits:
				var light: Light3D = hit.light
				if is_instance_valid(light): light.light_color = hit.base_color
			_lightning_hits.clear()
			_lightning_t = -1.0
	_tick_room_breath(delta)
	_tick_pre_burnout(delta)
	_tick_flashlight_cone(delta)
	_tick_strobe(delta)
	_tick_candle_flicker(delta)
	_tick_lightning(delta)
	_tick_color_shift(delta)
	_tick_night_shadows(delta)
	_tick_chandeliers(delta)
	_tick_window_candles(delta)
	_tick_emergency_strobes(delta)
	_tick_lanterns(delta)
	_tick_tv_glows(delta)

func _tick_room_breath(delta: float) -> void:
	for room_name in _room_lights.keys():
		var phase: float = float(_room_phase.get(room_name, 0.0)) + delta
		_room_phase[room_name] = phase
		var rng: Vector2 = ROOM_BREATH.get(room_name, Vector2(1.0, 1.0))
		# 5-second period sin in [-1, 1] -> lerp in [rng.x, rng.y].
		var k: float = 0.5 + 0.5 * sin(phase * (TAU / 5.0))
		var mult: float = lerpf(rng.x, rng.y, k)
		var base_color: Color = ROOM_COLOR_BASE.get(room_name, Color(1, 1, 1))
		var lights: Array = _room_lights.get(room_name, [])
		for l in lights:
			var light: Light3D = l as Light3D
			if light == null or not is_instance_valid(light):
				continue
			# Don't override lights that flicker on their own — they have their
			# own per-frame multiplier in flicker_light.gd.
			if light.get_script() != null:
				continue
			# Cache the base energy + base color on the first frame so we can
			# multiply without drifting.
			if not light.has_meta("base_energy"):
				light.set_meta("base_energy", light.light_energy)
			if not light.has_meta("base_color"):
				light.set_meta("base_color", base_color)
			var be: float = float(light.get_meta("base_energy"))
			var bc: Color = light.get_meta("base_color")
			light.light_energy = be * mult
			light.light_color = bc

func _tick_pre_burnout(delta: float) -> void:
	if _pre_burnout.is_empty():
		return
	var done: Array = []
	for light in _pre_burnout.keys():
		if not is_instance_valid(light):
			done.append(light)
			continue
		var entry: Dictionary = _pre_burnout[light]
		entry.t += delta
		var k: float = clampf(entry.t / 30.0, 0.0, 1.0)
		var base: Color = entry.base_color
		# Drift toward a deep red-amber, energy drops 5%.
		var target := Color(1.0, 0.35, 0.18).lerp(base, 1.0 - k)
		light.light_color = base.lerp(target, k)
		if light is OmniLight3D:
			# 5% drop over the 30s window.
			light.light_energy = light.light_energy * (1.0 - 0.05 * k)
		if k >= 1.0:
			done.append(light)
	for d in done:
		_pre_burnout.erase(d)

func _tick_flashlight_cone(_delta: float) -> void:
	if _flashlight_cone == null or _flashlight_cone_mat == null:
		return
	if _attached_flashlight == null or not is_instance_valid(_attached_flashlight):
		return
	# Hide the cone when the flashlight is off.
	var on := _attached_flashlight.light_energy > 0.05
	_flashlight_cone.visible = on
	if not on:
		return
	# Slight per-frame shimmer so the cone doesn't look painted-on.
	var t: float = float(Time.get_ticks_msec()) / 1000.0
	var a: float = 0.018 + 0.005 * sin(t * 3.0)
	_flashlight_cone_mat.albedo_color.a = a

# --- Feature 1: Strobe tick -------------------------------------------------
func _tick_strobe(delta: float) -> void:
	if A11y.reduce_flashing: return
	if _strobe_dur <= 0.0:
		return
	_strobe_t += delta
	if _strobe_t >= _strobe_dur:
		_strobe_dur = 0.0
		_strobe_t = 0.0
		return
	# 12 Hz square-ish pulse: lights go to 2x then 0.05x base each half-cycle.
	var k: float = 0.5 + 0.5 * sin(_strobe_t * TAU * 12.0)
	var mult: float = 2.0 if k > 0.5 else 0.05
	for room_name in _room_lights.keys():
		for l in _room_lights[room_name]:
			if l is Light3D and is_instance_valid(l) and l.has_meta("base_energy"):
				var be: float = float(l.get_meta("base_energy"))
				l.light_energy = be * mult

# --- Feature 2: Candle flicker tick ---------------------------------------
func _tick_candle_flicker(delta: float) -> void:
	if _candle_lights.is_empty():
		return
	var to_remove: Array = []
	for light in _candle_lights.keys():
		if not is_instance_valid(light):
			to_remove.append(light)
			continue
		var entry: Dictionary = _candle_lights[light]
		entry.phase += delta * (8.0 + randf() * 4.0)  # 8-12 Hz base flicker
		# Two-octave sin: a fast small wobble + a slower bigger dip.
		var a: float = sin(entry.phase) * 0.5 + sin(entry.phase * 2.3 + 1.1) * 0.25
		var mult: float = 1.0 if A11y.reduce_flashing else clampf(1.0 + a * 0.45, 0.35, 1.6)
		var be: float = float(entry.base_energy)
		light.light_energy = be * mult
		# Warm orange band, slightly desaturated by smoke.
		light.light_color = Color(1.0, 0.55, 0.20).lerp(
			Color(1.0, 0.70, 0.35), clampf(0.4 + 0.6 * mult, 0.0, 1.0))
	for d in to_remove:
		_candle_lights.erase(d)

# --- Feature 3: Lightning flash tick --------------------------------------
func _tick_lightning(delta: float) -> void:
	if A11y.reduce_flashing: return
	if _lightning_t < 0.0:
		return
	_lightning_t += delta
	if _lightning_t >= _lightning_dur:
		# Restore lights to their base color (room breathing takes over next frame).
		for h in _lightning_hits:
			var l: Light3D = h.light
			if is_instance_valid(l):
				l.light_color = h.base_color
		_lightning_hits.clear()
		_lightning_t = -1.0
		return
	var k: float = _lightning_t / _lightning_dur
	# Phase 1 (0..0.13): bright white flash. Phase 2 (0.13..1.0): dark afterglow
	# that linearly recovers.
	var mult: float = 0.0
	var color: Color = Color(1, 1, 1)
	if k < 0.13:
		# Sharp attack and decay inside the first 80ms.
		var pk: float = k / 0.13
		mult = 4.0 * (1.0 - pk)
		color = Color(1.0, 1.0, 1.0)
	else:
		var ak: float = (k - 0.13) / 0.87
		mult = lerpf(0.08, 1.0, ak)
		color = Color(1.0, 1.0, 1.0).lerp(Color(0.6, 0.65, 0.8), ak)
	for h in _lightning_hits:
		var l2: Light3D = h.light
		if not is_instance_valid(l2):
			continue
		l2.light_color = color
		if l2.has_meta("base_energy"):
			l2.light_energy = float(l2.get_meta("base_energy")) * mult

# --- Feature 4: Color shift tick ------------------------------------------
func _tick_color_shift(delta: float) -> void:
	_color_shift_phase += delta
	# 60s period, very low amplitude (0.04 around each axis).
	var k: float = 0.5 + 0.5 * sin(_color_shift_phase * (TAU / 60.0))
	var shift := Color(
		1.0 + 0.04 * sin(_color_shift_phase * 0.07),
		1.0 + 0.03 * sin(_color_shift_phase * 0.07 + 1.7),
		1.0 + 0.04 * sin(_color_shift_phase * 0.07 + 3.1),
		1.0)
	shift = shift.lerp(Color(1, 1, 1, 1), 1.0 - k * 0.5)
	# Apply a subtle multiplicative tint to each room's base color so it
	# breathes through the cycle. Only nudge when no strobe/lightning owns it.
	if _strobe_dur > 0.0 or _lightning_t >= 0.0:
		return
	for room_name in _room_lights.keys():
		var base: Color = ROOM_COLOR_BASE.get(room_name, Color(1, 1, 1))
		for l in _room_lights[room_name]:
			if l is Light3D and is_instance_valid(l) and l.has_meta("base_color"):
				l.set_meta("base_color", base * shift)

# --- Feature 5: Night shadow deepening tick -------------------------------
func _tick_night_shadows(_delta: float) -> void:
	if _night_progress <= 0.0:
		return
	# Soften shadow edges slightly and boost shadow opacity as night deepens.
	var soft: float = lerpf(0.0, 2.5, _night_progress)
	var bias: float = lerpf(0.0, 0.35, _night_progress)
	for room_name in _room_lights.keys():
		for l in _room_lights[room_name]:
			if l is Light3D and is_instance_valid(l):
				if l.shadow_enabled:
					l.shadow_blur = soft
					# NormalBias is the cheapest per-light shadow tweak; raise it
					# slightly to avoid acne when shadows get sharper at night.
					l.shadow_bias = bias

func _build_godray_for(omni: OmniLight3D) -> void:
	# A SpotLight3D with very low energy at the same position reads as a soft
	# volumetric shaft without contributing much to per-frame lighting cost.
	var spot := SpotLight3D.new()
	spot.position = omni.position
	spot.light_color = omni.light_color
	spot.light_energy = omni.light_energy * 0.10
	spot.spot_range = 5.0
	spot.spot_angle = 22.0
	spot.shadow_enabled = false
	spot.light_bake_mode = Light3D.BAKE_STATIC  # never pay live cost
	omni.get_parent().add_child(spot)
	# Auto-remove when the source light is freed.
	if not omni.tree_exited.is_connected(_on_light_freed):
		pass
	omni.tree_exited.connect(_on_light_freed.bind(spot))

func _on_light_freed(spot: Variant) -> void:
	# Untyped: at shutdown the bound spot can already be freed, and a typed parameter then fails to convert.
	if is_instance_valid(spot):
		(spot as Node).queue_free()

# --- Feature 6: Chandelier flicker tick -------------------------------------
# Each arm gets its own per-arm offset so the fixture reads as 3 flames
# in one housing, not 3 synced lights. Energy multiplier stays in
# [0.55, 1.25] — never goes out completely.
func _tick_chandeliers(delta: float) -> void:
	if _chandeliers.is_empty():
		return
	var i: int = _chandeliers.size() - 1
	while i >= 0:
		var entry: Dictionary = _chandeliers[i]
		entry.t += delta
		# If every light has been freed (chandelier parent removed),
		# drop the entry to avoid leaking.
		var any_alive: bool = false
		for l in entry.lights:
			if is_instance_valid(l):
				any_alive = true
				break
		if not any_alive:
			_chandeliers.remove_at(i)
			i -= 1
			continue
		var arm_index: int = 0
		var arm_count: int = entry.lights.size()
		for l in entry.lights:
			if not is_instance_valid(l):
				arm_index += 1
				continue
			var arm_phase: float = entry.t + float(arm_index) * 0.9
			# Two-octave sin so the flicker isn't a pure tone.
			var wobble: float = sin(arm_phase * 6.5) * 0.5 + sin(arm_phase * 11.0 + 1.3) * 0.25
			var mult: float = 1.0 if A11y.reduce_flashing else clampf(0.9 + wobble * 0.35, 0.55, 1.25)
			if not l.has_meta("base_energy"):
				l.set_meta("base_energy", l.light_energy)
			var be: float = float(l.get_meta("base_energy"))
			l.light_energy = be * mult
			arm_index += 1
		i -= 1

# --- Feature 7: Window candle tick -----------------------------------------
# Slow warm flicker. Multiplier band is wide (0.55..1.30) but the period
# is slow (~1.5s) so the eye reads it as a steady candle viewed through
# glass, not a strobe. Color skews warm amber.
func _tick_window_candles(delta: float) -> void:
	if _window_candles.is_empty():
		return
	var to_remove: Array = []
	for light in _window_candles.keys():
		if not is_instance_valid(light):
			to_remove.append(light)
			continue
		var entry: Dictionary = _window_candles[light]
		entry.phase += delta * (3.0 + randf() * 1.5)  # ~0.5 Hz base
		var wobble: float = sin(entry.phase) * 0.5 + sin(entry.phase * 1.7 + 0.6) * 0.3
		var mult: float = clampf(1.0 + wobble * 0.30, 0.55, 1.30)
		var be: float = float(entry.base_energy)
		light.light_energy = be * mult
		# Warm amber, slight saturation drift with the flicker.
		var warm: float = clampf(0.5 + 0.5 * mult, 0.0, 1.0)
		light.light_color = Color(1.0, 0.55, 0.20).lerp(Color(1.0, 0.75, 0.35), warm)
	for d in to_remove:
		_window_candles.erase(d)

# --- Feature 8: Emergency strobe tick --------------------------------------
# 2 Hz red flash with a short dark gap. The shape is: 0.0..0.45 ON at ~3x
# energy, 0.45..0.55 OFF (near zero), 0.55..1.0 ON again. This gives the
# classic two-pulse-per-second police/fire look.
func _tick_emergency_strobes(delta: float) -> void:
	if _emergency_strobes.is_empty():
		return
	var to_remove: Array = []
	for light in _emergency_strobes.keys():
		if not is_instance_valid(light):
			to_remove.append(light)
			continue
		var entry: Dictionary = _emergency_strobes[light]
		entry.t += delta
		if A11y.reduce_flashing:
			light.light_energy = 1.0
			light.light_color = Color(1.0,0.15,0.10)
			continue
		# 2 Hz = 0.5s per cycle. Use TAU * 2.
		var k: float = fmod(entry.t, 0.5) / 0.5
		var on: bool = k < 0.45 or k > 0.55
		if on:
			light.light_energy = 3.0
			light.light_color = Color(1.0, 0.15, 0.10)
		else:
			light.light_energy = 0.02
			light.light_color = Color(0.3, 0.0, 0.0)
	for d in to_remove:
		_emergency_strobes.erase(d)

# --- Feature 9: Lantern sway tick ------------------------------------------
# Sinusoidal lateral sway with a small energy wobble so a wind gust or
# passerby feels alive. Amplitude is per-lantern (set at registration).
func _tick_lanterns(delta: float) -> void:
	if _lanterns.is_empty():
		return
	var to_remove: Array = []
	for light in _lanterns.keys():
		if not is_instance_valid(light):
			to_remove.append(light)
			continue
		var entry: Dictionary = _lanterns[light]
		entry.phase += delta * 1.4  # ~0.22 Hz sway
		var origin: Vector3 = entry.origin
		var amp: float = float(entry.amp)
		# Sway on local X (the "side" of the lantern as it hangs).
		var offset: float = sin(entry.phase) * amp
		var offset2: float = cos(entry.phase * 0.7 + 0.5) * amp * 0.4  # a touch of Z drift
		light.position = origin + Vector3(offset, 0.0, offset2)
		# Tiny energy wobble: 0.92..1.04.
		var mult: float = 0.98 + 0.06 * sin(entry.phase * 1.3)
		if not light.has_meta("base_energy"):
			light.set_meta("base_energy", light.light_energy)
		light.light_energy = float(light.get_meta("base_energy")) * mult
	for d in to_remove:
		_lanterns.erase(d)

# --- Feature 10: TV glow tick ----------------------------------------------
# Hue drifts between cool blue (0.55, 0.75, 1.00) and warm cyan
# (0.75, 0.95, 1.00) over ~12s, with a small energy breathing so the
# glow feels like screen content rather than a static lamp.
func _tick_tv_glows(delta: float) -> void:
	if _tv_glows.is_empty():
		return
	var to_remove: Array = []
	for light in _tv_glows.keys():
		if not is_instance_valid(light):
			to_remove.append(light)
			continue
		var entry: Dictionary = _tv_glows[light]
		entry.phase += delta * (0.5 + randf() * 0.2)  # 0.5..0.7 Hz
		var k: float = 0.5 + 0.5 * sin(entry.phase)
		var c1 := Color(0.55, 0.75, 1.00)
		var c2 := Color(0.75, 0.95, 1.00)
		light.light_color = c1.lerp(c2, k)
		# Energy stays subtle (0.85..1.05) so it never overpowers.
		var emult: float = 0.95 + 0.10 * sin(entry.phase * 1.3 + 0.4)
		light.light_energy = float(entry.base_energy) * emult
	for d in to_remove:
		_tv_glows.erase(d)
