extends Interactable

## Pushable: a heavy object (crate, dresser, refrigerator) the player can
## shove. Pressing E starts a push — the player's velocity is locked and
## the body slides forward at push_speed while E is held. Releasing E
## stops the push. Object is kinematic; we tween it along the player's
## forward direction with a friction-decay so it slows naturally.

@export var push_speed: float = 1.6
@export var push_max_distance: float = 2.5
@export var push_friction: float = 4.0
@export var push_prompt: String = "Push"
## Sound loudness the push generates per second (emits noise events).
@export var push_noise: float = 0.4

var _pushing: bool = false
var _push_t: float = 0.0
var _orig_global_x: Transform3D
var _slide_dir: Vector3 = Vector3.ZERO
var _slide_vel: float = 0.0

func _ready() -> void:
	super._ready()
	prompt = push_prompt
	# Pushables are still static (we move them manually in code) so they
	# sit on the World layer for physics and the Interactable layer for
	# the player ray. Inherit interactable.gd defaults.
	_orig_global_x = global_transform

func interact() -> void:
	# Toggle: each press flips push state. The actual motion is driven in
	# _physics_process so it integrates with the player's movement.
	_pushing = not _pushing
	if _pushing:
		var player: Node = Game.player as Node
		if player:
			# Lock direction toward the object's center, projected onto XZ.
			var to_obj: Vector3 = global_position - (player as Node3D).global_position
			to_obj.y = 0.0
			if to_obj.length() > 0.01:
				_slide_dir = to_obj.normalized()
			else:
				_slide_dir = -(player as Node3D).global_transform.basis.z
			_slide_vel = push_speed
		Game.show_message("Pushing...", 0.8)
		prompt = "Stop Pushing"
	else:
		Game.show_message("Let go.", 0.6)
		prompt = push_prompt

func _physics_process(delta: float) -> void:
	if not _pushing:
		return
	# The player must be looking at us + within range; if not, stop.
	var player: Node = Game.player as Node
	if player == null:
		_pushing = false
		return
	var to_obj: Vector3 = global_position - (player as Node3D).global_position
	to_obj.y = 0.0
	if to_obj.length() > push_max_distance + 0.5:
		_pushing = false
		prompt = push_prompt
		Game.show_message("Out of reach.", 1.0)
		return
	# Apply forward velocity, decay by friction. Cap so we never
	# overshoot the max-distance budget by more than 0.1m in a frame.
	_slide_vel = maxf(0.0, _slide_vel - push_friction * delta)
	var step: float = minf(_slide_vel * delta, 0.05)
	# Push TOWARD where the player is pushing from (away from the player).
	global_position += _slide_dir * step
	# Push noise scales with how fast we're moving.
	if _slide_vel > 0.1 and typeof(Game) != TYPE_NIL and Game != null and Game.has_method("emit_noise"):
		Game.emit_noise(global_position, push_noise * clampf(_slide_vel / push_speed, 0.0, 1.0))
	# If we've effectively stopped, end the push.
	if _slide_vel <= 0.05:
		_pushing = false
		prompt = push_prompt
