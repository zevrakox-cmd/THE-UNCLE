extends Node3D

## IntroDirector — Authentic PSX-style Prologue & Arrival Sequence (Scene 1: Car Arrival)
##
## 3-BEAT CINEMATIC FLOW:
##   Beat 1: The Drive — SUV drives down quiet colony road, wheels rotate, headlights sweep,
##           radio news bulletin reports two missing residents in Shanti Enclave.
##           Aarav: "That's comforting." (Subtitles + audio bed, VOICE PENDING).
##   Beat 2: Driveway Arrival — SUV navigates turn into Briar Lane driveway, smoothly decelerates,
##           engine shuts off. Dashboard clock reads: 08:45 PM.
##   Beat 3: Driver Door & Exit — Latch clicks, driver door swings open, camera glides out onto driveway,
##           title card displays, seamless transition to res://scenes/environment/house.tscn.

const HOUSE_SCENE_PATH := "res://scenes/environment/house.tscn"

# --- Audio resources ---------------------------------------------------------
var _car_street_stream: AudioStream = null
var _radio_scratch: AudioStreamWAV = null
var _door_click: AudioStreamWAV = null

# --- Scene node references ---------------------------------------------------
@onready var world_env: WorldEnvironment = $WorldEnvironment
@onready var path_follow: PathFollow3D = $RoadPath/PathFollow3D
@onready var car_root: Node3D = $RoadPath/PathFollow3D/Car
@onready var suv_model: Node3D = $RoadPath/PathFollow3D/Car/SuvModel
@onready var car_camera: Camera3D = $RoadPath/PathFollow3D/Car/CarCamera
@onready var car_headlights: Node3D = $RoadPath/PathFollow3D/Car/Headlights

# SUV Rig Nodes
var _fl_wheel: Node3D = null
var _fr_wheel: Node3D = null
var _rl_wheel: Node3D = null
var _rr_wheel: Node3D = null
var _steering_wheel: Node3D = null
var _ldoor: Node3D = null

# Audio players
var _audio_ambience: AudioStreamPlayer
var _audio_sfx: AudioStreamPlayer
var _audio_voice: AudioStreamPlayer

# 2D UI Overlay nodes
var _canvas: CanvasLayer
var _black_overlay: ColorRect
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
	BEAT3_EXIT,
	BEAT4_CARD,
	FINISHED
}

var _current_state: State = State.IDLE
var _state_time: float = 0.0
var _skipped: bool = false
var _last_progress_ratio: float = 0.0
var _wheel_rot: float = 0.0


func _ready() -> void:
	if Engine.max_fps < 60 and Engine.max_fps != 0:
		Engine.max_fps = 60

	_build_ui()
	_load_audio_assets()
	_setup_audio_players()
	_find_suv_rig_nodes()

	_black_overlay.color = Color(0, 0, 0, 1.0)
	car_camera.make_current()

	_start_beat_1()


func _find_suv_rig_nodes() -> void:
	if suv_model:
		_fl_wheel = suv_model.get_node_or_null("FLWheel") as Node3D
		_fr_wheel = suv_model.get_node_or_null("FRWheel") as Node3D
		_rl_wheel = suv_model.get_node_or_null("RLWheel") as Node3D
		_rr_wheel = suv_model.get_node_or_null("RRWheel") as Node3D
		_steering_wheel = suv_model.get_node_or_null("SteeringWheel") as Node3D
		_ldoor = suv_model.get_node_or_null("LDoor") as Node3D


func _unhandled_input(event: InputEvent) -> void:
	if _current_state != State.FINISHED and not _skipped:
		if event.is_action_pressed("ui_cancel"):
			_skip_to_night_card()
		elif event is InputEventScreenTouch and event.pressed:
			_skip_to_night_card()


func _process(delta: float) -> void:
	_state_time += delta

	# Animate wheel rotation based on car motion
	if _is_curve_valid() and (_current_state == State.BEAT1_DRIVE or _current_state == State.BEAT2_PARK):
		var progress_delta := path_follow.progress_ratio - _last_progress_ratio
		_last_progress_ratio = path_follow.progress_ratio
		var curve: Curve3D = (path_follow.get_parent() as Path3D).curve
		var travel_dist := progress_delta * curve.get_baked_length()
		var wheel_radius: float = 0.25
		var rot_delta: float = travel_dist / wheel_radius
		_wheel_rot += rot_delta

		if _fl_wheel: _fl_wheel.rotation.x = _wheel_rot
		if _fr_wheel: _fr_wheel.rotation.x = _wheel_rot
		if _rl_wheel: _rl_wheel.rotation.x = _wheel_rot
		if _rr_wheel: _rr_wheel.rotation.x = _wheel_rot

		# Subtle engine vibration on camera
		car_camera.position.y = 1.05 + sin(_state_time * 18.0) * 0.002
		car_camera.position.x = -0.33 + cos(_state_time * 12.0) * 0.0015

	match _current_state:
		State.BEAT1_DRIVE:
			_process_beat1(delta)
		State.BEAT2_PARK:
			_process_beat2(delta)


