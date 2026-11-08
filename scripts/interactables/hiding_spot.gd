extends Interactable

## Hiding spot: Closet. Player enters, Guest checks it if it saw them enter.
## When hiding, the camera is constrained and the player can "peek" through the slats.

@export var hide_position: Node3D = null  # exact transform for player inside
@export var peek_hole: Node3D = null       # camera position when peeking
@export var is_bed: bool = false           # under-bed variant (different prompt)

var _player_inside: bool = false
var _original_camera_parent: Node = null
var _original_camera_transform: Transform3D
var _player: Node3D = null
var _peek_scare_done: bool = false  # under-bed variant only, once per run

func _ready() -> void:
	super._ready()
	# Both ClosetHide and BedHide live in the "hiding_spot" group so the AI
	# (guest_behavior, guest_navigation) can find them via
	# get_nodes_in_group("hiding_spot"). Without this the Guest's hide-spot
	# patience / investigation logic silently never fires.
	add_to_group("hiding_spot")
	prompt = "Hide" if not is_bed else "Hide Under Bed"

func interact() -> void:
	if _player_inside:
		_exit_hide()
	else:
		_enter_hide()

func _enter_hide() -> void:
	var player := Game.player
	if not player:
		return
	_player = player
	_player_inside = true

	# Cutscenes: notify the orchestrator on the first hide so the vignette-
	# pulse + breath beat can fire.
	if Game.has_method("get_cutscenes"):
		var cs: Node = Game.call("get_cutscenes")
		if cs != null and cs.has_method("notify_first_hide"):
			cs.call("notify_first_hide")

	# Disable player movement and input
	player.set_physics_process(false)
	player.set_process_input(false)
	Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)
	Game.set_prompt("")

	# Always capture the camera's current pose so we can return to it on exit.
	var cam := player.get_node_or_null("Head/Camera3D")
	if cam:
		_original_camera_parent = cam.get_parent()
		_original_camera_transform = cam.global_transform

	# Move camera into hide/peek position with a smooth slide.
	var target := peek_hole if peek_hole else hide_position
	if target and player.has_method("begin_hide_enter"):
		player.begin_hide_enter(target.global_transform)
	elif cam and target:
		cam.global_transform = target.global_transform

	# Make player invisible (for shadow/camera clipping)
	player.visible = false

	# Update prompt
	prompt = "Leave" if not is_bed else "Crawl Out"
	Game.show_message("Hidden. Hold [E] to peek. Press [C] to crawl out.", 2.5)

func _exit_hide() -> void:
	if not _player:
		return
	var player := _player
	_player_inside = false
	_player = null

	# Restore camera with a smooth slide back to the original position.
	if player.has_method("begin_hide_exit"):
		# The player_controller tween uses begin_hide_exit's parameter as the
		# destination transform (the pose to return to).
		player.begin_hide_exit(_original_camera_transform)
	elif _original_camera_parent:
		var cam := player.get_node_or_null("Head/Camera3D")
		if cam:
			cam.global_transform = _original_camera_transform

	# Re-enable player
	player.visible = true
	player.set_physics_process(true)
	player.set_process_input(true)
	Input.set_mouse_mode(Input.MOUSE_MODE_CAPTURED)

	prompt = "Hide" if not is_bed else "Hide Under Bed"
	Game.show_message("You left the hiding spot.", 1.5)

func is_player_inside() -> bool:
	return _player_inside

func get_player() -> Node3D:
	return _player

func _process(delta: float) -> void:
	# Crouch (C) or Jump (Space) both let the player crawl out
	# — never let the player get stuck in a closet.
	if _player_inside and (Input.is_action_just_pressed("crouch") or Input.is_action_just_pressed("jump")):
		_exit_hide()
		return
	# Peek while holding interact (E)
	if _player_inside and Input.is_action_pressed("interact"):
		var cam := _player.get_node_or_null("Head/Camera3D")
		if cam and peek_hole:
			# Smooth peek
			cam.global_transform = cam.global_transform.interpolate_with(peek_hole.global_transform, 10.0 * delta)
			# Under-bed peek scare: 25% chance, once per run.
			if is_bed and not _peek_scare_done and randf() < 0.25:
				_peek_scare_done = true
				Game.show_message("Something is looking back at you.", 2.5)
				Game.flash_screen(Color(0.8, 0.05, 0.05), 0.7, 0.5)
				Audio.play_stinger()
				# AR memory overlay — Feature 3 (past event). Implies that
				# the murder happened here, in grandma's bedroom, in 1987.
				# A stooped sepia silhouette + warm-red flash overlays the
				# scene for ~4.7s; abstract, no audio, fades out.
				_play_bedroom_event_memory()
	else:
		# Return to base hide position
		if _player_inside:
			var cam := _player.get_node_or_null("Head/Camera3D")
			if cam and hide_position:
				cam.global_transform = cam.global_transform.interpolate_with(hide_position.global_transform, 8.0 * delta)


## AR-style "past events" overlay — Feature 3 of MemoryOverlay.
## Triggered when the player peeks under the bed and the peek-scare fires.
## A stooped, sepia-red silhouette of grandma appears standing over the
## bed where the murder happened in 1987. Implied only — no violence is
## shown. ~4.7 seconds, no audio, then fades.
func _play_bedroom_event_memory() -> void:
	var overlay_script: GDScript = load("res://scripts/visual/memory_overlay.gd")
	if overlay_script == null:
		return
	var overlay: Node = overlay_script.new()
	var host: Node = get_tree().current_scene
	if host == null:
		host = get_tree().root
	host.add_child(overlay)
	# Anchor is just past the bed (where grandma would have stood).
	var anchor_pos: Vector3 = global_position + Vector3(0.0, 0.0, 1.0)
	if overlay.has_method("play_past_event"):
		overlay.call("play_past_event", anchor_pos, "1987", "grandma_bedroom")
