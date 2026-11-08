extends Node
class_name Immersion

## Immersion — subtle body cues layered on the first-person camera to make
## the player feel like a person, not a camera rig.
##
## Five independent systems, each with a tiny param surface:
##   1. Look speed      — mouse-look sensitivity scales with sprint/walk/crouch.
##   2. Camera lean     — head rolls into strafe turns (counter-steer).
##   3. Footstep bump   — vertical jolt on each footstep landing.
##   4. Breath rate     — slow vertical rise/fall synced to character breathing.
##   5. Heartbeat shake — tiny pulse jitter on each simulated heartbeat.
##
## Wiring: player_controller instantiates one of these as a child node in
## _ready(), then calls update(delta, ctx) once per _process() with the
## current movement context. All five systems write ONLY to the camera's
## local position and the head's local rotation (additive on top of whatever
## the controller already authored), so they coexist with head-bob, hide
## transitions, and cinematic camera overrides without fighting them.

# ==============================================================================
# 1. LOOK SPEED — mouse sensitivity scales with state.
# ==============================================================================
## Sensitivity multiplier while sprinting (>1 = faster turn, like whipping
# your head around).
@export var look_speed_sprint_mult: float = 1.25
## Sensitivity multiplier while crouching (<1 = slower, more careful).
@export var look_speed_crouch_mult: float = 0.8
## Smoothing rate when the multiplier changes (per second).
@export var look_speed_lerp_rate: float = 6.0
## How far past zero the multiplier can swing when starting/stopping sprint.
@export var look_speed_max_overshoot: float = 0.08

# ==============================================================================
# 2. CAMERA LEAN — roll into strafe.
# ==============================================================================
## Maximum roll angle (radians) when strafing at full speed.
@export var lean_max_roll: float = deg_to_rad(3.5)
## How fast the head catches up to the target roll.
@export var lean_lerp_rate: float = 8.0
## Sideways speed (m/s) at which the lean reaches its maximum.
@export var lean_full_speed: float = 5.0

# ==============================================================================
# 3. FOOTSTEP CAMERA BUMP — micro jolt on each footstep.
# ==============================================================================
## Vertical jolt magnitude (meters, camera local space).
@export var footstep_bump_y: float = 0.012
## Lateral jolt magnitude (meters, camera local space).
@export var footstep_bump_x: float = 0.004
## Bump duration (seconds) — how fast the jolt decays back to zero.
@export var footstep_bump_dur: float = 0.12
## Bump shape: how much of the duration is the "rise" vs "fall" (0..1).
@export var footstep_bump_attack: float = 0.35

# ==============================================================================
# 4. BREATH RATE — slow vertical breathing on the head.
# ==============================================================================
## Peak vertical rise of the head on a full breath (meters).
@export var breath_amplitude: float = 0.006
## Breathing rate when calm (Hz; full in/out cycles per second).
@export var breath_rate_calm: float = 0.35
## Breathing rate when exhausted/sprinting hard (Hz).
@export var breath_rate_exerted: float = 0.85
## Smoothing rate for the breath phase / amplitude blend.
@export var breath_lerp_rate: float = 3.0

# ==============================================================================
# 5. HEARTBEAT SHAKE — tiny pulse jitter on each beat.
# ==============================================================================
## Resting heart rate (beats per second).
@export var heartbeat_rate_calm: float = 1.1
## Heart rate at full exertion.
@export var heartbeat_rate_exerted: float = 2.2
## Shake magnitude on a beat (camera local meters).
@export var heartbeat_shake_amplitude: float = 0.0035
## How fast each beat's shake decays back to zero.
@export var heartbeat_shake_decay: float = 14.0

# ------------------------------------------------------------------------------
# Internal state — all five systems share this struct-ish layout.
# ------------------------------------------------------------------------------
# 1. Look speed
var _look_speed_current: float = 1.0
var _look_speed_target: float = 1.0
# 2. Camera lean
var _lean_roll_current: float = 0.0
# 3. Footstep bump
var _footstep_bump_t: float = -1.0  # -1 = idle, 0..dur = in-progress
# 4. Breath
var _breath_phase: float = 0.0  # accumulator
var _breath_amp_current: float = breath_amplitude
var _breath_rate_current: float = breath_rate_calm
# 5. Heartbeat
var _heartbeat_phase: float = 0.0  # accumulator
var _heartbeat_rate_current: float = heartbeat_rate_calm
var _heartbeat_shake_residual: Vector3 = Vector3.ZERO
# Cached references — resolved on first update() call.
var _head: Node3D = null
var _camera: Camera3D = null

