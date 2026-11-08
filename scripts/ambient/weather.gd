extends Node

## WeatherSystem — drives five outdoor weather effects that pile on top of the
## house's existing ambient layers:
##   1. Light rain        — GPU rain particles + soft patter SFX
##   2. Heavy rain        — denser particles, louder SFX, random lightning flash
##   3. Wind storm        — leaves blowing past windows + wind SFX (Act 4)
##   4. Snow              — slow white particles drifting (rare, winter only)
##   5. Fog               — thick grey ambient color + reduced visibility
##
## Triggers are gated by Night.phase (Acts) AND a per-event random chance.
## Each event lasts between 30s and 2 minutes, then the system rolls for the
## next one. Particles live on the house scene root so the world-space rain
## falls past the windows regardless of where the player is.
##
## Wired by game_manager.gd via _ensure_weather(); follows the same pattern
## as _paranoid_events / _ending_sequences so it inherits PROCESS_MODE_ALWAYS
## via Game (so it can keep ticking if the player pauses, but we still gate
## by Night.survived in _process for the night-over fade-out).

# Tunables ----------------------------------------------------------
const POLL_INTERVAL_S := 8.0       # how often to roll for the next event
const MIN_DURATION_S := 30.0       # 30 seconds (per spec)
const MAX_DURATION_S := 120.0      # 2 minutes (per spec)
const HOUSE_CENTER := Vector3(12.0, 0.0, 4.0)  # roughly house center for emitter placement

# Audio file paths (procedural WAVs, generated on first use)
const RAIN_LIGHT_WAV := "res://assets/audio/weather_rain_light.tres"
const RAIN_HEAVY_WAV := "res://assets/audio/weather_rain_heavy.tres"
const WIND_STORM_WAV := "res://assets/audio/weather_wind_storm.tres"
const SNOW_WAV := "res://assets/audio/weather_snow.tres"
const FOG_WAV := "res://assets/audio/weather_fog.tres"
const THUNDER_WAV := "res://assets/audio/weather_thunder.tres"
const LEAVES_WAV := "res://assets/audio/weather_leaves.tres"

# Weather types
enum WeatherType {
	NONE,
	LIGHT_RAIN,
	HEAVY_RAIN,
	WIND_STORM,
	SNOW,
	FOG,
}

# State -------------------------------------------------------------
var _current: int = WeatherType.NONE
var _time_left: float = 0.0
var _poll_acc: float = 0.0
var _lightning_acc: float = 0.0  # for random lightning in heavy rain

# Resources built in _ready
var _world_environment: WorldEnvironment = null
var _env_resource: Environment = null
var _base_fog_density: float = 0.02
var _base_fog_color: Color = Color(0.03, 0.04, 0.08, 1.0)
var _base_ambient_energy: float = 0.25

# Active effect nodes (re-used across events)
var _rain_particles_light: GPUParticles3D = null
var _rain_particles_heavy: GPUParticles3D = null
var _wind_particles: GPUParticles3D = null
var _snow_particles: GPUParticles3D = null
var _fog_particles: GPUParticles3D = null  # slow drifting motes for the fog

# Visual "flash" for lightning (canvas overlay) + leaf sprites
var _flash_rect: ColorRect = null
var _flash_tween: Tween = null

# Active audio players (so we can stop them cleanly)
var _ambient_player: AudioStreamPlayer = null  # primary weather bed
var _wind_player: AudioStreamPlayer = null      # wind storm SFX
var _thunder_players: Array[AudioStreamPlayer] = []  # pool of 2 for lightning
var _leaves_player: AudioStreamPlayer = null

# Per-event tuning snapshot
var _active_density: float = 0.0  # snow/fog density override

# Winter detection: Time.get_datetime_dict_from_system().month in {12,1,2}
func _is_winter() -> bool:
	var d := Time.get_datetime_dict_from_system()
	var m: int = int(d.get("month", 0))
	return m == 12 or m == 1 or m == 2

