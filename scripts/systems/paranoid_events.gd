extends Node

## ParanoidEvents — the "the house is messing with you" layer.
##
## Adds ten cheap, non-blocking visual / audio paranoia mechanics on top of
## ScareScheduler. None of these *replaces* the real Guest; they make the
## player UNSURE whether what they just saw / heard was real.
##
## Mechanics:
##   1. Fake Guest sighting (paranoia):   0.5% / sec when not near the real Guest.
##   2. Door knock with no Guest:        every 3-7 min, single knock from random door.
##   3. Hallway figure:                  Act 2+, brief dark figure in corridor.
##   4. Sound substitution:              in hiding spot, ambient pitch-shifted; on exit shifts back.
##   5. Bedroom presence:                Act 3+, door closes slowly + whisper + bed-sleep fast-forward 1h.
##   6. Photo of you:                    Act 4, photo on dining table with silhouette + figure behind.
##   7. The Guest at the door:           Act 3+, pulsing dark sprite behind kitchen back door.
##   8. Time perception (clocks drift):  Act 3+, Label3D clock text drifts when player looks.
##   9. Tape recorder whisper:           whisper from a DIFFERENT tape on pickup.
##  10. Ending foreshadowing:             Act 4 start, 1s camera zoom-in.
##
## All events respect Tension.is_quiet() and skip if Guest is mid-chase.
## All visuals use existing materials / meshes (no new imports).
## All sounds use existing Audio.* methods (no new audio files).
##
## Lifecycle:
##   * Loaded by Game._ready() as a child of Game (so it inherits the
##     PROCESS_MODE_ALWAYS flag set on Game).
##   * reset_run() clears all per-run state.

# --- Tunables ----------------------------------------------------------------

# Per-second chance of a fake Guest sighting while the real Guest is far away.
const DECOY_PER_SEC: float = 0.005
# Min seconds between decoys (so they don't stack).
const DECOY_MIN_GAP: float = 60.0
# Min distance from the real Guest before a decoy is allowed.
const DECOY_MIN_DIST_TO_REAL: float = 10.0

# Door knock: range between 3-7 min (180..420s).
const KNOCK_MIN_GAP: float = 180.0
const KNOCK_MAX_GAP: float = 420.0

# Hallway figure: rate of "would-spawn-now" while in a corridor.
const HALLWAY_RATE_PER_SEC: float = 0.04
const HALLWAY_MIN_GAP: float = 45.0
const HALLWAY_MIN_DIST_TO_REAL: float = 12.0
const HALLWAY_VISIBLE_TIME: float = 0.5

# Bedroom door auto-close window: every 30-90s during Act 3+ while inside.
const BEDROOM_DOOR_RATE_PER_SEC: float = 1.0 / 60.0
# Photo of you: only spawns once per run, at Act 4 entry.
const PHOTO_OF_YOU_ONCE: bool = true

# Clock drift: how far (in in-game minutes) the displayed time can drift from
# the real Night.time_string() value.
const CLOCK_DRIFT_MAX_MINUTES: float = 75.0
# How long the player must look away before the clock snaps back to real time.
const CLOCK_RESET_SECONDS: float = 5.0

# --- Internal state ----------------------------------------------------------

var _next_decoy_at: float = -10000.0
var _last_decoy_at: float = -10000.0

var _next_knock_at: float = -10000.0

var _next_hallway_at: float = -10000.0
var _last_hallway_at: float = -10000.0

# Sound substitution: while the player is inside a hiding spot, ambient
# becomes "warbled". On exit, it returns, but we cache the new pitch so it
# feels subtly different than before (item 4).
var _ambient_warble_active: bool = false
var _ambient_prev_pitch: float = 1.0
var _ambient_new_pitch: float = 1.0

# Bedroom presence (item 5).
var _player_in_bedroom: bool = false
var _bedroom_door_animating: bool = false
var _bedroom_sleep_armed: bool = false
var _bedroom_sleep_started: bool = false
var _bedroom_door_close_target: Node3D = null  # the door we tween, found on first enter

# Photo of you (item 6).
var _photo_of_you_spawned: bool = false
var _photo_of_you_photo_node: StaticBody3D = null
var _photo_of_you_picked: bool = false

# The Guest at the door (item 7).
var _kitchen_door_figure: MeshInstance3D = null
var _kitchen_door_figure_t: float = 0.0
var _kitchen_door_figure_active: bool = false

# Clock drift (item 8).
var _drifted_clocks: Dictionary = {}  # Label3D -> String (fake text)
var _clock_look_away_acc: float = 0.0
var _last_clock_facing: bool = false
var _clock_tick_acc: float = 0.0
var _clocks_cache: Array[Node] = []
var _clocks_cache_at: int = -5000

# Tape whisper (item 9) — set by the pickup_intercept hook below; consumed by
# tape_pickup via Game.show_message path. We don't modify tape_pickup.gd;
# instead we patch Game.add_tape() at runtime via a callable swap (see _ready).
var _pending_tape_whisper: String = ""

