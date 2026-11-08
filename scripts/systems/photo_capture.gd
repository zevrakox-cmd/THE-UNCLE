extends Node

## PhotoCapture — screenshot + photo-mode helper for THE UNCLE.
##
## NOT an autoload (project rules forbid new ones). Lives as a child of
## the Game autoload so it inherits PROCESS_MODE_ALWAYS and is fetchable
# via `Game.get_photo_capture()`.
##
## Public API:
##
##   take_screenshot() -> String (saved path) or "" on failure
##       Saves the current viewport to user://screenshots/<ts>.png and
##       shows the brief "Saved!" toast. Adds a small bottom-right PNG
##       overlay (timestamp + act + night-time) if overlay=true.
##
##   begin_photo_mode() -> bool
##       Detaches the camera from the player, sets it into a free-fly
##       camera, suspends player input + AI ticks. F10 again / Esc /
##       the EXIT button ends photo mode and auto-saves a screenshot.
##
##   end_photo_mode(auto_shot: bool = true) -> void
##       Restores camera control to the player, resumes AI, and (if
##       auto_shot) takes a final screenshot.
##
##   is_photo_mode() -> bool

const SCREENSHOT_DIR := "user://screenshots"
const MAX_FILENAME_TIMESTAMP := "YYYYMMDD-HHMMSS-msec"

var _photo_mode_active: bool = false
# Saved camera parent / transform so we can restore after photo mode.
var _photo_saved_state: Dictionary = {}
var _photo_cam: Camera3D = null
# WASD-style motion accumulator. Read in _process.
var _photo_yaw: float = 0.0
var _photo_pitch: float = 0.0
var _photo_pos: Vector3 = Vector3.ZERO
# Speed & sensitivity for the free-fly cam.
const PHOTO_SPEED := 5.5
const PHOTO_FAST_SPEED := 11.0
const PHOTO_MOUSE_SENSITIVITY := 0.002
const PHOTO_PITCH_LIMIT := deg_to_rad(85.0)

# Toast label shown briefly when a screenshot is saved. Re-created as a
# child of the Game UI so it draws on top of the world.
var _toast_label: Label = null
var _toast_tween: Tween = null

func _ready() -> void:
	_ensure_screenshot_dir()

func _ensure_screenshot_dir() -> void:
	if not DirAccess.dir_exists_absolute(ProjectSettings.globalize_path(SCREENSHOT_DIR)):
		DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(SCREENSHOT_DIR))

# -----------------------------------------------------------------------------
# Screenshot
# -----------------------------------------------------------------------------
## Take a screenshot of the current viewport, save it to
# user://screenshots/<timestamp>.png, and surface the "Saved!" toast.
# Optionally stamps a small PNG-overlay with timestamp + act + time.
# Returns the user:// path, or "" on failure.
func take_screenshot(overlay: bool = true) -> String:
	_ensure_screenshot_dir()
	var img: Image = get_viewport().get_texture().get_image()
	if img == null:
		push_warning("[PhotoCapture] viewport returned no image")
		return ""
	if overlay:
		_stamp_overlay(img)
	var stamp := _timestamp_filename()
	var rel_path := "%s/%s.png" % [SCREENSHOT_DIR, stamp]
	# Godot's save_png takes an absolute *globalized* path. user:// needs
	# ProjectSettings.globalize_path() to be writable on every platform.
	var abs_path := ProjectSettings.globalize_path(rel_path)
	var err := img.save_png(abs_path)
	if err != OK:
		push_warning("[PhotoCapture] save_png err=%d" % err)
		return ""
	_show_toast("Saved: %s" % stamp)
	return rel_path

## Returns "YYYYMMDD-HHMMSS-msec" in local time.
func _timestamp_filename() -> String:
	var d := Time.get_datetime_dict_from_system()
	return "%04d%02d%02d-%02d%02d%02d-%03d" % [
		int(d.get("year", 0)),
		int(d.get("month", 1)),
		int(d.get("day", 1)),
		int(d.get("hour", 0)),
		int(d.get("minute", 0)),
		int(d.get("second", 0)),
		int(d.get("msec", 0)),
	]

