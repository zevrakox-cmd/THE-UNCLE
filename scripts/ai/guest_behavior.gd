extends Node

## GuestBehavior — investigation, stalking, and learning for the Guest.
##
## On top of the navigation system in guest_navigation.gd, this layer makes the
## Guest feel like a *living* hunter:
##   - Searching a noise location uses an expanding spiral instead of "walk there and stop"
##   - Hiding-spot logic waits outside the player's closet, then creeps closer
##     as patience builds
##   - Stalking circles an area instead of beelining
##   - Learning: tracks per-run data (hide spots used, noise counts) so the
##     Guest escalates after repeated catches
##
## This is a behavior module — the Guest's state machine in guest_ai.gd calls
## into it and lets it pick the next nav target.

class_name GuestBehavior

# --- Tuning knobs ------------------------------------------------------------

@export var spiral_loop_count: int = 3
@export var spiral_radius_step: float = 1.5
@export var spiral_points_per_loop: int = 6

@export var patience_max: float = 14.0  # seconds the Guest will wait at a hide spot
@export var patience_close_radius: float = 1.5  # when patience is full, the Guest is THIS close
@export var patience_start_radius: float = 4.5  # when patience is 0, the Guest waits THIS far away

@export var stalk_orbit_radius: float = 5.0
@export var stalk_orbit_speed_deg: float = 35.0

# --- Per-run learning --------------------------------------------------------

var hide_spots_used: Array[String] = []
var noise_events_triggered: int = 0
var times_caught_seen: int = 0  # authoritative per-run catch escalation count

# --- Internal search state ---------------------------------------------------

var _active_spiral_center: Vector3 = Vector3.INF
var _active_spiral_loop: int = 0
var _active_spiral_index: int = 0

var _patience_target_hide: Node3D = null
var _patience_seconds: float = 0.0

var _stalk_center: Vector3 = Vector3.INF
var _stalk_angle: float = 0.0

# Reference to the host Guest so we can use its helpers (senses etc).
var _guest: Node3D = null

# Reference to the Guest's personality module (optional; nil-safe so existing
# callers that construct GuestBehavior without personality don't crash).
# Untyped on purpose — keeps the script decoupled from guest_personality.gd's
# class_name so GDScript's loader can compile them in any order.
var _personality = null

func _init(guest: Node3D) -> void:
	_guest = guest

func reset_run() -> void:
	hide_spots_used.clear()
	noise_events_triggered = 0
	times_caught_seen = 0
	_active_spiral_center = Vector3.INF
	_patience_target_hide = null
	_patience_seconds = 0.0
	_stalk_center = Vector3.INF
	_hide_hunt_active = false
	_hide_hunt_origin = Vector3.INF
	_hide_hunt_focus = null
	_hide_hunt_cluster.clear()
	_hide_hunt_index = 0
	# Reset improvement-set state (last-seen memory + group assignment).
	last_seen_player_pos = Vector3.INF
	last_seen_player_dir = Vector3.ZERO
	last_seen_velocity = 0.0
	last_seen_time = -10000.0
	_group_assignment = Vector3.INF
	_group_assignment_time = -10000.0
	_group_lead_id = -1
	# Reset patience-learning stats (the Guest forgets how long it learned to wait).
	avg_hide_wait_seconds = 14.0
	patience_learning_samples = 0
	# Reset sound-source triangulation memory.
	sound_samples.clear()

## Bind the personality module so this behavior can read curiosity/aggression/
## patience. Safe to leave unset — all reads are nil-safe.
## We use an untyped parameter to avoid GDScript class-name resolution
## coupling between the two scripts (they can be loaded in any order).
func bind_personality(p) -> void:
	_personality = p

## Per-run difficulty hooks. Called every frame from guest_ai so the difficulty
## state stays current.
func apply_difficulty(patrol_speed: float, chase_speed: float, hearing_radius: float) -> Vector3:
	# Returns: (patrol_speed, chase_speed, hearing_radius) with the difficulty
	# multipliers applied.
	var chase: float = chase_speed
	var hear: float = hearing_radius
	if times_caught_seen >= 2:
		chase *= 1.10  # 10% faster
		hear += 2.0    # +2m hearing
	return Vector3(patrol_speed, chase, hear)

