extends Interactable

## Climbable: a ladder, stairs, or rope. Pressing E toggles a climb
## state — while climbing, the player's CharacterBody3D is moved along
## the climbable's local +Y at climb_speed while the player holds W/S
## (forward / back). Releasing E or jumping cancels the climb.

## Vertical speed (metres per second) the player travels up/down while climbing.
@export var climb_speed: float = 1.8
## When true, the prompt reads "Climb Stairs" and the climb axis is treated as stairs.
@export var is_stairs: bool = false
## Verb shown on the interact prompt (default "Climb").
@export var climb_prompt: String = "Climb"

var _climbing: bool = false
var _climb_top_y: float = 0.0
var _climb_bottom_y: float = 0.0

## Derives the climb Y range from any attached BoxShape3D, sets the prompt, and latches in.
func _ready() -> void:
	super._ready()
	prompt = climb_prompt if not is_stairs else "Climb Stairs"
	# Treat the climbable's local Y as the climb axis. The player walks
	# into the collider and presses E to latch on.
	var extents := Vector3(0.5, 1.5, 0.5)
	# Try to derive extents from a CollisionShape3D if present.
	for c in get_children():
		if c is CollisionShape3D and c.shape is BoxShape3D:
			extents = (c.shape as BoxShape3D).size * 0.5
			break
	_climb_bottom_y = global_position.y - extents.y
	_climb_top_y = global_position.y + extents.y

## Toggles the climb state: snaps the player to the base + zeroes velocity on start.
func interact() -> void:
	var player: Node = Game.player as Node
	if player == null:
		return
	_climbing = not _climbing
	if _climbing:
		# Snap the player to the base of the climbable.
		var snap_pos: Vector3 = global_position
		snap_pos.y = (player as Node3D).global_position.y
		(player as Node3D).global_position = snap_pos
		(player as CharacterBody3D).velocity = Vector3.ZERO
		Game.show_message("Climbing. [E] release.", 1.6)
		prompt = "Release"
	else:
		Game.show_message("Stepped off.", 1.0)
		prompt = climb_prompt if not is_stairs else "Climb Stairs"

## Drives the climb motion along local Y while E is held, clamping at the top/bottom.
func _process(delta: float) -> void:
	if not _climbing:
		return
	var player: Node = Game.player as Node
	if player == null:
		_climbing = false
		return
	# Only drive climb motion while E is held (after a fresh press).
	if not Input.is_action_pressed("interact"):
		_climbing = false
		prompt = climb_prompt if not is_stairs else "Climb Stairs"
		return
	# W = up, S = down.
	var up_amount: float = 0.0
	if Input.is_action_pressed("ui_up"):
		up_amount += 1.0
	if Input.is_action_pressed("ui_down"):
		up_amount -= 1.0
	# Apply directly to global Y (climbable axis). Clamp at the top.
	var new_y: float = clampf(
		(player as Node3D).global_position.y + up_amount * climb_speed * delta,
		_climb_bottom_y,
		_climb_top_y
	)
	(player as Node3D).global_position.y = new_y
	# Slight footstep noise while climbing.
	if absf(up_amount) > 0.1 and typeof(Game) != TYPE_NIL and Game != null and Game.has_method("emit_noise"):
		Game.emit_noise((player as Node3D).global_position, 0.15)
