extends Node3D

## IntroDirector — Granny-style (Chapters 1–5) In-Engine 60 FPS Intro Sequence
##
## ARCHITECTURE & ISOLATION GUARANTEE:
##   - Completely standalone scene (res://scenes/cinematics/intro_prologue.tscn).
##   - Does NOT touch main gameplay objects, quest states, or enemy AI during the cutscene.
##   - Once complete (or skipped), cleanly transfers control to res://scenes/environment/house.tscn
##     via standard get_tree().change_scene_to_file().
##   - Spawns zero persistent nodes in the main game scene.
##
## 5-BEAT SEQUENCE (Cul-de-sac map matching photo):
##   Beat 1: The Arrival — Car drives along the straight street (Red Line), headlights sweep, voicemail plays.
##   Beat 2: The Curve & Park — Car navigates the cul-de-sac loop (Blue Line), pulls into driveway.
##   Beat 3: First-Person Approach — Footsteps on gravel, looking up at window (seeing silhouette/eyes).
##   Beat 4: The Ambush — Steps inside door, heavy door SLAM behind, Uncle Ravi strikes camera!
##   Beat 5: "NIGHT 1" — Screen black, bass heartbeat, distressed title card, seamless load into house.

const HOUSE_SCENE_PATH := "res://scenes/environment/house.tscn"

# --- Audio streams (cached or procedural) -----------------------------------
var _car_street_stream: AudioStream = null
var _bone_crack_stream: AudioStream = null
var _stinger_stream: AudioStream = null
var _heartbeat_stream: AudioStream = null
var _creak_stream: AudioStream = null
var _gasp_stream: AudioStream = null
var _slam_stream: AudioStreamWAV = null
var _voicemail_click: AudioStreamWAV = null
var _voicemail_tone: AudioStreamWAV = null

# --- Scene node references ---------------------------------------------------
@onready var world_env: WorldEnvironment = $WorldEnvironment
@onready var path_follow: PathFollow3D = $RoadPath/PathFollow3D
@onready var car_root: Node3D = $RoadPath/PathFollow3D/Car
@onready var car_camera: Camera3D = $RoadPath/PathFollow3D/Car/CarCamera
@onready var car_headlights: Node3D = $RoadPath/PathFollow3D/Car/Headlights
@onready var fp_rig: Node3D = $FirstPersonRig
@onready var fp_camera: Camera3D = $FirstPersonRig/Camera3D
@onready var uncle_actor: Node3D = $UncleActor
@onready var window_shadow: MeshInstance3D = $WindowShadow

# Audio players
var _audio_ambience: AudioStreamPlayer
var _audio_sfx: AudioStreamPlayer
var _audio_voice: AudioStreamPlayer
var _audio_stinger: AudioStreamPlayer

# 2D UI Overlay nodes
var _canvas: CanvasLayer
var _black_overlay: ColorRect
var _blood_vignette: ColorRect
var _subtitle_label: Label
var _voicemail_panel: PanelContainer
var _voicemail_label: Label
var _night_card: Control
var _night_title: Label
var _night_subtitle: Label
var _skip_button: Label

# State machine
enum State {
	IDLE,
	BEAT1_DRIVE,
	BEAT2_PARK,
	BEAT3_APPROACH,
	BEAT4_AMBUSH,
	BEAT5_NIGHT_CARD,
	FINISHED
}

var _current_state: State = State.IDLE
var _state_time: float = 0.0
var _skipped: bool = false
var _camera_shake_strength: float = 0.0
var _camera_base_rotation: Vector3 = Vector3.ZERO


func _ready() -> void:
	# Enforce 60 FPS minimum smoothness
	if Engine.max_fps < 60 and Engine.max_fps != 0:
		Engine.max_fps = 60

	_build_ui()
	_load_audio_assets()
	_setup_audio_players()

	# Start sequence with dark fade-in
	_black_overlay.color = Color(0, 0, 0, 1.0)
	uncle_actor.visible = false
	if window_shadow:
		window_shadow.visible = true

	# Switch to car camera initially
	car_camera.make_current()

	_start_beat_1()


