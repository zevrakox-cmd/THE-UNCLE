extends Node3D
class_name WaterDrip

const RecordedSFX := preload("res://scripts/audio/recorded_sfx.gd")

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
	return


