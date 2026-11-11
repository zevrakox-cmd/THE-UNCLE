extends Node3D

## IntroDirector — Authentic PSX-style Prologue & Arrival Sequence (Scene 1: Car Arrival)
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

# --- Scene node references ---------------------------------------------------
## Embedded mode: the cinematic runs INSIDE house.tscn (see intro_launcher.gd) instead of as a separate scene, so the
## colony model is loaded once and there is no scene change / loading screen. The scene then only holds the road, the car
## and the cabin camera; when it finishes it emits `finished` and fades its overlay out instead of calling change_scene.
@export var embedded: bool = false
signal finished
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
	if Engine.max_fps < 60 and Engine.max_fps != 0:
		Engine.max_fps = 60

	_build_ui()
	_load_audio_assets()
	_setup_audio_players()
	_find_suv_rig_nodes()
	_extend_route_with_forest_road()
	_smooth_road_curve()
	_align_parking_endpoint()
	_build_route()
	path_follow.loop = false

	_black_overlay.color = Color(0, 0, 0, 1.0)
	car_camera.make_current()

	_start_beat_1()


## The authored road is a hand-traced polyline with small zig-zags (measured: heading swung up to 244 deg/s and
## reversed direction several times). Resample it every metre and low-pass the XZ positions with a Gaussian
## (sigma ~5 m), fading the effect to zero over the last/first 12 m so the start and the driveway stop are unchanged.
const ROAD_SIGMA_M := 6.0
const ROAD_FADE_M := 12.0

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
		var fade := clampf(minf(float(i), float(n - 1 - i)) * step / ROAD_FADE_M, 0.0, 1.0)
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
## north up the colony's west cross street (x ~ -182, traffic keeps left) from a forest road far to the south, then turns right onto the
## authored colony road. (Points are in the Path3D's local space, like the authored ones; the Gaussian smoothing below rounds the corners.)
const FOREST_APPROACH := [
	Vector3(-168, 0.22, 600), Vector3(-174, 0.22, 560), Vector3(-184, 0.22, 515), Vector3(-193, 0.22, 465),
	Vector3(-197, 0.22, 410), Vector3(-192, 0.22, 355), Vector3(-183, 0.22, 300), Vector3(-177, 0.22, 245),
	Vector3(-178, 0.22, 190), Vector3(-182, 0.22, 140), Vector3(-183, 0.22, 100), Vector3(-183, 0.22, 74),
	Vector3(-181.5, 0.22, 56), Vector3(-177, 0.22, 46), Vector3(-169, 0.22, 41.2), Vector3(-157, 0.22, 39.3),
	Vector3(-141, 0.22, 38.85),
]


func _extend_route_with_forest_road() -> void:
	var path := path_follow.get_parent() as Path3D
	if path == null or path.curve == null or path.curve.point_count < 3:
		return
	var old: Curve3D = path.curve
	var nc := Curve3D.new()
	for v in FOREST_APPROACH:
		nc.add_point(v)
	for i in old.point_count:
		nc.add_point(old.get_point_position(i))
	path.curve = nc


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
	for offset in 6:
		var index := last-offset
		curve.set_point_position(index,target.origin-travel*float(offset)*.85)
		curve.set_point_in(index,-travel*.85/3.0)
		curve.set_point_out(index,travel*.85/3.0)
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
	if _current_state != State.FINISHED and not _skipped:
		if event.is_action_pressed("ui_cancel"):
			_skip_to_night_card()
		elif event is InputEventScreenTouch and event.pressed:
			_skip_to_night_card()


func _process(delta: float) -> void:
	_state_time += delta
	if _current_state == State.BEAT1_DRIVE and not _route.is_empty():
		_update_drive(delta)
	if _current_state == State.BEAT3_EXIT:
		car_camera.look_at(car_root.global_position + Vector3(0, 1.0, 0))
	if _current_state == State.BEAT1_DRIVE or _current_state == State.BEAT2_PARK:
		# Subtle engine vibration on camera
		var shake := 0.0 if A11y.reduce_motion_strength > 0.5 else 1.0
		var vib := clampf(absf(_speed) / 12.0, 0.0, 1.0)
		car_camera.position.y = 2.4 + sin(_state_time * 18.0) * 0.001 * shake * vib
		car_camera.position.x = 0.0 + cos(_state_time * 12.0) * 0.0008 * shake * vib
		car_camera.rotation.z = lerpf(car_camera.rotation.z, clampf(-_yaw_rate * 0.025, -0.05, 0.05) * shake, 1.0 - exp(-4.0 * delta))


