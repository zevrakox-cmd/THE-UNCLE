extends Node

## GuestNavigation — runtime NavigationMesh baking and pathfinding helper for the Guest.
##
## Owns a NavigationAgent3D parented under the Guest. Bakes a NavigationMesh at
## runtime from the HouseCollision StaticBody3D, so the Guest can:
##   - Walk around furniture instead of beelining through it
##   - Climb stairs (the stairwell gap in Ravi's room west wall)
##   - Use the basement hatch (teleport Area3Ds) by detecting them when in range
##
## Performance:
##   - NavigationMesh is baked once on _ready (after house collisions exist).
##   - Path is only recomputed when the target changes OR player moves >= 1.5m.
##
## Public API:
##   navigate_to(world_pos: Vector3) -> void
##   stop() -> void
##   tick_movement(speed: float, delta: float) -> Vector3
##   is_navigation_ready() -> bool
##   has_reachable_target() -> bool

class_name GuestNavigation

## Distance (metres) the player must move before the nav path is recomputed.
const PATH_RECOMPUTE_DISTANCE := 1.5
## Distance (metres) at which a hatch teleport zone is considered "entered".
const HATCH_USE_DISTANCE := 1.4
## Seconds between hatch teleport triggers (prevents infinite re-trigger).
const HATCH_COOLDOWN := 1.0

# --- Advanced pathfinding behaviors --------------------------------------------
# Sprint chase: when player is within this distance AND sprinting, +50% speed.
## Radius (metres) within which the player's sprint applies a chase speed bonus.
const SPRINT_CHASE_RADIUS := 4.0
## Multiplier applied to the Guest's chase speed while the player is sprinting close-by.
const SPRINT_CHASE_SPEED_BONUS := 1.5
# Doorway pacing: how long to stand in the doorway before walking out.
## Seconds the Guest stands in a doorway threshold before glancing.
const DOORWAY_PACE_STAND_TIME := 1.6
## Seconds the Guest spends glancing into the room before walking out.
const DOORWAY_PACE_GLANCE_TIME := 0.7
## Distance (metres) the Guest walks out of the doorway before resuming normal nav.
const DOORWAY_PACE_OUT_DISTANCE := 2.5
# Corner wait: how long we pause at a corner before peeking around it.
## Seconds the Guest waits at a corner before peeking.
const CORNER_WAIT_DURATION := 2.0
## Seconds the Guest spends peeking around a corner before resuming.
const CORNER_PEEK_DURATION := 0.6
# Locked door break: range at which we'll attempt to break a locked door, the
# animation duration, and the cooldown so we don't bang every frame.
## Max distance (metres) from a locked door the Guest will attempt to break it.
const DOOR_BREAK_RANGE := 1.5
## Total seconds the door-break wind-up + strike animation takes.
const DOOR_BREAK_DURATION := 1.2
## Seconds the Guest waits between consecutive door-break attempts.
const DOOR_BREAK_COOLDOWN := 3.0

enum PaceState { IDLE, AT_DOORWAY, GLANCING, WALKING_OUT }
enum CornerState { IDLE, WAITING, PEEKING }
enum BreakState { IDLE, WINDING, STRIKING, DONE }

var _body: CharacterBody3D
var _agent: NavigationAgent3D
var _region: NavigationRegion3D

var _last_target: Vector3 = Vector3.INF
var _last_path_player_pos: Vector3 = Vector3.INF
var _nav_ready: bool = false
var _bake_retry_timer: float = 0.0
var _hatch_cooldown: float = 0.0

# --- Advanced behavior runtime state ------------------------------------------
# Track the most recent door/corner we picked so per-frame callers can react.
var _doorway_target: Node3D = null
var _pace_state: PaceState = PaceState.IDLE
var _pace_timer: float = 0.0
var _pace_out_target: Vector3 = Vector3.INF

var _corner_target_pos: Vector3 = Vector3.INF
var _corner_state: CornerState = CornerState.IDLE
var _corner_timer: float = 0.0