func _is_curve_valid() -> bool:
	if path_follow != null and path_follow.get_parent() is Path3D:
		var curve: Curve3D = (path_follow.get_parent() as Path3D).curve
		return curve != null and curve.get_baked_length() > 0.1
	return false


# =============================================================================
# BEAT 1: THE DRIVE (Colony Road / Radio Missing Persons Bulletin)
# =============================================================================
func _start_beat_1() -> void:
	_current_state = State.BEAT1_DRIVE
	_state_time = 0.0
	path_follow.progress_ratio = 0.0
	_last_progress_ratio = 0.0

	# Fade in from black
	var t := create_tween()
	t.tween_property(_black_overlay, "color:a", 0.0, 1.4)

	# Engine hum
	if _car_street_stream:
		_audio_ambience.stream = _car_street_stream
		_audio_ambience.volume_db = -4.0
		_audio_ambience.play()

	_show_skip_hint()

	# Drive progress tween along first part of the road
	var drive_tween := create_tween()
	drive_tween.tween_property(path_follow, "progress_ratio", 0.60, 10.5)\
		.set_trans(Tween.TRANS_LINEAR)

	# Radio bulletin cues
	get_tree().create_timer(1.2).timeout.connect(func() -> void:
		if _current_state == State.BEAT1_DRIVE:
			_play_radio_bulletin()
	)

	drive_tween.chain().tween_callback(func() -> void:
		if _current_state == State.BEAT1_DRIVE:
			_start_beat_2()
	)


func _process_beat1(_delta: float) -> void:
	# Subtle steering wheel adjustment
	if _steering_wheel:
		_steering_wheel.rotation.z = sin(_state_time * 1.5) * 0.05


func _play_radio_bulletin() -> void:
	if _radio_scratch:
		_audio_sfx.stream = _radio_scratch
		_audio_sfx.volume_db = -3.0
		_audio_sfx.play()

	_voicemail_panel.modulate.a = 0.0
	_voicemail_panel.visible = true
	var t := create_tween()
	t.tween_property(_voicemail_panel, "modulate:a", 1.0, 0.4)
	_voicemail_label.text = "RADIO: ALL-INDIA NEWS BULLETIN — 8:42 PM"

	get_tree().create_timer(0.4).timeout.connect(func() -> void:
		var radio_voice: AudioStream = null
		if ResourceLoader.exists("res://assets/audio/voice/radio_bulletin.mp3"):
			radio_voice = load("res://assets/audio/voice/radio_bulletin.mp3") as AudioStream
		elif ResourceLoader.exists("res://assets/audio/voice/radio_bulletin.wav"):
			radio_voice = load("res://assets/audio/voice/radio_bulletin.wav") as AudioStream
		if radio_voice:
			_audio_voice.stream = radio_voice
			_audio_voice.volume_db = 0.0
			_audio_voice.play()
		_set_subtitle("Newsreader: \"...Police continue searching for two residents who went missing near Shanti Enclave earlier this week. Residents are advised to avoid isolated roads after dark...\"", 9.2)

		get_tree().create_timer(9.4).timeout.connect(func() -> void:
			if _current_state == State.BEAT1_DRIVE or _current_state == State.BEAT2_PARK:
				var aarav_voice: AudioStream = null
				if ResourceLoader.exists("res://assets/audio/voice/aarav_comforting.mp3"):
					aarav_voice = load("res://assets/audio/voice/aarav_comforting.mp3") as AudioStream
				elif ResourceLoader.exists("res://assets/audio/voice/aarav_comforting.wav"):
					aarav_voice = load("res://assets/audio/voice/aarav_comforting.wav") as AudioStream
				if aarav_voice:
					_audio_voice.stream = aarav_voice
					_audio_voice.volume_db = 1.0
					_audio_voice.play()
				_set_subtitle("Aarav: \"That's comforting.\"", 2.2)
		)
	)


# =============================================================================
# BEAT 2: DRIVEWAY ARRIVAL & PARK
# =============================================================================
func _start_beat_2() -> void:
	_current_state = State.BEAT2_PARK
	_state_time = 0.0

	# Steer into driveway and smoothly decelerate to complete stop at driveway
	var park_tween := create_tween().set_parallel(true)
	if _is_curve_valid():
		park_tween.tween_property(path_follow, "progress_ratio", 1.0, 4.5)\
			.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)

	# Fade engine sound as car comes to halt
	park_tween.tween_property(_audio_ambience, "volume_db", -26.0, 4.0)

	# Steer wheel slightly right into driveway
	if _steering_wheel:
		var st := create_tween()
		st.tween_property(_steering_wheel, "rotation:z", deg_to_rad(-22.0), 1.8)
		st.tween_property(_steering_wheel, "rotation:z", 0.0, 2.2)

	park_tween.chain().tween_callback(func() -> void:
		_audio_ambience.stop()
		_set_subtitle("[ Engine shuts off. Dashboard clock reads: 08:45 PM ]", 2.2)
		get_tree().create_timer(1.2).timeout.connect(_start_beat_3)
	)


