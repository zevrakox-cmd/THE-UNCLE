extends Node3D

const DRONE := "res://assets/audio/real/horror/deep_room_drone.ogg"
const STAIR_CREAK := "res://assets/audio/ambience/house/wood_settle_02.ogg"
const BENCH_CREAK := "res://assets/audio/ambience/house/wood_settle_03.ogg"

var _drone: AudioStreamPlayer3D
var _creak: AudioStreamPlayer3D
var _underfoot := false
var _box := false
var _level_db := -58.0


func _ready() -> void:
	_drone = _source("CellarDrone", 5.0)
	var stream := (load(DRONE) as AudioStreamOggVorbis).duplicate() as AudioStreamOggVorbis
	stream.loop = true
	_drone.stream = stream
	_drone.global_position = Vector3(5.0, -1.7, -24.4)
	_creak = _source("CellarCreak", 2.8)


func update_position(pos: Vector3) -> void:
	if _box:
		return
	var stairs := pos.x > 3.95 and pos.x < 6.05 and pos.z < -19.15 and pos.z > -23.2
	var room := pos.x > 2.0 and pos.x < 8.0 and pos.z <= -23.2 and pos.z > -26.0
	if pos.y > 0.5 or not (stairs or room):
		_level_db = -58.0
		_underfoot = false
		return
	_level_db = lerpf(-39.0, -26.0, clampf((0.4 - pos.y) / 2.8, 0.0, 1.0))
	if not _underfoot:
		_underfoot = true
		_play_creak(STAIR_CREAK, Vector3(5.7, -0.9, -21.5), -19.0, 0.81)


func begin_box() -> void:
	_box = true
	_level_db = -22.0
	_play_creak(BENCH_CREAK, Vector3(5.6, -1.5, -25.6), -21.0, 0.82)


func lean_in() -> void:
	_level_db = -17.0
	_play_creak(STAIR_CREAK, Vector3(5.0, -1.1, -22.1), -14.0, 0.73)


func release() -> void:
	_box = false
	_level_db = -58.0


func _process(delta: float) -> void:
	if _level_db > -55.0 and not _drone.playing:
		_drone.volume_db = -58.0
		_drone.play()
	if _drone.playing:
		_drone.volume_db = move_toward(_drone.volume_db, _level_db, delta * 6.0)
		if _level_db <= -55.0 and _drone.volume_db <= -55.0:
			_drone.stop()


func _source(label: String, units: float) -> AudioStreamPlayer3D:
	var source := AudioStreamPlayer3D.new()
	source.name = label
	source.bus = "Ambient"
	source.unit_size = units
	source.max_distance = 14.0
	source.attenuation_filter_cutoff_hz = 1700.0
	add_child(source)
	return source


func _play_creak(path: String, pos: Vector3, db: float, pitch: float) -> void:
	_creak.stream = load(path) as AudioStream
	_creak.global_position = pos
	_creak.volume_db = db
	_creak.pitch_scale = pitch
	_creak.play()