func _unhandled_input(event: InputEvent) -> void:
	# Allow player to skip anytime by pressing Space, Enter, Escape, or screen touch
	if _current_state != State.FINISHED and not _skipped:
		if event.is_action_pressed("ui_cancel") or event.is_action_pressed("ui_accept"):
			_skip_to_night_card()
		elif event is InputEventScreenTouch and event.pressed:
			_skip_to_night_card()
		elif event is InputEventMouseButton and event.pressed:
			_skip_to_night_card()


func _process(delta: float) -> void:
	_state_time += delta

	# Camera trauma shake processing
	if _camera_shake_strength > 0.01:
		_camera_shake_strength = lerpf(_camera_shake_strength, 0.0, delta * 5.0)
		var shake := Vector3(
			randf_range(-1.0, 1.0) * _camera_shake_strength,
			randf_range(-1.0, 1.0) * _camera_shake_strength,
			randf_range(-1.0, 1.0) * _camera_shake_strength * 0.5
		)
		if fp_camera.current:
			fp_camera.rotation = _camera_base_rotation + shake
		elif car_camera.current:
			car_camera.rotation = _camera_base_rotation + shake

	match _current_state:
		State.BEAT1_DRIVE:
			_process_beat1(delta)
		State.BEAT2_PARK:
			_process_beat2(delta)
		State.BEAT3_APPROACH:
			_process_beat3(delta)
		State.BEAT4_AMBUSH:
			_process_beat4(delta)


# =============================================================================
# BEAT 1: THE ARRIVAL (Straight Street / Red Line)
# =============================================================================
func _start_beat_1() -> void:
	_current_state = State.BEAT1_DRIVE
	_state_time = 0.0
	path_follow.progress_ratio = 0.0
	_camera_base_rotation = car_camera.rotation

	# Fade in from black
	var t := create_tween()
	t.tween_property(_black_overlay, "color:a", 0.0, 1.5)

	# Start engine and wet road ambience
	if _car_street_stream:
		_audio_ambience.stream = _car_street_stream
		_audio_ambience.volume_db = -6.0
		_audio_ambience.play()

	# Show skip hint
	_show_skip_hint()

	# Start radio voicemail after 1.8 seconds
	get_tree().create_timer(1.8).timeout.connect(func() -> void:
		if _current_state == State.BEAT1_DRIVE:
			_play_voicemail_sequence()
	)


func _process_beat1(delta: float) -> void:
	# Advance car along straight section (0.0 to 0.45 along Path3D)
	# Smooth acceleration
	var target_ratio: float = 0.45
	var speed: float = 0.05
	path_follow.progress_ratio = move_toward(path_follow.progress_ratio, target_ratio, speed * delta)

	# Headlight flicker for vintage horror feel
	if randf() < 0.03:
		for light in car_headlights.get_children():
			if light is SpotLight3D:
				light.light_energy = randf_range(1.8, 3.2)

	# Transition to Beat 2 when approaching the cul-de-sac curve
	if path_follow.progress_ratio >= 0.44:
		_start_beat_2()


func _play_voicemail_sequence() -> void:
	if _voicemail_click:
		_audio_sfx.stream = _voicemail_click
		_audio_sfx.volume_db = 2.0
		_audio_sfx.play()

	# Show radio voicemail display
	_voicemail_panel.modulate.a = 0.0
	_voicemail_panel.visible = true
	var t := create_tween()
	t.tween_property(_voicemail_panel, "modulate:a", 1.0, 0.4)
	_voicemail_label.text = "RADIO: INCOMING MESSAGE — 2:13 AM"

	get_tree().create_timer(0.4).timeout.connect(func() -> void:
		if _voicemail_tone:
			_audio_voice.stream = _voicemail_tone
			_audio_voice.volume_db = 3.0
			_audio_voice.play()
		_set_subtitle("\"Aarav... you shouldn't have stayed away so long...\"", 4.5)
	)


# =============================================================================
# BEAT 2: THE CUL-DE-SAC CURVE & PARK (Blue Line)
# =============================================================================
func _start_beat_2() -> void:
	_current_state = State.BEAT2_PARK
	_state_time = 0.0

	var t := create_tween().set_parallel(true)
	# Move from 0.45 around loop to 1.0 (Uncle's driveway)
	t.tween_property(path_follow, "progress_ratio", 1.0, 5.0).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	# Fade out engine audio gradually as car stops
	t.tween_property(_audio_ambience, "volume_db", -24.0, 4.5)

	# Car stops in driveway
	t.chain().tween_callback(func() -> void:
		_audio_ambience.stop()
		_set_subtitle("[ Engine shuts off. Dashboard flickers: 02:13 AM ]", 2.2)
		# Car door open/close
		get_tree().create_timer(1.2).timeout.connect(_start_beat_3)
	)


