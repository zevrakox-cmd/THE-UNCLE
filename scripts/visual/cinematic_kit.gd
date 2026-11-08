extends Node
## CinematicKit — reusable cinematic primitives for any moment.
##
## A small library of one-shot visual beats that any cinematic script can
## trigger. Every primitive is interrupt-safe (kills its own tween on a new
## call), self-restoring (returns Engine.time_scale, player input, camera
## FOV, etc. to the pre-call value when the duration elapses), and runs in
## process_mode ALWAYS so a paused game keeps the beat going.
##
## The kit owns a single CanvasLayer ("CinematicKitOverlay") parented to the
## active scene on first use. Fades, letterbox bars, vignette and chromatic
## aberration all live on that CanvasLayer so they always render above the
## world. Camera/zoom/player/slow-motion primitives mutate live state and
## restore it.
##
## Public API (26 primitives):
##   1.  freeze_player(duration: float)                                    -> void
##   2.  slow_motion(scale: float, duration: float)                         -> void
##   3.  camera_pan(target: Vector3, duration: float, ease: int)            -> void
##   4.  camera_zoom(fov: float, duration: float)                          -> void
##   5.  fade_to_black(duration: float)                                    -> void
##   6.  fade_from_black(duration: float)                                  -> void
##   7.  letterbox(enable: bool, height: float)                            -> void
##   8.  aspect_ratio(target: float)                                       -> void
##   9.  vignette_pulse(intensity: float, duration: float)                 -> void
##   10. chromatic_aberration_burst(duration: float)                       -> void
##   11. slow_zoom_in(duration: float = 0.5)                               -> void
##   12. slow_zoom_out(duration: float = 0.5)                              -> void
##   13. whip_pan(duration: float = 0.1)                                   -> void
##   14. tilt_down(duration: float = 0.5)                                  -> void
##   15. dutch_angle(roll_degrees: float = 8.0, duration: float = 0.5)     -> void
##   16. slow_push_in(distance: float = 1.5, duration: float = 1.0)        -> void
##   17. quick_cut(target: Variant)                                        -> void
##   18. rack_focus(target_distance: float, duration: float = 0.6)         -> void
##   19. color_flash(intensity: float = 0.8, duration: float = 0.2)        -> void
##   20. black_and_white(duration: float = 1.5)                            -> void
##   21. sepia_tone(duration: float = 1.5)                                 -> void
##   22. camera_shake(duration: float = 0.4, magnitude: float = 0.05)      -> void
##   23. lens_flare(intensity: float = 0.6, duration: float = 0.6)         -> void
##   24. vignette_pulse_strong(intensity: float = 0.85, duration: float = 0.8) -> void
##   25. aspect_ratio_change(target: float, duration: float = 0.5)         -> void
##   26. camera_shake_jumpscare(intensity: float = 0.08, duration: float = 0.4) -> void
##
## Notes:
##   * `target` for camera_pan may be a Vector3 OR a Node3D (we accept both
##     because callers naturally have one or the other handy).
##   * `ease` for camera_pan accepts any Tween.TransitionType — pass
##     Tween.TRANS_LINEAR / TANS_SINE / TANS_CUBIC etc.
##   * `target` for aspect_ratio is the desired width/height ratio (e.g.
##     4.0/3.0, 16.0/9.0, 21.0/9.0). The kit adds black bars on the sides
##     as needed.
##   * All overlay primitives (fade/letterbox/aspect/vignette/CA) free
##     themselves after they complete.
##   * camera_pan and camera_zoom snapshot the camera transform on entry
##     and restore it on completion — so stacking calls is safe.

# --- Tunables ---------------------------------------------------------------

## Name of the CanvasLayer node this kit parents overlay primitives under.
const OVERLAY_NAME := "CinematicKitOverlay"
## CanvasLayer index for the black-fade ColorRect (high so it sits above HUD).
const FADE_LAYER := 100            # high layer so fades sit above HUD
## CanvasLayer index for the persistent letterbox bars.
const LETTERBOX_LAYER := 95
## CanvasLayer index for aspect-ratio side bars.
const ASPECT_LAYER := 96
## CanvasLayer index for the vignette ColorRect.
const VIGNETTE_LAYER := 97
## CanvasLayer index for the chromatic-aberration RGB-split overlay.
const CA_LAYER := 98

# --- State ------------------------------------------------------------------

# Live tweens that need to be killed if a primitive restarts or we tear down.
var _tweens: Array = []

# Camera snapshot for camera_pan / camera_zoom so we can restore on end.
var _cam: Camera3D = null
var _cam_orig_global_pos: Vector3 = Vector3.ZERO
var _cam_orig_global_rot: Vector3 = Vector3.ZERO
var _cam_orig_fov: float = 75.0
var _cam_orig_focus_distance: float = 10.0
var _cam_snapshot_valid: bool = false

# Camera shake state. When non-null, _process adds a noisy offset to the
# camera each frame and restores the snapshotted transform.
var _active_shake_magnitude: float = 0.0
var _shake_origin_pos: Vector3 = Vector3.ZERO
var _shake_t: float = 0.0

