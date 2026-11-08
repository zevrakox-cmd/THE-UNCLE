extends Node
class_name PhotoTilt

## PhotoTilt — over 2..3 minutes, one of the wall photo bodies (kitchen,
## dining, hallway — i.e. the StoryDetails "story_photos" group) tilts 1..3
## degrees, then slowly tilts back. The player perceives it as "something
## brushed past" — a passive poltergeist cue.
##
## Implementation: we use StoryDetails' spawned photo bodies (group
## "story_photos") + the static house.tscn Photo1..Photo4_Trick nodes
## (group "photo" via family_photo.gd). We tilt the rotation.z a small
## amount via a Tween so the motion is smooth.
##
## Re-arms after each event so multiple frames tilt across the night.

const PHOTO_GROUPS: Array[String] = ["story_photos", "photo"]
const MIN_INTERVAL_S := 120.0  # 2 minutes
const MAX_INTERVAL_S := 180.0  # 3 minutes
const MIN_TILT_DEG := 1.0
const MAX_TILT_DEG := 3.0
const TILT_DURATION_S := 4.0   # ease out then back
const SETTLE_DURATION_S := 6.0
# Initial cooldown scaling — first eligible photo waits ~36..54s so the first
# event is sooner than the steady-state MIN_INTERVAL_S.
const INITIAL_COOLDOWN_SCALE := 0.3
const TICK_S := 1.0

var _eligible: Array[Node3D] = []
var _cooldowns: Array[float] = []
var _tick_acc: float = 0.0

func _ready() -> void:
	call_deferred("_refresh")

func _refresh() -> void:
	_eligible.clear()
	_cooldowns.clear()
	for g in PHOTO_GROUPS:
		for n in get_tree().get_nodes_in_group(g):
			if n is Node3D:
				if not _eligible.has(n):
					_eligible.append(n)
	for i in _eligible.size():
		_cooldowns.append(randf_range(MIN_INTERVAL_S * INITIAL_COOLDOWN_SCALE, MAX_INTERVAL_S * INITIAL_COOLDOWN_SCALE))

func _process(delta: float) -> void:
	if Night and Night.survived:
		return
	_tick_acc += delta
	if _tick_acc < TICK_S:
		return
	_tick_acc = 0.0
	if _eligible.is_empty():
		_refresh()
		return
	for i in _eligible.size():
		_cooldowns[i] -= TICK_S
		if _cooldowns[i] <= 0.0:
			_cooldowns[i] = randf_range(MIN_INTERVAL_S, MAX_INTERVAL_S)
			_trigger_tilt(_eligible[i])
			break  # only one at a time

func _trigger_tilt(photo: Node3D) -> void:
	var dir: float = 1.0 if randf() < 0.5 else -1.0
	var tilt: float = deg_to_rad(randf_range(MIN_TILT_DEG, MAX_TILT_DEG)) * dir
	var start_z: float = photo.rotation.z
	var peak_z: float = start_z + tilt
	var tween := create_tween()
	tween.tween_property(photo, "rotation:z", peak_z, TILT_DURATION_S).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	tween.tween_property(photo, "rotation:z", start_z, SETTLE_DURATION_S).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)