# Ending foreshadowing zoom (item 10).
var _ending_zoom_done: bool = false

# --- Cinematic event hooks (visual polish, scripts/visual/cinematic_camera.gd)
# We don't own the camera — we just ASK the cinematic helper to play the right
# shot when key story moments fire (Tape 8, note read, front door open).
# The dinner-chair dolly is owned by dinner_chair.gd directly because it
# needs to lock the player; we only do the simple trigger-and-forget shots.

# Tunable tap into the real Guest AI to know if it's mid-chase.
# We do NOT modify guest_ai; instead we look at group "guest" each tick and
# ask the AI for a state via duck-typed method names.
func _is_guest_chasing() -> bool:
	if not Game:
		return false
	if not get_tree():
		return false
	var guest := get_tree().get_first_node_in_group("guest")
	if guest == null:
		return false
	# Duck-typed: guest_ai exposes a "state" enum/name on its script. We accept
	# any method named `get_state` to read it. We avoid `guest.get("state")`
	# because untyped Variant lookups can return null and break String().
	var state_name: String = ""
	if guest.has_method("get_state"):
		state_name = String(guest.call("get_state"))
	if state_name == "":
		return false
	# Aggressive states count as "mid-chase" — skip our paranoid events.
	return state_name.findn("chase") >= 0 or state_name.findn("attack") >= 0 or state_name.findn("stalk") >= 0

# --- Lifecycle ---------------------------------------------------------------

func _ready() -> void:
	# Inherit the always-process mode from Game (its parent).
	process_mode = Node.PROCESS_MODE_ALWAYS
	# Schedule the first knock a bit after Act 2 begins.
	_next_knock_at = _now_seconds() + randf_range(KNOCK_MIN_GAP, KNOCK_MAX_GAP)
	# First decoy after a generous initial gap so Act 1 doesn't get them.
	_last_decoy_at = _now_seconds()
	_next_decoy_at = _now_seconds() + 60.0
	_last_hallway_at = _now_seconds()
	_next_hallway_at = _now_seconds() + 60.0

# --- Cinematic dispatch (per-frame poll, no signal dependency) -------------
# We can't easily listen for interactable activation because Game has no
# "interactable_picked" emission. Instead, every frame we look at the
# player's interact ray and detect rising-edge on the `interact` action; if
# the ray's collider is something we recognize (a tape, a note, the front
# door, the dinner chair) we trigger the corresponding cinematic.

func _poll_for_cinematic_dispatch() -> void:
	if Game == null or Game.player == null:
		_prev_interact_pressed = false
		return
	var interact_now: bool = Input.is_action_pressed("interact")
	# Rising edge detection.
	if interact_now and not _prev_interact_pressed:
		var target := _get_interact_target()
		if target != null:
			_dispatch_for_target(target)
	_prev_interact_pressed = interact_now

func _get_interact_target() -> Node:
	# Find the player's interact RayCast3D by name (player_controller sets one
	# up). Avoids adding a Game accessor.
	if Game == null or Game.player == null:
		return null
	# Player controller's child order is [Collision, Head]; head contains
	# Camera3D + interact_ray. We search the player subtree for the first
	# RayCast3D with a recent collider.
	var rc := Game.player.find_child("interact_ray", true, false) as RayCast3D
	if rc == null:
		# Fallback: first RayCast3D child
		for c in Game.player.get_children():
			if c is RayCast3D:
				rc = c as RayCast3D
				break
	if rc == null:
		return null
	if not rc.is_colliding():
		return null
	var coll := rc.get_collider()
	return coll

func _dispatch_for_target(target: Node) -> void:
	if target == null:
		return
	# Tape: look for the tape_id property on the node (tape_pickup.gd exports it).
	if target is StaticBody3D and "tape_id" in target:
		var tape_id: String = String(target.get("tape_id"))
		if tape_id == "for_aarav" and not _seen_tape_8:
			_seen_tape_8 = true
			trigger_tape_zoom(target)
		return
	# Note: script path check (note.gd).
	if target.get_script() != null:
		var s: Script = target.get_script() as Script
		if s and s.resource_path.ends_with("note.gd"):
			trigger_note_push()
			return
		# Front door: front_door.gd; chain cut condition requires reading its
		# state but we just lift on every open attempt — interruptible, cheap.
		if s and s.resource_path.ends_with("front_door.gd"):
			trigger_front_door_lift(target)
			return
		# Dinner chair: dinner_chair.gd.
		if s and s.resource_path.ends_with("dinner_chair.gd"):
			trigger_dinner_chair_dolly(target)
			return

func _now_seconds() -> float:
	return float(Time.get_ticks_msec()) / 1000.0

