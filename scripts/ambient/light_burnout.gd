extends Node
class_name LightBurnout

## LightBurnout — once per night, after 15+ minutes, one of the room lights
## briefly dies (2s) then recovers. The dining-room warm light is the FIRST
## to go (the story says it's "the only one that never goes out" — this is
## the house lying to you).
##
## The first burnout fires at ~16 minutes (after the 15-minute delay) so it
## lands in the middle of ACT_2. We grab the dining light by scanning all
## OmniLight3D nodes in the RoomBuilder subtree and picking the one nearest
## to the known dining position (ROOM * 4, 2.8, 0.5) = (16, 2.8, 2.0).

const SECONDS_PER_MINUTE := 60.0
const ROOM := 4.0
const DINING_LIGHT_POS := Vector3(ROOM * 4.0, 2.8, 0.5)  # matches house_builder.gd
const FIRST_FIRE_MINUTES := 16.0  # 16 min into the night (after the 15-min spec)
const FIRST_FIRE_AFTER_S := FIRST_FIRE_MINUTES * SECONDS_PER_MINUTE
const BURNOUT_DURATION := 2.0  # seconds the light is at zero
const RECOVER_DURATION := 1.5  # seconds to ramp back to base
# Minimum energy during outage so we don't fully black out the world (keeps
# ambient/env lighting as the only source). 0.0 = full black; 0.05 = dim.
const OUTAGE_ENERGY := 0.05
# State machine values for clarity (instead of bare integers).
const STATE_WAITING := 0
const STATE_OUT := 1
const STATE_RECOVERING := 2

var _target: OmniLight3D = null
var _base_energy: float = 0.0
var _fire_at: float = -1.0
var _fire_done: bool = false
var _state: int = STATE_WAITING
var _state_timer: float = 0.0

func _ready() -> void:
	call_deferred("_initialize")

func _initialize() -> void:
	_target = _find_dining_light()
	if _target != null:
		_base_energy = _target.light_energy
	_fire_at = FIRST_FIRE_AFTER_S

func _find_dining_light() -> OmniLight3D:
	# Look for the RoomBuilder node and scan its OmniLight3D children.
	var room_builder := get_tree().get_root().find_child("RoomBuilder", true, false)
	if room_builder == null:
		return null
	var best: OmniLight3D = null
	var best_d: float = INF
	for child in room_builder.get_children():
		if child is OmniLight3D:
			var d: float = (child as OmniLight3D).position.distance_to(DINING_LIGHT_POS)
			if d < best_d:
				best_d = d
				best = child
	return best

func _process(delta: float) -> void:
	if Night and Night.survived:
		_restore_if_needed()
		return
	if _fire_done or _target == null:
		return
	var now: float = Time.get_ticks_msec() / 1000.0
	if _state == STATE_WAITING:
		if now >= _fire_at:
			_state = STATE_OUT
			_state_timer = 0.0
			_target.light_energy = _base_energy * OUTAGE_ENERGY
	elif _state == STATE_OUT:
		_state_timer += delta
		# Keep it dim for the full 2s.
		_target.light_energy = _base_energy * OUTAGE_ENERGY
		if _state_timer >= BURNOUT_DURATION:
			_state = STATE_RECOVERING
			_state_timer = 0.0
	elif _state == STATE_RECOVERING:
		_state_timer += delta
		var k: float = clampf(_state_timer / RECOVER_DURATION, 0.0, 1.0)
		_target.light_energy = _base_energy * lerpf(OUTAGE_ENERGY, 1.0, k)
		if k >= 1.0:
			_target.light_energy = _base_energy
			_state = STATE_WAITING
			_fire_done = true

func _restore_if_needed() -> void:
	if _target != null and _state != STATE_WAITING:
		_target.light_energy = _base_energy
		_state = STATE_WAITING