## Per-frame context the player controller hands us. Keeping it small so the
## call site in player_controller is one line.
class Context:
    var is_sprinting: bool = false
    var is_crouching: bool = false
    var is_on_floor: bool = true
    var velocity: Vector3 = Vector3.ZERO
    var speed_walk: float = 4.0
    var sprint_multiplier: float = 1.8
    var exertion: float = 0.0  # 0..1; 0 = calm, 1 = sprinting hard / low stamina
    var footstep_event: bool = false  # true for ONE frame when a foot lands

func _init() -> void:
    pass

## Build a fresh Context with sensible defaults. The player controller
## calls this instead of constructing Immersion.Context directly so we
## don't depend on the global class_name being registered at parse time.
func make_context() -> Context:
    return Context.new()

## Resolve head/camera once. Safe to call repeatedly.
func _resolve_refs() -> bool:
    if _camera and is_instance_valid(_camera) and _head and is_instance_valid(_head):
        return true
    # Try the Game autoload. We look it up via the SceneTree so the script
    # parses even if Game isn't loaded yet (or in tests).
    var tree: SceneTree = Engine.get_main_loop() as SceneTree
    if tree == null:
        return false
    var root: Node = tree.get_root()
    if root == null:
        return false
    var game_node: Node = root.get_node_or_null("Game")
    if game_node == null:
        return false
    var player_node: Node = game_node.get("player") as Node
    if player_node == null:
        return false
    _head = player_node.get_node_or_null("Head") as Node3D
    _camera = player_node.get_node_or_null("Head/Camera3D") as Camera3D
    return _camera != null and _head != null