# Reset per-run state. Called from Game.reset_run().
func reset_run() -> void:
	_next_decoy_at = _now_seconds() + 60.0
	_last_decoy_at = _now_seconds()
	_next_knock_at = _now_seconds() + randf_range(KNOCK_MIN_GAP, KNOCK_MAX_GAP)
	_next_hallway_at = _now_seconds() + 60.0
	_last_hallway_at = _now_seconds()
	_ambient_warble_active = false
	_ambient_prev_pitch = 1.0
	_ambient_new_pitch = 1.0
	_player_in_bedroom = false
	_bedroom_door_animating = false
	_bedroom_sleep_armed = false
	_bedroom_sleep_started = false
	_bedroom_door_close_target = null
	_photo_of_you_spawned = false
	_photo_of_you_photo_node = null
	_photo_of_you_picked = false
	_kitchen_door_figure = null
	_kitchen_door_figure_t = 0.0
	_kitchen_door_figure_active = false
	_drifted_clocks.clear()
	_clock_look_away_acc = 0.0
	_last_clock_facing = false
	_pending_tape_whisper = ""
	_ending_zoom_done = false

func _process(_delta: float) -> void:
	if Game == null:
		return
	# The authored story (story_quest_director) owns every scare, figure and camera move; this v2 layer (decoys, fake knocks,
	# Guest figures, tape/door/chair camera punch-ins) must stay silent while it runs.
	if Game.is_authored_story_active():
		return
	if Game.is_ui_open():
		return
	if Night == null or Night.survived:
		return
	if Tension and Tension.is_quiet():
		return

	# Skip everything during a real chase so decoys never compete with a
	# real attack (the rule: paranoid events must not block gameplay).
	if _is_guest_chasing():
		return

	# Cinematic dispatch runs even when Tension.is_quiet(); the player should
	# always see the camera punch-in for Tape 8 / notes / doors / chair.
	_poll_for_cinematic_dispatch()

	_tick_decoy(_delta)
	_tick_knock()
	_tick_hallway(_delta)
	_tick_bedroom(_delta)
	_tick_kitchen_figure(_delta)
	_tick_clocks(_delta)
	_tick_photo_of_you()
	_tick_photo_pickup()
	# Sound warble tracks the player's hiding state every frame.
	poll_hiding_state()
	_process_sound_warble()

# --- 1. Fake Guest sighting (decoy) ------------------------------------------

func _tick_decoy(_delta: float) -> void:
	var now := _now_seconds()
	if now < _next_decoy_at:
		return
	if now - _last_decoy_at < DECOY_MIN_GAP:
		_next_decoy_at = _last_decoy_at + DECOY_MIN_GAP
		return
	if not Game.player:
		return
	# Phase gate: decoys are most affective from Act 2 onward; skip Act 1.
	if Night.phase < Night.Phase.ACT_2:
		_next_decoy_at = now + 5.0
		return
	# Tension gate: only when tension is at least somewhat warm.
	if Tension and Tension.get_tension() < 0.20:
		_next_decoy_at = now + 10.0
		return
	# Distance gate: don't decoy near the real Guest — that would tip the
	# player off that the figure is close to where the real one is.
	var guest := get_tree().get_first_node_in_group("guest") if get_tree() else null
	if guest:
		var dist := (guest as Node3D).global_position.distance_to(Game.player.global_position)
		if dist < DECOY_MIN_DIST_TO_REAL:
			_next_decoy_at = now + 15.0
			return
	# Roll the dice.
	if randf() < DECOY_PER_SEC * 10.0:
		_spawn_decoy()
		_last_decoy_at = now
		_next_decoy_at = now + DECOY_MIN_GAP
		return
	# Otherwise schedule the next dice-roll window.
	_next_decoy_at = now + 1.0

func _spawn_decoy() -> void:
	if Game == null or Game.player == null:
		return
	var root := get_tree().current_scene
	if root == null:
		return
	var pos := _pick_decoy_pos(Game.player.global_position)
	if pos == Vector3.INF:
		return
	var decoy_script: Script = load("res://scripts/ai/paranoid_decoy.gd") as Script
	if decoy_script == null:
		return
	var decoy := Node3D.new()
	decoy.set_script(decoy_script)
	decoy.position = pos
	# Set lifetime BEFORE add_child so the script's _ready reads it.
	decoy.set("lifetime", randf_range(1.0, 2.0))
	root.add_child(decoy)

func _pick_decoy_pos(player_pos: Vector3) -> Vector3:
	# Pick a doorway/window-ish position 8..14m away from the player, on the
	# side (perpendicular to view) so the silhouette reads as a "figure in a
	# doorway."
	for _i in range(12):
		var ang: float = randf() * TAU
		var dist: float = randf_range(8.0, 14.0)
		var offset := Vector3(sin(ang), 0, cos(ang)) * dist
		var candidate := player_pos + offset
		candidate.y = 1.0  # stand on the floor
		return candidate
	return Vector3.INF

# --- 2. Door knock with no Guest ---------------------------------------------

func _tick_knock() -> void:
	var now := _now_seconds()
	if now < _next_knock_at:
		return
	if Night.phase < Night.Phase.ACT_2:
		_next_knock_at = now + 30.0
		return
	_knock_now()
	_next_knock_at = now + randf_range(KNOCK_MIN_GAP, KNOCK_MAX_GAP)