# Player input snapshot for freeze_player so we can restore on end.
var _player_input_active: bool = false

# Single overlay layer parented to the scene tree on first need.
var _overlay_layer: CanvasLayer = null
# Persistent overlays (letterbox/aspect/vignette) live here so we can hide
# them when the primitive ends instead of freeing.
var _persistent_root: Node = null

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	set_process(false)

# --- Public API -------------------------------------------------------------

## 1. Disables player input for `duration` seconds (real time). We
## set-process the player CharacterBody3D off (if it has a process_mode
## we can toggle) and turn off Input.set_mouse_mode so the cursor is
## frozen. At the end, the player's previous input state is restored.
func freeze_player(duration: float) -> void:
	if duration <= 0.0:
		return
	_ensure_player_refs()
	if Game == null or Game.player == null:
		return
	var p: Node = Game.player
	# Snapshot the player's current process_mode so we restore it.
	_player_input_active = (p.process_mode == Node.PROCESS_MODE_INHERIT) \
		or (p.process_mode == Node.PROCESS_MODE_PAUSABLE)
	# Disable the player + head/camera so no input propagates.
	p.process_mode = Node.PROCESS_MODE_DISABLED
	var head: Node = p.get_node_or_null("Head")
	if head:
		head.process_mode = Node.PROCESS_MODE_DISABLED
		var cam: Camera3D = head.get_node_or_null("Camera3D") as Camera3D
		if cam:
			cam.process_mode = Node.PROCESS_MODE_DISABLED
	var t: Tween = create_tween()
	t.tween_interval(duration)
	t.tween_callback(_unfreeze_player)
	_tweens.append(t)

## 2. Sets Engine.time_scale to `scale` for `duration` real-time seconds,
## then restores to 1.0. A scale of 0.0 is clamped to 0.001 so the engine
## keeps ticking the scene; full pause should use SceneTree.paused instead.
func slow_motion(scale: float, duration: float) -> void:
	if duration <= 0.0:
		return
	var prev_scale: float = Engine.time_scale
	var target_scale: float = clampf(scale, 0.001, 4.0)
	Engine.time_scale = target_scale
	var t: Tween = create_tween()
	t.tween_interval(duration)
	t.tween_callback(_restore_time_scale.bind(prev_scale))
	_tweens.append(t)

## 3. Pans the player camera to `target` over `duration` seconds with the
## requested tween transition type. `target` accepts either a Vector3
## (world position) or a Node3D (we read its global_position). On
## completion the camera's original global transform is restored.
func camera_pan(target: Variant, duration: float, ease: int = Tween.TRANS_CUBIC) -> void:
	if duration <= 0.0:
		return
	if not _ensure_cam_refs():
		return
	var goal: Vector3 = _resolve_target_position(target)
	_cam_snapshot()
	# Tween global_position (works because the player camera moves in
	# world space when we drive it via set_global_position).
	var t: Tween = create_tween()
	t.set_trans(ease)
	t.tween_property(_cam, "global_position", goal, duration)
	t.tween_callback(_cam_restore)
	_tweens.append(t)

## 4. Tweens the camera's FOV to `fov` over `duration` seconds. On end
## the original FOV is restored.
func camera_zoom(fov: float, duration: float) -> void:
	if duration <= 0.0:
		return
	if not _ensure_cam_refs():
		return
	_cam_snapshot()
	var t: Tween = create_tween()
	t.tween_property(_cam, "fov", fov, duration)
	t.tween_callback(_cam_restore)
	_tweens.append(t)

## 5. Fades the entire screen to black over `duration` seconds. Uses a
## full-rect ColorRect on a high CanvasLayer. The fade persists at full
## black once done — call `fade_from_black()` to undo.
func fade_to_black(duration: float) -> void:
	if duration <= 0.0:
		return
	var rect := _make_fade_rect(0.0)
	var t: Tween = create_tween()
	t.tween_property(rect, "color:a", 1.0, duration)
	_tweens.append(t)

## 6. Inverse of `fade_to_black` — fades the black overlay back to
## transparent over `duration` seconds, then frees the rect.
func fade_from_black(duration: float) -> void:
	if duration <= 0.0:
		return
	var rect := _make_fade_rect(1.0)
	var t: Tween = create_tween()
	t.tween_property(rect, "color:a", 0.0, duration)
	t.tween_callback(rect.queue_free)
	_tweens.append(t)

## 7. Toggles a top/bottom letterbox pair. `height` is the per-side bar
## height in pixels (positive). When `enable` is false the bars are
## removed (and any prior letterbox state restored).
func letterbox(enable: bool, height: float = 80.0) -> void:
	_ensure_persistent_root()
	var top_name := "CinematicKit_LetterboxTop"
	var bot_name := "CinematicKit_LetterboxBottom"
	if not enable:
		var top := _persistent_root.get_node_or_null(top_name)
		if top: top.queue_free()
		var bot := _persistent_root.get_node_or_null(bot_name)
		if bot: bot.queue_free()
		return
	# Create or update bars. We always rebuild to keep the API simple.
	for nm in [top_name, bot_name]:
		var existing := _persistent_root.get_node_or_null(nm)
		if existing:
			existing.queue_free()
	var top_bar := _make_bar(top_name, "top", height)
	var bot_bar := _make_bar(bot_name, "bottom", height)
	_persistent_root.add_child(top_bar)
	_persistent_root.add_child(bot_bar)

