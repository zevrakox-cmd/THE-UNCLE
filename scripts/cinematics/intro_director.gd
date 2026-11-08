extends Node3D

## IntroDirector — Authentic PSX-style Prologue & Arrival Sequence
##
## 5-BEAT SEQUENCE:
##   Beat 1: The Drive — Car drives down quiet colony road, headlights sweep,
##           radio news bulletin reports two missing residents in Shanti Enclave.
##           Aarav: "That's comforting."
##   Beat 2: Driveway Arrival — Car navigates cul-de-sac, pulls into Briar Lane driveway,
##           engine shuts off. Dashboard clock reads: 08:45 PM.
##   Beat 3: First-Person Approach — Footsteps on driveway gravel, approaching front porch.
##           Warm light glows through living room curtains.
##   Beat 4: Porch Welcome — Aarav knocks: "Uncle? It's Aarav."
##           Uncle Ravi opens door, greets warmly: "Aray, Aarav! You made it. Come in, beta."
##   Beat 5: Seamless House Load — Smooth domestic transition into res://scenes/environment/house.tscn

const HOUSE_SCENE_PATH := "res://scenes/environment/house.tscn"

# --- Audio streams -----------------------------------------------------------
var _car_street_stream: AudioStream = null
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
	if Engine.max_fps < 60 and Engine.max_fps != 0:
		Engine.max_fps = 60

	_build_ui()
	_load_audio_assets()
	_setup_audio_players()

	_black_overlay.color = Color(0, 0, 0, 1.0)
	if uncle_actor:
		uncle_actor.visible = false
	if window_shadow:
		window_shadow.visible = true

	car_camera.make_current()
	_start_beat_1()


func _unhandled_input(event: InputEvent) -> void:
	if _current_state != State.FINISHED and not _skipped:
		if event.is_action_pressed("ui_cancel") or event.is_action_pressed("ui_accept"):
			_skip_to_night_card()
		elif event is InputEventScreenTouch and event.pressed:
			_skip_to_night_card()
		elif event is InputEventMouseButton and event.pressed:
			_skip_to_night_card()


func _process(delta: float) -> void:
	_state_time += delta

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


func _is_curve_valid() -> bool:
	if path_follow != null and path_follow.get_parent() is Path3D:
		var curve: Curve3D = (path_follow.get_parent() as Path3D).curve
		return curve != null and curve.get_baked_length() > 0.1
	return false


func _set_progress_ratio(ratio: float) -> void:
	if _is_curve_valid():
		path_follow.progress_ratio = clampf(ratio, 0.0, 1.0)


# =============================================================================
# BEAT 1: THE DRIVE (Colony Road / Missing Persons Bulletin)
# =============================================================================
func _start_beat_1() -> void:
	_current_state = State.BEAT1_DRIVE
	_state_time = 0.0
	_set_progress_ratio(0.0)
	_camera_base_rotation = car_camera.rotation

	var t := create_tween()
	t.tween_property(_black_overlay, "color:a", 0.0, 1.5)

	if _car_street_stream:
		_audio_ambience.stream = _car_street_stream
		_audio_ambience.volume_db = -6.0
		_audio_ambience.play()

	_show_skip_hint()

	get_tree().create_timer(1.5).timeout.connect(func() -> void:
		if _current_state == State.BEAT1_DRIVE:
			_play_radio_bulletin()
	)


func _process_beat1(delta: float) -> void:
	var target_ratio: float = 0.45
	var speed: float = 0.06
	if _is_curve_valid():
		_set_progress_ratio(move_toward(path_follow.progress_ratio, target_ratio, speed * delta))
	else:
		_state_time += delta

	if randf() < 0.03:
		for light in car_headlights.get_children():
			if light is SpotLight3D:
				light.light_energy = randf_range(1.8, 3.2)

	if (_is_curve_valid() and path_follow.progress_ratio >= 0.44) or _state_time > 6.5:
		_start_beat_2()