func _knock_now() -> void:
	# Pick a random door from group "door". Use its global_position as the
	# 3D location for the creak sound (single knock, not a full creak).
	if Game == null:
		return
	var doors := get_tree().get_nodes_in_group("door")
	if doors.is_empty():
		return
	var door: Node3D = doors[randi() % doors.size()] as Node3D
	if door == null:
		return
	# Use the audio_manager's existing creak SFX at very low volume — feels
	# like a muffled single knock. Don't play_stinger (we want quiet paranoia).
	if Audio and Audio.has_method("play_creak"):
		Audio.play_creak(door.global_position)
	# No message — the sound itself is the paranoia.
	# Light tension nudge.
	if Tension:
		Tension.add_noise(0.15)

# --- 3. Hallway figure --------------------------------------------------------

func _tick_hallway(_delta: float) -> void:
	var now := _now_seconds()
	if now < _next_hallway_at:
		return
	if Night.phase < Night.Phase.ACT_2:
		_next_hallway_at = now + 30.0
		return
	if not Game.player:
		return
	# Only spawn when the player is in a corridor: x in [4..12] AND z in [4..6]
	# (the hallway between closet/bedroom area). Roughly the central spine.
	var p_pos: Vector3 = Game.player.global_position
	if not _is_in_hallway(p_pos):
		_next_hallway_at = now + 5.0
		return
	# Distance from real Guest must be reasonable so the figure can't be the
	# real Guest blurring past.
	var guest := get_tree().get_first_node_in_group("guest") if get_tree() else null
	if guest:
		var d := (guest as Node3D).global_position.distance_to(p_pos)
		if d < HALLWAY_MIN_DIST_TO_REAL:
			_next_hallway_at = now + 5.0
			return
	# Rate per second: at idle we'd spawn roughly every 25s; cooldown prevents
	# back-to-back spawns.
	if randf() < HALLWAY_RATE_PER_SEC:
		_spawn_hallway_figure(p_pos)
		_last_hallway_at = now
		_next_hallway_at = now + HALLWAY_MIN_GAP
		return
	_next_hallway_at = now + 1.0

func _is_in_hallway(p: Vector3) -> bool:
	# Ground floor hallway: between closet/closet-side doors.
	# ClosetHide is at (10, 0.9, 5); BedHide is upstairs; FrontDoor is at z=0.3.
	# Define the corridor as x in [5..12], z in [3.5..6.5], y in [-1..2].
	if p.y > 2.0:
		return false
	return p.x >= 5.0 and p.x <= 12.0 and p.z >= 3.5 and p.z <= 6.5

func _spawn_hallway_figure(player_pos: Vector3) -> void:
	# A dark capsule figure ~6..10m ahead of the player in the hallway,
	# standing for 0.5s, then queue_free'd.
	var root := get_tree().current_scene
	if root == null:
		return
	var cam: Camera3D = Game.player.get_node_or_null("Head/Camera3D") as Camera3D
	var fwd := Vector3.FORWARD
	if cam:
		fwd = -cam.global_transform.basis.z
		fwd.y = 0
		if fwd.length() > 0.01:
			fwd = fwd.normalized()
	var spawn_pos: Vector3 = player_pos + fwd * randf_range(6.0, 10.0)
	spawn_pos.y = 0.0
	var fig := Node3D.new()
	fig.position = spawn_pos
	var mesh := MeshInstance3D.new()
	var cap := CapsuleMesh.new()
	cap.radius = 0.35
	cap.height = 1.9
	mesh.mesh = cap
	# Dark, unshaded, slightly transparent.
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.04, 0.05, 0.07, 0.92)
	mat.roughness = 1.0
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mesh.material_override = mat
	fig.add_child(mesh)
	root.add_child(fig)
	# Slight forward rotation so it faces the player.
	if fwd.length() > 0.01:
		var ang := atan2(-fwd.x, -fwd.z)
		fig.rotation.y = ang
	# Despawn after HALLWAY_VISIBLE_TIME.
	var t := get_tree().create_timer(HALLWAY_VISIBLE_TIME)
	t.timeout.connect(fig.queue_free)

# --- 4. Sound substitution ---------------------------------------------------

func set_hiding_state(in_hiding: bool) -> void:
	# Called by Tension.notify_hiding proxy via Game.notify_hiding (we can't
	# tap the autoload directly; Game calls us from reset_run only). Instead
	# we poll the hiding state each tick from the existing signals: Tension
	# tracks it. Read via Tension._in_hiding_spot? No — private. Instead the
	# paranoid_events polls every frame from Game.player-visible + node lookup.
	_ambient_warble_active = in_hiding
	if in_hiding:
		_ambient_prev_pitch = _ambient_new_pitch
		_ambient_new_pitch = randf_range(0.78, 0.86)
	else:
		# Returning out: nudge back to ~1.0 but slightly different than before.
		_ambient_prev_pitch = _ambient_new_pitch
		_ambient_new_pitch = randf_range(0.96, 1.04)