# === SEARCH / INVESTIGATION ===================================================

## Begin an expanding-spiral search centered on a noise position. After the
## spiral completes the Guest falls back to a random wander.
## When curiosity is high the spiral widens and runs more loops — the Guest
## "checks more rooms" instead of giving up after a tight sweep.
func start_spiral_search(noise_pos: Vector3) -> void:
	_active_spiral_center = noise_pos
	_active_spiral_loop = 0
	_active_spiral_index = 0

## Effective spiral loop count, modulated by curiosity.
## At curiosity 0..0.5 we use the default; 0.5..1.0 we run more loops.
func effective_spiral_loops() -> int:
	if _personality == null:
		return spiral_loop_count
	var bonus: int = int(clampf(_personality.curiosity - 0.5, 0.0, 1.0) * 3.0)
	return spiral_loop_count + bonus

## Effective spiral radius step, modulated by curiosity (more curious = wider
## per-loop expansion).
func effective_spiral_radius_step() -> float:
	if _personality == null:
		return spiral_radius_step
	return spiral_radius_step * (1.0 + _personality.curiosity * 0.6)

## Returns true while a spiral is in progress.
func is_searching() -> bool:
	return _active_spiral_center != Vector3.INF

## Advance the spiral one step and return the next point to navigate to.
## Returns Vector3.INF if the spiral is done.
func next_spiral_point() -> Vector3:
	if _active_spiral_center == Vector3.INF:
		return Vector3.INF
	var loop: int = _active_spiral_loop
	var idx: int = _active_spiral_index
	if loop >= effective_spiral_loops():
		_active_spiral_center = Vector3.INF
		return Vector3.INF
	var radius: float = (loop + 1) * effective_spiral_radius_step()
	# Step angle around the center. Use idx to spread points across the loop.
	var angle: float = (float(idx) / float(max(1, spiral_points_per_loop))) * TAU + loop * 0.6
	var pt: Vector3 = _active_spiral_center + Vector3(cos(angle) * radius, 0, sin(angle) * radius)
	# Increment; wrap when we fill the loop.
	_active_spiral_index += 1
	if _active_spiral_index >= spiral_points_per_loop:
		_active_spiral_index = 0
		_active_spiral_loop += 1
	return pt

## Pick the nearest hiding spot (by world distance) to a query position.
func nearest_hiding_spot(pos: Vector3) -> Node3D:
	var best: Node3D = null
	var best_d: float = INF
	for n in _guest.get_tree().get_nodes_in_group("hiding_spot"):
		if not (n is Node3D):
			continue
		var n3: Node3D = n
		var d: float = pos.distance_to(n3.global_position)
		if d < best_d:
			best_d = d
			best = n3
	return best

## Record that the player is hiding in `spot` (call on first detection).
func note_player_hiding(spot: Node3D) -> void:
	if spot == null:
		return
	var group: String = spot.name
	# Capture both the spot's own name and any ancestor group names that
	# might identify the spot ("ClosetHide", "BedHide", etc.).
	for g in spot.get_groups():
		if g not in hide_spots_used:
			hide_spots_used.append(g)
	if group not in hide_spots_used:
		hide_spots_used.append(group)

## When the Guest knows the player is in `spot`, begin waiting outside it.
## The Guest closes in over `patience_max` seconds.
func begin_patience(spot: Node3D) -> void:
	_patience_target_hide = spot
	_patience_seconds = 0.0

## Runtime override of `patience_max`. Lets guest_ai plug in the learned
## patience value (improvement #1) without touching the exported default.
func set_patience_max(v: float) -> void:
	patience_max = maxf(1.0, v)

## Read the seconds we've waited at the current hide spot. Used by
## guest_ai to record a patience-learning outcome once the player emerges.
func get_patience_seconds() -> float:
	return _patience_seconds