func _is_curve_valid() -> bool:
	if path_follow != null and path_follow.get_parent() is Path3D:
		var curve: Curve3D = (path_follow.get_parent() as Path3D).curve
		return curve != null and curve.get_baked_length() > 0.1
	return false


# =============================================================================
# BEAT 1: THE DRIVE (forest road -> colony road, radio missing-persons bulletin, player at the wheel)
# =============================================================================
enum Drive { AUTO, MANUAL, PARKING, DONE }
const JungleRoadScript := preload("res://scripts/cinematics/jungle_road.gd")
const AUTO_SPEED := 12.5            # m/s on the forest road (the car is already moving when the picture fades in)
const MAX_SPEED := 11.0             # m/s the player can reach on the colony road
const SLOW_ZONE_M := 45.0           # last stretch before the driveway: speed capped
const WHEELBASE := 3.0
const JUNGLE_END_Z := 94.0          # the colony's own road geometry starts north of this (local z)
const HANDOVER_BEFORE_M := 26.0     # the wheel is handed over this far before the colony
const PARK_BEFORE_END_M := 18.0     # from here the car brakes itself into the parking pose
const IDLE_AUTOPILOT_S := 4.5       # no input for this long -> autopilot until the player touches the controls
const LATERAL_LIMIT_M := 5.2

var _route: PackedVector3Array = PackedVector3Array()
var _route_len: float = 0.0
var _jungle_len: float = 0.0
var _drive: Drive = Drive.AUTO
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
	_jungle.call("build", _route, _jungle_len)
	# starting pose: first sample, already rolling
	_s = 0.0
	_pos = _route[0]
	_fwd = _route_dir(3.0)
	_speed = AUTO_SPEED
	_drive = Drive.AUTO
	_apply_pose()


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
	if _steering_wheel:
		_steering_wheel.rotation.z = -_steer * 1.7


func _update_drive(delta: float) -> void:
	var dt := minf(delta, 0.05)
	var prev := _pos
	var prev_fwd := _fwd
	match _drive:
		Drive.AUTO:
			_s += _speed * dt
			_pos = _route_at(_s)
			var want := _route_dir(_s + 4.0)
			_fwd = _fwd.slerp(want, 1.0 - exp(-5.0 * dt)).normalized()
			if _s >= _jungle_len - HANDOVER_BEFORE_M:
				_drive = Drive.MANUAL
				_idle_t = 0.0
				_show_drive_hint()
		Drive.MANUAL:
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
	_apply_pose()


func _update_manual(dt: float) -> void:
	var inp := Input.get_vector("ui_left", "ui_right", "ui_up", "ui_down")   # x right+, y back+
	var throttle := -inp.y
	var steer_in := inp.x
	if inp.length() > 0.05:
		_idle_t = 0.0
	else:
		_idle_t += dt
	var cap := MAX_SPEED
	if _s > _route_len - SLOW_ZONE_M:
		cap = 6.5
	if _idle_t > IDLE_AUTOPILOT_S:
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
	_fwd = Vector3(cos(yaw), 0.0, sin(yaw))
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
	_pos.y = c.y
	if _s >= _route_len - PARK_BEFORE_END_M:
		_drive = Drive.PARKING
		_park_t = 0.0
		_park_from_pos = _pos
		_park_from_fwd = _fwd
		_park_from_speed = maxf(_speed, 0.0)
		var dist := Vector3(_end_pos.x - _pos.x, 0.0, _end_pos.z - _pos.z).length()
		_park_dur = clampf(2.0 * dist / maxf(_park_from_speed, 1.5), 2.5, 9.0)
		_hide_drive_hint()


func _show_drive_hint() -> void:
	if _hint_label == null:
		return
	_hint_label.text = I18N.t("You have the wheel:  W / S  accelerate - brake     A / D  steer")
	_hint_label.modulate.a = 0.0
	var t := create_tween()
	t.tween_property(_hint_label, "modulate:a", 1.0, 0.5)
	t.tween_interval(9.0)
	t.tween_property(_hint_label, "modulate:a", 0.0, 1.0)


func _hide_drive_hint() -> void:
	if _hint_label != null:
		_hint_label.modulate.a = 0.0


