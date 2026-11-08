extends Node

## Ending Sequences (cinematic choreography for endings A/B/C/D).
## Attached as a child of Game (autoload) so it inherits PROCESS_MODE_ALWAYS
## (Game sets its own process_mode = PROCESS_MODE_ALWAYS).
##
## Responsibilities:
##   - Drives the in-world *moment* of each ending (lights, particles,
##     camera, audio cues). These run in parallel with the existing
##     Game.queue_ending() note + end-card flow.
##   - Stops/starts background hum, plays procedural stingers and voices.
##   - Reads/writes WorldEnvironment for the dawn shift (Ending A).
##   - Drives steam emitter bursts (Ending A) and pauses flicker scripts
##     (Ending D).
##
## All visuals are ColorRect / Label / GPUParticles3D; all audio routes
## through Audio.play_sfx / Audio.play_stinger / Audio.play_voice.

const EndingCard := preload("res://scripts/ui/ending_card.gd")

# Path constants for procedural audio (saved under res://assets/audio/...)
const VOICE_DIR := "res://assets/audio/voice/"
const CHORD_PATH := VOICE_DIR + "ending_a_chord.tres"
const WHISPER_PATH := VOICE_DIR + "ending_b_whisper.tres"
const PHONE_RING_PATH := VOICE_DIR + "ending_c_ring.tres"
const TYPEWRITER_CLICK_PATH := VOICE_DIR + "ending_c_typeclick.tres"

# Runtime references ------------------------------------------------------
var _ending_card: Control = null
var _active_tween: Tween = null
var _steam_intensify_timer: float = 0.0
var _steam_base_amounts: Array[int] = []
var _steam_emitters: Array[GPUParticles3D] = []
var _steam_mat_refs: Array[ParticleProcessMaterial] = []

# Ending D (Forgiveness) world-state caches
var _original_ambient_energy: float = 0.25
var _original_ambient_color: Color = Color(0.05, 0.06, 0.11, 1.0)
var _original_sky_top: Color = Color(0.015, 0.02, 0.06, 1.0)
var _original_sky_horizon: Color = Color(0.05, 0.06, 0.11, 1.0)
var _paused_flickers: Array[Node] = []

# Polish state caches (slow-mo / color grading / camera orbit / music swell)
var _original_time_scale: float = 1.0
var _original_brightness: float = 1.0
var _original_contrast: float = 1.0
var _original_saturation: float = 1.0
var _original_color_correction: Color = Color(1, 1, 1, 1)
var _slow_mo_active: bool = false
var _letterbox_top: ColorRect = null
var _letterbox_bottom: ColorRect = null
var _orbit_tween: Tween = null


func _ready() -> void:
	# Make sure the card node is built once. It lives inside our subtree so
	# the autoload process_mode applies.
	pass


# ---------------------------------------------------------------------------
# PUBLIC API (called from game_manager / interactables)
# ---------------------------------------------------------------------------

## Ending A — "6:00 AM". Cinematic dawn: slow fade in, warm light flood,
## humming stops, soft chord, steam intensifies, opposite chair pulls out.
func play_ending_a() -> void:
	# 1.5s slow fade from black
	var flash: ColorRect = _get_flash_rect()
	if flash:
		flash.color = Color(0, 0, 0, 1.0)
		var t := create_tween()
		t.tween_property(flash, "color:a", 0.0, 1.5)
	# Stop background hum (the morning has come)
	Audio.stop_humming()
	# Dawn light flood — read current WorldEnvironment, shift to warm + bright
	var env := _get_world_environment()
	if env:
		_original_ambient_energy = env.environment.ambient_light_energy
		_original_ambient_color = env.environment.ambient_light_color
		var t2 := create_tween()
		t2.set_parallel(true)
		t2.tween_property(env.environment, "ambient_light_energy", 1.0, 2.0)
		t2.tween_property(env.environment, "ambient_light_color", Color(1.0, 0.85, 0.7), 2.0)
	# Sunlight directional light bump
	var sun := _find_sunlight()
	if sun:
		var ts := create_tween()
		ts.set_parallel(true)
		ts.tween_property(sun, "light_energy", 1.4, 2.0)
		ts.tween_property(sun, "light_color", Color(1.0, 0.92, 0.78), 2.0)
	# Procedural chord: 3 sine waves at 220/330/440Hz, 1.5s
	Audio.play_stinger(_ensure_chord(), -2.0)
	# Steam emitters intensify for 2s (look up via StoryDetails)
	_intensify_steam(2.0, 2.5)
	# Opposite chair pull-out — 30° rotation over 3s
	_rotate_other_chair(deg_to_rad(30.0), 3.0)
	# ---- 5 Ending Enhancements ----
	# (1) Per-Act camera dolly — pan toward the opposite chair (where the
	# uncle will eventually sit) over 3s to reveal the empty seat filling.
	_dolly_camera_to(Vector3(0.0, deg_to_rad(-8.0), 0.0), Vector3(2.0, 0.0, 2.0), 3.0)
	# (2) Background music — Ending A "sunrise" theme crossfades in.
	if Audio.has_method("play_music"):
		Audio.play_music("ending_a", -6.0, 2.0)
	# (3) Voice over — whispered narration ("Welcome home, Aarav.").
	if Audio.has_method("play_voice"):
		Audio.play_voice("ending_a", -4.0)
	# (4) Screen zoom — slow FOV zoom toward the table.
	_zoom_camera(2.5, 4.0)
	# (5) Color shift — final warm golden tint holds.
	_apply_color_tint(Color(1.0, 0.86, 0.62, 0.18), 2.5)
	# ---- 5 Ending Polish Features ----
	# (1) Slow motion — easing into dawn should feel dreamlike.
	_apply_slow_motion(0.55, 4.0)
	# (2) Color grading — warm/golden grade for the sunrise ending.
	_apply_color_grading(Color(1.0, 0.85, 0.55), 0.7, 2.5)
	# (3) Music swell — chord hits hard at the dawn reveal.
	_apply_music_swell(2.0, 1.5, 4.0, 2.5)
	# (4) Camera orbit — slow 90° pan around the player for a heroic reveal.
	_spin_camera_orbit(3.5, 1.4, deg_to_rad(90.0), 4.5)
	# (5) Letterbox bars — cinematic 2.39:1 framing for the sunrise reveal.
	_apply_letterbox(0.12, 0.8, 4.0)


