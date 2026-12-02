extends CharacterBody3D

const I18N = preload("res://scripts/systems/i18n.gd")

const RecordedSFX := preload("res://scripts/audio/recorded_sfx.gd")
signal hands_needed

## PlayerController — first-person character body for THE UNCLE.
##
## Handles movement (walk / sprint / crouch), mouse look, camera height
## transitions, footsteps, flashlight drain, and the interaction raycast
## that finds Interactable nodes under the crosshair. Most of the gameplay
## systems (Game, Audio, Tension, Guest AI) read from this controller
## rather than write to it; only `register_player()` is called from
## outside on _ready.

# ==============================================================================
# MOVEMENT PARAMETERS
# ==============================================================================
@export_group("Movement")
@export var walk_speed: float = 2.8
@export var sprint_multiplier: float = 1.7  # ~4.76 m/s sprint
@export var crouch_multiplier: float = 0.55  # ~1.54 m/s crouch
## Slightly heavier accel/decel so the player feels like a person, not a camera.
@export var acceleration: float = 8.0
@export var deceleration: float = 8.0
## When the input vector opposes the current velocity strongly, bleed off some
# existing speed first — gives the body weight on hard turns.
@export var direction_brake_factor: float = 0.7
@export var direction_brake_threshold: float = -0.3
@export var gravity: float = 12.0
@export var jump_velocity: float = 4.5

# ==============================================================================
# CAMERA & LOOK
# ==============================================================================
@export_group("Camera")
@export var mouse_sensitivity: float = 0.002
@export var standing_head_height: float = 1.6
@export var crouching_head_height: float = 0.8
@export var crouch_transition_speed: float = 3.2  # m/s: ~0.25 s to crouch (0.8 m), ~0.45 s capsule
## Extra downward camera tilt while crouched (radians).
@export var crouch_tilt_x: float = deg_to_rad(-3.0)

# ==============================================================================
# COLLISION CAPSULE
# ==============================================================================
@export_group("Collision")
@export var standing_capsule_height: float = 1.8
@export var crouching_capsule_height: float = 1.0
@export var capsule_radius: float = 0.28

# ==============================================================================
# FOOTSTEPS
# ==============================================================================
@export_group("Audio")
@export var footstep_distance_walk: float = 2.2
@export var footstep_distance_sprint: float = 1.6
@export var footstep_distance_crouch: float = 3.0

@export_group("Flashlight")
@export var flashlight_on: bool = false
## The player has no light until the story hands them the torch (equip_flashlight). Before that F / TORCH do nothing.
var owns_flashlight: bool = false
var _no_torch_hint_at := 0
## Beam tuning history: 2.5 blew out everything → ~0.9 still hot on close
## walls → 0.35 (room-pass era) → ROUND 4: 0.30 — the live capture still
## saturated the pool's core to pure white on the close front door.
@export var flashlight_energy: float = 0.85   # 16 Nov: the beam pointed backwards all along; re-tuned for a forward beam
var torch_scale: float = 1.0   # story scares dip / cut the torch through this (1 = normal)
@export var flashlight_range: float = 12.0

# ==============================================================================
# FEEL / FEEDBACK
# ==============================================================================
@export_group("Feedback")
## 0..1 — how much camera position jitter when triggering a feedback event.
@export var feedback_shake_amount: float = 0.005
## 0..1 — how much the camera pushes forward when interacting with something.
@export var interact_push_z: float = 0.05
## Duration of the interact push.
@export var interact_push_time: float = 0.15
## Crosshair pulse duration.
@export var crosshair_pulse_time: float = 0.2
@export var crosshair_pulse_peak: float = 1.3
## Pickup freeze duration.
@export var pickup_freeze_time: float = 0.08
## Pickup camera lift on Y (local space).
@export var pickup_lift_y: float = 0.03
## Flashlight click shake duration.
@export var flashlight_shake_time: float = 0.1
## Flashlight model snap (rotation X degrees) then springs back.
@export var flashlight_snap_deg: float = 5.0
## Hiding-spot slide-in duration.
@export var hide_slide_in_time: float = 0.4
## Hiding-spot slide-out duration.
@export var hide_slide_out_time: float = 0.5

# ==============================================================================
# STAMINA / BREATH
# ==============================================================================
@export_group("Stamina")
const SPRINT_SECONDS: float = 7.0
const STAMINA_RECOVERY_DELAY: float = 1.5
@export var stamina_max: float = SPRINT_SECONDS
## Heavy-breathing sound fires after this many seconds of sprinting.
@export var stamina_heavy_breath_at: float = 4.5
## Forced walk-cooldown kicks in after this many seconds of sprinting.
@export var stamina_cooldown_at: float = SPRINT_SECONDS
## Cooldown length when stamina is exhausted.
@export var stamina_cooldown_duration: float = 5.0
## Heavy-breathing repetition interval (seconds).
@export var stamina_breath_interval: float = 2.5
## --- T007-01: pre-exhaustion feedback -----------------------------------------
## Below this fraction of stamina the player gets warning cues + speed ease-off.
@export var stamina_warn_ratio: float = 0.30
## Heartbeat thud cadence at the warning threshold (quickens toward the fast one).
@export var stamina_warn_interval: float = 1.25
@export var stamina_warn_interval_fast: float = 0.62
## Quiet on purpose: heavy breath is -8.0, the Audio default is -10.0.
@export var stamina_warn_volume_db: float = -14.0
@export var stamina_warn_pitch_max: float = 1.15
## Seconds to bleed off the sprint speed bonus instead of dropping it at once.
@export var stamina_cliff_ease_time: float = 0.7

## --- T007-01: interaction probe forgiveness -----------------------------------
## Sphere radius of the wide interaction probe. Small props (tapes, keys) sit on
## tables and were hittable only by dead-center reticle placement in the dark.
@export var interact_probe_radius: float = 0.15
@export var interact_probe_reach: float = 2.5

func is_flashlight_on() -> bool:
	return flashlight_on and not weapon_raised

# FINAL ADDITIONS LEAD — Feature 3: stamina bar accessor.
# The UI bar in game_manager.gd calls this each frame to read the current
# stamina percentage (0..1) so the on-screen stamina bar reflects the
# player_controller's internal _stamina state without poking at internals.
## Seconds of sprint for the chosen difficulty; 0 means unlimited (no bar).
static func stamina_for_difficulty() -> float:
	var d := "normal"
	if typeof(Game) != TYPE_NIL and Game != null:
		d = String(Game.get("selected_difficulty"))
	match d:
		"hard":
			return 8.0
		"nightmare":
			return 5.0
		_:
			return 0.0


func get_stamina_normalized() -> float:
	if stamina_max <= 0.0:
		return 0.0
	return clampf(_stamina / stamina_max, 0.0, 1.0)

# Called by MobileControls to feed virtual joystick input
func _set_mobile_input(dir: Vector2) -> void:
	_mobile_input = dir

## Mouse, touch and gyro share pitch ownership and cinematic/UI limits.
func apply_look_delta(relative: Vector2, sensitivity: float) -> void:
	if cine_lock or get_tree().paused or (Game != null and Game.is_ui_open()): return
	var look_mult := float(immersion.call("get_look_speed_mult")) if immersion != null and immersion.has_method("get_look_speed_mult") else 1.0
	var invert_y := 1.0 if A11y.invert_y_axis else -1.0
	rotate_y(-relative.x*sensitivity*look_mult)
	if seated:
		rotation.y = _seated_yaw+clampf(wrapf(rotation.y-_seated_yaw,-PI,PI),-SEATED_YAW_LIMIT,SEATED_YAW_LIMIT)
	var pitch_min := deg_to_rad(-35.0) if seated else deg_to_rad(-85.0)   # seated at a table: no looking down through the table top (16 Nov)
	_pitch = clampf(_pitch+relative.y*sensitivity*look_mult*invert_y,pitch_min,deg_to_rad(85))
	head.rotation = Vector3(clampf(_pitch+_crouch_tilt_current,deg_to_rad(-88),deg_to_rad(88)),0,0)
	_look_delta += relative

func _get_input_dir() -> Vector2:
	# Keyboard/gamepad input
	var input_dir: Vector2 = Input.get_vector("ui_left", "ui_right", "ui_up", "ui_down")
	# Mobile joystick overrides if active
	if _mobile_input.length() > 0.01:
		input_dir = _mobile_input
	if input_dir.length() < 0.15:
		input_dir = Vector2.ZERO
	return input_dir

# Internal Nodes
@onready var head: Node3D = $Head
@onready var camera: Camera3D = $Head/Camera3D
@onready var collision_shape: CollisionShape3D = $Collision
@onready var arms: Node3D = null
@onready var flashlight_model: Node3D = null

# State variables
var is_crouching: bool = false
var is_sprinting: bool = false
var step_cycle_distance: float = 0.0
var flashlight: SpotLight3D
var _spill: SpotLight3D = null    # the soft outer spill of the torch beam; follows the main beam's energy every frame
var interact_ray: RayCast3D
var interact_probe: ShapeCast3D
var _mobile_input: Vector2 = Vector2.ZERO
var _pitch: float = 0.0

# --- C.4 stealth ------------------------------------------------------------
## True while concealed in a hiding spot (story closet). The Guest cannot see a hidden player.
var hidden_in_spot: bool = false
const STEALTH_CROUCH_MULT: float = 0.55        # crouch walking: seen from 55 % of the normal distance
const STEALTH_CROUCH_STILL_MULT: float = 0.35  # crouched and still
const STEALTH_SPRINT_MULT: float = 1.25
const CROUCH_EYE_SIGHT_Y: float = 0.75         # height the Guest's sight ray aims at while crouched

## 0..1.25 multiplier on how far away the Guest can notice the player (0 = invisible).
func get_stealth_visibility() -> float:
	if hidden_in_spot:
		return 0.0
	if is_crouching:
		var moving := Vector2(velocity.x, velocity.z).length() > 0.2
		return STEALTH_CROUCH_MULT if moving else STEALTH_CROUCH_STILL_MULT
	if is_sprinting:
		return STEALTH_SPRINT_MULT
	return 1.0

## World height the Guest's sight ray aims at (lower while crouched so low cover can hide the player).
func get_sight_height() -> float:
	return CROUCH_EYE_SIGHT_Y if is_crouching else 1.2

## True when there is room above to stand up (a crouched player under a low ceiling must stay crouched).
func has_standing_headroom() -> bool:
	var space := get_world_3d().direct_space_state
	var q := PhysicsShapeQueryParameters3D.new()
	var cap := CapsuleShape3D.new()
	cap.radius = 0.28
	cap.height = standing_capsule_height
	q.shape = cap
	q.collision_mask = 1
	q.exclude = [get_rid()]
	q.transform = Transform3D(Basis.IDENTITY, global_position + Vector3(0, standing_capsule_height * 0.5 + 0.04, 0))
	return space.intersect_shape(q, 1).is_empty()

# --- Seated mode (dinner scene) ---------------------------------------------
# While seated the body is frozen, head height is owned by the seat (so the
# per-frame head positioning below cannot overwrite it), and look yaw is
# clamped to a cone around the seat facing.
var seated: bool = false
var seated_head_y: float = 1.2
var _seated_yaw: float = 0.0
const SEATED_YAW_LIMIT: float = deg_to_rad(65.0)

## Sit the player: freeze movement, lock yaw cone around current facing.
func set_seated(value: bool, eye_local_y: float = 1.2) -> void:
	seated = value
	seated_head_y = eye_local_y
	if value:
		_seated_yaw = rotation.y
		velocity = Vector3.ZERO
		is_crouching = false
		is_sprinting = false

# --- Cinematic camera control (conversations, window look, bed) ---------------
# cine_follow(fn, fov): the camera smoothly turns to the point returned by fn each frame (with a faint handheld drift) and
# zooms to `fov`; movement and mouse-look are locked. cine_release(): control returns at once and the FOV eases back.
var cine_lock: bool = false
var _vm_run_k := 0.0
var _cine_fn: Callable = Callable()
var _cine_fov: float = 0.0
var _cine_fov_base: float = 0.0
var _cine_releasing: bool = false
var _cine_rate: float = 3.2
var _cine_t: float = 0.0


func cine_follow(fn: Callable, fov_deg: float = 55.0, rate: float = 3.2) -> void:
	if camera == null:
		return
	if _cine_fov_base <= 0.0 or not _cine_releasing and not cine_lock:
		_cine_fov_base = camera.fov
	_cine_fn = fn
	_cine_fov = fov_deg
	_cine_rate = rate
	_cine_releasing = false
	cine_lock = true
	velocity = Vector3.ZERO


func cine_release() -> void:
	if not cine_lock:
		return
	_cine_fn = Callable()
	_cine_fov = _cine_fov_base
	_cine_releasing = true
	cine_lock = false
	_pitch = head.rotation.x


func _cine_update(delta: float) -> void:
	if camera == null or head == null:
		return
	if cine_lock and _cine_fn.is_valid():
		_cine_t += delta
		var tgt: Vector3 = _cine_fn.call()
		var d: Vector3 = tgt - head.global_position
		var flat := Vector2(d.x, d.z).length()
		if flat > 0.05:
			var yaw: float = atan2(-d.x, -d.z) + sin(_cine_t * 0.37) * deg_to_rad(0.5)
			var pitch: float = atan2(d.y, flat) + sin(_cine_t * 0.53 + 1.0) * deg_to_rad(0.35)
			var k: float = 1.0 - exp(-_cine_rate * delta)
			rotation.y += wrapf(yaw - rotation.y, -PI, PI) * k
			head.rotation.x = lerpf(head.rotation.x, clampf(pitch, deg_to_rad(-60.0), deg_to_rad(60.0)), k)
			_pitch = head.rotation.x
		camera.fov = lerpf(camera.fov, _cine_fov, 1.0 - exp(-2.2 * delta))
	elif _cine_releasing:
		camera.fov = lerpf(camera.fov, _cine_fov_base, 1.0 - exp(-3.0 * delta))
		if absf(camera.fov - _cine_fov_base) < 0.08:
			camera.fov = _cine_fov_base
			_cine_releasing = false


# --- Animation: head bob, arms sway, flashlight flicker --------------------
# Base head Y is written by the crouch system; we add bob on top in _process.
var _head_base_y: float = 0.0
var _bob_time: float = 0.0
var _last_step_i: int = 0
var _bob_pref_t := 0.0
var _bob_pref := true

const ExtraPrefs := preload("res://scripts/ui/mobile/extra_prefs.gd")

## Settings > Display > Head-bob (stored by scripts/ui/mobile/extra_prefs.gd); re-read once a second.
func _head_bob_on() -> bool:
	var now := Time.get_ticks_msec() / 1000.0
	if now - _bob_pref_t > 1.0:
		_bob_pref_t = now
		_bob_pref = bool(ExtraPrefs.get_bool("head_bob_enabled"))
	return _bob_pref
# Mouse-look velocity for arms sway (decayed each frame).
var _look_delta: Vector2 = Vector2.ZERO
# Base positions captured at setup for the visible arms + flashlight model.
var _arms_base_pos: Vector3 = Vector3.ZERO
var _arms_tilted := false
var _arms_design_pos: Vector3 = Vector3.ZERO


## The arms were framed for 16:9. Wider phones (19.5:9, 20:9) widen the view, so the hand drifted in from the corner and
## floated; narrower screens (4:3 tablets) pushed it off. Move the rig sideways with the aspect so the hand stays in the corner.
func _fit_viewmodel_to_aspect() -> void:
	var vs := get_viewport().get_visible_rect().size
	var aspect := vs.x / maxf(vs.y, 1.0)
	_arms_base_pos = _arms_design_pos + Vector3((aspect - 16.0 / 9.0) * 0.24, 0.0, 0.0)