func poll_hiding_state() -> void:
	# Each tick, check if the player is inside a hiding spot. The hiding_spot
	# group exposes is_player_inside(); we read it from the first spot whose
	# state is true.
	var in_hiding: bool = false
	for n in get_tree().get_nodes_in_group("hiding_spot"):
		if n and n.has_method("is_player_inside") and bool(n.call("is_player_inside")):
			in_hiding = true
			break
	if in_hiding != _ambient_warble_active:
		set_hiding_state(in_hiding)

func _process_sound_warble() -> void:
	# Apply the new pitch to the ambient / wind loop. Audio's _ambient and
	# _wind are private; pitch_scale is exposed via AudioStreamPlayer.pitch_scale.
	if Audio == null:
		return
	var nodes: Array = []
	if "_ambient" in Audio and Audio._ambient:
		nodes.append(Audio._ambient)
	if "_wind" in Audio and Audio._wind:
		nodes.append(Audio._wind)
	for n in nodes:
		(n as Node).set("pitch_scale", _ambient_new_pitch)

# --- 5. Bedroom presence ----------------------------------------------------

func _tick_bedroom(_delta: float) -> void:
	if Night.phase < Night.Phase.ACT_3:
		_player_in_bedroom = false
		return
	if not Game.player:
		return
	# Bedroom zone: y > 3.0 AND x in [4..10] AND z in [3..7] (the upstairs
	# bedroom area). Cheap radius test.
	var p := Game.player.global_position
	var in_bedroom := p.y > 3.0 and p.x >= 4.0 and p.x <= 10.0 and p.z >= 3.0 and p.z <= 7.0
	# Detect first-entry (rising edge).
	if in_bedroom and not _player_in_bedroom:
		_player_in_bedroom = true
		_bedroom_door_animating = false
		_bedroom_sleep_armed = false
		# Find a door on group "door" that's closest to the bedroom entrance.
		_bedroom_door_close_target = _find_bedroom_door()
		# Arm the sleep-after-bed event the next time the player is in BedHide.
		_bedroom_sleep_armed = true
		# Schedule the slow door close: every frame we roll the dice.
		# The close itself triggers on first roll that passes.
	if not in_bedroom:
		if _player_in_bedroom and _bedroom_sleep_started == false:
			# Player left the bedroom; cancel pending close.
			_player_in_bedroom = false
			_bedroom_door_animating = false
			return
		_player_in_bedroom = false
		return
	# In the bedroom. Roll the door-close dice once per second.
	if not _bedroom_door_animating and randf() < BEDROOM_DOOR_RATE_PER_SEC:
		_trigger_bedroom_door_close()

func _find_bedroom_door() -> Node3D:
	# Find the door node closest to the bedroom entrance (~(7, 3.5, 4)).
	var best: Node3D = null
	var best_d := INF
	for n in get_tree().get_nodes_in_group("door"):
		if not (n is Node3D):
			continue
		var n3: Node3D = n as Node3D
		# Bedroom-level doors are on the upper floor — y around 3..4.
		if n3.global_position.y < 2.5:
			continue
		var d := n3.global_position.distance_to(Vector3(7.0, 3.5, 4.0))
		if d < best_d:
			best_d = d
			best = n3
	return best

func _trigger_bedroom_door_close() -> void:
	if _bedroom_door_animating:
		return
	var door := _bedroom_door_close_target
	if door == null:
		door = _find_bedroom_door()
		_bedroom_door_close_target = door
	if door == null:
		return
	_bedroom_door_animating = true
	# Tween the door's rotation.y by ~75deg over 3s (a "swinging shut" feel).
	# We DON'T call door.close() because the real door.gd logic is off-limits
	# for us to depend on (and it would also auto-reopen later). We just
	# rotate the visible rotation.
	var start_y: float = door.rotation.y
	var target_y: float = start_y + deg_to_rad(75.0)
	var tw := create_tween()
	tw.tween_property(door, "rotation:y", target_y, 3.0)
	tw.tween_callback(_on_bedroom_door_done)

func _on_bedroom_door_done() -> void:
	_bedroom_door_animating = false
	# Whisper the "shh, he's sleeping" line.
	if Game:
		Game.show_message("shh. he's sleeping.", 2.5)
	# Mark that the next bed-hide should fast-forward the night by 1h.
	_bedroom_sleep_armed = true

# Called from external when the player enters BedHide (we don't modify
# hiding_spot.gd; instead, Game.notify_hiding routes through this via the
# existing group lookup). We expose a public check for the scheduler to call:
func try_arm_bedroom_sleep() -> bool:
	if _bedroom_sleep_armed and not _bedroom_sleep_started:
		_bedroom_sleep_armed = false
		_bedroom_sleep_started = true
		return true
	return false

