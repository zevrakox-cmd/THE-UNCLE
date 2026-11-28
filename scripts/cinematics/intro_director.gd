extends Node3D

## IntroDirector — Prologue & Arrival Sequence (Scene 1: Car Arrival)
##
## CINEMATIC FLOW:
##   Beat 1: The Drive — the SUV comes out of the forest road at night (auto-drive, ~40 s, procedural jungle road), the radio reports
##           two missing residents; at the colony entrance the player is handed the wheel (W/S accelerate/brake, A/D steer; an
##           autopilot takes over if nothing is pressed for a few seconds) and drives down the colony road to the driveway.
##           Arham: "That's comforting." (Subtitles + audio bed, VOICE PENDING).
##   Beat 2: Driveway Arrival — SUV navigates turn into Briar Lane driveway, smoothly decelerates,
##           engine shuts off. Dashboard clock reads: 08:45 PM.
##   Beat 3: Driver Door & Exit — Latch clicks, driver door swings open, camera glides out onto driveway,
##           title card displays, seamless transition to res://scenes/environment/house.tscn.

const I18N := preload("res://scripts/systems/i18n.gd")
const AudioMix := preload("res://scripts/audio/audio_mix.gd")
const HOUSE_SCENE_PATH := "res://scenes/environment/house.tscn"

# --- Audio resources ---------------------------------------------------------
var _car_street_stream: AudioStream = null
var _car_engine_outside_stream: AudioStream = null
var _radio_scratch: AudioStreamWAV = null
var _door_click: AudioStream = null
var _door_close: AudioStream = null
var _wiper_swish: AudioStream = null
var _audio_wiper: AudioStreamPlayer = null
var _prev_wiper_phase: float = 0.0
var _prev_wipers_on: bool = false

# --- Scene node references ---------------------------------------------------
## Embedded mode: the cinematic runs INSIDE house.tscn (see intro_launcher.gd) instead of as a separate scene, so the
## colony model is loaded once and there is no scene change / loading screen. The scene then only holds the road, the car
## and the cabin camera; when it finishes it emits `finished` and fades its overlay out instead of calling change_scene.
@export var embedded: bool = false
## The new opening: the car waits at the petrol station pump (engine off) while the player is on foot; StationOpening
## calls begin_drive() once Arham sits in. Set by IntroLauncher before the intro enters the tree.
var station_mode: bool = false
var station_frame: Transform3D = Transform3D.IDENTITY   # global frame of the station pack (x = along the road, z = toward it)
var _prefix_m: float = 0.0                               # route metres from the pump bay to the road
signal drive_started
## The opening (Chilla's Art style): a black card with the date and place, then first person in the car on the dark
## forest road, Arham's thoughts, the station's lights through the trees, the turn in, the stop at the pump.
signal arrived
var station_arrival: bool = true
var _arr: PackedVector3Array = PackedVector3Array()   # path-local polyline, 1 m steps
var _arr_s: float = 0.0
var _arr_turn_s: float = 0.0                           # where the road part ends and the turn into the forecourt begins
var _arr_speed: float = 7.5
var _title_label: Label = null
signal finished
## [Enter House stutter] _ready builds over several frames; this fires when it is done and the opening has started
signal built
const Slice := preload("res://scripts/systems/load_slice.gd")
@onready var world_env: WorldEnvironment = get_node_or_null("WorldEnvironment")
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
var _audio_engine_exterior: AudioStreamPlayer3D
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
	BEAT0_ARRIVAL,
	BEAT0_STATION,
	BEAT1_DRIVE,
	BEAT2_PARK,
	BEAT3_EXIT,
	BEAT4_CARD,
	FINISHED
}

var _current_state: State = State.IDLE
var _state_time: float = 0.0
var _skipped: bool = false
var _wheel_rot: float = 0.0


func _ready() -> void:
	add_to_group("drive_pause_owner")
	# [20 Nov] the player's frame-rate cap (Settings: 30 / 60 / max) is respected here too; it used to force 60
	Engine.max_fps = int((load("res://scripts/systems/graphics_settings.gd") as GDScript).call("fps_cap"))
	# the fog is opaque by ~95-140 m (x view_scale per tier); the default 4000 m drew the whole colony
	var vs := float((load("res://scripts/systems/graphics_settings.gd") as GDScript).call("view_scale"))
	car_camera.far = 260.0 * vs
	# low beams: dipped 4 degrees onto the road (they pointed level, so the road ahead stayed dark), longer and stronger,
	# with a softer falloff so the wet asphalt catches them out to ~40 m
	if car_headlights != null:
		for hl in car_headlights.get_children():
			if hl is SpotLight3D and not hl.has_meta("beam_tuned"):
				var sl := hl as SpotLight3D
				sl.set_meta("beam_tuned", true)
				sl.rotate_object_local(Vector3.RIGHT, deg_to_rad(-4.0))
				# Compatibility lights in sRGB: the same energy reads much weaker there
				sl.light_energy = 7.5 if RenderingServer.get_current_rendering_method() == "forward_plus" else 18.0
				sl.spot_range = 62.0
				sl.spot_attenuation = 0.85
				sl.spot_angle = 38.0
				sl.light_specular = 1.0   # the wet road's gloss shows the beams
	# [Enter House stutter] the route, the forest road and the UI took ~0.5 s in one frame: they are built over several
	# frames now (load_slice.gd budget) under the loading screen, which waits for group "load_pending". Nothing runs
	# until then; the opening below starts exactly as before once everything is built ("built" is emitted after it).
	add_to_group("load_pending")
	var was := [is_processing(), is_physics_processing(), is_processing_unhandled_input()]
	set_process(false)
	set_physics_process(false)
	set_process_unhandled_input(false)
	var tree := get_tree()
	Slice.due()
	# [P0-01] each of these is a step of its own when the frame's budget is spent (same order; nothing runs until built)
	var t := Time.get_ticks_usec()
	_build_ui()
	t = Slice.lap("intro UI", t)
	await Slice.step(tree)
	t = Time.get_ticks_usec()
	_load_audio_assets()
	_setup_audio_players()
	t = Slice.lap("intro audio", t)
	await Slice.step(tree)
	t = Time.get_ticks_usec()
	_find_suv_rig_nodes()
	t = Slice.lap("intro SUV rig", t)
	await Slice.step(tree)
	t = Time.get_ticks_usec()
	_extend_route_with_forest_road()
	Slice.lap("intro forest road", t)
	await Slice.step(tree)
	_smooth_road_curve()
	await Slice.step(tree)
	_align_parking_endpoint()
	await Slice.step(tree)
	await _build_route()
	if not is_inside_tree():
		return
	set_process(was[0])
	set_physics_process(was[1])
	set_process_unhandled_input(was[2])
	path_follow.loop = false
	_open()
	remove_from_group("load_pending")
	built.emit()


## The opening itself, once the scene is built (the end of _ready before it was staged).
func _open() -> void:
	if station_mode:
		if station_arrival and _arr.size() > 4:
			_start_arrival()
			return
		# the car waits at the pump; the player is on foot (StationOpening). No black, no car camera yet.
		_black_overlay.color = Color(0, 0, 0, 0.0)
		_current_state = State.BEAT0_STATION
		return
	_black_overlay.color = Color(0, 0, 0, 1.0)
	car_camera.make_current()

	_start_beat_1()


# ---- the opening: title card + the drive in to the station -------------------------------------------------------
func _start_arrival() -> void:
	_current_state = State.BEAT0_ARRIVAL
	_state_time = 0.0
	_cabin = true
	Engine.set_meta("storm_in_car", true)   # [21 Nov, seen via the Godot MCP] the near rain ring drew fat streaks inside the car on the drive in (only the drive out set this)
	_black_overlay.color = Color(0, 0, 0, 1.0)
	_arr_s = 0.0
	_arr_speed = 7.5
	_pos = _arr[0]
	_fwd = (_arr[3] - _arr[0])
	_fwd.y = 0.0
	_fwd = _fwd.normalized()
	_apply_pose()
	car_camera.fov = 72.0
	_update_cabin_camera(0.0)
	car_camera.make_current()
	_start_engine_audio()
	# [priority 18 Nov, task 1] the loading screen already covers the scene switch: reveal the road from here instead of
	# holding a fully black frame through the title card's typing (the "black screen at the start" report). The title
	# still types over the picture and the night look is untouched; the old fade under the second line is now a no-op.
	create_tween().tween_property(_black_overlay, "color:a", 0.0, 0.9)
	_title_card()


func _title_card() -> void:
	# white text, bottom left, typed out (the Chilla's Art way); the road fades in under the second line
	_title_label = Label.new()
	_title_label.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	_title_label.offset_left = 48.0
	_title_label.offset_top = -150.0
	_title_label.offset_right = 900.0
	_title_label.offset_bottom = -60.0
	if _is_touch():
		# [21 Nov emulator test] bottom-left is where the touch steering sits: the date / place card covered < >
		_title_label.set_anchors_preset(Control.PRESET_TOP_LEFT)
		_title_label.offset_left = 48.0
		_title_label.offset_top = 36.0
		_title_label.offset_right = 900.0
		_title_label.offset_bottom = 126.0
	_title_label.add_theme_font_size_override("font_size", 22)
	_title_label.add_theme_color_override("font_color", Color(0.92, 0.9, 0.86))
	_title_label.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.9))
	_title_label.add_theme_constant_override("outline_size", 4)
	var ui_root := _black_overlay.get_parent()
	ui_root.add_child(_title_label)
	var lines := [I18N.t("13 November.  8:14 PM"), I18N.t("The forest road to Gulgasht Colony.")]
	var shown := ""
	await get_tree().create_timer(1.2, false).timeout
	for li in lines.size():
		var full: String = lines[li]
		for c in full.length():
			if not is_instance_valid(_title_label):
				return
			_title_label.text = shown + full.substr(0, c + 1)
			await get_tree().create_timer(0.045, false).timeout
		shown += full + "\n"
		if li == 0:
			await get_tree().create_timer(0.9, false).timeout
			var f := create_tween()
			f.tween_property(_black_overlay, "color:a", 0.0, 3.0).set_trans(Tween.TRANS_SINE)
	await get_tree().create_timer(3.5, false).timeout
	if is_instance_valid(_title_label):
		var t := create_tween()
		t.tween_property(_title_label, "modulate:a", 0.0, 1.5)
		t.tween_callback(_title_label.queue_free)
	# Arham's thoughts on the way
	var thoughts := [
		[2.0, "aarav_arrive_1", "Ten years. Haven't seen Chachu since Abbu's funeral."],
		[5.5, "aarav_arrive_2", "Then out of nowhere he calls. 'Come stay the night, beta.'"],
		[5.5, "aarav_drive_start", "Fuel light's been blinking for ten kilometres. Please let that pump before the forest be open."],   # Hydrogen 16 Nov (replaces aarav_arrive_3)
	]
	for th in thoughts:
		await get_tree().create_timer(float(th[0]), false).timeout
		if _current_state != State.BEAT0_ARRIVAL:
			return
		var vp := I18N.voice_path("res://assets/audio/voice/%s.wav" % String(th[1]))
		var secs := 4.6
		if ResourceLoader.exists(vp):
			var vs := load(vp) as AudioStream
			if vs != null:
				_audio_voice.stream = vs
				_audio_voice.volume_db = 1.0
				_audio_voice.play()
				secs = vs.get_length() + 0.6
		_set_subtitle(I18N.speaker("Noor") + ": \"" + I18N.t(String(th[2])) + "\"", secs)
		_thought_t = secs
	await get_tree().create_timer(_thought_t, false).timeout
	_thoughts_done = true


# ---- the phone on the drive in (developer, 16 Nov): it buzzes; the player may pull over and read it --------------------
var _thoughts_done := false
var _thought_t := 4.6
var _phone_beat := 0      # 0 not yet, 1 buzzing (waiting for a stop), 2 read, 3 driven past
var _phone_stop_t := 0.0
var _phone_panel: PanelContainer = null
const AMMI_MESSAGE := "Ammi: Don't stop anywhere on the way, beta. Straight to Chachu's. Message me when you get in."


func _noor_line(stem: String, text: String, fallback_secs: float) -> float:
	var vp := I18N.voice_path("res://assets/audio/voice/%s.wav" % stem)
	var secs := fallback_secs
	if ResourceLoader.exists(vp):
		var vs := load(vp) as AudioStream
		if vs != null:
			_audio_voice.stream = vs
			_audio_voice.volume_db = 1.0
			_audio_voice.play()
			secs = vs.get_length() + 0.5
	_set_subtitle(I18N.speaker("Noor") + ": \"" + I18N.t(text) + "\"", secs)
	return secs


func _tick_phone_beat(dt: float) -> void:
	var road_end := _arr_turn_s - 12.0
	if _phone_beat == 0:
		if (_thoughts_done or _arr_s > road_end - 110.0) and _arr_s < road_end - 40.0:
			_phone_beat = 1
			_phone_stop_t = 0.0
			if ResourceLoader.exists("res://assets/audio/phone/notify_vibrate.ogg"):
				_audio_sfx.stream = load("res://assets/audio/phone/notify_vibrate.ogg")
				_audio_sfx.volume_db = -4.0
				_audio_sfx.pitch_scale = 1.0
				_audio_sfx.play()
			get_tree().create_timer(0.9, false).timeout.connect(func() -> void:
				if _phone_beat == 1:
					_noor_line("aarav_phone_buzz_drive", "That's Ammi. Better not check it while driving... unless I pull over.", 3.6))
		return
	if _phone_beat != 1:
		return
	if _arr_speed < 0.35:
		_phone_stop_t += dt
		if _phone_stop_t > 0.7:
			_phone_beat = 2
			_show_phone_message()
	else:
		_phone_stop_t = 0.0
		if _arr_s > road_end:
			_phone_beat = 3
			_noor_line("aarav_phone_ignore", "I'll check it at Chachu's.", 2.0)


func _show_phone_message() -> void:
	if _phone_panel == null:
		_phone_panel = PanelContainer.new()
		var sb := StyleBoxFlat.new()
		sb.bg_color = Color(0.06, 0.07, 0.09, 0.94)
		sb.set_corner_radius_all(14)
		sb.set_content_margin_all(16)
		sb.border_color = Color(0.3, 0.32, 0.36)
		sb.set_border_width_all(1)
		_phone_panel.add_theme_stylebox_override("panel", sb)
		var l := Label.new()
		l.text = I18N.t(AMMI_MESSAGE)
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		l.custom_minimum_size = Vector2(minf(460.0, get_viewport().get_visible_rect().size.x - 48.0), 0)
		l.add_theme_font_size_override("font_size", 19)
		l.add_theme_color_override("font_color", Color(0.93, 0.93, 0.95))
		_phone_panel.add_child(l)
		_phone_panel.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
		_phone_panel.grow_horizontal = Control.GROW_DIRECTION_BOTH
		_phone_panel.grow_vertical = Control.GROW_DIRECTION_BEGIN
		_phone_panel.offset_bottom = -170.0
		_black_overlay.get_parent().add_child(_phone_panel)
	_phone_panel.modulate.a = 0.0
	var tw := create_tween()
	tw.tween_property(_phone_panel, "modulate:a", 1.0, 0.3)
	tw.tween_interval(1.2)
	tw.tween_callback(func() -> void:
		_noor_line("aarav_phone_stop_read", "'Don't stop on the way, beta.' Right. No stops. Just get there.", 4.6))
	tw.tween_interval(4.2)
	tw.tween_property(_phone_panel, "modulate:a", 0.0, 0.5)


