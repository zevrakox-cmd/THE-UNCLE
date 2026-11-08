extends Node
## FirstSightingCinematic — a 0.6-second beat the FIRST TIME the player
## sees the Guest model "in the wild" (not in a mimic, not on a tape, not
## on a jumpscare image). The mimic is intentionally NOT in the
## "guest" group, so we look up the real Guest via group lookup.
##
## Detection strategy:
##   * Each physics frame, raycast from the player's Camera3D forward.
##   * If the raycast hits something whose ancestor is in group "guest"
##     AND the player is within the Guest's natural view distance
##     (<= FIRST_SIGHTING_RANGE), this counts as "the player sees the
##     Guest".
##   * The first time this happens in a run, play the cinematic:
##       - Engine.time_scale = 0.5x for 0.6s
##       - Audio.set_voice_pitch(1.3) — the heartbeat spikes
##       - All ambient sounds mute for 0.4s (Ambient bus volume -inf)
##       - Then resume normal pitch + ambient
##
## The cinematic is one-shot per run; after firing, `_fired` stays true and
## we never fire again. We also skip firing during UI overlays (notes,
## pause, etc.) so the cinematic doesn't stomp on an open note.

const FIRST_SIGHTING_RANGE := 18.0   # metres
const DOT_THRESHOLD := 0.55          # camera-forward vs. player->Guest
const SLOW_MO_SCALE := 0.5
const SLOW_MO_HOLD := 0.6
const MUTE_HOLD := 0.4
const HEARTBEAT_PITCH := 1.3

var _fired: bool = false
var _active: bool = false
var _ray: RayCast3D = null
var _tween: Tween = null

## Public reset — allows the cinematic to fire again on a fresh run.
func reset() -> void:
	_fired = false
	_active = false
	# If we were in the middle of a beat, restore state cleanly.
	if _tween and _tween.is_valid():
		_tween.kill()
	_tween = null
	Engine.time_scale = 1.0
	Audio.set_voice_pitch(1.0)
	# Restore ambient bus if it was muted; we don't track the saved value
	# here (game_manager owns the bus lifecycle), so a 0dB restore is the
	# safe default — matches the original layout.
	var ambient_idx: int = AudioServer.get_bus_index("Ambient")
	if ambient_idx != -1:
		AudioServer.set_bus_volume_db(ambient_idx, 0.0)

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	# Build the raycast lazily; we update its target each frame.
	_ray = RayCast3D.new()
	_ray.target_position = Vector3(0, 0, -FIRST_SIGHTING_RANGE)
	_ray.collide_with_areas = true
	_ray.collide_with_bodies = true
	_ray.enabled = false
	add_child(_ray)


func _physics_process(_delta: float) -> void:
	if _fired or _active:
		return
	# Skip during UI overlays so we don't slow-mo while a note is open.
	if Game and Game.has_method("is_ui_open") and Game.is_ui_open():
		return
	# Need a player + camera.
	var player := Game.player if Game else null
	if player == null:
		return
	var cam: Camera3D = player.get_node_or_null("Head/Camera3D") as Camera3D
	if cam == null:
		return

	# Find the real Guest (not mimic — mimic is NOT in group "guest").
	var guest := get_tree().get_first_node_in_group("guest")
	if guest == null or not is_instance_valid(guest):
		return
	# Skip if the Guest is dormant and not yet a threat — but we want the
	# first sighting to count even during PATROL/CHASE. The point of the
	# beat is: the FIRST time the player *visually* registers the Guest.
	# So we don't gate by state; we just need them in line of sight.

	# Distance + camera-forward dot check.
	var to_guest: Vector3 = guest.global_position - cam.global_position
	var dist: float = to_guest.length()
	if dist > FIRST_SIGHTING_RANGE or dist < 0.01:
		return
	var fwd: Vector3 = -cam.global_transform.basis.z
	var dot: float = fwd.normalized().dot(to_guest.normalized())
	if dot < DOT_THRESHOLD:
		return

	# Re-aim the raycast to the guest and check it's actually visible
	# (no wall in the way). The raycast hits a collision body, not the
	# CharacterBody3D's "model" subtree, so we ray toward the guest root
	# with collision_mask = 1 (default world geometry).
	_ray.enabled = true
	_ray.global_position = cam.global_position
	var look_dir: Vector3 = (guest.global_position + Vector3(0, 1.4, 0)) - cam.global_position
	if look_dir.length() < 0.01:
		return
	_ray.target_position = look_dir
	_ray.force_raycast_update()
	if not _ray.is_colliding():
		# Clear line of sight? In Godot a raycast that doesn't hit the
		# default layer means there's no geometry between us — perfect.
		# If it DOES collide, something is in the way.
		pass  # treat "no collision" as clear LOS
	var collider: Object = _ray.get_collider()
	if collider != null:
		# If we hit something that's part of the Guest (or its subtree),
		# that's the ideal sighting. If we hit a wall first, the player
		# can't see the Guest yet.
		var collider_ancestor_in_guest: bool = false
		var node: Node = collider as Node
		while node != null:
			if node.is_in_group("guest"):
				collider_ancestor_in_guest = true
				break
			node = node.get_parent()
		if not collider_ancestor_in_guest:
			return  # a wall is in the way

	# All checks pass — fire the cinematic.
	_fired = true
	_active = true
	_fire_cinematic()


func _fire_cinematic() -> void:
	# Time scale to 0.5x
	Engine.time_scale = SLOW_MO_SCALE
	# Heartbeat pitch spike
	Audio.set_voice_pitch(HEARTBEAT_PITCH)
	# Mute the Ambient bus for 0.4s — saves baseline, restores after.
	var ambient_idx: int = AudioServer.get_bus_index("Ambient")
	var prev_db: float = 0.0
	if ambient_idx != -1:
		prev_db = AudioServer.get_bus_volume_db(ambient_idx)
		AudioServer.set_bus_volume_db(ambient_idx, -60.0)

	# Schedule restore + resume. Use named helpers instead of inline lambdas
	# (GDScript 4.7's lambda parsing inside multi-callback tweens can choke on
	# nested if-blocks; named funcs are bullet-proof).
	_tween = create_tween()
	_tween.tween_interval(MUTE_HOLD)
	_tween.tween_callback(_on_mute_done.bind(ambient_idx, prev_db))
	_tween.tween_interval(SLOW_MO_HOLD - MUTE_HOLD)
	_tween.tween_callback(_on_slow_done)


func _on_mute_done(bus_idx: int, original_db: float) -> void:
	if bus_idx != -1:
		AudioServer.set_bus_volume_db(bus_idx, original_db)


func _on_slow_done() -> void:
	Engine.time_scale = 1.0
	Audio.set_voice_pitch(1.0)
	_active = false
	_tween = null