func _ready() -> void:
	# Cache the WorldEnvironment + baseline values (before we mutate them).
	_cache_world_environment()
	# Pre-generate the audio files so we never block mid-event.
	_ensure_audio_files()
	# Build all the particle systems up front and keep them disabled.
	_build_rain_light()
	_build_rain_heavy()
	_build_wind()
	_build_snow()
	_build_fog()
	# Build the canvas flash overlay for lightning (added to scene root lazily).
	_build_flash_overlay()
	# Build the audio players (added as children of self so they get cleaned up).
	_build_audio_players()
	# Schedule the very first roll after a small initial delay.
	_poll_acc = POLL_INTERVAL_S * 0.5

func _process(delta: float) -> void:
	# Night over -> fade everything out and stop.
	if Night and Night.survived:
		_end_current(false)
		return
	# Count down the current event.
	if _current != WeatherType.NONE:
		_time_left -= delta
		if _time_left <= 0.0:
			_end_current(true)
		else:
			_tick_active(delta)
	# Poll for the next event.
	_poll_acc -= delta
	if _poll_acc <= 0.0:
		_poll_acc = POLL_INTERVAL_S
		if _current == WeatherType.NONE:
			_try_start_event()

# --- Event selection ----------------------------------------------
func _try_start_event() -> void:
	var phase: int = Night.phase if Night else 0
	# Build a weighted list of candidates based on phase + season.
	var candidates: Array = []
	# Light rain: always possible from Act 3 onward.
	if phase >= Night.Phase.ACT_3:
		for _i in 4:
			candidates.append(WeatherType.LIGHT_RAIN)
	# Heavy rain: only Acts 3+.
	if phase >= Night.Phase.ACT_3:
		for _i in 3:
			candidates.append(WeatherType.HEAVY_RAIN)
	# Wind storm: Act 4 (storm-night).
	if phase >= Night.Phase.ACT_4:
		for _i in 4:
			candidates.append(WeatherType.WIND_STORM)
	# Fog: any Act 2+ (atmospheric).
	if phase >= Night.Phase.ACT_2:
		for _i in 2:
			candidates.append(WeatherType.FOG)
	# Snow: rare, only in winter AND any Act 2+.
	if phase >= Night.Phase.ACT_2 and _is_winter():
		candidates.append(WeatherType.SNOW)
	if candidates.is_empty():
		return
	var pick: int = candidates[randi() % candidates.size()]
	_start_event(pick)

func _start_event(t: int) -> void:
	_current = t
	_time_left = randf_range(MIN_DURATION_S, MAX_DURATION_S)
	_lightning_acc = 0.0
	match t:
		WeatherType.LIGHT_RAIN:
			_enable_particles(_rain_particles_light, true)
			_play_loop(_ambient_player, RAIN_LIGHT_WAV, -18.0)
		WeatherType.HEAVY_RAIN:
			_enable_particles(_rain_particles_heavy, true)
			_play_loop(_ambient_player, RAIN_HEAVY_WAV, -12.0)
		WeatherType.WIND_STORM:
			_enable_particles(_wind_particles, true)
			_play_loop(_wind_player, WIND_STORM_WAV, -10.0)
			_play_loop(_leaves_player, LEAVES_WAV, -22.0)
		WeatherType.SNOW:
			_enable_particles(_snow_particles, true)
			_play_loop(_ambient_player, SNOW_WAV, -22.0)
		WeatherType.FOG:
			_enable_particles(_fog_particles, true)
			_play_loop(_ambient_player, FOG_WAV, -24.0)
			_apply_fog_override(true)

func _end_current(restart_poll: bool) -> void:
	if _current == WeatherType.NONE:
		return
	_enable_particles(_rain_particles_light, false)
	_enable_particles(_rain_particles_heavy, false)
	_enable_particles(_wind_particles, false)
	_enable_particles(_snow_particles, false)
	_enable_particles(_fog_particles, false)
	if _ambient_player and _ambient_player.playing:
		_ambient_player.stop()
	if _wind_player and _wind_player.playing:
		_wind_player.stop()
	if _leaves_player and _leaves_player.playing:
		_leaves_player.stop()
	for p in _thunder_players:
		if p and p.playing:
			p.stop()
	_apply_fog_override(false)
	_current = WeatherType.NONE
	_time_left = 0.0
	if restart_poll:
		_poll_acc = POLL_INTERVAL_S