## Ending B — "THE LOOP" (3rd catch).
## Black flash → Guest leans in for 2s → whispered line via voice WAV →
## 2s black → respawn (handled by game_manager) → note shows for 5s →
## end card.
func play_ending_b() -> void:
	# Black flash immediately
	var flash: ColorRect = _get_flash_rect()
	if flash:
		flash.color = Color(0, 0, 0, 1.0)
	# Guest "leans in" — rotate the Guest's Model node ~25° forward over 2s
	var guest := _get_guest()
	if guest:
		var model: Node3D = guest.get_node_or_null("Model")
		if model == null:
			model = guest
		var t := create_tween()
		t.tween_property(model, "rotation:x", deg_to_rad(25.0), 2.0)
	# Procedural whisper — filtered noise, very low volume
	var whisper := _ensure_whisper()
	if whisper:
		Audio.play_sfx(whisper, -18.0)
	# 2s black hold, then fade out
	var tt := create_tween()
	tt.tween_interval(2.0)
	if flash:
		tt.tween_property(flash, "color:a", 0.0, 0.6)
	# ---- 5 Ending Enhancements ----
	# (1) Per-Act camera dolly — slow tilt + push toward the Guest (the loop
	# tightens; the player is drawn into the trap).
	_dolly_camera_to(Vector3(0.0, deg_to_rad(6.0), 0.0), Vector3(1.2, 0.0, 1.2), 2.5)
	# (2) Background music — "sad loop" theme.
	if Audio.has_method("play_music"):
		Audio.play_music("ending_b", -8.0, 1.5)
	# (3) Voice over — whispered narration ("You were never leaving.").
	if Audio.has_method("play_voice"):
		Audio.play_voice("ending_b", -6.0)
	# (4) Screen zoom — claustrophobic tight zoom on the Guest's face.
	_zoom_camera(2.2, 3.0)
	# (5) Color shift — cold steel-blue desaturation tint.
	_apply_color_tint(Color(0.55, 0.62, 0.78, 0.22), 1.6)
	# ---- 5 Ending Polish Features ----
	# (1) Slow motion — the loop tightens, time drags.
	_apply_slow_motion(0.5, 3.5)
	# (2) Color grading — cold steel-blue desaturation grade.
	_apply_color_grading(Color(0.45, 0.55, 0.75), 0.8, 2.0)
	# (3) Music swell — whisper rises under the trap closes.
	_apply_music_swell(-2.0, 1.0, 3.0, 2.0)
	# (4) Camera orbit — tightening 60° arc around the player.
	_spin_camera_orbit(2.5, 1.3, deg_to_rad(60.0), 3.5)
	# (5) Letterbox bars — claustrophobic framing for the loop.
	_apply_letterbox(0.14, 0.6, 3.0)


## Ending C — "THE WATCH" (sit in chair).
## Camera tilts down 10° over 2s, then back. Phone rings once (procedural,
## 3 cycles). After 2s, "Just come home." types out char-by-char with
## typewriter clicks. Guest barely visible at the other end of the table.
func play_ending_c() -> void:
	# Camera tilt — assume player has a Camera3D
	var cam := _get_player_camera()
	if cam:
		var t := create_tween()
		t.tween_property(cam, "rotation:x", deg_to_rad(-10.0), 2.0)
		var t2 := create_tween()
		t2.tween_interval(2.2)
		t2.tween_property(cam, "rotation:x", 0.0, 2.0)
	# Phone ring — 440Hz on/off at 1Hz, 3 cycles, ~3s
	var ring := _ensure_phone_ring()
	if ring:
		Audio.play_sfx(ring, -4.0)
	# After 2s: typewriter effect — schedule via call_deferred timer.
	# We schedule into Game (the timer survives pause) via the main game tree.
	_schedule_typewriter()
	# ---- 5 Ending Enhancements ----
	# (1) Per-Act camera dolly — slow pan across the table to reveal the
	# Guest watching from the far end.
	_dolly_camera_to(Vector3(0.0, deg_to_rad(12.0), 0.0), Vector3(2.5, 0.0, 0.5), 3.5)
	# (2) Background music — "revelation" theme, slow build.
	if Audio.has_method("play_music"):
		Audio.play_music("ending_c", -7.0, 2.5)
	# (3) Voice over — whispered narration ("Just come home.").
	if Audio.has_method("play_voice"):
		Audio.play_voice("ending_c", -5.0)
	# (4) Screen zoom — slow zoom toward the empty seat / typewriter note.
	_zoom_camera(2.8, 5.0)
	# (5) Color shift — sickly amber-green unease tint.
	_apply_color_tint(Color(0.78, 0.72, 0.48, 0.20), 2.0)
	# ---- 5 Ending Polish Features ----
	# (1) Slow motion — the watch ticks; time almost stops.
	_apply_slow_motion(0.45, 4.0)
	# (2) Color grading — sickly amber-green unease grade.
	_apply_color_grading(Color(0.78, 0.72, 0.45), 0.75, 2.5)
	# (3) Music swell — revelation theme rises during the typewriter line.
	_apply_music_swell(0.0, 1.2, 4.5, 2.0)
	# (4) Camera orbit — 120° reveal pan around the dining table.
	_spin_camera_orbit(3.0, 1.5, deg_to_rad(120.0), 4.5)
	# (5) Letterbox bars — cinematic unease framing.
	_apply_letterbox(0.13, 0.7, 5.0)