func _start_engine_audio() -> void:
	if _car_street_stream and not _audio_ambience.playing:
		_audio_ambience.stream = _car_street_stream
		_audio_ambience.volume_db = AudioMix.db("sources.car.interior", -19.0)
		_audio_ambience.play()
	if _audio_engine_cabin != null and not _audio_engine_cabin.playing and ResourceLoader.exists(ENGINE_LOOP):
		var eng := (load(ENGINE_LOOP) as AudioStream).duplicate() as AudioStream
		if eng is AudioStreamOggVorbis:
			(eng as AudioStreamOggVorbis).loop = true
		_audio_engine_cabin.stream = eng
		_audio_engine_cabin.volume_db = _cabin_engine_db()
		_audio_engine_cabin.pitch_scale = 0.9
		_audio_engine_cabin.play()


var _arr_lat := 0.0   # free drive in: the car's offset from the lane centre (m, + = left)
var _arr_head := 0.0  # free drive in: the nose's angle off the road direction (rad, + = left)
var _steer_show := 0.0 # drive in: the steering wheel's shown angle (the real turn: bends + the player's steering)

func _update_arrival(delta: float) -> void:
	var dt := minf(delta, 0.05)
	var remain := float(_arr.size() - 1) - _arr_s
	# road speed, slower through the turn, a gentle stop at the pump
	var cap := 7.5 if _arr_s < _arr_turn_s - 22.0 else 4.5
	# braking curve, but a crawl to the very end (a pure v = sqrt(2 a d) never quite arrives)
	var want := minf(cap, maxf(sqrt(2.0 * 1.4 * remain), 0.45)) if remain > 0.04 else 0.0
	var steer_in := 0.0
	var on_road := _arr_s < _arr_turn_s - 22.0
	if _free_drive and _state_time > 2.5:
		# developer, 16 Nov: the player drives from the very start (no hint text). On the road: their throttle, brake
		# and steering within the lane; into the forecourt the car eases itself to the pump (the stop must be exact).
		var inp := _drive_vector()
		steer_in = inp.x
		if on_road:
			var road_cap := 12.0
			if inp.y < -0.05:
				want = road_cap
			elif inp.y > 0.05:
				want = 0.0
			else:
				want = move_toward(_arr_speed, 0.0, 1.2 * dt)   # coasting
			_arr_speed = move_toward(_arr_speed, want, (9.0 if want < _arr_speed else 3.2) * dt)
		else:
			_arr_speed = move_toward(_arr_speed, want, (2.6 if want < _arr_speed else 1.8) * dt)
	else:
		_arr_speed = move_toward(_arr_speed, want, (2.6 if want < _arr_speed else 1.8) * dt)
	_tick_phone_beat(dt)
	var prev := _pos
	var prev_fwd := _fwd
	# [21 Nov] developer: "the turn controller is trash". The wheel used to slide the car sideways across the lane on a
	# rail. Now it is a car: the wheel turns the front wheels (less lock at speed), the wheels turn the nose (bicycle
	# model), the nose carries the car across the lane at road speed. A mild lane assist straightens the nose when the
	# wheel is let go; the verge is a soft edge (the car rubs along it, scrubbing speed), never an invisible wall.
	var lat_max := 2.6 if on_road else lerpf(2.6, 0.0, clampf((_arr_s - (_arr_turn_s - 22.0)) / 14.0, 0.0, 1.0))
	var lock := lerpf(0.5, 0.16, clampf(_arr_speed / 12.0, 0.0, 1.0))
	_steer = move_toward(_steer, steer_in * lock, 2.4 * dt)          # front wheel angle, + = right
	_arr_head -= _arr_speed / WHEELBASE * tan(_steer) * dt          # nose angle off the road, + = left
	if absf(steer_in) < 0.05:
		_arr_head = move_toward(_arr_head, 0.0, 0.22 * dt)
	_arr_head = clampf(_arr_head, -0.55, 0.55)
	_arr_s = minf(_arr_s + _arr_speed * cos(_arr_head) * dt, float(_arr.size() - 1))
	_arr_lat += sin(_arr_head) * _arr_speed * dt
	if absf(_arr_lat) > lat_max:
		_arr_lat = signf(_arr_lat) * lat_max
		_arr_head = lerpf(_arr_head, 0.0, 1.0 - exp(-5.0 * dt))     # the verge turns the nose back along the road
		_arr_speed *= 1.0 - 0.8 * dt
	if not on_road:
		_arr_lat = move_toward(_arr_lat, 0.0, 1.2 * dt)
		_arr_head = move_toward(_arr_head, 0.0, 0.8 * dt)
	_fork_arrival()
	var i := int(_arr_s)
	var j := mini(i + 1, _arr.size() - 1)
	_pos = _arr[i].lerp(_arr[j], _arr_s - float(i))
	var ahead := _arr[mini(i + 3, _arr.size() - 1)] - _arr[maxi(i - 1, 0)]
	ahead.y = 0.0
	if ahead.length() > 0.05:
		var left := Vector3.UP.cross(ahead.normalized()).normalized()
		_pos += left * _arr_lat
		var head := ahead.normalized().rotated(Vector3.UP, _arr_head)
		_fwd = _fwd.slerp(head, 1.0 - exp(-12.0 * dt)).normalized()
	_speed = _arr_speed
	var moved := Vector3(_pos.x - prev.x, 0.0, _pos.z - prev.z).length()
	_yaw_rate = _signed_angle(prev_fwd, _fwd) / maxf(dt, 0.0001)
	# the wheel in the car shows the real turn (the bends plus the player's steering)
	_steer_show = lerpf(_steer_show, atan(_yaw_rate * WHEELBASE / maxf(_arr_speed, 1.0)), 1.0 - exp(-8.0 * dt))
	_wheel_rot += moved / 0.30
	for w2 in [_fl_wheel, _fr_wheel, _rl_wheel, _rr_wheel]:
		if w2:
			(w2 as Node3D).rotation.x = _wheel_rot
	if _audio_engine_cabin != null and _audio_engine_cabin.playing:
		_audio_engine_cabin.pitch_scale = lerpf(_audio_engine_cabin.pitch_scale, 0.62 + clampf(_arr_speed / MAX_SPEED, 0.0, 1.2) * 0.55, 1.0 - exp(-4.0 * dt))
	_apply_pose()
	if _forks != null:
		_forks.call("tick", _pos, dt)
	if float(_arr.size() - 1) - _arr_s < 0.05:
		_end_arrival()


func _end_arrival() -> void:
	if _current_state != State.BEAT0_ARRIVAL:
		return
	_current_state = State.BEAT0_STATION
	Engine.set_meta("storm_in_car", false)   # out of the car at the pump: the rain is round her again
	_speed = 0.0
	_steer = 0.0
	# the departure route starts exactly where the car stopped
	_pos = _route[0]
	_fwd = _route_dir(3.0)
	_apply_pose()
	_black_overlay.color.a = 0.0
	if is_instance_valid(_title_label):
		_title_label.queue_free()
	_set_subtitle(I18N.t("[ Engine off ]"), 1.6)
	var off := create_tween()
	if _audio_engine_cabin != null and _audio_engine_cabin.playing:
		off.tween_property(_audio_engine_cabin, "pitch_scale", 0.5, 0.8)
		off.parallel().tween_property(_audio_engine_cabin, "volume_db", -60.0, 0.8)
	off.parallel().tween_property(_audio_ambience, "volume_db", -60.0, 0.8)
	off.tween_callback(func() -> void:
		_audio_engine_cabin.stop()
		_audio_ambience.stop())
	arrived.emit()


const CABIN_FORWARD_PITCH := -0.06
const CABIN_DRIVE_FOV := 72.0


## Give the on-foot entry tween the same neutral driver view as the road camera.
func get_station_entry_camera_target() -> Dictionary:
	var eye := suv_model.get_node_or_null("DriverEye") as Node3D if suv_model != null else null
	var fwd := -car_root.global_basis.z
	fwd.y = 0.0
	fwd = fwd.normalized() if fwd.length() > 0.01 else Vector3.FORWARD
	var eye_pos := eye.global_position if eye != null else car_root.global_position + Vector3(0, 1.2, 0)
	var level := Basis.looking_at(fwd, Vector3.UP) * Basis(Vector3.RIGHT, CABIN_FORWARD_PITCH)
	return {"pose": Transform3D(level, eye_pos), "fov": CABIN_DRIVE_FOV}


## Arham is in the seat (StationOpening already glided the view in and shut the door): the car camera takes over at the
## driver's eyes on the same frame, the engine is running, the car pulls out.
func begin_drive(entry_camera: Camera3D = null) -> void:
	if _current_state != State.BEAT0_STATION:
		return
	_cabin = true
	if is_instance_valid(entry_camera):
		# Copy the exact last visible frame. Arrival free-look must not carry over the station stop.
		_cab_yaw = 0.0
		_cab_pitch = 0.0
		_cab_look_t = 0.0
		_cab_lean = 0.0
		car_camera.global_transform = entry_camera.global_transform
		car_camera.fov = entry_camera.fov
	else:
		_update_cabin_camera(0.0)
	car_camera.make_current()
	Engine.set_meta("storm_in_car", true)   # rain drumming on the roof, the wipers' world
	_start_beat_1(is_instance_valid(entry_camera))
	drive_started.emit()
	if _hint_label != null and not (OS.get_name() == "Android" or OS.get_name() == "iOS"):
		_hint_label.text = I18N.t("W / Up: faster      S / Down: slower")
		_hint_label.modulate.a = 0.0
		var ht := create_tween()
		ht.tween_interval(2.0)
		ht.tween_property(_hint_label, "modulate:a", 1.0, 0.5)
		ht.tween_interval(6.0)
		ht.tween_property(_hint_label, "modulate:a", 0.0, 1.0)


## The authored road is a hand-traced polyline with small zig-zags (measured: heading swung up to 244 deg/s and
## reversed direction several times). Resample it every metre and low-pass the XZ positions with a Gaussian
## (sigma ~5 m), fading the effect to zero over the last/first 12 m so the start and the driveway stop are unchanged.
const ROAD_SIGMA_M := 6.0
const ROAD_FADE_M := 12.0
const ROAD_END_FADE_M := 28.0   # the driveway turn is authored tight: smoothing it cut the corner across the lawn

func _smooth_road_curve() -> void:
	if path_follow == null or not (path_follow.get_parent() is Path3D):
		return
	var path := path_follow.get_parent() as Path3D
	var curve: Curve3D = path.curve
	if curve == null or curve.point_count < 3:
		return
	var length := curve.get_baked_length()
	var step := 1.0
	var n := int(length / step) + 1
	var pts: Array[Vector3] = []
	for i in n:
		pts.append(curve.sample_baked(minf(float(i) * step, length)))
	pts[n - 1] = curve.sample_baked(length)
	var half := int(ceil(ROAD_SIGMA_M * 2.5 / step))
	var sm: Array[Vector3] = []
	for i in n:
		var fade := clampf(minf(float(i) * step / ROAD_FADE_M, float(n - 1 - i) * step / ROAD_END_FADE_M), 0.0, 1.0)
		var acc := Vector3.ZERO
		var wsum := 0.0
		for j in range(-half, half + 1):
			var k := clampi(i + j, 0, n - 1)
			var w := exp(-0.5 * pow(float(j) * step / ROAD_SIGMA_M, 2.0))
			acc += pts[k] * w
			wsum += w
		sm.append(pts[i].lerp(acc / wsum, fade))
	var nc := Curve3D.new()
	nc.bake_interval = 0.25
	for i in n:
		var prev: Vector3 = sm[maxi(i - 1, 0)]
		var next: Vector3 = sm[mini(i + 1, n - 1)]
		var h := (next - prev) / 6.0
		nc.add_point(sm[i], -h, h)
	path.curve = nc


## The forest road the car arrives on: the authored polyline starts inside the colony (x -119), so a long approach is prepended. It comes
## north up the middle of the colony's west cross street (x -185..-165, centre -175; the forest road widens to meet it) from a forest road far to the south, then turns right onto the
## authored colony road. (Points are in the Path3D's local space, like the authored ones; the Gaussian smoothing below rounds the corners.)
const FOREST_APPROACH := [
	# ~750 m more forest before the old start (the developer: "make the road bigger"): long straights, slow S-bends -
	# the petrol station sits at the first point, so it moves out with it
	Vector3(-160, 0.22, 1360), Vector3(-161, 0.22, 1310), Vector3(-165, 0.22, 1255), Vector3(-175, 0.22, 1195),
	Vector3(-190, 0.22, 1135), Vector3(-202, 0.22, 1070), Vector3(-205, 0.22, 1005), Vector3(-196, 0.22, 940),
	Vector3(-180, 0.22, 880), Vector3(-164, 0.22, 820), Vector3(-154, 0.22, 760), Vector3(-152, 0.22, 700),
	Vector3(-159, 0.22, 645),
	Vector3(-168, 0.22, 600), Vector3(-174, 0.22, 560), Vector3(-184, 0.22, 515), Vector3(-193, 0.22, 465),
	Vector3(-197, 0.22, 410), Vector3(-192, 0.22, 355), Vector3(-183, 0.22, 300), Vector3(-177, 0.22, 245),
	Vector3(-175.5, 0.22, 190), Vector3(-175, 0.22, 140), Vector3(-175, 0.22, 100), Vector3(-175, 0.22, 74),
	Vector3(-174.5, 0.22, 58), Vector3(-172.5, 0.22, 48), Vector3(-167, 0.22, 41.5), Vector3(-157, 0.22, 39.3),
	Vector3(-141, 0.22, 38.85),
]


func _extend_route_with_forest_road() -> void:
	var path := path_follow.get_parent() as Path3D
	if path == null or path.curve == null or path.curve.point_count < 3:
		return
	var old: Curve3D = path.curve
	var nc := Curve3D.new()
	if station_mode:
		for v in _station_prefix(path):
			nc.add_point(v)
	for v in FOREST_APPROACH:
		nc.add_point(v)
	for i in old.point_count:
		nc.add_point(old.get_point_position(i))
	path.curve = nc


## The petrol station stands on the left of the forest road (Pakistan drives on the left), 30 m before the road start,
## its forecourt 1 m off the asphalt. Pack frame: +X along the road, +Z toward it. The car waits at the first pump island
## facing the road and pulls out on a smooth curve (sampled cubic) that joins the lane 12 m before the road start.
const STATION_BACK_M := 30.0
const ARRIVAL_ROAD_M := 400.0   # forest road driven before the station (jungle_road LEAD_M must cover it)
const STATION_EDGE := Vector3(4.0, 0.0, 19.0)    # pack: the forecourt's front edge
const STATION_BAY := Vector3(-3.8, 0.0, 3.9)     # pack: beside pump island 1, nose toward the shop (pack -Z)
const STATION_Y := 0.2

