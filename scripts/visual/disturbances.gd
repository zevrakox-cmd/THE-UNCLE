extends Node
class_name Disturbances

## Disturbances — fires 8 cheap, single-shot visual disturbances at random
## over the course of a run. Each one runs at most ONCE (so the player never
## sees the same one repeat, which preserves the "was that real?" chill).
##
## All 8 share the same scheduling model: a tension-gated probability that
## climbs as the night progresses. Below MIN_TENSION_THRESHOLD nothing
## fires; above it, a per-tick roll decides which disturbance (if any)
## triggers this second. Each entry is gated by its own _used flag.
##
## All 8 disturbances:
##   1. TV flickers briefly             (TVStaticOverlay alpha pulse)
##   2. Shadow passes under a door      (thin dark quad slides under a door)
##   3. Picture is slightly off-center  (Picture node nudges + returns)
##   4. Door cracks open by ~1 inch     (rotate door body ~0.05 rad)
##   5. Window reflection shows a face  (0.2s face quad in front of a window)
##   6. Floorboard creak — visible dust (3 dust particles fall at the spot)
##   7. Light bulb flickers once        (one-shot OmniLight energy zero/blip)
##   8. Shadow on the wall moves        (dark quad slides along a wall)
##
## Cheap because:
##   * One scheduler tick per second (not per frame).
##   * The visual elements are simple unlit quads with alpha — no shaders,
##     no SubViewport, no per-frame light updates beyond the bulb flicker.
##   * Each disturbance is single-shot, so once it fires its tweens are the
##     only per-frame cost and they auto-free.

# Tension gate: disturbances only start after tension crosses this value.
const MIN_TENSION_THRESHOLD: float = 0.35
# Probability per scheduler tick (per second) once threshold is crossed.
# Multiplied by current tension so it scales with the night.
const BASE_PROB_PER_TICK: float = 0.012
# Tension factor: at full tension, prob becomes BASE * (1 + tension_factor)
const TENSION_FACTOR: float = 3.0
# Tick interval (s) — the scheduler that decides if a disturbance fires.
const TICK_S: float = 1.0

# Min seconds between any two disturbances (so the player has room to
# register each event before the next one stacks on top).
const MIN_GAP_S: float = 25.0

# Each disturbance has a list of candidate anchors it picks at random. We
# hard-code these in world space, matching the layout in house_builder.gd.

# Window positions: north entry, north dining, south living, south kitchen,
# upstairs bedroom, upstairs grandma, west bathroom.
const WINDOW_ANCHORS: Array = [
	Vector3(ROOM * 1.5, 1.6, -0.02),    # entry
	Vector3(ROOM * 4.5, 1.6, -0.02),    # dining
	Vector3(ROOM * 1.5, 1.6, ROOM * 2 + 0.02),  # living
	Vector3(ROOM * 4.5, 1.6, ROOM * 2 + 0.02),  # kitchen
	Vector3(ROOM * 1.5, 3.2 + 1.6, -0.02),       # bedroom
	Vector3(ROOM * 4.5, 3.2 + 1.6, -0.02),       # grandma
	Vector3(-0.02, 1.6, ROOM * 0.8),             # bathroom
]

# Door positions for the "shadow under door" effect. Z+0.05 sits just
# inside the room; we use a small dark quad that scrolls left-to-right.
const DOOR_ANCHORS: Array = [
	# entry front door
	{"pos": Vector3(ROOM * 2, 0.02, 0.30), "size": Vector2(0.9, 0.04), "rot_y": 0.0},
	# dining -> kitchen doorway
	{"pos": Vector3(ROOM * 3, 0.02, ROOM * 0.5), "size": Vector2(0.9, 0.04), "rot_y": deg_to_rad(90.0)},
	# bathroom door (west wall)
	{"pos": Vector3(0.30, 0.02, ROOM * 0.5), "size": Vector2(0.9, 0.04), "rot_y": deg_to_rad(90.0)},
	# upstairs bedroom door
	{"pos": Vector3(ROOM * 1.5, 3.22, ROOM * 1.0), "size": Vector2(0.9, 0.04), "rot_y": 0.0},
	# grandma door
	{"pos": Vector3(ROOM * 3.5, 3.22, ROOM * 1.0), "size": Vector2(0.9, 0.04), "rot_y": 0.0},
	# basement hatch
	{"pos": Vector3(ROOM * 4.5, 0.02, 0.30), "size": Vector2(0.8, 0.04), "rot_y": 0.0},
]