## Ending E — "THE LONG NIGHT" (pacifist-run patience).
## Clock strikes 6 AM. The Guest walks to the dining chair opposite the
## player and sits down. No voice line, no stinger — only the chord from
## Ending A, faintly. The two of them just... eat.
func play_ending_e() -> void:
	# Lift humming the moment morning arrives (matches Ending A).
	Audio.stop_humming()
	# Warm ambient — calmer and warmer than Ending A.
	var env := _get_world_environment()
	if env:
		_original_ambient_energy = env.environment.ambient_light_energy
		_original_ambient_color = env.environment.ambient_light_color
		var t := create_tween()
		t.set_parallel(true)
		t.tween_property(env.environment, "ambient_light_energy", 0.9, 2.5)
		t.tween_property(env.environment, "ambient_light_color", Color(1.0, 0.78, 0.55), 2.5)
	# Sunlight directional to soft warm dawn (gentler than A).
	var sun := _find_sunlight()
	if sun:
		var ts := create_tween()
		ts.set_parallel(true)
		ts.tween_property(sun, "light_energy", 1.1, 2.5)
		ts.tween_property(sun, "light_color", Color(1.0, 0.88, 0.7), 2.5)
	# Reuse the Ending A chord (saved to the same chord asset).
	Audio.play_stinger(_ensure_chord(), -6.0)
	# Walk the Guest to the chair and sit. We use the "other chair" pivot
	# the Ending A pull-out already targets so the Guest ends up on the
	# opposite side of the table.
	var guest := _get_guest()
	if guest:
		var model: Node3D = guest.get_node_or_null("Model")
		if model == null:
			model = guest
		# Pull the opposite chair out (Ending A already pulled it 30°;
		# we keep it there) and then rotate the Guest to face it.
		var tween := create_tween()
		tween.set_parallel(true)
		tween.tween_property(guest, "rotation:y", guest.global_rotation.y + deg_to_rad(180.0), 2.5)
	# Set clock to 6:00 AM so the moment reads.
	if Night and Night.has_method("force_time"):
		Night.force_time(6, 0)
	# Voice line — kept silent on purpose. The Long Night has no whisper.
	# This slot is here for symmetry with Endings A/D.
	# ---- 5 Ending Enhancements ----
	# (1) Per-Act camera dolly — slow pull back so both chairs + the table
	# are framed (the silent meal).
	_dolly_camera_to(Vector3(0.0, deg_to_rad(-5.0), 0.0), Vector3(0.0, 0.0, -1.5), 3.5)
	# (2) Background music — reuse Ending A sunrise theme, very low volume.
	if Audio.has_method("play_music"):
		Audio.play_music("ending_a", -12.0, 3.0)
	# (3) Voice over — soft whisper from voice_welcome ("Welcome home.").
	if Audio.has_method("play_voice"):
		Audio.play_voice("voice_welcome", -10.0)
	# (4) Screen zoom — gentle pull-back rather than zoom-in (peaceful reveal).
	_zoom_camera(0.85, 5.0)
	# (5) Color shift — soft dawn peach tint.
	_apply_color_tint(Color(1.0, 0.84, 0.66, 0.14), 3.0)
	# ---- 5 Ending Polish Features ----
	# (1) Slow motion — the silent meal stretches.
	_apply_slow_motion(0.7, 5.0)
	# (2) Color grading — soft peach dawn grade.
	_apply_color_grading(Color(1.0, 0.85, 0.65), 0.55, 3.0)
	# (3) Music swell — sunrise theme swells as the Guest sits.
	_apply_music_swell(-4.0, 2.0, 5.0, 3.0)
	# (4) Camera orbit — gentle 180° around the table (the silent meal).
	_spin_camera_orbit(4.0, 1.6, deg_to_rad(180.0), 6.0)
	# (5) Letterbox bars — peaceful cinematic framing.
	_apply_letterbox(0.11, 1.0, 6.0)


## Ending F — "THE DEPARTURE" (coward / you ran away).
## The car backs out of the driveway. The player watches it go from the
## yard; the house shrinks in the rearview mirror. A black-card montage
## of "a year passes" with text, then the voicemail plays one more time.
## Cinematic is a fast fade-to-black (the choice was instantaneous).
func play_ending_f() -> void:
	# Black-out immediately — the choice to drive away is instantaneous.
	var flash: ColorRect = _get_flash_rect()
	if flash:
		flash.color = Color(0, 0, 0, 1.0)
		# Stay on for a moment, then ease down — but the next thing the
		# player sees is text, not the world, so we keep it dark.
		var t := create_tween()
		t.tween_interval(1.2)
		t.tween_property(flash, "color:a", 0.0, 0.4)
	# Soft departure chord (reuse the chord but quieter).
	Audio.play_stinger(_ensure_chord(), -14.0)
	# Engine sound — low rumble. We reuse the chord as a stand-in (the
	# house scene has no engine asset; this is intentionally minimal).
	# A year-passes montage is conveyed in the note body, not here.
	# Stop humming — the player is gone.
	Audio.stop_humming()
	# ---- 5 Ending Enhancements ----
	# (1) Per-Act camera dolly — gentle recoil/turn-away (looking back at the
	# house from a distance, then turning forward to the road).
	_dolly_camera_to(Vector3(0.0, deg_to_rad(15.0), 0.0), Vector3(0.0, 0.0, -2.0), 4.0)
	# (2) Background music — reuse Ending B "sad loop" theme at low volume.
	if Audio.has_method("play_music"):
		Audio.play_music("ending_b", -14.0, 2.0)
	# (3) Voice over — whispered narration from voice_goodbye.
	if Audio.has_method("play_voice"):
		Audio.play_voice("voice_goodbye", -8.0)
	# (4) Screen zoom — slow pull-back (the house shrinks).
	_zoom_camera(0.8, 4.0)
	# (5) Color shift — desaturated grey-blue departure tint.
	_apply_color_tint(Color(0.45, 0.5, 0.6, 0.24), 1.5)
	# ---- 5 Ending Polish Features ----
	# (1) Slow motion — time seems to linger as the car pulls away.
	_apply_slow_motion(0.6, 3.0)
	# (2) Color grading — desaturated grey-blue departure grade.
	_apply_color_grading(Color(0.5, 0.55, 0.65), 0.85, 2.0)
	# (3) Music swell — loop theme swells as the year montage plays.
	_apply_music_swell(-6.0, 1.5, 3.0, 2.5)
	# (4) Camera orbit — 90° turn-away from the house.
	_spin_camera_orbit(3.0, 1.5, deg_to_rad(90.0), 4.0)
	# (5) Letterbox bars — final cinematic frame on the house shrinking.
	_apply_letterbox(0.13, 0.6, 3.5)