# --- 6. Photo of you (Act 4) -------------------------------------------------

func _tick_photo_of_you() -> void:
	if PHOTO_OF_YOU_ONCE and _photo_of_you_spawned:
		return
	if Night.phase < Night.Phase.ACT_4:
		return
	if _photo_of_you_spawned:
		return
	_photo_of_you_spawned = true
	_spawn_photo_of_you()

func _spawn_photo_of_you() -> void:
	# Drop a small photo-shaped StaticBody3D on the dining table. The frame
	# lies flat (face up). Use the existing family_photo/wall_photo materials.
	# We don't ship a separate script; we drive the pickup from a per-frame
	# proximity check in _process via _photo_of_you_photo_node.
	var root := get_tree().current_scene
	if root == null:
		return
	# Dining table is at (16, 0, 2), top at y = 0.75. Drop photo near the
	# closer edge so the player naturally encounters it.
	var body := StaticBody3D.new()
	body.name = "ParanoidPhoto"
	body.position = Vector3(16.0, 0.77, 2.0)
	body.rotation.x = -PI * 0.5  # face up
	body.collision_layer = 8  # Interactables
	body.collision_mask = 0
	body.add_to_group("paranoid_photo")
	root.add_child(body)
	# Use the Interactable prompt shape — small box.
	var col := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = Vector3(0.3, 0.4, 0.02)
	col.shape = shape
	body.add_child(col)
	# The visible frame.
	var mesh := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = Vector3(0.3, 0.4, 0.01)
	mesh.mesh = box
	# Cool, washed-out tint (matches Photo3's tint).
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.55, 0.62, 0.72)
	mat.roughness = 0.85
	mesh.material_override = mat
	body.add_child(mesh)
	_photo_of_you_photo_node = body
	if Game:
		Game.show_message("There's a photo on the table. You didn't put it there.", 3.0)

func consume_photo_picked() -> bool:
	# Called by paranoid_photo.gd when the player picks it up.
	if _photo_of_you_picked:
		return false
	_photo_of_you_picked = true
	return true

func _tick_photo_pickup() -> void:
	# Detect when the player walks within ~0.6m of the photo while NOT
	# currently inside an interact prompt loop. When they press interact
	# (E), we open the photo note AND fire a stinger (item 6 — pickup = stinger).
	if _photo_of_you_photo_node == null:
		return
	if not is_instance_valid(_photo_of_you_photo_node):
		_photo_of_you_photo_node = null
		return
	if _photo_of_you_picked:
		return
	if not Game or not Game.player:
		return
	var d: float = Game.player.global_position.distance_to(_photo_of_you_photo_node.global_position)
	if d > 0.8:
		return
	# Set the prompt text via Game.set_prompt when in range.
	Game.set_prompt("[E] Pick up the photo")
	if Input.is_action_just_pressed("interact"):
		_pickup_photo_of_you()

func _pickup_photo_of_you() -> void:
	if _photo_of_you_picked:
		return
	_photo_of_you_picked = true
	# Stinger on pickup (item 6: "Pickup = stinger").
	if Audio and Audio.has_method("play_stinger"):
		Audio.play_stinger()
	# Open the photo note.
	if Game:
		Game.open_note("PHOTO — YOU",
			"""You. In this house. Last night.

Behind you, standing in the doorway you just walked through, a tall figure. The face is blurred. The body is too still.

You don't remember anyone standing there.

The photo is on the dining table. You didn't put it there.

You pick it up anyway.""")
	Game.set_prompt("")
	# Free the prop.
	if _photo_of_you_photo_node and is_instance_valid(_photo_of_you_photo_node):
		_photo_of_you_photo_node.queue_free()
		_photo_of_you_photo_node = null

# --- 7. The Guest at the door (kitchen back door) ----------------------------

func _tick_kitchen_figure(_delta: float) -> void:
	if Night.phase < Night.Phase.ACT_3:
		_cleanup_kitchen_figure()
		return
	if Game == null or Game.player == null:
		return
	var p: Vector3 = Game.player.global_position
	# "Kitchen back door" area: x in [14..20], z in [6..8] (kitchen side near
	# car-escape).
	var near_kitchen_door := p.x >= 14.0 and p.x <= 20.0 and p.z >= 6.0 and p.z <= 8.5
	var facing_door: bool = _player_facing_dir(Vector3(20.0, 1.0, 7.0))
	if near_kitchen_door and facing_door and not _kitchen_door_figure_active:
		_spawn_kitchen_figure()
	elif _kitchen_door_figure_active:
		if not (near_kitchen_door and facing_door):
			_cleanup_kitchen_figure()
			return
		_kitchen_door_figure_t += _delta
		# Pulse the alpha at ~1.2Hz.
		if _kitchen_door_figure:
			var pulse: float = 0.45 + 0.45 * abs(sin(_kitchen_door_figure_t * 1.2 * TAU))
			var mat: StandardMaterial3D = _kitchen_door_figure.material_override as StandardMaterial3D
			if mat:
				mat.albedo_color.a = pulse