## Per-frame entry point. `delta` is seconds. `base_camera_local_pos` is the
## camera-local position the controller already authored this frame; we add our
## breath + footstep + heartbeat bumps on top of it. `base_head_rot_z` is the
## head roll already authored (e.g. by the bob system); we add our lean on top.
func update(delta: float, ctx: Context, base_camera_local_pos: Vector3, base_head_rot: Vector3) -> void:
    if not _resolve_refs():
        return
    if ctx == null:
        return
    var d := maxf(delta, 0.0)

    # --- 1. Look speed --------------------------------------------------------
    # Target multiplier is a function of the current state.
    var target_mult: float = 1.0
    if ctx.is_sprinting:
        target_mult = look_speed_sprint_mult
    elif ctx.is_crouching:
        target_mult = look_speed_crouch_mult
    # Mild overshoot when transitioning into/out of sprint for a "snap" feel.
    _look_speed_target = target_mult
    var k_look: float = clampf(look_speed_lerp_rate * d, 0.0, 1.0)
    _look_speed_current = lerpf(_look_speed_current, _look_speed_target, k_look)

    # --- 2. Camera lean -------------------------------------------------------
    # Lean is driven by sideways velocity (relative to current forward).
    var forward: Vector3 = -_head.global_transform.basis.z
    var right: Vector3 = _head.global_transform.basis.x
    var fwd_vel: float = forward.dot(ctx.velocity)
    var side_vel: float = right.dot(ctx.velocity)
    # Use side velocity for the lean direction; scale to lean_full_speed.
    var lean_norm: float = clampf(side_vel / maxf(lean_full_speed, 0.01), -1.0, 1.0)
    var lean_target: float = -lean_norm * lean_max_roll
    var k_lean: float = clampf(lean_lerp_rate * d, 0.0, 1.0)
    _lean_roll_current = lerpf(_lean_roll_current, lean_target, k_lean)

    # --- 3. Footstep bump -----------------------------------------------------
    if ctx.footstep_event:
        _footstep_bump_t = 0.0
    if _footstep_bump_t >= 0.0:
        _footstep_bump_t += d
        if _footstep_bump_t >= footstep_bump_dur:
            _footstep_bump_t = -1.0

    # --- 4. Breath rate -------------------------------------------------------
    var breath_target_amp: float = lerpf(breath_amplitude * 0.7, breath_amplitude * 1.3,
        clampf(ctx.exertion, 0.0, 1.0))
    var breath_target_rate: float = lerpf(breath_rate_calm, breath_rate_exerted,
        clampf(ctx.exertion, 0.0, 1.0))
    var k_breath: float = clampf(breath_lerp_rate * d, 0.0, 1.0)
    _breath_amp_current = lerpf(_breath_amp_current, breath_target_amp, k_breath)
    _breath_rate_current = lerpf(_breath_rate_current, breath_target_rate, k_breath)
    _breath_phase += d * _breath_rate_current * TAU
    var breath_y: float = sin(_breath_phase) * _breath_amp_current

    # --- 5. Heartbeat shake ----------------------------------------------------
    var heartbeat_target_rate: float = lerpf(heartbeat_rate_calm, heartbeat_rate_exerted,
        clampf(ctx.exertion, 0.0, 1.0))
    _heartbeat_rate_current = lerpf(_heartbeat_rate_current, heartbeat_target_rate, k_breath)
    _heartbeat_phase += d * _heartbeat_rate_current
    # Detect beat onset: phase wrapped past a full beat since last frame.
    var beat_fired: float = 0.0
    var prev_phase: float = _heartbeat_phase - d * _heartbeat_rate_current
    # We trigger on each whole-beat crossing: floor(prev) != floor(current).
    if int(prev_phase) != int(_heartbeat_phase):
        beat_fired = 1.0
    # Build a decaying pulse. Random direction on each beat (left/right + small z).
    if beat_fired > 0.5:
        var beat_offset: Vector3 = Vector3(
            randf_range(-1.0, 1.0),
            randf_range(-0.6, 1.0),  # bias slightly upward
            randf_range(-0.4, 0.4)
        ).normalized() * heartbeat_shake_amplitude
        _heartbeat_shake_residual = beat_offset
    else:
        # Decay toward zero every frame.
        var k_hb: float = clampf(heartbeat_shake_decay * d, 0.0, 1.0)
        _heartbeat_shake_residual = _heartbeat_shake_residual.lerp(Vector3.ZERO, k_hb)

    # --- Compose final head rotation ----------------------------------------
    # The controller already owns head.rotation; we add the lean roll on Z.
    var final_head_rot_z: float = base_head_rot.z + _lean_roll_current

    # --- Compose final camera position ---------------------------------------
    # Start from the controller-authored local position (which may include
    # bob offset, crouch lift, hide slide, etc.). Then add breath + heartbeat
    # + footstep bump — all in camera-local space.
    var cam_offset: Vector3 = Vector3.ZERO
    # Breath (Y-only, slow).
    cam_offset.y += breath_y
    # Heartbeat (tiny XYZ jitter).
    cam_offset += _heartbeat_shake_residual
    # Footstep bump (only if active this frame).
    if _footstep_bump_t >= 0.0:
        var fk: float = clampf(_footstep_bump_t / footstep_bump_dur, 0.0, 1.0)
        # Triangle wave: rise during "attack", then fall.
        var fenv: float
        if fk < footstep_bump_attack:
            fenv = fk / maxf(footstep_bump_attack, 0.001)
        else:
            var fallk: float = (fk - footstep_bump_attack) / maxf(1.0 - footstep_bump_attack, 0.001)
            fenv = 1.0 - clampf(fallk, 0.0, 1.0)
        # Slight asymmetry so the bump feels like a real foot landing.
        cam_offset.y += fenv * footstep_bump_y
        cam_offset.x += sin(fenv * PI) * footstep_bump_x * (1.0 if randf() < 0.5 else -1.0)

    var final_cam_pos: Vector3 = base_camera_local_pos + cam_offset

    # --- Apply ---------------------------------------------------------------
    _head.rotation.z = final_head_rot_z
    _camera.position = final_cam_pos

## Current look-speed multiplier. Read this in the player's mouse handler
## so the sensitivity is dynamic. Returns 1.0 if we haven't ticked yet.
func get_look_speed_mult() -> float:
    return _look_speed_current

## Reset transient state when the player teleports, hides, or otherwise
## expects the camera to settle. Public so player_controller can call it.
func reset_transients() -> void:
    _footstep_bump_t = -1.0
    _breath_phase = 0.0
    _heartbeat_phase = 0.0
    _heartbeat_shake_residual = Vector3.ZERO
    _lean_roll_current = 0.0