## Ending G — "47" (the secret true ending).
## House goes BRIGHT (1998). The dinner table with 4 chairs, 4 plates.
## Young Ravi is already there. "You came back. Sit down. Eat." The player
## sits. The screen fades to WHITE (not black) and reads:
##   "47 missed calls. None of them unanswered. — THE HOUSE IS YOURS NOW."
func play_ending_g() -> void:
	# Pause flicker (house is steady now — it's 1998 and everything is fine).
	_pause_all_flickers()
	# Shift ambient light to bright warm "memory".
	var env := _get_world_environment()
	if env:
		_original_ambient_energy = env.environment.ambient_light_energy
		_original_ambient_color = env.environment.ambient_light_color
		var t := create_tween()
		t.set_parallel(true)
		t.tween_property(env.environment, "ambient_light_energy", 2.2, 1.8)
		t.tween_property(env.environment, "ambient_light_color", Color(1.0, 0.95, 0.82), 1.8)
		# Sky: same warm wash as Ending D.
		var sky: Sky = env.environment.sky
		if sky and sky.sky_material is ShaderMaterial:
			var mat: ShaderMaterial = sky.sky_material
			_original_sky_top = mat.get_shader_parameter("sky_top_color")
			_original_sky_horizon = mat.get_shader_parameter("sky_horizon_color")
			if _original_sky_top is Color:
				mat.set_shader_parameter("sky_top_color", Color(0.6, 0.78, 0.95))
			if _original_sky_horizon is Color:
				mat.set_shader_parameter("sky_horizon_color", Color(0.98, 0.92, 0.78))
		env.environment.fog_light_color = Color(0.98, 0.92, 0.78)
	# Sunlight — golden midday.
	var sun := _find_sunlight()
	if sun:
		var ts := create_tween()
		ts.set_parallel(true)
		ts.tween_property(sun, "light_energy", 2.4, 1.8)
		ts.tween_property(sun, "light_color", Color(1.0, 0.96, 0.84), 1.8)
	# Sepia memory overlay (same as Ending D, slightly brighter).
	_show_memory_overlay()
	# Set clock to 11:00 AM — bright midday, not dawn.
	if Night and Night.has_method("force_time"):
		Night.force_time(11, 0)
	# Voice line — "You came back. Sit down. Eat."
	if Audio.has_method("play_voice"):
		Audio.play_voice("ending_g")
	# WHITE fade-out (not black) — the secret is that the house *is* you now.
	# Schedule it for 3.5s out so it lands after the note is open + closed.
	var flash: ColorRect = _get_flash_rect()
	if flash:
		# Fade from black (EndingSequences shares _flash with the Game UI) to
		# WHITE — the cinematic is "the screen becomes the morning".
		flash.color = Color(0, 0, 0, 0)
		var t := create_tween()
		t.tween_interval(3.5)
		t.tween_property(flash, "color", Color(1, 1, 1, 1.0), 1.6)
	# ---- 5 Ending Enhancements ----
	# (1) Per-Act camera dolly — pan over the four-place table (now 4 chairs,
	# 4 plates — Young Ravi is across from you).
	_dolly_camera_to(Vector3(0.0, deg_to_rad(-6.0), 0.0), Vector3(1.0, 0.0, 0.5), 3.0)
	# (2) Background music — reuse Ending D bittersweet but brighter.
	if Audio.has_method("play_music"):
		Audio.play_music("ending_d", -4.0, 2.0)
	# (3) Voice over — whispered narration ("You came back. Sit down. Eat.").
	if Audio.has_method("play_voice"):
		Audio.play_voice("voice_love", -6.0)
	# (4) Screen zoom — slow zoom toward Young Ravi at the opposite chair.
	_zoom_camera(2.4, 4.0)
	# (5) Color shift — bright golden-white final tint (before WHITE fade).
	_apply_color_tint(Color(1.0, 0.96, 0.82, 0.16), 2.0)
	# ---- 5 Ending Polish Features ----
	# (1) Slow motion — the memory plays in cinematic slo-mo.
	_apply_slow_motion(0.5, 4.5)
	# (2) Color grading — bright golden-white grade for the memory ending.
	_apply_color_grading(Color(1.0, 0.95, 0.8), 0.7, 2.5)
	# (3) Music swell — bittersweet Ending D theme swells at the peak.
	_apply_music_swell(2.0, 1.5, 4.0, 2.5)
	# (4) Camera orbit — slow 180° reveal around the 4-place setting.
	_spin_camera_orbit(3.5, 1.5, deg_to_rad(180.0), 5.0)
	# (5) Letterbox bars — final cinematic framing before the WHITE fade.
	_apply_letterbox(0.12, 0.8, 4.0)


## Ending D — "THE FORGIVENESS" (landline 3).
## Note shows, then entire scene shifts: bright warm light, sky changes,
## all flickering lights freeze, clock at 11:00 AM. Memory overlay (sepia
## table). Voice line "There you are. Dinner's getting cold."
func play_ending_d() -> void:
	# Pause flickering so lights are steady
	_pause_all_flickers()
	# Shift ambient light to bright warm
	var env := _get_world_environment()
	if env:
		_original_ambient_energy = env.environment.ambient_light_energy
		_original_ambient_color = env.environment.ambient_light_color
		var t := create_tween()
		t.set_parallel(true)
		t.tween_property(env.environment, "ambient_light_energy", 1.5, 1.8)
		t.tween_property(env.environment, "ambient_light_color", Color(1.0, 0.9, 0.7), 1.8)
		# Sky: try to tint the ProceduralSkyMaterial if present
		var sky: Sky = env.environment.sky
		if sky and sky.sky_material is ShaderMaterial:
			var mat: ShaderMaterial = sky.sky_material
			_original_sky_top = mat.get_shader_parameter("sky_top_color")
			_original_sky_horizon = mat.get_shader_parameter("sky_horizon_color")
			if _original_sky_top is Color:
				mat.set_shader_parameter("sky_top_color", Color(0.45, 0.62, 0.88))
			if _original_sky_horizon is Color:
				mat.set_shader_parameter("sky_horizon_color", Color(0.95, 0.82, 0.62))
		# Fog: lighten
		env.environment.fog_light_color = Color(0.92, 0.85, 0.72)
	# Sunlight directional to warm bright
	var sun := _find_sunlight()
	if sun:
		var ts := create_tween()
		ts.set_parallel(true)
		ts.tween_property(sun, "light_energy", 1.8, 1.8)
		ts.tween_property(sun, "light_color", Color(1.0, 0.94, 0.8), 1.8)
	# Set clock to 11:00 AM (helper on Night)
	if Night and Night.has_method("force_time"):
		Night.force_time(11, 0)
	# Sepia memory overlay
	_show_memory_overlay()
	# Voice line — "There you are. Dinner's getting cold."
	if Audio.has_method("play_voice"):
		Audio.play_voice("ending_d")
	# ---- 5 Ending Enhancements ----
	# (1) Per-Act camera dolly — pan to centre the dinner table with the
	# Guest's chair across from the player.
	_dolly_camera_to(Vector3(0.0, deg_to_rad(-4.0), 0.0), Vector3(1.5, 0.0, 1.0), 3.0)
	# (2) Background music — "bittersweet" Ending D theme.
	if Audio.has_method("play_music"):
		Audio.play_music("ending_d", -6.0, 2.5)
	# (3) Voice over — whispered narration already runs above (ending_d id);
	# this call ensures the whisper line ("There you are.") plays again
	# subtly during the dolly as a "memory replay".
	if Audio.has_method("play_voice"):
		Audio.play_voice("voice_stay", -10.0)
	# (4) Screen zoom — slow zoom toward the table centre (the family seat).
	_zoom_camera(2.2, 4.5)
	# (5) Color shift — warm sepia tint (pairs with the memory overlay).
	_apply_color_tint(Color(0.95, 0.78, 0.55, 0.18), 2.5)
	# ---- 5 Ending Polish Features ----
	# (1) Slow motion — the memory lands slow and heavy.
	_apply_slow_motion(0.55, 4.0)
	# (2) Color grading — warm sepia grade (pairs with memory overlay).
	_apply_color_grading(Color(0.95, 0.78, 0.55), 0.75, 2.5)
	# (3) Music swell — bittersweet theme swells at "Dinner's getting cold."
	_apply_music_swell(0.0, 1.2, 4.0, 2.5)
	# (4) Camera orbit — slow 120° arc around the dinner table.
	_spin_camera_orbit(3.5, 1.5, deg_to_rad(120.0), 5.0)
	# (5) Letterbox bars — sepia cinematic frame for the family memory.
	_apply_letterbox(0.12, 0.8, 4.5)