func _process_beat2(_delta: float) -> void:
	pass


# =============================================================================
# BEAT 3: DRIVER DOOR OPEN & STEP OUT
# =============================================================================
func _start_beat_3() -> void:
	_current_state = State.BEAT3_EXIT
	_state_time = 0.0

	var t_ui := create_tween()
	t_ui.tween_property(_voicemail_panel, "modulate:a", 0.0, 0.4)

	# Door latch click sound
	if _door_click:
		_audio_sfx.stream = _door_click
		_audio_sfx.volume_db = 2.0
		_audio_sfx.play()

	# Swing open driver door LDoor on hinge
	if _ldoor:
		var dt := create_tween()
		dt.tween_property(_ldoor, "rotation_degrees:y", 42.0, 0.9)\
			.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)

	# Camera glides smoothly forward and out of cabin toward driveway
	var cam_tween := create_tween().set_parallel(true)
	cam_tween.tween_property(car_camera, "position:x", -0.95, 2.2)\
		.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	cam_tween.tween_property(car_camera, "position:z", -0.85, 2.2)\
		.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	cam_tween.tween_property(car_camera, "position:y", 0.70, 2.2)

	cam_tween.chain().tween_callback(func() -> void:
		var fade_black := create_tween()
		fade_black.tween_property(_black_overlay, "color:a", 1.0, 0.9)
		fade_black.chain().tween_callback(_start_beat_4)
	)


# =============================================================================
# BEAT 4: TITLE CARD & CLEAN SCENE TRANSITION
# =============================================================================
func _start_beat_4() -> void:
	_current_state = State.BEAT4_CARD
	_state_time = 0.0

	_subtitle_label.text = ""
	_voicemail_panel.visible = false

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
	_start_beat_4()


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
	_subtitle_label.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.95))
	_subtitle_label.add_theme_constant_override("shadow_offset_x", 1)
	_subtitle_label.add_theme_constant_override("shadow_offset_y", 1)
	_subtitle_label.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.9))
	_subtitle_label.add_theme_constant_override("outline_size", 3)
	_canvas.add_child(_subtitle_label)

	_voicemail_panel = PanelContainer.new()
	_voicemail_panel.set_anchors_preset(Control.PRESET_TOP_WIDE)
	_voicemail_panel.offset_top = 22.0
	_voicemail_panel.offset_bottom = 58.0
	_voicemail_panel.offset_left = 120.0
	_voicemail_panel.offset_right = -120.0
	_voicemail_panel.visible = false

	var vm_style := StyleBoxEmpty.new()
	_voicemail_panel.add_theme_stylebox_override("panel", vm_style)

	_voicemail_label = Label.new()
	_voicemail_label.set_anchors_preset(Control.PRESET_FULL_RECT)
	_voicemail_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_voicemail_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_voicemail_label.add_theme_font_size_override("font_size", 13)
	_voicemail_label.add_theme_color_override("font_color", Color(0.95, 0.82, 0.40))
	_voicemail_label.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.95))
	_voicemail_label.add_theme_constant_override("shadow_offset_x", 1)
	_voicemail_label.add_theme_constant_override("shadow_offset_y", 1)
	_voicemail_label.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.9))
	_voicemail_label.add_theme_constant_override("outline_size", 2)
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
	_skip_button.text = "ESC to skip"
	_skip_button.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_skip_button.add_theme_font_size_override("font_size", 11)
	_skip_button.add_theme_color_override("font_color", Color(0.6, 0.6, 0.6, 0.5))
	_skip_button.modulate.a = 0.0
	_canvas.add_child(_skip_button)


func _show_skip_hint() -> void:
	var t := create_tween()
	t.tween_property(_skip_button, "modulate:a", 1.0, 0.8)
	t.tween_interval(3.0)
	t.tween_property(_skip_button, "modulate:a", 0.0, 1.0)


func _set_subtitle(text: String, duration: float) -> void:
	_subtitle_label.text = text
	_subtitle_label.modulate.a = 0.0
	var t := create_tween()
	t.tween_property(_subtitle_label, "modulate:a", 1.0, 0.25)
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


func _load_audio_assets() -> void:
	if ResourceLoader.exists("res://assets/audio/amb_car_street.tres"):
		_car_street_stream = load("res://assets/audio/amb_car_street.tres")
	if ResourceLoader.exists("res://assets/audio/ui/scratch_001.wav"):
		_radio_scratch = load("res://assets/audio/ui/scratch_001.wav")
	if ResourceLoader.exists("res://assets/audio/ui/switch_001.wav"):
		_door_click = load("res://assets/audio/ui/switch_001.wav")