func _station_prefix(path: Path3D) -> PackedVector3Array:
	var p0: Vector3 = FOREST_APPROACH[0]
	var h: Vector3 = (FOREST_APPROACH[1] as Vector3) - p0
	h.y = 0.0
	h = h.normalized()
	var right := h.cross(Vector3.UP).normalized()
	var left := -right
	var road_half := 4.4
	var origin := p0 - h * STATION_BACK_M + left * (road_half + 1.0) - h * STATION_EDGE.x - right * STATION_EDGE.z
	origin.y = STATION_Y
	var local := Transform3D(Basis(h, Vector3.UP, right), origin)
	station_frame = path.global_transform * local
	var y := p0.y
	var lp := func(v: Vector3) -> Vector3:
		var q: Vector3 = local * v
		q.y = y
		return q
	# DEPARTURE: from the bay straight on toward the shop, a U-turn round the forecourt (radius 4 m, clear of the
	# pillars and the islands), back up the lane between the islands, a smooth left onto the road.
	var out := PackedVector3Array()
	var bay: Vector3 = lp.call(STATION_BAY)
	out.append(bay)
	out.append(lp.call(Vector3(-3.8, 0.0, -0.5)))
	out.append(lp.call(Vector3(-3.8, 0.0, -3.0)))
	var cen := Vector3(0.2, 0.0, -3.0)
	for i in range(1, 16):
		var th := PI + PI * float(i) / 16.0
		out.append(lp.call(cen + Vector3(cos(th), 0.0, sin(th)) * 4.0))
	out.append(lp.call(Vector3(4.2, 0.0, -3.0)))
	out.append(lp.call(Vector3(4.2, 0.0, 4.0)))
	var a: Vector3 = lp.call(Vector3(4.2, 0.0, 12.0))
	var j := p0 - h * 12.0
	var c1 := a + right * 8.0
	var c2 := j - h * 10.0
	for i in 24:
		var t := float(i) / 24.0
		var u := 1.0 - t
		out.append(a * u * u * u + c1 * 3.0 * u * u * t + c2 * 3.0 * u * t * t + j * t * t * t)
	out.append(p0 - h * 5.0)
	# ARRIVAL (played before the departure): 140 m of forest road behind the station, a left turn into the
	# forecourt beside island 1, a straight run to the bay.
	var t_in: Vector3 = lp.call(Vector3(-3.8, 0.0, 14.0))
	var along := (t_in - p0).dot(h)
	var a_pt := p0 + h * (along - 16.0)
	a_pt.y = y
	var start := p0 + h * (along - ARRIVAL_ROAD_M)
	start.y = y
	var poly := PackedVector3Array()
	var n_road := int((a_pt - start).length())
	for i in n_road:
		poly.append(start.lerp(a_pt, float(i) / float(n_road)))
	_arr_turn_s = float(poly.size())
	var d1 := a_pt + h * 10.0
	var d2 := t_in + right * 8.0
	for i in 22:
		var t2 := float(i) / 22.0
		var u2 := 1.0 - t2
		poly.append(a_pt * u2 * u2 * u2 + d1 * 3.0 * u2 * u2 * t2 + d2 * 3.0 * u2 * t2 * t2 + t_in * t2 * t2 * t2)
	poly.append(t_in)
	poly.append(lp.call(Vector3(-3.8, 0.0, 8.0)))
	poly.append(bay)
	_arr = _resample(poly, 1.0)
	return out


func _resample(poly: PackedVector3Array, step: float) -> PackedVector3Array:
	var res := PackedVector3Array()
	if poly.size() < 2:
		return poly
	res.append(poly[0])
	var carry := 0.0
	for i in range(1, poly.size()):
		var a := poly[i - 1]
		var b := poly[i]
		var seg := a.distance_to(b)
		var d := step - carry
		while d <= seg:
			res.append(a.lerp(b, d / seg))
			d += step
		carry = seg - (d - step)
	if res[res.size() - 1].distance_to(poly[poly.size() - 1]) > 0.05:
		res.append(poly[poly.size() - 1])
	return res


func _align_parking_endpoint() -> void:
	if not embedded: return
	var parked := get_parent().get_node_or_null("CarModel") as Node3D
	var path := path_follow.get_parent() as Path3D
	if parked == null or path == null or path.curve.point_count < 8: return
	var curve := path.curve
	var last := curve.point_count-1
	var tangent := (curve.get_point_position(last)-curve.get_point_position(last-1)).normalized()
	# Solve the follow transform from the real parked model, retaining the
	# authored car/cabin offsets rather than matching only the path marker.
	var target := path.global_transform.affine_inverse()*parked.global_transform*(car_root.transform*suv_model.transform).affine_inverse()
	var travel := -target.basis.z.normalized()
	travel.y = 0.0
	travel = travel.normalized()
	if travel.dot(tangent) < 0.0:
		travel = -travel
	# [Enter House stutter] off the path while it is edited: each of the 18 point edits re-baked the ~2 km curve for the
	# PathFollow3D (~50 ms in all); re-attached once, the same curve
	path.curve = null
	for offset in 6:
		var index := last-offset
		curve.set_point_position(index,target.origin-travel*float(offset)*.85)
		curve.set_point_in(index,-travel*.85/3.0)
		curve.set_point_out(index,travel*.85/3.0)
	path.curve = curve
	_end_pos = target.origin
	_end_fwd = travel
	_has_end_pose = true


func _find_suv_rig_nodes() -> void:
	if suv_model:
		_fl_wheel = suv_model.get_node_or_null("FLWheel") as Node3D
		_fr_wheel = suv_model.get_node_or_null("FRWheel") as Node3D
		_rl_wheel = suv_model.get_node_or_null("RLWheel") as Node3D
		_rr_wheel = suv_model.get_node_or_null("RRWheel") as Node3D
		_steering_wheel = suv_model.get_node_or_null("SteeringWheel") as Node3D
		_ldoor = suv_model.get_node_or_null("LDoor") as Node3D


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel") and can_pause_drive():
		Game.toggle_pause_overlay()
		get_viewport().set_input_as_handled()
		return
	if (_current_state == State.BEAT1_DRIVE or _current_state == State.BEAT2_PARK or _current_state == State.BEAT0_ARRIVAL) and not _skipped:
		# Godot dispatches touch-to-mouse before the raw touch reaches the wheel/pedals.
		if event is InputEventMouseMotion and _cabin and event.device != InputEvent.DEVICE_ID_EMULATION:
			var mm := event as InputEventMouseMotion
			_cab_yaw = clampf(_cab_yaw + mm.relative.x * 0.003, -1.3, 1.3)
			_cab_pitch = clampf(_cab_pitch - mm.relative.y * 0.003, -0.45, 0.35)
			_cab_look_t = 0.0
		elif event is InputEventKey and (event as InputEventKey).pressed and not (event as InputEventKey).echo and (event as InputEventKey).keycode == KEY_C:
			_cabin = not _cabin
			car_camera.position = Vector3(0, 2.4, 6.6)
			car_camera.rotation = Vector3(-0.15, 0, 0)
			car_camera.fov = 72.0 if _cabin else 68.0
	if _current_state == State.BEAT0_ARRIVAL and not _skipped:
		var skip := event.is_action_pressed("ui_cancel") or (_touch_layer == null and event is InputEventScreenTouch and (event as InputEventScreenTouch).pressed and _state_time > 1.0)
		if skip:
			_arr_s = float(_arr.size() - 1)
			_arr_speed = 0.0
			_end_arrival()
			get_viewport().set_input_as_handled()
			return
	# on foot at the petrol station nothing is skipped (a tap there is the joystick / a button, not "skip the intro")
	if _current_state != State.FINISHED and _current_state != State.BEAT0_STATION and _current_state != State.IDLE and not _skipped:
		if event.is_action_pressed("ui_cancel"):
			_skip_to_night_card()
			get_viewport().set_input_as_handled()
		elif _touch_layer == null and event is InputEventScreenTouch and event.pressed:   # touch driving: a tap is a pedal, not "skip"
			_skip_to_night_card()
			get_viewport().set_input_as_handled()


func _process(delta: float) -> void:
	_state_time += delta
	_update_wiper_audio()
	if _touch_layer != null:
		_touch_layer.visible = _current_state == State.BEAT0_ARRIVAL or _current_state == State.BEAT1_DRIVE
		if _drive_hud != null:
			_drive_hud.set("steer_enabled", _current_state == State.BEAT0_ARRIVAL or _drive == Drive.MANUAL or _drive == Drive.FORECOURT)
		if is_instance_valid(_drive_pause):
			_drive_pause.visible = can_pause_drive()
	if _current_state == State.BEAT0_ARRIVAL:
		_update_arrival(delta)
		_update_cabin_camera(delta)
	if _current_state == State.BEAT1_DRIVE and not _route.is_empty() and _drive != Drive.FORECOURT:
		if _station_handoff_pending:
			_station_handoff_pending = false   # present the joined physics pose once
		else:
			_update_drive(delta)
	if _current_state == State.BEAT3_EXIT and not _gliding:
		car_camera.look_at(car_root.global_position + Vector3(0, 1.0, 0))
	if (_current_state == State.BEAT1_DRIVE or _current_state == State.BEAT2_PARK) and _cabin:
		_update_cabin_camera(delta)
	elif _current_state == State.BEAT1_DRIVE or _current_state == State.BEAT2_PARK:
		# Subtle engine vibration on camera
		var shake := 0.0 if A11y.reduce_motion_strength > 0.5 else 1.0
		var vib := clampf(absf(_speed) / 12.0, 0.0, 1.0)
		car_camera.position.y = 2.4 + sin(_state_time * 18.0) * 0.001 * shake * vib
		car_camera.position.x = 0.0 + cos(_state_time * 12.0) * 0.0008 * shake * vib
		car_camera.rotation.z = lerpf(car_camera.rotation.z, clampf(-_yaw_rate * 0.025, -0.05, 0.05) * shake, 1.0 - exp(-4.0 * delta))


func _physics_process(delta: float) -> void:
	# Queries against the moving bumper, not rendering or Android touch events.
	if _current_state == State.BEAT1_DRIVE and _drive == Drive.FORECOURT and not _route.is_empty():
		_update_drive(delta)


func _cabin_engine_db() -> float:
	return AudioMix.db("sources.car.cabin_engine", -9.0) if _cabin else AudioMix.db("sources.car.cabin_engine", -9.0) - 10.0


## First person in the driver's seat: eyes at the car's DriverEye marker, looking down the road; the head leans into
## corners and turns a little into the bend, engine buzz and road bumps, free look with the mouse (eases back).
func _update_cabin_camera(delta: float) -> void:
	if suv_model == null or car_camera == null:
		return
	var eye_node := suv_model.get_node_or_null("DriverEye") as Node3D
	if eye_node == null:
		return
	var calm := A11y.reduce_motion_strength > 0.5
	var fwd := -car_root.global_basis.z
	fwd.y = 0.0
	fwd = fwd.normalized() if fwd.length() > 0.01 else Vector3.FORWARD
	_cab_look_t += delta
	if _cab_look_t > 1.6:   # no mouse input for a while: the eyes drift back to the road
		_cab_yaw = lerpf(_cab_yaw, 0.0, 1.0 - exp(-1.6 * delta))
		_cab_pitch = lerpf(_cab_pitch, 0.0, 1.0 - exp(-1.6 * delta))
	_cab_lean = lerpf(_cab_lean, clampf(-_yaw_rate * 0.05, -0.07, 0.07), 1.0 - exp(-3.0 * delta))
	var into_turn := clampf(_steer * 0.45, -0.18, 0.18)
	var v := clampf(absf(_speed) / 12.0, 0.0, 1.0)
	var buzz := 0.0 if calm else 1.0
	var bump := Vector3(sin(_state_time * 31.0) * 0.0012, sin(_state_time * 23.0) * 0.0018 + sin(_state_time * 3.1) * 0.004 * v, 0.0) * buzz * (0.3 + v)
	var b := Basis.looking_at(fwd, Vector3.UP)
	b = b * Basis(Vector3.UP, -_cab_yaw - into_turn) * Basis(Vector3.RIGHT, CABIN_FORWARD_PITCH + _cab_pitch) * Basis(Vector3.BACK, _cab_lean * (0.0 if calm else 1.0))
	if _dash_look > 0.001:   # glance at the dashboard clock
		var ck := suv_model.get_node_or_null("DashClock") as Node3D
		if ck != null:
			var to := ck.global_position - eye_node.global_position
			if to.length() > 0.05:
				var qa := b.get_rotation_quaternion()
				var qb := Basis.looking_at(to.normalized(), Vector3.UP).get_rotation_quaternion()
				b = Basis(qa.slerp(qb, _dash_look * 0.85))
	car_camera.global_transform = Transform3D(b, eye_node.global_position + b * bump)


func _is_curve_valid() -> bool:
	if path_follow != null and path_follow.get_parent() is Path3D:
		var curve: Curve3D = (path_follow.get_parent() as Path3D).curve
		return curve != null and curve.get_baked_length() > 0.1
	return false


# =============================================================================
# BEAT 1: THE DRIVE (forest road -> colony road, radio missing-persons bulletin, player at the wheel)
# =============================================================================
enum Drive { AUTO, MANUAL, PARKING, DONE, FORECOURT }
const JungleRoadScript := preload("res://scripts/cinematics/jungle_road.gd")
const RoadForksScript := preload("res://scripts/cinematics/road_forks.gd")
const AUTO_SPEED := 14.0            # m/s (~50 km/h) cruising the forest road - what people drive on roads like this
const FOREST_BOOST := 19.5          # m/s (~70 km/h) holding forward (W / up) on the forest road
const FOREST_SLOW := 7.0            # m/s holding back (S / down)
const BEND_SPEED := 9.0             # m/s through the tightest bends (slows itself before them)
const MAX_SPEED := 11.0             # m/s the player can reach on the colony road
const SLOW_ZONE_M := 45.0           # last stretch before the driveway: speed capped
const WHEELBASE := 3.0
const JUNGLE_END_Z := 94.0          # the colony's own road geometry starts north of this (local z)
const HANDOVER_BEFORE_M := 26.0     # the wheel is handed over this far before the colony
const PARK_BEFORE_END_M := 18.0     # from here the car brakes itself into the parking pose
const IDLE_AUTOPILOT_S := 4.5       # no input for this long -> autopilot until the player touches the controls
const LATERAL_LIMIT_M := 5.2
const STATION_VEHICLE_GATE_BIT := 1 << 23   # must match station_opening.gd
const STATION_HULL := Vector3(1.85, 1.0, 4.5)   # parked vehicle width/length with clearance below the bumper
const STATION_HULL_CENTER := Vector3(0.0, 0.95, 0.0)
const STATION_TOP_SPEED := 3.5   # ~13 km/h; full low-speed steering lock in the lot
const STATION_REVERSE_SPEED := 1.8
const STATION_STEER_LOCK := 0.55
const STATION_EXIT_CENTER_NEAR_M := 2.8
const STATION_EXIT_HEADING_MAX := 0.40
const STATION_EXIT_PROGRESS_M := 6.0
var _station_handoff_pending := false
var _station_forward_seen := false
var _station_pedals_ready := false
var _station_stop_needs_release := false
var _station_box: BoxShape3D = null
var _station_query: PhysicsShapeQueryParameters3D = null

var _route: PackedVector3Array = PackedVector3Array()
var _route_len: float = 0.0
var _jungle_len: float = 0.0
var _drive: Drive = Drive.AUTO
## PC (developer, 16 Nov): you drive from the moment the car leaves the forecourt - no autopilot, no hint text - and in
## the colony there is no route wall: real collisions, and you stop where you like near the house and get out with E.
## Phones (no wheel on a touch screen) and the test harness keep the self-driving car.
var _free_drive: bool = false
var _free_excl: Array[RID] = []
var _car_box: BoxShape3D = null
var _stuck_t := 0.0
var _s: float = 0.0
var _speed: float = 0.0
var _pos: Vector3 = Vector3.ZERO
var _fwd: Vector3 = Vector3(1, 0, 0)
var _steer: float = 0.0
var _yaw_rate: float = 0.0
var _idle_t: float = 0.0
var _park_t: float = 0.0
var _park_dur: float = 4.0
var _park_from_pos: Vector3 = Vector3.ZERO
var _park_from_fwd: Vector3 = Vector3(1, 0, 0)
var _park_from_speed: float = 0.0
var _end_pos: Vector3 = Vector3.ZERO
var _end_fwd: Vector3 = Vector3(1, 0, 0)
var _has_end_pose: bool = false
var _hint_label: Label = null
var _jungle: Node3D = null
## [20 Nov] the braided forest roads (scripts/cinematics/road_forks.gd): one fork on the drive to the pump, one on the
## drive to the colony; every road arrives at the same place, every side road has its own scare
var _forks: Node3D = null
var _arr_fork := {}
var _dep_fork := {}
# first-person cabin view (default): the camera sits at the driver's eyes inside the car; C toggles the chase view
var _cabin: bool = true
var _cab_yaw: float = 0.0
var _cab_pitch: float = 0.0
var _cab_look_t: float = 0.0
var _cab_lean: float = 0.0
var _dash_look: float = 0.0
var _audio_engine_cabin: AudioStreamPlayer = null
const ENGINE_LOOP := "res://assets/audio/real/horror/car_idle_loop.ogg"   # GGBot, CC0