func _play_radio_bulletin() -> void:
	if _voicemail_click:
		_audio_sfx.stream = _voicemail_click
		_audio_sfx.volume_db = 2.0
		_audio_sfx.play()

	_voicemail_panel.modulate.a = 0.0
	_voicemail_panel.visible = true
	var t := create_tween()
	t.tween_property(_voicemail_panel, "modulate:a", 1.0, 0.4)
	_voicemail_label.text = "RADIO: CITY NEWS BULLETIN — 8:42 PM"

	get_tree().create_timer(0.4).timeout.connect(func() -> void:
		if _voicemail_tone:
			_audio_voice.stream = _voicemail_tone
			_audio_voice.volume_db = 1.0
			_audio_voice.play()
		_set_subtitle("Newsreader: \"...Police continue searching for two residents who went missing near Shanti Enclave earlier this week. Residents are advised to avoid isolated roads after dark...\"", 5.0)
		get_tree().create_timer(5.2).timeout.connect(func() -> void:
			if _current_state == State.BEAT1_DRIVE or _current_state == State.BEAT2_PARK:
				_set_subtitle("Aarav: \"That's comforting.\"", 2.5)
		)
	)


# =============================================================================
# BEAT 2: DRIVEWAY ARRIVAL & PARK
# =============================================================================
func _start_beat_2() -> void:
	_current_state = State.BEAT2_PARK
	_state_time = 0.0

	var t := create_tween().set_parallel(true)
	if _is_curve_valid():
		t.tween_property(path_follow, "progress_ratio", 1.0, 4.5).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	else:
		t.tween_interval(3.5)

	t.tween_property(_audio_ambience, "volume_db", -24.0, 4.0)

	t.chain().tween_callback(func() -> void:
		_audio_ambience.stop()
		_set_subtitle("[ Engine shuts off. Dashboard clock reads: 08:45 PM ]", 2.2)
		get_tree().create_timer(1.2).timeout.connect(_start_beat_3)
	)


func _process_beat2(_delta: float) -> void:
	car_camera.rotation.z = lerpf(car_camera.rotation.z, -0.06, 0.05)


# =============================================================================
# BEAT 3: FIRST-PERSON APPROACH
# =============================================================================
func _start_beat_3() -> void:
	_current_state = State.BEAT3_APPROACH
	_state_time = 0.0

	var t_ui := create_tween()
	t_ui.tween_property(_voicemail_panel, "modulate:a", 0.0, 0.5)

	fp_camera.make_current()
	_camera_base_rotation = fp_camera.rotation

	var walk_tween := create_tween().set_trans(Tween.TRANS_SINE)
	walk_tween.tween_property(fp_rig, "position:z", -6.5, 4.5)

	var bob_tween := create_tween().set_loops(5)
	bob_tween.tween_property(fp_camera, "position:y", 1.68, 0.45).set_trans(Tween.TRANS_SINE)
	bob_tween.tween_property(fp_camera, "position:y", 1.60, 0.45).set_trans(Tween.TRANS_SINE)

	get_tree().create_timer(1.5).timeout.connect(func() -> void:
		if window_shadow:
			var look_up := create_tween()
			look_up.tween_property(fp_camera, "rotation:x", deg_to_rad(10.0), 0.8)
			look_up.tween_interval(1.2)
			look_up.tween_property(fp_camera, "rotation:x", 0.0, 0.6)
			_set_subtitle("[ A warm light glows through the living room curtains. ]", 2.5)
	)

	walk_tween.chain().tween_callback(_start_beat_4)


func _process_beat3(_delta: float) -> void:
	fp_camera.rotation.z = sin(_state_time * 2.0) * 0.015


# =============================================================================
# BEAT 4: PORCH WELCOME (Warm Domestic Greeting)
# =============================================================================
func _start_beat_4() -> void:
	_current_state = State.BEAT4_AMBUSH
	_state_time = 0.0

	_set_subtitle("Aarav: \"Uncle? It's Aarav.\"", 2.0)
	if _slam_stream:
		_audio_sfx.stream = _slam_stream
		_audio_sfx.volume_db = -8.0
		_audio_sfx.play()

	get_tree().create_timer(1.8).timeout.connect(func() -> void:
		if uncle_actor:
			uncle_actor.visible = true
		_set_subtitle("Uncle Ravi: \"Aray, Aarav! You made it. Look at you... Come in, beta. Leave your bag in the foyer.\"", 4.5)
		
		var step_in := create_tween()
		step_in.tween_property(fp_rig, "position:z", -7.5, 2.5)
		step_in.chain().tween_callback(func() -> void:
			var fade_black := create_tween()
			fade_black.tween_property(_black_overlay, "color:a", 1.0, 1.2)
			fade_black.chain().tween_callback(_start_beat_5)
		)
	)