func is_patience_active() -> bool:
	return _patience_target_hide != null

## Tick the patience clock; return where the Guest should stand while waiting.
## As patience grows, the stand-off radius shrinks. When aggression is high
## the patience_max shrinks and the close-radius shrinks (the Guest crowds
## the closet instead of standing back politely).
func tick_patience(delta: float) -> Vector3:
	if _patience_target_hide == null:
		return Vector3.INF
	var eff_max: float = patience_max
	var close_r: float = patience_close_radius
	if _personality != null:
		# High aggression -> less max wait, tighter close radius
		eff_max = patience_max * (1.0 - _personality.aggression * 0.45)
		close_r = patience_close_radius * (1.0 - _personality.aggression * 0.4)
	_patience_seconds = minf(_patience_seconds + delta, eff_max)
	var t: float = _patience_seconds / maxf(0.001, eff_max)  # 0..1
	var radius: float = lerp(patience_start_radius, close_r, t)
	# Face the hide spot from a slowly-rotating angle so the Guest doesn't stand
	# perfectly still — gives the player a *feeling* of someone circling.
	var angle: float = _patience_seconds * 0.4
	var center: Vector3 = _patience_target_hide.global_position
	var pt: Vector3 = center + Vector3(cos(angle), 0, sin(angle)) * radius
	return pt

## True when personality says the Guest should ignore the "wait outside the
## closet" patience protocol and escalate (high aggression = "I don't care
## about the rules").
func should_break_patience() -> bool:
	if _personality == null:
		return false
	return _personality.breaks_hiding_rules() and _patience_seconds >= patience_max * 0.6

## End patience (player left the spot, or Guest escalated).
func end_patience() -> void:
	_patience_target_hide = null
	_patience_seconds = 0.0

## Public read of the current hide-spot target (so guest_ai can peek into it).
func get_patience_target() -> Node3D:
	return _patience_target_hide

## True when patience has fully elapsed — the Guest is at the hide-spot door.
## With high aggression, patience is satisfied sooner (the Guest crowds the
## door faster).
func patience_satisfied() -> bool:
	if _personality != null and _personality.aggression > 0.5:
		# Aggressive Guest satisfies patience ~30% earlier
		return _patience_seconds >= patience_max * 0.7
	return _patience_seconds >= patience_max

# === STALKING ================================================================

## Begin circling an area the Guest last saw the player.
func start_stalk(center: Vector3) -> void:
	_stalk_center = center
	# Seed angle so we approach from a perpendicular to the player's escape route.
	_stalk_angle = randf() * TAU

## Stop circling.
func stop_stalk() -> void:
	_stalk_center = Vector3.INF

func is_stalking() -> bool:
	return _stalk_center != Vector3.INF

## Advance the stalk one frame. Returns the next point to navigate to.
## Stalk orbit radius tightens with high curiosity (the Guest gets closer to
## the last known position before deciding to engage).
func tick_stalk(delta: float) -> Vector3:
	if _stalk_center == Vector3.INF:
		return Vector3.INF
	var orbit: float = stalk_orbit_radius
	if _personality != null:
		# High curiosity = tighter orbit (closer to last known position)
		orbit = stalk_orbit_radius * (1.0 - _personality.curiosity * 0.4)
	_stalk_angle += deg_to_rad(stalk_orbit_speed_deg) * delta
	return _stalk_center + Vector3(cos(_stalk_angle), 0, sin(_stalk_angle)) * orbit

## Effective orbit radius — exposed for guest_ai if it wants to read it.
func effective_orbit_radius() -> float:
	if _personality == null:
		return stalk_orbit_radius
	return stalk_orbit_radius * (1.0 - _personality.curiosity * 0.4)

# === LEARNING / DIFFICULTY ===================================================