## Dense (1 m) arc-length samples of the final curve, the forest around the first part of it, and the starting pose.
func _build_route() -> void:
	var path := path_follow.get_parent() as Path3D
	if path == null or path.curve == null:
		return
	var curve := path.curve
	_route_len = curve.get_baked_length()
	var n := int(_route_len) + 1
	_route = PackedVector3Array()
	for i in n:
		_route.append(curve.sample_baked(float(i)))
	_route.append(curve.sample_baked(_route_len))
	_route_len = float(_route.size() - 1)
	_jungle_len = _route_len
	for i in _route.size():
		if _route[i].z < JUNGLE_END_Z:
			_jungle_len = float(i)
			break
	if not _has_end_pose:
		_end_pos = _route[_route.size() - 1]
		_end_fwd = _route_dir(_route_len - 2.0)
	_jungle = JungleRoadScript.new()
	_jungle.name = "JungleRoad"
	path.add_child(_jungle)
	var road_route := _route
	var road_len := _jungle_len
	if station_mode:
		# the first metres are the forecourt: the forest road itself starts where the pull-out curve meets it
		var p0: Vector3 = FOREST_APPROACH[0]
		var k := 0
		var best := INF
		for i in mini(_route.size(), 120):
			var d := Vector2(_route[i].x - p0.x, _route[i].z - p0.z).length()
			if d < best:
				best = d
				k = i
		_prefix_m = float(k)
		road_route = _route.slice(k)
		road_len = _jungle_len - float(k)
		var lc := path.global_transform.affine_inverse() * station_frame
		_jungle.set("clear_zones", [[lc * Vector3(5.0, 0.0, -5.0), 24.0]])   # the forest comes right up behind the shop (42 m left a bare void)
	_plan_forks(path)
	await Slice.step(get_tree())
	await _jungle.call("build", road_route, road_len)
	if not is_inside_tree():
		return
	if _forks != null:
		path.add_child(_forks)
		_forks.call("setup", self, path)
		if not _arr_fork.is_empty():
			_forks.call("add", "arr", _arr_fork, "figure_in_road", "handprint")
		if not _dep_fork.is_empty():
			_forks.call("add", "dep", _dep_fork, "same_man", "thud")
	# starting pose: first sample, already rolling
	_s = 0.0
	_pos = _route[0]
	_fwd = _route_dir(3.0)
	_speed = 0.0 if station_mode else AUTO_SPEED
	_drive = Drive.AUTO
	# phones drive too now (touch pedals and steering, _build_touch_drive): no autopilot anywhere in normal play
	_free_drive = station_mode and OS.get_cmdline_user_args().is_empty()
	if _free_drive:
		_drive = Drive.FORECOURT
		_station_pedals_ready = false
		_station_stop_needs_release = false
	_apply_pose()
	if _free_drive and _is_touch():
		_build_touch_drive()


## Touch driving (developer: the player drives from the start, phones too): steer left / right on the left thumb,
## brake / gas on the right thumb, GET OUT when stopped by the house. TouchScreenButtons press the same input actions as
## the keyboard (ui_left / ui_right / ui_down / ui_up / interact), so the driving code is shared. Multi-touch works.
var _touch_layer: CanvasLayer = null
var _touch_out: TouchScreenButton = null
var _drive_hud: Control = null
var _drive_pause: Control
const DRIVE_ACTIONS := [&"ui_left", &"ui_right", &"ui_up", &"ui_down"]
var _held_on_resume: Array[StringName] = []

static func _is_touch() -> bool:
	return OS.get_name() == "Android" or OS.get_name() == "iOS" or DisplayServer.is_touchscreen_available() and OS.has_feature("mobile")


func _touch_disc(r: int, col: Color) -> Texture2D:
	var img := Image.create(r * 2, r * 2, false, Image.FORMAT_RGBA8)
	for y in r * 2:
		for x in r * 2:
			var d := Vector2(x - r + 0.5, y - r + 0.5).length()
			var a := 0.0
			if d < r - 1.0:
				a = col.a
			elif d < r:
				a = col.a * (r - d)
			if d > r - 5.0 and d < r:
				# [21 Nov emulator test] the rim took the dark fill colour and vanished on the night road: bone, like the HUD
				img.set_pixel(x, y, Color(0.93, 0.9, 0.82, 0.75))
				continue
			img.set_pixel(x, y, Color(col.r, col.g, col.b, a))
	return ImageTexture.create_from_image(img)


func _build_touch_drive() -> void:
	if _touch_layer != null:
		return
	_touch_layer = CanvasLayer.new()
	_touch_layer.layer = 50
	add_child(_touch_layer)
	var vp := get_viewport().get_visible_rect().size
	var r := int(clampf(vp.y * 0.085, 52.0, 96.0))
	# [21 Nov] developer: "the driving HUD and the turn controller are trash" - four round on/off buttons became a
	# draggable analog steering wheel and real gas / brake pedals with a speedometer (scripts/ui/touch_drive_hud.gd)
	_drive_hud = (load("res://scripts/ui/touch_drive_hud.gd") as GDScript).new() as Control
	_drive_hud.set("speed_source", func() -> float: return _speed)
	_touch_layer.add_child(_drive_hud)
	_drive_pause = (load("res://scripts/ui/drive_pause_touch.gd") as GDScript).new() as Control
	_drive_pause.set("drive_hud", _drive_hud)
	_drive_pause.visible = can_pause_drive()
	_touch_layer.add_child(_drive_pause)
	# the subtitle sat over the wheel and the pedal labels (measured in the phone-renderer frame): between them instead
	if _subtitle_label != null:
		var wc: Vector2 = _drive_hud.get("_wheel_c")
		var wr: float = float(_drive_hud.get("_r"))
		var br: Rect2 = _drive_hud.get("_brake")
		_subtitle_label.offset_left = wc.x + wr * 1.1
		_subtitle_label.offset_right = -(vp.x - br.position.x + wr * 0.15)
	_touch_out = TouchScreenButton.new()
	_touch_out.texture_normal = _touch_disc(r, Color(0.45, 0.06, 0.05, 0.6))
	_touch_out.action = "interact"
	_touch_out.position = Vector2(vp.x * 0.5 - r, vp.y * 0.55)
	_touch_out.visible = false
	var ol := Label.new()
	ol.text = I18N.t("GET OUT")
	ol.size = Vector2(r * 2.0, r * 2.0)
	ol.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	ol.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	ol.add_theme_font_size_override("font_size", int(r * 0.32))
	ol.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_touch_out.add_child(ol)
	_touch_layer.add_child(_touch_out)


# Keep desktop/gamepad strengths unchanged. Native touch replaces only an owned axis.
func _drive_vector() -> Vector2:
	var physical := Input.get_vector("ui_left", "ui_right", "ui_up", "ui_down")
	if not _held_on_resume.is_empty():
		physical = Vector2(_drive_strength(&"ui_right") - _drive_strength(&"ui_left"),
			_drive_strength(&"ui_down") - _drive_strength(&"ui_up")).limit_length()
	return _drive_hud.call("read_drive_axes", physical) if is_instance_valid(_drive_hud) else physical


func _drive_pace() -> float:
	var physical := _drive_strength(&"ui_up") - _drive_strength(&"ui_down")
	if is_instance_valid(_drive_hud):
		var axes: Vector2 = _drive_hud.call("read_drive_axes", Vector2(0.0, -physical))
		return -axes.y
	return physical


func _drive_gas_pressed() -> bool:
	var physical := _drive_strength(&"ui_up") > 0.0
	return bool(_drive_hud.call("read_gas_pressed", physical)) if is_instance_valid(_drive_hud) else physical


func can_pause_drive() -> bool:
	if not _free_drive or _skipped:
		return false
	if _current_state == State.BEAT0_ARRIVAL:
		return _state_time > 2.5
	return _current_state == State.BEAT1_DRIVE and _drive in [Drive.AUTO, Drive.MANUAL, Drive.FORECOURT]


## Android system Back/focus are not cinematic skip actions. The station on-foot
## phase deliberately keeps the normal phone/modal/on-foot path.
func blocks_native_back_during_authored_intro() -> bool:
	match _current_state:
		State.BEAT0_ARRIVAL, State.BEAT1_DRIVE:
			return not can_pause_drive()
		State.BEAT2_PARK, State.BEAT3_EXIT, State.BEAT4_CARD:
			return true
	return false


func clear_drive_contacts() -> void:
	if is_instance_valid(_drive_pause):
		_drive_pause.call("clear_drive_contacts")


func _notification(what: int) -> void:
	if what == NOTIFICATION_PAUSED and can_pause_drive() and is_instance_valid(_touch_layer):
		_touch_layer.hide()   # The controls would overlap the right-hand Urdu menu.
	if what == NOTIFICATION_UNPAUSED and can_pause_drive():
		# Keep held keyboard/controller actions neutral until a fresh press.
		_held_on_resume.clear()
		for action: StringName in DRIVE_ACTIONS:
			if Input.is_action_pressed(action):
				_held_on_resume.append(action)


func _input(_event: InputEvent) -> void:
	for i in range(_held_on_resume.size() - 1, -1, -1):
		if not Input.is_action_pressed(_held_on_resume[i]):
			_held_on_resume.remove_at(i)


func _drive_strength(action: StringName) -> float:
	return 0.0 if _held_on_resume.has(action) else Input.get_action_strength(action)


func _route_at(s: float) -> Vector3:
	var n := _route.size()
	var f := clampf(s, 0.0, float(n - 1))
	var i := int(f)
	var j := mini(i + 1, n - 1)
	return _route[i].lerp(_route[j], f - float(i))


func _route_dir(s: float) -> Vector3:
	var a := _route_at(s - 1.5)
	var b := _route_at(s + 1.5)
	var d := Vector3(b.x - a.x, 0.0, b.z - a.z)
	return d.normalized() if d.length() > 0.001 else _fwd


## Signed heading difference from a to b in the XZ plane (positive = turning right, i.e. towards +angle of atan2(z, x)).
func _signed_angle(a: Vector3, b: Vector3) -> float:
	return wrapf(atan2(b.z, b.x) - atan2(a.z, a.x), -PI, PI)


func _nearest_s(p: Vector3, hint: float) -> float:
	var best := hint
	var best_d := 1e12
	var lo := maxi(int(hint) - 8, 0)
	var hi := mini(int(hint) + 40, _route.size() - 2)
	for i in range(lo, hi + 1):
		var a := _route[i]
		var b := _route[i + 1]
		var ab := Vector3(b.x - a.x, 0.0, b.z - a.z)
		var ap := Vector3(p.x - a.x, 0.0, p.z - a.z)
		var t := clampf(ap.dot(ab) / maxf(ab.length_squared(), 0.0001), 0.0, 1.0)
		var q := a + ab * t
		var d := (Vector3(p.x - q.x, 0.0, p.z - q.z)).length_squared()
		if d < best_d:
			best_d = d
			best = float(i) + t
	return best


func _apply_pose() -> void:
	var z := -_fwd
	var x := Vector3.UP.cross(z).normalized()
	path_follow.transform = Transform3D(Basis(x, Vector3.UP, z), _pos)
	_body_sway()
	if _steering_wheel:
		# [21 Nov] a real steering ratio (~15:1, clamped to 1.5 turns' worth of reach): at 1.7x the wheel barely moved
		var sv := _steer_show if _current_state == State.BEAT0_ARRIVAL else _steer
		_steering_wheel.rotation.z = clampf(-sv * 6.0, -2.6, 2.6)


# ---- the car's body on its springs: it leans out of curves, dips when braking, squats when accelerating, and the road
# texture shivers through it. The camera rides the frame, so from inside you see the cabin move around you.
var _sway_roll := 0.0
var _sway_pitch := 0.0
var _sway_prev_speed := 0.0
var _sway_t := 0.0

func _body_sway() -> void:
	if suv_model == null or not is_instance_valid(suv_model):
		return
	var dt := maxf(get_process_delta_time(), 0.001)
	_sway_t += dt
	var accel := (_speed - _sway_prev_speed) / dt
	_sway_prev_speed = _speed
	var want_roll := clampf(_yaw_rate * absf(_speed) * 0.0045, -0.045, 0.045)
	var want_pitch := clampf(-accel * 0.006, -0.025, 0.025)
	_sway_roll = lerpf(_sway_roll, want_roll, 1.0 - exp(-4.0 * dt))
	_sway_pitch = lerpf(_sway_pitch, want_pitch, 1.0 - exp(-3.0 * dt))
	var sp := clampf(absf(_speed) / MAX_SPEED, 0.0, 1.2)
	var shiver := (sin(_sway_t * 17.0) * 0.5 + sin(_sway_t * 29.0 + 1.3) * 0.5) * 0.0018 * sp
	suv_model.rotation = Vector3(_sway_pitch + shiver, suv_model.rotation.y, _sway_roll)


# ---- the forest: Bilal's things at the edge of the trees (the missing delivery rider from the poster and the radio).
# His food-delivery box tipped over on the verge and his phone in the grass, screen glowing, buzzing as the car passes.
const BILAL_AT := 0.62          # share of the forest road
var _bilal_built := false
var _bilal_said := false
var _bilal_s := 0.0
var _bilal_buzz: AudioStreamPlayer3D = null