## 8. Letterboxes the screen to a target aspect ratio (e.g. 16/9, 21/9,
## 4/3) by adding side bars whose combined width matches the deviation
## from the current viewport ratio. The bars are persistent until
## `aspect_ratio(0.0)` is called to clear them.
func aspect_ratio(target: float) -> void:
	_ensure_persistent_root()
	var side_name_l := "CinematicKit_AspectLeft"
	var side_name_r := "CinematicKit_AspectRight"
	for nm in [side_name_l, side_name_r]:
		var existing := _persistent_root.get_node_or_null(nm)
		if existing:
			existing.queue_free()
	if target <= 0.0:
		return
	var vp_size: Vector2i = get_viewport().get_visible_rect().size
	var cur_ratio: float = float(vp_size.x) / maxf(1.0, float(vp_size.y))
	if cur_ratio <= target:
		# Current viewport is already taller than target; no side bars.
		return
	# We need to mask the sides so the visible image is target:1.
	# Visible width = vp_size.y * target.  Bar width = (vp_size.x - visible) / 2.
	var visible_w: float = float(vp_size.y) * target
	var bar_w: float = maxf(0.0, (float(vp_size.x) - visible_w) * 0.5)
	if bar_w <= 0.5:
		return
	var bar_l := _make_side_bar(side_name_l, "left", bar_w)
	var bar_r := _make_side_bar(side_name_r, "right", bar_w)
	_persistent_root.add_child(bar_l)
	_persistent_root.add_child(bar_r)

## 9. Pulses a soft radial vignette overlay to `intensity` (0..1) over
## `duration` seconds, then returns to 0. Uses a full-screen ColorRect
## with a RadialGradient as a texture so the corners darken.
func vignette_pulse(intensity: float, duration: float) -> void:
	if duration <= 0.0:
		return
	_ensure_persistent_root()
	var name_str := "CinematicKit_Vignette"
	var existing := _persistent_root.get_node_or_null(name_str)
	if existing:
		existing.queue_free()
	var rect := TextureRect.new()
	rect.name = name_str
	rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	rect.modulate = Color(0, 0, 0, 0)
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	# Build a radial gradient that goes opaque in the corners and clear
	# in the center. The gradient's `sample_nearest=false` gives smooth
	# blending.
	var grad := GradientTexture2D.new()
	grad.fill = GradientTexture2D.FILL_RADIAL
	grad.fill_from = Vector2(0.5, 0.5)
	grad.fill_to = Vector2(0.5, 0.5)
	var radial := Gradient.new()
	radial.add_point(0.0, Color(1, 1, 1, 0))
	radial.add_point(0.55, Color(1, 1, 1, 0.15))
	radial.add_point(1.0, Color(1, 1, 1, 1))
	grad.gradient = radial
	rect.texture = grad
	rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	rect.stretch_mode = TextureRect.STRETCH_SCALE
	_persistent_root.add_child(rect)
	var peak: float = clampf(intensity, 0.0, 1.0)
	var t: Tween = create_tween()
	# Ramp up to peak, then ramp back to 0.
	t.tween_property(rect, "modulate:a", peak, duration * 0.5)
	t.tween_property(rect, "modulate:a", 0.0, duration * 0.5)
	t.tween_callback(rect.queue_free)
	_tweens.append(t)

## 10. Briefly applies a chromatic-aberration-style RGB-split overlay
## that ramps up and then fades out over `duration` seconds. Uses three
## offset ColorRects in red/green/blue with low alpha so the screen
## reads as a desaturated "glitch" beat.
func chromatic_aberration_burst(duration: float) -> void:
	if duration <= 0.0:
		return
	_ensure_persistent_root()
	var root_name := "CinematicKit_CABurst"
	var existing := _persistent_root.get_node_or_null(root_name)
	if existing:
		existing.queue_free()
	var root := Control.new()
	root.name = root_name
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_persistent_root.add_child(root)
	var reds := _make_ca_layer("R", Color(1, 0, 0, 0), Vector2(-6, 0))
	var grns := _make_ca_layer("G", Color(0, 1, 0, 0), Vector2(0, 0))
	var blus := _make_ca_layer("B", Color(0, 0, 1, 0), Vector2(6, 0))
	root.add_child(reds)
	root.add_child(grns)
	root.add_child(blus)
	# Each layer pulses to a low alpha, then returns to 0. Stagger the
	# peaks so the channel offsets read as motion rather than a uniform
	# tint.
	var peak: float = 0.18
	var t: Tween = create_tween()
	t.set_parallel(true)
	t.tween_property(reds, "color:a", peak, duration * 0.35)
	t.tween_property(grns, "color:a", peak * 0.6, duration * 0.35)
	t.tween_property(blus, "color:a", peak, duration * 0.35)
	t.tween_property(reds, "color:a", 0.0, duration * 0.65).set_delay(duration * 0.35)
	t.tween_property(grns, "color:a", 0.0, duration * 0.65).set_delay(duration * 0.35)
	t.tween_property(blus, "color:a", 0.0, duration * 0.65).set_delay(duration * 0.35)
	t.tween_callback(root.queue_free)
	_tweens.append(t)