# ---------------------------------------------------------------------------
# END CARD (5-frame sequence)
# ---------------------------------------------------------------------------

## Build the end card UI but don't show it yet. Showing is owned by the
## Game's _finish_note_close flow.
func ensure_ending_card() -> Control:
	if _ending_card and is_instance_valid(_ending_card):
		return _ending_card
	_ending_card = EndingCard.new()
	_ending_card.name = "EndingCard"
	add_child(_ending_card)
	return _ending_card

## Show the 5-frame end card for a given letter. Held until input.
func show_end_card(letter: String, title: String, body: String) -> void:
	# Cutscenes: notify the orchestrator that an end card has fired for the
	# first time. Its internal one-shot flag makes this safe to call from
	# every letter. The slow reveal plays *before* show_card() so the player
	# sees the title wipe in over a darkened frame.
	if Game and Game.has_method("get_cutscenes"):
		var cs: Node = Game.call("get_cutscenes")
		if cs != null and cs.has_method("notify_first_ending_card"):
			cs.call("notify_first_ending_card", letter, title)
	var card := ensure_ending_card()
	card.show_card(letter, title, body)


## --------------------------------------------------------------------------
## INTERNAL HELPERS
## --------------------------------------------------------------------------

func _get_flash_rect() -> ColorRect:
	# Game owns a _flash ColorRect on its _ui CanvasLayer. Easiest path is
	# to find it by name. If unavailable, return null (the calls guard on
	# null already).
	if not is_instance_valid(Game):
		return null
	var ui: CanvasLayer = Game.get("_ui")
	if not ui:
		return null
	return ui.get_node_or_null("Flash") as ColorRect


func _get_world_environment() -> WorldEnvironment:
	var scene := get_tree().current_scene
	if scene == null:
		return null
	return scene.get_node_or_null("Environment") as WorldEnvironment


func _find_sunlight() -> DirectionalLight3D:
	var scene := get_tree().current_scene
	if scene == null:
		return null
	for c in scene.get_children():
		if c is DirectionalLight3D and c.name == "Sunlight":
			return c
	return null


func _get_guest() -> Node3D:
	var guests := get_tree().get_nodes_in_group("guest")
	if guests.is_empty():
		return null
	return guests[0] as Node3D


func _get_player_camera() -> Camera3D:
	var p := Game.player
	if p == null:
		return null
	# Player scene: Camera3D is usually a child. Search one level deep.
	for c in p.get_children():
		if c is Camera3D:
			return c
	if p is Camera3D:
		return p
	return null


# --- Steam emitter control (Ending A) --------------------------------------
func _intensify_steam(duration: float, mult: float) -> void:
	# Look up StoryDetails singleton — it owns the steam emitters.
	var sd := _find_story_details()
	if sd == null:
		return
	# The story_details script keeps _steam_emitters / _steam_base_amount private.
	# We can't reach them safely without modifying that file (forbidden). Use
	# a best-effort scan for GPUParticles3D nodes whose material is a steam
	# shader (default: search for steam-named groups).
	_steam_emitters.clear()
	_steam_base_amounts.clear()
	for n in get_tree().get_nodes_in_group("story_steam"):
		if n is GPUParticles3D:
			_steam_emitters.append(n)
			_steam_base_amounts.append(n.amount)
	if _steam_emitters.is_empty():
		return
	for i in _steam_emitters.size():
		_steam_emitters[i].amount = int(round(float(_steam_base_amounts[i]) * mult))
	_steam_intensify_timer = duration
	# Schedule a restore.
	var t := get_tree().create_timer(duration)
	t.timeout.connect(func() -> void:
		for i in _steam_emitters.size():
			if i < _steam_base_amounts.size() and is_instance_valid(_steam_emitters[i]):
				_steam_emitters[i].amount = _steam_base_amounts[i])


func _find_story_details() -> Node:
	# story_details.gd is attached to a node in the house scene. It's not in a
	# known group; safest is to scan by script presence.
	for n in get_tree().get_nodes_in_group("story_details"):
		return n
	# Fallback: walk the scene
	var scene := get_tree().current_scene
	if scene == null:
		return null
	return _walk_for_script(scene, "res://scripts/systems/story_details.gd")


func _walk_for_script(root: Node, script_path: String) -> Node:
	if root.get_script():
		var s: Script = root.get_script() as Script
		if s.resource_path == script_path:
			return root
	for c in root.get_children():
		var hit: Node = _walk_for_script(c, script_path)
		if hit:
			return hit
	return null


# --- Chair pull-out (Ending A) ---------------------------------------------
func _rotate_other_chair(angle: float, duration: float) -> void:
	# The "other chair" is the chair opposite the player's chair.
	# In the scene there are two chairs (the player one + the empty one).
	# We find any chair NOT in the "dinner_chair" interactable group (the
	# player-facing one) by searching for StaticBody3D nodes that share a
	# root with "Chair" in the name.
	var scene := get_tree().current_scene
	if scene == null:
		return
	var candidates: Array[Node3D] = []
	_walk_for_node(scene, "Chair", candidates)
	# Drop the one used by the DinnerChair interactable.
	var used: Array = []
	for ch in candidates:
		var parent: Node = ch.get_parent()
		while parent:
			var s: Script = parent.get_script() as Script
			if s and s.resource_path == "res://scripts/interactables/dinner_chair.gd":
				used.append(ch)
				break
			parent = parent.get_parent()
	for ch in candidates:
		if ch in used:
			continue
		var t := create_tween()
		t.tween_property(ch, "rotation:y", ch.rotation.y + angle, duration)
		return


func _walk_for_node(root: Node, name_part: String, out: Array[Node3D]) -> void:
	if root is Node3D and root.name.find(name_part) >= 0 and root is StaticBody3D:
		out.append(root)
	for c in root.get_children():
		_walk_for_node(c, name_part, out)


