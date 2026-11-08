extends Node3D
class_name DustMotes

## DustMotes — tiny GPUParticles3D drifting in the dining-room sunlight stream.
## Only visible when the player's flashlight is ON (so the beam catches them).
## Lifetime ~5s, slow upward drift, fade in/out.
##
## Added as a child of the dining-room scene. Designed to be very cheap
## (under 0.1ms/frame): the particles are processed entirely on the GPU;
## we only poll Night.survived and the flashlight state once a second.

const DINING_POS := Vector3(16.0, 1.6, 2.0)  # roughly under the warm overhead light
const POLL_INTERVAL := 0.5  # seconds between flashlight-state polls
const FLASHLIGHT_DETECT_RANGE := 14.0  # how close the player needs to be

var _particles: GPUParticles3D
var _poll_acc: float = 0.0
var _visible_cached: bool = false

func _ready() -> void:
	visible = false
	set_process(false)

func _build_alpha_ramp() -> GradientTexture1D:
	var g := Gradient.new()
	g.add_point(0.0, Color(1.0, 0.9, 0.6, 0.0))
	g.add_point(0.2, Color(1.0, 0.9, 0.6, 0.55))
	g.add_point(0.7, Color(1.0, 0.9, 0.6, 0.45))
	g.add_point(1.0, Color(1.0, 0.9, 0.6, 0.0))
	var gt := GradientTexture1D.new()
	gt.gradient = g
	return gt

func _process(delta: float) -> void:
	# Cheap poll: just a visibility flag flip every POLL_INTERVAL seconds.
	_poll_acc += delta
	if _poll_acc < POLL_INTERVAL:
		return
	_poll_acc = 0.0
	if Night and Night.survived:
		if _visible_cached:
			_particles.emitting = false
			_particles.visible = false
			_visible_cached = false
		return
	var should_show := _player_flashlight_nearby()
	if should_show != _visible_cached:
		_visible_cached = should_show
		_particles.emitting = should_show
		_particles.visible = should_show

func _player_flashlight_nearby() -> bool:
	var player := Game.player if Game else null
	if player == null:
		return false
	if not player.has_method("is_flashlight_on"):
		return false
	if not player.is_flashlight_on():
		return false
	return player.global_position.distance_to(global_position) < FLASHLIGHT_DETECT_RANGE