func _tick_active(delta: float) -> void:
	match _current:
		WeatherType.HEAVY_RAIN:
			_lightning_acc -= delta
			if _lightning_acc <= 0.0:
				_lightning_acc = randf_range(3.0, 9.0)
				_trigger_lightning()
		WeatherType.FOG:
			# Subtle density breathing (between 0.04 and 0.06).
			if _env_resource and is_instance_valid(_env_resource):
				var breathe: float = 0.05 + 0.01 * sin(Time.get_ticks_msec() / 1000.0 * 0.25)
				_env_resource.fog_density = breathe

# --- Visuals: particle systems ------------------------------------
func _build_rain_light() -> void:
	_rain_particles_light = _make_rain_particles(120, Vector3(0.4, 0.35, 0.4), Color(0.72, 0.82, 1.0, 0.55), -3.5)

func _build_rain_heavy() -> void:
	_rain_particles_heavy = _make_rain_particles(420, Vector3(0.6, 0.5, 0.6), Color(0.78, 0.86, 1.0, 0.7), -5.0)

func _make_rain_particles(amount: int, box: Vector3, col: Color, fall_speed: float) -> GPUParticles3D:
	var p := GPUParticles3D.new()
	p.amount = amount
	p.lifetime = 2.0
	p.preprocess = 1.0
	p.explosiveness = 0.0
	p.randomness = 0.4
	p.fixed_fps = 30
	p.local_coords = false
	p.emitting = false
	p.one_shot = false
	# Big box around the whole house; particles fall straight down past windows.
	p.visibility_aabb = AABB(Vector3(-15.0, -3.0, -10.0), Vector3(40.0, 12.0, 30.0))
	p.position = HOUSE_CENTER + Vector3(0, 6.0, 0)
	var mat := ParticleProcessMaterial.new()
	mat.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	mat.emission_box_extents = box
	mat.direction = Vector3(0.05, -1.0, 0.0)
	mat.spread = 4.0
	mat.initial_velocity_min = fall_speed * 0.8
	mat.initial_velocity_max = fall_speed
	mat.gravity = Vector3(0, fall_speed * 1.5, 0)
	mat.scale_min = 0.005
	mat.scale_max = 0.012
	mat.color = col
	p.process_material = mat
	# Use a thin quad mesh as the draw pass (looks like rain streaks).
	var qm := QuadMesh.new()
	qm.size = Vector2(0.012, 0.18)
	var dm := StandardMaterial3D.new()
	dm.albedo_color = col
	dm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	dm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	dm.vertex_color_use_as_albedo = false
	qm.material = dm
	p.draw_pass_1 = qm
	add_child(p)
	return p

func _build_wind() -> void:
	# Leaves blowing past the windows: small fast quads in horizontal streaks.
	var p := GPUParticles3D.new()
	p.amount = 80
	p.lifetime = 4.0
	p.preprocess = 1.5
	p.randomness = 0.6
	p.fixed_fps = 30
	p.local_coords = false
	p.emitting = false
	p.visibility_aabb = AABB(Vector3(-12.0, 0.5, -8.0), Vector3(28.0, 8.0, 18.0))
	p.position = HOUSE_CENTER
	var mat := ParticleProcessMaterial.new()
	mat.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	mat.emission_box_extents = Vector3(0.1, 4.0, 6.0)
	mat.direction = Vector3(-1.0, 0.05, 0.0)
	mat.spread = 8.0
	mat.initial_velocity_min = 4.0
	mat.initial_velocity_max = 7.0
	mat.gravity = Vector3(0, -0.2, 0)
	mat.scale_min = 0.04
	mat.scale_max = 0.08
	# Brown-green leaf color.
	mat.color = Color(0.45, 0.5, 0.25, 0.85)
	p.process_material = mat
	var qm := QuadMesh.new()
	qm.size = Vector2(0.08, 0.08)
	var dm := StandardMaterial3D.new()
	dm.albedo_color = Color(0.45, 0.5, 0.25, 0.85)
	dm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	dm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	dm.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	qm.material = dm
	p.draw_pass_1 = qm
	add_child(p)
	_wind_particles = p