func _process_beat2(_delta: float) -> void:
	# Subtle camera swing matching turning radius
	car_camera.rotation.z = lerpf(car_camera.rotation.z, -0.06, 0.05)


# =============================================================================
# BEAT 3: INTERACTIVE / FIRST-PERSON APPROACH
# =============================================================================
func _start_beat_3() -> void:
	_current_state = State.BEAT3_APPROACH
	_state_time = 0.0

	# Hide radio UI
	var t_ui := create_tween()
	t_ui.tween_property(_voicemail_panel, "modulate:a", 0.0, 0.5)

	# Transition camera: Car POV -> First Person Player Rig on driveway
	fp_camera.make_current()
	_camera_base_rotation = fp_camera.rotation

	# Start walking forward along porch path
	var walk_tween := create_tween().set_trans(Tween.TRANS_SINE)
	# Walk from driveway (Z = -2.0) to front porch (Z = -6.8)
	walk_tween.tween_property(fp_rig, "position:z", -6.5, 5.5)

	# Head bobbing during walk (60 FPS procedural bob)
	var bob_tween := create_tween().set_loops(6)
	bob_tween.tween_property(fp_camera, "position:y", 1.68, 0.45).set_trans(Tween.TRANS_SINE)
	bob_tween.tween_property(fp_camera, "position:y", 1.60, 0.45).set_trans(Tween.TRANS_SINE)

	# Spooky window sighting: Blinds twitch, shadow looks down, then disappears
	get_tree().create_timer(2.0).timeout.connect(func() -> void:
		if window_shadow:
			# Tilt camera slightly up toward 2nd floor window
			var look_up := create_tween()
			look_up.tween_property(fp_camera, "rotation:x", deg_to_rad(14.0), 0.8)
			look_up.tween_interval(1.2)
			look_up.tween_property(fp_camera, "rotation:x", 0.0, 0.6)
			# Fade shadow away
			var fade_shad := create_tween()
			fade_shad.tween_property(window_shadow, "transparency", 1.0, 1.4)
			_set_subtitle("[ Someone stepped away from the upstairs window... ]", 2.0)
	)

	walk_tween.chain().tween_callback(_start_beat_4)


func _process_beat3(delta: float) -> void:
	# Natural camera breathing
	fp_camera.rotation.z = sin(_state_time * 2.0) * 0.015


# =============================================================================
# BEAT 4: THE DOOR SLAM & UNCLE AMBUSH (Classic Granny Strike)
# =============================================================================
func _start_beat_4() -> void:
	_current_state = State.BEAT4_AMBUSH
	_state_time = 0.0

	# 1. Door creaks open
	if _creak_stream:
		_audio_sfx.stream = _creak_stream
		_audio_sfx.volume_db = 0.0
		_audio_sfx.play()

	_set_subtitle("[ Front door unlatches slowly... ]", 1.5)

	# Step 1 foot into entryway
	var step_in := create_tween()
	step_in.tween_property(fp_rig, "position:z", -7.6, 1.4)
	step_in.chain().tween_callback(func() -> void:
		# 2. SLAM! Front door bangs shut behind player
		if _slam_stream:
			_audio_sfx.stream = _slam_stream
			_audio_sfx.volume_db = 8.0
			_audio_sfx.play()
		_camera_shake_strength = 0.25

		# 3. Panic 180-degree turn
		var turn_tween := create_tween().set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		turn_tween.tween_property(fp_camera, "rotation:y", deg_to_rad(175.0), 0.35)

		turn_tween.chain().tween_callback(func() -> void:
			# 4. Uncle is standing right there in the pitch darkness!
			uncle_actor.visible = true
			if _stinger_stream:
				_audio_stinger.stream = _stinger_stream
				_audio_stinger.volume_db = 6.0
				_audio_stinger.play()

			if _gasp_stream:
				_audio_voice.stream = _gasp_stream
				_audio_voice.volume_db = 4.0
				_audio_voice.play()

			# 5. Violent Swing / Bat Strike directly into camera!
			var strike_tween := create_tween()
			strike_tween.tween_interval(0.4)
			strike_tween.tween_callback(func() -> void:
				_execute_camera_knockout()
			)
		)
	)


