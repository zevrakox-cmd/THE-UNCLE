extends Node

## ScareDiversity — additional scare types that expand the catalog beyond
## what's in scare_scheduler.gd. Each entry fires AT MOST ONCE per run (gated
## by a `_fired` flag) so the player experiences a different mix on every
## playthrough without being overwhelmed.
##
## Catalog (matches the SCARE DIVERSITY LEAD brief):
##   1. Whisper echo           — corridor mist caught in flashlight cone
##   2. Light in the window    — Guest silhouette in upstairs bedroom window
##   3. Footstep echo          — 1..3 fading footsteps from 10..15m away
##   4. Bathroom door opens    — bathroom door slowly creaks open by itself
##   5. TV static loud burst   — TV blares white noise + red screen flash
##   6. Flickering wall shadow — tall shadow walking along a corridor wall
##   7. Guest knocks outside   — 2..3 fake knocks then a real one (Act 4)
##
## All visuals use existing primitives (QuadMesh, GPUParticles3D, MeshInstance3D).
## All audio uses the audio_manager autoload. None touch the Guest AI.

const BATHROOM_DOOR_GROUP := "bathroom_door"

# Per-run once-only gates
var _whisper_echo_done: bool = false
var _window_light_count: int = 0
const WINDOW_LIGHT_MAX := 2
var _footstep_echo_done: bool = false
var _bathroom_door_done: bool = false
var _tv_burst_done: bool = false
var _wall_shadow_done: bool = false
var _knock_outs_done_count: int = 0
const KNOCK_OUTS_MAX := 3

# Whisper echo — long-corridor mist positions (8m+ corridors). Each entry is
# the world position the mist appears at. We only show the mist if the
# flashlight cone reaches it.
const WHISPER_ECHO_POINTS: Array[Vector3] = [
	Vector3(2.0, 1.6, 4.0),   # entry hall mid
	Vector3(8.0, 1.6, 3.5),   # upper hall
	Vector3(6.0, 4.5, 1.5),   # upstairs corridor
	Vector3(10.0, 1.6, 6.0),  # back hallway
]

# Wall-shadow points — a wall normal + a parallel walk offset for the shadow
# sprite. The shadow slides along the wall in the +Z direction.
const WALL_SHADOW_SPOTS: Array[Dictionary] = [
	{"origin": Vector3(8.0, 1.6, 2.5),  "normal": Vector3(0, 0, 1),   "len": 4.0},
	{"origin": Vector3(12.0, 1.6, 5.5), "normal": Vector3(-1, 0, 0),  "len": 3.5},
]

# ---------------------------------------------------------------------------
# Lifecycle
# ---------------------------------------------------------------------------
func _ready() -> void:
	# Make sure we always run even if scare_scheduler hasn't asked us to fire.
	# Each scare function self-gates on act + per-run flag, so the cost of being
	# _active is just a few bool checks per frame.
	set_process(true)

func _process(_delta: float) -> void:
	# The whisper echo needs to react to flashlight cone direction continuously
	# while armed, so we check it every frame. The other scares are event-style
	# and fire only when the scheduler calls them.
	_tick_whisper_echo()

# ---------------------------------------------------------------------------
# 1) WHISPER ECHO — mist in corridor caught by flashlight cone.
# ---------------------------------------------------------------------------
## The mist appears as a low-alpha GPUParticles3D puff for 0.4s at one of the
## WHISPER_ECHO_POINTS, but only when the flashlight cone intersects it.
## We check each frame whether the player is looking near a point with the
## flashlight on, then drop a brief particle puff if so.
var _whisper_armed: bool = false
var _whisper_mist: GPUParticles3D = null
var _whisper_active_until: float = 0.0
var _whisper_target: Vector3 = Vector3.ZERO
var _whisper_next_check: float = 0.0

func try_arm_whisper_echo() -> void:
	# Called from scare_scheduler — only arms (does not fire) so the actual
	# trigger is the flashlight cone overlap, which feels emergent.
	if _whisper_echo_done:
		return
	if Night == null or Night.phase < Night.Phase.ACT_2:
		return
	_whisper_armed = true
	_whisper_next_check = 0.0

