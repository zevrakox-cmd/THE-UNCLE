extends CanvasLayer

## MobileControls - Clean Granny-style touch controls for Android/iOS.
## Shows only on touch devices. On desktop the script self-deletes.
##
## Layout (4 primary controls):
##   - Bottom-Left: Virtual Joystick (movement)
##   - Top-Left: PAUSE button
##   - Bottom-Right: INTERACT (Hand) button - highlights when prompt visible
##   - Bottom-Right: CROUCH button
##   - Bottom-Right: LIGHT (Flashlight) button
##
## No onboarding "?" panel, no quick-menu clutter, no Jump/Sprint buttons.

@export var joystick_radius: float = 100.0
@export var look_sensitivity: float = 0.0025
@export var swipe_threshold: float = 32.0
@export var tap_max_duration: float = 0.35
@export var swipe_impulse_scale: float = 6.0
@export var gyro_sensitivity: float = 0.6
@export var gyro_smoothing: float = 0.18
@export var haptic_max_amplitude: float = 1.0

# --- Swipe-to-look state -----------------------------------------------------
var _touch_start_pos: Vector2 = Vector2.ZERO
var _touch_start_time: float = 0.0
var _last_swipe_impulse: Vector2 = Vector2.ZERO
var _swipe_impulse_decay: float = 4.0

# --- Tap-to-interact state ---------------------------------------------------
var _pending_tap_pos: Vector2 = Vector2.ZERO
var _pending_tap_time: float = 0.0
var _is_potential_tap: bool = false

# --- Gyroscope state ---------------------------------------------------------
var _gyro_enabled: bool = false
var _gyro_target: Vector2 = Vector2.ZERO
var _gyro_current: Vector2 = Vector2.ZERO

# --- UI nodes ----------------------------------------------------------------
var _stick_bg: ColorRect
var _stick_knob: ColorRect
var _btn_interact: TextureButton
var _btn_crouch: TextureButton
var _btn_light: TextureButton
var _btn_pause: TextureButton
var _right_zone: ColorRect

var _stick_id: int = -1
var _look_id: int = -1
var _stick_center: Vector2

# Track the interact button so we can pulse/highlight it when a prompt is active
var _interact_pulse_tween: Tween = null


func _ready() -> void:
	# Only show on actual touch devices. On a desktop, FEATURE_TOUCHSCREEN
	# can still return true (some trackpads / Wacom), so also gate on OS name.
	var is_mobile := OS.get_name() == "Android" or OS.get_name() == "iOS"
	if not is_mobile and not DisplayServer.is_touchscreen_available():
		queue_free()
		return

	_build_ui()
	_init_gyroscope()

	# Re-apply large-buttons scaling if the player already had it on
	if typeof(A11y) != TYPE_NIL and A11y != null and "large_buttons" in A11y and A11y.large_buttons:
		_apply_large_buttons(true)

	# Listen for A11y settings changes
	if typeof(A11y) != TYPE_NIL and A11y != null and A11y.has_signal("settings_changed"):
		A11y.settings_changed.connect(_on_a11y_changed)

	# Watch Game._prompt visibility to pulse the interact button
	if typeof(Game) != TYPE_NIL and Game != null:
		call_deferred("_start_prompt_watch")


func _on_a11y_changed() -> void:
	if typeof(A11y) != TYPE_NIL and A11y != null and "large_buttons" in A11y:
		_apply_large_buttons(A11y.large_buttons)


func _start_prompt_watch() -> void:
	# Poll every frame in _process to check Game._prompt.visible
	pass