## Returns the hide spot the Guest should prefer (the LAST one the player used)
## or null if no learning data yet.
func preferred_first_check() -> Node3D:
	if times_caught_seen < 3:
		return null
	if hide_spots_used.is_empty():
		return null
	# Find a hide spot whose group matches the most-recent entry.
	var target_group: String = hide_spots_used[hide_spots_used.size() - 1]
	for n in _guest.get_tree().get_nodes_in_group(target_group):
		if n is Node3D:
			return n
	# Fall back: any hide spot.
	for n in _guest.get_tree().get_nodes_in_group("hiding_spot"):
		if n is Node3D:
			return n
	return null

## Returns true if the Guest has "learned" the player's preferred escape route
## (front door / car / upstairs) — used to bias patrol target selection.
func learned_escape_routes() -> bool:
	return times_caught_seen >= 4

## Pick a "player-preferred" escape position the Guest should patrol toward.
## Returns Vector3.INF if no preference is set yet.
func learned_escape_target() -> Vector3:
	if not learned_escape_routes():
		return Vector3.INF
	# Front door area (from FrontDoor in house.tscn: pos (6, 1.1, 0.3)).
	var front := _guest.get_tree().get_first_node_in_group("front_door")
	if front is Node3D:
		return (front as Node3D).global_position
	# Fall back: any car escape node.
	var car := _guest.get_tree().get_first_node_in_group("car_escape")
	if car is Node3D:
		return (car as Node3D).global_position
	return Vector3.INF

## Per-run: record a noise event.
func note_noise_event() -> void:
	noise_events_triggered += 1

## THE ONLY writer of catch count. Other systems read this value as a mirror.
func note_player_caught() -> void:
	times_caught_seen += 1

func catch_count() -> int:
	return times_caught_seen

# === HIDE_HUNT ===============================================================
##
## When the Guest hears noise from a hiding spot, it doesn't just check the
## one spot — it patrols a *cluster* of nearby hide spots. The cluster is
## built from the noise origin: every hide spot within HIDE_HUNT_NEIGHBOR_RADIUS
## meters is in scope. The Guest cycles through them, returning to the focus
## spot periodically. This module owns the cluster list and the cycling —
## the AI just asks for the next target each time it needs a new patrol point.
## This mirrors the existing `preferred_first_check` learning pattern but is
## triggered by hearing (one noise event) rather than by catch count.

@export var hide_hunt_neighbor_radius: float = 12.0  # meters around noise to include
@export var hide_hunt_revisit_focus_every: float = 4.0  # seconds before re-checking the focus spot

var _hide_hunt_active: bool = false
var _hide_hunt_origin: Vector3 = Vector3.INF
var _hide_hunt_focus: Node3D = null
var _hide_hunt_cluster: Array[Node3D] = []
var _hide_hunt_index: int = 0
var _hide_hunt_last_focus_time: float = -10000.0

# --- Patience learning (improvement #1) --------------------------------------
## The Guest records the actual seconds it waited outside each hide spot
## before the player emerged (or before the Guest gave up). On the next hide
## encounter the Guest waits proportionally longer — "learning" that the
## player is patient. Bounded so a long wait doesn't snowball forever.
var avg_hide_wait_seconds: float = 14.0
var patience_learning_samples: int = 0
const PATIENCE_LEARNING_MIN: float = 6.0
const PATIENCE_LEARNING_MAX: float = 45.0

# --- Sound triangulation (improvement #2) ------------------------------------
## Buffer of recent noise positions + loudness, used to triangulate where the
## noise actually came from. The Guest approximates source by taking the
## loudness-weighted average of the last few samples — works because louder
## samples are also closer to the true source.
var sound_samples: Array = []  # Array of { pos: Vector3, loudness: float, time: float }
const SOUND_BUFFER_WINDOW: float = 8.0
const SOUND_BUFFER_MAX: int = 6

## Effective patience to use at the next hide encounter (lerps toward the
## learned average). Exposed so guest_ai can swap in the adjusted patience_max.
func effective_patience_max() -> float:
	return clampf(avg_hide_wait_seconds, PATIENCE_LEARNING_MIN, PATIENCE_LEARNING_MAX)