# Pictures on the wall — we use nodes that are children of the House scene
# root. The picture disturbance picks a candidate by group "story_photos"
# (preferred) or the static "photo" group, then nudges the rotation.
# No anchors list is needed — discovered at runtime.

# Wall-shadow anchor walls (a list of long stretches of wall that the
# shadow will travel along). Each entry is a starting point, an end point,
# and a "facing" rotation so the shadow quad faces into the room.
const WALL_STRETCHES: Array = [
	# living room east wall
	{"from": Vector3(ROOM * 1.0, 1.6, ROOM * 1.2), "to": Vector3(ROOM * 1.0, 1.6, ROOM * 1.8), "rot_y": deg_to_rad(90.0)},
	# dining south wall
	{"from": Vector3(ROOM * 3.4, 1.6, ROOM * 2.0 - 0.02), "to": Vector3(ROOM * 4.6, 1.6, ROOM * 2.0 - 0.02), "rot_y": 0.0},
	# entry west wall
	{"from": Vector3(ROOM * 1.1, 1.6, 0.1), "to": Vector3(ROOM * 1.1, 1.6, 0.9), "rot_y": deg_to_rad(90.0)},
	# bedroom upstairs west wall
	{"from": Vector3(ROOM * 1.05, 3.2 + 1.6, 0.1), "to": Vector3(ROOM * 1.05, 3.2 + 1.6, 0.9), "rot_y": deg_to_rad(90.0)},
	# grandma north wall
	{"from": Vector3(ROOM * 3.3, 3.2 + 1.6, 0.05), "to": Vector3(ROOM * 4.7, 3.2 + 1.6, 0.05), "rot_y": 0.0},
]

# Light anchors for the bulb-flicker. These are positions where the
# flicker effect is purely visual (we add a small unlit quad to fake the
# bulb's emission dipping, not touching any real Light3D).
const BULB_ANCHORS: Array = [
	Vector3(ROOM * 2, 2.7, 0.5),       # entry
	Vector3(ROOM * 4, 2.7, 0.5),       # dining
	Vector3(ROOM * 4, 2.7, ROOM * 1.5),# kitchen
	Vector3(ROOM * 2, 2.7, ROOM * 1.5),# living
	Vector3(ROOM * 1.6, 6.0 + 0.9, ROOM * 0.5),  # attic bulb
]

# Room constant. Must match the value in house_builder.gd:4.
const ROOM: float = 4.0

# Per-disturbance fired flags.
var _used_tv_flicker: bool = false
var _used_shadow_under_door: bool = false
var _used_picture_offcenter: bool = false
var _used_door_crack: bool = false
var _used_window_face: bool = false
var _used_floorboard_dust: bool = false
var _used_bulb_flicker: bool = false
var _used_wall_shadow: bool = false

# Scheduler state.
var _tick_acc: float = 0.0
var _gap_acc: float = MIN_GAP_S  # start "ready" once threshold met
var _all_fired: bool = false

# Cached node refs (populated in _ready / deferred).
var _tv_overlay: Node = null
var _house_root: Node3D = null

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	# Defer one frame so the House scene has built its children (TV, photos,
	# etc.) before we look them up.
	call_deferred("_initialize")

func _initialize() -> void:
	_house_root = get_tree().current_scene as Node3D
	# Try to find the TV static overlay attached by house_builder.
	if _house_root != null:
		_tv_overlay = _house_root.find_child("TVStaticOverlay", true, false)
		if _tv_overlay == null:
			# Fallback: walk the tree and find any MeshInstance3D with the
			# name pattern (we keep this loose so v1 still works even if the
			# overlay script doesn't create a child mesh in headless mode).
			for n in _house_root.find_children("*StaticOverlay*", "Node3D", true, false):
				_tv_overlay = n
				break