func _build_bilal_beat() -> void:
	_bilal_built = true
	var path := path_follow.get_parent() as Node3D
	if path == null or _jungle_len < 120.0:
		return
	_bilal_s = _jungle_len * BILAL_AT
	var c := _route_at(_bilal_s)
	var d := _route_dir(_bilal_s)
	var left := Vector3.UP.cross(d).normalized()
	var spot := c + left * 6.2 + Vector3(0, 0.30, 0)
	var root := Node3D.new()
	root.name = "BilalBeat"
	path.add_child(root)
	root.position = spot
	var box_ps := load("res://assets/interior/props/box2.glb") as PackedScene
	if box_ps != null:
		var box := box_ps.instantiate() as Node3D
		root.add_child(box)
		box.scale = Vector3.ONE * 0.6
		box.rotation = Vector3(0.0, 0.7, 1.45)        # on its side, the lid open toward the road
		box.position = Vector3(0.0, 0.18, 0.0)
	# his motorbike, on its side in the long grass - headlight still on (Motorcycle by Poly by Google, CC-BY)
	var bike_ps := load("res://assets/models/vehicles/motorcycle/motorcycle.glb") as PackedScene
	if bike_ps != null:
		var bike_pivot := Node3D.new()
		root.add_child(bike_pivot)
		bike_pivot.position = -d * 1.8 + left * 0.9 + Vector3(0, 0.33, 0)
		bike_pivot.rotation = Vector3(0.0, atan2(d.x, d.z) + 0.5, deg_to_rad(84.0))   # lying on its right side
		var bike := bike_ps.instantiate() as Node3D
		bike.scale = Vector3.ONE * 0.0157   # model units -> a 2 m commuter bike
		bike_pivot.add_child(bike)
		var lamp := SpotLight3D.new()   # the headlight still burning into the grass
		lamp.light_color = Color(1.0, 0.93, 0.78)
		lamp.light_energy = 1.6
		lamp.spot_range = 9.0
		lamp.spot_angle = 24.0
		lamp.shadow_enabled = false
		lamp.set_meta("atm_tamed", true)
		bike_pivot.add_child(lamp)
		lamp.position = Vector3(0, 0.0, 1.0)
		lamp.rotation = Vector3(0, PI, 0)
	var ph_ps := load("res://assets/items/phone/PSX_MOBILE_000.glb") as PackedScene
	if ph_ps != null:
		var ph := ph_ps.instantiate() as Node3D
		root.add_child(ph)
		ph.position = d * 1.4 + left * -0.6 + Vector3(0, 0.03, 0)
		ph.rotation = Vector3(-PI * 0.5, 2.1, 0.0)    # face up in the grass
		ph.scale = Vector3.ONE * 1.4
	var glow := OmniLight3D.new()
	glow.light_color = Color(0.62, 0.78, 1.0)
	glow.light_energy = 0.9
	glow.omni_range = 2.4
	glow.shadow_enabled = false
	root.add_child(glow)
	glow.position = d * 1.4 + left * -0.6 + Vector3(0, 0.25, 0)
	if ResourceLoader.exists("res://assets/audio/real/ui/phone_vibrate.ogg"):
		_bilal_buzz = AudioStreamPlayer3D.new()
		_bilal_buzz.stream = load("res://assets/audio/real/ui/phone_vibrate.ogg")
		_bilal_buzz.unit_size = 5.0
		_bilal_buzz.max_distance = 45.0
		_bilal_buzz.bus = &"SFX" if AudioServer.get_bus_index("SFX") >= 0 else &"Master"
		root.add_child(_bilal_buzz)
		_bilal_buzz.position = glow.position
		_bilal_buzz.finished.connect(func() -> void:
			if is_instance_valid(_bilal_buzz) and _s < _bilal_s + 40.0:
				get_tree().create_timer(0.8).timeout.connect(func() -> void:
					if is_instance_valid(_bilal_buzz):
						_bilal_buzz.play()))


func _tick_bilal_beat() -> void:
	if not station_mode:
		return
	if not _bilal_built:
		_build_bilal_beat()
	if _bilal_s <= 0.0:
		return
	if _bilal_buzz != null and not _bilal_buzz.playing and _s > _bilal_s - 45.0 and _s < _bilal_s + 10.0:
		_bilal_buzz.play()
	if not _bilal_said and _s > _bilal_s - 6.0:
		_bilal_said = true
		_set_subtitle(I18N.speaker("Noor") + ": \"" + I18N.t("A phone... ringing in the grass? Out here?") + "\"", 3.2)
		get_tree().create_timer(3.6, false).timeout.connect(func() -> void:
			if _current_state == State.BEAT1_DRIVE:
				_set_subtitle(I18N.speaker("Noor") + ": \"" + I18N.t("Don't stop in the forest, Ammi said. Don't stop.") + "\"", 3.0))


func _update_drive(delta: float) -> void:
	var dt := minf(delta, 0.05)
	if _drive == Drive.AUTO:
		_tick_bilal_beat()
	var prev := _pos
	var prev_fwd := _fwd
	match _drive:
		Drive.AUTO:
			if _free_drive and _s >= _prefix_m + 6.0:
				_drive = Drive.MANUAL   # off the forecourt: the wheel is yours
				_idle_t = 0.0
			if station_mode:
				var cap := AUTO_SPEED
				# the player sets the pace on the open road: forward = faster, back = slower (phones cruise a bit quicker)
				var pace := _drive_pace()
				if OS.get_name() == "Android" or OS.get_name() == "iOS":
					cap = 16.0
				if pace > 0.1:
					cap = lerpf(AUTO_SPEED, FOREST_BOOST, pace)
				elif pace < -0.1:
					cap = lerpf(AUTO_SPEED, FOREST_SLOW, -pace)
				# bends: ease off before a curve, as a driver would (heading change over the next ~30 m)
				var turn := _route_dir(_s + 2.0).angle_to(_route_dir(_s + 32.0))
				cap = minf(cap, lerpf(FOREST_BOOST, BEND_SPEED, clampf(turn / 0.55, 0.0, 1.0)))
				if _s < _prefix_m + 6.0:
					cap = 5.5   # leaving the forecourt
				_speed = move_toward(_speed, cap, (3.2 if _speed < cap else 4.5) * dt)
			_s += _speed * dt
			_pos = _route_at(_s)
			var want := _route_dir(_s + 4.0)
			_fwd = _fwd.slerp(want, 1.0 - exp(-5.0 * dt)).normalized()
			if _s >= _jungle_len - HANDOVER_BEFORE_M:
				_drive = Drive.MANUAL
				_idle_t = 0.0
				if not _free_drive:
					_show_drive_hint()
		Drive.FORECOURT:
			_update_station_departure(dt)
		Drive.MANUAL:
			if _free_drive:
				_tick_bilal_beat()
			_update_manual(dt)
		Drive.PARKING:
			_park_t += dt / _park_dur
			var w := clampf(_park_t, 0.0, 1.0)
			var e := 1.0 - (1.0 - w) * (1.0 - w)   # ease-out: starts at the speed the car had, rolls to a stop
			_pos = _park_from_pos.lerp(_end_pos, e)
			_fwd = _park_from_fwd.slerp(_end_fwd, e).normalized()
			_speed = _park_from_speed * (1.0 - w)
			_steer = lerpf(_steer, 0.0, 1.0 - exp(-3.0 * dt))
			if _park_t >= 1.0:
				_drive = Drive.DONE
				_speed = 0.0
				_start_beat_2()
		Drive.DONE:
			pass
	var moved := Vector3(_pos.x - prev.x, 0.0, _pos.z - prev.z).length()
	_yaw_rate = _signed_angle(prev_fwd, _fwd) / maxf(dt, 0.0001)
	if _drive == Drive.AUTO or _drive == Drive.PARKING:
		var vv := moved / maxf(dt, 0.0001)
		_steer = lerpf(_steer, atan(_yaw_rate * WHEELBASE / maxf(vv, 1.0)), 1.0 - exp(-6.0 * dt))
	_wheel_rot += moved / 0.30 * (1.0 if _speed >= 0.0 else -1.0)
	for w2 in [_fl_wheel, _fr_wheel, _rl_wheel, _rr_wheel]:
		if w2:
			(w2 as Node3D).rotation.x = _wheel_rot
	if _audio_ambience != null and _audio_ambience.playing:
		_audio_ambience.pitch_scale = 0.7 + clampf(absf(_speed) / MAX_SPEED, 0.0, 1.2) * 0.75
	if _audio_engine_exterior != null and _audio_engine_exterior.playing and is_instance_valid(car_root):
		_audio_engine_exterior.global_position = car_root.global_position
		_audio_engine_exterior.pitch_scale = 0.7 + clampf(absf(_speed) / MAX_SPEED, 0.0, 1.2) * 0.75
		_audio_engine_exterior.volume_db = lerpf(_audio_engine_exterior.volume_db, AudioMix.db("sources.car.exterior", -27.0) - (14.0 if _cabin else 0.0), 1.0 - exp(-3.0 * dt))
	if _audio_engine_cabin != null and _audio_engine_cabin.playing and _drive != Drive.PARKING:
		# revs follow the speed (with a little load when accelerating), louder inside than outside
		var rev := clampf(absf(_speed) / MAX_SPEED, 0.0, 1.25)
		_audio_engine_cabin.pitch_scale = lerpf(_audio_engine_cabin.pitch_scale, 0.62 + rev * 0.55, 1.0 - exp(-4.0 * dt))
		_audio_engine_cabin.volume_db = lerpf(_audio_engine_cabin.volume_db, _cabin_engine_db(), 1.0 - exp(-3.0 * dt))
	if suv_model != null and suv_model.has_method("set_speed_kmh"):
		suv_model.call("set_speed_kmh", absf(_speed) * 3.6)
	_apply_pose()
	if _forks != null:
		_forks.call("tick", _pos, dt)


# Full manual departure: no route translation, no auto steer, no auto brake release.
func _update_station_departure(dt: float) -> void:
	var pace := _drive_pace()
	if not _station_pedals_ready:
		# Also refuse simultaneous gas+brake, whose combined axis is zero.
		_station_pedals_ready = absf(pace) <= 0.05 and not _drive_gas_pressed() and not Input.is_action_pressed("ui_up") and not Input.is_action_pressed("ui_down")
		_speed = 0.0
		return
	# Read the wheel/x-axis independently so holding W+D cannot shrink steering lock.
	var steer_in := _drive_strength(&"ui_right") - _drive_strength(&"ui_left")
	if is_instance_valid(_drive_hud):
		var axes: Vector2 = _drive_hud.call("read_drive_axes", Vector2(steer_in, 0.0))
		steer_in = axes.x
	_steer = move_toward(_steer, steer_in * STATION_STEER_LOCK, 2.6 * dt)
	if pace > 0.05:
		_station_forward_seen = true
		_station_stop_needs_release = false
		_speed = move_toward(_speed, STATION_TOP_SPEED, (8.0 if _speed < 0.0 else 3.2) * pace * dt)
	elif pace < -0.05:
		if _speed > 0.0:
			_station_stop_needs_release = true
			_speed = move_toward(_speed, 0.0, 8.0 * -pace * dt)
		elif _station_forward_seen and not _station_stop_needs_release:
			_speed = move_toward(_speed, -STATION_REVERSE_SPEED, 2.5 * -pace * dt)
	else:
		_station_stop_needs_release = false
		_speed = move_toward(_speed, 0.0, 2.8 * dt)
	if absf(_speed) <= 0.001:
		_speed = 0.0
		return
	var path := path_follow.get_parent() as Node3D
	if path == null:
		_speed = 0.0
		return
	var to_world := path.global_transform
	var yaw := atan2(_fwd.z, _fwd.x)
	var whole_dist := _speed * dt
	var whole_turn := whole_dist / WHEELBASE * tan(_steer)
	# Near an obstacle, offer a shorter safe step (including a straight reverse recovery).
	# A timeout never bypasses an obstacle that really intersects the bumper.
	for attempt in range(3):
		var fraction := 1.0 / float(1 << attempt)
		var turn := whole_turn * fraction
		var heading := Vector3(cos(yaw + turn), 0.0, sin(yaw + turn))
		var travel := Vector3(cos(yaw + turn * 0.5), 0.0, sin(yaw + turn * 0.5)) * whole_dist * fraction
		if _station_step_clear(to_world, travel, heading, turn):
			_pos += travel
			_fwd = heading
			if fraction < 1.0:
				_speed *= fraction
			_station_try_road_handoff(to_world)
			return
	if _speed > 0.0 and pace < -0.05:
		_station_stop_needs_release = true
	_speed = 0.0


func _station_init_query() -> void:
	_station_box = BoxShape3D.new()
	_station_box.size = STATION_HULL
	_station_query = PhysicsShapeQueryParameters3D.new()
	_station_query.shape = _station_box
	_station_query.collision_mask = 1 | STATION_VEHICLE_GATE_BIT
	var ignored: Array[RID] = []
	for node in car_root.find_children("*", "CollisionObject3D", true, false):
		ignored.append((node as CollisionObject3D).get_rid())
	for node in get_tree().get_nodes_in_group("station_road_side_pedestrian_bound"):
		var wall := node as StaticBody3D
		if wall == null or wall.get_parent() == null:
			continue
		var station := wall.get_parent() as Node3D
		if station == null or station.global_position.distance_to(station_frame.origin) > 0.01:
			continue
		var west := station.get_node_or_null("StationVehicleGateWest") as StaticBody3D
		var east := station.get_node_or_null("StationVehicleGateEast") as StaticBody3D
		if west != null and east != null and west.collision_layer == STATION_VEHICLE_GATE_BIT and east.collision_layer == STATION_VEHICLE_GATE_BIT:
			ignored.append(wall.get_rid())
	_station_query.exclude = ignored


func _station_hull_xf(to_world: Transform3D, p: Vector3, heading: Vector3) -> Transform3D:
	var z := -heading
	return to_world * Transform3D(Basis(Vector3.UP.cross(z).normalized(), Vector3.UP, z), p) * car_root.transform.translated_local(STATION_HULL_CENTER)


func _station_step_clear(to_world: Transform3D, travel: Vector3, heading: Vector3, turn: float) -> bool:
	if _station_query == null:
		_station_init_query()
	var space := get_world_3d().direct_space_state
	var at := _station_hull_xf(to_world, _pos, _fwd)
	var next := _station_hull_xf(to_world, _pos + travel, heading)
	var station_next := station_frame.affine_inverse() * next.origin
	# Keep the unjoined car within the existing rendered shoulder/lead near the station,
	# never force it into a lane. Wrong-way drivers can stop and recover/turn back.
	if station_next.z > 19.6 and (station_next.x < -18.0 or station_next.x > 62.0 or station_next.z > 32.0):
		return false
	# Sweep the start-orientation box along the bumper centre's chord, enlarged so it
	# contains every intermediate rotated bumper corner (plus the centre arc sagitta).
	var rad := Vector2(STATION_HULL.x, STATION_HULL.z).length() * 0.5
	var shift_radius := Vector2(car_root.position.x, car_root.position.z).length()
	var pad := 2.0 * rad * sin(absf(turn) * 0.5) + shift_radius * (1.0 - cos(absf(turn) * 0.5))
	_station_box.size = STATION_HULL + Vector3(pad * 2.0, 0.0, pad * 2.0)
	_station_query.transform = at
	_station_query.motion = Vector3.ZERO
	# cast_motion ignores initial overlap; reject it explicitly (retry with less padding).
	if not space.intersect_shape(_station_query, 1).is_empty():
		return false
	_station_query.motion = next.origin - at.origin
	var cast := space.cast_motion(_station_query)
	if cast.size() < 2 or cast[0] < 0.99999:
		return false
	_station_box.size = STATION_HULL
	_station_query.transform = next
	_station_query.motion = Vector3.ZERO
	return space.intersect_shape(_station_query, 1).is_empty()


func _station_try_road_handoff(to_world: Transform3D) -> void:
	var local := station_frame.affine_inverse() * (to_world * _pos)
	if _speed <= 0.0 or local.z < 23.0:
		return
	var at := _nearest_s(_pos, _prefix_m + STATION_EXIT_PROGRESS_M)
	if at < _prefix_m + STATION_EXIT_PROGRESS_M:
		return
	var center := _route_at(at)
	var dir := _route_dir(at)
	var lat := Vector3(_pos.x - center.x, 0.0, _pos.z - center.z)
	if lat.length() > STATION_EXIT_CENTER_NEAR_M or absf(_signed_angle(dir, _fwd)) > STATION_EXIT_HEADING_MAX or absf(_pos.y - center.y) > 0.02:
		return
	# Join with the actual player-authored position, heading and speed. The stock
	# road update cannot clamp or correct an already in-lane and aligned pose here.
	_s = at
	_idle_t = 0.0
	_station_handoff_pending = true
	_drive = Drive.MANUAL