func _build_ui() -> void:
	# ============================================================
	# BOTTOM-LEFT: Virtual Joystick (movement)
	# ============================================================
	_stick_bg = ColorRect.new()
	_stick_bg.name = "StickBG"
	_stick_bg.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	_stick_bg.offset_left = 30.0
	_stick_bg.offset_top = -30.0 - joystick_radius * 2
	_stick_bg.offset_right = 30.0 + joystick_radius * 2
	_stick_bg.offset_bottom = -30.0
	_stick_bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_stick_bg.color = Color(0.2, 0.2, 0.2, 0.38)  # semi-transparent
	add_child(_stick_bg)

	_stick_knob = ColorRect.new()
	_stick_knob.name = "StickKnob"
	_stick_knob.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	_stick_knob.offset_left = 30.0 + joystick_radius - 50.0
	_stick_knob.offset_top = -30.0 - joystick_radius * 2 + 50.0
	_stick_knob.offset_right = 30.0 + joystick_radius + 50.0
	_stick_knob.offset_bottom = -30.0 - joystick_radius * 2 + 150.0
	_stick_knob.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_stick_knob.color = Color(0.7, 0.7, 0.7, 0.5)
	add_child(_stick_knob)

	_stick_center = Vector2(30.0 + joystick_radius, -30.0 - joystick_radius)

	# ============================================================
	# RIGHT ZONE: Look / swipe area (transparent, captures touches)
	# ============================================================
	_right_zone = ColorRect.new()
	_right_zone.name = "RightZone"
	_right_zone.set_anchors_preset(Control.PRESET_FULL_RECT)
	_right_zone.anchor_left = 0.4
	_right_zone.anchor_right = 1.0
	_right_zone.anchor_top = 0.0
	_right_zone.anchor_bottom = 0.7
	_right_zone.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_right_zone.color = Color(0, 0, 0, 0)
	add_child(_right_zone)

	# ============================================================
	# BOTTOM-RIGHT: INTERACT (Hand) button - large, highlights on prompt
	# ============================================================
	_btn_interact = TextureButton.new()
	_btn_interact.name = "BtnInteract"
	_btn_interact.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	_btn_interact.offset_left = -140.0
	_btn_interact.offset_right = -30.0
	_btn_interact.offset_top = -150.0
	_btn_interact.offset_bottom = -40.0
	_btn_interact.modulate = Color(1, 1, 1, 0.55)
	_btn_interact.button_down.connect(_press_interact)
	_btn_interact.button_up.connect(_release_interact)
	_add_touch_button_bg(_btn_interact, 55)
	var interact_lbl := Label.new()
	interact_lbl.text = "✋"
	interact_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	interact_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	interact_lbl.add_theme_font_size_override("font_size", 40)
	interact_lbl.add_theme_color_override("font_color", Color(1, 1, 1))
	interact_lbl.set_anchors_preset(Control.PRESET_FULL_RECT)
	interact_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_btn_interact.add_child(interact_lbl)
	add_child(_btn_interact)

	# ============================================================
	# BOTTOM-RIGHT: CROUCH button
	# ============================================================
	_btn_crouch = TextureButton.new()
	_btn_crouch.name = "BtnCrouch"
	_btn_crouch.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	_btn_crouch.offset_left = -245.0
	_btn_crouch.offset_right = -159.0
	_btn_crouch.offset_top = -130.0
	_btn_crouch.offset_bottom = -44.0
	_btn_crouch.modulate = Color(1, 1, 1, 0.55)
	_btn_crouch.button_down.connect(_press_crouch)
	_btn_crouch.button_up.connect(_release_crouch)
	_add_touch_button_bg(_btn_crouch, 43)
	var crouch_lbl := Label.new()
	crouch_lbl.text = "CROUCH"
	crouch_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	crouch_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	crouch_lbl.add_theme_font_size_override("font_size", 14)
	crouch_lbl.add_theme_color_override("font_color", Color(1, 1, 1))
	crouch_lbl.set_anchors_preset(Control.PRESET_FULL_RECT)
	crouch_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_btn_crouch.add_child(crouch_lbl)
	add_child(_btn_crouch)

	# ============================================================
	# BOTTOM-RIGHT: LIGHT (Flashlight) button
	# ============================================================
	_btn_light = TextureButton.new()
	_btn_light.name = "BtnLight"
	_btn_light.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	_btn_light.offset_left = -130.0
	_btn_light.offset_right = -44.0
	_btn_light.offset_top = -255.0
	_btn_light.offset_bottom = -169.0
	_btn_light.modulate = Color(1, 1, 1, 0.55)
	_btn_light.button_down.connect(_press_flash)
	_btn_light.button_up.connect(_release_flash)
	_add_touch_button_bg(_btn_light, 43)
	var light_lbl := Label.new()
	light_lbl.text = "LIGHT"
	light_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	light_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	light_lbl.add_theme_font_size_override("font_size", 15)
	light_lbl.add_theme_color_override("font_color", Color(1, 1, 1))
	light_lbl.set_anchors_preset(Control.PRESET_FULL_RECT)
	light_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_btn_light.add_child(light_lbl)
	add_child(_btn_light)

	# ============================================================
	# TOP-LEFT: PAUSE button
	# ============================================================
	_btn_pause = TextureButton.new()
	_btn_pause.name = "BtnPause"
	_btn_pause.set_anchors_preset(Control.PRESET_TOP_LEFT)
	_btn_pause.offset_left = 20.0
	_btn_pause.offset_right = 110.0
	_btn_pause.offset_top = 20.0
	_btn_pause.offset_bottom = 64.0
	_btn_pause.modulate = Color(1, 1, 1, 0.65)
	_btn_pause.pressed.connect(_toggle_pause)
	_add_touch_button_bg(_btn_pause, 8)
	var pause_lbl := Label.new()
	pause_lbl.text = "II PAUSE"
	pause_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	pause_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	pause_lbl.add_theme_font_size_override("font_size", 16)
	pause_lbl.add_theme_color_override("font_color", Color(1, 1, 1))
	pause_lbl.set_anchors_preset(Control.PRESET_FULL_RECT)
	pause_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_btn_pause.add_child(pause_lbl)
	add_child(_btn_pause)