func _build_snow() -> void:
	var p := GPUParticles3D.new()
	p.amount = 200
	p.lifetime = 8.0
	p.preprocess = 3.0
	p.randomness = 0.7
	p.fixed_fps = 20
	p.local_coords = false
	p.emitting = false
	p.visibility_aabb = AABB(Vector3(-15.0, -3.0, -10.0), Vector3(40.0, 12.0, 30.0))
	p.position = HOUSE_CENTER + Vector3(0, 7.0, 0)
	var mat := ParticleProcessMaterial.new()
	mat.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	mat.emission_box_extents = Vector3(4.0, 0.1, 3.0)
	mat.direction = Vector3(0.1, -1.0, 0.05)
	mat.spread = 25.0
	mat.initial_velocity_min = 0.4
	mat.initial_velocity_max = 0.8
	mat.gravity = Vector3(0, -0.3, 0)
	mat.scale_min = 0.015
	mat.scale_max = 0.04
	mat.color = Color(0.95, 0.97, 1.0, 0.85)
	p.process_material = mat
	var qm := QuadMesh.new()
	qm.size = Vector2(0.03, 0.03)
	var dm := StandardMaterial3D.new()
	dm.albedo_color = Color(0.95, 0.97, 1.0, 0.9)
	dm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	dm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	dm.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	qm.material = dm
	p.draw_pass_1 = qm
	add_child(p)
	_snow_particles = p

func _build_fog() -> void:
	# Very slow drifting motes to give the fog visible motion.
	var p := GPUParticles3D.new()
	p.amount = 60
	p.lifetime = 12.0
	p.preprocess = 4.0
	p.randomness = 0.4
	p.fixed_fps = 15
	p.local_coords = false
	p.emitting = false
	p.visibility_aabb = AABB(Vector3(-12.0, 0.0, -8.0), Vector3(28.0, 6.0, 18.0))
	p.position = HOUSE_CENTER + Vector3(0, 1.5, 0)
	var mat := ParticleProcessMaterial.new()
	mat.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	mat.emission_box_extents = Vector3(8.0, 1.0, 5.0)
	mat.direction = Vector3(0.2, 0.0, 0.1)
	mat.spread = 20.0
	mat.initial_velocity_min = 0.05
	mat.initial_velocity_max = 0.15
	mat.gravity = Vector3(0, 0.0, 0)
	mat.scale_min = 0.3
	mat.scale_max = 0.7
	mat.color = Color(0.55, 0.58, 0.62, 0.35)
	p.process_material = mat
	var qm := QuadMesh.new()
	qm.size = Vector2(0.6, 0.6)
	var dm := StandardMaterial3D.new()
	dm.albedo_color = Color(0.55, 0.58, 0.62, 0.35)
	dm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	dm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	dm.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	qm.material = dm
	p.draw_pass_1 = qm
	add_child(p)
	_fog_particles = p

func _enable_particles(p: GPUParticles3D, on: bool) -> void:
	if p == null:
		return
	p.emitting = on
	p.visible = on

# --- Lightning flash (canvas overlay) ------------------------------
func _build_flash_overlay() -> void:
	# Lazy: we only build when heavy rain fires a flash, to keep the cost off
	# the common path. Stored under the scene's UI layer if available.
	pass

func _ensure_flash_overlay() -> void:
	if _flash_rect != null and is_instance_valid(_flash_rect):
		return
	_flash_rect = ColorRect.new()
	_flash_rect.name = "WeatherFlash"
	_flash_rect.color = Color(1.0, 1.0, 1.0, 0.0)
	_flash_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_flash_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	# Find a CanvasLayer to add under; if none, add directly to the scene root.
	var ui_layer := _find_ui_canvas_layer()
	if ui_layer:
		ui_layer.add_child(_flash_rect)
	else:
		var scene := get_tree().current_scene
		if scene:
			var cl := CanvasLayer.new()
			cl.layer = 100
			scene.add_child(cl)
			cl.add_child(_flash_rect)

func _find_ui_canvas_layer() -> CanvasLayer:
	var scene := get_tree().current_scene
	if scene == null:
		return null
	for c in scene.get_children():
		if c is CanvasLayer:
			return c
	return null