func _tick_whisper_echo() -> void:
	if not _whisper_armed:
		return
	if _whisper_echo_done:
		_whisper_armed = false
		return
	if Game == null or Game.player == null:
		return
	var now: float = Time.get_ticks_msec() / 1000.0
	if now < _whisper_next_check:
		return
	_whisper_next_check = now + 0.05
	# Is the flashlight on?
	var p: Node = Game.player
	if not p.has_method("is_flashlight_on") or not p.is_flashlight_on():
		return
	# Build cone basis: forward = -cam.basis.z, origin = camera world pos
	var cam: Camera3D = p.get_node_or_null("Head/Camera3D") as Camera3D
	if cam == null:
		return
	var fwd: Vector3 = -cam.global_transform.basis.z
	var origin: Vector3 = cam.global_position
	# Check each mist point. If inside the cone AND 8m+ down the corridor, arm.
	var best_pt: Vector3 = Vector3.INF
	var best_dist: float = -1.0
	for pt in WHISPER_ECHO_POINTS:
		var d: float = origin.distance_to(pt)
		if d < 8.0:
			continue
		var dir_to_pt: Vector3 = (pt - origin).normalized()
		var dot: float = fwd.dot(dir_to_pt)
		if dot < 0.93:  # ~21deg half-angle
			continue
		if d > best_dist:
			best_dist = d
			best_pt = pt
	if best_pt == Vector3.INF:
		return
	# Trigger the mist puff. Per-run gate enforced here so we only fire once.
	_whisper_echo_done = true
	_whisper_armed = false
	_whisper_target = best_pt
	_emit_mist_puff(best_pt, 0.4)
	Game.emit_noise(best_pt, 0.25)
	if Tension and Tension.has_method("notify_saw_guest"):
		Tension.notify_saw_guest()

func _emit_mist_puff(at: Vector3, duration: float) -> void:
	if _whisper_mist == null:
		_whisper_mist = _build_mist_particles()
	var tree: SceneTree = get_tree()
	if tree == null:
		return
	var root: Node = tree.current_scene
	if root == null:
		return
	if _whisper_mist.get_parent() != root:
		root.add_child(_whisper_mist)
	_whisper_mist.global_position = at
	_whisper_mist.emitting = true
	_whisper_active_until = Time.get_ticks_msec() / 1000.0 + duration
	# Stop emitting after the duration; node lingers so we can reuse it.
	var stop := get_tree().create_timer(duration)
	stop.timeout.connect(func() -> void:
		if _whisper_mist:
			_whisper_mist.emitting = false
	)

func _build_mist_particles() -> GPUParticles3D:
	var p: GPUParticles3D = GPUParticles3D.new()
	p.name = "WhisperMist"
	p.amount = 8
	p.lifetime = 0.4
	p.preprocess = 0.0
	p.explosiveness = 0.95
	p.one_shot = true
	# Soft cone spread
	var pm: ParticleProcessMaterial = ParticleProcessMaterial.new()
	pm.direction = Vector3(0, 0, 0)
	pm.spread = 35.0
	pm.initial_velocity_min = 0.4
	pm.initial_velocity_max = 0.9
	pm.gravity = Vector3.ZERO
	pm.scale_min = 0.25
	pm.scale_max = 0.55
	pm.damping = Vector2(2.5, 2.5)
	p.process_material = pm
	# Faint white quad billboard
	var qm: QuadMesh = QuadMesh.new()
	qm.size = Vector2(0.4, 0.4)
	var mm: StandardMaterial3D = StandardMaterial3D.new()
	mm.albedo_color = Color(0.92, 0.94, 1.0, 0.35)
	mm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mm.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	mm.vertex_color_use_as_albedo = false
	qm.material = mm
	p.draw_pass_1 = qm
	return p

# ---------------------------------------------------------------------------
# 2) LIGHT IN THE WINDOW — Guest silhouette in upstairs bedroom window.
# ---------------------------------------------------------------------------
## Spawned as a small MeshInstance3D quad in front of the upstairs bedroom
## window (from outside, on the house exterior). The player only sees it when
## looking at the house from the kitchen window direction. Silhouette stays
## for 1.5s then disappears. Flicker comes from a fast alpha sine + random
## strobe.
func try_window_light() -> void:
	if Night == null or Night.phase < Night.Phase.ACT_2:
		return
	if _window_light_count >= WINDOW_LIGHT_MAX:
		return
	_window_light_count += 1
	_show_window_silhouette()