func _update_manual(dt: float) -> void:
	var inp := _drive_vector()   # x right+, y back+
	var throttle := -inp.y
	var steer_in := inp.x
	if inp.length() > 0.05:
		_idle_t = 0.0
	else:
		_idle_t += dt
	var cap := MAX_SPEED
	var colony := _s >= _jungle_len - 4.0
	if _free_drive:
		cap = MAX_SPEED if colony else FOREST_BOOST
	elif _s > _route_len - SLOW_ZONE_M:
		cap = 6.5
	if _idle_t > IDLE_AUTOPILOT_S and not _free_drive:
		# autopilot: hold a steady pace and follow the road
		throttle = 1.0 if _speed < minf(cap, 7.5) else 0.0
		var tgt := _route_at(_s + 9.0)
		var to := Vector3(tgt.x - _pos.x, 0.0, tgt.z - _pos.z).normalized()
		steer_in = clampf(_signed_angle(_fwd, to) * 1.8, -1.0, 1.0)
	if throttle > 0.05:
		if _speed < cap:
			_speed = minf(_speed + 5.5 * throttle * dt, cap)
		else:
			_speed = move_toward(_speed, cap, 6.0 * dt)
	elif throttle < -0.05:
		if _speed > 0.4:
			_speed = maxf(_speed - 10.0 * -throttle * dt, 0.0)
		else:
			_speed = maxf(_speed - 3.5 * -throttle * dt, -3.0)   # reverse
	else:
		_speed = move_toward(_speed, 0.0, 1.6 * dt)
	var max_steer := lerpf(0.55, 0.17, clampf(absf(_speed) / MAX_SPEED, 0.0, 1.0))
	_steer = move_toward(_steer, steer_in * max_steer, 2.6 * dt)
	var yaw := atan2(_fwd.z, _fwd.x) + _speed / WHEELBASE * tan(_steer) * dt
	var fwd_was := _fwd
	_fwd = Vector3(cos(yaw), 0.0, sin(yaw))
	if _free_drive and colony:
		_free_move(dt, fwd_was)
		return
	_pos += _fwd * _speed * dt
	# stay on the road: soft lateral limit around the route, and the heading may not turn the car back on itself
	var ns := _nearest_s(_pos, _s)
	var c := _route_at(ns)
	var tdir := _route_dir(ns)
	var left := Vector3.UP.cross(tdir).normalized()
	var lat := (_pos - c).dot(left)
	var lim := LATERAL_LIMIT_M
	if ns > _route_len - SLOW_ZONE_M:
		lim = lerpf(LATERAL_LIMIT_M, 2.4, clampf((ns - (_route_len - SLOW_ZONE_M)) / SLOW_ZONE_M, 0.0, 1.0))
	if absf(lat) > lim:
		_pos -= left * (lat - signf(lat) * lim)
		_speed *= 1.0 - 1.5 * dt
	var da := _signed_angle(tdir, _fwd)
	if absf(da) > 1.25:
		var yy := atan2(tdir.z, tdir.x) + signf(da) * 1.25
		_fwd = Vector3(cos(yy), 0.0, sin(yy))
	_s = ns
	_fork_departure()
	_pos.y = c.y
	if _s >= _route_len - PARK_BEFORE_END_M and not _free_drive:
		_drive = Drive.PARKING
		_park_t = 0.0
		_park_from_pos = _pos
		_park_from_fwd = _fwd
		_park_from_speed = maxf(_speed, 0.0)
		var dist := Vector3(_end_pos.x - _pos.x, 0.0, _end_pos.z - _pos.z).length()
		_park_dur = clampf(2.0 * dist / maxf(_park_from_speed, 1.5), 2.5, 9.0)
		_hide_drive_hint()


## Free driving in the colony: move unless the car's box would hit something solid (houses, walls, hedges, trees,
## parked cars), follow the ground, and let the player get out with E once stopped within reach of Chachu's house.
func _free_move(dt: float, fwd_was: Vector3) -> void:
	var path := path_follow.get_parent() as Node3D
	var to_world := path.global_transform if path != null else Transform3D.IDENTITY
	var next := _pos + _fwd * _speed * dt
	# [20 Nov] Android report: an invisible wall at the colony entrance. A shape the car is already inside (where the
	# free drive starts, or a collider that streams in under it) blocked every move, so the car could never get out;
	# that is never a wall. And if gas is held against something for 2.5 s the car is let through (no soft-lock).
	var blocked := absf(_speed) > 0.01 and _free_blocked(to_world, next, _fwd) and not _free_blocked(to_world, _pos, fwd_was)
	if blocked and _drive_gas_pressed():
		_stuck_t += dt
	elif not blocked and absf(_speed) > 0.8:
		_stuck_t = 0.0   # only real driving resets it (the bounce passes through 0 speed)
	if blocked and _stuck_t > 2.5:
		blocked = false
		_speed = clampf(_speed, -2.0, 2.0)
	if blocked:
		_fwd = fwd_was
		if absf(_speed) > 3.0 and _audio_sfx != null and _door_click != null:
			_audio_sfx.stream = _door_click   # a dull knock against the obstacle
			_audio_sfx.pitch_scale = 0.55
			_audio_sfx.volume_db = -8.0
			_audio_sfx.play()
		_speed = -_speed * 0.15
	else:
		_pos = next
	_s = _nearest_s(_pos, _s)
	var gy := _ground_y_at(to_world, _pos)
	_pos.y = gy if gy > -INF else _route_at(_s).y
	# getting out
	var near := Vector2(_pos.x - _end_pos.x, _pos.z - _end_pos.z).length() < 32.0
	if absf(_speed) < 0.6 and near:
		if _hint_label != null and _hint_label.modulate.a < 0.5:
			_hint_label.text = I18N.t("Get out") if _is_touch() else I18N.t("E  Get out")
			_hint_label.modulate.a = 1.0
		if _touch_out != null:
			_touch_out.visible = true
		if Input.is_action_just_pressed("interact"):
			_hide_drive_hint()
			_speed = 0.0
			_drive = Drive.DONE
			if _touch_layer != null:
				_touch_layer.queue_free()
				_touch_layer = null
				_touch_out = null
			_start_beat_2()
	elif _hint_label != null and _hint_label.modulate.a > 0.5:
		_hint_label.modulate.a = 0.0


func _free_blocked(to_world: Transform3D, p: Vector3, fwd: Vector3) -> bool:
	if _car_box == null:
		_car_box = BoxShape3D.new()
		_car_box.size = Vector3(1.75, 1.0, 4.3)
		var parked := get_parent().get_node_or_null("CarModel") if get_parent() != null else null
		for root: Node in [parked, car_root]:
			if root == null:
				continue
			for co in root.find_children("*", "CollisionObject3D", true, false):
				_free_excl.append((co as CollisionObject3D).get_rid())
	var z := -fwd.normalized()
	var x := Vector3.UP.cross(z).normalized()
	var xf := to_world * Transform3D(Basis(x, Vector3.UP, z), p + Vector3(0, 0.95, 0))   # bottom 0.45 m up: kerbs and lawns pass
	var q := PhysicsShapeQueryParameters3D.new()
	q.shape = _car_box
	q.transform = xf
	q.collision_mask = 1
	q.exclude = _free_excl
	for hit: Dictionary in get_world_3d().direct_space_state.intersect_shape(q, 8):
		var body := hit.get("collider") as CollisionObject3D
		if body == null:
			return true
		var owner_id := body.shape_find_owner(int(hit.get("shape", 0)))
		var shape_node := body.shape_owner_get_owner(owner_id) as Node if owner_id >= 0 else null
		var nm := String(shape_node.name) if shape_node != null else ""
		# the ground slabs and the on-foot south limit (the road comes in across it) are not obstacles for the car
		# [20 Nov] none of the on-foot limits (OuterLimit*) or the parked-car stand-in are walls for the car either
		var bn := String(body.name)
		if nm.begins_with("Ground") or nm.begins_with("OuterLimit") or bn.begins_with("ParkedCar") or nm.begins_with("ParkedCar"):
			continue
		return true
	return false


func _ground_y_at(to_world: Transform3D, p: Vector3) -> float:
	var g := to_world * p
	var q := PhysicsRayQueryParameters3D.create(g + Vector3(0, 2.0, 0), g - Vector3(0, 3.0, 0), 1)
	q.exclude = _free_excl
	var hit := get_world_3d().direct_space_state.intersect_ray(q)
	if hit.is_empty():
		return -INF
	return (to_world.affine_inverse() * (hit.position as Vector3)).y


func _show_drive_hint() -> void:
	if _hint_label == null:
		return
	if OS.get_name() == "Android" or OS.get_name() == "iOS":
		_hint_label.text = I18N.t("The car drives itself. Tap the screen to skip.")   # no wheel on a touch screen: any tap skips
	else:
		_hint_label.text = I18N.t("You have the wheel:  W / S  accelerate - brake     A / D  steer")
	_hint_label.modulate.a = 0.0
	var t := create_tween()
	t.tween_property(_hint_label, "modulate:a", 1.0, 0.5)
	t.tween_interval(9.0)
	t.tween_property(_hint_label, "modulate:a", 0.0, 1.0)


func _hide_drive_hint() -> void:
	if _hint_label != null:
		_hint_label.modulate.a = 0.0


func _start_beat_1(keep_cabin_entry_view := false) -> void:
	_current_state = State.BEAT1_DRIVE
	_state_time = 0.0

	# Fade in from black (not from the station: the picture is already there)
	if not station_mode:
		var t := create_tween()
		t.tween_property(_black_overlay, "color:a", 0.0, 1.4)

	# Engine hum
	if _car_street_stream:
		_audio_ambience.stream = _car_street_stream
		_audio_ambience.volume_db = AudioMix.db("sources.car.interior", -19.0)
		_audio_ambience.play()
	if _audio_engine_exterior != null and _car_engine_outside_stream != null:
		_audio_engine_exterior.stream = _car_engine_outside_stream
		_audio_engine_exterior.volume_db = AudioMix.db("sources.car.exterior", -27.0)
		_audio_engine_exterior.global_position = car_root.global_position
		_audio_engine_exterior.play()
	# the engine itself (a recorded loop), pitched with the speed - heard properly in the cabin
	_start_engine_audio()

	if not _free_drive:
		_show_skip_hint()
	if not _cabin or not keep_cabin_entry_view:
		car_camera.rotation.x = -0.15   # stock chase/standalone start, not the joined cabin view
		car_camera.fov = 72.0 if _cabin else 68.0

	# Radio bulletin cues
	get_tree().create_timer(1.2, false).timeout.connect(func() -> void:
		if _current_state == State.BEAT1_DRIVE:
			_play_radio_bulletin()
	)


func _play_radio_bulletin() -> void:
	if _radio_scratch:
		_audio_sfx.stream = _radio_scratch
		_audio_sfx.volume_db = -3.0
		_audio_sfx.play()

	_voicemail_panel.modulate.a = 0.0
	_voicemail_panel.visible = true
	# measured: the anchor preset left this panel at y=0 (half clipped); place it explicitly under a safe margin
	var vp_w := get_viewport().get_visible_rect().size.x
	_voicemail_panel.position = Vector2(120.0, 36.0)
	_voicemail_panel.size = Vector2(maxf(vp_w - 240.0, 200.0), 36.0)
	var t := create_tween()
	t.tween_property(_voicemail_panel, "modulate:a", 1.0, 0.4)
	I18N.style_text(_voicemail_label, I18N.ui_lang(), 18)
	_voicemail_label.text = I18N.t("RADIO: KHABARNAMA — 8:42 PM")

	get_tree().create_timer(13.5, false).timeout.connect(func() -> void:
		if _current_state == State.BEAT1_DRIVE:
			create_tween().tween_property(_voicemail_panel, "modulate:a", 0.0, 0.8)
	)
	get_tree().create_timer(0.4, false).timeout.connect(func() -> void:
		var radio_voice: AudioStream = null
		var rv_path := I18N.voice_path("res://assets/audio/voice/radio_bulletin.mp3")
		if ResourceLoader.exists(rv_path):
			radio_voice = load(rv_path) as AudioStream
		elif ResourceLoader.exists("res://assets/audio/voice/radio_bulletin.wav"):
			radio_voice = load("res://assets/audio/voice/radio_bulletin.wav") as AudioStream
		if radio_voice:
			_audio_voice.stream = radio_voice
			_audio_voice.volume_db = 0.0
			_audio_voice.play()
		_set_subtitle(I18N.sub_str("Newsreader: \"City FM. The Meteorological Department has warned of heavy rain overnight in Multan. Water may collect on low-lying roads. Police are still searching for two residents reported missing near Gulgasht Colony. Drivers are advised to avoid poorly lit roads tonight.\""), 17.2)
		# The first wrong thing (plan item 1, 19 Nov): the bulletin dies in static, and out of the static one word, in a
		# voice that is not the newsreader's. Noor's "That's comforting" lands right after it.
		get_tree().create_timer(11.8, false).timeout.connect(func() -> void:   # right after "missing near Gulgasht Colony"
			if _current_state != State.BEAT1_DRIVE:
				return
			_audio_voice.stop()
			if _radio_scratch != null:
				_audio_sfx.stream = _radio_scratch
				_audio_sfx.volume_db = -4.0
				_audio_sfx.pitch_scale = 0.8
				_audio_sfx.play()
			_set_subtitle(I18N.sub_str("Radio: \"...beta.\""), 1.4))

		get_tree().create_timer(17.4, false).timeout.connect(func() -> void:
			if _current_state == State.BEAT1_DRIVE or _current_state == State.BEAT2_PARK:
				var aarav_voice: AudioStream = null
				var av_path := I18N.voice_path("res://assets/audio/voice/aarav_comforting.mp3")
				if ResourceLoader.exists(av_path):
					aarav_voice = load(av_path) as AudioStream
				elif ResourceLoader.exists("res://assets/audio/voice/aarav_comforting.wav"):
					aarav_voice = load("res://assets/audio/voice/aarav_comforting.wav") as AudioStream
				if aarav_voice:
					_audio_voice.stream = aarav_voice
					_audio_voice.volume_db = 1.0
					_audio_voice.play()
				_set_subtitle(I18N.sub_str("Noor: \"Great. Just what I needed.\""), 2.2)
		)
	)


# =============================================================================
# BEAT 2: DRIVEWAY ARRIVAL & PARK
# =============================================================================
func _start_beat_2() -> void:
	_current_state = State.BEAT2_PARK
	_state_time = 0.0
	var park_tween := create_tween()
	park_tween.tween_property(_audio_ambience, "volume_db", -34.0, 1.2)
	if _audio_engine_exterior != null and _audio_engine_exterior.playing:
		park_tween.parallel().tween_property(_audio_engine_exterior, "volume_db", -50.0, 1.2)
	if _audio_engine_cabin != null and _audio_engine_cabin.playing:
		park_tween.parallel().tween_property(_audio_engine_cabin, "volume_db", -50.0, 1.2)
		park_tween.parallel().tween_property(_audio_engine_cabin, "pitch_scale", 0.55, 1.2)
	park_tween.tween_callback(func() -> void:
		_audio_ambience.stop()
		if _audio_engine_cabin != null:
			_audio_engine_cabin.stop()
		if _audio_engine_exterior != null:
			_audio_engine_exterior.stop()
		# the engine dies; Noor's eyes drop to the green dash clock (8:45), hold, and come back up - then he gets out
		var ck0 := suv_model.get_node_or_null("DashClock") as Label3D if suv_model != null else null
		if ck0 != null:
			ck0.visible = true
		var look := create_tween()
		look.tween_property(self, "_dash_look", 1.0, 0.9).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
		look.tween_callback(func() -> void:
			var ck := suv_model.get_node_or_null("DashClock") as Label3D if suv_model != null else null
			if ck != null:   # the digits blink once as the ignition cuts
				var bl := create_tween()
				bl.tween_property(ck, "modulate:a", 0.15, 0.12)
				bl.tween_property(ck, "modulate:a", 1.0, 0.18))
		look.tween_interval(1.3)
		look.tween_property(self, "_dash_look", 0.0, 0.7).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
		look.tween_callback(_start_beat_3)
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
		_audio_sfx.volume_db = -12.0
		_audio_sfx.play()

	# Swing open driver door LDoor on hinge
	if _ldoor:
		var dt := create_tween()
		dt.tween_property(_ldoor, "rotation_degrees:y", 62.0 * float(suv_model.get_meta("door_open_sign", -1.0)), 0.9)\
			.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)

	if embedded and get_parent() != null and get_parent().get_node_or_null("Player/Head/Camera3D") != null:
		_seamless_exit()
		return
	# (not embedded: the old swing + fade + title card)
	var cam_tween := create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	cam_tween.tween_property(car_camera, "position", Vector3(-5.4, 1.9, 1.2), 2.6)
	cam_tween.tween_interval(0.5)
	cam_tween.chain().tween_callback(func() -> void:
		var fade_black := create_tween()
		fade_black.tween_property(_black_overlay, "color:a", 1.0, 0.9)
		fade_black.chain().tween_callback(_start_beat_4)
	)