func _process(delta: float) -> void:
	if _all_fired:
		return
	if Night and Night.survived:
		_all_fired = true  # freeze; no more disturbances post-survival
		return
	# Tension gate.
	if Tension == null:
		return
	var t: float = Tension.get_tension()
	if t < MIN_TENSION_THRESHOLD:
		return
	# Gap between fires.
	_gap_acc += delta
	if _gap_acc < MIN_GAP_S:
		return
	# Tick-based scheduling.
	_tick_acc += delta
	if _tick_acc < TICK_S:
		return
	_tick_acc = 0.0
	# Probability: scales with tension above the threshold.
	var above: float = (t - MIN_TENSION_THRESHOLD) / (1.0 - MIN_TENSION_THRESHOLD)
	var p: float = BASE_PROB_PER_TICK * (1.0 + TENSION_FACTOR * above)
	if randf() >= p:
		return
	# Try each unused disturbance in a random order; the first that
	# succeeds fires this tick.
	var order: Array[int] = [0, 1, 2, 3, 4, 5, 6, 7]
	order.shuffle()
	for idx in order:
		if _try_fire(idx):
			_gap_acc = 0.0
			return

# Returns true if it actually fired (i.e. the disturbance was unused and
# the world had the right kind of anchor to attach to).
func _try_fire(idx: int) -> bool:
	match idx:
		0: return _fire_tv_flicker()
		1: return _fire_shadow_under_door()
		2: return _fire_picture_offcenter()
		3: return _fire_door_crack()
		4: return _fire_window_face()
		5: return _fire_floorboard_dust()
		6: return _fire_bulb_flicker()
		7: return _fire_wall_shadow()
	return false

# === 1. TV FLICKERS BRIEFLY =================================================
# The TVStaticOverlay is a node that the tv_static_overlay.gd script
# drives every frame. We can't safely poke its internals, so instead we
# just toggle its visible flag off then back on over ~120ms. The player
# perceives a brief black flash on the screen.
func _fire_tv_flicker() -> bool:
	if _used_tv_flicker:
		return false
	_used_tv_flicker = true
	if _tv_overlay == null:
		# No TV static overlay found — degrade to a no-op (we still count
		# this as "fired" so the player never sees the same event re-roll).
		print("[Disturbances] TV flicker: no overlay, skipped visual")
		return true
	var overlay := _tv_overlay
	var tw := create_tween()
	tw.tween_callback(func(): overlay.visible = false)
	tw.tween_interval(0.06)
	tw.tween_callback(func(): overlay.visible = true)
	tw.tween_interval(0.04)
	tw.tween_callback(func(): overlay.visible = false)
	tw.tween_interval(0.08)
	tw.tween_callback(func(): overlay.visible = true)
	print("[Disturbances] 1. TV flickers briefly")
	return true

# === 2. SHADOW PASSES UNDER A DOOR ==========================================
# A thin dark unlit quad slides left-to-right across the door threshold.
# Lifetime ~1.6s. Anchored at one of the DOOR_ANCHORS.
func _fire_shadow_under_door() -> bool:
	if _used_shadow_under_door:
		return false
	_used_shadow_under_door = true
	if DOOR_ANCHORS.is_empty():
		return false
	var pick: Dictionary = DOOR_ANCHORS[randi() % DOOR_ANCHORS.size()]
	var pos: Vector3 = pick["pos"]
	var size: Vector2 = pick["size"]
	var rot_y: float = pick["rot_y"]
	var mi := MeshInstance3D.new()
	var q := QuadMesh.new()
	q.size = Vector2(size.x, size.y)
	mi.mesh = q
	mi.rotation.y = rot_y
	# The sweep travels along the door's own width, so it must follow rot_y.
	# Sliding on world X dragged the quad through the wall on the two 90° doors
	# (dining->kitchen and the bathroom, whose thresholds run along Z).
	var slide := Vector3(size.x * 0.6, 0.0, 0.0).rotated(Vector3.UP, rot_y)
	mi.position = pos - slide
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.02, 0.02, 0.04, 0.85)
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.no_depth_test = true
	mi.material_override = mat
	add_child(mi)
	var end_pos: Vector3 = pos + slide
	var tw := create_tween()
	tw.tween_property(mi, "position", end_pos, 1.6).set_trans(Tween.TRANS_SINE)
	tw.tween_callback(mi.queue_free)
	print("[Disturbances] 2. Shadow passes under a door")
	return true