func _trigger_lightning() -> void:
	_ensure_flash_overlay()
	if _flash_rect == null:
		return
	# Pick a free thunder player.
	var p: AudioStreamPlayer = null
	for tp in _thunder_players:
		if not tp.playing:
			p = tp
			break
	if p == null and _thunder_players.size() > 0:
		p = _thunder_players[0]
	if p:
		if ResourceLoader.exists(THUNDER_WAV):
			p.stream = load(THUNDER_WAV)
			p.volume_db = randf_range(-6.0, -2.0)
			p.pitch_scale = randf_range(0.85, 1.1)
			p.play()
	# Flash: 80ms ramp up, 120ms ramp down.
	if _flash_tween and _flash_tween.is_running():
		_flash_tween.kill()
	_flash_rect.color = Color(1.0, 1.0, 1.0, 0.0)
	_flash_tween = create_tween()
	_flash_tween.tween_property(_flash_rect, "color:a", 0.55, 0.08)
	_flash_tween.tween_property(_flash_rect, "color:a", 0.0, 0.12)

# --- Fog override (WorldEnvironment) -------------------------------
func _cache_world_environment() -> void:
	var scene := get_tree().current_scene
	if scene == null:
		return
	var we := scene.get_node_or_null("Environment") as WorldEnvironment
	if we == null:
		return
	_world_environment = we
	_env_resource = we.environment
	if _env_resource:
		_base_fog_density = _env_resource.fog_density
		_base_fog_color = _env_resource.fog_light_color
		_base_ambient_energy = _env_resource.ambient_light_energy

func _apply_fog_override(on: bool) -> void:
	if _env_resource == null or not is_instance_valid(_env_resource):
		return
	if on:
		_env_resource.fog_density = 0.05
		_env_resource.fog_light_color = Color(0.45, 0.48, 0.52, 1.0)
		_env_resource.ambient_light_energy = _base_ambient_energy * 0.7
	else:
		_env_resource.fog_density = _base_fog_density
		_env_resource.fog_light_color = _base_fog_color
		_env_resource.ambient_light_energy = _base_ambient_energy

# --- Audio ---------------------------------------------------------
func _build_audio_players() -> void:
	_ambient_player = AudioStreamPlayer.new()
	_ambient_player.bus = "Ambient"
	_ambient_player.volume_db = -24.0
	add_child(_ambient_player)
	_wind_player = AudioStreamPlayer.new()
	_wind_player.bus = "Ambient"
	_wind_player.volume_db = -12.0
	add_child(_wind_player)
	_leaves_player = AudioStreamPlayer.new()
	_leaves_player.bus = "Ambient"
	_leaves_player.volume_db = -22.0
	add_child(_leaves_player)
	for i in 2:
		var tp := AudioStreamPlayer.new()
		tp.bus = "Ambient"
		tp.volume_db = -4.0
		add_child(tp)
		_thunder_players.append(tp)

func _play_loop(player: AudioStreamPlayer, path: String, vol: float) -> void:
	if player == null:
		return
	if not ResourceLoader.exists(path):
		_generate_audio_for(path)
	if not ResourceLoader.exists(path):
		return
	player.stream = load(path)
	player.volume_db = vol
	player.play()

# --- Procedural WAV generation -------------------------------------
# Saves to res:// so the audio manager / future runs can find them.
func _ensure_audio_files() -> void:
	_ensure_wav(RAIN_LIGHT_WAV, _gen_rain_light)
	_ensure_wav(RAIN_HEAVY_WAV, _gen_rain_heavy)
	_ensure_wav(WIND_STORM_WAV, _gen_wind_storm)
	_ensure_wav(SNOW_WAV, _gen_snow)
	_ensure_wav(FOG_WAV, _gen_fog)
	_ensure_wav(THUNDER_WAV, _gen_thunder)
	_ensure_wav(LEAVES_WAV, _gen_leaves)

func _ensure_wav(path: String, gen: Callable) -> void:
	if ResourceLoader.exists(path):
		return
	_generate_audio_for(path, gen)

func _generate_audio_for(path: String, gen: Callable = Callable()) -> void:
	var dir := path.get_base_dir()
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(dir))
	var which := path.get_file().get_basename().to_lower()
	var stream: AudioStream = null
	match which:
		"weather_rain_light": stream = _gen_rain_light()
		"weather_rain_heavy": stream = _gen_rain_heavy()
		"weather_wind_storm": stream = _gen_wind_storm()
		"weather_snow": stream = _gen_snow()
		"weather_fog": stream = _gen_fog()
		"weather_thunder": stream = _gen_thunder()
		"weather_leaves": stream = _gen_leaves()
	if stream == null:
		return
	ResourceSaver.save(stream, path)