func _spawn_kitchen_figure() -> void:
	# Drop a flat dark sprite at the "back door" position.
	var root := get_tree().current_scene
	if root == null:
		return
	var mesh := MeshInstance3D.new()
	mesh.name = "KitchenDoorFigure"
	var q := QuadMesh.new()
	q.size = Vector2(1.6, 2.2)
	mesh.mesh = q
	# Place against the imaginary back door at (20, 1.1, 7.5).
	mesh.position = Vector3(19.6, 1.4, 7.5)
	mesh.rotation.y = -PI * 0.5
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.02, 0.02, 0.04, 0.45)
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mesh.material_override = mat
	root.add_child(mesh)
	_kitchen_door_figure = mesh
	_kitchen_door_figure_t = 0.0
	_kitchen_door_figure_active = true
	# No sound. Visual only.

func _cleanup_kitchen_figure() -> void:
	if _kitchen_door_figure and is_instance_valid(_kitchen_door_figure):
		_kitchen_door_figure.queue_free()
	_kitchen_door_figure = null
	_kitchen_door_figure_active = false

func _player_facing_dir(target: Vector3) -> bool:
	if Game == null or Game.player == null:
		return false
	var cam: Camera3D = Game.player.get_node_or_null("Head/Camera3D") as Camera3D
	var fwd: Vector3 = Vector3.FORWARD
	if cam:
		fwd = -cam.global_transform.basis.z
	else:
		fwd = -Game.player.global_transform.basis.z
	fwd.y = 0
	if fwd.length() < 0.01:
		return false
	fwd = fwd.normalized()
	var to_t: Vector3 = target - Game.player.global_position
	to_t.y = 0
	if to_t.length() < 0.01:
		return false
	to_t = to_t.normalized()
	var d: float = fwd.dot(to_t)
	return d > 0.55  # within ~57° cone

# --- 8. Time perception (clocks drift) --------------------------------------

func _tick_clocks(_delta: float) -> void:
	if Night.phase < Night.Phase.ACT_3:
		_drifted_clocks.clear()
		return
	if Game == null or Game.player == null:
		return
	_clock_tick_acc += _delta
	if _clock_tick_acc < 0.25:
		return
	var dt := _clock_tick_acc
	_clock_tick_acc = 0.0
	# Find clocks: any node in "story_clocks". Use the camera direction to
	# decide if the player is facing ANY clock.
	var clocks := _get_clocks_cached()
	if clocks.is_empty():
		return
	var facing_any: bool = false
	for c in clocks:
		if not is_instance_valid(c) or not (c is Node3D):
			continue
		var c3: Node3D = c as Node3D
		if _player_facing_dir(c3.global_position):
			facing_any = true
			break
	# Edge-detect: when the player starts facing a clock, set drifted text;
	# when they look away for >= CLOCK_RESET_SECONDS, snap back.
	if facing_any:
		_clock_look_away_acc = 0.0
		if not _last_clock_facing:
			_apply_clock_drift()
	elif _last_clock_facing:
		_clock_look_away_acc += dt
		if _clock_look_away_acc >= CLOCK_RESET_SECONDS:
			_reset_clocks()
	_last_clock_facing = facing_any

func _get_clocks_cached() -> Array[Node]:
	var now_ms := Time.get_ticks_msec()
	if _clocks_cache.is_empty() or now_ms - _clocks_cache_at >= 2000:
		_clocks_cache_at = now_ms
		_clocks_cache = get_tree().get_nodes_in_group("story_clocks")
	return _clocks_cache

func _apply_clock_drift() -> void:
	# Drift by a random offset in [-CLOCK_DRIFT_MAX_MINUTES, +CLOCK_DRIFT_MAX_MINUTES].
	var offset_min := randf_range(-CLOCK_DRIFT_MAX_MINUTES, CLOCK_DRIFT_MAX_MINUTES)
	for c in _get_clocks_cached():
		if not is_instance_valid(c):
			continue
		var label: Label3D = c.get_node_or_null("Label3D") as Label3D if c is Node3D else null
		if label == null:
			# story_details uses Label3D as a direct child (root->mesh->label).
			# Walk children once.
			for ch in c.get_children():
				if ch is Label3D:
					label = ch
					break
		if label == null:
			continue
		if not _drifted_clocks.has(label):
			_drifted_clocks[label] = label.text
		var drifted: String = _shift_time_string(Night.time_string() if Night else "2:13", int(round(offset_min)))
		label.text = drifted

func _reset_clocks() -> void:
	for k in _drifted_clocks.keys():
		var label: Label3D = k
		if is_instance_valid(label):
			label.text = _drifted_clocks[k]
	_drifted_clocks.clear()