func _add_touch_button_bg(btn: Control, radius: int) -> void:
	var bg := Panel.new()
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.08, 0.08, 0.10, 0.72)
	sb.border_color = Color(0.85, 0.78, 0.62, 0.85)
	sb.set_border_width_all(2)
	sb.set_corner_radius_all(radius)
	bg.add_theme_stylebox_override("panel", sb)
	btn.add_child(bg)


func _press_interact() -> void:
	Input.action_press("interact")
	trigger_haptic(HapticPreset.MEDIUM)


func _release_interact() -> void:
	Input.action_release("interact")


func _press_crouch() -> void:
	Input.action_press("crouch")
	trigger_haptic(HapticPreset.LIGHT)


func _release_crouch() -> void:
	Input.action_release("crouch")


func _press_flash() -> void:
	Input.action_press("flashlight")
	trigger_haptic(HapticPreset.MEDIUM)


func _release_flash() -> void:
	Input.action_release("flashlight")


func _toggle_pause() -> void:
	if typeof(Game) != TYPE_NIL and Game != null and Game.has_method("_toggle_pause"):
		Game._toggle_pause()
	else:
		get_tree().paused = not get_tree().paused
		if get_tree().paused:
			Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)
		else:
			Input.set_mouse_mode(Input.MOUSE_MODE_CAPTURED)
	trigger_haptic(HapticPreset.PAUSE)


func _process(_delta: float) -> void:
	# Joystick movement vector
	if _stick_id != -1:
		var knob_center := _stick_knob.position + Vector2(50, 50)
		var dir := (knob_center - _stick_center) / joystick_radius
		dir = dir.limit_length(1.0)
		var player: Node3D = Game.player
		if player and player.has_method("_set_mobile_input"):
			player._set_mobile_input(dir)

	# Swipe impulse decay
	if _last_swipe_impulse.length_squared() > 0.0001:
		_apply_swipe_impulse(_last_swipe_impulse * _delta)
		_last_swipe_impulse = _last_swipe_impulse.lerp(Vector2.ZERO, clamp(_swipe_impulse_decay * _delta, 0.0, 1.0))
		if _last_swipe_impulse.length_squared() < 0.0001:
			_last_swipe_impulse = Vector2.ZERO

	# Gyroscope-driven look
	if _gyro_enabled:
		_process_gyro_look(_delta)

	# Pulse/highlight interact button when Game._prompt is visible
	_update_interact_button_highlight()


func _update_interact_button_highlight() -> void:
	if _btn_interact == null or not is_instance_valid(_btn_interact):
		return
	var prompt_visible: bool = false
	if typeof(Game) != TYPE_NIL and Game != null:
		var prompt_lbl: Variant = Game.get("_prompt")
		if prompt_lbl and prompt_lbl is Label:
			prompt_visible = (prompt_lbl as Label).visible
	# Pulse the button modulate when prompt is visible
	if prompt_visible:
		if _interact_pulse_tween == null or not _interact_pulse_tween.is_valid():
			_interact_pulse_tween = create_tween().set_loops()
			_interact_pulse_tween.tween_property(_btn_interact, "modulate:a", 1.0, 0.5)
			_interact_pulse_tween.tween_property(_btn_interact, "modulate:a", 0.6, 0.5)
	else:
		if _interact_pulse_tween and _interact_pulse_tween.is_valid():
			_interact_pulse_tween.kill()
			_interact_pulse_tween = null
		_btn_interact.modulate.a = 0.5