func _process_beat4(_delta: float) -> void:
	pass


func _execute_camera_knockout() -> void:
	# Heavy skull impact sound
	if _bone_crack_stream:
		_audio_sfx.stream = _bone_crack_stream
		_audio_sfx.volume_db = 10.0
		_audio_sfx.play()

	# Violent camera trauma
	_camera_shake_strength = 0.85

	# Blood flash & red vignette
	_blood_vignette.modulate = Color(1, 0, 0, 0.85)

	# Camera rolls sideways and drops to the floor
	var drop_tween := create_tween().set_parallel(true).set_trans(Tween.TRANS_BOUNCE).set_ease(Tween.EASE_OUT)
	drop_tween.tween_property(fp_camera, "position:y", 0.25, 0.4)
	drop_tween.tween_property(fp_camera, "rotation:z", deg_to_rad(75.0), 0.35)
	drop_tween.tween_property(fp_camera, "rotation:x", deg_to_rad(-20.0), 0.35)

	# Fast fade to black
	var fade_black := create_tween()
	fade_black.tween_interval(0.2)
	fade_black.tween_property(_black_overlay, "color:a", 1.0, 0.6)
	fade_black.chain().tween_callback(_start_beat_5)


# =============================================================================
# BEAT 5: THE ICONIC "NIGHT 1" TITLE CARD
# =============================================================================
func _start_beat_5() -> void:
	_current_state = State.BEAT5_NIGHT_CARD
	_state_time = 0.0

	_blood_vignette.modulate.a = 0.0
	_subtitle_label.text = ""

	# Play low heartbeat
	if _heartbeat_stream:
		_audio_ambience.stream = _heartbeat_stream
		_audio_ambience.volume_db = 4.0
		_audio_ambience.play()

	# Show Distressed "NIGHT 1" Card
	_night_card.visible = true
	_night_card.modulate.a = 0.0

	var t := create_tween()
	t.tween_property(_night_card, "modulate:a", 1.0, 0.8)
	t.tween_interval(2.8)
	t.chain().tween_callback(_finish_and_load_house)


func _skip_to_night_card() -> void:
	if _skipped:
		return
	_skipped = true
	_audio_ambience.stop()
	_audio_voice.stop()
	_audio_sfx.stop()

	_black_overlay.color = Color(0, 0, 0, 1.0)
	_voicemail_panel.visible = false
	_subtitle_label.text = ""
	_start_beat_5()


func _finish_and_load_house() -> void:
	if _current_state == State.FINISHED:
		return
	_current_state = State.FINISHED

	# Clean transition to main gameplay scene
	var err := get_tree().change_scene_to_file(HOUSE_SCENE_PATH)
	if err != OK:
		push_error("IntroDirector: Failed to change scene to %s (error %d)" % [HOUSE_SCENE_PATH, err])