# Light rain: soft white-noise patter, looped.
func _gen_rain_light() -> AudioStream:
	var sr := 22050
	var dur := 4.0
	return _build_loop_wav(sr, dur, "rain_light")

func _gen_rain_heavy() -> AudioStream:
	var sr := 22050
	var dur := 4.0
	return _build_loop_wav(sr, dur, "rain_heavy")

func _gen_wind_storm() -> AudioStream:
	var sr := 22050
	var dur := 6.0
	return _build_loop_wav(sr, dur, "wind_storm")

func _gen_snow() -> AudioStream:
	var sr := 22050
	var dur := 6.0
	return _build_loop_wav(sr, dur, "snow")

func _gen_fog() -> AudioStream:
	var sr := 22050
	var dur := 8.0
	return _build_loop_wav(sr, dur, "fog")

func _gen_thunder() -> AudioStream:
	var sr := 22050
	var dur := 2.5
	return _build_loop_wav(sr, dur, "thunder")

func _gen_leaves() -> AudioStream:
	var sr := 22050
	var dur := 3.0
	return _build_loop_wav(sr, dur, "leaves")

# Shared builder. Procedurally synthesizes a short seamless loop of the
# requested "kind". All kept cheap so it runs once at boot.
func _build_loop_wav(sr: int, dur: float, kind: String) -> AudioStream:
	var n := int(sr * dur)
	var data := PackedByteArray()
	data.resize(n * 2)
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(kind)
	for i in range(n):
		var t := float(i) / sr
		var s: float = 0.0
		match kind:
			"rain_light":
				# Soft noise, lightly band-passed.
				var noise: float = rng.randf_range(-1.0, 1.0)
				s = noise * 0.35
				s += sin(t * 1800.0 * TAU) * 0.05
			"rain_heavy":
				# Dense noise + occasional drops.
				var noise: float = rng.randf_range(-1.0, 1.0)
				s = noise * 0.6
				s += sin(t * 2400.0 * TAU) * 0.08
				if rng.randf() < 0.0008:
					s += rng.randf_range(-1.0, 1.0) * 0.6
			"wind_storm":
				# Modulated brown noise with a slow LFO.
				var noise: float = rng.randf_range(-1.0, 1.0)
				var lfo: float = 0.5 + 0.4 * sin(t * 0.7 * TAU)
				s = noise * lfo * 0.7
				s += sin(t * 110.0 * TAU) * 0.15 * lfo
			"snow":
				# Very low noise + faint wind bed.
				var noise: float = rng.randf_range(-1.0, 1.0)
				s = noise * 0.12
				s += sin(t * 220.0 * TAU) * 0.04
			"fog":
				# Deep muffled drone, almost subliminal.
				s = sin(t * 70.0 * TAU) * 0.18
				s += sin(t * 110.0 * TAU) * 0.08
				var noise: float = rng.randf_range(-1.0, 1.0)
				s += noise * 0.05
			"thunder":
				# Low rumble: 60Hz with falling pitch and noise burst at start.
				var env: float = exp(-t * 0.8)
				s = sin(t * (60.0 + 20.0 * (1.0 - t / dur)) * TAU) * 0.7 * env
				var noise: float = rng.randf_range(-1.0, 1.0)
				s += noise * 0.4 * env
			"leaves":
				# Rustle: short noise bursts modulated by gust LFO.
				var noise: float = rng.randf_range(-1.0, 1.0)
				var lfo: float = 0.3 + 0.7 * pow(0.5 + 0.5 * sin(t * 1.4 * TAU), 2.0)
				s = noise * 0.4 * lfo
			_:
				s = 0.0
		s = clampf(s, -1.0, 1.0)
		var v: int = int(s * 32767.0)
		data[i * 2] = v & 0xFF
		data[i * 2 + 1] = (v >> 8) & 0xFF
	var a := AudioStreamWAV.new()
	a.format = AudioStreamWAV.FORMAT_16_BITS
	a.mix_rate = sr
	a.data = data
	a.loop_mode = AudioStreamWAV.LOOP_FORWARD
	a.loop_begin = 0
	a.loop_end = n
	return a