func _input(event: InputEvent) -> void:
	if event is InputEventScreenTouch:
		_handle_touch(event)
	elif event is InputEventScreenDrag:
		_handle_drag(event)


func _handle_touch(event: InputEventScreenTouch) -> void:
	if event.pressed:
		if _stick_bg.get_global_rect().has_point(event.position):
			_stick_id = event.index
			_update_knob_pos(event.position)
		elif _look_id == -1:
			_look_id = event.index
			# Start tracking for swipe-to-look + tap-to-interact classification
			_touch_start_pos = event.position
			_touch_start_time = Time.get_ticks_msec() / 1000.0
			_pending_tap_pos = event.position
			_pending_tap_time = _touch_start_time
			_is_potential_tap = true
	else:
		if event.index == _stick_id:
			_stick_id = -1
			_stick_knob.position = _stick_center - Vector2(50, 50)
			var player: Node3D = Game.player
			if player and player.has_method("_set_mobile_input"):
				player._set_mobile_input(Vector2.ZERO)
		if event.index == _look_id:
			var delta_pos: Vector2 = event.position - _touch_start_pos
			var duration: float = (Time.get_ticks_msec() / 1000.0) - _touch_start_time
			# Fast flick → swipe impulse
			if delta_pos.length() > swipe_threshold and duration < 0.5:
				_last_swipe_impulse = delta_pos * swipe_impulse_scale
				_is_potential_tap = false
			# Quick, small release on an interactable → tap to interact
			elif _is_potential_tap and duration <= tap_max_duration and delta_pos.length() < swipe_threshold * 0.6:
				if _try_tap_interact(event.position):
					trigger_haptic(HapticPreset.TAP)
			_look_id = -1
			_is_potential_tap = false


func _handle_drag(event: InputEventScreenDrag) -> void:
	if event.index == _stick_id:
		_update_knob_pos(event.position)
	elif event.index == _look_id:
		var player: Node3D = Game.player
		if player:
			player.rotate_y(-event.relative.x * look_sensitivity)
			var head: Node3D = player.get_node_or_null("Head")
			if head:
				head.rotate_x(-event.relative.y * look_sensitivity)
				head.rotation.x = clamp(head.rotation.x, deg_to_rad(-85.0), deg_to_rad(85.0))
		# Drag beyond swipe threshold disqualifies the gesture from being a tap
		if _is_potential_tap and (event.position - _touch_start_pos).length() > swipe_threshold * 0.6:
			_is_potential_tap = false


func _update_knob_pos(touch_pos: Vector2) -> void:
	var rel := touch_pos - _stick_center
	rel = rel.limit_length(joystick_radius)
	_stick_knob.position = _stick_center + rel - Vector2(50, 50)


# ----------------------------------------------------------------------------
# Feature #1 — Swipe to look
# ----------------------------------------------------------------------------
func _apply_swipe_impulse(impulse: Vector2) -> void:
	var player: Node3D = Game.player
	if player == null:
		return
	var yaw: float = clamp(-impulse.x * look_sensitivity * 60.0, deg_to_rad(-25.0), deg_to_rad(25.0))
	var pitch: float = clamp(-impulse.y * look_sensitivity * 60.0, deg_to_rad(-15.0), deg_to_rad(15.0))
	player.rotate_y(yaw)
	var head: Node3D = player.get_node_or_null("Head")
	if head:
		head.rotate_x(pitch)
		head.rotation.x = clamp(head.rotation.x, deg_to_rad(-85.0), deg_to_rad(85.0))


func add_swipe_impulse(impulse: Vector2) -> void:
	_last_swipe_impulse += impulse


# ----------------------------------------------------------------------------
# Feature #2 — Tap to interact
# ----------------------------------------------------------------------------
func _try_tap_interact(screen_pos: Vector2) -> bool:
	var player: Node3D = Game.player
	if player == null:
		return false
	var camera: Camera3D = get_viewport().get_camera_3d()
	if camera == null:
		return false
	var from: Vector3 = camera.project_ray_origin(screen_pos)
	var to: Vector3 = from + camera.project_ray_normal(screen_pos) * 100.0
	var space: PhysicsDirectSpaceState3D = player.get_world_3d().direct_space_state
	if space == null:
		return false
	var query := PhysicsRayQueryParameters3D.create(from, to)
	query.collide_with_areas = true
	query.collide_with_bodies = true
	query.exclude = [player.get_rid()]
	var hit: Dictionary = space.intersect_ray(query)
	if hit.is_empty():
		return false
	var collider: Object = hit.get("collider")
	if collider == null:
		return false
	if collider.has_method("interact"):
		collider.interact(player)
		return true
	var parent: Node = collider.get_parent()
	while parent != null:
		if parent.has_method("interact"):
			parent.interact(player)
			return true
		parent = parent.get_parent()
	return false