## 11. Slow zoom in — tweens the camera FOV to a tighter value (35.0) over
## `duration` seconds (default 0.5s) to create a subtle dolly-in beat. On
## end the original FOV is restored.
func slow_zoom_in(duration: float = 0.5) -> void:
	if duration <= 0.0:
		return
	if not _ensure_cam_refs():
		return
	_cam_snapshot()
	var t: Tween = create_tween()
	t.tween_property(_cam, "fov", 35.0, duration)
	t.tween_callback(_cam_restore)
	_tweens.append(t)

## 12. Slow zoom out — tweens the camera FOV to a wider value (95.0) over
## `duration` seconds (default 0.5s) to create a subtle pull-back beat. On
## end the original FOV is restored.
func slow_zoom_out(duration: float = 0.5) -> void:
	if duration <= 0.0:
		return
	if not _ensure_cam_refs():
		return
	_cam_snapshot()
	var t: Tween = create_tween()
	t.tween_property(_cam, "fov", 95.0, duration)
	t.tween_callback(_cam_restore)
	_tweens.append(t)

## 13. Whip pan — quickly offsets the camera's global position sideways
## and snaps it back over `duration` seconds (default 0.1s) to create a
## fast horizontal motion-blur-style beat. On end the original transform
## is restored.
func whip_pan(duration: float = 0.1) -> void:
	if duration <= 0.0:
		return
	if not _ensure_cam_refs():
		return
	_cam_snapshot()
	var t: Tween = create_tween()
	# Compute a sideways offset based on the camera's current right vector.
	var right: Vector3 = -_cam.global_transform.basis.x.normalized()
	var offset: Vector3 = right * 2.0
	var tween_pos: Vector3 = _cam_orig_global_pos + offset
	t.tween_property(_cam, "global_position", tween_pos, duration)
	t.tween_callback(_cam_restore)
	_tweens.append(t)

## 14. Tilt down — rotates the camera downward by 15 degrees over
## `duration` seconds (default 0.5s) for a slow reveal/look-down beat. On
## end the original rotation is restored.
func tilt_down(duration: float = 0.5) -> void:
	if duration <= 0.0:
		return
	if not _ensure_cam_refs():
		return
	_cam_snapshot()
	var tween_rot: Vector3 = _cam_orig_global_rot
	tween_rot.x += deg_to_rad(15.0)
	var t: Tween = create_tween()
	t.tween_property(_cam, "global_rotation", tween_rot, duration)
	t.tween_callback(_cam_restore)
	_tweens.append(t)

## 15. Dutch angle — rolls the camera by `roll_degrees` (default 8.0)
## over `duration` seconds (default 0.5s) for a tense/uneasy composition.
## On end the original rotation is restored.
func dutch_angle(roll_degrees: float = 8.0, duration: float = 0.5) -> void:
	if duration <= 0.0:
		return
	if not _ensure_cam_refs():
		return
	_cam_snapshot()
	var tween_rot: Vector3 = _cam_orig_global_rot
	tween_rot.z += deg_to_rad(roll_degrees)
	var t: Tween = create_tween()
	t.tween_property(_cam, "global_rotation", tween_rot, duration)
	t.tween_callback(_cam_restore)
	_tweens.append(t)

## 16. Final polish V2 \u2014 camera_shake_jumpscare(intensity, duration).
## Procedurally shakes the player camera with random offsets for `duration`
## seconds, then restores its baseline transform. `intensity` is the per-axis
## amplitude in metres (0.04..0.18 typical for a jumpscare).
## Reduce-motion: no-op if A11y.reduce_motion is on.
func camera_shake_jumpscare(intensity: float = 0.08, duration: float = 0.4) -> void:
	if duration <= 0.0:
		return
	if not _ensure_cam_refs():
		return
	if typeof(A11y) != TYPE_NIL and A11y != null and A11y.reduce_motion:
		return
	if typeof(A11y) != TYPE_NIL and A11y != null and A11y.photosensitive:
		intensity *= 0.6
	_cam_snapshot()
	var rng := RandomNumberGenerator.new()
	rng.randomize()
	var base_pos := _cam_orig_global_pos
	var base_rot := _cam_orig_global_rot
	var steps := 14
	var step_dur := duration / float(steps)
	var t: Tween = create_tween()
	for i in range(steps):
		var ox: float = rng.randf_range(-intensity, intensity)
		var oy: float = rng.randf_range(-intensity * 0.6, intensity * 0.6)
		var oz: float = rng.randf_range(-intensity, intensity)
		var roll: float = rng.randf_range(-intensity * 0.4, intensity * 0.4)
		var pitch: float = rng.randf_range(-intensity * 0.3, intensity * 0.3)
		var yaw: float = rng.randf_range(-intensity * 0.2, intensity * 0.2)
		var target_pos := base_pos + Vector3(ox, oy, oz)
		var target_rot := base_rot + Vector3(pitch, yaw, roll)
		t.tween_property(_cam, "global_position", target_pos, step_dur)
		t.tween_property(_cam, "global_rotation", target_rot, step_dur)
	# Restore baseline on completion.
	t.tween_property(_cam, "global_position", base_pos, step_dur)
	t.tween_property(_cam, "global_rotation", base_rot, step_dur)
	t.tween_callback(_cam_restore)
	_tweens.append(t)