# === 3. PICTURE IS SLIGHTLY OFF-CENTER ======================================
# A wall photo body tilts ~2deg and stays off for 6s before returning.
# We discover candidates via group "story_photos" (preferred) then "photo".
func _fire_picture_offcenter() -> bool:
	if _used_picture_offcenter:
		return false
	if _house_root == null:
		return false
	var candidates: Array[Node3D] = []
	for g in ["story_photos", "photo"]:
		for n in get_tree().get_nodes_in_group(g):
			if n is Node3D and not candidates.has(n):
				candidates.append(n)
	if candidates.is_empty():
		return false
	_used_picture_offcenter = true
	var pick: Node3D = candidates[randi() % candidates.size()]
	var start_rot_z: float = pick.rotation.z
	var start_pos: Vector3 = pick.position
	var tw := create_tween()
	# Nudge position off-center by ~2cm and tilt ~2deg.
	tw.tween_property(pick, "position", start_pos + Vector3(0.02, 0.0, 0.0), 0.6)\
		.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	tw.parallel().tween_property(pick, "rotation:z", start_rot_z + deg_to_rad(2.0), 0.6)\
		.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	tw.tween_interval(5.0)
	tw.tween_property(pick, "position", start_pos, 1.2)\
		.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	tw.parallel().tween_property(pick, "rotation:z", start_rot_z, 1.2)\
		.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	print("[Disturbances] 3. Picture is slightly off-center")
	return true

# === 4. A DOOR CRACKS OPEN BY 1 INCH ========================================
# Rotates a door body (any StaticBody3D in the "door" group) by ~0.05 rad
# (~3deg) for 4s, then returns. Looks like the door is being pushed from
# the other side.
func _fire_door_crack() -> bool:
	if _used_door_crack:
		return false
	var doors := get_tree().get_nodes_in_group("door")
	if doors.is_empty():
		return false
	var pick: Node3D = doors[randi() % doors.size()] as Node3D
	if pick == null:
		return false
	_used_door_crack = true
	var start_rot_y: float = pick.rotation.y
	var tw := create_tween()
	tw.tween_property(pick, "rotation:y", start_rot_y + deg_to_rad(3.0), 0.8)\
		.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	tw.tween_interval(3.0)
	tw.tween_property(pick, "rotation:y", start_rot_y, 0.6)\
		.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
	print("[Disturbances] 4. Door cracks open by 1 inch")
	return true

# === 5. WINDOW REFLECTION SHOWS A FACE ======================================
# A pale oval face quad appears in front of one of the windows for 0.2s
# and then disappears. No real reflection — just a brief overlay.
func _fire_window_face() -> bool:
	if _used_window_face:
		return false
	if WINDOW_ANCHORS.is_empty():
		return false
	_used_window_face = true
	var pos: Vector3 = WINDOW_ANCHORS[randi() % WINDOW_ANCHORS.size()]
	var mi := MeshInstance3D.new()
	var q := QuadMesh.new()
	q.size = Vector2(0.18, 0.28)
	mi.mesh = q
	mi.position = pos + Vector3(0.0, 0.05, 0.04)  # 4cm in front of glass
	# Face the window plane. The backdrops at y=1.6 are on the north or
	# south wall; for bathroom the backdrop faces +X. We choose a fixed
	# rotation that roughly faces the room interior.
	mi.rotation.y = 0.0
	var mat := StandardMaterial3D.new()
	# Pale skin tone with faint dark "eye" hint: a single quad won't draw
	# eyes, but the player still reads the pale oval as a face.
	mat.albedo_color = Color(0.85, 0.80, 0.72, 0.85)
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.no_depth_test = true
	mi.material_override = mat
	add_child(mi)
	# Flicker on for 0.2s.
	var tw := create_tween()
	tw.tween_interval(0.2)
	tw.tween_callback(mi.queue_free)
	print("[Disturbances] 5. Window reflection shows a face (0.2s)")
	return true

