extends Node
## CinematicCamera — the camera takes over on key story moments.
##
## Triggered events:
##   - zoom_to_tape(tape_node):  slow zoom in on a found tape (2s) then back out
##   - dinner_chair_dolly(chair_node):  dolly to face level -> chin -> hands
##   - read_note():  push 5cm forward over 0.5s, hold, pull back
##   - front_door_lift():  lift to a low-angle looking up at the door
##
## All cinematics:
##   * Are interruptible by any player movement / look input.
##   * Restore the previous camera transform when done (or interrupted).
##   * Are cheap (single tween per beat) and only one at a time.

const ROOT_PATH := "CinematicCamera"

var _active: bool = false
var _active_kind: String = ""
var _tween: Tween = null

# Snapshot of the player's Head/Camera3D pose, taken when a cinematic starts.
var _snap_head_pos: Vector3 = Vector3.ZERO
var _snap_head_rot: Vector3 = Vector3.ZERO
var _snap_cam_pos: Vector3 = Vector3.ZERO
var _snap_cam_rot: Vector3 = Vector3.ZERO

# Reference to the player's camera (cached on first run).
var _cam: Camera3D = null
var _head: Node3D = null
var _player: Node3D = null

func _ready() -> void:
	# Run regardless of pause so card-style cinematics keep working.
	process_mode = Node.PROCESS_MODE_ALWAYS

func _ensure_player_refs() -> bool:
	if _cam and is_instance_valid(_cam):
		return true
	if Game == null or Game.player == null:
		return false
	_player = Game.player
	_head = _player.get_node_or_null("Head") as Node3D
	_cam = _player.get_node_or_null("Head/Camera3D") as Camera3D
	return _cam != null and _head != null

func is_active() -> bool:
	return _active

func _begin(kind: String) -> bool:
	if _active:
		return false
	if not _ensure_player_refs():
		return false
	_active = true
	_active_kind = kind
	_snap_head_pos = _head.position
	_snap_head_rot = _head.rotation
	_snap_cam_pos = _cam.position
	_snap_cam_rot = _cam.rotation
	return true

func _finish() -> void:
	if _tween and _tween.is_valid():
		_tween.kill()
	_tween = null
	# Restore the snapshot — only if the player still exists.
	if _head and is_instance_valid(_head) and _cam and is_instance_valid(_cam):
		_head.position = _snap_head_pos
		_head.rotation = _snap_head_rot
		_cam.position = _snap_cam_pos
		_cam.rotation = _snap_cam_rot
	_active = false
	_active_kind = ""

func interrupt_if_input() -> bool:
	# Return true if the player input counts as an interruption.
	# Any non-zero mouse motion OR any movement key counts.
	if not _active:
		return false
	if Input.get_last_mouse_velocity().length() > 8.0:
		return true
	if Input.is_action_pressed("move_forward") or Input.is_action_pressed("move_backward"):
		return true
	if Input.is_action_pressed("move_left") or Input.is_action_pressed("move_right"):
		return true
	if Input.is_action_pressed("jump") or Input.is_action_pressed("crouch"):
		return true
	if Input.is_action_pressed("sprint"):
		return true
	return false

func _process(_delta: float) -> void:
	if not _active:
		return
	if interrupt_if_input():
		_finish()

# --- Public trigger functions ----------------------------------------------

## Slow zoom in on a found tape (2s) then back out. `target` is a Node3D.
func zoom_to_tape(target: Node) -> void:
	if target == null or not (target is Node3D):
		return
	if not _begin("tape"):
		return
	var t_node := target as Node3D
	var center: Vector3 = t_node.global_position
	var t := create_tween()
	_tween = t
	# Beat 1: tilt the head to look at the tape, push the camera forward 0.2m.
	# Beat 2: hold (the player reads the label). Beat 3: pull back to start.
	t.set_parallel(false)
	# Aim: player looks at the tape.
	var to_target := center - _head.global_position
	var aim_yaw := atan2(-to_target.x, -to_target.z)
	var aim_pitch := clampf(-atan2(to_target.y, Vector2(to_target.x, to_target.z).length()), -0.6, 0.6)
	t.tween_property(_head, "rotation:y", aim_yaw, 1.0)
	t.tween_property(_head, "rotation:x", aim_pitch, 1.0)
	# Push forward 0.2m along the look direction.
	var fwd := -_head.global_transform.basis.z
	var pushed := _cam.position + fwd * 0.2
	t.tween_property(_cam, "position", pushed, 1.0).set_parallel(true)
	t.tween_interval(0.7)
	# Pull back to snapshot.
	t.tween_property(_head, "rotation:y", _snap_head_rot.y, 0.6)
	t.tween_property(_head, "rotation:x", _snap_head_rot.x, 0.6)
	t.tween_property(_cam, "position", _snap_cam_pos, 0.6).set_parallel(true)
	t.tween_callback(_finish)