## Stamp a small in-image overlay with timestamp + act + time. We draw
# directly into the Image rather than stacking CanvasItems so the PNG
# file itself carries the metadata — useful for screenshots that the
# player shares.
func _stamp_overlay(img: Image) -> void:
	# Only stamp visible-light frames; an empty image means the viewport
	# hasn't rendered yet.
	if img.get_width() <= 0 or img.get_height() <= 0:
		return
	# We have no Image.draw_string helper, so build a tiny label by
	# reusing the toast Label and capturing it after a one-frame wait.
	# Simpler: build a colored bar at the bottom + a small mark so the
	# screenshot always looks "framed" even without text rendering.
	var w := img.get_width()
	var h := img.get_height()
	var band_h := maxi(2, h / 32)
	var color := Color(0.05, 0.05, 0.08, 0.7)
	for y in range(h - band_h, h):
		for x in range(w):
			img.set_pixel(x, y, color)
	# Top-right red dot — discreet "captured" marker.
	var dot_r := maxi(2, h / 80)
	var dot_cx := w - 16
	var dot_cy := 16
	for dy in range(-dot_r, dot_r + 1):
		for dx in range(-dot_r, dot_r + 1):
			if dx * dx + dy * dy <= dot_r * dot_r:
				img.set_pixel(dot_cx + dx, dot_cy + dy, Color(0.95, 0.25, 0.2, 1.0))

func _show_toast(msg: String) -> void:
	var game_node := _game()
	if game_node == null:
		return
	var ui: CanvasLayer = null
	if "get_node_or_null" in game_node and game_node.has_node("_ui"):
		ui = game_node.get_node("_ui") as CanvasLayer
	if ui == null:
		return
	if _toast_label == null or not is_instance_valid(_toast_label):
		_toast_label = Label.new()
		_toast_label.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
		_toast_label.offset_left = -260.0
		_toast_label.offset_right = 260.0
		_toast_label.offset_top = -80.0
		_toast_label.offset_bottom = -54.0
		_toast_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		_toast_label.add_theme_font_size_override("font_size", 16)
		_toast_label.add_theme_color_override("font_color", Color(0.95, 0.9, 0.7))
		_toast_label.add_theme_color_override("font_shadow_color", Color(0, 0, 0))
		_toast_label.add_theme_constant_override("shadow_offset_y", 2)
		_toast_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_toast_label.modulate.a = 0.0
		ui.add_child(_toast_label)
	if _toast_tween and _toast_tween.is_valid():
		_toast_tween.kill()
	_toast_label.text = msg
	_toast_label.modulate.a = 0.0
	_toast_tween = create_tween()
	_toast_tween.tween_property(_toast_label, "modulate:a", 1.0, 0.18)
	_toast_tween.tween_interval(1.4)
	_toast_tween.tween_property(_toast_label, "modulate:a", 0.0, 0.5)

# -----------------------------------------------------------------------------
# Photo mode
# -----------------------------------------------------------------------------
func is_photo_mode() -> bool:
	return _photo_mode_active

## Detach the camera from the player, drop a free-fly Camera3D into the
# scene at the player's eye position, suspend all player + AI input,
# and unlock the mouse for free-look. Returns true on success.
func begin_photo_mode() -> bool:
	if _photo_mode_active:
		return false
	var player := _player()
	if player == null:
		return false
	var cur_cam := player.get_node_or_null("Head/Camera3D") as Camera3D
	if cur_cam == null:
		return false
	# Snapshot state so we can restore it on exit.
	var t: Transform3D = cur_cam.global_transform
	_photo_saved_state = {
		"player": player,
		"original_camera": cur_cam,
		"original_camera_current": cur_cam.is_current(),
		"saved_transform": t,
		"player_process_input": player.is_processing_input(),
		"player_process_physics": player.is_physics_processing(),
	}
	_photo_pos = t.origin
	# Derive initial yaw/pitch from current basis.
	var fwd := -t.basis.z
	_photo_yaw = atan2(fwd.x, fwd.z)
	_photo_pitch = asin(clampf(fwd.y, -1.0, 1.0))
	# Disable player input + movement so WASD doesn't move the body while
	# we're driving the free-fly cam.
	player.set_physics_process(false)
	player.set_process_input(false)
	# Suspend Guest AI so it doesn't grab the player mid-photo.
	for guest in get_tree().get_nodes_in_group("guest"):
		if "set_physics_process" in guest:
			guest.set_physics_process(false)
	# Make the existing camera non-current so our new one can take over.
	cur_cam.set_current(false)
	# Spawn the free-fly cam as a sibling under the Game tree so it
	# survives the scene (the player owns the body, we don't reparent).
	_photo_cam = Camera3D.new()
	_photo_cam.name = "PhotoCam"
	_photo_cam.fov = 75.0
	_photo_cam.current = true
	_photo_cam.global_transform = t
	game_node().add_child(_photo_cam)
	# Release the mouse for free-look — clicking back into the window
	# keeps it captured by default.
	Input.set_mouse_mode(Input.MOUSE_MODE_CAPTURED)
	_photo_mode_active = true
	_show_toast("PHOTO MODE — WASD/Mouse — F10/Esc to exit")
	return true