var _break_state: BreakState = BreakState.IDLE
var _break_target: Node3D = null
var _break_timer: float = 0.0
var _break_cooldown: float = 0.0
var _break_door_stream: AudioStream = null
# Speed multiplier applied on top of the patrol/chase speed this frame (1.0
# when no behavior is engaged). The Guest AI multiplies its base speed by this.
var _behavior_speed_multiplier: float = 1.0
# When non-INF, the AI should snap its movement to zero (we're paused for a
# doorway pacing beat or a corner wait).
var _hold_velocity: bool = false

func _init(body: CharacterBody3D) -> void:
	_body = body

func setup() -> void:
	# Defer the agent add so the parent is fully in the tree.
	call_deferred("_create_agent")
	# Wait a few frames for HouseCollisionBuilder._build() to run before baking.
	_bake_retry_timer = 0.3

func _create_agent() -> void:
	if _agent != null:
		return
	_agent = NavigationAgent3D.new()
	_agent.name = "GuestNavAgent"
	_agent.path_desired_distance = 0.5
	_agent.target_desired_distance = 0.8
	_agent.avoidance_enabled = false  # Jolt handles sliding
	_agent.radius = 0.4
	_agent.height = 1.8
	_agent.path_max_distance = 60.0
	_body.add_child(_agent)

func _physics_process(delta: float) -> void:
	if _hatch_cooldown > 0.0:
		_hatch_cooldown -= delta

	if _break_cooldown > 0.0:
		_break_cooldown -= delta

	# Tick the advanced pathfinding behaviors so their per-frame state stays
	# in sync with delta. The functions themselves read whatever they need.
	_tick_doorway_pacing(delta)
	_tick_corner_wait(delta)
	_tick_door_break(delta)

	# Default: no extra speed / no hold. The behavior tick functions override.
	_behavior_speed_multiplier = 1.0
	_hold_velocity = false
	_update_sprint_chase_bonus()

	if not _nav_ready:
		_bake_retry_timer -= delta
		if _bake_retry_timer <= 0.0:
			_bake_retry_timer = 0.4
			_try_bake_navmesh()

## Returns true once a NavigationMesh has been baked and the agent is ready.
func is_navigation_ready() -> bool:
	return _nav_ready

## Set a new movement target. The agent will plan a path that avoids walls.
func navigate_to(world_pos: Vector3) -> void:
	if _agent == null:
		return
	_last_target = world_pos
	_last_path_player_pos = Vector3.INF  # force one recompute
	_agent.target_position = world_pos

## Clear the current target.
func stop() -> void:
	if _agent == null:
		return
	_last_target = Vector3.INF
	_last_path_player_pos = Vector3.INF
	# Target way off in the sky so the agent idles.
	_agent.target_position = _body.global_position + Vector3(0, 1000, 0)

## Move the body along the path at the given speed. Returns the velocity to apply.
## Also handles hatch detection — if we're inside a HatchDown/HatchUp trigger and
## the corresponding other hatch is reachable, we teleport.
func tick_movement(speed: float, delta: float) -> Vector3:
	if _agent == null or not _nav_ready:
		return Vector3.ZERO

	# Hatch teleport check (before movement so we step "off" the platform first).
	_try_hatch_teleport()

	# Advanced behaviors may pause the body in place (doorway pacing, corner
	# wait, locked-door wind-up) so they can deliver their beats.
	if _hold_velocity:
		return Vector3.ZERO

	if _agent.is_navigation_finished():
		return Vector3.ZERO

	# Project the next waypoint to our Y plane so we move horizontally.
	var next: Vector3 = _agent.get_next_path_position()
	var to_next: Vector3 = next - _body.global_position
	to_next.y = 0
	var dist: float = to_next.length()
	if dist < 0.001:
		return Vector3.ZERO
	var dir: Vector3 = to_next / dist
	# Slow down as we approach the final target so we don't overshoot.
	var arrival_scale: float = clampf(dist / max(0.001, _agent.target_desired_distance), 0.0, 1.0)
	# Sprint-chase / corner-wait speed multipliers are applied here so every
	# caller of tick_movement picks them up without ceremony.
	var applied_speed: float = speed * _behavior_speed_multiplier
	return dir * applied_speed * clampf(arrival_scale, 0.35, 1.0)

## Public: current speed multiplier requested by the advanced behaviors.
## The Guest AI multiplies its base chase speed by this each frame. Most
## behaviors leave it at 1.0; sprint-chase bumps it to SPRINT_CHASE_SPEED_BONUS.
func get_behavior_speed_multiplier() -> float:
	return _behavior_speed_multiplier