## One continuous shot, no black frame: the player is already standing beside the open driver door, facing the house; the
## camera glides from the chase view down to exactly the player's eyes; the door shuts; control is handed over on the same
## frame (the parked copy of the car replaces the cinematic one at the same pose).
var _gliding := false

## The car's axes at the driver's door: `side` points out of the door, `back` from the hinge (the door's front edge)
## toward the door's own middle (the way the door leaf lies when shut), `hinge` the hinge point on the ground plane.
func _door_frame() -> Dictionary:
	var side := Vector3.ZERO
	if _ldoor != null:
		side = _ldoor.global_position - car_root.global_position
	side.y = 0.0
	side = side.normalized() if side.length() > 0.1 else -car_root.global_basis.x.normalized()
	var fwd := -car_root.global_basis.z
	fwd.y = 0.0
	fwd = fwd.normalized()
	var hinge := _ldoor.global_position if _ldoor != null else car_root.global_position + side * 0.9 + fwd * 0.4
	var back := -fwd
	if _ldoor != null:
		# the leaf's middle (closed) tells which way the door runs from its hinge
		var bb := AABB()
		var first := true
		for n in _ldoor.find_children("*", "MeshInstance3D", true, false):
			var mi := n as MeshInstance3D
			if mi.mesh == null:
				continue
			var wb := mi.global_transform * mi.mesh.get_aabb()
			bb = wb if first else bb.merge(wb)
			first = false
		if not first:
			var along := bb.get_center() - hinge
			along -= side * along.dot(side)
			along.y = 0.0
			if along.length() > 0.1:
				back = along.normalized()
	return {"side": side, "back": back, "hinge": hinge, "fwd": fwd}


## Stand the player on the ground at `spot`, facing the front door. `in_gap`: in the gap between the open door and the
## body (the getting-out pose); otherwise clear of the door's swing, beside the car (skips, the black-overlay path).
func _place_player_at_arrival(in_gap: bool = false) -> Vector3:
	var player: Node3D = get_parent().get_node_or_null("Player") as Node3D
	var f := _door_frame()
	var side: Vector3 = f.side
	var spot := _gap_spot(f) if in_gap else _aside_spot(f)
	var floor_y := _ground_at(player, spot)
	player.global_position = Vector3(spot.x, floor_y + 0.05, spot.z)
	if in_gap:
		player.rotation.y = atan2(-side.x, -side.z)   # looking out of the door (the way he climbs out)
	else:
		var door := Vector3(2.04, floor_y, -0.45)   # the front door
		var to_door := door - player.global_position
		player.rotation.y = atan2(-to_door.x, -to_door.z)
	player.set("_pitch", -0.04)
	var head := player.get_node_or_null("Head") as Node3D
	if head != null:
		head.rotation.x = -0.04
	if player.has_method("reset_safe_spot"):
		player.call("reset_safe_spot")
	return side


## The walkable floor under `at`, near the car's own height. No floor there (the car was stopped on the edge of the
## road, over a gap in the colliders): the car's own height - the body must never be dropped into nothing, fall, and be
## snapped back (that read as a teleport).
func _ground_at(player: Node3D, at: Vector3) -> float:
	var cy := car_root.global_position.y
	var space := player.get_world_3d().direct_space_state
	var q := PhysicsRayQueryParameters3D.create(Vector3(at.x, cy + 2.5, at.z), Vector3(at.x, cy - 2.5, at.z), 1)
	if player is CollisionObject3D:
		q.exclude = [(player as CollisionObject3D).get_rid()]
	var hit := space.intersect_ray(q)
	return (hit.position as Vector3).y if not hit.is_empty() else cy


## Between the open door and the body: 0.45 m out from the door line, 0.7 m back from the hinge (the open leaf stands at
## ~62 degrees, so this is inside its wedge, not in the leaf).
func _gap_spot(f: Dictionary) -> Vector3:
	var hinge: Vector3 = f.hinge
	var p := Vector3(hinge.x, car_root.global_position.y, hinge.z) + (f.back as Vector3) * 0.7
	# measured from the car's real flank, not the hinge (the hinge node can sit inside the body): the standing eye must be
	# clear of the roof's edge, or the camera rises through the roof (developer, 17 Nov, third report)
	var side: Vector3 = f.side
	var flank := _flank_offset(side)
	var have := (p - car_root.global_position).dot(side)
	return p + side * (maxf(0.45, flank + 0.42 - have) if flank > 0.0 else 0.45)


## How far the car's body reaches toward `side` from its centre (m): the roof, sills and doors, not the open door, the
## mirrors or small trim.
func _flank_offset(side: Vector3) -> float:
	var best := -1.0
	for n in car_root.find_children("*", "MeshInstance3D", true, false):
		var mi := n as MeshInstance3D
		if mi.mesh == null or not mi.is_visible_in_tree() or (_ldoor != null and _ldoor.is_ancestor_of(mi)):
			continue
		var wb := mi.global_transform * mi.mesh.get_aabb()
		if maxf(wb.size.x, maxf(wb.size.y, wb.size.z)) < 0.6:
			continue
		var top := wb.position.y + wb.size.y
		if top < car_root.global_position.y + 0.9:
			continue   # only what is up at head height matters: the roof, the pillars, the upper door frame
		for i in 8:
			best = maxf(best, (wb.get_endpoint(i) - car_root.global_position).dot(side))
	return best


## Clear of the door's swing (it is ~1 m long): 1.15 m out from the door line, level with the middle of the door.
func _aside_spot(f: Dictionary) -> Vector3:
	var hinge: Vector3 = f.hinge
	var base := Vector3(hinge.x, car_root.global_position.y, hinge.z)
	var side: Vector3 = f.side
	var back: Vector3 = f.back
	# the first spot clear of the bushes and props around the driveway (the camera stepped into the cypress, 17 Nov)
	for off in [[1.15, 0.9], [1.15, 1.4], [1.15, 0.4], [1.5, 1.2], [0.95, 1.7], [1.5, 0.2]]:
		var p: Vector3 = base + side * float(off[0]) + back * float(off[1])
		if _eye_clear(p):
			return p
	return base + side * 1.15 + back * 0.9


## Nothing solid or leafy within 0.35 m of where the eye (1.0-1.7 m up) would be: colliders and the visual meshes of
## props (bushes have no collider). Large meshes (the house, the ground) are judged by their colliders only.
func _eye_clear(p: Vector3) -> bool:
	var space := car_root.get_world_3d().direct_space_state
	var sph := SphereShape3D.new()
	sph.radius = 0.35
	var q := PhysicsShapeQueryParameters3D.new()
	q.shape = sph
	q.collision_mask = 1
	var excl: Array[RID] = []
	for co in car_root.find_children("*", "CollisionObject3D", true, false):
		excl.append((co as CollisionObject3D).get_rid())
	var pl := get_parent().get_node_or_null("Player")
	if pl is CollisionObject3D:
		excl.append((pl as CollisionObject3D).get_rid())
	q.exclude = excl
	for h in [1.0, 1.6]:
		q.transform = Transform3D(Basis(), p + Vector3(0, h, 0))
		if not space.intersect_shape(q, 1).is_empty():
			return false
	var eye := AABB(p + Vector3(-0.35, 0.9, -0.35), Vector3(0.7, 0.9, 0.7))
	if _near_props.is_empty():   # once: the small visual meshes around the car (a scene-wide search per spot would hitch)
		for n in get_tree().root.find_children("*", "MeshInstance3D", true, false):
			var mi := n as MeshInstance3D
			if mi.mesh == null or not mi.is_visible_in_tree() or car_root.is_ancestor_of(mi):
				continue
			if mi.global_position.distance_to(car_root.global_position) > 8.0:
				continue
			var wb := mi.global_transform * mi.mesh.get_aabb()
			if maxf(wb.size.x, maxf(wb.size.y, wb.size.z)) <= 4.0:
				_near_props.append(wb)
		if _near_props.is_empty():
			_near_props.append(AABB(Vector3(0, -9999, 0), Vector3.ONE))
	for wb in _near_props:
		if (wb as AABB).intersects(eye):
			return false
	return true


var _near_props: Array = []


## Developer, 16 Nov (second time): "he stands up through the roof, then teleports in front of the car, through the door".
## Getting out is now one continuous move with the player's own body, no cut:
##  1. the door swings open (already started by beat 3); the view turns to the opening
##  2. out through the opening at seated height, the head ducked under the roof line (the camera never rises inside)
##  3. up to standing height in the gap between the open door and the body - the hand-over to the player's own camera
##     happens here, at the exact same transform
##  4. the body steps back out of the door's swing, the door shuts beside him (the click), he turns to the house
##  5. control: from exactly where he stands. The player has no physics until then, so nothing can push him.
func _seamless_exit() -> void:
	Engine.set_meta("storm_in_car", false)   # the door opens: the full downpour
	var player: Node3D = get_parent().get_node_or_null("Player") as Node3D
	var cam_p: Camera3D = player.get_node_or_null("Head/Camera3D") as Camera3D
	player.set_physics_process(false)
	player.set_process_input(false)
	player.set("velocity", Vector3.ZERO)
	var f := _door_frame()
	_place_player_at_arrival(true)
	_gliding = true
	await get_tree().process_frame
	if _current_state == State.FINISHED:
		return   # skipped mid-exit: control is already back with the player
	await get_tree().create_timer(0.4).timeout   # the door most of the way open before he moves
	if _current_state == State.FINISHED:
		return   # skipped mid-exit: control is already back with the player
	var from := car_camera.global_transform
	var to := cam_p.global_transform
	var side: Vector3 = f.side
	var hinge: Vector3 = f.hinge
	# out through the opening: just past the door line, at the eye's own height less a duck, level with the gap
	var s_eye := (from.origin - hinge).dot(side)
	var out_pt := from.origin + side * (0.25 - s_eye) + Vector3(0, -0.12, 0)
	# never still under the roof when the eye starts to rise: out past the body's real flank first, at seated height
	var flank := _flank_offset(side)
	if flank > 0.0:
		var s_out := (out_pt - car_root.global_position).dot(side)
		if s_out < flank + 0.3:
			out_pt += side * (flank + 0.3 - s_out)
	out_pt += (f.back as Vector3) * ((to.origin - from.origin).dot(f.back as Vector3) * 0.5)
	var q0 := from.basis.get_rotation_quaternion()
	var q_out := Basis.looking_at((side + Vector3(0, -0.15, 0)).normalized(), Vector3.UP).get_rotation_quaternion()
	var q1 := to.basis.get_rotation_quaternion()
	var fov0 := car_camera.fov
	var fov1 := cam_p.fov
	var glide := create_tween()
	glide.tween_method(func(k: float) -> void:
		var pos: Vector3
		var q: Quaternion
		if k < 0.55:
			var u := smoothstep(0.0, 1.0, k / 0.55)
			pos = from.origin.lerp(out_pt, u)
			q = q0.slerp(q_out, u)
		else:
			var u2 := smoothstep(0.0, 1.0, (k - 0.55) / 0.45)
			pos = out_pt.lerp(to.origin, u2)
			q = q_out.slerp(q1, u2)
		car_camera.global_transform = Transform3D(Basis(q), pos)
		car_camera.fov = lerpf(fov0, fov1, k), 0.0, 1.0, 2.2)
	await glide.finished
	if _current_state == State.FINISHED:
		return   # skipped mid-exit: control is already back with the player
	if is_instance_valid(cam_p):
		car_camera.global_transform = cam_p.global_transform
		cam_p.make_current()
	# 4. a step back out of the door's swing (the camera rides on the body: no cut)
	var aside := _aside_spot(f)
	aside.y = _ground_at(player, aside) + 0.05
	var floor_door := Vector3(2.04, player.global_position.y, -0.45)
	var to_door := floor_door - aside
	var yaw_end := player.rotation.y + wrapf(atan2(-to_door.x, -to_door.z) - player.rotation.y, -PI, PI)
	var step := create_tween().set_parallel(true).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	step.tween_property(player, "global_position", aside, 0.8)
	step.tween_property(player, "rotation:y", lerpf(player.rotation.y, yaw_end, 0.35), 0.8)
	await step.finished
	if _current_state == State.FINISHED:
		return   # skipped mid-exit: control is already back with the player
	# the third wrong detail: stepping clear of the car Noor glances up at the house - a man stands in the upstairs
	# gable window, looking down at her - then turns to the door; when the view settles the window is empty
	var wu := _window_uncle()
	var pitch0 := float(player.get("_pitch"))
	if wu != null:
		var dv := wu.global_position + Vector3(0, 1.55, 0) - cam_p.global_position
		var yaw_win := player.rotation.y + wrapf(atan2(-dv.x, -dv.z) - player.rotation.y, -PI, PI)
		# the head ~12 deg above the centre, a little left of it: the whole figure in the frame, sill to hair
		var up := clampf(atan2(dv.y, Vector2(dv.x, dv.z).length()) - deg_to_rad(12.0) - pitch0, 0.0, deg_to_rad(32.0))
		wu.visible = true
		Engine.set_meta("saw_window_figure", true)   # the dinner payoff: "I was in the kitchen all evening"
		var glance := create_tween().set_parallel(true).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
		glance.tween_property(player, "rotation:y", yaw_win - deg_to_rad(8.0), 0.5)   # stops a little short of him
		glance.tween_property(player, "_pitch", pitch0 + up, 0.5)
		await glance.finished
		if _current_state == State.FINISHED:
			return   # skipped mid-exit: control is already back with the player
		await get_tree().create_timer(0.3).timeout
		if _current_state == State.FINISHED:
			return   # skipped mid-exit: control is already back with the player
	if _ldoor != null:
		var dc := create_tween()
		dc.tween_property(_ldoor, "rotation_degrees:y", 0.0, 0.35).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		dc.tween_callback(func() -> void:
			if _door_close:
				_audio_sfx.stream = _door_close
				_audio_sfx.volume_db = -6.0
				_audio_sfx.pitch_scale = 1.0
				_audio_sfx.play())
		await dc.finished
		if _current_state == State.FINISHED:
			return   # skipped mid-exit: control is already back with the player
	var turn := create_tween().set_parallel(true).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	turn.tween_property(player, "rotation:y", yaw_end, 0.8 if wu != null else 0.7)
	if wu != null:
		turn.tween_property(player, "_pitch", pitch0, 0.8)
	await turn.finished
	if _current_state == State.FINISHED:
		return   # skipped mid-exit: control is already back with the player
	if wu != null and is_instance_valid(wu):
		wu.visible = false
	if player.has_method("reset_safe_spot"):
		player.call("reset_safe_spot")
	_finish_seamless()