# --- Typewriter (Ending C) --------------------------------------------------
func _schedule_typewriter() -> void:
	var t := get_tree().create_timer(2.0)
	t.timeout.connect(_run_typewriter)


func _run_typewriter() -> void:
	var label := _make_typewriter_label()
	var text := "Just come home."
	var click := _ensure_typewriter_click()
	var total := float(text.length()) * 0.18  # ~3s for 16 chars
	for i in range(text.length()):
		var ch := text.substr(i, 1)
		var tt := get_tree().create_timer(float(i) * 0.18)
		tt.timeout.connect(func(c = ch) -> void:
			label.text += c
			if click:
				Audio.play_sfx(click, -8.0))
	# Auto-cleanup after the line finishes + 5s hold.
	var cleanup := get_tree().create_timer(total + 5.0)
	cleanup.timeout.connect(func() -> void:
		if is_instance_valid(label):
			label.queue_free())


func _make_typewriter_label() -> Label:
	# Place on a top-level CanvasLayer if needed. We piggy-back on Game._ui.
	var ui: CanvasLayer = Game.get("_ui") if is_instance_valid(Game) else null
	if ui == null:
		ui = CanvasLayer.new()
		ui.layer = 150
		add_child(ui)
	var l := Label.new()
	l.add_theme_font_size_override("font_size", 36)
	l.add_theme_color_override("font_color", Color(0.95, 0.88, 0.78))
	l.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.9))
	l.add_theme_constant_override("shadow_offset_x", 2)
	l.add_theme_constant_override("shadow_offset_y", 2)
	l.set_anchors_preset(Control.PRESET_CENTER)
	l.offset_top = -60.0
	l.offset_bottom = -20.0
	l.offset_left = -200.0
	l.offset_right = 200.0
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	ui.add_child(l)
	# Fade-in
	l.modulate.a = 0.0
	var t := create_tween()
	t.tween_property(l, "modulate:a", 1.0, 0.5)
	return l


# --- Ending D: memory overlay (sepia) -------------------------------------
func _show_memory_overlay() -> void:
	var ui: CanvasLayer = Game.get("_ui") if is_instance_valid(Game) else null
	if ui == null:
		return
	var overlay := ColorRect.new()
	overlay.color = Color(0.45, 0.30, 0.18, 0.32)  # sepia tint, faint
	overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ui.add_child(overlay)
	# Soft fade-in then steady hold (auto-cleanup handled by the card later).
	overlay.modulate.a = 0.0
	var t := create_tween()
	t.tween_property(overlay, "modulate:a", 1.0, 1.4)
	# Keep the overlay until the end card takes over.


# --- Ending D: pause flicker scripts --------------------------------------
func _pause_all_flickers() -> void:
	_paused_flickers.clear()
	for n in get_tree().get_nodes_in_group("story_lights"):
		# Group not guaranteed; safe walk as fallback.
		pass
	# Direct walk: any node with the flicker_light script attached.
	var scene := get_tree().current_scene
	if scene == null:
		return
	_walk_pause_flickers(scene)


func _walk_pause_flickers(root: Node) -> void:
	var s: Script = root.get_script() as Script
	if s and s.resource_path == "res://scripts/systems/flicker_light.gd":
		root.set_process(false)
		_paused_flickers.append(root)
	for c in root.get_children():
		_walk_pause_flickers(c)


# ---------------------------------------------------------------------------
# 5 ENDING ENHANCEMENTS — helpers shared across all endings
#   1. Per-Act camera dolly
#   2. Background music
#   3. Voice over
#   4. Screen zoom
#   5. Color shift
# ---------------------------------------------------------------------------

# ---------------------------------------------------------------------------
# 5 ENDING POLISH FEATURES — helpers shared across all endings
#   1. Slow motion (Engine.time_scale)
#   2. Color grading per ending (Environment adjustment_*)
#   3. Music swell at emotional peak (volume_db boost)
#   4. Camera orbits the player (Tween spin around pivot)
#   5. Letterbox bars (cinematic top/bottom ColorRects)
# ---------------------------------------------------------------------------
#   1. Slow motion (Engine.time_scale)
#   2. Color grading per ending (Environment adjustment_*)
#   3. Music swell at emotional peak (volume_db boost)
#   4. Camera orbits the player (Tween spin around pivot)
#   5. Letterbox bars (cinematic top/bottom ColorRects)
# ---------------------------------------------------------------------------

# (1) Slow motion — scales Engine.time_scale during the ending then restores
# it after `hold_duration` seconds. Cinematic tween chain: ease into slo-mo,
# hold, ease back to normal. Safe to call repeatedly (kills any previous).
func _apply_slow_motion(time_scale: float, hold_duration: float, blend_in: float = 0.6, blend_out: float = 1.2) -> void:
	if _slow_mo_active:
		Engine.time_scale = _original_time_scale
	_slow_mo_active = true
	_original_time_scale = Engine.time_scale
	# Blend toward the slow value.
	var tw := create_tween()
	tw.tween_property(Engine, "time_scale", time_scale, blend_in).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	tw.tween_interval(hold_duration)
	tw.tween_property(Engine, "time_scale", _original_time_scale, blend_out).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	tw.tween_callback(func() -> void: _slow_mo_active = false)


# (2) Color grading — tweens Environment adjustment_* properties to apply a
# per-ending LUT-style colour grade. Caches original values on first call.
# `grade` is a Color that encodes (brightness, contrast, saturation_hint) in
# its RGB channels. Strength controls the blend speed toward the grade.
func _apply_color_grading(grade: Color, strength: float, duration: float) -> void:
	var env := _get_world_environment()
	if env == null:
		return
	var e: Environment = env.environment
	# Cache originals once per session.
	if e.adjustment_brightness == 1.0 and e.adjustment_contrast == 1.0 and e.adjustment_saturation == 1.0:
		_original_brightness = e.adjustment_brightness
		_original_contrast = e.adjustment_contrast
		_original_saturation = e.adjustment_saturation
	# Map grade RGB -> adjustment (each channel scaled into a sensible range).
	var target_brightness: float = clampf(1.0 + (grade.r - 0.5) * 0.6, 0.5, 1.8)
	var target_contrast: float = clampf(1.0 + (grade.g - 0.5) * 0.8, 0.4, 1.8)
	var target_saturation: float = clampf(1.0 + (grade.b - 0.5) * 1.4, 0.2, 2.0)
	# Blend between originals and target by `strength` (0..1).
	var b: float = lerp(_original_brightness, target_brightness, strength)
	var c: float = lerp(_original_contrast, target_contrast, strength)
	var s: float = lerp(_original_saturation, target_saturation, strength)
	var tw := create_tween()
	tw.set_parallel(true)
	tw.tween_property(e, "adjustment_brightness", b, duration).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	tw.tween_property(e, "adjustment_contrast", c, duration).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	tw.tween_property(e, "adjustment_saturation", s, duration).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)