## Record a hide-spot encounter outcome (seconds we waited). Updates the
## running mean so subsequent encounters lean toward this duration.
func record_patience_outcome(seconds_waited: float, player_emerged: bool) -> void:
	if not player_emerged:
		# We gave up first — keep the learned wait from creeping.
		return
	patience_learning_samples += 1
	# EMA: weight recent samples more than old, so the Guest adapts.
	var w: float = 1.0 / float(patience_learning_samples)
	avg_hide_wait_seconds = lerpf(avg_hide_wait_seconds, seconds_waited, w)
	avg_hide_wait_seconds = clampf(avg_hide_wait_seconds, PATIENCE_LEARNING_MIN, PATIENCE_LEARNING_MAX)

## Add a noise sample to the rolling buffer (called by guest_ai.on_noise).
func record_sound_sample(pos: Vector3, loudness: float, time: float) -> void:
	sound_samples.append({"pos": pos, "loudness": loudness, "time": time})
	# Drop samples outside the window so triangulation stays current.
	var i: int = 0
	while i < sound_samples.size():
		if (time - sound_samples[i]["time"]) > SOUND_BUFFER_WINDOW:
			sound_samples.remove_at(i)
			continue
		i += 1
	# Cap buffer size to SOUND_BUFFER_MAX (oldest dropped).
	while sound_samples.size() > SOUND_BUFFER_MAX:
		sound_samples.remove_at(0)

## Triangulate (heuristic) the source of recent noise. Returns Vector3.INF if
## fewer than 2 samples exist; otherwise returns the loudness-weighted
## centroid of the buffer — louder samples dominate, approximating the source.
func triangulate_sound_source() -> Vector3:
	if sound_samples.size() < 2:
		return Vector3.INF
	var weighted_pos: Vector3 = Vector3.ZERO
	var total_weight: float = 0.0
	for s in sound_samples:
		var w: float = float(s["loudness"]) + 0.05
		weighted_pos += Vector3(s["pos"]) * w
		total_weight += w
	if total_weight <= 0.0:
		return Vector3.INF
	return weighted_pos / total_weight

## Begin a hide-hunt around a noise origin. The focus spot (closest hide spot
## to the noise) is included in the cluster; we always cycle back to it on
## `hide_hunt_revisit_focus_every` ticks.
func begin_hide_hunt(noise_pos: Vector3, focus: Node3D) -> void:
	_hide_hunt_active = true
	_hide_hunt_origin = noise_pos
	_hide_hunt_focus = focus
	_hide_hunt_index = 0
	_hide_hunt_last_focus_time = -10000.0
	_hide_hunt_cluster.clear()
	# Build cluster: every hide spot within `hide_hunt_neighbor_radius`.
	for n in _guest.get_tree().get_nodes_in_group("hiding_spot"):
		if not (n is Node3D):
			continue
		var nd: float = noise_pos.distance_to((n as Node3D).global_position)
		if nd <= hide_hunt_neighbor_radius:
			_hide_hunt_cluster.append(n)

## End the hide-hunt. The Guest resumes normal search.
func end_hide_hunt() -> void:
	_hide_hunt_active = false
	_hide_hunt_origin = Vector3.INF
	_hide_hunt_focus = null
	_hide_hunt_cluster.clear()
	_hide_hunt_index = 0

func is_hide_hunt_active() -> bool:
	return _hide_hunt_active

## Returns the next hide spot the Guest should walk to during a hide-hunt.
## Cycles through the cluster in order; periodically snaps back to the focus
## spot so we always re-confirm the original noise source.
## Returns null if the cluster is empty or hide-hunt is inactive.
func next_hide_hunt_target() -> Node3D:
	if not _hide_hunt_active or _hide_hunt_cluster.is_empty():
		return null
	# Periodically return to the focus spot to re-confirm.
	var now: float = float(Time.get_ticks_msec()) / 1000.0
	if (_hide_hunt_focus != null) and ((now - _hide_hunt_last_focus_time) >= hide_hunt_revisit_focus_every):
		_hide_hunt_last_focus_time = now
		return _hide_hunt_focus
	# Advance through the cluster; wrap.
	if _hide_hunt_index >= _hide_hunt_cluster.size():
		_hide_hunt_index = 0
	var spot: Node3D = _hide_hunt_cluster[_hide_hunt_index]
	_hide_hunt_index += 1
	if spot == null:
		return null
	return spot

