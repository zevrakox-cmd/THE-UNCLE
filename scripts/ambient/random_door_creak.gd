extends Node
class_name RandomDoorCreak

## RandomDoorCreak — once every minute, each door in the house has a 5% chance
## of emitting a single creak from its position. No door moves; the player
## just hears a tiny "the house is alive" cue.
##
## Implementation: a 1s timer; every tick we increment per-door counters and
## when one crosses its random threshold (in [0..1200] ticks = 0..20 minutes)
## we fire a creak and re-roll. This avoids per-frame RNG calls and keeps the
## system under 0.1ms/frame.

const DOOR_GROUP := "door"
const TICK_INTERVAL := 1.0  # seconds — the "1 minute / 5%" probability grid
# 5% chance per minute => p = 0.05 per 60 ticks => 1 in 1200 ticks.
const CREAK_THRESHOLD_TICKS := 1200
const MIN_DELAY_TICKS := 200  # never fire within the first ~3.3 min of a run

var _tick_acc: float = 0.0
var _doors: Array[Node3D] = []
var _cooldowns: Array[int] = []  # per-door tick countdown; <= 0 => eligible

func _ready() -> void:
	# Defer one frame so all interactables have registered their groups.
	call_deferred("_collect_doors")

func _collect_doors() -> void:
	_doors.clear()
	_cooldowns.clear()
	for n in get_tree().get_nodes_in_group(DOOR_GROUP):
		if n is Node3D:
			_doors.append(n)
			# Stagger initial delays so doors don't all fire near minute 0.
			_cooldowns.append(randi_range(MIN_DELAY_TICKS, CREAK_THRESHOLD_TICKS))

func _process(delta: float) -> void:
	if Night and Night.survived:
		return
	_tick_acc += delta
	if _tick_acc < TICK_INTERVAL:
		return
	_tick_acc = 0.0
	_tick_once()

func _tick_once() -> void:
	if _doors.is_empty():
		# Doors may not have spawned yet; try collecting again.
		_collect_doors()
		if _doors.is_empty():
			return
	for i in _doors.size():
		_cooldowns[i] -= 1
		if _cooldowns[i] <= 0:
			_fire_creak(_doors[i])
			# Re-arm with another random window.
			_cooldowns[i] = randi_range(MIN_DELAY_TICKS, CREAK_THRESHOLD_TICKS)

func _fire_creak(door: Node3D) -> void:
	if Audio and Audio.has_method("play_creak"):
		Audio.play_creak(door.global_position)