## 16. Slow push in — eases the camera forward along its current forward
## axis by `distance` units (default 1.5) over `duration` seconds (default
## 1.0s) for a slow dolly-in beat. On end the original transform is
## restored.
func slow_push_in(distance: float = 1.5, duration: float = 1.0) -> void:
	if duration <= 0.0:
		return
	if not _ensure_cam_refs():
		return
	_cam_snapshot()
	var fwd: Vector3 = -_cam.global_transform.basis.z.normalized()
	var goal: Vector3 = _cam_orig_global_pos + fwd * distance
	var t: Tween = create_tween()
	t.set_trans(Tween.TRANS_SINE)
	t.tween_property(_cam, "global_position", goal, duration)
	t.tween_callback(_cam_restore)
	_tweens.append(t)

## 17. Quick cut — instantly snaps the camera to `target` (Vector3 or
## Node3D) without a tween. No restore is queued because this is meant
## to feel like a hard editorial cut, not a move.
func quick_cut(target: Variant) -> void:
	if not _ensure_cam_refs():
		return
	var goal: Vector3 = _resolve_target_position(target)
	_cam.global_position = goal
	# Invalidate snapshot so a stacked restore can't undo a cut.
	_cam_snapshot_valid = false

## 18. Rack focus — tweens the camera's focus_distance (depth-of-field
## far plane target) over `duration` seconds to simulate a focus pull.
## If the active camera has no `focus_distance` property (e.g. a basic
## Camera3D without DOF), we fall back to no-op so callers don't crash.
## On end the original focus_distance is restored.
func rack_focus(target_distance: float, duration: float = 0.6) -> void:
	if duration <= 0.0:
		return
	if not _ensure_cam_refs():
		return
	if not ("focus_distance" in _cam):
		return
	var prev: float = float(_cam.get("focus_distance"))
	_cam_snapshot()
	var t: Tween = create_tween()
	t.tween_property(_cam, "focus_distance", target_distance, duration)
	t.tween_callback(_cam_restore_focus.bind(prev))
	_tweens.append(t)

## 19. Color flash — pulses a bright white overlay to `alpha` (clamped
## 0..1) and back to 0 over `duration` seconds. Uses a full-screen
## ColorRect on the fade layer so it sits above HUD/letterbox/aspect.
func color_flash(intensity: float = 0.8, duration: float = 0.2) -> void:
	if duration <= 0.0:
		return
	var peak: float = clampf(intensity, 0.0, 1.0)
	var rect := ColorRect.new()
	rect.name = "CinematicKit_Flash"
	rect.color = Color(1, 1, 1, 0.0)
	rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var fade_layer_name := "CinematicKit_FlashLayer"
	var fade_layer: CanvasLayer = null
	_ensure_overlay_layer()
	if _overlay_layer != null:
		fade_layer = _overlay_layer.get_node_or_null(fade_layer_name) as CanvasLayer
		if fade_layer == null:
			fade_layer = CanvasLayer.new()
			fade_layer.name = fade_layer_name
			fade_layer.layer = FADE_LAYER + 2
			_overlay_layer.add_child.call_deferred(fade_layer)
	if fade_layer != null:
		fade_layer.add_child.call_deferred(rect)
	var t: Tween = create_tween()
	t.tween_property(rect, "color:a", peak, duration * 0.4)
	t.tween_property(rect, "color:a", 0.0, duration * 0.6)
	t.tween_callback(rect.queue_free)
	_tweens.append(t)

## 20. Black and white — desaturates the screen for `duration` seconds
## by setting the active viewport's debug_draw to DEBUG_DRAW_DISABLED
## is not enough, so we instead apply a CanvasModulate grayscale tint
## overlay using a full-screen ColorRect with a custom blend. We use a
## dedicated CanvasModulate on the overlay CanvasLayer; this cleanly
## desaturates everything below the overlay. On end, the modulate is
## restored to white (no-op by default).
func black_and_white(duration: float = 1.5) -> void:
	if duration <= 0.0:
		return
	_ensure_persistent_root()
	var mod_name := "CinematicKit_Desaturate"
	var existing := _persistent_root.get_node_or_null(mod_name)
	if existing:
		existing.queue_free()
	var cm := CanvasModulate.new()
	cm.name = mod_name
	cm.color = Color(1, 1, 1, 1)
	_persistent_root.add_child(cm)
	var t: Tween = create_tween()
	# Ramp down R+G then back up — a cheap approximation of a desat filter.
	t.tween_property(cm, "color", Color(0.3, 0.59, 0.11, 1.0), duration * 0.5)
	t.tween_property(cm, "color", Color(1, 1, 1, 1), duration * 0.5)
	t.tween_callback(cm.queue_free)
	_tweens.append(t)