## Dolly to face level -> chin -> hands, holding on the chair. 8 seconds total.
## All beats are interruptible.
func dinner_chair_dolly(chair_node: Node) -> void:
	if chair_node == null or not (chair_node is Node3D):
		return
	if not _begin("chair"):
		return
	var c := chair_node as Node3D
	var face_pos: Vector3 = c.global_position + Vector3(0.0, 1.55, 0.05)
	var chin_pos: Vector3 = c.global_position + Vector3(0.0, 1.40, 0.08)
	var hands_pos: Vector3 = c.global_position + Vector3(0.0, 0.85, 0.20)
	# Snap head/camera to the chair position so the look stays on it.
	_head.global_position = c.global_position + Vector3(0.0, 1.7, -0.05)
	# Look straight ahead (down a bit) — at the chair across the table.
	_head.rotation = Vector3(deg_to_rad(-15.0), 0.0, 0.0)
	var t := create_tween()
	_tween = t
	t.tween_interval(2.0)  # player has just sat down
	# Face level hold (1.5s)
	t.tween_property(_cam, "position", face_pos, 2.0)
	t.tween_interval(1.5)
	# Drop to chin (1.5s)
	t.tween_property(_cam, "position", chin_pos, 1.5)
	t.tween_interval(1.5)
	# Drop to hands on the table (1.5s)
	t.tween_property(_cam, "position", hands_pos, 1.5)
	t.tween_interval(2.5)
	# Pull back to the snapshot pose.
	t.tween_property(_cam, "position", _snap_cam_pos, 0.8)
	t.tween_callback(_finish)

## Push forward 5cm over 0.5s, hold, pull back. Used for note-reading.
func read_note() -> void:
	if not _begin("note"):
		return
	var pushed := _cam.position + Vector3(0.0, 0.0, -0.05)
	var t := create_tween()
	_tween = t
	t.tween_property(_cam, "position", pushed, 0.5)
	t.tween_interval(0.6)
	t.tween_property(_cam, "position", _snap_cam_pos, 0.5)
	t.tween_callback(_finish)

## Lift to a low angle looking up at the front door. Used on door open.
func front_door_lift(door_node: Node) -> void:
	if door_node == null or not (door_node is Node3D):
		return
	if not _begin("door"):
		return
	var d := door_node as Node3D
	# Drop the head/camera ~0.5m and look up at the door top.
	var low_pos := _head.global_position + Vector3(0.0, -0.5, 0.15)
	# Aim: looking up at the door top (y ~= 2.2m).
	var aim_pitch := deg_to_rad(28.0)
	# Player should rotate toward the door.
	var to_door := d.global_position - _head.global_position
	var aim_yaw := atan2(-to_door.x, -to_door.z)
	var t := create_tween()
	_tween = t
	t.set_parallel(true)
	t.tween_property(_head, "position", low_pos, 0.7)
	t.tween_property(_head, "rotation:y", aim_yaw, 0.7)
	t.tween_property(_head, "rotation:x", -aim_pitch, 0.7)
	t.tween_interval(0.5)
	# Then return.
	t.tween_property(_head, "position", _snap_head_pos, 0.5)
	t.tween_property(_head, "rotation:y", _snap_head_rot.y, 0.5)
	t.tween_property(_head, "rotation:x", _snap_head_rot.x, 0.5)
	t.tween_callback(_finish)