## Public: should the body be held in place this frame? (True while we're
## paused for a doorway stand or a corner wait / door-break wind-up.)
func should_hold_velocity() -> bool:
	return _hold_velocity

## Returns true if the agent currently has a valid, reachable target.
func has_reachable_target() -> bool:
	if _agent == null or not _nav_ready:
		return false
	if _last_target == Vector3.INF:
		return false
	if _agent.is_target_reachable() == false:
		return false
	return true

## Returns true when the agent has reached the end of the current path.
func is_navigation_finished() -> bool:
	if _agent == null or not _nav_ready:
		return true
	return _agent.is_navigation_finished()

## Called when the player has moved enough that we should re-plan the path.
## We track the player's last position and recompute if they've moved past the
## threshold.
func maybe_repath(player_pos: Vector3) -> void:
	if _agent == null or _last_target == Vector3.INF:
		return
	if _last_path_player_pos == Vector3.INF:
		_last_path_player_pos = player_pos
		return
	if player_pos.distance_to(_last_path_player_pos) >= PATH_RECOMPUTE_DISTANCE:
		_last_path_player_pos = player_pos
		_agent.target_position = _last_target

# --- Choke-point hunting -------------------------------------------------------
#
# When the Guest is hunting (lost LOS, high curiosity) it positions itself at
# choke points: doorways, corners, and rooms the player is likely to walk
# through. We approximate "choke point" with the closest hide spot, the closest
# door, and the closest static-body corner we can find.

## Find the nearest door to a world position (group: "door"). Returns
## Vector3.INF if no door exists.
func nearest_door_position(from_pos: Vector3) -> Vector3:
	var best: Vector3 = Vector3.INF
	var best_d: float = INF
	for n in _body.get_tree().get_nodes_in_group("door"):
		if not (n is Node3D):
			continue
		var d: float = from_pos.distance_to((n as Node3D).global_position)
		if d < best_d:
			best_d = d
			best = (n as Node3D).global_position
	return best

## Find a "choke point" the Guest should ambush from. Returns:
##   - closest hide spot's door (if hide spots exist)
##   - else closest door
##   - else Vector3.INF
## Returns Vector3.INF if nothing useful is found.
func pick_choke_point(from_pos: Vector3, last_known_player_pos: Vector3) -> Vector3:
	# Prefer hide spots — the Guest knows these are common transit paths
	for n in _body.get_tree().get_nodes_in_group("hiding_spot"):
		if not (n is Node3D):
			continue
		return (n as Node3D).global_position
	# Fall back to doors
	var door := nearest_door_position(from_pos)
	if door != Vector3.INF:
		return door
	# Fall back to player-side of the last known position (try to be behind)
	if last_known_player_pos != Vector3.INF:
		return last_known_player_pos
	return Vector3.INF

# --- Navmesh baking ----------------------------------------------------------

## Counts world-layer StaticBody3D colliders — the readiness signal for the
## procedural house, since baking an empty root yields an unusable navmesh.
func _count_world_bodies(node: Node) -> int:
	var n := 0
	for child in node.get_children():
		if child is StaticBody3D and (child as StaticBody3D).collision_layer == 1:
			n += 1
		n += _count_world_bodies(child)
	return n