# (3) Music swell — boosts Audio's current music volume_db over `ramp_in`
# seconds, holds for `hold` seconds, then eases back to `target_db` over
# `ramp_out` seconds. Routes through the Audio autoload's music player.
func _apply_music_swell(target_db: float, ramp_in: float, hold: float, ramp_out: float) -> void:
	if Audio == null:
		return
	# Prefer the explicit volume setter if the autoload exposes one.
	if Audio.has_method("set_music_volume"):
		Audio.call("set_music_volume", target_db, ramp_in)
		var rest := get_tree().create_timer(ramp_in + hold)
		rest.timeout.connect(func() -> void:
			if is_instance_valid(Audio) and Audio.has_method("set_music_volume"):
				Audio.call("set_music_volume", -6.0, ramp_out))
		return
	# Fallback: directly tween the AudioStreamPlayer volumes in the pool.
	var pool: Array = Audio.get("_music_pool") if Audio.has_method("get") else []
	if pool.is_empty() and Audio.has_method("_get_music_pool"):
		pool = Audio.call("_get_music_pool")
	for p in pool:
		if p == null or not (p is AudioStreamPlayer):
			continue
		var t := create_tween()
		t.tween_property(p, "volume_db", target_db, ramp_in).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
		t.tween_interval(hold)
		t.tween_property(p, "volume_db", -6.0, ramp_out).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)


# (4) Camera orbit — tween rotation around the player pivot so the player
# stays framed in the cinematic. Subdivides the arc into ~30 steps to keep a
# smooth circular path with default tween easing. Cancels any previous
# orbit before starting. `total_angle` is in radians (2*PI = full circle).
func _spin_camera_orbit(radius: float, height: float, total_angle: float, duration: float) -> void:
	var cam := _get_player_camera()
	var player := Game.player if is_instance_valid(Game) else null
	if cam == null or player == null:
		return
	var pivot: Vector3 = player.global_position + Vector3(0.0, height, 0.0)
	if _orbit_tween and _orbit_tween.is_valid():
		_orbit_tween.kill()
	var start_offset: Vector3 = cam.global_position - pivot
	var start_angle: float = atan2(start_offset.x, start_offset.z)
	var end_angle: float = start_angle + total_angle
	_orbit_tween = create_tween()
	# Subdivide into ~30 steps to approximate a smooth circular path.
	var steps := 30
	for i in range(1, steps + 1):
		var frac := float(i) / float(steps)
		var theta: float = lerp(start_angle, end_angle, frac)
		var offset := Vector3(sin(theta) * radius, start_offset.y, cos(theta) * radius)
		var target_pos: Vector3 = pivot + offset
		var step_dur := duration / float(steps)
		_orbit_tween.tween_property(cam, "global_position", target_pos, step_dur).set_trans(Tween.TRANS_LINEAR)
	# Final look-at after the spin settles.
	_orbit_tween.tween_callback(func() -> void:
		if is_instance_valid(cam) and is_instance_valid(player):
			cam.look_at(player.global_position + Vector3(0.0, height, 0.0), Vector3.UP))


# (5) Letterbox bars — animate top/bottom black ColorRects that close in
# over `fade_in` seconds and then hold (auto-cleanup scheduled for hold).
# `bar_height_pct` is the fraction of the screen height each bar covers
# (0.12 ≈ cinematic 2.39:1). Safe to repeat (replaces existing bars).
func _apply_letterbox(bar_height_pct: float, fade_in: float, hold: float) -> void:
	var ui: CanvasLayer = Game.get("_ui") if is_instance_valid(Game) else null
	if ui == null:
		return
	# Remove any existing bars first.
	if _letterbox_top and is_instance_valid(_letterbox_top):
		_letterbox_top.queue_free()
	if _letterbox_bottom and is_instance_valid(_letterbox_bottom):
		_letterbox_bottom.queue_free()
	# Top bar — anchored to the top of the screen.
	var top := ColorRect.new()
	top.name = "LetterboxTop"
	top.color = Color(0, 0, 0, 1.0)
	top.mouse_filter = Control.MOUSE_FILTER_IGNORE
	top.set_anchors_preset(Control.PRESET_TOP_WIDE)
	top.anchor_top = 0.0
	top.anchor_bottom = 0.0
	top.offset_top = 0.0
	top.offset_bottom = 0.0
	ui.add_child(top)
	# Bottom bar — anchored to the bottom of the screen.
	var bot := ColorRect.new()
	bot.name = "LetterboxBottom"
	bot.color = Color(0, 0, 0, 1.0)
	bot.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bot.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	bot.anchor_top = 1.0
	bot.anchor_bottom = 1.0
	bot.offset_top = 0.0
	bot.offset_bottom = 0.0
	ui.add_child(bot)
	_letterbox_top = top
	_letterbox_bottom = bot
	# Animate bars closing over `fade_in` seconds.
	var viewport_size := get_viewport().get_visible_rect().size
	var target_h: float = viewport_size.y * bar_height_pct
	var t_top := create_tween()
	t_top.tween_property(top, "offset_bottom", target_h, fade_in).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	var t_bot := create_tween()
	t_bot.tween_property(bot, "offset_top", -target_h, fade_in).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	# Hold then cleanup.
	var cleanup := get_tree().create_timer(fade_in + hold)
	cleanup.timeout.connect(func() -> void:
		if is_instance_valid(top): top.queue_free()
		if is_instance_valid(bot): bot.queue_free()
		_letterbox_top = null
		_letterbox_bottom = null)
#   1. Per-Act camera dolly
#   2. Background music
#   3. Voice over
#   4. Screen zoom
#   5. Color shift
# ---------------------------------------------------------------------------

# Per-Act camera dolly — pans the player camera to a target rotation +
# position offset over `duration` seconds. Used by every ending to direct
# the player's gaze at the relevant scene element (chair, table, Guest,
# etc.). Tweens are stored on _active_tween so a follow-up dolly cancels
# the previous one cleanly.
func _dolly_camera_to(rot_offset: Vector3, pos_offset: Vector3, duration: float) -> void:
	var cam := _get_player_camera()
	if cam == null:
		return
	# Cancel any in-flight dolly so consecutive endings don't fight.
	if _active_tween and _active_tween.is_valid():
		_active_tween.kill()
	var target_rot: Vector3 = cam.rotation + rot_offset
	var target_pos: Vector3 = cam.global_position + pos_offset
	var t := create_tween()
	t.set_parallel(true)
	t.tween_property(cam, "rotation", target_rot, duration).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	t.tween_property(cam, "global_position", target_pos, duration).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	_active_tween = t