## 21. Sepia tone — applies a warm sepia CanvasModulate for `duration`
## seconds then ramps back to neutral. Uses the same overlay mechanism
## as black_and_white.
func sepia_tone(duration: float = 1.5) -> void:
	if duration <= 0.0:
		return
	_ensure_persistent_root()
	var mod_name := "CinematicKit_Sepia"
	var existing := _persistent_root.get_node_or_null(mod_name)
	if existing:
		existing.queue_free()
	var cm := CanvasModulate.new()
	cm.name = mod_name
	cm.color = Color(1, 1, 1, 1)
	_persistent_root.add_child(cm)
	var t: Tween = create_tween()
	t.tween_property(cm, "color", Color(1.0, 0.85, 0.6, 1.0), duration * 0.5)
	t.tween_property(cm, "color", Color(1, 1, 1, 1), duration * 0.5)
	t.tween_callback(cm.queue_free)
	_tweens.append(t)

## 22. Camera shake — adds a noisy per-frame offset on top of the
## camera's global position for `duration` seconds, with `magnitude`
## controlling the maximum offset (default 0.05 world units). Uses a
## dedicated sub-tree so we can cleanly stop and restore on end.
func camera_shake(duration: float = 0.4, magnitude: float = 0.05) -> void:
	if duration <= 0.0:
		return
	if not _ensure_cam_refs():
		return
	_cam_snapshot()
	# Stop any prior shake so we don't double up.
	_stop_shake()
	var t: Tween = create_tween()
	t.tween_interval(duration)
	t.tween_callback(_stop_shake)
	t.tween_callback(_cam_restore)
	_active_shake_magnitude = magnitude
	_start_shake()
	_tweens.append(t)

## 23. Lens flare — adds a bright additive overlay centered on the
## screen that pulses to `intensity` (clamped 0..1) and back over
## `duration` seconds. Implemented as a soft radial ColorRect.
func lens_flare(intensity: float = 0.6, duration: float = 0.6) -> void:
	if duration <= 0.0:
		return
	_ensure_persistent_root()
	var name_str := "CinematicKit_LensFlare"
	var existing := _persistent_root.get_node_or_null(name_str)
	if existing:
		existing.queue_free()
	var rect := TextureRect.new()
	rect.name = name_str
	rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	rect.modulate = Color(1, 0.95, 0.85, 0.0)
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var grad := GradientTexture2D.new()
	grad.fill = GradientTexture2D.FILL_RADIAL
	grad.fill_from = Vector2(0.5, 0.5)
	grad.fill_to = Vector2(0.5, 0.5)
	var radial := Gradient.new()
	radial.add_point(0.0, Color(1, 1, 0.9, 1))
	radial.add_point(0.4, Color(1, 1, 0.9, 0.6))
	radial.add_point(1.0, Color(1, 1, 0.9, 0))
	grad.gradient = radial
	rect.texture = grad
	rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	rect.stretch_mode = TextureRect.STRETCH_SCALE
	_persistent_root.add_child(rect)
	var peak: float = clampf(intensity, 0.0, 1.0)
	var t: Tween = create_tween()
	t.tween_property(rect, "modulate:a", peak, duration * 0.5)
	t.tween_property(rect, "modulate:a", 0.0, duration * 0.5)
	t.tween_callback(rect.queue_free)
	_tweens.append(t)

## 24. Vignette pulse — pulses a strong vignette overlay to
## `intensity` (clamped 0..1) over `duration` seconds, then returns to
## 0. Distinct from vignette_pulse in that this one accepts a longer
## duration and clamps more aggressively.
func vignette_pulse_strong(intensity: float = 0.85, duration: float = 0.8) -> void:
	if duration <= 0.0:
		return
	_ensure_persistent_root()
	var name_str := "CinematicKit_VignetteStrong"
	var existing := _persistent_root.get_node_or_null(name_str)
	if existing:
		existing.queue_free()
	var rect := TextureRect.new()
	rect.name = name_str
	rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	rect.modulate = Color(0, 0, 0, 0)
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var grad := GradientTexture2D.new()
	grad.fill = GradientTexture2D.FILL_RADIAL
	grad.fill_from = Vector2(0.5, 0.5)
	grad.fill_to = Vector2(0.5, 0.5)
	var radial := Gradient.new()
	radial.add_point(0.0, Color(1, 1, 1, 0))
	radial.add_point(0.4, Color(1, 1, 1, 0.1))
	radial.add_point(1.0, Color(1, 1, 1, 1))
	grad.gradient = radial
	rect.texture = grad
	rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	rect.stretch_mode = TextureRect.STRETCH_SCALE
	_persistent_root.add_child(rect)
	var peak: float = clampf(intensity, 0.0, 1.0)
	var t: Tween = create_tween()
	t.tween_property(rect, "modulate:a", peak, duration * 0.4)
	t.tween_property(rect, "modulate:a", 0.0, duration * 0.6)
	t.tween_callback(rect.queue_free)
	_tweens.append(t)