func _try_bake_navmesh() -> void:
	var root := _body.get_tree().current_scene
	if root == null:
		return

	# The visible house is the procedural one: RoomBuilder/HouseBuilder emit
	# world-layer StaticBody3D walls, floors and stairs directly under the scene
	# root. The old code baked from CollisionBuilder/HouseCollision, which is
	# generated from the hidden FBX, so the Guest pathed on ghost geometry.
	if _count_world_bodies(root) == 0:
		# HouseBuilder has not produced the walkable shell yet; retry shortly.
		_bake_retry_timer = 0.5
		return

	# Build the NavigationMesh from the real static world geometry.
	var nav_mesh := NavigationMesh.new()
	nav_mesh.agent_radius = 0.50
	nav_mesh.agent_height = 2.0
	nav_mesh.agent_max_climb = 0.25  # a single stair step rises ~0.2m
	nav_mesh.agent_max_slope = 45.0
	nav_mesh.cell_size = 0.25
	nav_mesh.cell_height = 0.25
	# Parse STATIC_COLLIDERS on the World layer only, so interactables and
	# pickups on layer 8 don't punch holes in the walkable surface.
	nav_mesh.geometry_parsed_geometry_type = NavigationMesh.PARSED_GEOMETRY_STATIC_COLLIDERS
	nav_mesh.geometry_source_geometry_mode = NavigationMesh.SOURCE_GEOMETRY_ROOT_NODE_CHILDREN
	nav_mesh.geometry_collision_mask = 1

	# Create / re-create the NavigationRegion3D.
	if _region == null:
		_region = NavigationRegion3D.new()
		_region.name = "GuestNavRegion"
		root.add_child(_region)

	_region.navigation_mesh = nav_mesh

	# Gather geometry from the scene root, then bake. The collision mask limits
	# the parse to the world shell, so this stays a one-off cost per scene.
	var source_geom := NavigationMeshSourceGeometryData3D.new()
	NavigationServer3D.parse_source_geometry_data(nav_mesh, source_geom, root)
	NavigationServer3D.bake_from_source_geometry_data(nav_mesh, source_geom)

	_nav_ready = true
	# If a target was set before baking finished, re-apply it now that the
	# navmesh is available.
	if _last_target != Vector3.INF and _agent:
		_agent.target_position = _last_target

# --- Advanced pathfinding behaviors -------------------------------------------
#
# Four advanced Guest behaviors the navigation module owns end-to-end so the AI
# doesn't need a new state machine to drive them:
#
# 1. SPRINT CHASE — when the player is within SPRINT_CHASE_RADIUS and is
#    actively sprinting, the Guest gets +50% speed on top of its chase speed.
#    Implemented as a multiplier on tick_movement output (see
#    _update_sprint_chase_bonus()).
#
# 2. PACE IN DOORWAYS — Guest approaches a door, stands in the threshold for
#    DOORWAY_PACE_STAND_TIME, glances at the player for DOORWAY_PACE_GLANCE_TIME,
#    then walks out DOORWAY_PACE_OUT_DISTANCE meters away. Triggers when the AI
#    calls begin_doorway_pacing(door) while patrolling/searching near a door.
#
# 3. WAIT AROUND CORNERS — Guest approaches a corner, holds for
#    CORNER_WAIT_DURATION, then peeks for CORNER_PEEK_DURATION before resuming
#    the path. Triggered by begin_corner_wait(corner_pos).
#
# 4. CHASE THROUGH CLOSED DOORS — if the target is on the other side of a
#    locked door, the Guest breaks it: wind-up, strike (audio + door shake),
#    and we flip `locked = false` and `is_open = true` so the AI can step
#    through. Triggers automatically during CHASE when a locked door is in
#    range and the player is on the far side.

## (1) Sprint chase — read player state, bump _behavior_speed_multiplier when
## the player is close and sprinting. Player reference is best-effort: the
## project Game autoload exposes `Game.player` (a CharacterBody3D) and that
## controller exposes `is_sprinting`. We tolerate the player missing.
func _update_sprint_chase_bonus() -> void:
	if typeof(Game) == TYPE_NIL or Game == null or Game.player == null:
		return
	var p := Game.player as Node3D
	if p == null:
		return
	var d_to_player: float = _body.global_position.distance_to(p.global_position)
	if d_to_player > SPRINT_CHASE_RADIUS:
		return
	# Read the player's sprint flag without coupling to PlayerController's API.
	if "is_sprinting" in p and bool(p.get("is_sprinting")):
		_behavior_speed_multiplier = SPRINT_CHASE_SPEED_BONUS

## (2) Pace in doorways — start a pacing sequence on the given door node.
## The Guest will stand in the threshold, glance, and walk out. Returns true
## if a pacing session was started (door exists and not already pacing).
func begin_doorway_pacing(door: Node3D) -> bool:
	if door == null or not (door is Node3D):
		return false
	# Don't pace in front of the bedroom door — story.md §5 invariant.
	var dp: Vector3 = (door as Node3D).global_position
	if dp.x >= 4.0 and dp.x <= 10.0 and dp.z >= 0.0 and dp.z <= 8.0:
		return false
	_doorway_target = door
	_pace_state = PaceState.AT_DOORWAY
	_pace_timer = DOORWAY_PACE_STAND_TIME
	_pace_out_target = Vector3.INF
	_hold_velocity = true
	return true