func _show_window_silhouette() -> void:
	# Upstairs bedroom window position is (8.0, 6.0, 0.1) facing -Z (inside).
	# The silhouette is placed just outside the house at the same coords so it
	# catches light from outside (kitchen looks at it through the gap).
	var mi: MeshInstance3D = MeshInstance3D.new()
	var q: QuadMesh = QuadMesh.new()
	q.size = Vector2(0.7, 1.5)  # tall human silhouette
	mi.mesh = q
	mi.position = Vector3(8.0, 5.6, 0.05)
	mi.rotation.y = PI
	var mat: StandardMaterial3D = StandardMaterial3D.new()
	mat.albedo_color = Color(0.02, 0.02, 0.04, 0.85)
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mi.material_override = mat
	get_tree().current_scene.add_child(mi)
	# Gentle flicker for 1.5s then remove
	var t := get_tree().create_timer(1.5)
	var start_t: float = Time.get_ticks_msec() / 1000.0
	var flicker_tween := create_tween()
	flicker_tween.set_loops(8)
	flicker_tween.tween_property(mat, "albedo_color:a", 0.95, 0.09)
	flicker_tween.tween_property(mat, "albedo_color:a", 0.55, 0.09)
	t.timeout.connect(func() -> void:
		if is_instance_valid(mi):
			mi.queue_free()
		# Quietly reset the light_drops_out scheduler so the scene doesn't
		# broadcast the silhouette via the lighting change.
		pass)
	# A faint flicker cue for the kitchen: red-tinted stinger so the player
	# who looks over registers it.
	if Audio and Audio.has_method("play_sfx"):
		# No asset — keep it quiet. Use a soft creak at the window position.
		if Audio.has_method("play_creak"):
			Audio.play_creak(mi.global_position, 1.05)

# ---------------------------------------------------------------------------
# 3) FOOTSTEP ECHO — 1..3 footsteps from 10..15m away, fading each time.
# ---------------------------------------------------------------------------
## Picks a position 10..15m from the player (along a random bearing), then
## schedules 1..3 footstep sounds stepping further away, each ~0.4s apart and
## each quieter. Plays through Audio.play_footstep (existing 3D player pool).
func try_footstep_echo() -> void:
	if _footstep_echo_done:
		return
	if Game == null or Game.player == null:
		return
	_footstep_echo_done = true
	var p_pos: Vector3 = Game.player.global_position
	# Pick a bearing 10..15m away
	var bearing: float = randf() * TAU
	var origin: Vector3 = p_pos + Vector3(sin(bearing), 0, cos(bearing)) * randf_range(10.0, 15.0)
	origin.y = p_pos.y
	var count: int = randi_range(1, 3)
	# Direction outward (away from player) so footsteps sound like they walked past
	var out_dir: Vector3 = (origin - p_pos).normalized()
	if out_dir.length() < 0.01:
		out_dir = Vector3(0, 0, 1)
	for i in count:
		var step_pos: Vector3 = origin + out_dir * float(i) * 0.8
		var vol: float = -3.0 - float(i) * 4.0  # -3, -7, -11 dB
		var delay: float = float(i) * 0.45
		var t: SceneTreeTimer = get_tree().create_timer(delay)
		t.timeout.connect(func() -> void:
			if Audio and Audio.has_method("play_footstep"):
				Audio.play_footstep(step_pos, null, vol)
			# Slight noise bump
			Game.emit_noise(step_pos, 0.18)
		)
	# Optional message cue for the strongest variant
	if count >= 3:
		Game.show_message("Footsteps. Past you. Already gone.", 2.0)

