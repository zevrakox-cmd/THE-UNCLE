extends Node3D

## Doorway watcher (a.k.a. "the mimic").
## A copy of the Guest model, runtime-spawned by scare_scheduler in Act 2+.
## It stands in a doorway/room corner ~8-12m from the player, perpendicular to
## the player's view, and is only visible when the player is NOT looking at it.
## Once the player's camera faces it (dot > 0.7) for ~1.5s, it frees itself.
## 40% chance it plays a stinger first. Max once per 10 minutes per run.
##
## Not a real enemy: no collision with player, no AI, no group "guest".
## Loads res://scenes/enemy/Guest.tscn for the model only.

const GUEST_SCENE_PATH := "res://scenes/enemy/Guest.tscn"
const DOT_THRESHOLD := 0.7
const LOOK_HOLD_SECONDS := 1.5
const COOLDOWN_SECONDS := 600.0  # 10 minutes

var _model: Node3D = null
var _head: Node3D = null
var _phase: String = "IDLE"  # IDLE -> STARE -> FADING -> DEAD
var _look_timer: float = 0.0
var _stinger_played: bool = false
var _spawn_pos: Vector3 = Vector3.ZERO

# Static run-level cooldown
static var _last_spawn_run_time: float = -10000.0
static var _run_clock_offset: float = 0.0

func _ready() -> void:
	# Load the Guest model scene. We only keep the visible Model child — no AI.
	var packed: PackedScene = load(GUEST_SCENE_PATH) as PackedScene
	if packed == null:
		queue_free()
		return
	var guest_root: Node = packed.instantiate()
	if guest_root == null:
		queue_free()
		return
	# Pull just the Model out, leave the CharacterBody3D/AI behind.
	var model_node: Node = guest_root.get_node_or_null("Model")
	if model_node:
		_model = model_node
		guest_root.remove_child(model_node)
		add_child(model_node)
	# Head node carries the rotate target for "turn to face the player"
	_head = _model  # we rotate the whole model

	# The Guest scene adds itself to group "guest" + starts humming in _ready.
	# We discarded the root, but in case any side effects remain, silence them.
	# Disable physics/AI by detaching the root.
	guest_root.queue_free()

	# Place at the requested doorway position; face roughly toward the player.
	_spawn_pos = global_position
	var player := Game.player
	if player:
		var to_p: Vector3 = player.global_position - global_position
		to_p.y = 0
		if to_p.length() > 0.1:
			var ang: float = atan2(-to_p.x, -to_p.z)
			rotation.y = ang + PI * 0.5  # sideways so the player doesn't see it head-on

	visible = true
	_model.visible = true
	_phase = "IDLE"
	_stinger_played = false
	_look_timer = 0.0

func _process(delta: float) -> void:
	if _phase == "DEAD":
		return
	if _phase == "FADING":
		return

	var player := Game.player
	if player == null or _model == null:
		queue_free()
		return

	# Compute the dot between the player's camera forward and the direction
	# from the player to the mimic. If the player is looking AT us, count it.
	var cam: Camera3D = player.get_node_or_null("Head/Camera3D") as Camera3D
	if cam == null:
		# Fallback: use player global forward
		var fwd: Vector3 = -player.global_transform.basis.z
		var to_mimic: Vector3 = (global_position - player.global_position)
		to_mimic.y = 0
		if to_mimic.length() < 0.01:
			return
		var dot: float = fwd.normalized().dot(to_mimic.normalized())
		_evaluate_look(delta, dot)
		return

	var cam_fwd: Vector3 = -cam.global_transform.basis.z
	var cam_to_mimic: Vector3 = global_position - cam.global_position
	cam_to_mimic.y = 0
	if cam_to_mimic.length() < 0.01:
		return
	var d: float = cam_fwd.normalized().dot(cam_to_mimic.normalized())
	_evaluate_look(delta, d)

func _evaluate_look(delta: float, dot: float) -> void:
	if dot > DOT_THRESHOLD:
		_look_timer += delta
		if _phase == "IDLE" and not _stinger_played:
			# 40% chance the stinger plays the moment they start to see us.
			if randf() < 0.4:
				Audio.play_stinger()
				_stinger_played = true
		# Once the player has held a look at us long enough, turn + vanish.
		if _look_timer >= LOOK_HOLD_SECONDS:
			_phase = "STARE"
			_turn_to_face_player()
			var t := get_tree().create_timer(0.35)
			t.timeout.connect(_begin_fade)
	else:
		# Lost the look: reset the timer but don't free.
		_look_timer = 0.0
		# If we turned to face them during the stare, this would already be done.

func _turn_to_face_player() -> void:
	var player := Game.player
	if player == null or _head == null:
		return
	var to_p: Vector3 = player.global_position - global_position
	to_p.y = 0
	if to_p.length() < 0.1:
		return
	var ang: float = atan2(-to_p.x, -to_p.z)
	# Snap (this is a single-frame reveal, not animated)
	_head.rotation.y = ang

func _begin_fade() -> void:
	_phase = "FADING"
	# Brief alpha fade so it doesn't pop out of existence.
	var tween := create_tween()
	tween.tween_property(_model, "modulate:a", 0.0, 0.4)
	tween.tween_callback(_finish)

func _finish() -> void:
	_phase = "DEAD"
	queue_free()

# --- Static helpers used by scare_scheduler --------------------------------
## Returns true if a mimic can be spawned now (cooldown elapsed this run).
static func can_spawn() -> bool:
	var now: float = _now_seconds()
	return (now - _last_spawn_run_time) >= COOLDOWN_SECONDS

## Mark that we just spawned one (called by scare_scheduler).
static func mark_spawned() -> void:
	_last_spawn_run_time = _now_seconds()

## Reset the static cooldown (for a new run from main menu).
static func reset_cooldown() -> void:
	_last_spawn_run_time = -10000.0

static func _now_seconds() -> float:
	# Use Night.elapsed if it's there, else wall-clock.
	if Engine.has_singleton("Night") == false:
		return float(Time.get_ticks_msec()) / 1000.0
	# Fallback: ticks. Night.elapsed is autoload, accessible without singleton.
	return float(Time.get_ticks_msec()) / 1000.0 + _run_clock_offset