# Screen zoom — slowly narrows the camera FOV over `duration` seconds
# toward `target_fov`. Default Godot camera FOV is 75; lower = zoom-in,
# higher = pull-back. The base FOV is captured the first time this runs
# so we always tween from "what the player was looking at", regardless
# of any in-flight cinematic.
var _zoom_base_fov: float = -1.0

func _zoom_camera(target_fov: float, duration: float) -> void:
	var cam := _get_player_camera()
	if cam == null:
		return
	if _zoom_base_fov < 0.0:
		_zoom_base_fov = cam.fov
	var t := create_tween()
	t.tween_property(cam, "fov", target_fov, duration).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)


# Color shift — adds a fading full-screen ColorRect tinted with the given
# color (alpha controls the strength of the tint). The rect is parented
# to Game._ui so it sits above gameplay but below the flash overlay.
# Pass alpha in [0..1]; typical values are 0.14..0.24 for a subtle tint.
func _apply_color_tint(tint: Color, fade_in: float) -> void:
	var ui: CanvasLayer = Game.get("_ui") if is_instance_valid(Game) else null
	if ui == null:
		return
	var rect := ColorRect.new()
	rect.name = "EndingTint_%d" % Time.get_ticks_msec()
	rect.color = tint
	rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ui.add_child(rect)
	# Fade in from black so the tint doesn't pop.
	rect.modulate.a = 0.0
	var t := create_tween()
	t.tween_property(rect, "modulate:a", 1.0, fade_in).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)


# ---------------------------------------------------------------------------
# Audio asset generation (on-demand)
# ---------------------------------------------------------------------------

func _ensure_chord() -> AudioStream:
	if ResourceLoader.exists(CHORD_PATH):
		return load(CHORD_PATH)
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(VOICE_DIR))
	var sr := 22050
	var dur := 1.5
	var n := int(sr * dur)
	var data := PackedByteArray()
	data.resize(n * 2)
	for i in range(n):
		var t := float(i) / sr
		var env := 0.0
		if t < 0.15:
			env = t / 0.15
		else:
			env = clampf(1.4 - t, 0.0, 1.0)
		var s := 0.0
		s += sin(t * 220.0 * TAU) * 0.32
		s += sin(t * 330.0 * TAU) * 0.28
		s += sin(t * 440.0 * TAU) * 0.24
		s = clampf(s * env, -1.0, 1.0)
		var v := int(s * 32767.0)
		data[i * 2] = v & 0xFF
		data[i * 2 + 1] = (v >> 8) & 0xFF
	var a := AudioStreamWAV.new()
	a.format = AudioStreamWAV.FORMAT_16_BITS
	a.mix_rate = sr
	a.data = data
	ResourceSaver.save(a, CHORD_PATH)
	return a


func _ensure_whisper() -> AudioStream:
	if ResourceLoader.exists(WHISPER_PATH):
		return load(WHISPER_PATH)
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(VOICE_DIR))
	var sr := 22050
	var dur := 2.0
	var n := int(sr * dur)
	var data := PackedByteArray()
	data.resize(n * 2)
	var prev: float = 0.0
	for i in range(n):
		var t := float(i) / sr
		# Slow amplitude envelope
		var env := 0.4 + 0.5 * sin(t * 3.5)
		env = max(env, 0.15)
		# Filtered noise: 1-pole LP at very low cutoff → breath-like whoosh
		var wn := (randf() * 2.0 - 1.0)
		prev = prev + 0.04 * (wn - prev)
		var s := clampf(prev * 0.6 * env, -1.0, 1.0)
		var v := int(s * 32767.0)
		data[i * 2] = v & 0xFF
		data[i * 2 + 1] = (v >> 8) & 0xFF
	var a := AudioStreamWAV.new()
	a.format = AudioStreamWAV.FORMAT_16_BITS
	a.mix_rate = sr
	a.data = data
	ResourceSaver.save(a, WHISPER_PATH)
	return a


func _ensure_phone_ring() -> AudioStream:
	if ResourceLoader.exists(PHONE_RING_PATH):
		return load(PHONE_RING_PATH)
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(VOICE_DIR))
	var sr := 22050
	var dur := 3.0  # 3 cycles of 1Hz on/off = 3 seconds
	var n := int(sr * dur)
	var data := PackedByteArray()
	data.resize(n * 2)
	for i in range(n):
		var t := float(i) / sr
		# On/off at 1Hz: ON 0..0.4, OFF 0.4..1.0
		var phase := fmod(t, 1.0)
		var s := 0.0
		if phase < 0.4:
			# Attack/decay envelope inside the ON window
			var env := 0.0
			if phase < 0.02:
				env = phase / 0.02
			elif phase > 0.36:
				env = max(0.0, (0.4 - phase) / 0.04)
			else:
				env = 1.0
			# 440Hz fundamental + 880Hz overtone
			s = (sin(t * 440.0 * TAU) * 0.5 + sin(t * 880.0 * TAU) * 0.25) * env * 0.65
		s = clampf(s, -1.0, 1.0)
		var v := int(s * 32767.0)
		data[i * 2] = v & 0xFF
		data[i * 2 + 1] = (v >> 8) & 0xFF
	var a := AudioStreamWAV.new()
	a.format = AudioStreamWAV.FORMAT_16_BITS
	a.mix_rate = sr
	a.data = data
	ResourceSaver.save(a, PHONE_RING_PATH)
	return a


func _ensure_typewriter_click() -> AudioStream:
	if ResourceLoader.exists(TYPEWRITER_CLICK_PATH):
		return load(TYPEWRITER_CLICK_PATH)
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(VOICE_DIR))
	var sr := 22050
	var dur := 0.04
	var n := int(sr * dur)
	var data := PackedByteArray()
	data.resize(n * 2)
	for i in range(n):
		var t := float(i) / sr
		var env := exp(-t * 90.0)
		# Quick click: filtered high-frequency noise
		var s := (randf() * 2.0 - 1.0) * 0.6 * env
		var v := int(clampf(s, -1.0, 1.0) * 32767.0)
		data[i * 2] = v & 0xFF
		data[i * 2 + 1] = (v >> 8) & 0xFF
	var a := AudioStreamWAV.new()
	a.format = AudioStreamWAV.FORMAT_16_BITS
	a.mix_rate = sr
	a.data = data
	ResourceSaver.save(a, TYPEWRITER_CLICK_PATH)
	return a