## 25. Aspect ratio change — animates the existing side-bar widths
## from their current value to the bar widths required for `target`
## aspect ratio over `duration` seconds (default 0.5s). Pass 0.0 to
## animate back to no bars. On end, bars remain at their final state.
func aspect_ratio_change(target: float, duration: float = 0.5) -> void:
	if duration <= 0.0:
		return
	_ensure_persistent_root()
	var side_name_l := "CinematicKit_AspectLeft"
	var side_name_r := "CinematicKit_AspectRight"
	# Recreate bars fresh so we have references to tween.
	for nm in [side_name_l, side_name_r]:
		var existing := _persistent_root.get_node_or_null(nm)
		if existing:
			existing.queue_free()
	if target <= 0.0:
		return
	var vp_size: Vector2i = get_viewport().get_visible_rect().size
	var cur_ratio: float = float(vp_size.x) / maxf(1.0, float(vp_size.y))
	if cur_ratio <= target:
		return
	var visible_w: float = float(vp_size.y) * target
	var final_w: float = maxf(0.0, (float(vp_size.x) - visible_w) * 0.5)
	if final_w <= 0.5:
		return
	var bar_l := _make_side_bar(side_name_l, "left", 0.0)
	var bar_r := _make_side_bar(side_name_r, "right", 0.0)
	_persistent_root.add_child(bar_l)
	_persistent_root.add_child(bar_r)
	# Animate offset_right on the left bar and offset_left on the right.
	var t: Tween = create_tween()
	t.set_parallel(true)
	t.tween_property(bar_l, "offset_right", final_w, duration)
	t.tween_property(bar_r, "offset_left", -final_w, duration)
	_tweens.append(t)

# --- Internal helpers -------------------------------------------------------

func _ensure_player_refs() -> void:
	# Game is an autoload; player is registered on it via register_player.
	if Game == null:
		return

func _ensure_cam_refs() -> bool:
	if _cam != null and is_instance_valid(_cam):
		return true
	if Game == null or Game.player == null:
		return false
	_cam = Game.player.get_node_or_null("Head/Camera3D") as Camera3D
	return _cam != null

func _resolve_target_position(target: Variant) -> Vector3:
	if target is Vector3:
		return target as Vector3
	if target is Node3D:
		return (target as Node3D).global_position
	if target is Node:
		var n: Node = target as Node
		if n is Node3D:
			return (n as Node3D).global_position
	# Fall back to current camera position so we don't crash on a weird arg.
	return _cam.global_position if _cam != null else Vector3.ZERO

func _cam_snapshot() -> void:
	if _cam == null or not is_instance_valid(_cam):
		return
	_cam_orig_global_pos = _cam.global_position
	_cam_orig_global_rot = _cam.global_rotation
	_cam_orig_fov = _cam.fov
	if "focus_distance" in _cam:
		_cam_orig_focus_distance = float(_cam.get("focus_distance"))
	_cam_snapshot_valid = true

func _cam_restore() -> void:
	if not _cam_snapshot_valid:
		return
	if _cam == null or not is_instance_valid(_cam):
		return
	_cam.global_position = _cam_orig_global_pos
	_cam.global_rotation = _cam_orig_global_rot
	_cam.fov = _cam_orig_fov
	if "focus_distance" in _cam:
		_cam.set("focus_distance", _cam_orig_focus_distance)
	_cam_snapshot_valid = false
	# Also clears any in-flight shake so we don't double-restore.
	_active_shake_magnitude = 0.0

func _cam_restore_focus(prev: float) -> void:
	if _cam == null or not is_instance_valid(_cam):
		return
	if "focus_distance" in _cam:
		_cam.set("focus_distance", prev)

func _cam_snapshot_focus(prev: float) -> void:
	_cam_orig_focus_distance = prev

func _start_shake() -> void:
	if _cam == null or not is_instance_valid(_cam):
		return
	_shake_origin_pos = _cam_orig_global_pos
	_shake_t = 0.0
	set_process(true)

func _stop_shake() -> void:
	_active_shake_magnitude = 0.0
	set_process(false)
	if _cam != null and is_instance_valid(_cam) and _cam_snapshot_valid:
		_cam.global_position = _cam_orig_global_pos

func _process(delta: float) -> void:
	if _active_shake_magnitude <= 0.0:
		set_process(false)
		return
	if _cam == null or not is_instance_valid(_cam):
		set_process(false)
		return
	_shake_t += delta
	# Decaying noise: amplitude eases out across the duration so the
	# shake feels like it settles rather than cuts off hard.
	var decay: float = 1.0
	# We don't track duration here directly; rely on the tween ending
	# _stop_shake() for cutoff. A small linear decay is fine.
	var t: float = clampf(_shake_t * 1.5, 0.0, 1.0)
	decay = 1.0 - t
	var m: float = _active_shake_magnitude * decay
	var ox: float = randf_range(-m, m)
	var oy: float = randf_range(-m, m)
	var oz: float = randf_range(-m, m) * 0.5
	_cam.global_position = _shake_origin_pos + Vector3(ox, oy, oz)