func _process_beat4(_delta: float) -> void:
	pass


# =============================================================================
# BEAT 5: CLEAN TRANSITION TO HOUSE
# =============================================================================
func _start_beat_5() -> void:
	_current_state = State.BEAT5_NIGHT_CARD
	_state_time = 0.0

	_blood_vignette.modulate.a = 0.0
	_subtitle_label.text = ""

	if _night_title:
		_night_title.text = "BRIAR LANE"
	if _night_subtitle:
		_night_subtitle.text = "8:45 PM • An Ordinary Evening"

	_night_card.visible = true
	_night_card.modulate.a = 0.0

	var t := create_tween()
	t.tween_property(_night_card, "modulate:a", 1.0, 0.6)
	t.tween_interval(1.8)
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

	var err := get_tree().change_scene_to_file(HOUSE_SCENE_PATH)
	if err != OK:
		push_error("IntroDirector: Failed to change scene to %s (error %d)" % [HOUSE_SCENE_PATH, err])


# =============================================================================
# UI & AUDIO INITIALIZATION
# =============================================================================
func _build_ui() -> void:
	_canvas = CanvasLayer.new()
	_canvas.layer = 100
	add_child(_canvas)

	_black_overlay = ColorRect.new()
	_black_overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	_black_overlay.color = Color(0, 0, 0, 1.0)
	_black_overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_canvas.add_child(_black_overlay)

	_blood_vignette = ColorRect.new()
	_blood_vignette.set_anchors_preset(Control.PRESET_FULL_RECT)
	_blood_vignette.color = Color(0.3, 0.02, 0.02, 0.4)
	_blood_vignette.modulate.a = 0.0
	_blood_vignette.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_canvas.add_child(_blood_vignette)

	_subtitle_label = Label.new()
	_subtitle_label.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	_subtitle_label.offset_top = -90.0
	_subtitle_label.offset_bottom = -25.0
	_subtitle_label.offset_left = 60.0
	_subtitle_label.offset_right = -60.0
	_subtitle_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_subtitle_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_subtitle_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_subtitle_label.add_theme_font_size_override("font_size", 16)
	_subtitle_label.add_theme_color_override("font_color", Color(0.95, 0.93, 0.85, 1.0))
	_subtitle_label.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.9))
	_subtitle_label.add_theme_constant_override("shadow_offset_x", 1)
	_subtitle_label.add_theme_constant_override("shadow_offset_y", 1)
	_canvas.add_child(_subtitle_label)

	_voicemail_panel = PanelContainer.new()
	_voicemail_panel.set_anchors_preset(Control.PRESET_TOP_WIDE)
	_voicemail_panel.offset_top = 25.0
	_voicemail_panel.offset_bottom = 65.0
	_voicemail_panel.offset_left = 120.0
	_voicemail_panel.offset_right = -120.0
	_voicemail_panel.visible = false

	var vm_style := StyleBoxFlat.new()
	vm_style.bg_color = Color(0.04, 0.05, 0.08, 0.85)
	vm_style.border_color = Color(0.7, 0.55, 0.2, 0.8)
	vm_style.set_border_width_all(1)
	vm_style.set_corner_radius_all(4)
	_voicemail_panel.add_theme_stylebox_override("panel", vm_style)

	_voicemail_label = Label.new()
	_voicemail_label.set_anchors_preset(Control.PRESET_FULL_RECT)
	_voicemail_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_voicemail_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_voicemail_label.add_theme_font_size_override("font_size", 13)
	_voicemail_label.add_theme_color_override("font_color", Color(0.85, 0.75, 0.4))
	_voicemail_panel.add_child(_voicemail_label)
	_canvas.add_child(_voicemail_panel)

	_night_card = Control.new()
	_night_card.set_anchors_preset(Control.PRESET_FULL_RECT)
	_night_card.visible = false
	_canvas.add_child(_night_card)

	_night_title = Label.new()
	_night_title.set_anchors_preset(Control.PRESET_CENTER)
	_night_title.offset_top = -45.0
	_night_title.offset_bottom = 15.0
	_night_title.offset_left = -300.0
	_night_title.offset_right = 300.0
	_night_title.text = "BRIAR LANE"
	_night_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_night_title.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_night_title.add_theme_font_size_override("font_size", 36)
	_night_title.add_theme_color_override("font_color", Color(0.92, 0.90, 0.85, 1.0))
	_night_card.add_child(_night_title)

	_night_subtitle = Label.new()
	_night_subtitle.set_anchors_preset(Control.PRESET_CENTER)
	_night_subtitle.offset_top = 20.0
	_night_subtitle.offset_bottom = 50.0
	_night_subtitle.offset_left = -300.0
	_night_subtitle.offset_right = 300.0
	_night_subtitle.text = "8:45 PM • An Ordinary Evening"
	_night_subtitle.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_night_subtitle.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_night_subtitle.add_theme_font_size_override("font_size", 15)
	_night_subtitle.add_theme_color_override("font_color", Color(0.70, 0.70, 0.75, 0.9))
	_night_card.add_child(_night_subtitle)

	_skip_button = Label.new()
	_skip_button.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	_skip_button.offset_left = -220.0
	_skip_button.offset_top = -30.0
	_skip_button.offset_right = -20.0
	_skip_button.offset_bottom = -10.0
	_skip_button.text = "Press SPACE or TAP to skip"
	_skip_button.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_skip_button.add_theme_font_size_override("font_size", 11)
	_skip_button.add_theme_color_override("font_color", Color(0.6, 0.6, 0.6, 0.5))
	_skip_button.modulate.a = 0.0
	_canvas.add_child(_skip_button)