# =============================================================================
# UI & AUDIO INITIALIZATION
# =============================================================================
func _build_ui() -> void:
	_canvas = CanvasLayer.new()
	_canvas.name = "IntroUICanvas"
	_canvas.layer = 150
	add_child(_canvas)

	# Fullscreen Black Overlay
	_black_overlay = ColorRect.new()
	_black_overlay.name = "BlackOverlay"
	_black_overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	_black_overlay.color = Color(0, 0, 0, 1.0)
	_black_overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_canvas.add_child(_black_overlay)

	# Blood Vignette
	_blood_vignette = ColorRect.new()
	_blood_vignette.name = "BloodVignette"
	_blood_vignette.set_anchors_preset(Control.PRESET_FULL_RECT)
	_blood_vignette.color = Color(0.6, 0.0, 0.0, 0.0)
	_blood_vignette.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_canvas.add_child(_blood_vignette)

	# Voicemail Box UI (Top Left / Radio Display)
	_voicemail_panel = PanelContainer.new()
	_voicemail_panel.set_anchors_preset(Control.PRESET_TOP_LEFT)
	_voicemail_panel.offset_left = 40.0
	_voicemail_panel.offset_top = 40.0
	_voicemail_panel.offset_right = 420.0
	_voicemail_panel.offset_bottom = 90.0
	_voicemail_panel.visible = false
	_canvas.add_child(_voicemail_panel)

	_voicemail_label = Label.new()
	_voicemail_label.add_theme_font_size_override("font_size", 16)
	_voicemail_label.add_theme_color_override("font_color", Color(0.9, 0.2, 0.2))
	_voicemail_panel.add_child(_voicemail_label)

	# Subtitle Label (Bottom Center)
	_subtitle_label = Label.new()
	_subtitle_label.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	_subtitle_label.offset_left = -450.0
	_subtitle_label.offset_right = 450.0
	_subtitle_label.offset_top = -120.0
	_subtitle_label.offset_bottom = -70.0
	_subtitle_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_subtitle_label.add_theme_font_size_override("font_size", 22)
	_subtitle_label.add_theme_color_override("font_color", Color(0.95, 0.92, 0.85))
	_subtitle_label.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.9))
	_subtitle_label.add_theme_constant_override("shadow_offset_x", 2)
	_subtitle_label.add_theme_constant_override("shadow_offset_y", 2)
	_canvas.add_child(_subtitle_label)

	# "NIGHT 1" Card Container
	_night_card = Control.new()
	_night_card.set_anchors_preset(Control.PRESET_FULL_RECT)
	_night_card.visible = false
	_canvas.add_child(_night_card)

	_night_title = Label.new()
	_night_title.text = "N I G H T   1"
	_night_title.set_anchors_preset(Control.PRESET_CENTER)
	_night_title.offset_left = -300.0
	_night_title.offset_right = 300.0
	_night_title.offset_top = -60.0
	_night_title.offset_bottom = 40.0
	_night_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_night_title.add_theme_font_size_override("font_size", 76)
	_night_title.add_theme_color_override("font_color", Color(0.92, 0.88, 0.82))
	_night_title.add_theme_color_override("font_shadow_color", Color(0.1, 0, 0, 0.95))
	_night_title.add_theme_constant_override("shadow_offset_x", 4)
	_night_title.add_theme_constant_override("shadow_offset_y", 4)
	_night_card.add_child(_night_title)

	_night_subtitle = Label.new()
	_night_subtitle.text = "HE SET TWO PLATES TONIGHT"
	_night_subtitle.set_anchors_preset(Control.PRESET_CENTER)
	_night_subtitle.offset_left = -300.0
	_night_subtitle.offset_right = 300.0
	_night_subtitle.offset_top = 50.0
	_night_subtitle.offset_bottom = 90.0
	_night_subtitle.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_night_subtitle.add_theme_font_size_override("font_size", 18)
	_night_subtitle.add_theme_color_override("font_color", Color(0.65, 0.2, 0.2))
	_night_card.add_child(_night_subtitle)

	# Skip Hint (Bottom Right)
	_skip_button = Label.new()
	_skip_button.text = "SKIP [SPACE / TAP]"
	_skip_button.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	_skip_button.offset_left = -220.0
	_skip_button.offset_top = -50.0
	_skip_button.offset_right = -30.0
	_skip_button.offset_bottom = -20.0
	_skip_button.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_skip_button.add_theme_font_size_override("font_size", 14)
	_skip_button.add_theme_color_override("font_color", Color(0.5, 0.5, 0.5, 0.7))
	_canvas.add_child(_skip_button)


func _show_skip_hint() -> void:
	_skip_button.modulate.a = 0.0
	var t := create_tween()
	t.tween_interval(2.0)
	t.tween_property(_skip_button, "modulate:a", 1.0, 0.8)


func _set_subtitle(text: String, duration: float) -> void:
	_subtitle_label.text = text
	_subtitle_label.modulate.a = 0.0
	var t := create_tween()
	t.tween_property(_subtitle_label, "modulate:a", 1.0, 0.3)
	t.tween_interval(duration)
	t.tween_property(_subtitle_label, "modulate:a", 0.0, 0.4)