func _start_beat_1() -> void:
	_current_state = State.BEAT1_DRIVE
	_state_time = 0.0

	# Fade in from black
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

	_show_skip_hint()
	car_camera.rotation.x = -0.15   # chase camera: behind and above the car, looking down the road

	# Radio bulletin cues
	get_tree().create_timer(1.2).timeout.connect(func() -> void:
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

	get_tree().create_timer(13.5).timeout.connect(func() -> void:
		if _current_state == State.BEAT1_DRIVE:
			create_tween().tween_property(_voicemail_panel, "modulate:a", 0.0, 0.8)
	)
	get_tree().create_timer(0.4).timeout.connect(func() -> void:
		var radio_voice: AudioStream = null
		var rv_path := I18N.voice_path("res://assets/audio/voice/radio_bulletin.mp3")
		if rv_path.ends_with(".mp3") and ResourceLoader.exists("res://assets/audio/voice_or/radio_bulletin.wav"):
			rv_path = "res://assets/audio/voice_or/radio_bulletin.wav"   # re-voiced newsreader (tools/openrouter_tts.py --only radio_bulletin)
		if ResourceLoader.exists(rv_path):
			radio_voice = load(rv_path) as AudioStream
		elif ResourceLoader.exists("res://assets/audio/voice/radio_bulletin.wav"):
			radio_voice = load("res://assets/audio/voice/radio_bulletin.wav") as AudioStream
		if radio_voice:
			_audio_voice.stream = radio_voice
			_audio_voice.volume_db = 0.0
			_audio_voice.play()
		_set_subtitle("Newsreader: \"...Police continue searching for two residents who went missing near Gulshan Enclave earlier this week. Residents are advised to avoid isolated roads after dark...\"", 9.2)

		get_tree().create_timer(9.4).timeout.connect(func() -> void:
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
				_set_subtitle("Arham: \"That's comforting.\"", 2.2)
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
	park_tween.tween_callback(func() -> void:
		_audio_ambience.stop()
		if _audio_engine_exterior != null:
			_audio_engine_exterior.stop()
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
		_audio_sfx.volume_db = -12.0
		_audio_sfx.play()

	# Swing open driver door LDoor on hinge
	if _ldoor:
		var dt := create_tween()
		dt.tween_property(_ldoor, "rotation_degrees:y", -62.0, 0.9)\
			.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)

	# The camera swings round to the driver's side of the parked wagon while the driver gets out (looks at the car, see _process).
	var cam_tween := create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	cam_tween.tween_property(car_camera, "position", Vector3(-5.4, 1.9, 1.2), 2.6)
	cam_tween.tween_interval(0.5)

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

	if embedded:
		# hand control back to the player under the black overlay, then reveal the world and remove the cinematic
		# The parked copy becomes visible in finished's handler; don't render
		# both cars while the cinematic overlay finishes fading out.
		car_root.visible = false
		finished.emit()
		var reveal := create_tween()
		reveal.tween_property(_night_card, "modulate:a", 0.0, 0.8)
		reveal.parallel().tween_property(_black_overlay, "color:a", 0.0, 1.6)
		reveal.tween_callback(queue_free)
		return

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
	_night_title.text = I18N.t("BRIAR LANE")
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
	_night_subtitle.text = I18N.t("8:45 PM • An Ordinary Evening")
	_night_subtitle.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_night_subtitle.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_night_subtitle.add_theme_font_size_override("font_size", 15)
	_night_subtitle.add_theme_color_override("font_color", Color(0.70, 0.70, 0.75, 0.9))
	_night_card.add_child(_night_subtitle)

	_hint_label = Label.new()
	_hint_label.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	_hint_label.offset_top = -108.0
	_hint_label.offset_bottom = -78.0
	_hint_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_hint_label.add_theme_font_size_override("font_size", 20)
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
	var sl := I18N.sub_lang()
	if sl == "off":
		return
	if sl == "ur":
		I18N.style_text(_subtitle_label, "ur", 22, true)
		text = I18N.sub_str(text)
	_subtitle_label.text = text
	_subtitle_label.modulate.a = 0.0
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

	_audio_sfx = AudioStreamPlayer.new()
	_audio_sfx.bus = "SFX"
	add_child(_audio_sfx)

	_audio_voice = AudioStreamPlayer.new()
	_audio_voice.bus = "Voice"
	add_child(_audio_voice)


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
	_door_click = load("res://assets/models/vehicles/arrival_sedan/audio/Car_Door_Open.ogg")