# === 6. FLOORBOARD CREAK — VISIBLE DUST =====================================
# Three small dust quads fall from ~2m down to the floor at one of the
# floor-anchor positions, simulating dust falling from a creaking board.
func _fire_floorboard_dust() -> bool:
	if _used_floorboard_dust:
		return false
	_used_floorboard_dust = true
	# Pick a random spot in the upstairs or ground floor.
	var spots: Array[Vector3] = [
		Vector3(ROOM * 1.5, 0.02, ROOM * 0.5),     # entry
		Vector3(ROOM * 4, 0.02, ROOM * 0.5),       # dining
		Vector3(ROOM * 2, 0.02, ROOM * 1.5),       # living
		Vector3(ROOM * 1.5, 3.2 + 0.02, ROOM * 0.5),  # bedroom
		Vector3(ROOM * 4, 3.2 + 0.02, ROOM * 0.5),    # grandma
	]
	var pos: Vector3 = spots[randi() % spots.size()]
	var tw := create_tween()
	for i in 3:
		var d := MeshInstance3D.new()
		var q := QuadMesh.new()
		q.size = Vector2(0.04, 0.04)
		d.mesh = q
		d.position = pos + Vector3(randf_range(-0.15, 0.15), 2.0 + i * 0.1, 0.0)
		var mat := StandardMaterial3D.new()
		mat.albedo_color = Color(0.8, 0.75, 0.65, 0.7)
		mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		d.material_override = mat
		add_child(d)
		var end_y: float = pos.y + 0.02
		var tw_i := create_tween()
		tw_i.tween_property(d, "position:y", end_y, 0.9).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		tw_i.parallel().tween_property(d, "position:x", d.position.x + randf_range(-0.2, 0.2), 0.9)\
			.set_trans(Tween.TRANS_LINEAR)
		tw_i.tween_callback(d.queue_free)
	print("[Disturbances] 6. Floorboard creak — dust falls")
	return true

# === 7. LIGHT BULB FLICKERS ONCE ===========================================
# A small unlit "bulb glow" quad near a BULB_ANCHOR position flashes off
# for ~120ms then back on. Looks like a brief power blip.
func _fire_bulb_flicker() -> bool:
	if _used_bulb_flicker:
		return false
	if BULB_ANCHORS.is_empty():
		return false
	_used_bulb_flicker = true
	var pos: Vector3 = BULB_ANCHORS[randi() % BULB_ANCHORS.size()]
	var bulb := MeshInstance3D.new()
	var s := SphereMesh.new()
	s.radius = 0.07
	s.height = 0.14
	bulb.mesh = s
	bulb.position = pos
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(1.0, 0.92, 0.70, 0.9)
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.emission_enabled = true
	mat.emission = Color(1.0, 0.92, 0.70)
	mat.emission_energy_multiplier = 1.4
	bulb.material_override = mat
	add_child(bulb)
	var tw := create_tween()
	# Briefly drop emission + alpha to suggest flicker.
	tw.tween_property(mat, "emission_energy_multiplier", 0.05, 0.05)
	tw.tween_property(mat, "albedo_color:a", 0.25, 0.05)
	tw.tween_interval(0.08)
	tw.tween_property(mat, "emission_energy_multiplier", 1.4, 0.10)
	tw.tween_property(mat, "albedo_color:a", 0.9, 0.10)
	# We don't free the bulb — it stays as part of the house.
	print("[Disturbances] 7. Light bulb flickers once")
	return true

# === 8. SHADOW ON THE WALL MOVES ===========================================
# A dark elongated quad slides along one of the WALL_STRETCHES, parallel
# to the wall, like a shadow crossing the surface. Lifetime ~2.5s.
func _fire_wall_shadow() -> bool:
	if _used_wall_shadow:
		return false
	if WALL_STRETCHES.is_empty():
		return false
	_used_wall_shadow = true
	var pick: Dictionary = WALL_STRETCHES[randi() % WALL_STRETCHES.size()]
	var from: Vector3 = pick["from"]
	var to: Vector3 = pick["to"]
	var rot_y: float = pick["rot_y"]
	var mi := MeshInstance3D.new()
	var q := QuadMesh.new()
	q.size = Vector2(0.6, 0.4)
	mi.mesh = q
	mi.position = from
	mi.rotation.y = rot_y
	# Push the quad 2cm off the wall so it doesn't z-fight.
	mi.position += Vector3(0.0, 0.0, 0.02) if abs(rot_y) < 0.01 else Vector3(0.02, 0.0, 0.0)
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.02, 0.02, 0.04, 0.6)
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.no_depth_test = true
	mi.material_override = mat
	add_child(mi)
	var tw := create_tween()
	tw.tween_property(mi, "position", to, 2.5).set_trans(Tween.TRANS_SINE)
	tw.tween_callback(mi.queue_free)
	print("[Disturbances] 8. Shadow on the wall moves")
	return true