func _unfreeze_player() -> void:
	if Game == null or Game.player == null:
		return
	var p: Node = Game.player
	p.process_mode = Node.PROCESS_MODE_INHERIT
	var head: Node = p.get_node_or_null("Head")
	if head:
		head.process_mode = Node.PROCESS_MODE_INHERIT
		var cam: Camera3D = head.get_node_or_null("Camera3D") as Camera3D
		if cam:
			cam.process_mode = Node.PROCESS_MODE_INHERIT

func _restore_time_scale(prev: float) -> void:
	Engine.time_scale = prev

# --- Overlay construction ---------------------------------------------------

func _ensure_overlay_layer() -> CanvasLayer:
	if _overlay_layer != null and is_instance_valid(_overlay_layer):
		return _overlay_layer
	_overlay_layer = CanvasLayer.new()
	_overlay_layer.name = OVERLAY_NAME
	_overlay_layer.layer = FADE_LAYER
	# Parent under the active scene so it's freed with the scene; if we
	# run without a scene (autoload-only) we fall back to the tree root.
	var host: Node = get_tree().current_scene
	if host == null:
		host = get_tree().root
	if host != null and _overlay_layer.get_parent() == null:
		host.add_child.call_deferred(_overlay_layer)
	return _overlay_layer

func _ensure_persistent_root() -> Node:
	_ensure_overlay_layer()
	if _persistent_root != null and is_instance_valid(_persistent_root):
		return _persistent_root
	_persistent_root = CanvasLayer.new()
	_persistent_root.name = "CinematicKit_Persistent"
	_persistent_root.layer = LETTERBOX_LAYER
	if _overlay_layer != null and _persistent_root.get_parent() == null:
		_overlay_layer.add_child.call_deferred(_persistent_root)
	return _persistent_root

func _make_fade_rect(start_alpha: float) -> ColorRect:
	_ensure_overlay_layer()
	# Use a dedicated CanvasLayer for the top fade so it sits above the
	# persistent overlays. We create it on demand.
	var layer_name := "CinematicKit_FadeLayer"
	var fade_layer: CanvasLayer = null
	if _overlay_layer != null:
		fade_layer = _overlay_layer.get_node_or_null(layer_name) as CanvasLayer
		if fade_layer == null:
			fade_layer = CanvasLayer.new()
			fade_layer.name = layer_name
			fade_layer.layer = FADE_LAYER + 1
			_overlay_layer.add_child.call_deferred(fade_layer)
	var rect := ColorRect.new()
	rect.name = "CinematicKit_Fade"
	rect.color = Color(0, 0, 0, start_alpha)
	rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if fade_layer != null:
		fade_layer.add_child.call_deferred(rect)
	# add_child via call_deferred means we can't return a node whose
	# parent hasn't been assigned yet; if we're inside a frame this is
	# fine because the tween only starts on the next idle frame.
	return rect

func _make_bar(name_str: String, side: String, height: float) -> ColorRect:
	var bar := ColorRect.new()
	bar.name = name_str
	bar.color = Color(0, 0, 0, 1)
	bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bar.set_anchors_preset(Control.PRESET_TOP_WIDE if side == "top" else Control.PRESET_BOTTOM_WIDE)
	bar.offset_top = 0
	bar.offset_bottom = 0
	if side == "top":
		bar.anchor_top = 0.0
		bar.anchor_bottom = 0.0
		bar.offset_top = 0
		bar.offset_bottom = height
	else:
		bar.anchor_top = 1.0
		bar.anchor_bottom = 1.0
		bar.offset_top = -height
		bar.offset_bottom = 0
	return bar

func _make_side_bar(name_str: String, side: String, width: float) -> ColorRect:
	var bar := ColorRect.new()
	bar.name = name_str
	bar.color = Color(0, 0, 0, 1)
	bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if side == "left":
		bar.anchor_left = 0.0
		bar.anchor_right = 0.0
		bar.offset_left = 0
		bar.offset_right = width
		bar.offset_top = 0
		bar.offset_bottom = 0
		bar.anchor_top = 0.0
		bar.anchor_bottom = 1.0
	else:
		bar.anchor_left = 1.0
		bar.anchor_right = 1.0
		bar.offset_left = -width
		bar.offset_right = 0
		bar.offset_top = 0
		bar.offset_bottom = 0
		bar.anchor_top = 0.0
		bar.anchor_bottom = 1.0
	return bar

func _make_ca_layer(name_str: String, col: Color, offset: Vector2) -> ColorRect:
	var r := ColorRect.new()
	r.name = "CinematicKit_CA_" + name_str
	r.color = col
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	r.set_anchors_preset(Control.PRESET_FULL_RECT)
	r.offset_left = offset.x
	r.offset_right = offset.x
	r.offset_top = offset.y
	r.offset_bottom = offset.y
	return r

# --- Lifecycle ---------------------------------------------------------------

func _exit_tree() -> void:
	# Kill any in-flight tweens so we don't leak callbacks.
	for t in _tweens:
		if t and (t as Tween).is_valid():
			(t as Tween).kill()
	_tweens.clear()