## Public read of the focus hide spot (so guest_ai can ask "are we close?").
func get_hide_hunt_focus() -> Node3D:
	return _hide_hunt_focus

## How many hide spots are in the active cluster (0 if inactive).
func hide_hunt_cluster_size() -> int:
	if not _hide_hunt_active:
		return 0
	return _hide_hunt_cluster.size()

# === LAST-SEEN DIRECTION MEMORY ===============================================
##
## Behavior #3 of the Guest AI improvement set: when the Guest loses sight of
## the player, it remembers the direction the player was last moving. On
## sight loss the Guest "retraces" from the last direction rather than
## beelining into a static point — the player feels pursued, not pinpointed.
##
## The data lives on this module so it survives across CHASE -> SEARCH
## transitions (the host `guest_ai` resets it on every successful re-sight).

var last_seen_player_pos: Vector3 = Vector3.INF
var last_seen_player_dir: Vector3 = Vector3.ZERO
var last_seen_velocity: float = 0.0
var last_seen_time: float = -10000.0

## Update the direction/velocity snapshot. Called from guest_ai once per
## physics tick while the player is visible.
func note_player_visible(pos: Vector3, vel: Vector3, now: float) -> void:
	last_seen_player_pos = pos
	last_seen_velocity = Vector2(vel.x, vel.z).length()
	if last_seen_velocity > 0.05:
		last_seen_player_dir = Vector3(vel.x, 0, vel.z) / last_seen_velocity
	last_seen_time = now

## Forget the last-seen data (called when the player has clearly escaped — e.g.
## Guest gave up searching).
func clear_last_seen() -> void:
	last_seen_player_pos = Vector3.INF
	last_seen_player_dir = Vector3.ZERO
	last_seen_velocity = 0.0
	last_seen_time = -10000.0

## Returns a Vector3.INF if no data, else the predicted position after `ahead`
## seconds based on the last-seen direction and velocity.
func predicted_next_position(ahead: float) -> Vector3:
	if last_seen_player_pos == Vector3.INF or last_seen_velocity <= 0.05:
		return Vector3.INF
	return last_seen_player_pos + last_seen_player_dir * (last_seen_velocity * ahead)

## "Retrace" target: a point along the last-seen direction at the matching
## distance (or the last-seen position itself if velocity was tiny). Used by
## guest_ai._do_search as the patrol center when we lose sight, instead of
## only the static last_known_player_pos.
func retrace_target() -> Vector3:
	if last_seen_player_pos == Vector3.INF:
		return Vector3.INF
	if last_seen_velocity <= 0.05 or last_seen_player_dir == Vector3.ZERO:
		return last_seen_player_pos
	return last_seen_player_pos + last_seen_player_dir * 4.0

# === GROUP COORDINATION ========================================================
##
## Behavior #5 of the Guest AI improvement set: when multiple Guests are alive
## (challenge mode / NG+ modifiers / scripted spawns), each Guest remembers its
## "assignment" — a target offset or alt target set by the lead Guest — so they
## flank instead of stacking on top of one another.

var _group_assignment: Vector3 = Vector3.INF
var _group_assignment_time: float = -10000.0
var _group_lead_id: int = -1

## Assign this Guest a flank / sweep target. Called by the lead Guest (or
## directly by guest_ai) when coordinating multiple Guests.
func assign_group_target(target: Vector3, lead_id: int, now: float) -> void:
	_group_assignment = target
	_group_lead_id = lead_id
	_group_assignment_time = now

## Read the current flank target (Vector3.INF if none active).
func get_group_target() -> Vector3:
	return _group_assignment

## Clear the assignment (called on catch / reset / leader lost).
func clear_group_target() -> void:
	_group_assignment = Vector3.INF
	_group_lead_id = -1