var _flashlight_model_base_pos: Vector3 = Vector3.ZERO
# Captured base light energy so we can flicker around it.
var _flashlight_base_energy: float = 0.0
var _torch_lens_local := Vector3.ZERO
var _torch_lens_ready := false

# --- Viewmodel (arms + flashlight) animation wiring -------------------------
# Kit clip names in arms_rig.glb: grab_R, grab_L, relax, rest, guard_idle...
const VM_HOLD_CLIP := "flashlight_hold" # calibrated supplied rig, grip + natural bent elbow
const VM_LOWER_CLIP := "relax"        # flashlight lowered/off
const VM_FREE_HAND_CLIP := "grab_L"   # other-hand reach on "Pick up"
var _arms_anim: AnimationPlayer = null
var weapon_raised := false
var weapon_target: Node3D
var _weapon_grip: SkeletonModifier3D
var _flashlight_model_base_rot: Vector3 = Vector3.ZERO
var _vm_idle_t: float = 0.0
## [P2-10] Spring lag on look: the arms trail mouse turns on a damped spring (k 120, d 18) instead of a plain lerp.
const ARM_SPRING_K := 120.0
const ARM_SPRING_D := 18.0
var _arm_lag := Vector2.ZERO
var _arm_lag_vel := Vector2.ZERO
## [P2-10] Pre-baked flashlight hold (optional, see viewmodel_grip.gd bake_hold). Falls back to sampling when absent.
const BAKED_FLASHLIGHT_HOLD := "res://assets/animations/flashlight_hold.tres"
## Flinch on a scare: the arms jerk up and back toward the face, the torch beam jolts (JumpScareFX.sting calls flinch()).
var _flinch_t: float = 0.0
const FLINCH_TIME := 0.5

func flinch(strength: float = 1.0) -> void:
	_flinch_t = FLINCH_TIME * clampf(strength, 0.2, 1.5)
	_flashlight_snap_timer = 0.05
	_flashlight_shake_timer = maxf(_flashlight_shake_timer, 0.25)

# --- Feedback state ----------------------------------------------------------
# Camera local-space offset (additive) — used for shake / push / hide slides.
var _camera_offset: Vector3 = Vector3.ZERO
# Cumulative shake residual (decayed each frame). X/Y/Z jitter.
var _shake_residual: Vector3 = Vector3.ZERO
# Crosshair (UI) reference — found lazily after the Game UI is built.
var _crosshair: Control = null
var _crosshair_pulse_t: float = -1.0
# Pickup / freeze state
var _freeze_timer: float = 0.0
var _pickup_lift_timer: float = 0.0
# Flashlight click tween trackers (we just animate properties directly).
var _flashlight_shake_timer: float = 0.0
var _flashlight_snap_timer: float = 0.0

# --- Crouch transition state -------------------------------------------------
# We tween a target tilt offset and lerp toward it; on uncrouch we overshoot.
var _crouch_tilt_current: float = 0.0
var _crouch_tilt_target: float = 0.0
var _crouch_overshoot_t: float = -1.0  # when >= 0, plays elastic overshoot

# --- Hiding-spot transition state -------------------------------------------
var _hide_transitioning: bool = false
var _hide_transition_t: float = 0.0
var _hide_transition_dur: float = 0.0
var _hide_transition_out: bool = false  # true = exit, false = enter
var _hide_orig_camera_xform: Transform3D = Transform3D.IDENTITY
var _hide_target_xform: Transform3D = Transform3D.IDENTITY
var _in_hide: bool = false

# --- Accessibility toggles (read from A11y in _ready) ----------------------
# When jump_toggle/flashlight_toggle is true the action flips state on each
# just-pressed instead of being polled every frame. _ready() seeds the state
# so the initial toggle respects the existing player state.
var _accessibility_jump_toggle: bool = false
var _accessibility_flashlight_toggle: bool = true
var _jump_toggled_on: bool = false  # only consulted in toggle mode

# --- Stamina / breath state --------------------------------------------------
var _stamina: float = 0.0
var _sprint_cooldown_timer: float = 0.0
var _heavy_breath_timer: float = 0.0
var _breath_blur_t: float = 0.0
# --- T007-01: pre-exhaustion cue state ---
var _stamina_warn_t: float = 0.0
var _sprint_efficiency: float = 1.0

# --- Immersion (look speed, lean, footstep bump, breath, heartbeat) ---------
# scripts/visual/immersion.gd is the owner of the camera-local offsets for
# body cues. We instantiate it as a child node and call update() once per
# frame from _process(); it composes its offsets on top of whatever the
# controller just authored and writes the final head.rotation.z and
# camera.position.
var immersion: Node = null
# Set to true for ONE frame when a foot lands (read & cleared by _process).
var _footstep_event_pending: bool = false

# --- Held item state (throw / drop) -----------------------------------------
# Inventory in Game is a flat list of ids. We track a single "held" item here
# on the player so throw/drop have something to act on. Picking up a
# throwable_item promotes it to _held_item_id; throwing spawns a thrown
# instance + removes the id; dropping simply re-queues the pickup back into
# the world in front of the player.
@export var throw_force: float = 8.0
@export var throw_upward_bias: float = 2.5
@export var drop_forward_distance: float = 0.8
@export_group("Held Item")
@export var held_item_id: String = ""
## Optional scene path used to re-instantiate the held item when dropped/throw
## end-of-life. Falls back to a generic RigidBody3D-cube if the id is unknown.
@export var held_item_scene: String = ""

## [20 Nov] phones are 20:9: with the vertical field of view fixed, the extra width only added more view and everything
## looked small and far ("the screen ratio is very bad, too small"). On phones the vertical FOV narrows so the horizontal
## view equals 16:9's - the same framing as on a PC screen. Cinematic close-ups lerp from this base (cine_follow).
var _phone_fov_base := -1.0
var _default_fov := 75.0

## Settings: apply A11y.fov_deg now (the FOV slider calls this after changing it).
func apply_fov_setting() -> void:
	_fit_phone_fov()

func _fit_phone_fov() -> void:
	if camera == null:
		return
	if _phone_fov_base < 0.0:
		_phone_fov_base = camera.fov
		_default_fov = camera.fov
	# [20 Nov] the player's FOV setting (A11y.fov_deg, 0 = the game's own) replaces the base; wide phones still fit it
	_phone_fov_base = clampf(float(A11y.fov_deg), 55.0, 100.0) if float(A11y.fov_deg) > 1.0 else _default_fov
	var vp := get_viewport().get_visible_rect().size
	var aspect := vp.x / maxf(vp.y, 1.0)
	var ref := 16.0 / 9.0
	var v := _phone_fov_base
	if aspect > ref:
		v = rad_to_deg(2.0 * atan(tan(deg_to_rad(_phone_fov_base) * 0.5) * ref / aspect))
	if not cine_lock:
		camera.fov = v
	_cine_fov_base = v

func _ready() -> void:
	if bool((load("res://scripts/systems/graphics_settings.gd") as GDScript).call("is_mobile")):
		_fit_phone_fov.call_deferred()
		get_viewport().size_changed.connect(_fit_phone_fov)
	elif float(A11y.fov_deg) > 1.0:
		_fit_phone_fov.call_deferred()   # PC: the FOV setting
	# Capture mouse cursor for first person look
	Input.set_mouse_mode(Input.MOUSE_MODE_CAPTURED)

	# Configure floor step and slope snapping
	floor_snap_length = 0.35
	floor_max_angle = deg_to_rad(48.0)
	floor_constant_speed = true

	# WORLD-SOLIDITY PASS: closed doors + big furniture must stop the player.
	# Interactables marked solid (or door.gd at rest closed) carry the dedicated
	# SOLID_BLOCK_LAYER bit, also used by hunter physics and occlusion rays.
	collision_mask |= Interactable.SOLID_BLOCK_LAYER

	# Initialize head height
	if head:
		head.position.y = standing_head_height
		_head_base_y = standing_head_height

	_stamina = stamina_max
	_setup_viewmodel_arms()
	_setup_body_shadow()
	_setup_flashlight()
	_setup_interact_ray()
	_setup_immersion()
	if typeof(Game) != TYPE_NIL and Game != null and Game.has_method("register_player"):
		Game.register_player(self)

	# Cinematic spawn fade-in (first 1.2s of entering the house)
	if Game != null and "_flash" in Game and Game._flash != null:
		Game._flash.color = Color(0, 0, 0, 1.0)
		var ft := create_tween()
		ft.tween_property(Game._flash, "color:a", 0.0, 1.2).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)

	# Accessibility: read the player's preferred input style (hold vs toggle)
	# for jump + flashlight. The default is HOLD so single-press actions stay
	# snappy; players with motor difficulties can flip to toggle in Settings.
	if typeof(A11y) != TYPE_NIL and A11y != null:
		if "jump_toggle" in A11y:
			_accessibility_jump_toggle = bool(A11y.jump_toggle)
		_accessibility_flashlight_toggle = bool(A11y.flashlight_toggle)
		if A11y.has_signal("settings_changed"):
			A11y.settings_changed.connect(_on_a11y_settings_changed)

	# Find the crosshair (built by Game._build_ui) lazily on first frame.
	call_deferred("_find_crosshair")

func _on_a11y_settings_changed() -> void:
	if typeof(A11y) == TYPE_NIL or A11y == null:
		return
	_accessibility_jump_toggle = bool(A11y.jump_toggle)
	_accessibility_flashlight_toggle = bool(A11y.flashlight_toggle)

func _find_crosshair() -> void:
	# Search the scene tree for a Control named "Crosshair". Avoids needing a
	# new accessor on Game (which is owned by another agent).
	var root := get_tree().get_root()
	for child in root.get_children():
		_scan_for_crosshair(child)

func _scan_for_crosshair(n: Node) -> void:
	if n is Control and n.name == "Crosshair":
		_crosshair = n as Control
		return
	for c in n.get_children():
		if _crosshair != null:
			return
		_scan_for_crosshair(c)

func _setup_immersion() -> void:
	# Disabled immersion camera rolling and jolts to guarantee clean, smooth vision
	immersion = null

## Actual supplied Arham rig, animated and rendered to shadows only in first person.
var _body_shadow: Node3D = null

func _setup_body_shadow() -> void:
	if _body_shadow != null:
		return
	_body_shadow = (load("res://scripts/characters/player_body.gd") as GDScript).new()
	_body_shadow.name = "BodyShadow"
	add_child(_body_shadow)