func _tick_doorway_pacing(delta: float) -> void:
	if _pace_state == PaceState.IDLE:
		return
	_pace_timer -= delta
	match _pace_state:
		PaceState.AT_DOORWAY:
			_hold_velocity = true
			if _pace_timer <= 0.0:
				# Transition to glance: rotate the body to face inward for a
				# beat. We rotate toward the door's negative-Z so the Guest
				# looks "into" the room.
				_pace_state = PaceState.GLANCING
				_pace_timer = DOORWAY_PACE_GLANCE_TIME
				_glance_at_doorway()
		PaceState.GLANCING:
			_hold_velocity = true
			if _pace_timer <= 0.0:
				# Pick a "walk out" point perpendicular to the door and step
				# there. Then resume normal nav.
				_pace_out_target = _compute_doorway_exit_point()
				_pace_state = PaceState.WALKING_OUT
				_pace_timer = 1.5
				if _pace_out_target != Vector3.INF and _agent:
					_agent.target_position = _pace_out_target
		PaceState.WALKING_OUT:
			_hold_velocity = false
			if _pace_timer <= 0.0 or (_agent and _agent.is_navigation_finished()):
				_pace_state = PaceState.IDLE
				_doorway_target = null
				_pace_out_target = Vector3.INF

## Rotate the body to face the doorway's "inside" so the glance reads.
func _glance_at_doorway() -> void:
	if _doorway_target == null:
		return
	var to_door: Vector3 = (_doorway_target as Node3D).global_position - _body.global_position
	to_door.y = 0
	if to_door.length() < 0.001:
		return
	# Aim the body at the door; the animation system will dampen the rotation.
	var target_angle: float = atan2(-to_door.x, -to_door.z)
	_body.rotation.y = lerp_angle(_body.rotation.y, target_angle, 0.5)

## Compute an "outside the doorway" point so the Guest visibly steps away.
func _compute_doorway_exit_point() -> Vector3:
	if _doorway_target == null:
		return Vector3.INF
	var door_pos: Vector3 = (_doorway_target as Node3D).global_position
	# Pick the side of the door the Guest is currently on, then push outward
	# perpendicular to the door's forward by DOORWAY_PACE_OUT_DISTANCE.
	var door_fwd: Vector3 = -(_doorway_target as Node3D).global_transform.basis.z
	door_fwd.y = 0
	if door_fwd.length() < 0.001:
		door_fwd = Vector3(0, 0, 1)
	door_fwd = door_fwd.normalized()
	# Outward = the door's forward, away from the hinge toward the room we just
	# peeked into. We push in the +Z of the door's forward.
	var exit_pt: Vector3 = door_pos + door_fwd * DOORWAY_PACE_OUT_DISTANCE
	return exit_pt

## Public: are we currently in the middle of a doorway pacing beat?
func is_doorway_pacing() -> bool:
	return _pace_state != PaceState.IDLE

## (3) Wait around corners — Guest approaches a corner, holds for
## CORNER_WAIT_DURATION seconds, then peeks for CORNER_PEEK_DURATION before
## letting the AI resume its path. Call from the AI when it's about to round
## a corner while searching.
func begin_corner_wait(corner_pos: Vector3) -> bool:
	if corner_pos == Vector3.INF:
		return false
	_corner_target_pos = corner_pos
	_corner_state = CornerState.WAITING
	_corner_timer = CORNER_WAIT_DURATION
	_hold_velocity = true
	return true

func _tick_corner_wait(delta: float) -> void:
	if _corner_state == CornerState.IDLE:
		return
	_corner_timer -= delta
	match _corner_state:
		CornerState.WAITING:
			_hold_velocity = true
			if _corner_timer <= 0.0:
				_corner_state = CornerState.PEEKING
				_corner_timer = CORNER_PEEK_DURATION
				_peek_around_corner()
		CornerState.PEEKING:
			_hold_velocity = false  # let the agent creep forward toward the corner
			if _corner_timer <= 0.0:
				_corner_state = CornerState.IDLE
				_corner_target_pos = Vector3.INF