func _show_skip_hint() -> void:
	var t := create_tween()
	t.tween_property(_skip_button, "modulate:a", 1.0, 1.0)
	t.tween_interval(3.5)
	t.tween_property(_skip_button, "modulate:a", 0.0, 1.5)


func _set_subtitle(text: String, duration: float) -> void:
	_subtitle_label.text = text
	_subtitle_label.modulate.a = 0.0
	var t := create_tween()
	t.tween_property(_subtitle_label, "modulate:a", 1.0, 0.25)
	t.tween_interval(duration)
	t.tween_property(_subtitle_label, "modulate:a", 0.0, 0.4)


func _load_audio_assets() -> void:
	if ResourceLoader.exists("res://assets/audio/amb_car_street.tres"):
		_car_street_stream = load("res://assets/audio/amb_car_street.tres")
	elif ResourceLoader.exists("res://assets/audio/ambient.tres"):
		_car_street_stream = load("res://assets/audio/ambient.tres")

	_slam_stream = AudioStreamWAV.new()
	_slam_stream.format = AudioStreamWAV.FORMAT_16_BITS
	_slam_stream.mix_rate = 22050
	var knock_frames := PackedByteArray()
	for i in range(2500):
		var t := float(i) / 22050.0
		var env := exp(-t * 22.0)
		var s := int(sin(t * 140.0 * TAU) * 16000.0 * env)
		knock_frames.append(s & 0xFF)
		knock_frames.append((s >> 8) & 0xFF)
	_slam_stream.data = knock_frames

	_voicemail_click = AudioStreamWAV.new()
	_voicemail_click.format = AudioStreamWAV.FORMAT_16_BITS
	_voicemail_click.mix_rate = 22050
	var click_frames := PackedByteArray()
	for i in range(600):
		var t := float(i) / 22050.0
		var env := exp(-t * 60.0)
		var s := int(sin(t * 880.0 * TAU) * 14000.0 * env)
		click_frames.append(s & 0xFF)
		click_frames.append((s >> 8) & 0xFF)
	_voicemail_click.data = click_frames

	_voicemail_tone = AudioStreamWAV.new()
	_voicemail_tone.format = AudioStreamWAV.FORMAT_16_BITS
	_voicemail_tone.mix_rate = 22050
	var tone_frames := PackedByteArray()
	for i in range(1200):
		var t := float(i) / 22050.0
		var env := exp(-t * 25.0)
		var s := int((sin(t * 440.0 * TAU) * 0.5 + sin(t * 350.0 * TAU) * 0.5) * 12000.0 * env)
		tone_frames.append(s & 0xFF)
		tone_frames.append((s >> 8) & 0xFF)
	_voicemail_tone.data = tone_frames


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