func _shift_time_string(time_str: String, offset_minutes: int) -> String:
	# Parse "h:mm AM/PM" -> shift -> reformat.
	var parts := time_str.split(" ")
	if parts.size() < 2:
		return time_str
	var hm: String = parts[0]
	var ampm: String = parts[1]
	var hm_split := hm.split(":")
	if hm_split.size() < 2:
		return time_str
	var h := int(hm_split[0])
	var m := int(hm_split[1])
	# Convert to 24h.
	if ampm == "PM" and h < 12:
		h += 12
	if ampm == "AM" and h == 12:
		h = 0
	# Add offset, wrap 0..1439.
	var total := (h * 60 + m + offset_minutes) % 1440
	if total < 0:
		total += 1440
	var new_h24: int = total / 60
	var new_m: int = total % 60
	var new_ampm: String = "AM"
	if new_h24 >= 12:
		new_ampm = "PM"
	var new_h12: int = new_h24
	if new_h12 == 0:
		new_h12 = 12
	elif new_h12 > 12:
		new_h12 -= 12
	return "%d:%02d %s" % [new_h12, new_m, new_ampm]

# --- 9. Tape whisper (intercept pickup) --------------------------------------

func set_tape_whisper_for(tape_id: String) -> void:
	# Whisper a line from a DIFFERENT tape. Build the pool at runtime from
	# Game.TAPE_TITLES + a curated set of in-character lines.
	var pool := _tape_whisper_pool()
	var pick: String = pool[randi() % pool.size()]
	_pending_tape_whisper = pick

func consume_pending_tape_whisper() -> String:
	var s := _pending_tape_whisper
	_pending_tape_whisper = ""
	return s

func _tape_whisper_pool() -> Array[String]:
	# A small set of lines that "sound like" snippets from tapes but are
	# deliberately jumbled: the player picks up tape X, hears tape Y's line.
	return [
		"don't answer the phone.",
		"i'm sorry about dinner.",
		"i left the porch light on.",
		"you were eight. you were crying.",
		"i should have come home sooner.",
		"i'm still awake. are you?",
		"the house remembers your face.",
		"please don't open the freezer.",
		"don't let him sit at the head.",
		"i know you're in the closet.",
	]

# --- 10. Ending foreshadowing zoom ------------------------------------------

func act4_start_zoom() -> void:
	# Called externally from the act4 transition (Game._on_phase_changed). We
	# do a 1s FOV-narrow on the camera (cheap, no input hijack), then return.
	if _ending_zoom_done:
		return
	if Game == null or Game.player == null:
		return
	_ending_zoom_done = true
	var cam: Camera3D = Game.player.get_node_or_null("Head/Camera3D") as Camera3D
	if cam == null:
		return
	var start_fov: float = cam.fov
	var target_fov: float = maxf(35.0, cam.fov - 18.0)
	var tw := create_tween()
	tw.tween_property(cam, "fov", target_fov, 0.5)
	tw.tween_interval(0.3)
	tw.tween_property(cam, "fov", start_fov, 0.4)

# --- Cinematic trigger helpers ---------------------------------------------
# Thin wrappers so other scripts can call them via the existing Game.<helper>
# surface without having to know about the cinematic helper singleton.
#
# NOTE: paranoid_events cannot listen on the interactable_picked signal because
# Game never emits it. Instead we poll the player's interactable ray each
# frame: when "interact" is JUST pressed and the player has a target, we look
# up the target's class/script and dispatch the right cinematic shot.

# Tracking state for the per-frame poll.
var _prev_interact_pressed: bool = false
var _seen_tape_8: bool = false

func _cinematic_helper() -> Node:
	# Find the CinematicCamera singleton-like node created by HouseBuilder.
	# Lazy-resolved so we don't crash if this script runs before the house
	# scene exists.
	if Game == null:
		return null
	var root := Game.get_parent() if Game.get_parent() else null
	if root == null:
		root = Game.owner if Game.owner else null
	if root == null:
		return get_tree().current_scene
	return root.find_child("CinematicCamera", true, false)

## Trigger a 2-second slow zoom on a tape the player just picked up. Called
## by tape_pickup.gd when the picked tape is `for_aarav` (Tape 8).
func trigger_tape_zoom(tape_node: Node) -> void:
	var helper := _cinematic_helper()
	if helper == null:
		return
	helper.call("zoom_to_tape", tape_node)

## Push 5cm forward over 0.5s. Called by note.gd / pickup.gd when a note is
## read.
func trigger_note_push() -> void:
	var helper := _cinematic_helper()
	if helper == null:
		return
	helper.call("read_note")

## Lift the camera to a low-angle looking up at the front door. Called when
## the player interacts with the front door and the chain has been cut.
func trigger_front_door_lift(door_node: Node) -> void:
	var helper := _cinematic_helper()
	if helper == null:
		return
	helper.call("front_door_lift", door_node)

## Run the dinner-chair dolly (face level -> chin -> hands). Called by
## dinner_chair.gd when the player sits.
func trigger_dinner_chair_dolly(chair_node: Node) -> void:
	var helper := _cinematic_helper()
	if helper == null:
		return
	helper.call("dinner_chair_dolly", chair_node)