## During PEEKING we lean slightly to expose one side of the corner. We nudge
## the body's facing angle toward the peek direction so the lean reads.
func _peek_around_corner() -> void:
	if _corner_target_pos == Vector3.INF or _agent == null:
		return
	# Peek direction = from corner to current target (path-side).
	var peek_target: Vector3 = _last_target if _last_target != Vector3.INF else _corner_target_pos
	var to_target: Vector3 = peek_target - _corner_target_pos
	to_target.y = 0
	if to_target.length() < 0.001:
		return
	var target_angle: float = atan2(-to_target.x, -to_target.z)
	_body.rotation.y = lerp_angle(_body.rotation.y, target_angle, 0.3)

## Public: are we currently waiting at a corner or peeking around one?
func is_corner_waiting() -> bool:
	return _corner_state != CornerState.IDLE

## (4) Chase through closed doors — when in CHASE, if the path to the player
## is blocked by a locked door within DOOR_BREAK_RANGE, break it. Returns
## true if a break attempt started (caller should wait for it to finish via
## is_door_break_active() before doing its own catch checks).
func try_break_locked_door() -> bool:
	if _break_cooldown > 0.0:
		return false
	if _break_state != BreakState.IDLE:
		return false
	# Find the closest door and check it's locked + closed + within range.
	var best: Node3D = null
	var best_d: float = INF
	for n in _body.get_tree().get_nodes_in_group("door"):
		if not (n is Node3D):
			continue
		var door_node: Node3D = n
		# Skip bedroom door — story invariant: Guest can't enter the bedroom.
		var dp: Vector3 = door_node.global_position
		if dp.x >= 4.0 and dp.x <= 10.0 and dp.z >= 0.0 and dp.z <= 8.0:
			continue
		# Only consider LOCKED + CLOSED doors — open ones don't need breaking.
		if not ("locked" in door_node) or not bool(door_node.get("locked")):
			continue
		if "is_open" in door_node and bool(door_node.get("is_open")):
			continue
		var d: float = _body.global_position.distance_to(door_node.global_position)
		if d < best_d:
			best_d = d
			best = door_node
	if best == null:
		return false
	if best_d > DOOR_BREAK_RANGE:
		return false
	# Start the break.
	_break_target = best
	_break_state = BreakState.WINDING
	_break_timer = DOOR_BREAK_DURATION * 0.4  # wind-up fraction
	_break_cooldown = DOOR_BREAK_COOLDOWN
	_hold_velocity = true
	return true

func _tick_door_break(delta: float) -> void:
	if _break_state == BreakState.IDLE:
		return
	_break_timer -= delta
	match _break_state:
		BreakState.WINDING:
			# Body is held in place while the Guest "shoulders" the door.
			_hold_velocity = true
			if _break_timer <= 0.0:
				_break_state = BreakState.STRIKING
				_break_timer = DOOR_BREAK_DURATION * 0.6
				_apply_door_break()
		BreakState.STRIKING:
			_hold_velocity = true
			if _break_timer <= 0.0:
				_break_state = BreakState.DONE
				_break_timer = 0.2
		BreakState.DONE:
			_hold_velocity = false
			if _break_timer <= 0.0:
				_break_state = BreakState.IDLE
				_break_target = null

## The actual "break": play a procedural creak/snap, kick the door's
## animation, unlock it, and emit a small noise so the player hears it.
func _apply_door_break() -> void:
	if _break_target == null:
		return
	# Ensure the procedural break stream exists.
	if _break_door_stream == null:
		_break_door_stream = _gen_break_door_stream()
	# Kick the door's own knock animation (it has a transient bounce already).
	if _break_target.has_method("_knock_bounce"):
		_break_target.call("_knock_bounce")
	# Unlock + open the door so the navmesh/AI can step through.
	if "locked" in _break_target:
		_break_target.set("locked", false)
	if "is_open" in _break_target:
		_break_target.set("is_open", true)
	# Some door scripts expose `open()` / `interact()`; prefer those when
	# present so the door swings the way its author intended.
	if _break_target.has_method("interact") and not _break_target.has_method("force_break"):
		# Avoid looping: interact() flips is_open; since we already set is_open
		# true above, just leave it alone if interact() would re-flip.
		pass
	# Audio: a procedural creak + thump at the door's position.
	if _break_door_stream != null and typeof(Audio) != TYPE_NIL and Audio != null:
		if Audio.has_method("play_sfx"):
			Audio.play_sfx(_break_door_stream, -2.0)
	# Emit a noise so nearby systems (personality / hunt modes) react.
	if typeof(Game) != TYPE_NIL and Game != null and Game.has_method("emit_noise"):
		Game.emit_noise((_break_target as Node3D).global_position, 0.9)
	# Screen flash if the helper exists (the door.gd uses one on lock-stumble).
	if typeof(Game) != TYPE_NIL and Game != null and Game.has_method("flash_screen"):
		Game.flash_screen(Color(0.45, 0.30, 0.25), 0.10, 0.18)