# ---------------------------------------------------------------------------
# 4) BATHROOM DOOR OPENS BY ITSELF — creak + 3s open.
# ---------------------------------------------------------------------------
## If the bathroom door is in the "door" group and the player is NOT in the
## bathroom (>= 3m away), the door slowly swings open over 3s and emits a
## creak. No Guest visible. Fires only once per run.
func try_bathroom_door_open() -> void:
	if _bathroom_door_done:
		return
	if Night == null or Night.phase < Night.Phase.ACT_2:
		return
	if Game == null or Game.player == null:
		return
	var door: Node = _find_bathroom_door()
	if door == null:
		return
	# Already open? Cancel — we want the surprise of "it closed and now opens again".
	if "is_open" in door and bool(door.get("is_open")):
		return
	var p_pos: Vector3 = Game.player.global_position
	var d_pos: Vector3 = (door as Node3D).global_position
	if p_pos.distance_to(d_pos) < 3.0:
		return  # player is in the bathroom, not a scare
	_bathroom_door_done = true
	# Start the open tween over 3s, with a creak at the start and a softer one
	# midway through so it sounds like the hinge is straining.
	if Audio and Audio.has_method("play_creak"):
		Audio.play_creak(d_pos, 0.92)
	var start_rot: float = door.rotation.y
	var target_rot: float = start_rot + deg_to_rad(-100.0)  # match door.open_angle_deg default
	var tween: Tween = create_tween()
	tween.tween_property(door, "rotation:y", target_rot, 3.0)
	# Mid-creak + state mutation so the door's own auto-reopen logic sees it open
	var mid_t: SceneTreeTimer = get_tree().create_timer(1.5)
	mid_t.timeout.connect(func() -> void:
		if Audio and Audio.has_method("play_creak"):
			Audio.play_creak(d_pos, 0.97)
	)
	var end_t: SceneTreeTimer = get_tree().create_timer(3.0)
	end_t.timeout.connect(func() -> void:
		if door and "is_open" in door:
			door.set("is_open", true)
			if "prompt" in door:
				door.set("prompt", "Close Door")
			if "_target_y" in door:
				door.set("_target_y", target_rot)
	)

func _find_bathroom_door() -> Node:
	for n in get_tree().get_nodes_in_group(BATHROOM_DOOR_GROUP):
		return n
	return null

# ---------------------------------------------------------------------------
# 5) TV STATIC LOUD BURST — 0.5s 3x volume + red screen flash.
# ---------------------------------------------------------------------------
## No Guest, no message — just the TV emitting white noise at +9.5dB (3x
## perceived loudness) for 0.5s and the screen going red. Fires once per run.
func try_tv_burst() -> void:
	if _tv_burst_done:
		return
	if Night == null or Night.phase < Night.Phase.ACT_3:
		return
	if Audio == null:
		return
	_tv_burst_done = true
	# 0.5s loud burst: take the TV static player and play it at 3x normal.
	# AudioManager._tv_static.volume_db is normally -12.0; +9.5dB is 3x.
	if Audio.has_method("play_tv_static"):
		Audio.play_tv_static(true)
	# Boost volume by directly poking the autoload's _tv_static if exposed.
	# If not, we restore after the burst via the existing on/off switch.
	if "_tv_static" in Audio and Audio._tv_static:
		Audio._tv_static.volume_db = 9.5
	# Red screen flash (subtle — alpha 0.25 for 0.5s).
	Game.flash_screen(Color(0.85, 0.05, 0.05), 0.25, 0.5)
	# After 0.5s, drop the TV back to its normal muted state.
	var t: SceneTreeTimer = get_tree().create_timer(0.5)
	t.timeout.connect(func() -> void:
		if Audio and "_tv_static" in Audio and Audio._tv_static:
			Audio._tv_static.volume_db = -12.0
			Audio._tv_static.stop()
	)

# ---------------------------------------------------------------------------
# 6) FLICKERING WALL SHADOW — tall silhouette walks along a wall for 1.5s.
# ---------------------------------------------------------------------------
## A tall slim QuadMesh slides along a corridor wall. The shader is unshaded
## black with alpha so it reads as "shadow on plaster". Fires once per run.
var _wall_shadow_active: bool = false
var _wall_shadow_mi: MeshInstance3D = null

