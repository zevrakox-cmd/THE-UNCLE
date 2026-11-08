extends Node3D
class_name WaterDrip

## WaterDrip — every 2..5 minutes, plays a faint water-drip SFX at the
## bathroom sink. No visible water animation (per spec).
##
## The click/drip WAV is generated procedurally on first use (no imports).
## We schedule via a 1s tick and decrement a single countdown — well under
## 0.1ms/frame.

const SINK_POS := Vector3(2.0, 1.0, 1.2)  # matches house_builder.gd SinkProp
const DRIP_WAV_PATH := "res://assets/audio/drip.tres"
const MIN_DELAY_S := 120.0   # 2 minutes
const MAX_DELAY_S := 300.0   # 5 minutes

var _next_drip_at: float = 0.0
var _tick_acc: float = 0.0
const TICK_S := 1.0

func _ready() -> void:
	_ensure_drip_wav()
	_next_drip_at = randf_range(MIN_DELAY_S, MAX_DELAY_S)
	position = SINK_POS

func _process(delta: float) -> void:
	if Night and Night.survived:
		return
	_tick_acc += delta
	if _tick_acc < TICK_S:
		return
	_tick_acc = 0.0
	_next_drip_at -= TICK_S
	if _next_drip_at <= 0.0:
		_next_drip_at = randf_range(MIN_DELAY_S, MAX_DELAY_S)
		_play_drip()

func _play_drip() -> void:
	if Audio == null or not Audio.has_method("play_sfx"):
		return
	if not ResourceLoader.exists(DRIP_WAV_PATH):
		return
	Audio.play_sfx(load(DRIP_WAV_PATH), -14.0)

func _ensure_drip_wav() -> void:
	if ResourceLoader.exists(DRIP_WAV_PATH):
		return
	var dir_path := DRIP_WAV_PATH.get_base_dir()
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(dir_path))
	var sr := 22050
	var dur := 0.05
	var n := int(sr * dur)
	var data := PackedByteArray()
	data.resize(n * 2)
	for i in range(n):
		var t := float(i) / sr
		# Drip = damped 1.4kHz sine with a tiny noise click on top.
		var env: float = exp(-t * 60.0)
		var s: float = sin(t * 1400.0 * TAU) * 0.3 * env
		s += (randf() * 2.0 - 1.0) * 0.05 * env
		var v: int = int(clampf(s, -1.0, 1.0) * 32767.0)
		data[i * 2] = v & 0xFF
		data[i * 2 + 1] = (v >> 8) & 0xFF
	var a := AudioStreamWAV.new()
	a.format = AudioStreamWAV.FORMAT_16_BITS
	a.mix_rate = sr
	a.data = data
	ResourceSaver.save(a, DRIP_WAV_PATH)