# ----------------------------------------------------------------------------
# Feature #3 — Gyroscope aim
# ----------------------------------------------------------------------------
func _init_gyroscope() -> void:
	if OS.get_name() != "Android" and OS.get_name() != "iOS":
		return
	if not OS.has_feature("mobile"):
		return
	_gyro_enabled = true


func _process_gyro_look(_delta: float) -> void:
	var accel: Vector3 = Input.get_accelerometer()
	if accel == Vector3.ZERO:
		return
	var target: Vector2 = Vector2(-accel.x, accel.y) * gyro_sensitivity
	_gyro_target = target
	_gyro_current = _gyro_current.lerp(_gyro_target, gyro_smoothing)
	if _gyro_current.length_squared() < 0.000001:
		return
	var player: Node3D = Game.player
	if player == null:
		return
	player.rotate_y(_gyro_current.x * _delta)
	var head: Node3D = player.get_node_or_null("Head")
	if head:
		head.rotate_x(_gyro_current.y * _delta)
		head.rotation.x = clamp(head.rotation.x, deg_to_rad(-85.0), deg_to_rad(85.0))


func set_gyroscope_enabled(enabled: bool) -> void:
	_gyro_enabled = enabled
	if enabled:
		trigger_haptic(HapticPreset.SETTING_CHANGE)


func is_gyroscope_enabled() -> bool:
	return _gyro_enabled


# ----------------------------------------------------------------------------
# Feature #4 — Haptic presets
# ----------------------------------------------------------------------------
enum HapticPreset {
	LIGHT,
	MEDIUM,
	HEAVY,
	TAP,
	PAUSE,
	FOOTSTEP,
	SETTING_CHANGE,
}


func trigger_haptic(preset: HapticPreset) -> void:
	if not OS.has_feature("mobile"):
		return
	var duration_ms: int
	var intensity: float
	match preset:
		HapticPreset.LIGHT:
			duration_ms = 10
			intensity = 0.3
		HapticPreset.MEDIUM:
			duration_ms = 20
			intensity = 0.6
		HapticPreset.HEAVY:
			duration_ms = 60
			intensity = clamp(haptic_max_amplitude, 0.0, 1.0)
		HapticPreset.TAP:
			duration_ms = 15
			intensity = 0.5
		HapticPreset.PAUSE:
			duration_ms = 30
			intensity = 0.7
		HapticPreset.FOOTSTEP:
			duration_ms = 8
			intensity = 0.25
		HapticPreset.SETTING_CHANGE:
			duration_ms = 12
			intensity = 0.4
		_:
			duration_ms = 10
			intensity = 0.3
	intensity = clamp(intensity, 0.0, haptic_max_amplitude)
	if OS.has_feature("android"):
		var amp_int := int(round(intensity * 255.0))
		Input.vibrate_handheld(duration_ms, amp_int)
	elif OS.has_feature("ios"):
		Input.vibrate_handheld(duration_ms)
	else:
		Input.vibrate_handheld(duration_ms)


func haptic_for_action(action_name: String) -> void:
	match action_name:
		"interact", "flashlight", "jump":
			trigger_haptic(HapticPreset.MEDIUM)
		"sprint", "crouch":
			trigger_haptic(HapticPreset.LIGHT)
		_:
			trigger_haptic(HapticPreset.MEDIUM)


# ----------------------------------------------------------------------------
# Accessibility — Large Buttons
# ----------------------------------------------------------------------------
func _apply_large_buttons(large: bool) -> void:
	var btn_scale: float = 1.5 if large else 1.0
	for b in [_btn_interact, _btn_crouch, _btn_light, _btn_pause]:
		if is_instance_valid(b):
			b.pivot_offset = b.size * 0.5
			b.scale = Vector2.ONE * btn_scale
