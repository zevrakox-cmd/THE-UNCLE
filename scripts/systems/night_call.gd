extends Node3D

const Gate := preload("res://scripts/systems/blackout_scare_gate.gd")
const CALL_PATH := "res://assets/audio/voice_final/%s/barks/bark_call_noor.ogg"
const CELLAR := Vector3(5.0, -0.7, -22.8)

var _audio: AudioStreamPlayer3D
var _heard_at := Vector3.INF
var calls := 0


func _ready() -> void:
	var lang := "ur" if String(A11y.voice_language) == "ur" else "en"
	var path := CALL_PATH % lang
	if not ResourceLoader.exists(path):
		set_process(false)
		return
	_audio = AudioStreamPlayer3D.new()
	_audio.stream = load(path) as AudioStream
	_audio.bus = "Voice"
	_audio.unit_size = 3.5
	_audio.max_distance = 18.0
	add_child(_audio)


func _process(_delta: float) -> void:
	var director := get_parent()
	if int(director.current_stage) != int(director.StoryStage.STEALTH_SURVIVAL):
		return
	if not Gate.allows(director) or not A11y.voices_on:
		_audio.stop()
		return
	var player := director.get("player") as Node3D
	var position := player.global_position
	var distance := position.distance_to(CELLAR)
	if calls == 0 and distance >= 3.0 and distance <= 8.0 and position.z < -15.0:
		_heard_at = position
		_play(CELLAR, -4.0)
	elif calls == 1 and not _audio.playing and position.distance_to(_heard_at) >= 3.0 and position.z > _heard_at.z + 2.0:
		var behind := _heard_at - position
		behind.y = 0.0
		_play(position + behind.normalized() * 3.0 + Vector3.UP * 1.2, -13.0)
		set_process(false)


func _play(origin: Vector3, db: float) -> void:
	_audio.global_position = origin
	_audio.volume_db = db
	_audio.play()
	calls += 1
	print("[NightCall] play ", calls)