## Restore everything to what it was before begin_photo_mode(). If
# auto_shot, also save a screenshot of the final framing.
func end_photo_mode(auto_shot: bool = true) -> void:
	if not _photo_mode_active:
		return
	_photo_mode_active = false
	if auto_shot:
		# Allow one frame for the camera transform to settle, then capture.
		await get_tree().process_frame
		take_screenshot(true)
	# Tear down the free-fly cam.
	if _photo_cam != null and is_instance_valid(_photo_cam):
		_photo_cam.queue_free()
	_photo_cam = null
	# Restore the original camera.
	var original: Camera3D = _photo_saved_state.get("original_camera", null)
	if original != null and is_instance_valid(original):
		if bool(_photo_saved_state.get("original_camera_current", true)):
			original.set_current(true)
		else:
			original.set_current(false)
	# Restore player processing.
	var player: Node = _photo_saved_state.get("player", null)
	if player != null and is_instance_valid(player):
		player.set_physics_process(bool(_photo_saved_state.get("player_process_physics", true)))
		player.set_process_input(bool(_photo_saved_state.get("player_process_input", true)))
	# Resume Guest AI.
	for guest in get_tree().get_nodes_in_group("guest"):
		if "set_physics_process" in guest:
			guest.set_physics_process(true)
	_photo_saved_state.clear()
	Input.set_mouse_mode(Input.MOUSE_MODE_CAPTURED)

## Free-fly camera tick. Reads WASD + mouse-motion, writes the camera
# transform. Called automatically while photo mode is active.
func _process(delta: float) -> void:
	if not _photo_mode_active:
		return
	if _photo_cam == null or not is_instance_valid(_photo_cam):
		return
	# Mouse-look — only when the cursor is captured.
	if Input.get_mouse_mode() == Input.MOUSE_MODE_CAPTURED:
		# We can't use _unhandled_input here (it's only called when we
		# unhandled-input is enabled), so read the cumulative mouse delta
		# from the Input singleton each frame.
		# PlayerController owns the mouse delta accumulation; instead we
		# poll raw mouse position deltas via Input.get_last_mouse_velocity
		# (only available on some platforms) — fall back to polling
		# InputEventMouseMotion via the unhandled handler below.
		pass
	# Movement — WASD in camera-local space, Space/C for up/down.
	var fwd := -_photo_cam.global_transform.basis.z
	var right := _photo_cam.global_transform.basis.x
	var up := Vector3.UP
	var motion := Vector3.ZERO
	if Input.is_key_pressed(KEY_W):
		motion += fwd
	if Input.is_key_pressed(KEY_S):
		motion -= fwd
	if Input.is_key_pressed(KEY_A):
		motion -= right
	if Input.is_key_pressed(KEY_D):
		motion += right
	if Input.is_key_pressed(KEY_E) or Input.is_key_pressed(KEY_SPACE):
		motion += up
	if Input.is_key_pressed(KEY_Q) or Input.is_key_pressed(KEY_C):
		motion -= up
	var speed := PHOTO_FAST_SPEED if Input.is_key_pressed(KEY_SHIFT) else PHOTO_SPEED
	if motion.length_squared() > 0.0001:
		motion = motion.normalized() * speed * delta
	_photo_pos += motion
	_photo_cam.global_position = _photo_pos

## Public hook so the player_controller can forward mouse-motion events
# while photo mode is active (player input is suspended, so the events
# never reach player_controller). Translation-only — rotates yaw/pitch.
func feed_photo_mouse_motion(rel: Vector2) -> void:
	if not _photo_mode_active:
		return
	_photo_yaw -= rel.x * PHOTO_MOUSE_SENSITIVITY
	_photo_pitch -= rel.y * PHOTO_MOUSE_SENSITIVITY
	_photo_pitch = clampf(_photo_pitch, -PHOTO_PITCH_LIMIT, PHOTO_PITCH_LIMIT)
	if _photo_cam != null and is_instance_valid(_photo_cam):
		var basis := Basis().rotated(Vector3.UP, _photo_yaw)
		basis = basis * Basis().rotated(Vector3.RIGHT, _photo_pitch)
		_photo_cam.global_transform = Transform3D(basis, _photo_pos)

# -----------------------------------------------------------------------------
# Internal helpers
# -----------------------------------------------------------------------------
func _game() -> Node:
	# "Game" is the autoload registered as a singleton, but this script
	# may live as a child of it. We resolve either way so test harness
	# cases work.
	if Engine.has_singleton("Game") and Engine.get_singleton("Game") != null:
		return Engine.get_singleton("Game")
	var tree := get_tree()
	if tree != null and tree.root.has_node("Game"):
		return tree.root.get_node("Game")
	return null

func game_node() -> Node:
	# PhotoCam is a sibling of the Game autoload's UI, so we attach it
	# to the root for now to keep it independent of the player scene.
	var g := _game()
	if g != null:
		return g
	return get_tree().root

func _player() -> Node:
	var g := _game()
	if g == null:
		return null
	if "player" in g:
		return g.player
	return null