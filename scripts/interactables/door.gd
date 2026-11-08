extends Interactable

## Hinged door. Put this script on a StaticBody3D whose pivot sits at the hinge
## (the edge the door swings around). Attach the door mesh + CollisionShape3D
## as children, offset away from the pivot.

@export var is_open: bool = false
@export var locked: bool = false
@export var lock_message: String = "It's locked..."
@export var required_key_id: String = ""  # matches Key interactable's key_id
@export var open_angle_deg: float = -100.0
@export var open_speed: float = 3.5
## Story feature: closed doors quietly reopen themselves once the player is
## far enough away for long enough (story.md §6 — "Doors you closed are open
## again."). Disable on doors whose state is part of a scripted lock chain
## (front door / basement door / guest-room door).
@export var auto_reopen: bool = true
@export var auto_reopen_distance: float = 10.0
@export var auto_reopen_delay_min: float = 30.0
@export var auto_reopen_delay_max: float = 60.0
## FURNITURE INTERACTION LEAD — when true, pressing E on a closed door
## triggers a knock sequence (text + bounce + noise) before the player can
## open it. The front door has its own dedicated knocking_door system, so
## leave this off on that one to avoid double-fire.
@export var knock_armed: bool = false
# Damped-spring constants (tuned for "creak" feel).
const SPRING_STIFFNESS := 40.0
const SPRING_DAMPING := 6.0
const KNOCK_BOUNCE_DEG := -3.0
const KNOCK_BOUNCE_S := 0.18

var _target_y: float = 0.0
# Damped-spring angular velocity for the door swing.
var _ang_vel: float = 0.0
# Auto-reopen bookkeeping (story_details owner).
var _auto_reopen_timer: SceneTreeTimer = null
var _auto_reopen_after: float = 0.0
var _auto_reopen_active: bool = false

func _ready() -> void:
	super._ready()
	add_to_group("door")
	_target_y = deg_to_rad(open_angle_deg) if is_open else 0.0
	rotation.y = _target_y
	_ensure_door_visual()

func _ensure_door_visual() -> void:
	# Deprecated — do not spawn fake external door meshes.
	pass

func _process(delta: float) -> void:
	# Damped spring toward _target_y. Critically-damped-ish; small overshoot
	# creates the "creak" feel. exp() damping is frame-rate independent.
	# When the player rattles a locked door, we add a small transient on top.
	var extra_y: float = 0.0
	if _knock_t >= 0.0:
		_knock_t += delta
		var k: float = clampf(_knock_t / KNOCK_BOUNCE_S, 0.0, 1.0)
		# Triangle wave: 0 -> -1 -> 0.
		extra_y = deg_to_rad(KNOCK_BOUNCE_DEG) * (1.0 - absf(k * 2.0 - 1.0))
		if k >= 1.0:
			_knock_t = -1.0
	_ang_vel += (_target_y + extra_y - rotation.y) * SPRING_STIFFNESS * delta
	_ang_vel *= exp(-SPRING_DAMPING * delta)
	rotation.y += _ang_vel * delta
	_tick_auto_reopen()
	# WORLD-SOLIDITY PASS: a close-swing becomes solid only once the spring is
	# at rest AND nothing occupies the closed footprint (also grants the block
	# bit to doors spawned closed — one silent frame after _ready, so the
	# physics space exists and the player can never be embedded at spawn).
	_tick_close_solidify()

func interact() -> void:
	if locked:
		Game.show_message(lock_message)
		# Locked-stumble feel: a tiny camera-side kick on the player. We can't
		# reach the camera from here without coupling to player_controller, so
		# we use Game.emit_noise + a quick screen flash + a procedurally-driven
		# knock on the door's collision body. The player-side push/crosshair
		# pulse is already triggered by player_controller._try_interact().
		Game.flash_screen(Color(0.55, 0.4, 0.35), 0.10, 0.18)
		Game.emit_noise(global_position, 0.4)
		# Animate the door itself with a small "rattled" bounce so the player
		# sees the lock push back.
		_knock_bounce()
		return
	# FURNITURE INTERACTION LEAD — closed doors are also "knockable". A single
	# press on a closed door fires the "knock" beat before falling through to
	# the open-pathway; the player can press again right after to swing it.
	if not is_open and knock_armed and not _knocking:
		_do_knock_sequence()
		return
	is_open = not is_open
	_target_y = deg_to_rad(open_angle_deg) if is_open else 0.0
	prompt = "Close Door" if is_open else "Open Door"
	# WORLD-SOLIDITY PASS: opening clears the player-block bit BEFORE the
	# spring starts moving, so a swinging door can never shove the player.
	# Closing stays passable until the swing settles (see _tick_close_solidify
	# in _process) — re-solidifying at rest instead of mid-swing avoids the
	# collider sweeping a player who is standing in the doorway.
	if is_open:
		set_block_solid(false)
	# Cutscenes: notify the orchestrator the first time a back/outside door
	# is opened in Act 4 so the night-sky beat can play. We detect "back
	# door" by group membership (set in the house scene) — the orchestrator
	# itself gates on Night.phase == ACT_4, so we don't double-gate here.
	if is_open and is_in_group("back_door") and Game and Game.has_method("get_cutscenes"):
		var cs: Node = Game.call("get_cutscenes")
		if cs != null and cs.has_method("notify_outside_glance"):
			cs.call("notify_outside_glance")
	# First-moments: fire the "first time opening a door" beat — a quick
	# camera tilt down to the hand + a procedural creak. We skip the front
	# door (which has its own chain-break cinematic) and the back door's
	# cutscene-driven night-sky moment.
	if is_open and not is_in_group("front_door"):
		if Game and Game.has_method("get_first_moments"):
			var fm = Game.call("get_first_moments")
			if fm and fm.has_method("notify_door_opened"):
				fm.call("notify_door_opened", self)
	# Successful open: kick the noise emitter (a door is loud).
	Game.emit_noise(global_position, 0.7)
	# Story: a door the player CLOSED should one day be open again. A door
	# the player OPENED does not need the helper.
	if not is_open:
		_start_auto_reopen()
	else:
		_cancel_auto_reopen()