## Public: are we currently mid-break on a door?
func is_door_break_active() -> bool:
	return _break_state != BreakState.IDLE

## Procedural door-break sound: a quick wood-snap transient layered with a
## low thump + a door-swing creak tail. 16-bit mono, ~0.55s long.
func _gen_break_door_stream() -> AudioStream:
	var sr := 22050
	var dur := 0.55
	var n := int(sr * dur)
	var data := PackedByteArray()
	data.resize(n * 2)
	var prev_lp: float = 0.0
	for i in range(n):
		var t: float = float(i) / sr
		# Wood snap: high-frequency noise burst, fast decay.
		var snap_env: float = exp(-t * 32.0)
		var snap_noise: float = (randf() * 2.0 - 1.0) * 0.9 * snap_env
		# Creak: a bandpass-ish sine that sweeps up + down (door straining).
		var creak_env: float = exp(-t * 6.0)
		var creak: float = sin(t * (600.0 + 200.0 * sin(t * 30.0)) * TAU) * 0.35 * creak_env
		# Thump: low sine punch at the start.
		var thump_env: float = exp(-t * 22.0)
		var thump: float = sin(t * 90.0 * TAU) * 0.55 * thump_env
		# Mix; apply a soft clipper so we don't go over 1.0.
		var mix: float = snap_noise + creak + thump
		# Light lowpass on the snap tail so it isn't pure white noise.
		var lp: float = prev_lp + 0.35 * (mix - prev_lp)
		prev_lp = lp
		var s: float = clampf(lp, -1.0, 1.0)
		var v: int = int(s * 32767.0)
		data[i * 2] = v & 0xFF
		data[i * 2 + 1] = (v >> 8) & 0xFF
	var stream := AudioStreamWAV.new()
	stream.data = data
	stream.mix_rate = sr
	stream.format = AudioStreamWAV.FORMAT_16_BITS
	stream.stereo = false
	return stream

# --- Hatch teleports ---------------------------------------------------------

## The Guest can use the basement hatch. When it steps into the "HatchDown"
## area (top of ladder), we teleport to "HatchUp" (bottom), and vice versa.
## Without this, the Guest is trapped on one floor — the navmesh covers one
## floor at a time.
func _try_hatch_teleport() -> void:
	if _hatch_cooldown > 0.0:
		return
	for g in ["hatch_down", "hatch_up"]:
		var zones: Array = _body.get_tree().get_nodes_in_group(g)
		for z in zones:
			if not (z is Node3D):
				continue
			var zone: Node3D = z
			if _body.global_position.distance_to(zone.global_position) > HATCH_USE_DISTANCE:
				continue
			# Teleport to the matching hatch on the other floor.
			var target_group: String = "hatch_up" if g == "hatch_down" else "hatch_down"
			var targets: Array = _body.get_tree().get_nodes_in_group(target_group)
			if targets.is_empty():
				continue
			var target: Node3D = targets[0] as Node3D
			if target == null:
				continue
			# Tiny horizontal jitter so we don't end up exactly on the same
			# AABB sample — otherwise the same query might fire next frame.
			var jitter := Vector3(randf_range(-0.2, 0.2), 0.0, randf_range(-0.2, 0.2))
			_body.global_position = target.global_position + jitter + Vector3(0, 0.2, 0)
			# Reset cached target so we re-plan on the new floor.
			if _agent:
				_agent.target_position = _last_target if _last_target != Vector3.INF else _body.global_position
			_hatch_cooldown = HATCH_COOLDOWN
			return