func _setup_viewmodel_arms() -> void:
	if not camera:
		return
	if camera.has_node("arms_rig"):
		arms = camera.get_node("arms_rig") as Node3D
	elif ResourceLoader.exists("res://assets/player/arms/arms_rig.glb"):
		var packed := load("res://assets/player/arms/arms_rig.glb") as PackedScene
		if packed:
			arms = packed.instantiate() as Node3D
			arms.name = "arms_rig"
			arms.visible = false
			arms.scale = Vector3(0.85, 0.85, 0.85)
			# The supplied rig is authored at adult world height (hands ~1.4m).
			# Camera-local mounting must subtract that height, otherwise hands
			# sit above the view frustum and the flashlight disappears with them.
			arms.position = Vector3(-0.03, -1.50, -0.04)
			arms.rotation_degrees = Vector3(0, 180, 0)
			camera.add_child(arms)
	
	if arms != null:
		_arms_anim = _find_anim_player(arms)
		_build_flashlight_hold()
		var skeleton := arms.find_child("Skeleton3D", true, false) as Skeleton3D
		if skeleton != null and _arms_anim != null:
			preload("res://scripts/characters/viewmodel_grip.gd").make_hold(_arms_anim,skeleton)
			_weapon_grip = preload("res://scripts/characters/viewmodel_grip.gd").new()
			_weapon_grip.active = false
			_weapon_grip.set("view_camera",camera)
			skeleton.add_child(_weapon_grip)
		_arms_design_pos = arms.position
		_fit_viewmodel_to_aspect()
		if not get_viewport().size_changed.is_connected(_fit_viewmodel_to_aspect):
			get_viewport().size_changed.connect(_fit_viewmodel_to_aspect)
		if skeleton != null:
			_add_sleeves(skeleton)
		for mesh in arms.find_children("*", "MeshInstance3D",true,false):
			(mesh as MeshInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_update_viewmodel_visibility()
		if flashlight_on:
			_play_arms_clip(VM_HOLD_CLIP, 0.1)
		else:
			_play_arms_clip(VM_LOWER_CLIP, 0.1)

## Noor's shirt sleeves on the bare view-model arms (developer, 16 Nov: "the hands look bare"): a cloth tube on each upper
## arm and forearm (bone attachments, so they follow every clip), a rolled cuff just short of the wrist, a cap at the elbow.
const SLEEVE_COLOR := Color(0.23, 0.26, 0.3)

func _add_sleeves(sk: Skeleton3D) -> void:
	if sk.has_node("Sleeves"):
		return
	var cloth := StandardMaterial3D.new()
	cloth.albedo_color = SLEEVE_COLOR
	cloth.roughness = 0.95
	var cuff := StandardMaterial3D.new()
	cuff.albedo_color = SLEEVE_COLOR.darkened(0.25)
	cuff.roughness = 0.95
	var holder := Node3D.new()
	holder.name = "Sleeves"
	sk.add_child(holder)
	for side in ["L", "R"]:
		# [bone, child bone (for the length), radius at the bone, radius at the far end, share of the length covered]
		for part in [["upper_arm." + side, "forearm." + side, 0.058, 0.05, 1.0], ["forearm." + side, "hand." + side, 0.05, 0.042, 0.8]]:
			var b := sk.find_bone(String(part[0]))
			var c := sk.find_bone(String(part[1]))
			if b < 0 or c < 0:
				continue
			var length := sk.get_bone_global_rest(b).origin.distance_to(sk.get_bone_global_rest(c).origin) * float(part[4])
			var att := BoneAttachment3D.new()
			att.bone_name = String(part[0])
			# The organizational Sleeves node is not a Skeleton3D.
			# Set the relative skeleton path before entering the active scene tree.
			att.external_skeleton = NodePath("../..")
			att.use_external_skeleton = true
			holder.add_child(att)
			var tube := MeshInstance3D.new()
			var cm := CylinderMesh.new()
			cm.bottom_radius = float(part[2])   # the bone's own end (Y runs along the bone)
			cm.top_radius = float(part[3])
			cm.height = length
			cm.radial_segments = 12
			cm.rings = 1
			tube.mesh = cm
			tube.material_override = cloth
			tube.position = Vector3(0, length * 0.5, 0)
			tube.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			att.add_child(tube)
			var cap := MeshInstance3D.new()
			var sm := SphereMesh.new()
			sm.radius = float(part[2])
			sm.height = float(part[2]) * 2.0
			sm.radial_segments = 12
			sm.rings = 6
			cap.mesh = sm
			cap.material_override = cloth
			cap.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			att.add_child(cap)
			if String(part[0]).begins_with("forearm"):
				var ring := MeshInstance3D.new()
				var rm := CylinderMesh.new()
				rm.top_radius = float(part[3]) + 0.006
				rm.bottom_radius = float(part[3]) + 0.006
				rm.height = 0.035
				rm.radial_segments = 12
				ring.mesh = rm
				ring.material_override = cuff
				ring.position = Vector3(0, length - 0.017, 0)
				ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				att.add_child(ring)


func _update_viewmodel_visibility() -> void:
	if arms != null:
		var show_arms: bool = weapon_raised or flashlight_on or (held_item_id != "")
		arms.visible = show_arms
		if flashlight_model != null:
			flashlight_model.visible = flashlight_on and not weapon_raised
	if flashlight != null:
		flashlight.visible = flashlight_on and not weapon_raised

func set_weapon_pose(raised: bool, target: Node3D = null) -> void:
	weapon_raised = raised
	weapon_target = target if raised else null
	if _weapon_grip != null:
		_weapon_grip.set("target_root",target)
		_weapon_grip.active = raised
	_update_viewmodel_visibility()
	_play_arms_clip("weapon_hold" if raised else (VM_HOLD_CLIP if flashlight_on else VM_LOWER_CLIP), .25)

## [P2-10] 1.0 = full arm motion, 0.0 = none. Reduce Motion (bool) forces 0; the slider 0..1 scales it down.
func _arm_motion_scale() -> float:
	if A11y.reduce_motion:
		return 0.0
	return clampf(1.0 - float(A11y.reduce_motion_strength), 0.0, 1.0)

## [P2-10] Critically-damped-ish spring: the arms trail the look input. Target is the decaying _look_delta.
func _spring_look_lag(delta: float, calm: float) -> void:
	var dt := minf(delta, 1.0 / 30.0)   # clamp so a hitch cannot blow the spring up
	var target := Vector2(-_look_delta.x * 0.00002, _look_delta.y * 0.00002) * calm
	var accel := (target - _arm_lag) * ARM_SPRING_K - _arm_lag_vel * ARM_SPRING_D
	_arm_lag_vel += accel * dt
	_arm_lag += _arm_lag_vel * dt

## [P2-10] Fear tremor: about 1.5 mm of 8 Hz wobble on the arms, scaled by the Guest's menace (hunter_menace, 0..100).
## Menace already rises with his proximity and chase, so it stands in for proximity. Quiet until menace is high.
func _fear_tremor(calm: float) -> Vector3:
	var fear := clampf(float(Engine.get_meta("hunter_menace", 0.0)), 0.0, 100.0) / 100.0
	fear = fear * fear * calm
	if fear < 0.001:
		return Vector3.ZERO
	var t := _vm_idle_t * TAU * 8.0
	var x := sin(t + 0.3) * 0.7 + sin(t * 1.37 + 1.9) * 0.3
	var y := sin(t * 0.91 + 2.2) * 0.6 + sin(t * 1.61) * 0.4
	return Vector3(x, y, 0.0) * 0.0015 * fear

func _build_flashlight_hold() -> void:
	if _arms_anim == null or not _arms_anim.has_animation("guard_idle") or not _arms_anim.has_animation("grab_R"):
		return
	var skel := arms.find_child("Skeleton3D", true, false) as Skeleton3D
	if skel == null:
		return
	# [P2-10] baked hold first: no runtime clip sampling when the .tres is committed.
	if ResourceLoader.exists(BAKED_FLASHLIGHT_HOLD):
		var baked := load(BAKED_FLASHLIGHT_HOLD) as Animation
		if baked != null:
			var baked_lib := _arms_anim.get_animation_library("")
			if baked_lib.has_animation(VM_HOLD_CLIP):
				baked_lib.remove_animation(VM_HOLD_CLIP)
			baked_lib.add_animation(VM_HOLD_CLIP, baked)
			return
	# Use the guard clip's bent elbow, with the grab clip's articulated grip.
	# Raw grab_R was authored close to the torso and vanishes below the camera.
	_arms_anim.play("guard_idle")
	_arms_anim.advance(0.3)
	var arm_pose := {}
	for nm in ["upper_arm.R", "forearm.R"]:
		var b := skel.find_bone(nm)
		if b >= 0:
			arm_pose[b] = skel.get_bone_pose_rotation(b)
	_arms_anim.play("grab_R")
	_arms_anim.advance(_arms_anim.get_animation("grab_R").length)
	var hold := Animation.new()
	hold.length = 1.0
	hold.loop_mode = Animation.LOOP_LINEAR
	var base := _arms_anim.get_node(_arms_anim.root_node)
	var prefix := String(base.get_path_to(skel))
	for b in skel.get_bone_count():
		var rotation: Quaternion = arm_pose.get(b, skel.get_bone_pose_rotation(b))
		var track := hold.add_track(Animation.TYPE_ROTATION_3D)
		hold.track_set_path(track, NodePath(prefix + ":" + skel.get_bone_name(b)))
		hold.rotation_track_insert_key(track, 0.0, rotation)
		hold.rotation_track_insert_key(track, 1.0, rotation)
	var library := _arms_anim.get_animation_library("")
	if library.has_animation(VM_HOLD_CLIP):
		library.remove_animation(VM_HOLD_CLIP)
	library.add_animation(VM_HOLD_CLIP, hold)

## Dust hanging in the torch beam (polish plan F1): a few dozen tiny motes in the air ahead of the torch, in world space
## (they stay where they are while the beam sweeps across them), drifting, fading in and out. Hidden with the torch.
## Off on the Low tier; fewer on phones (CPU particles: no GPU particle path on GL Compatibility).
func _add_beam_dust() -> void:
	var gfx: Script = preload("res://scripts/systems/graphics_settings.gd")
	var cfg: Dictionary = gfx.load_cfg()
	if int(cfg.get("preset", 2)) == 0:
		return
	var dust := CPUParticles3D.new()
	dust.name = "BeamDust"
	dust.amount = 26 if bool(gfx.call("is_mobile")) else 56
	dust.lifetime = 6.0
	dust.preprocess = 6.0
	dust.local_coords = false
	dust.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	dust.emission_box_extents = Vector3(0.9, 0.7, 2.2)
	dust.position = Vector3(0, 0, -2.8)
	dust.direction = Vector3(0, 1, 0)
	dust.spread = 180.0
	dust.initial_velocity_min = 0.005
	dust.initial_velocity_max = 0.03
	dust.gravity = Vector3(0, -0.004, 0)
	dust.damping_min = 0.01
	dust.damping_max = 0.03
	dust.scale_amount_min = 0.6
	dust.scale_amount_max = 1.4
	var ramp := Gradient.new()
	ramp.set_color(0, Color(1, 0.96, 0.88, 0.0))
	ramp.set_color(1, Color(1, 0.96, 0.88, 0.0))
	ramp.add_point(0.25, Color(1, 0.96, 0.88, 0.5))
	ramp.add_point(0.75, Color(1, 0.96, 0.88, 0.5))
	dust.color_ramp = ramp
	var q := QuadMesh.new()
	q.size = Vector2(0.008, 0.008)
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	m.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	m.vertex_color_use_as_albedo = true
	m.albedo_color = Color(1, 1, 1, 0.55)
	q.material = m
	dust.mesh = q
	dust.set_meta("psx_disable", true)
	flashlight.add_child(dust)


static var _cookie: Texture2D = null

## The torch's light pattern, made once (128², grey). Radial profile: a bright core, a slight dip, the reflector ring at
## ~0.55 of the radius, a soft fall-off to black at the rim; low-frequency smudges (a dusty lens) at a few percent.
static func _torch_cookie() -> Texture2D:
	if _cookie != null:
		return _cookie
	_cookie = ImageTexture.create_from_image(_torch_cookie_image())
	return _cookie


## [P0-01] the pattern is ~16,000 pixels of GDScript (~10 ms): made on a worker thread the first time, and the beam gets it
## a few frames later (under the loading screen); the same texture as _torch_cookie().
static var _cookie_task := -1
static var _cookie_img: Image = null


func _apply_torch_cookie() -> void:
	if _cookie == null:
		if _cookie_task < 0:
			_cookie_task = WorkerThreadPool.add_task(func() -> void: _cookie_img = _torch_cookie_image())
		var tree := get_tree()
		while _cookie == null and tree != null and not WorkerThreadPool.is_task_completed(_cookie_task):
			await tree.process_frame
		if _cookie == null:
			WorkerThreadPool.wait_for_task_completion(_cookie_task)
			_cookie_task = -1
			_cookie = ImageTexture.create_from_image(_cookie_img) if _cookie_img != null else _torch_cookie()
			_cookie_img = null
	if is_instance_valid(flashlight):
		flashlight.light_projector = _cookie


static func _torch_cookie_image() -> Image:
	var n := 128
	var img := Image.create(n, n, false, Image.FORMAT_L8)
	var noise := FastNoiseLite.new()
	noise.seed = 7
	noise.frequency = 0.045
	for y in n:
		for x in n:
			var dx := (float(x) + 0.5) / n * 2.0 - 1.0
			var dy := (float(y) + 0.5) / n * 2.0 - 1.0
			var r := sqrt(dx * dx + dy * dy)
			var core := exp(-pow(r / 0.22, 2.0))
			var ring := exp(-pow((r - 0.56) / 0.07, 2.0)) * 0.32
			var dip := exp(-pow((r - 0.38) / 0.08, 2.0)) * 0.12
			var body := 0.62 * (1.0 - smoothstep(0.55, 1.0, r))
			var v := clampf(body + core * 0.38 + ring - dip, 0.0, 1.0)
			v *= 1.0 - 0.07 * (noise.get_noise_2d(x, y) * 0.5 + 0.5)   # dust on the lens
			img.set_pixel(x, y, Color(v, v, v))
	img.generate_mipmaps()
	return img


var _torch_near := 1.0
var _torch_near_want := 1.0
var _torch_ray_t := 0.0

## Close-surface dimming for the torch on phones (GL Compatibility, no tonemapping of the beam: energy 0.05 already lit
## a white wall at 1.8 m to 0.83): one ray along the view 20 times a second; 0.32 at half a metre, full past 5 m.
func _torch_near_k(delta: float) -> float:
	if RenderingServer.get_current_rendering_method() != "gl_compatibility":
		return 1.0   # Forward+ tonemaps the beam: a white wall at 1.8 m read 0.48-0.60, never clipped (measured)
	_torch_ray_t -= delta
	if _torch_ray_t <= 0.0 and camera != null and is_inside_tree():
		_torch_ray_t = 0.05
		var from := camera.global_position
		var q := PhysicsRayQueryParameters3D.create(from, from - camera.global_basis.z * 5.0)
		q.exclude = [get_rid()]
		var hit := get_world_3d().direct_space_state.intersect_ray(q)
		var d := 5.0 if hit.is_empty() else from.distance_to(hit.position)
		_torch_near_want = lerpf(0.32, 1.0, smoothstep(0.5, 5.0, d))
	_torch_near = lerpf(_torch_near, _torch_near_want, clampf(8.0 * delta, 0.0, 1.0))
	return _torch_near


## [P1-16] phones: the torch's projector cookie (Compatibility supports it on spot lights; warm it in shader_warmup.gd).
const TORCH_COOKIE_PHONES := true
## [P1-16] phones: a faint additive cone card along the beam, so the torch reads as a beam in the air, not a disc on the wall.
const BEAM_CONE_PHONES := true
const BEAM_CONE_ALPHA := 0.035


## One unshaded additive mesh, no shadow, no depth write; a child of the torch, so it hides with the torch.
func _add_beam_cone() -> void:
	var length := flashlight_range * 0.9
	var cyl := CylinderMesh.new()
	cyl.height = length
	cyl.top_radius = length * tan(deg_to_rad(flashlight.spot_angle)) * 0.92   # the far end (+Y turns to -Z below)
	cyl.bottom_radius = 0.04                                                  # the near end, at the lens
	cyl.radial_segments = 12
	cyl.rings = 1
	cyl.cap_top = false
	cyl.cap_bottom = false
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	m.albedo_color = Color(1.0, 0.92, 0.78, BEAM_CONE_ALPHA)
	cyl.material = m
	var cone := MeshInstance3D.new()
	cone.name = "BeamCone"
	cone.mesh = cyl
	cone.rotation_degrees = Vector3(-90.0, 0.0, 0.0)   # the cylinder's +Y axis points down the beam (-Z)
	cone.position = Vector3(0.0, 0.0, -length * 0.5)
	cone.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	flashlight.add_child(cone)


func _setup_flashlight() -> void:
	flashlight = SpotLight3D.new()
	flashlight.name = "FlashlightSpot"
	flashlight.spot_range = flashlight_range
	# A real torch beam: a hot centre that fades smoothly (this light) inside a dim, very soft spill (FlashlightSpill).
	# One evenly lit 32 degree disc with a crisp rim read as "a white circle, then the real light".
	flashlight.spot_angle = 22.0
	# [21 Nov] Godot's cone falloff is 1 - rim^this: 2.4 held the beam flat to just inside the edge, then cut it (a hard
	# white disc on a wall). Below 1 the light falls from the centre outwards: the hot centre, fading, the comment meant.
	flashlight.spot_angle_attenuation = 0.85
	# A little specular so wet and glossy things glint in the beam; full specular blew close walls out to a white disc.
	flashlight.light_specular = 0.35
	flashlight.spot_attenuation = 1.2        # Inverse-square realistic decay
	# [20 Nov] phones (GL Compatibility) light in sRGB: the same energy reads far weaker there, the torch looked off on
	# Android. Same compensation as the intro car's headlights (7.5 -> 18). Once, before anything reads it.
	if RenderingServer.get_current_rendering_method() == "gl_compatibility" and not has_meta("torch_compat_boost"):
		set_meta("torch_compat_boost", true)
		# [20 Nov playthrough review] 2.4 burned close surfaces white (crates, walls at 1 m). 1.7 is the device-checked value;
		# [21 Nov] close walls are handled by _torch_near_k instead (the PC phone-sim clips at any energy, unlike the device)
		flashlight_energy *= 1.7
	flashlight.light_energy = flashlight_energy if flashlight_on else 0.0
	flashlight.light_color = Color(1.0, 0.94, 0.82) # Incandescent 90s bulb tint
	flashlight.shadow_enabled = true
	flashlight.visible = flashlight_on   # a hidden light costs nothing; at energy 0 it still rendered its shadow map
	flashlight.shadow_bias = .03
	flashlight.shadow_normal_bias = .6
	# Moved slightly forward so beam originates cleanly in front of viewmodel
	flashlight.position = Vector3(0.20, -0.20, -0.55)   # beam leaves the right hand
	# the beam's pattern (polish plan D1): a hot core, the reflector's bright ring, a faint dark band and lens smudges -
	# a real torch, not a clean disc. [P1-16] Compatibility supports projectors on spot lights too (research 06): phones get
	# the cookie as well, with the faint cone card below. TORCH_COOKIE_PHONES off = the old cone-only phone beam.
	if RenderingServer.get_current_rendering_method() != "gl_compatibility" or TORCH_COOKIE_PHONES:
		_apply_torch_cookie()
	camera.add_child(flashlight)
	_spill = SpotLight3D.new()
	_spill.name = "FlashlightSpill"
	_spill.spot_range = flashlight_range * 0.8
	_spill.spot_angle = 42.0
	_spill.spot_angle_attenuation = 1.8
	_spill.spot_attenuation = 1.2
	_spill.light_specular = 0.0
	_spill.light_color = Color(1.0, 0.92, 0.78)
	_spill.shadow_enabled = false
	flashlight.add_child(_spill)
	if RenderingServer.get_current_rendering_method() == "gl_compatibility" and BEAM_CONE_PHONES:
		_add_beam_cone()
	_flashlight_base_energy = flashlight_energy
	# [20 Nov] no dust specks in the torch beam (removed with the other floating particles)

	# Add the visible flashlight model attached to the viewmodel arm or camera
	var fl_path := "res://assets/player/flashlight/FlashLight_001.glb"
	if ResourceLoader.exists(fl_path):
		var fl_packed := load(fl_path) as PackedScene
		if fl_packed:
			flashlight_model = fl_packed.instantiate() as Node3D
			flashlight_model.name = "FlashlightModel"
			
			var mounted := false
			if arms != null:
				var skel: Skeleton3D = arms.find_child("Skeleton3D", true, false) as Skeleton3D
				if skel != null:
					var bone_att := BoneAttachment3D.new()
					bone_att.name = "FlashlightAttachment"
					bone_att.bone_name = "hand.R"
					skel.add_child(bone_att)
					
					flashlight_model.scale = Vector3(0.9, 0.9, 0.9)
					flashlight_model.rotation_degrees = Vector3(-85, 90, 0)
					flashlight_model.position = Vector3(0.02, 0.12, -0.08)
					bone_att.add_child(flashlight_model)
					mounted = true
			
			if not mounted:
				flashlight_model.position = Vector3(0.24, -0.24, -0.40)
				flashlight_model.rotation = Vector3(deg_to_rad(6.0), deg_to_rad(94.0), 0.0)
				flashlight_model.scale = Vector3(0.75, 0.75, 0.75)
				camera.add_child(flashlight_model)
			
			_flashlight_model_base_pos = flashlight_model.position
			_flashlight_model_base_rot = flashlight_model.rotation
			# the held torch must never shadow its own beam (that made the dark "bubble" in the middle of the light)
			for fm in flashlight_model.find_children("*", "MeshInstance3D", true, false):
				(fm as MeshInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			call_deferred("_calibrate_flashlight_mount")

func _calibrate_flashlight_mount() -> void:
	if flashlight_model == null or _arms_anim == null:
		return
	_play_arms_clip(VM_HOLD_CLIP, 0.0)
	_arms_anim.advance(0.0)
	await get_tree().process_frame
	await get_tree().process_frame
	if not is_instance_valid(flashlight_model):
		return
	var attachment: Node3D = flashlight_model.get_parent() as Node3D
	var skeleton: Skeleton3D = arms.find_child("Skeleton3D", true, false) as Skeleton3D
	var held: Basis = Basis(Vector3.UP, deg_to_rad(6.0)) * Basis(Vector3.RIGHT, deg_to_rad(3.0))
	if not _arms_tilted:
		_arms_tilted = true
		var pivot: Vector3 = camera.to_local(attachment.global_position)
		var previous_offset: Vector3 = arms.position
		arms.transform = Transform3D(held, pivot) * Transform3D(Basis.IDENTITY, -pivot) * arms.transform
		_arms_design_pos += arms.position - previous_offset
		_fit_viewmodel_to_aspect()
		await get_tree().process_frame
		if not is_instance_valid(flashlight_model):
			return
		# The closed fist's knuckle line is the handle axis. Correct its roll/
		# angle around the palm rather than pushing a camera-aligned torch
		# through the wrist. The hidden upper-arm mount absorbs the adjustment.
		if skeleton != null:
			var index_bone: int = skeleton.find_bone("f_index.01.R")
			var pinky_bone: int = skeleton.find_bone("f_pinky.01.R")
			if index_bone >= 0 and pinky_bone >= 0:
				var across: Vector3 = skeleton.to_global(skeleton.get_bone_global_pose(index_bone).origin) - skeleton.to_global(skeleton.get_bone_global_pose(pinky_bone).origin)
				var desired_axis: Vector3 = camera.global_basis.orthonormalized() * held * Vector3.BACK
				if across.length_squared() > 0.0001:
					var world_turn: Basis = Basis(Quaternion(across.normalized(), desired_axis.normalized()))
					var camera_reference: Basis = camera.global_basis.orthonormalized()
					var local_turn: Basis = camera_reference.inverse() * world_turn * camera_reference
					pivot = camera.to_local(attachment.global_position)
					previous_offset = arms.position
					arms.transform = Transform3D(local_turn, pivot) * Transform3D(Basis.IDENTITY, -pivot) * arms.transform
					_arms_design_pos += arms.position - previous_offset
					_fit_viewmodel_to_aspect()
					await get_tree().process_frame
					await get_tree().process_frame
	if not is_instance_valid(flashlight_model):
		return
	var camera_frame: Basis = camera.global_basis.orthonormalized()
	var hand_frame: Basis = attachment.global_basis.orthonormalized()
	# the model's lens (its wide head) is at +X: turn +X to the camera's forward (-Z), not to the player (it was held back to front)
	flashlight_model.basis = hand_frame.inverse() * camera_frame * held * Basis(Vector3.UP, PI * 0.5) * Basis.from_scale(Vector3.ONE * 0.9)
	var grip_centre: Vector3 = Vector3.ZERO
	var point_count: int = 0
	if skeleton != null:
		for bone_label: String in ["palm.02.R", "f_middle.01.R", "f_middle.02.R", "f_middle.03.R"]:
			var bone_index: int = skeleton.find_bone(bone_label)
			if bone_index >= 0:
				grip_centre += skeleton.to_global(skeleton.get_bone_global_pose(bone_index).origin)
				point_count += 1
	if point_count == 4:
		grip_centre /= float(point_count)
		# Grip the rear barrel; its lens is at -X. The model's Y midpoint is -3.7mm.
		flashlight_model.position = attachment.to_local(grip_centre - flashlight_model.global_basis * Vector3(-0.10, -0.0037, 0.0))   # grip the rear barrel (-X); the wide lens head (+X) points out ahead of the fist
	else:
		flashlight_model.position = hand_frame.inverse() * camera_frame * held * Vector3(0.0, 0.035, -0.025)
	_flashlight_model_base_pos = flashlight_model.position
	_flashlight_model_base_rot = flashlight_model.rotation
	var bounds: AABB = AABB()
	var first_mesh: bool = true
	for child: Node in flashlight_model.find_children("*", "MeshInstance3D", true, false):
		var mesh_instance: MeshInstance3D = child as MeshInstance3D
		if mesh_instance.mesh == null:
			continue
		var local_bounds: AABB = flashlight_model.global_transform.affine_inverse() * mesh_instance.global_transform * mesh_instance.get_aabb()
		bounds = local_bounds if first_mesh else bounds.merge(local_bounds)
		first_mesh = false
	if not first_mesh:
		_torch_lens_local = Vector3(bounds.end.x, bounds.get_center().y, bounds.get_center().z)   # the lens head is the +X end
		_torch_lens_ready = true
	if not flashlight_on:
		_play_arms_clip(VM_LOWER_CLIP, 0.0)

func _update_flashlight_origin() -> void:
	if not _torch_lens_ready or flashlight_model == null or not is_flashlight_on(): return
	var start := camera.global_position
	var desired := flashlight_model.to_global(_torch_lens_local)
	var query := PhysicsRayQueryParameters3D.create(start,desired,1 | Interactable.SOLID_BLOCK_LAYER)
	query.exclude = [get_rid()]
	var hit := get_world_3d().direct_space_state.intersect_ray(query)
	# Viewmodel geometry can approach a wall more closely than the camera.
	# Keep its real emitter on this side instead of lighting the next room.
	flashlight.global_position = desired if hit.is_empty() else hit.position-(desired-start).normalized()*.045
	# The lens faces the model's +X; SpotLight3D emits along -Z, so turn -Z onto +X (a +90° turn pointed it back at the player).
	var model_basis := flashlight_model.global_basis.orthonormalized() * Basis(Vector3.UP, -PI * 0.5)
	# [20 Nov] the hold pose angles the torch ~7° left and down, so the hotspot landed on the nearest wall beside the
	# crosshair and what you looked at stayed dark (PC report: "the torch does not turn on"). The beam now aims at what
	# the crosshair is on, keeping a fifth of the hand's own angle so it still sways with the walk.
	var fwd := -camera.global_basis.z
	var aq := PhysicsRayQueryParameters3D.create(start, start + fwd * 14.0, 1 | Interactable.SOLID_BLOCK_LAYER)
	aq.exclude = [get_rid()]
	var ah := get_world_3d().direct_space_state.intersect_ray(aq)
	var aim: Vector3 = start + fwd * 14.0 if ah.is_empty() else ah.position
	var to_aim := aim - flashlight.global_position
	if to_aim.length() < 0.25:
		to_aim = fwd
	var dir := (to_aim.normalized() * 0.8 + (-model_basis.z) * 0.2).normalized()
	var up := Vector3.UP if absf(dir.y) < 0.98 else camera.global_basis.z
	flashlight.global_basis = Basis.looking_at(dir, up)

## Story pickups and save restoration use this rather than changing a bool
## without updating the visible rig, animation and light.
func equip_flashlight(on: bool = true, owned: bool = true) -> void:
	owns_flashlight = owns_flashlight or owned
	flashlight_on = on and owns_flashlight
	if flashlight != null:
		flashlight.light_energy = _flashlight_base_energy if on else 0.0
	_update_viewmodel_visibility()
	_play_arms_clip(VM_HOLD_CLIP if on else VM_LOWER_CLIP, 0.2)

## Depth-first helper: first AnimationPlayer under a kit instance, else null.
func _find_anim_player(node: Node) -> AnimationPlayer:
	if node is AnimationPlayer:
		return node as AnimationPlayer
	for child in node.get_children():
		var found := _find_anim_player(child)
		if found != null:
			return found
	return null

## Play a kit pose clip if present. Importers sometimes rename/space-out glTF
## clip names ("grab.R" -> "Grab R", "grab_r", "3_grab.R"...), so we try an
## exact hit first, then a normalized prefix match; no hit = silent no-op.
func _play_arms_clip(clip: String, blend: float = 0.2) -> void:
	if weapon_raised and clip != "weapon_hold": return
	if _arms_anim == null:
		return
	if _arms_anim.has_animation(clip):
		_arms_anim.play(clip, blend)
		return
	var want := clip.to_lower().replace(".", "").replace("_", "").replace(" ", "")
	for anim_name in _arms_anim.get_animation_list():
		var norm: String = anim_name.to_lower().replace(".", "").replace("_", "").replace(" ", "")
		if norm.begins_with(want) or want.begins_with(norm):
			_arms_anim.play(anim_name, blend)
			return

## After the free-hand pickup grab has played through, settle the right hand
## back into the flashlight hold pose (only while the light is still on).
func _pickup_settle_back() -> void:
	if flashlight_on:
		_play_arms_clip(VM_HOLD_CLIP, 0.35)
	else:
		_play_arms_clip(VM_LOWER_CLIP, 0.35)

func _setup_interact_ray() -> void:
	interact_ray = RayCast3D.new()
	interact_ray.name = "interact_ray"
	interact_ray.target_position = Vector3(0, 0, -2.8)
	interact_ray.collide_with_areas = false
	# Layer 1 (World) | Layer 4 (Interactables) = 1 | 8 = 9.
	# Solid walls intercept the ray first, preventing through-wall interactions.
	interact_ray.collision_mask = 1 | 8
	camera.add_child(interact_ray)

	interact_probe = ShapeCast3D.new()
	interact_probe.name = "interact_probe"
	var sphere := SphereShape3D.new()
	sphere.radius = maxf(0.04, interact_probe_radius)
	# [21 Nov emulator test] on a touch screen the thumb aims the camera: the pump nozzle took three tries at 15 cm.
	# Phones get a thumb-sized probe (the wall / line-of-sight checks below still apply, the nearest object wins).
	if bool((load("res://scripts/systems/graphics_settings.gd") as GDScript).call("is_mobile")):
		sphere.radius = maxf(sphere.radius, 0.32)
	interact_probe.shape = sphere
	interact_probe.target_position = Vector3(0, 0, -maxf(2.8, interact_probe_reach))
	interact_probe.collision_mask = 8
	interact_probe.collide_with_areas = false
	interact_probe.max_results = 32
	camera.add_child(interact_probe)

## Door leaves and solid furniture occlude the forgiving pickup probe too.
func _has_line_of_sight(target_global_pos: Vector3) -> bool:
	var world := get_world_3d()
	if world == null:
		return true
	var space_state := world.direct_space_state
	if space_state == null:
		return true
	var query := PhysicsRayQueryParameters3D.create(
		camera.global_position,
		target_global_pos,
		1 | Interactable.SOLID_BLOCK_LAYER
	)
	var result := space_state.intersect_ray(query)
	if result.is_empty():
		return true
	var hit_pos: Vector3 = result.get("position", Vector3.ZERO)
	var hit_dist: float = camera.global_position.distance_to(hit_pos)
	var target_dist: float = camera.global_position.distance_to(target_global_pos)
	# Target is only visible if no wall is between camera and target (5cm margin for surface contact)
	return hit_dist >= (target_dist - 0.05)

## Interaction targeting: crosshair raycast primary, sphere probe secondary.
func _interact_target() -> Object:
	var ray_hit_wall := false
	var wall_d := INF
	# 1. Primary: precision raycast right at crosshair
	if interact_ray != null and interact_ray.is_inside_tree():
		interact_ray.force_raycast_update()
		if interact_ray.is_colliding():
			var hit: Object = interact_ray.get_collider()
			if hit is Interactable and (hit as Interactable).can_interact():
				if _has_line_of_sight(interact_ray.get_collision_point()):
					return hit
			elif hit is CollisionObject3D and ((hit as CollisionObject3D).collision_layer & 1) != 0:
				ray_hit_wall = true
				wall_d = interact_ray.global_position.distance_to(interact_ray.get_collision_point())

	# 2. Secondary: forgiving sphere probe ONLY for small pickups / items near reticle, NOT through walls or for doors
	if interact_probe != null and interact_probe.is_inside_tree():
		interact_probe.force_shapecast_update()
		var best: Object = null
		var best_d: float = INF
		for i in interact_probe.get_collision_count():
			var hit: Object = interact_probe.get_collider(i)
			if hit == null or hit is Area3D:
				continue
			# Closed doors need the crosshair (their whole face is a big target); an OPEN door shows only its 2-9 cm edge, so
			# the probe may pick it to close it (20 Nov: "the arrow has to sit exactly on the door"). Never through a wall.
			if hit is HouseDoor and not bool(hit.get("is_open")):
				continue
			if hit is Interactable and (hit as Interactable).can_interact():
				var hit_point: Vector3 = interact_probe.get_collision_point(i)
				var d: float = interact_probe.global_position.distance_to(hit_point)
				if ray_hit_wall and interact_ray.global_position.distance_to(hit_point) > wall_d + 0.3:
					continue   # behind the wall / table top the crosshair is on
				if d < best_d and _has_line_of_sight(hit_point):
					best = hit
					best_d = d
		if best != null:
			return best

	return null

func _toggle_flashlight() -> void:
	flashlight_on = not flashlight_on
	flashlight.light_energy = flashlight_energy if flashlight_on else 0.0
	_flashlight_base_energy = flashlight_energy
	_update_viewmodel_visibility()
	# Cutscenes: notify the orchestrator on the FIRST flashlight-off
	# transition so the breath-in-the-dark beat can fire. We only fire on
	# off, not on, and the orchestrator's own one-shot flag makes this safe
	# to call every toggle.
	if not flashlight_on and Game and Game.has_method("get_cutscenes"):
		var cs: Node = Game.call("get_cutscenes")
		if cs != null and cs.has_method("notify_first_flashlight_off"):
			cs.call("notify_first_flashlight_off")
	# First-moments: fire the "first time using flashlight" beam-sweep beat.
	# We only care about the on-transition; the orchestrator ignores off.
	if flashlight_on and Game and Game.has_method("get_first_moments"):
		var fm = Game.call("get_first_moments")
		if fm and fm.has_method("notify_flashlight_toggled"):
			fm.call("notify_flashlight_toggled", flashlight_on)
	# Click feel — tactile response on the F key.
	_flashlight_shake_timer = flashlight_shake_time
	_flashlight_snap_timer = 0.05
	if flashlight_model:
		flashlight_model.rotation.x = _flashlight_model_base_rot.x + deg_to_rad(flashlight_snap_deg)
	# Kit pose clips: rising grab when ON, relax-and-drop when OFF. Clips freeze
	# on their final frame, so hold / lowered poses persist after play().
	if flashlight_on:
		_play_arms_clip(VM_HOLD_CLIP, 0.25)
	else:
		_play_arms_clip(VM_LOWER_CLIP, 0.35)
	_play_flashlight_click_sfx()

func _play_flashlight_click_sfx() -> void:
	Audio.play_sfx(RecordedSFX.stream("flashlight_click"), -12.0)   # its own button, not the wall switch


func _unhandled_input(event: InputEvent) -> void:
	# Mouse look rotation
	if event is InputEventMouseMotion and Input.get_mouse_mode() == Input.MOUSE_MODE_CAPTURED:
		if OS.has_feature("mobile") and event.device < 0: return # emulated touch already handled
		if cine_lock:
			return
		if typeof(Game) != TYPE_NIL and Game != null and Game.has_method("is_ui_open") and Game.is_ui_open():
			return

		apply_look_delta(event.relative, mouse_sensitivity * A11y.mouse_look_sensitivity)

	# Pause menu via Escape
	# [20 Nov bug hunt] the house scene gets unhandled input before the Game autoload, so this ran first and paused
	# over an open note / keypad / bag / photo mode (Esc never closed them). With anything open the event goes on to
	# Game._unhandled_input, which closes the top overlay first; only a clear screen pauses from here.
	var _ui_up := typeof(Game) != TYPE_NIL and Game != null and Game.has_method("is_ui_open") and Game.is_ui_open()
	var _pc: Node = Game.call("get_photo_capture") if (typeof(Game) != TYPE_NIL and Game != null and Game.has_method("get_photo_capture")) else null
	if _pc != null and _pc.has_method("is_photo_mode") and bool(_pc.call("is_photo_mode")):
		_ui_up = true
	if event.is_action_pressed("ui_cancel") and not _ui_up:
		if typeof(Game) != TYPE_NIL and Game != null and Game.has_method("toggle_pause_overlay"):
			Game.toggle_pause_overlay()
			get_viewport().set_input_as_handled()
			return

	# Inventory item switching (mouse wheel or keys 1..4)
	if event is InputEventMouseButton and event.pressed:
		if event.button_index == MOUSE_BUTTON_WHEEL_UP:
			_cycle_inventory(1)
		elif event.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			_cycle_inventory(-1)
	if event is InputEventKey and event.pressed and not event.echo:
		var slot_key: int = (event as InputEventKey).physical_keycode
		if slot_key == KEY_1:
			_select_inventory_slot(0)
		elif slot_key == KEY_2:
			_select_inventory_slot(1)
		elif slot_key == KEY_3:
			_select_inventory_slot(2)
		elif slot_key == KEY_4:
			_select_inventory_slot(3)

	# FINAL ADDITIONS LEAD — Feature 1: in-game photo capture (F12).
	# Routes to the photo_capture subsystem (already spawned as a Game child)
	# so the same pipeline (file path, metadata, gallery) is reused. The
	# existing game_manager._unhandled_input also binds F12, but only when
	# the player exists; this is a player-scoped binding fires in any scene
	# where the controller is present.
	if event is InputEventKey and event.pressed and not event.echo:
		var k: int = (event as InputEventKey).physical_keycode
		if k == KEY_F12:
			if typeof(Game) != TYPE_NIL and Game != null and Game.has_method("take_screenshot"):
				var path: String = String(Game.call("take_screenshot"))
				if path != "":
					if has_method("show_message"):
						pass  # player doesn't expose show_message; fall through
					if typeof(Game) != TYPE_NIL and Game != null and Game.has_method("show_message"):
						Game.show_message(I18N.tf("Photo saved: %s", [path.get_file()]), 1.5)
			get_viewport().set_input_as_handled()

func _cycle_inventory(dir: int) -> void:
	if typeof(Game) == TYPE_NIL or Game == null or Game.inventory.is_empty():
		return
	var inv: Array[String] = Game.inventory
	var cur_idx: int = inv.find(held_item_id)
	if cur_idx == -1:
		cur_idx = 0
	var next_idx: int = posmod(cur_idx + dir, inv.size())
	held_item_id = inv[next_idx]
	_update_viewmodel_visibility()
	var dname: String = Game.held_item_display_name(held_item_id)
	Game.show_message(I18N.tf("Equipped: %s", [dname if dname != "" else held_item_id]), 1.2)
	_play_arms_clip("guard_draw", 0.15)
	get_tree().create_timer(0.4).timeout.connect(_pickup_settle_back)

func _select_inventory_slot(slot: int) -> void:
	if typeof(Game) == TYPE_NIL or Game == null or Game.inventory.is_empty():
		return
	var inv: Array[String] = Game.inventory
	if slot >= 0 and slot < inv.size():
		held_item_id = inv[slot]
		_update_viewmodel_visibility()
		var dname: String = Game.held_item_display_name(held_item_id)
		Game.show_message(I18N.tf("Equipped: %s", [dname if dname != "" else held_item_id]), 1.2)
		_play_arms_clip("guard_draw", 0.15)
		get_tree().create_timer(0.4).timeout.connect(_pickup_settle_back)

func _process(delta: float) -> void:
	_tick_survival_controls(delta)
	_cine_update(delta)
	if _spill != null and flashlight != null:
		_spill.visible = flashlight.visible and flashlight.light_energy > 0.001
		_spill.light_energy = flashlight.light_energy * 0.32
	# Flashlight: in Hold mode (default for accessibility), the flashlight is
	# on only while the key is held down. In Toggle mode, each press flips
	# the state. The base _toggle_flashlight() flips the internal flag — we
	# drive the desired flag each frame based on input.
	var want_flashlight: bool
	if _accessibility_flashlight_toggle:
		want_flashlight = flashlight_on
		if Input.is_action_just_pressed("flashlight"):
			want_flashlight = not flashlight_on
	else:
		want_flashlight = Input.is_action_pressed("flashlight")
	if cine_lock or Game.is_ui_open() or get_tree().paused:
		want_flashlight = flashlight_on
	if not owns_flashlight:
		# [20 Nov] pressing the torch key before the torch is found did nothing at all (read as "the torch is broken")
		if want_flashlight and not cine_lock and Time.get_ticks_msec() > _no_torch_hint_at:
			_no_torch_hint_at = Time.get_ticks_msec() + 8000
			Game.show_message(I18N.t("No torch yet. There must be one in the house."), 2.5)
		want_flashlight = false   # no torch yet
	if want_flashlight != flashlight_on:
		_toggle_flashlight()

	# Update interaction prompt
	if interact_ray:
		# [bug hunt 18 Nov] no interact HUD over cinematics: _interact_target() has no cine_lock gate, so the
		# cinema-driven camera still aimed at doors/proxies and kept the prompt + pill on screen. The empty string
		# clears both once on cine start (set_prompt is edge-detected) and is a cheap no-op while locked.
		Game.set_prompt("" if cine_lock else _get_current_prompt())

	# Decay residual camera jitter
	if _shake_residual.length() > 0.0001:
		_shake_residual = _shake_residual.lerp(Vector3.ZERO, clampf(20.0 * delta, 0.0, 1.0))
	else:
		_shake_residual = Vector3.ZERO

	# ---- Head bob (additive on top of crouch-driven _head_base_y) ------------
	# Crouch owns _head_base_y via _handle_crouch_transition; we add a small
	# vertical bob here so they coexist without fighting.
	var horizontal_speed: float = Vector2(velocity.x, velocity.z).length()
	var bob_speed_scale: float = 0.0
	if is_on_floor() and horizontal_speed > 0.5 and not cine_lock and not seated:
		bob_speed_scale = clamp(horizontal_speed / walk_speed, 0.6, 1.8)
		# one step = PI of _bob_time. Step length per gait (16 Nov): walk 1.35 m (~2.1 steps/s at 2.8 m/s), sprint 1.65 m,
		# crouch 1.0 m. The old 1.9 / 1.5 / 2.2 m gave a slow thud that did not match the speed you moved at.
		var step_len: float = 1.65 if is_sprinting else (1.0 if is_crouching else 1.35)
		_bob_time += horizontal_speed * delta * PI / step_len
		# footstep exactly when the head reaches the bottom of its dip (the foot plants): same clock as the bob
		var step_i := int(floor(_bob_time / PI))
		if step_i != _last_step_i:
			_last_step_i = step_i
			_play_footstep_sound()
	var bob_amp: float = 0.035
	if is_sprinting:
		bob_amp = 0.06 * bob_speed_scale
	else:
		bob_amp = 0.035 * bob_speed_scale
	# one dip per step (lowest at each footfall), not one per two steps
	var bob_offset: float = (0.5 - absf(cos(_bob_time))) * 1.6 * bob_amp if bob_speed_scale > 0.6 else 0.0
	if not _head_bob_on():
		bob_offset = 0.0   # Settings > Display > Head-bob off (footsteps still follow the step clock)

	# ---- Rock-solid smooth head positioning (crystal clear vision) -----------
	if head:
		if seated:
			# Physics loop is frozen while seated, so ease head height here.
			# eased (fast start, soft landing) instead of a constant-speed slide that stopped dead
			_head_base_y = lerpf(_head_base_y, seated_head_y, 1.0 - exp(-3.2 * delta))
		head.position.x = 0.0
		head.position.z = 0.0
		head.rotation.z = 0.0
		var pickup_lift: float = lerpf(0.0, pickup_lift_y, clampf(_pickup_lift_timer / 0.25, 0.0, 1.0))
		# stairs: the body pops up a step, the eyes follow over ~0.12 s (no jolt on every tread)
		_step_smooth = move_toward(_step_smooth, 0.0, maxf(absf(_step_smooth) * 9.0, 0.35) * delta)
		head.position.y = _head_base_y + (bob_offset * 0.25) + pickup_lift + _step_smooth

	# ---- Camera tilt for crouch (with elastic overshoot on uncrouch) --------
	# Tween toward target; if we just uncrouched, play an elastic overshoot.
	if _crouch_overshoot_t >= 0.0:
		_crouch_overshoot_t += delta
		var k: float = clampf(_crouch_overshoot_t / 0.35, 0.0, 1.0)
		# Elastic ease: a small overshoot then settle.
		var elastic: float = 1.0 - pow(2.0, -10.0 * k) * cos(k * TAU * 1.2)
		_crouch_tilt_current = lerpf(_crouch_tilt_target, 0.0, elastic)
		if k >= 1.0:
			_crouch_overshoot_t = -1.0
			_crouch_tilt_current = 0.0
	else:
		_crouch_tilt_current = lerpf(_crouch_tilt_current, _crouch_tilt_target, clampf(8.0 * delta, 0.0, 1.0))
	if head:
		head.rotation.y = 0.0
		head.rotation.z = 0.0
		# Bed/abduction tweens own the head while a cinematic has no follow
		# target. Previously this write fought the tween every frame, producing
		# the repeated up/down snapping during lying down and waking.
		if cine_lock and not _cine_fn.is_valid():
			_pitch = head.rotation.x
		else:
			head.rotation.x = clampf(_pitch + _crouch_tilt_current, deg_to_rad(-88.0), deg_to_rad(88.0))

	# ---- Arms + flashlight sway: kit pose clips + procedural sway ------------
	# Two layers: the arms_rig.glb clips carry the big pose moves (grab/relax);
	# this node-level motion adds breath, walk bob and look-lag on top.
	# Lerp, don't snap. Mouse delta decays each frame so motion is transient.
	_look_delta = _look_delta.lerp(Vector2.ZERO, clamp(8.0 * delta, 0.0, 1.0))
	_vm_idle_t += delta
	var breathe := sin(_vm_idle_t * 1.6) * 0.0022
	var walk_amp: float = clampf(bob_speed_scale, 0.0, 1.8)
	# the arms move with the body's own step clock (_bob_time) and grow with speed: a walk is a small sway, a sprint
	# pumps the torch arm forward/back and down on each footfall (not a fixed loop that ignores how fast you go)
	var run_k: float = clampf((bob_speed_scale - 1.0) / 0.8, 0.0, 1.0) if is_on_floor() else 0.0
	_vm_run_k = lerpf(_vm_run_k, run_k, clampf(6.0 * delta, 0.0, 1.0))
	# [P2-10] Reduce Motion: calm = 0 (off) .. 1 (full). Scales the bob, breath, spring lag, tremor and flinch together.
	var calm := _arm_motion_scale()
	var bob_sway := Vector3(
		cos(_bob_time) * (0.005 + 0.010 * _vm_run_k) * walk_amp,
		sin(_bob_time) * 0.006 * walk_amp + breathe - absf(sin(_bob_time)) * 0.012 * _vm_run_k,
		sin(_bob_time) * 0.022 * _vm_run_k
	) * calm
	_spring_look_lag(delta, calm)
	var look_sway := Vector3(_arm_lag.x, _arm_lag.y, 0.0)
	var tremor := _fear_tremor(calm)
	if arms:
		var hold_lag := Vector3(0.0, sin(_vm_idle_t * 1.35 + 0.9) * 0.0018 * calm, 0.0)
		var weapon_offset := Vector3(0,-.03,-.18) if weapon_raised else Vector3.ZERO
		var flinch_off := Vector3.ZERO
		if _flinch_t > 0.0:
			_flinch_t = maxf(0.0, _flinch_t - delta)
			var fk := _flinch_t / FLINCH_TIME
			flinch_off = Vector3(0.0, 0.045, 0.1) * fk * fk * calm   # up and back toward the face, easing out
		arms.position = arms.position.lerp(_arms_base_pos + weapon_offset + bob_sway + look_sway + hold_lag + flinch_off + tremor, clamp((28.0 if _flinch_t > 0.0 else 10.0) * delta, 0.0, 1.0))
	if flashlight_model:
		var model_sway := bob_sway * 1.15 + look_sway * 1.35
		# held in the hand (bone attachment): the hand already carries every motion - adding sway here made the torch
		# drift in a loop inside a still fist. Only a camera-mounted torch (no arms rig) sways on its own.
		if flashlight_model.get_parent() is BoneAttachment3D:
			model_sway = Vector3.ZERO
		# Snap-and-spring: after F is pressed the model rotates up briefly, then springs back.
		if _flashlight_snap_timer > 0.0:
			_flashlight_snap_timer -= delta
			var snap_k: float = clampf(_flashlight_snap_timer / 0.05, 0.0, 1.0)
			var snap_rot: float = deg_to_rad(flashlight_snap_deg) * snap_k
			flashlight_model.position = flashlight_model.position.lerp(_flashlight_model_base_pos + model_sway, clamp(12.0 * delta, 0.0, 1.0))
			flashlight_model.rotation.x = _flashlight_model_base_rot.x + snap_rot
		else:
			flashlight_model.position = flashlight_model.position.lerp(_flashlight_model_base_pos + model_sway, clamp(12.0 * delta, 0.0, 1.0))
			flashlight_model.rotation.x = _flashlight_model_base_rot.x

	# ---- Camera offset composition (shake + interact push + hide slide) -----
	# Shake: random small jitter that decays each frame.
	var shake_offset: Vector3 = Vector3.ZERO
	if _flashlight_shake_timer > 0.0 or _sprint_cooldown_timer > 0.0 or _breath_blur_t > 0.0:
		var amt: float = feedback_shake_amount
		if _sprint_cooldown_timer > 0.0:
			amt *= 2.5
		if _breath_blur_t > 0.0:
			amt *= 1.5
		shake_offset = Vector3(
			randf_range(-amt, amt),
			randf_range(-amt, amt),
			randf_range(-amt, amt)
		)
		_flashlight_shake_timer = maxf(0.0, _flashlight_shake_timer - delta)
	if camera and not _in_hide and not _hide_transitioning:
		# [20 Nov bug hunt] the feedback shake (torch click, winded after a sprint, breath) and the interact lean-in
		# were computed and never applied; the shake respects the screen-shake / reduce-motion settings
		if not A11y.screen_shake_enabled or A11y.reduce_motion:
			shake_offset = Vector3.ZERO
		camera.position = Vector3(_lean_offset, 0, 0) + shake_offset + _camera_offset

	# ---- Crosshair pulse tween ----------------------------------------------
	if _crosshair_pulse_t >= 0.0:
		_crosshair_pulse_t += delta
		var pk: float = clampf(_crosshair_pulse_t / crosshair_pulse_time, 0.0, 1.0)
		# Triangle wave: 0 -> 1 -> 0.
		var tri: float = 1.0 - absf(pk * 2.0 - 1.0)
		var scale_v: float = lerpf(1.0, crosshair_pulse_peak, tri)
		if _crosshair:
			_crosshair.scale = Vector2.ONE * scale_v
		if pk >= 1.0:
			_crosshair_pulse_t = -1.0
			if _crosshair:
				_crosshair.scale = Vector2.ONE

	# ---- Pickup lift / freeze decay -----------------------------------------
	if _pickup_lift_timer > 0.0:
		_pickup_lift_timer = maxf(0.0, _pickup_lift_timer - delta)
	if _freeze_timer > 0.0:
		_freeze_timer = maxf(0.0, _freeze_timer - delta)

	# ---- Hiding-spot slide transition ---------------------------------------
	if _hide_transitioning:
		_hide_transition_t += delta
		var hk: float = clampf(_hide_transition_t / _hide_transition_dur, 0.0, 1.0)
		# Cubic ease in/out for the slide.
		var eased: float
		if hk < 0.5:
			eased = 4.0 * hk * hk * hk
		else:
			eased = 1.0 - pow(-2.0 * hk + 2.0, 3.0) * 0.5
		var cam := head.get_node_or_null("Camera3D") as Camera3D
		if cam:
			var from_xf: Transform3D = _hide_orig_camera_xform if not _hide_transition_out else _hide_target_xform
			var to_xf: Transform3D = _hide_target_xform if not _hide_transition_out else _hide_orig_camera_xform
			cam.global_transform = from_xf.interpolate_with(to_xf, eased)
		if hk >= 1.0:
			_hide_transitioning = false
			_in_hide = not _hide_transition_out

	# ---- Flashlight flicker when the Guest is near (cheap dread) -------------
	if flashlight and is_flashlight_on():
		_update_flashlight_origin()
		var guest_node: Node3D = _cached_guest
		var flicker_target: float = _flashlight_base_energy
		if is_instance_valid(guest_node) and not A11y.reduce_flashing:
			var dist: float = global_position.distance_to(guest_node.global_position)
			if dist < 6.0:
				# Closer = more chaotic flicker.
				var chaos: float = clamp(1.0 - (dist / 6.0), 0.0, 1.0)
				flicker_target = _flashlight_base_energy * randf_range(0.7, 1.0) - chaos * randf_range(0.0, 0.4)
		# [21 Nov] a wall a metre away burned to a flat white disc with a hard rim (phone renderer: no beam pattern there):
		# the torch eases down as the surface it hits comes close, the way a camera's exposure would
		flicker_target *= _torch_near_k(delta)
		# Smooth toward target so it doesn't strobe purely per-frame jitter; story cuts (torch_scale < 1) are hard, not eased.
		if torch_scale < 0.999:
			flashlight.light_energy = flicker_target * torch_scale
		else:
			flashlight.light_energy = lerp(flashlight.light_energy, flicker_target, clamp(15.0 * delta, 0.0, 1.0))

	# ---- Immersion (look speed / lean / footstep bump / breath / heartbeat) --
	# Layered on TOP of whatever the controller authored above. Immersion
	# writes head.rotation.z and camera.position itself, so any final values
	# from the systems above (bob, hide slide, shake) become the "base" we
	# compose on top of.
	if immersion != null and camera != null and head != null and not cine_lock and not seated:
		var ctx: Object = immersion.call("make_context")
		ctx.is_sprinting = is_sprinting
		ctx.is_crouching = is_crouching
		ctx.is_on_floor = is_on_floor()
		ctx.velocity = velocity
		ctx.speed_walk = walk_speed
		ctx.sprint_multiplier = sprint_multiplier
		# Exertion: 0 when stamina is full, climbs as it drains; heavy breath
		# (sprint_cooldown) also drives it to ~1.0.
		var exertion: float = 1.0 - clampf(_stamina / maxf(stamina_max, 0.01), 0.0, 1.0)
		if _sprint_cooldown_timer > 0.0:
			exertion = maxf(exertion, 0.85)
		ctx.exertion = clampf(exertion, 0.0, 1.0)
		ctx.footstep_event = _footstep_event_pending
		_footstep_event_pending = false
		immersion.update(delta, ctx, camera.position, head.rotation)

## [20 Nov perf] the prompt's target refreshes at 15 Hz (a ray, a sphere cast and line-of-sight rays every frame on a phone
## CPU); pressing interact still runs the live check (_try_interact), so actions stay exact.
var _prompt_target: Object = null
var _prompt_ms := -100000

func _get_current_prompt() -> String:
	var now := Time.get_ticks_msec()
	if now - _prompt_ms >= 66 or (_prompt_target != null and not is_instance_valid(_prompt_target)):
		_prompt_ms = now
		_prompt_target = _interact_target()
	var collider: Object = _prompt_target if is_instance_valid(_prompt_target) else null
	if collider != null:
		return "[E] " + (collider as Interactable).get_prompt()
	return ""

func get_interaction_prompt() -> String:
	return _get_current_prompt()

## Points both player body (yaw) and head/camera (pitch) at target_pos
func look_at_target(target_pos: Vector3) -> void:
	var flat_target := Vector3(target_pos.x, global_position.y, target_pos.z)
	if flat_target.distance_to(global_position) > 0.05:
		look_at(flat_target, Vector3.UP)
	if head:
		var eye_pos: Vector3 = head.global_position
		var diff: Vector3 = target_pos - eye_pos
		var dist_horizontal: float = Vector2(diff.x, diff.z).length()
		if dist_horizontal > 0.01:
			var target_pitch: float = atan2(diff.y, dist_horizontal)
			_pitch = clampf(target_pitch, deg_to_rad(-85.0), deg_to_rad(85.0))
			head.rotation.x = _pitch
			head.rotation.y = 0.0
			head.rotation.z = 0.0

func _try_interact() -> void:
	var collider: Object = _interact_target()
	if collider != null:
		hands_needed.emit()
		# Camera push-forward feels like leaning into the action.
		_camera_offset.z = -interact_push_z
		var push_tween := create_tween()
		push_tween.tween_property(self, "_camera_offset:z", 0.0, interact_push_time)\
			.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		# Crosshair pulse — confirms the action visually.
		_crosshair_pulse_t = 0.0
		# Pickup detection: the prompt begins with "Pick up" (set in
		# pickup_item.gd). This avoids tight coupling to that script.
		var prompt_text: String = (collider as Interactable).get_prompt()
		if prompt_text.begins_with("Pick up") or prompt_text.begins_with("Read") or (collider as Object).has_meta("hand_reach"):
			_freeze_timer = pickup_freeze_time
			_pickup_lift_timer = 0.25
			# Free-hand grab reach (kit clip) — the light-side hand keeps the
			# beam; settle back into the hold pose after the clip plays out.
			_play_arms_clip(VM_FREE_HAND_CLIP, 0.15)
			get_tree().create_timer(1.1).timeout.connect(_pickup_settle_back)
		(collider as Interactable).interact()

# --- Exploration safety net ------------------------------------------------------------------------------------------
# Players poke into every corner. Remember the last place we stood safely on real floor; if the body ever falls out of the
# world (a gap in the collision, a drop off the map) or is wedged in the air with the stick held, put it back there.
const FALL_LIMIT := 9.0          # metres below the last safe spot = out of the world
const WEDGE_SECONDS := 4.0
var _safe_pos := Vector3.INF
var _safe_t := 0.0
var _wedge_t := 0.0
var _wedge_from := Vector3.ZERO

func _safety_net(delta: float, direction: Vector3) -> void:
	if seated or cine_lock:
		return
	_safe_t -= delta
	if is_on_floor():
		_wedge_t = 0.0
		if _safe_t <= 0.0 and get_floor_normal().y > 0.8:
			_safe_pos = global_position
			_safe_t = 0.5
	elif _safe_pos != Vector3.INF:
		if global_position.y < _safe_pos.y - FALL_LIMIT:
			_return_to_safe("fell out of the world")
			return
		if direction.length() > 0.1 and absf(velocity.y) < 0.05:
			if _wedge_t == 0.0:
				_wedge_from = global_position
			_wedge_t += delta
			if _wedge_t > WEDGE_SECONDS and global_position.distance_to(_wedge_from) < 0.15:
				_return_to_safe("wedged off the floor")
		else:
			_wedge_t = 0.0


func _return_to_safe(why: String) -> void:
	print("[Safety] %s at %s -> back to %s" % [why, str(global_position.snapped(Vector3(0.01, 0.01, 0.01))), str(_safe_pos.snapped(Vector3(0.01, 0.01, 0.01)))])
	global_position = _safe_pos + Vector3(0, 0.05, 0)
	velocity = Vector3.ZERO
	_wedge_t = 0.0


## Story moves (catches, respawns, cut-scenes) make the new spot the safe one at once.
func reset_safe_spot() -> void:
	_safe_pos = global_position
	_safe_t = 0.5


func _physics_process(delta: float) -> void:
	# Window glance: detect windows by scanning the "window" group and
	# checking whether any window Node3D is in front of the camera within
	# a moderate angle. The windows are MeshInstance3D quads (no collider),
	# so we can't reuse interact_ray's is_colliding() for this — we use a
	# simple dot-product LOS test against the camera forward.
	var cam: Camera3D = camera
	if cam:
		var fwd: Vector3 = -cam.global_transform.basis.z
		var origin: Vector3 = cam.global_position
		var windows: Array[Node] = _cached_windows
		for w in windows:
			if not is_instance_valid(w) or not (w is Node3D):
				continue
			var wn: Node3D = w as Node3D
			var to_w: Vector3 = wn.global_position - origin
			var d: float = to_w.length()
			if d < 0.5 or d > 6.0:
				continue
			var dot: float = fwd.normalized().dot(to_w.normalized())
			if dot < 0.92:
				continue
			if Game and Game.has_method("get_cutscenes"):
				var cs: Node = Game.call("get_cutscenes")
				if cs != null and cs.has_method("notify_window_glance"):
					cs.call("notify_window_glance", wn)
			break
	# Seated at table / cinematic camera: body frozen.
	if seated or cine_lock:
		velocity = Vector3.ZERO
		# seated, the hands still work: "Take a bite", "Stand up" (the interact check below was never reached, so the
		# dinner bite prompt did nothing - playtest 16 Nov)
		# [20 Nov bug hunt] not while a note / keypad is up: the E that closes it also used the thing under the crosshair
		if seated and not cine_lock and Input.is_action_just_pressed("interact") and not Game.is_ui_open():
			_try_interact()
		return
	# Hide-spot transition: don't move the body, only animate the camera.
	if _hide_transitioning or _in_hide:
		velocity.x = 0
		velocity.z = 0
		move_and_slide()
		return

	# Pickup freeze: brief lock so the lift reads.
	if _freeze_timer > 0.0:
		velocity.x = 0
		velocity.z = 0
		move_and_slide()
		return

	# Freeze while a note/tape/keypad is on screen
	if Game.is_ui_open():
		velocity.x = 0
		velocity.z = 0
		move_and_slide()
		return

	# 1. Apply gravity (only when airborne) + jump
	if not is_on_floor():
		velocity.y -= gravity * delta
	else:
		# Accessibility: Hold (default) requires the key to be pressed this
		# frame; Toggle flips state on just_pressed and remembers it.
		var want_jump: bool
		if _accessibility_jump_toggle:
			want_jump = _jump_toggled_on
			if Input.is_action_just_pressed("jump"):
				_jump_toggled_on = not _jump_toggled_on
				want_jump = _jump_toggled_on
			# Auto-clear the latch once airborne so a single toggle doesn't
			# keep jumping forever.
			if _jump_toggled_on and velocity.y > 0.0:
				_jump_toggled_on = false
		else:
			want_jump = Input.is_action_just_pressed("jump")
		if want_jump:
			velocity.y = jump_velocity
		else:
			# On floor: zero out vertical velocity (no downward push!)
			velocity.y = 0.0

	# 2. Check Crouch Input (Supports 'crouch' action or 'C' key)
	var crouch_pressed: bool = _movement_intent("crouch", A11y.crouch_toggle)
	# C.4: stay crouched while something solid is overhead (no standing up into a ceiling / furniture).
	if not crouch_pressed and is_crouching and not has_standing_headroom():
		crouch_pressed = true
	var crouch_changed: bool = crouch_pressed != is_crouching
	is_crouching = crouch_pressed

	# 3. Check Sprint Input (Supports 'sprint' action or 'Shift' key)
	#    Forced to walk if stamina cooldown is active.
	# Stamina by difficulty (developer, 16 Nov): none on Practice and Normal; Hard 8 s, Nightmare 5 s of sprint.
	var tank := stamina_for_difficulty()
	if tank <= 0.0:
		_stamina = stamina_max   # unlimited: the bar stays full and hidden
		_sprint_cooldown_timer = 0.0
	elif not is_equal_approx(stamina_max, tank):
		_stamina = _stamina / maxf(stamina_max, 0.01) * tank
		stamina_max = tank
	# After running out you may sprint again once a fifth of the tank is back (it was a fixed 5 s lock-out).
	if _sprint_cooldown_timer > 0.0 and _stamina >= stamina_max * 0.2:
		_sprint_cooldown_timer = 0.0
	var can_sprint: bool = _sprint_cooldown_timer <= 0.0
	var sprint_pressed: bool = _movement_intent("sprint", A11y.sprint_toggle) and not is_crouching and can_sprint
	is_sprinting = sprint_pressed and _get_input_dir().length_squared() > 0.01

	# 4. Stamina: drain while sprinting, recover while walking.
	if is_sprinting:
		# Ending E (The Long Night) tracking — first sprint disqualifies
		# the pacifist-run ending for this night. Game is the autoload, so
		# the typeof guard is enough to make this safe in tests / headless.
		if typeof(Game) != TYPE_NIL and Game != null and Game.has_method("notify_sprint"):
			Game.notify_sprint()
		_stamina_recovery_wait = STAMINA_RECOVERY_DELAY
		if tank > 0.0:
			_stamina = maxf(0.0, _stamina - delta)
		if _stamina <= 0.0:
			# Forced cooldown — can't sprint for stamina_cooldown_duration.
			if _sprint_cooldown_timer <= 0.0:
				_play_body_variant("stumble", 2, -11.0)
			_sprint_cooldown_timer = stamina_cooldown_duration
			is_sprinting = false
			_movement_latches["sprint"] = false
		# Heavy breathing when the bar gets low.
		if _stamina < stamina_max - stamina_heavy_breath_at:
			_heavy_breath_timer -= delta
			if _heavy_breath_timer <= 0.0:
				# FearBreath (fear_breath.gd) already breathes harder when he is out of breath: a second breath on a
				# timer on top of it doubled every breath. Only without it does the stamina breath play.
				if get_tree().root.find_child("FearBreath", true, false) == null:
					_play_heavy_breath()
				_heavy_breath_timer = stamina_breath_interval
			_breath_blur_t = 1.0
		else:
			_breath_blur_t = maxf(0.0, _breath_blur_t - delta * 0.5)
	else:
		_stamina_recovery_wait = maxf(0.0, _stamina_recovery_wait - delta)
		if _stamina_recovery_wait <= 0.0:
			_stamina = minf(stamina_max, _stamina + delta * (1.5 if is_crouching else 1.0))
		_breath_blur_t = maxf(0.0, _breath_blur_t - delta * 0.5)
	if _sprint_cooldown_timer > 0.0:
		_sprint_cooldown_timer = maxf(0.0, _sprint_cooldown_timer - delta)
		_breath_blur_t = maxf(_breath_blur_t, 0.8)

	# T007-01: pre-exhaustion telegraph. The heartbeat cue scales with how far below the
	# warning line we are, so the speed loss is announced before it arrives.
	var ratio: float = clampf(_stamina / maxf(stamina_max, 0.001), 0.0, 1.0)
	if ratio < stamina_warn_ratio:
		var depth: float = clampf(1.0 - (ratio / maxf(stamina_warn_ratio, 0.001)), 0.0, 1.0)
		_stamina_warn_t -= delta
		if _stamina_warn_t <= 0.0:
			_stamina_warn_t = lerpf(stamina_warn_interval, stamina_warn_interval_fast, depth)
			# Reuses the existing generated heartbeat + wall reflection; no new asset.
			if Audio != null and Audio.has_method("play_heartbeat_with_reflection"):
				Audio.play_heartbeat_with_reflection(global_position,
					stamina_warn_volume_db, lerpf(1.0, stamina_warn_pitch_max, depth))
	else:
		_stamina_warn_t = 0.0

	# 5. Calculate Current Speed
	# T007-01: the sprint bonus bleeds off across the warning band (and through
	# the collapse into cooldown) instead of snapping to walk speed in one frame.
	var sprint_eff_target: float = 0.0
	if is_sprinting and not is_crouching:
		sprint_eff_target = clampf(ratio / maxf(stamina_warn_ratio, 0.001), 0.0, 1.0)
	_sprint_efficiency = move_toward(_sprint_efficiency, sprint_eff_target,
		delta / maxf(stamina_cliff_ease_time, 0.05))
	var current_speed: float = walk_speed
	if is_crouching:
		current_speed *= crouch_multiplier
	elif is_sprinting or _sprint_efficiency > 0.001:
		current_speed *= 1.0 + (sprint_multiplier - 1.0) * _sprint_efficiency

	# 6. Handle Crouch Smooth Height & Capsule Resize + tilt change
	if crouch_changed:
		_play_body_variant("cloth_crouch", 3, -17.0)
		# Picking an uncrouch transition: play an elastic overshoot on the tilt.
		if not is_crouching:
			_crouch_overshoot_t = 0.0
		else:
			_crouch_overshoot_t = -1.0
		_crouch_tilt_target = crouch_tilt_x if is_crouching else 0.0
	_handle_crouch_transition(delta)

	# 7. Read 2D Movement Input Vector (keyboard + mobile joystick)
	var input_dir: Vector2 = _get_input_dir()

	# 8. Convert to 3D World Direction relative to Player orientation
	var direction: Vector3 = (transform.basis * Vector3(input_dir.x, 0, input_dir.y)).normalized()

	# 8b. Direction brake — if we're moving fast in one direction and the player
	#     presses a strongly opposing direction, bleed off the existing velocity
	#     before applying the new one. This is the "person, not a camera" feel.
	if direction != Vector3.ZERO:
		var horiz_vel := Vector2(velocity.x, velocity.z)
		var horiz_dir := Vector2(direction.x, direction.z)
		if horiz_vel.length() > 0.1 and horiz_dir.length() > 0.1:
			var dot_v: float = horiz_vel.normalized().dot(horiz_dir.normalized())
			if dot_v < direction_brake_threshold:
				velocity.x *= direction_brake_factor
				velocity.z *= direction_brake_factor

	# 9. Apply Horizontal Velocity with smooth Acceleration / Deceleration
	if direction != Vector3.ZERO:
		velocity.x = move_toward(velocity.x, direction.x * current_speed, acceleration * current_speed * delta)
		velocity.z = move_toward(velocity.z, direction.z * current_speed, acceleration * current_speed * delta)
	else:
		velocity.x = move_toward(velocity.x, 0.0, deceleration * walk_speed * delta)
		velocity.z = move_toward(velocity.z, 0.0, deceleration * walk_speed * delta)

	# 10. Perform Physics Movement & Collision Resolution
	var y_before: float = global_position.y
	var was_floor: bool = is_on_floor()
	if not was_floor:
		_air_time += delta
		_air_vy_peak = minf(_air_vy_peak, velocity.y)
	move_and_slide()
	if not was_floor and is_on_floor() and (_air_time > 0.16 or _air_vy_peak < -2.4):
		_play_landing_sound()
	if is_on_floor():
		_air_time = 0.0
		_air_vy_peak = 0.0
	# going down stairs the floor snap drops the body a tread at a time: let the eyes glide down instead
	var dy: float = global_position.y - y_before
	if was_floor and is_on_floor() and dy < -0.05 and dy > -0.4:
		_step_smooth = clampf(_step_smooth - dy, 0.0, 0.4)
	_apply_step_up(delta, direction)
	_safety_net(delta, direction)

	# 10b. Interact with whatever we're looking at
	if Input.is_action_just_pressed("interact"):
		_try_interact()

	# 10c. Throw / drop the held item (only meaningful when something is held)
	if Input.is_action_just_pressed("throw"):
		# Throw-action dispatch: if the crosshair is on a breakable, break it
		# instead of throwing the held item. Throwable objects take
		# priority only when nothing breakable is targeted.
		if not _try_break():
			_try_throw()
	if Input.is_action_just_pressed("drop"):
		_try_drop()

	# 11. Handle Footstep Cadence / Sound Trigger — synced to head-bob peak.
	_handle_footsteps(delta)

func _handle_crouch_transition(delta: float) -> void:
	var target_head_y: float = seated_head_y if seated else (crouching_head_height if is_crouching else standing_head_height)
	# Write only to _head_base_y; _process composes the final head.position.y
	# (so the head-bob offset can coexist with crouch).
	_head_base_y = move_toward(_head_base_y, target_head_y, crouch_transition_speed * delta)

	# Dynamically resize capsule collider if available
	if collision_shape and collision_shape.shape is CapsuleShape3D:
		var capsule: CapsuleShape3D = collision_shape.shape as CapsuleShape3D
		var target_height: float = crouching_capsule_height if is_crouching else standing_capsule_height
		capsule.height = move_toward(capsule.height, target_height, crouch_transition_speed * delta)
		# Keep capsule base aligned to floor
		collision_shape.position.y = capsule.height * 0.5

var _last_bob_sin: float = 0.0

func _handle_footsteps(_delta: float) -> void:
	# Footsteps now fire from the head-bob clock in _process (same phase as the camera dip). Kept for the old callers.
	return
	if not is_on_floor():
		return

	var horizontal_speed: float = Vector2(velocity.x, velocity.z).length()
	if horizontal_speed <= 0.35:
		step_cycle_distance = 0.0
		return

	step_cycle_distance += horizontal_speed * _delta

	var target_dist: float = 1.9      # slower, heavier cadence (~1.5 steps/s at a walk)
	if is_sprinting:
		target_dist = 1.5
	elif is_crouching:
		target_dist = 2.2

	if step_cycle_distance >= target_dist:
		step_cycle_distance -= target_dist
		_play_footstep_sound()

const MAX_STEP_HEIGHT: float = 0.32
var _step_smooth := 0.0

func _apply_step_up(_delta: float, wish_dir: Vector3 = Vector3.ZERO) -> void:
	if not is_on_floor():
		return
	var move_dir := wish_dir if wish_dir.length_squared() > 0.01 else Vector3(velocity.x, 0.0, velocity.z)
	if move_dir.length_squared() < 0.01:
		return
	if get_slide_collision_count() == 0:
		return

	var space := get_world_3d().direct_space_state
	var dir_norm := move_dir.normalized()

	# Cast forward from foot level to detect threshold/step
	var side := dir_norm.cross(Vector3.UP).normalized() * capsule_radius * 0.7
	var lateral := Vector3.ZERO
	var hit_low := {}
	for off in [Vector3.ZERO, side, -side]:
		var foot_pos: Vector3 = global_position + Vector3(0.0, 0.08, 0.0) + off
		var ray_low := PhysicsRayQueryParameters3D.create(foot_pos, foot_pos + dir_norm * (capsule_radius + 0.22), 1)
		ray_low.exclude = [get_rid()]
		hit_low = space.intersect_ray(ray_low)
		if not hit_low.is_empty():
			lateral = off
			break
	if hit_low.is_empty():
		return

	# Cast forward from step clearance height to confirm open space above
	var top_pos := global_position + Vector3(0.0, MAX_STEP_HEIGHT + 0.05, 0.0) + lateral
	var top_target := top_pos + dir_norm * (capsule_radius + 0.22)
	var ray_high := PhysicsRayQueryParameters3D.create(top_pos, top_target, 1)
	var hit_high := space.intersect_ray(ray_high)
	if not hit_high.is_empty():
		return # Blocked higher up, it's a full wall

	# Cast downward to find the exact step surface
	var down_target := top_target - Vector3(0.0, MAX_STEP_HEIGHT + 0.10, 0.0)
	var ray_down := PhysicsRayQueryParameters3D.create(top_target, down_target, 1)
	var hit_down := space.intersect_ray(ray_down)
	if not hit_down.is_empty():
		var step_h: float = hit_down["position"].y - global_position.y
		if step_h > 0.02 and step_h <= MAX_STEP_HEIGHT and (hit_down["normal"] as Vector3).y > 0.7:
			global_position.y += step_h + 0.02
			global_position += dir_norm * 0.06
			_step_smooth = clampf(_step_smooth - (step_h + 0.02), -0.4, 0.0)

var _last_heavy_breath_ms: int = -100000
var _air_time: float = 0.0
var _air_vy_peak: float = 0.0
var _was_holding_breath: bool = false
var _ambient_breath_t: float = 3.5
var _last_body_take: Dictionary = {}

func _load_ogg_cached(path: String) -> AudioStream:
	if not _step_streams.has(path):
		_step_streams[path] = load(path) if ResourceLoader.exists(path) else null
	return _step_streams[path] as AudioStream

func _play_body_variant(stem: String, count: int, db: float, pitch_spread: float = 0.04) -> void:
	var pick: int = randi() % count
	var prev: int = int(_last_body_take.get(stem, -1))
	if count > 1 and pick == prev:
		pick = (pick + 1 + (randi() % (count - 1))) % count
	_last_body_take[stem] = pick
	var p: String = "res://assets/audio/real/body/%s_%02d.ogg" % [stem, pick + 1]
	var s: AudioStream = _load_ogg_cached(p)
	if s == null:
		return
	var audio_mgr: Node = get_node_or_null("/root/Audio")
	if audio_mgr != null and audio_mgr.has_method("play_sfx_3d"):
		audio_mgr.call("play_sfx_3d", s, global_position, db, randf_range(1.0 - pitch_spread, 1.0 + pitch_spread))
	else:
		Audio.play_sfx(s, db)

func _play_landing_sound() -> void:
	var pick: int = randi() % 4
	var prev: int = int(_last_body_take.get("landing", -1))
	if pick == prev:
		pick = (pick + 1 + (randi() % 3)) % 4
	_last_body_take["landing"] = pick
	var p: String = "res://assets/audio/footsteps/landing/land_%02d.ogg" % [pick + 1]
	var s: AudioStream = _load_ogg_cached(p)
	if s == null:
		return
	var audio_mgr: Node = get_node_or_null("/root/Audio")
	if audio_mgr != null and audio_mgr.has_method("play_sfx_3d"):
		audio_mgr.call("play_sfx_3d", s, global_position, -10.0, randf_range(0.96, 1.04))
	else:
		Audio.play_sfx(s, -10.0)

func _play_heavy_breath() -> void:
	# never two breaths on top of each other (the gasp, the stamina breath and cutscenes all call this)
	var now: int = Time.get_ticks_msec()
	if now - _last_heavy_breath_ms < 1800:
		return
	_last_heavy_breath_ms = now
	var is_exh: bool = _breath_exhausted or _sprint_cooldown_timer > 0.0 or (stamina_max > 0.0 and _stamina < stamina_max * 0.35)
	_play_body_variant("breath_exhausted" if is_exh else "breath_scared", 3, -13.0 if is_exh else -15.0)


## Recorded footsteps per surface, gait, and stairs; never same take twice, +/-4% pitch.
const STEP_DIR := "res://assets/audio/sfx/footsteps/footstep_%s_%03d.ogg"
const AudioMix := preload("res://scripts/audio/audio_mix.gd")
var _step_streams: Dictionary = {}
var _last_step_take: Dictionary = {}

func _footstep_surface() -> String:
	if global_position.y < -1.0:
		return "cellar_stone"
	var q: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(global_position + Vector3(0, 0.3, 0), global_position - Vector3(0, 0.6, 0), 1)
	q.exclude = [get_rid()]
	var h: Dictionary = get_world_3d().direct_space_state.intersect_ray(q)
	if h.is_empty():
		return "wood_upstairs" if global_position.y > 3.0 else "wood"
	var col: Object = h.get("collider")
	var shape_name: String = ""
	if col is CollisionObject3D and h.has("shape"):
		var owner_id: int = (col as CollisionObject3D).shape_find_owner(int(h["shape"]))
		var owner_node: Object = (col as CollisionObject3D).shape_owner_get_owner(owner_id)
		if owner_node is Node:
			shape_name = String((owner_node as Node).name)
	var n: String = (shape_name + " " + (String((col as Node).name) if col is Node else "")).to_lower()
	if n.contains("stair"):
		return "stairs"
	if n.contains("cellar") or n.contains("basement"):
		return "cellar_stone"
	if n.contains("gravel") or n.contains("drive") or n.contains("track") or n.contains("forest"):
		return "wet" if _wet_outside("gravel") else "gravel"
	if n.contains("porch") or n.contains("road") or n.contains("step") or n.contains("concrete") or n.contains("pave"):
		return "wet" if _wet_outside("concrete") else "concrete"
	if n.contains("mud"):
		return "wet" if _wet_outside("mud") else "mud"
	if n.contains("ground") or n.contains("grass") or n.contains("lawn") or n.contains("garden"):
		return "wet" if _wet_outside("grass") else "grass"
	if n.contains("rug") or n.contains("carpet") or n.contains("bed"):
		return "carpet"
	if n.contains("tile") or n.contains("patio") or n.contains("bath") or n.contains("kitchen") or n.contains("pisina") or n.contains("bano") or n.contains("cocina"):
		var in_bath: bool = global_position.y >= 2.2 and global_position.x < 3.5 and global_position.z < -8.0
		return "wet_tile" if in_bath else ("wet" if _wet_outside("tile") else "tile")
	return "wood_upstairs" if global_position.y > 3.0 else "wood"


func _wet_outside(surface: String) -> bool:
	return surface in ["concrete", "grass", "tile", "gravel", "mud"] and bool(Engine.get_meta("storm_active", false)) \
		and not bool(Engine.get_meta("storm_in_car", false)) \
		and String(Engine.get_meta("storm_area", "outside")) == "outside" and global_position.y > -1.0


const STEP_SET := "res://assets/audio/footsteps/%s/%s_%02d.ogg"

func _footstep_stream() -> AudioStream:
	var surface: String = _footstep_surface()
	if surface == "stairs":
		var spick: int = randi() % 6
		var sprev: int = int(_last_step_take.get("stairs", -1))
		if spick == sprev:
			spick = (spick + 1 + (randi() % 5)) % 6
		var spath: String = "res://assets/audio/footsteps/stairs/stair_%02d.ogg" % [spick + 1]
		var ss: AudioStream = _load_ogg_cached(spath)
		if ss != null:
			_last_step_take["stairs"] = spick
			return ss
		surface = "wood"
	var kind: String = "crouch" if is_crouching else ("run" if is_sprinting else "step")
	var count: int = 3 if (is_crouching or is_sprinting) else 6
	var key: String = "%s_%s" % [surface, kind]
	var pick: int = randi() % count
	var prev: int = int(_last_step_take.get(key, -1))
	if pick == prev:
		pick = (pick + 1 + (randi() % (count - 1))) % count
	var new_path: String = STEP_SET % [surface, kind, pick + 1]
	var s: AudioStream = _load_ogg_cached(new_path)
	if s != null:
		_last_step_take[key] = pick
		return s
	return RecordedSFX.footstep(surface)


func _play_footstep_sound() -> void:
	var state_label: String = "Walk"
	var loudness: float = 0.6
	var vol_db: float = AudioMix.db("footsteps.walk", -12.0)
	if is_crouching:
		state_label = "Crouch"
		loudness = 0.2
		vol_db = AudioMix.db("footsteps.crouch", -19.0)
	elif is_sprinting:
		state_label = "Sprint"
		loudness = 1.0
		vol_db = AudioMix.db("footsteps.sprint", -7.0)
	Game.emit_noise(global_position, loudness)
	var audio_mgr: Node = get_node_or_null("/root/Audio")
	var pitch_jit: float = randf_range(0.96, 1.04)
	if audio_mgr != null and audio_mgr.has_method("play_sfx_3d"):
		audio_mgr.call("play_sfx_3d", _footstep_stream(), global_position, vol_db, pitch_jit)
	elif audio_mgr != null and audio_mgr.has_method("play_footstep"):
		audio_mgr.play_footstep(global_position, _footstep_stream(), vol_db)
	_footstep_event_pending = true
	if OS.is_debug_build():
		print("[Footstep Audio]: Player stepped (", state_label, " at ", vol_db, " dB)")

# ------------------------------------------------------------------
# Public API for HidingSpot to coordinate a slide-in / slide-out.
# These are called from hiding_spot.gd (owned by another agent), but we
# expose them here so the slide animation is owned by player_controller.
# ------------------------------------------------------------------

## Begin a hide enter transition. Player is frozen during the slide.
func begin_hide_enter(target_global_xform: Transform3D) -> void:
	_in_hide = false
	_hide_transitioning = true
	_hide_transition_t = 0.0
	_hide_transition_dur = hide_slide_in_time
	_hide_transition_out = false
	var cam := head.get_node_or_null("Camera3D") as Camera3D
	if cam:
		_hide_orig_camera_xform = cam.global_transform
	_hide_target_xform = target_global_xform

## Begin a hide exit transition. Slides back to the camera's original transform.
func begin_hide_exit(target_global_xform: Transform3D) -> void:
	_hide_transitioning = true
	_hide_transition_t = 0.0
	_hide_transition_dur = hide_slide_out_time
	_hide_transition_out = true
	var cam := head.get_node_or_null("Camera3D") as Camera3D
	if cam:
		_hide_target_xform = cam.global_transform
	_hide_orig_camera_xform = target_global_xform

# ------------------------------------------------------------------
# Held-item API (Throw / Drop)
# Interactables (e.g. throwable_item.gd) call hold_item() on pickup; the
# player then owns the "currently held" reference. throw_item() and
# drop_item() are also exposed publicly so any other system (e.g. a scare
# stealing the held item) can fire them.
# ------------------------------------------------------------------

## Returns true if the player is currently holding an item.
func has_held_item() -> bool:
	return held_item_id != ""

## Pick up an item by id. The optional `scene_path` lets the throw / drop
## systems re-spawn the physical representation if the original node was
## freed. Returns true if the pickup succeeded (player was not already
## holding something).
func hold_item(id: String, scene_path: String = "") -> bool:
	if has_held_item():
		# Hands are full — refuse. Callers can surface a "hands full" message.
		return false
	if typeof(Game) != TYPE_NIL and Game != null and Game.has_method("add_item"):
		Game.add_item(id)
	held_item_id = id
	held_item_scene = scene_path
	return true

## Throw action. Spawns a thrown RigidBody in front of the player and clears
## the held slot. No-op if nothing is held.
func _try_throw() -> void:
	throw_item()

## Throw action. If the crosshair is on a Breakable, hit it and return true.
## Returns false so the throw path can take over.
func _try_break() -> bool:
	var collider: Object = _interact_target()
	if collider == null:
		return false
	if not (collider is Interactable):
		return false
	# Lazy class check: any script extending breakable_object.gd qualifies.
	var script: Script = collider.get_script() as Script
	if script == null:
		return false
	var script_path: String = script.resource_path
	if script_path != "res://scripts/interactables/breakable_object.gd":
		return false
	var b: Object = collider
	if b.has_method("try_break_with_held"):
		return b.call("try_break_with_held")
	return false

## Pressed G. Drops a fresh pickup at the player's feet. No-op if nothing
## is held. Items dropped this way do not consume the inventory id.
func _try_drop() -> void:
	drop_item()

## Spawns a thrown physics body in front of the player. Returns true if a
## throw actually happened.
func throw_item() -> bool:
	if not has_held_item():
		return false
	if not interact_ray or not camera:
		return false
	# Compute spawn position 0.6m in front of camera so the body doesn't
	# clip into the player capsule on spawn.
	var spawn_origin: Vector3 = camera.global_position - camera.global_transform.basis.z * 0.6
	var forward: Vector3 = -camera.global_transform.basis.z
	var impulse: Vector3 = forward * throw_force + Vector3.UP * throw_upward_bias
	_spawn_thrown_rigidbody(spawn_origin, impulse, held_item_id, held_item_scene)
	# Throw noise — a thrown object is loud.
	if typeof(Game) != TYPE_NIL and Game != null and Game.has_method("emit_noise"):
		Game.emit_noise(spawn_origin, 0.55)
	if typeof(Game) != TYPE_NIL and Game != null and Game.has_method("show_message"):
		Game.show_message("Thrown.", 1.0)
	# Clear the held slot. We deliberately do NOT remove the id from
	# Game.inventory — throwing is a one-way action, the player no longer
	# has the item in their hands but it exists in the world.
	held_item_id = ""
	held_item_scene = ""
	_update_viewmodel_visibility()
	return true

## Drops the held item in front of the player as a static pickup. Returns
## true if a drop actually happened.
func drop_item() -> bool:
	var to_drop: String = held_item_id
	if to_drop == "":
		if typeof(Game) != TYPE_NIL and Game != null and not Game.inventory.is_empty():
			to_drop = Game.inventory[Game.inventory.size() - 1]
		else:
			return false
	if not camera:
		return false
	var drop_pos: Vector3 = global_position + (-global_transform.basis.z * drop_forward_distance)
	drop_pos.y = global_position.y + 0.1
	_spawn_dropped_pickup(drop_pos, to_drop)
	if typeof(Game) != TYPE_NIL and Game != null:
		Game.remove_item(to_drop)
		var dname: String = Game.held_item_display_name(to_drop)
		Game.show_message("Dropped: " + (dname if dname != "" else to_drop), 1.5)
		Game.emit_noise(drop_pos, 0.3)
	held_item_id = ""
	held_item_scene = ""
	if typeof(Game) != TYPE_NIL and Game != null and not Game.inventory.is_empty():
		held_item_id = Game.inventory[Game.inventory.size() - 1]
	_update_viewmodel_visibility()
	return true

func _spawn_thrown_rigidbody(origin: Vector3, impulse: Vector3, id: String, scene_path: String) -> void:
	# Prefer the original scene so the thrown object looks like the picked-up
	# version; fall back to a generic cube if the path is gone or missing.
	var body: RigidBody3D = null
	if scene_path != "" and ResourceLoader.exists(scene_path):
		var packed: PackedScene = load(scene_path) as PackedScene
		if packed:
			var inst := packed.instantiate()
			if inst is RigidBody3D:
				body = inst as RigidBody3D
			elif inst is Node3D:
				# Wrap a generic RigidBody3D around the visual if the source
				# wasn't itself a RigidBody.
				body = RigidBody3D.new()
				inst.reparent(body)
				body.add_child(inst)
	if body == null:
		body = _make_generic_throwable()
	# [20 Nov bug hunt] into the level, not the root: on the root it outlived a checkpoint load / quit to title and lay
	# in the next run (picking it up added the item there)
	var _lvl: Node = get_tree().current_scene if get_tree().current_scene != null else get_tree().get_root()
	_lvl.add_child(body)
	body.global_position = origin
	body.apply_impulse(impulse)
	body.set_meta("thrown_id", id)

func _spawn_dropped_pickup(pos: Vector3, id: String) -> void:
	# Spawn a fresh pickup_item so the player can re-pick it up.
	var pickup_script := load("res://scripts/interactables/pickup_item.gd") as Script
	if pickup_script == null:
		return
	var p := StaticBody3D.new()
	p.name = "Dropped_" + id
	p.set_script(pickup_script)
	p.set("item_id", id)
	var dname := id.replace("_", " ").capitalize()
	if typeof(Game) != TYPE_NIL and Game != null:
		var gn: String = Game.held_item_display_name(id)
		if gn != "":
			dname = gn
	p.set("item_name", dname)
	
	# Add physics collision shape so it can be targeted and picked up
	var col := CollisionShape3D.new()
	col.name = "Collision"
	var box := BoxShape3D.new()
	box.size = Vector3(0.4, 0.4, 0.4)
	col.shape = box
	p.add_child(col)
	
	# Inherit the held scene if we know it, so dropping restores visuals.
	if held_item_scene != "" and ResourceLoader.exists(held_item_scene):
		var packed: PackedScene = load(held_item_scene) as PackedScene
		if packed:
			var visual := packed.instantiate() as Node3D
			if visual:
				p.add_child(visual)
	# [20 Nov bug hunt] into the level, not the root: on the root it outlived a checkpoint load / quit to title and lay
	# in the next run (picking it up added the item there)
	var _lvl: Node = get_tree().current_scene if get_tree().current_scene != null else get_tree().get_root()
	_lvl.add_child(p)
	p.global_position = pos
	# Defer _ready setup so the script's @export defaults and _ready hook
	# run after we've injected item_id via metadata.
	if p.has_method("_ready"):
		p._ready()

func _make_generic_throwable() -> RigidBody3D:
	var body := RigidBody3D.new()
	var mesh := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = Vector3(0.25, 0.25, 0.25)
	mesh.mesh = box
	body.add_child(mesh)
	var col := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = box.size
	col.shape = shape
	body.add_child(col)
	return body


var _movement_latches: Dictionary = {"crouch": false, "sprint": false}
var _stamina_recovery_wait: float = 0.0
var _mobile_controls_active: bool = false
var holding_breath: bool = false
var breath_remaining: float = 8.0
var _breath_recovery: float = 0.0
var _breath_exhausted: bool = false
var _last_back_tap: int = -1000
var _turn_tween: Tween = null
var _lean_offset: float = 0.0
var _world_cache_wait: float = 0.0
var _cached_windows: Array[Node] = []
var _cached_guest: Node3D = null
var _torch_quality_wait: float = 0.0

func _movement_intent(action: String, toggle: bool) -> bool:
	if not toggle or _mobile_controls_active:
		_movement_latches[action] = false
		return Input.is_action_pressed(action)
	if Input.is_action_just_pressed(action):
		_movement_latches[action] = not bool(_movement_latches[action])
	return bool(_movement_latches[action])

func quick_turn() -> void:
	if cine_lock or seated or hidden_in_spot or Game.is_ui_open() or get_tree().paused:
		return
	if _turn_tween != null and _turn_tween.is_running():
		return
	_turn_tween = create_tween()
	_turn_tween.tween_property(self, "rotation:y", rotation.y + PI, 0.18).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)

func _tick_survival_controls(delta: float) -> void:
	_world_cache_wait -= delta
	if _world_cache_wait <= 0.0:
		_world_cache_wait = 0.5
		_cached_guest = get_tree().get_first_node_in_group("guest") as Node3D
		_cached_windows = get_tree().get_nodes_in_group("window")
	_torch_quality_wait -= delta
	if flashlight != null and _torch_quality_wait <= 0.0:
		_torch_quality_wait = 0.5
		var gfx: Script = preload("res://scripts/systems/graphics_settings.gd")
		var cfg: Dictionary = gfx.load_cfg()
		var tier: int = int(cfg.get("preset", 2))
		flashlight.shadow_enabled = int(cfg.get("shadows", 2)) > 0 and tier != 0 and not (gfx.is_mobile() and tier == 1)
		if _spill != null:
			_spill.shadow_enabled = false
	var blocked: bool = cine_lock or (seated and not hidden_in_spot) or Game.is_ui_open() or get_tree().paused
	if not blocked and Input.is_action_just_pressed("quick_turn"):
		quick_turn()
	if not blocked and not _mobile_controls_active and Input.is_action_just_pressed("ui_down"):
		var now_ms: int = Time.get_ticks_msec()
		if now_ms - _last_back_tap < 280:
			quick_turn()
			_last_back_tap = -1000
		else:
			_last_back_tap = now_ms
	var held: bool = not blocked and hidden_in_spot and Input.is_action_pressed("hold_breath")
	if not held:
		_breath_exhausted = false
	_breath_recovery = maxf(0.0, _breath_recovery - delta)
	holding_breath = held and not _breath_exhausted and _breath_recovery <= 0.0 and breath_remaining > 0.0
	if holding_breath and not _was_holding_breath:
		var bs: AudioStream = _load_ogg_cached("res://assets/audio/real/body/breath_hold.ogg")
		if bs != null:
			Audio.play_sfx(bs, -14.0)
	elif _was_holding_breath and not holding_breath and not _breath_exhausted and breath_remaining > 0.05:
		var br: AudioStream = _load_ogg_cached("res://assets/audio/real/body/breath_release.ogg")
		if br != null:
			Audio.play_sfx(br, -14.0)
	_was_holding_breath = holding_breath
	if holding_breath:
		breath_remaining = maxf(0.0, breath_remaining - delta)
		if breath_remaining <= 0.0:
			holding_breath = false
			_was_holding_breath = false
			_breath_exhausted = true
			_breath_recovery = 3.0
			_play_heavy_breath()
			Game.emit_noise(global_position, 0.55)
			Game.show_message(I18N.t("You gasp for air."), 1.5)
	elif not held and _breath_recovery <= 0.0:
		breath_remaining = minf(8.0, breath_remaining + delta * 1.6)
	# Ambient calm / scared breath state when not holding breath and not overlapped
	if not holding_breath and not cine_lock:
		_ambient_breath_t -= delta
		if _ambient_breath_t <= 0.0:
			var scared: bool = hidden_in_spot or bool(Engine.get_meta("blackout_active", false))
			_ambient_breath_t = randf_range(4.5, 7.0) if scared else randf_range(5.5, 8.0)
			# [20 Nov] no breath at all while calm; a quiet scared one when hiding / in the blackout
			if scared and (Time.get_ticks_msec() - _last_heavy_breath_ms) >= 2200:
				_play_body_variant("breath_scared", 3, -26.0)
	var lean_target: float = 0.0
	# E keeps its nearby interaction, Q keeps throw while carrying an object.
	if not blocked and not hidden_in_spot and not _mobile_controls_active:
		if Input.is_action_pressed("lean_left") and not has_held_item():
			lean_target -= 0.18
		if Input.is_action_pressed("lean_right") and _get_current_prompt() == "":
			lean_target += 0.18
	if absf(lean_target) > 0.001 and head != null:
		var start: Vector3 = head.global_position
		var finish: Vector3 = start + global_basis.x * lean_target
		var query: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(start, finish, collision_mask)
		query.exclude = [get_rid()]
		var hit: Dictionary = get_world_3d().direct_space_state.intersect_ray(query)
		if not hit.is_empty():
			lean_target = signf(lean_target) * maxf(0.0, start.distance_to(hit.position) - 0.08)
	_lean_offset = move_toward(_lean_offset, lean_target, delta * 1.2)
	if head != null and not _hide_transitioning:
		head.rotation.z = -_lean_offset * 0.25 * A11y.motion_scale()