var _knock_t: float = -1.0

func _knock_bounce() -> void:
	# Animate a brief negative bounce on _target_y so the door springs back.
	_knock_t = 0.0

## Called by a key pickup: returns true if this door consumed the key.
func try_unlock(key_id: String) -> bool:
	if not locked:
		return false
	if required_key_id == "" or required_key_id == key_id:
		locked = false
		Game.show_message("Unlocked.")
		return true
	return false

# ------------------------------------------------------------------------------
# Auto-reopen (story.md §6 — "Doors you closed are open again.")
# If the player has walked >auto_reopen_distance meters away and stays away
# for auto_reopen_delay_min..max seconds, the door silently reopens itself.
# We never reopen a locked door (would break scripted lock states). The
# schedule is reset if the player comes back into range before the timer
# fires, so the player can never "see" the door move on their own camera.
# ------------------------------------------------------------------------------
func _start_auto_reopen() -> void:
	if not auto_reopen:
		return
	if locked:
		return
	_auto_reopen_after = randf_range(auto_reopen_delay_min, auto_reopen_delay_max)
	_auto_reopen_active = true
	_auto_reopen_timer = null

func _cancel_auto_reopen() -> void:
	_auto_reopen_active = false
	_auto_reopen_timer = null

func _tick_auto_reopen() -> void:
	if not _auto_reopen_active:
		return
	if is_open or locked:
		_cancel_auto_reopen()
		return
	var p: Node = Game.player
	if p == null:
		return
	var dist: float = global_position.distance_to(p.global_position)
	if dist <= auto_reopen_distance:
		# Player is close — wait until they leave before scheduling again.
		_auto_reopen_timer = null
		return
	if _auto_reopen_timer == null:
		_auto_reopen_timer = get_tree().create_timer(_auto_reopen_after)
		_auto_reopen_timer.timeout.connect(_on_auto_reopen_timeout)

func _on_auto_reopen_timeout() -> void:
	_auto_reopen_timer = null
	_auto_reopen_active = false
	if locked or is_open:
		return
	# Final guard: only reopen if the player is still far enough.
	var p: Node = Game.player
	if p and global_position.distance_to(p.global_position) < auto_reopen_distance:
		_start_auto_reopen()
		return
	is_open = true
	_target_y = deg_to_rad(open_angle_deg)
	prompt = "Close Door"
	# WORLD-SOLIDITY PASS: an auto-reopened door frees the doorway (matches the
	# interact() open path).
	set_block_solid(false)
	# Silent: no message, no audio. The player will only notice next time
	# they pass by.

# ------------------------------------------------------------------------------
# FURNITURE INTERACTION LEAD — "knock" pathway.
# Three quick bounces + a *knock knock* whisper. Reuses _knock_bounce() so the
# player gets the same physics jiggle as the locked-door stumbles. The
# _knocking gate prevents button-mash from spamming the bounce.
# ------------------------------------------------------------------------------
var _knocking: bool = false

func _do_knock_sequence() -> void:
	_knocking = true
	Game.show_message("*knock knock*", 1.4)
	_knock_bounce()
	get_tree().create_timer(0.18).timeout.connect(_knock_bounce)
	get_tree().create_timer(0.36).timeout.connect(_knock_bounce)
	Game.emit_noise(global_position, 0.3)
	# Unlock the gate after a beat so the player can swing the door next press.
	get_tree().create_timer(0.7).timeout.connect(func() -> void: _knocking = false)

# ------------------------------------------------------------------------------
# WORLD-SOLIDITY PASS — closed doors block the player.
# A SOLID_BLOCK_LAYER bit (only the player's body mask includes it) is raised
# when the door is closed AND at rest AND nothing occupies its closed
# footprint. Cleared the moment the door starts opening, so:
#   * swinging legs NEVER shove the player (bit is off during any motion),
#   * closing while standing in the frame cannot embed the player — the door
#     visually shuts but stays passable until they step out, then solidifies,
#   * locked doors stay solid (they never leave the closed, resting state).
# ------------------------------------------------------------------------------
func _tick_close_solidify() -> void:
	if is_open or is_blocking_player() or not enabled:
		return
	if absf(rotation.y - _target_y) > deg_to_rad(1.0) or absf(_ang_vel) > 0.02:
		return
	if not _player_overlaps_closed():
		set_block_solid(true)

func _player_overlaps_closed() -> bool:
	var cs := _first_collision_shape()
	if cs == null or cs.shape == null:
		return false  # nothing we own to test with — lean solid, no embed either
	# Closed pose == the authored orientation (rotation.y == 0, set in _ready).
	var p := get_parent()
	var pxf: Transform3D = (p as Node3D).global_transform if p is Node3D else Transform3D()
	var body_xf := Transform3D(pxf.basis, pxf * position)
	var space := get_world_3d().direct_space_state
	if space == null:
		return false
	var params := PhysicsShapeQueryParameters3D.new()
	params.shape = cs.shape
	params.transform = body_xf * cs.transform
	params.collision_mask = 2  # the player body (Player.tscn collision_layer = 2)
	params.exclude = [get_rid()]
	return space.intersect_shape(params, 1).size() > 0

func _first_collision_shape() -> CollisionShape3D:
	for c in get_children():
		if c is CollisionShape3D:
			return c
	return null