## The launcher poses Chachu behind the upstairs front window (meta "at_window") and keeps him hidden on the drive in.
func _window_uncle() -> Node3D:
	var sqd := get_parent().get_node_or_null("StoryQuestDirector")
	var u := sqd.get("uncle_actor") as Node3D if sqd != null else null
	return u if u != null and is_instance_valid(u) and u.has_meta("at_window") else null


func _finish_seamless() -> void:
	if _current_state == State.FINISHED:
		return
	_current_state = State.FINISHED
	Engine.set_meta("storm_in_car", false)
	car_root.visible = false
	_emit_arrival_finished()   # the launcher restores the parked car/HUD/camera first, then the objective.
	_subtitle_label.text = I18N.t("Briar Lane, Gulgasht Colony  -  8:45 PM")
	Typewriter.finish(_subtitle_label)   # a place card, not speech: shown whole
	_subtitle_label.modulate.a = 0.0
	var t := create_tween()
	t.tween_property(_subtitle_label, "modulate:a", 0.85, 0.6)
	t.tween_interval(2.6)
	t.tween_property(_subtitle_label, "modulate:a", 0.0, 0.8)
	t.tween_callback(queue_free)


# =============================================================================
# BEAT 4: TITLE CARD & CLEAN SCENE TRANSITION
# =============================================================================
func _start_beat_4() -> void:
	# Arrival is already visible in the world; no obsolete chapter card.
	_finish_and_load_house()


func _skip_to_night_card() -> void:
	if _skipped:
		return
	_skipped = true
	Engine.set_meta("storm_in_car", false)
	_audio_ambience.stop()
	_audio_voice.stop()
	_audio_sfx.stop()

	if _audio_engine_cabin != null:
		_audio_engine_cabin.stop()
	if _audio_engine_exterior != null:
		_audio_engine_exterior.stop()
	_hide_drive_hint()
	_voicemail_panel.visible = false
	_subtitle_label.text = ""
	if embedded and get_parent().get_node_or_null("Player") != null:
		# Skip from any point in the drive: move the vehicle to its aligned parking pose first.
		_speed = 0.0
		_pos = _end_pos
		_fwd = _end_fwd
		_drive = Drive.DONE
		_apply_pose()
		_place_player_at_arrival()
		_black_overlay.color.a = 0.0
		_finish_seamless()
	else:
		_finish_and_load_house()



func _finish_and_load_house() -> void:
	if _current_state == State.FINISHED:
		return
	_current_state = State.FINISHED

	if embedded:
		# hand control back to the player under the black overlay, then reveal the world and remove the cinematic
		# The parked copy becomes visible in finished's handler; don't render
		# both cars while the cinematic overlay finishes fading out.
		car_root.visible = false
		_place_player_at_arrival()
		_emit_arrival_finished()
		var reveal := create_tween()
		reveal.tween_property(_night_card, "modulate:a", 0.0, 0.8)
		reveal.parallel().tween_property(_black_overlay, "color:a", 0.0, 1.6)
		reveal.tween_callback(queue_free)
		return

	# [P0-02] every transition goes through the loading screen (old scene freed before the new one loads)
	if not ResourceLoader.exists(HOUSE_SCENE_PATH):
		push_error("IntroDirector: no scene at %s" % HOUSE_SCENE_PATH)
		return
	preload("res://scripts/ui/loading_screen.gd").go(get_tree(), HOUSE_SCENE_PATH)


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
	_subtitle_label.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE, Control.PRESET_MODE_MINSIZE, 36)
	_subtitle_label.offset_left = 120.0
	_subtitle_label.offset_right = -120.0
	var sub_bg := StyleBoxFlat.new()
	sub_bg.bg_color = Color(0, 0, 0, 0.6)
	sub_bg.content_margin_left = 18
	sub_bg.content_margin_right = 18
	sub_bg.content_margin_top = 8
	sub_bg.content_margin_bottom = 8
	_subtitle_label.add_theme_stylebox_override("normal", sub_bg)
	_subtitle_label.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_subtitle_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_subtitle_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_subtitle_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_subtitle_label.add_theme_font_size_override("font_size", 22)
	_subtitle_label.add_theme_color_override("font_color", Color(0.95, 0.93, 0.85, 1.0))
	_subtitle_label.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.95))
	_subtitle_label.add_theme_constant_override("shadow_offset_x", 1)
	_subtitle_label.add_theme_constant_override("shadow_offset_y", 1)
	_subtitle_label.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.9))
	_subtitle_label.add_theme_constant_override("outline_size", 3)
	_canvas.add_child(_subtitle_label)

	_voicemail_panel = PanelContainer.new()
	_voicemail_panel.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE, Control.PRESET_MODE_MINSIZE, 30)
	_voicemail_panel.offset_left = 120.0
	_voicemail_panel.offset_right = -120.0
	_voicemail_panel.visible = false

	var vm_style := StyleBoxEmpty.new()
	_voicemail_panel.add_theme_stylebox_override("panel", vm_style)

	_voicemail_label = Label.new()
	_voicemail_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_voicemail_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_voicemail_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_voicemail_label.add_theme_font_size_override("font_size", 18)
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
	_night_title.text = ""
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
	_night_subtitle.text = ""
	_night_subtitle.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_night_subtitle.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_night_subtitle.add_theme_font_size_override("font_size", 15)
	I18N.style_text(_night_subtitle, I18N.ui_lang(), 15)
	_night_subtitle.add_theme_color_override("font_color", Color(0.70, 0.70, 0.75, 0.9))
	_night_card.add_child(_night_subtitle)

	_hint_label = Label.new()
	_hint_label.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	_hint_label.offset_top = -108.0
	_hint_label.offset_bottom = -78.0
	_hint_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_hint_label.add_theme_font_size_override("font_size", 20)
	I18N.style_text(_hint_label, I18N.ui_lang(), 20)
	_hint_label.add_theme_color_override("font_color", Color(1.0, 0.92, 0.6))
	_hint_label.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.95))
	_hint_label.add_theme_constant_override("outline_size", 4)
	_hint_label.modulate.a = 0.0
	_hint_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_canvas.add_child(_hint_label)

	_skip_button = Label.new()
	_skip_button.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	_skip_button.offset_left = -220.0
	_skip_button.offset_top = -30.0
	_skip_button.offset_right = -20.0
	_skip_button.offset_bottom = -10.0
	_skip_button.text = I18N.t("ESC to skip")
	_skip_button.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_skip_button.add_theme_font_size_override("font_size", 11)
	I18N.style_text(_skip_button, I18N.ui_lang(), 11)
	_skip_button.add_theme_color_override("font_color", Color(0.6, 0.6, 0.6, 0.5))
	_skip_button.modulate.a = 0.0
	_canvas.add_child(_skip_button)


func _show_skip_hint() -> void:
	var t := create_tween()
	t.tween_property(_skip_button, "modulate:a", 1.0, 0.8)
	t.tween_interval(3.0)
	t.tween_property(_skip_button, "modulate:a", 0.0, 1.0)


func _set_subtitle(text: String, duration: float) -> void:
	var sl := I18N.sub_lang()
	if sl == "off":
		return
	if sl == "ur":
		I18N.style_text(_subtitle_label, "ur", 22, true)
		text = I18N.sub_str(text)
	_subtitle_label.text = text
	_subtitle_label.modulate.a = 0.0
	Typewriter.reveal(_subtitle_label, duration + 0.25, text.get_slice(":", 0))   # who speaks sets the pace and tone
	var t := create_tween()
	t.tween_property(_subtitle_label, "modulate:a", 1.0, 0.25)
	t.tween_interval(duration)
	t.tween_property(_subtitle_label, "modulate:a", 0.0, 0.4)


func _setup_audio_players() -> void:
	_audio_ambience = AudioStreamPlayer.new()
	_audio_ambience.bus = "Ambient"
	add_child(_audio_ambience)
	_audio_engine_exterior = AudioStreamPlayer3D.new()
	_audio_engine_exterior.name = "CarEngineExterior"
	_audio_engine_exterior.bus = "Ambient"
	_audio_engine_exterior.unit_size = 5.0
	_audio_engine_exterior.max_distance = 90.0
	_audio_engine_exterior.attenuation_model = AudioStreamPlayer3D.ATTENUATION_INVERSE_DISTANCE
	_audio_engine_exterior.attenuation_filter_cutoff_hz = 2400.0
	_audio_engine_exterior.volume_db = -80.0
	add_child(_audio_engine_exterior)
	_audio_engine_cabin = AudioStreamPlayer.new()
	_audio_engine_cabin.name = "CarEngineCabin"
	_audio_engine_cabin.bus = "Ambient"
	_audio_engine_cabin.volume_db = -80.0
	add_child(_audio_engine_cabin)

	_audio_sfx = AudioStreamPlayer.new()
	_audio_sfx.bus = "SFX"
	add_child(_audio_sfx)

	_audio_voice = AudioStreamPlayer.new()
	_audio_voice.bus = "Voice"
	add_child(_audio_voice)

	_audio_wiper = AudioStreamPlayer.new()
	_audio_wiper.name = "WiperSwish"
	_audio_wiper.bus = "SFX" if AudioServer.get_bus_index("SFX") >= 0 else "Master"
	add_child(_audio_wiper)


func _update_wiper_audio() -> void:
	if _audio_wiper == null or _wiper_swish == null or suv_model == null or not is_instance_valid(suv_model):
		return
	var wipers_on: bool = bool(suv_model.get("_wipers_on"))
	var wphase: float = float(suv_model.get("_wphase"))
	if (wipers_on and not _prev_wipers_on) or (wipers_on and wphase < _prev_wiper_phase - 0.35):
		_audio_wiper.stream = _wiper_swish
		_audio_wiper.volume_db = AudioMix.db("sources.car.wiper", -18.0) if _cabin else AudioMix.db("sources.car.wiper", -26.0)
		_audio_wiper.pitch_scale = randf_range(0.96, 1.04)
		_audio_wiper.play()
	_prev_wipers_on = wipers_on
	_prev_wiper_phase = wphase


func _load_audio_assets() -> void:
	var engine := load("res://assets/audio/ambience/fs_car_idle_interior.ogg") as AudioStreamOggVorbis
	if engine:
		engine = engine.duplicate() as AudioStreamOggVorbis
		engine.loop = true
		_car_street_stream = engine
	var exterior := load("res://assets/audio/ambience/fs_alt_engine_idle_outside.ogg") as AudioStreamOggVorbis
	if exterior:
		exterior = exterior.duplicate() as AudioStreamOggVorbis
		exterior.loop = true
		_car_engine_outside_stream = exterior
	if ResourceLoader.exists("res://assets/audio/ui/scratch_001.wav"):
		_radio_scratch = load("res://assets/audio/ui/scratch_001.wav")
	_door_click = load("res://assets/audio/real/horror/car_door_open.ogg")
	_door_close = load("res://assets/audio/real/horror/car_door_close.ogg")
	if ResourceLoader.exists("res://assets/audio/real/horror/wiper_swish.ogg"):
		var ws: AudioStream = (load("res://assets/audio/real/horror/wiper_swish.ogg") as AudioStream)
		if ws != null:
			ws = ws.duplicate() as AudioStream
			if ws is AudioStreamOggVorbis:
				(ws as AudioStreamOggVorbis).loop = false
			_wiper_swish = ws


func _emit_arrival_finished() -> void:
	finished.emit()
	# The launcher may have cached an empty objective before SQD's deferred startup.
	var director: Node = get_parent().get_node_or_null("StoryQuestDirector")
	if is_instance_valid(director) and int(director.get("current_stage")) == 0:
		director.call("set_objective", "Knock on Chachu's door.")

# ---- [20 Nov] braided forest roads ------------------------------------------------------------------------------------

## Both forks are planned on the routes before the forest is built (its side roads, trees cleared off them). The drive
## in: the fork sits on the straight forest road, merging back 34 m before the turn into the forecourt. The drive out:
## between the forecourt and Bilal's motorbike (that beat stays on the shared road), on the straightest stretch.
func _plan_forks(path: Node3D) -> void:
	if not station_mode or path == null:
		return
	var side_roads: Array = []
	if _arr.size() > 300:
		var b := int(_arr_turn_s) - 34
		var a := b - RoadForksScript.SPAN
		if a >= 25:
			_arr_fork = RoadForksScript.plan(_arr, a, b)
			if not _arr_fork.is_empty():
				side_roads.append(_arr_fork["L"])
				side_roads.append(_arr_fork["R"])
	var lo := int(_prefix_m) + 50
	var hi := int(_jungle_len * BILAL_AT) - 30
	if hi - lo >= RoadForksScript.SPAN:
		_dep_fork = RoadForksScript.plan(_route, lo, hi)
		if not _dep_fork.is_empty():
			side_roads.append(_dep_fork["L"])
			side_roads.append(_dep_fork["R"])
	if side_roads.is_empty():
		return
	_jungle.set("branches", side_roads)
	_forks = RoadForksScript.new()


func _fork_hint(show: bool) -> void:
	if _hint_label == null:
		return
	if show:
		if _hint_label.modulate.a < 0.5:
			_hint_label.text = I18N.t("The road splits: steer left or right for a side road")
			_hint_label.modulate.a = 1.0
	elif _hint_label.modulate.a > 0.5:
		_hint_label.modulate.a = 0.0


## Which road: the car's offset from the lane centre a few metres after the fork (left of centre -> left road).
func _fork_side(lat: float) -> int:
	return 1 if lat > 1.0 else (-1 if lat < -1.0 else 0)


func _fork_arrival() -> void:
	if _arr_fork.is_empty() or bool(_arr_fork.get("done", false)):
		return
	var a := int(_arr_fork["a"])
	if _arr_s < float(a + RoadForksScript.DECIDE_AT):
		_fork_hint(_free_drive and _state_time > 2.5 and _arr_s > float(a) - 45.0)
		return
	_arr_fork["done"] = true
	_fork_hint(false)
	var side := _fork_side(_arr_lat) if _free_drive else 0
	if side != 0:
		var b := int(_arr_fork["b"])
		var br: PackedVector3Array = _arr_fork["L"] if side > 0 else _arr_fork["R"]
		var delta := float(br.size() - 1) - float(b - a)
		# the side road is offset_at(DECIDE_AT) off the main road here: the lane offset carries that over, no jump
		_arr_lat -= float(side) * RoadForksScript.offset_at(float(RoadForksScript.DECIDE_AT), float(b - a))
		_arr = RoadForksScript.splice(_arr, a, b, br)
		_arr_turn_s += delta
	if _forks != null:
		_forks.call("chosen", "arr", side)


func _fork_departure() -> void:
	if _dep_fork.is_empty() or bool(_dep_fork.get("done", false)):
		return
	var a := int(_dep_fork["a"])
	if _s < float(a + RoadForksScript.DECIDE_AT):
		_fork_hint(_free_drive and _s > float(a) - 80.0)
		return
	_dep_fork["done"] = true
	_fork_hint(false)
	var c := _route_at(_s)
	var left := Vector3.UP.cross(_route_dir(_s)).normalized()
	var side := _fork_side((_pos - c).dot(left)) if _free_drive else 0
	if side != 0:
		if not _bilal_built:
			_build_bilal_beat()   # placed on the shared road by the original lengths, then shifted with them
		var b := int(_dep_fork["b"])
		var br: PackedVector3Array = _dep_fork["L"] if side > 0 else _dep_fork["R"]
		var delta := float(br.size() - 1) - float(b - a)
		_route = RoadForksScript.splice(_route, a, b, br)
		_route_len = float(_route.size() - 1)
		_jungle_len += delta
		if _bilal_s > 0.0:
			_bilal_s += delta
		_s = _nearest_s(_pos, _s)
	if _forks != null:
		_forks.call("chosen", "dep", side)

