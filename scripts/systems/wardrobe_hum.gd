extends Node3D

const Gate := preload("res://scripts/systems/blackout_scare_gate.gd")
const HUM := "res://assets/audio/vocal/long_low_hum.tres"
const BREATH := "res://assets/audio/vocal/breathing.tres"

var fired := false
var _spot: Node3D
var _audio: AudioStreamPlayer3D
var _wait := 0.0
var _phase := 0


func _ready() -> void:
	_spot = get_parent().get("closet_hide_spot") as Node3D
	_audio = AudioStreamPlayer3D.new()
	_audio.bus = "SFX"
	_audio.unit_size = 1.6
	_audio.max_distance = 8.0
	_audio.attenuation_filter_cutoff_hz = 2400.0
	add_child(_audio)
	_spot.connect("hidden_changed", _on_hidden_changed)
	set_process(false)


func _on_hidden_changed(hidden: bool) -> void:
	if hidden and not fired:
		_wait = randf_range(4.0, 8.0)
		set_process(true)
	elif not hidden:
		_stop()


func _process(delta: float) -> void:
	var safe := Gate.allows(get_parent(), true)
	if not safe and _phase != 0:
		_stop()
		return
	if not safe:
		return
	_wait -= delta
	if _wait > 0.0:
		return
	match _phase:
		0:
			fired = true
			_phase = 1
			_audio.global_position = _spot.call("get_search_point") + Vector3.UP * 1.2
			_play(HUM, 0.9715, -12.0)
			_wait = 3.2
			print("[WardrobeHum] hum outside wardrobe")
		1:
			_phase = 2
			_play(BREATH, 0.94, -17.0)
			_wait = 1.1
		2:
			_phase = 3
			var away := (_audio.global_position - _spot.global_position)
			away.y = 0.0
			var retreat := create_tween()
			retreat.tween_property(_audio, "global_position", _audio.global_position + away.normalized() * 2.0, 1.35)
			retreat.parallel().tween_property(_audio, "volume_db", -42.0, 1.35)
			_wait = 1.4
		_:
			_stop()


func _play(path: String, pitch: float, db: float) -> void:
	_audio.stream = load(path) as AudioStream
	_audio.pitch_scale = pitch
	_audio.volume_db = db
	_audio.play()


func _stop() -> void:
	_audio.stop()
	_phase = 0
	set_process(false)