func _setup_audio_players() -> void:
	_audio_ambience = AudioStreamPlayer.new()
	_audio_ambience.bus = "Master"
	add_child(_audio_ambience)

	_audio_sfx = AudioStreamPlayer.new()
	_audio_sfx.bus = "Master"
	add_child(_audio_sfx)

	_audio_voice = AudioStreamPlayer.new()
	_audio_voice.bus = "Master"
	add_child(_audio_voice)

	_audio_stinger = AudioStreamPlayer.new()
	_audio_stinger.bus = "Master"
	add_child(_audio_stinger)


func _load_audio_assets() -> void:
	# Load existing project audio assets safely
	if ResourceLoader.exists("res://assets/audio/amb_car_street.tres"):
		_car_street_stream = load("res://assets/audio/amb_car_street.tres")
	if ResourceLoader.exists("res://assets/audio/stinger_bone_crack.tres"):
		_bone_crack_stream = load("res://assets/audio/stinger_bone_crack.tres")
	if ResourceLoader.exists("res://assets/audio/stinger.tres"):
		_stinger_stream = load("res://assets/audio/stinger.tres")
	if ResourceLoader.exists("res://assets/audio/amb_heartbeat_own.tres"):
		_heartbeat_stream = load("res://assets/audio/amb_heartbeat_own.tres")
	if ResourceLoader.exists("res://assets/audio/creak.tres"):
		_creak_stream = load("res://assets/audio/creak.tres")
	if ResourceLoader.exists("res://assets/audio/vocal/gasp.tres"):
		_gasp_stream = load("res://assets/audio/vocal/gasp.tres")

	# Procedural fallbacks for door slam and voicemail
	_slam_stream = _synth_door_slam()
	_voicemail_click = _synth_click()
	_voicemail_tone = _synth_voicemail_tone()


func _synth_door_slam() -> AudioStreamWAV:
	var sr := 22050
	var dur := 0.7
	var n := int(sr * dur)
	var data := PackedByteArray()
	data.resize(n * 2)
	for i in range(n):
		var t := float(i) / sr
		var env := exp(-t * 12.0)
		var s := sin(t * 60.0 * TAU) * 0.7 * env
		s += (randf() * 2.0 - 1.0) * 0.4 * env
		s = clampf(s, -0.95, 0.95)
		var v := int(s * 32767.0)
		data[i * 2] = v & 0xFF
		data[i * 2 + 1] = (v >> 8) & 0xFF

	var w := AudioStreamWAV.new()
	w.format = AudioStreamWAV.FORMAT_16_BITS
	w.mix_rate = sr
	w.data = data
	return w


func _synth_click() -> AudioStreamWAV:
	var sr := 22050
	var dur := 0.1
	var n := int(sr * dur)
	var data := PackedByteArray()
	data.resize(n * 2)
	for i in range(n):
		var t := float(i) / sr
		var env := exp(-t * 90.0)
		var s := (randf() * 2.0 - 1.0) * 0.6 * env
		var v := int(s * 32767.0)
		data[i * 2] = v & 0xFF
		data[i * 2 + 1] = (v >> 8) & 0xFF

	var w := AudioStreamWAV.new()
	w.format = AudioStreamWAV.FORMAT_16_BITS
	w.mix_rate = sr
	w.data = data
	return w


func _synth_voicemail_tone() -> AudioStreamWAV:
	var sr := 22050
	var dur := 3.2
	var n := int(sr * dur)
	var data := PackedByteArray()
	data.resize(n * 2)
	var phase: float = 0.0
	for i in range(n):
		var t := float(i) / sr
		var freq := 115.0 + 8.0 * sin(t * TAU * 1.5)
		phase += freq / sr
		var s := sin(phase * TAU) * 0.35 + sin(phase * TAU * 2.0) * 0.15
		var noise := (randf() * 2.0 - 1.0) * 0.08
		s += noise
		var env := 1.0
		if t < 0.2:
			env = t / 0.2
		elif t > dur - 0.5:
			env = (dur - t) / 0.5
		s = clampf(s * env, -0.9, 0.9)
		var v := int(s * 32767.0)
		data[i * 2] = v & 0xFF
		data[i * 2 + 1] = (v >> 8) & 0xFF

	var w := AudioStreamWAV.new()
	w.format = AudioStreamWAV.FORMAT_16_BITS
	w.mix_rate = sr
	w.data = data
	return w