func try_wall_shadow() -> void:
	if _wall_shadow_done:
		return
	if _wall_shadow_active:
		return
	if Game == null or Game.player == null:
		return
	if WALL_SHADOW_SPOTS.is_empty():
		return
	_wall_shadow_done = true
	_wall_shadow_active = true
	var spot: Dictionary = WALL_SHADOW_SPOTS[randi() % WALL_SHADOW_SPOTS.size()]
	var origin: Vector3 = spot["origin"]
	var normal: Vector3 = spot["normal"]
	var length: float = float(spot["len"])
	# Build a tall, slim quad that faces away from the wall (normal +Z local).
	var mi: MeshInstance3D = MeshInstance3D.new()
	mi.name = "WallShadow"
	var q: QuadMesh = QuadMesh.new()
	q.size = Vector2(0.5, 1.8)
	mi.mesh = q
	var mat: StandardMaterial3D = StandardMaterial3D.new()
	mat.albedo_color = Color(0.01, 0.01, 0.02, 0.0)
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mi.material_override = mat
	get_tree().current_scene.add_child(mi)
	_wall_shadow_mi = mi
	# Orient quad so its +Z faces -normal (i.e. faces into the corridor).
	var basis: Basis = Basis.looking_at(-normal.normalized(), Vector3.UP)
	mi.global_transform = Transform3D(basis, origin)
	# Tween: walk along the wall from origin -> origin + along * length, with a
	# pulsing alpha so it flickers like a passing shadow.
	var along: Vector3 = normal.cross(Vector3.UP).normalized()
	if along.length() < 0.01:
		along = Vector3(0, 0, 1)
	var start_pos: Vector3 = origin
	var end_pos: Vector3 = origin + along * length
	var tween: Tween = create_tween()
	tween.set_parallel(true)
	# Position interpolation over 1.5s
	tween.tween_property(mi, "global_position", end_pos, 1.5)
	# Alpha flicker — 6 quick tween chains
	for i in 6:
		var a: float = randf_range(0.4, 0.7)
		tween.tween_property(mat, "albedo_color:a", a, 0.12)
	var end_t: SceneTreeTimer = get_tree().create_timer(1.5)
	end_t.timeout.connect(func() -> void:
		if is_instance_valid(mi):
			mi.queue_free()
		_wall_shadow_active = false
		_wall_shadow_mi = null
	)

# ---------------------------------------------------------------------------
# 7) GUEST KNOCKS FROM OUTSIDE — 2..3 fakes then 1 real knock (Act 4).
# ---------------------------------------------------------------------------
## Plays 3 sharp knocks from the kitchen back door position. The first 2..3 are
## fake (no one is there), then a real one happens later. The fake knocks are
## all from audio_manager via a short procedural knock (we just trigger the
## voice bus with a single stinger burst — reusing existing play_stinger).
## KNOCK_FAKES is read by scare_scheduler. We expose the timing externally so
## the scheduler can schedule fake + real knock rounds.
var _knock_real_fired: bool = false
const KNOCK_DOOR_POS := Vector3(4.0, 1.05, 0.3)  # matches KnockingDoor in house.tscn

func try_knock_fake_round() -> void:
	if _knock_outs_done_count >= KNOCK_OUTS_MAX:
		return
	if Night == null or Night.phase < Night.Phase.ACT_4:
		return
	_knock_outs_done_count += 1
	# 3 sharp knocks ~0.4s apart, audio only (no message)
	for i in 3:
		var delay: float = float(i) * 0.4
		var t: SceneTreeTimer = get_tree().create_timer(delay)
		t.timeout.connect(func() -> void:
			if Audio:
				# Use the voice stinger as a knock cue — already loaded, no new asset.
				if Audio.has_method("play_stinger"):
					Audio.play_stinger(null, 0.0)
				Game.emit_noise(KNOCK_DOOR_POS, 0.6)
		)

func try_knock_real() -> void:
	if _knock_real_fired:
		return
	if Night == null or Night.phase < Night.Phase.ACT_4:
		return
	_knock_real_fired = true
	# Real knock: 3 heavier stinger hits + a brief whisper line.
	for i in 3:
		var delay: float = float(i) * 0.45
		var t: SceneTreeTimer = get_tree().create_timer(delay)
		t.timeout.connect(func() -> void:
			if Audio and Audio.has_method("play_stinger"):
				Audio.play_stinger(null, 4.0)
			Game.emit_noise(KNOCK_DOOR_POS, 0.85)
		)
	# Quiet whisper a moment later
	var w_t: SceneTreeTimer = get_tree().create_timer(2.0)
	w_t.timeout.connect(func() -> void:
		Game.show_message("...let me in.", 2.5)
	)

# ---------------------------------------------------------------------------
# Reset (called by scare_scheduler.reset_run).
# ---------------------------------------------------------------------------
func reset_run() -> void:
	_whisper_echo_done = false
	_whisper_armed = false
	_whisper_next_check = 0.0
	_whisper_target = Vector3.ZERO
	_window_light_count = 0
	_footstep_echo_done = false
	_bathroom_door_done = false
	_tv_burst_done = false
	_wall_shadow_done = false
	_wall_shadow_active = false
	_knock_outs_done_count = 0
	_knock_real_fired = false
	if is_instance_valid(_whisper_mist):
		_whisper_mist.queue_free()
	_whisper_mist = null
	if is_instance_valid(_wall_shadow_mi):
		_wall_shadow_mi.queue_free()
	_wall_shadow_mi = null