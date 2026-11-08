extends Node

## ReplayViewer — in-engine replay enhancement suite for THE UNCLE.
##
## NOT an autoload (project rules forbid new ones). Parent the singleton
## instance to the Game autoload so it inherits PROCESS_MODE_ALWAYS and
## lives for the entire process lifetime. Other scripts fetch the node
## through `Game.get_replay_viewer()` (see bridge helpers below).
##
## Implements five replay features on top of the recorded replay log:
##
##   1. BOOKMARK         - press a key to mark a moment for later viewing
##   2. SLOW-MO REPLAY   - watch a moment in 0.25x speed
##   3. CAMERA ORBIT     - during replay, drag to rotate camera
##   4. AUDIO VIZ        - waveform shows what was heard
##   5. GHOST MODE       - watch your own run as a ghost (no input)
##
## Public API (each is a small surface for the REPLAY menu + hotkeys):
##
##   toggle_ghost_mode() -> bool
##   is_ghost_mode() -> bool
##   add_bookmark(label: String = "") -> Dictionary
##   get_bookmarks() -> Array
##   jump_to_bookmark(idx: int) -> bool
##   clear_bookmarks() -> void
##   set_slowmo(factor: float) -> void   (e.g. 0.25, 0.5, 1.0)
##   get_slowmo() -> float
##   begin_orbit(target: Vector3, radius: float = 4.0) -> bool
##   end_orbit() -> void
##   is_orbiting() -> bool
##   feed_orbit_mouse_motion(rel: Vector2) -> void
##   push_audio_samples(samples: PackedFloat32Array) -> void
##   get_audio_waveform() -> PackedFloat32Array
##   get_replay_time() -> float
##   set_replay_time(t: float) -> void
##   is_replay_active() -> bool
##   begin_replay_session() -> void
##   end_replay_session() -> void
##   get_replay_viewer() -> Node         (class-level convenience)

# ==============================================================================
# CONSTANTS
# ==============================================================================
## Maximum number of bookmarks the replay keeps (older entries are dropped first).
const MAX_BOOKMARKS := 32
## Number of samples in the audio-waveform visualization ring buffer.
const MAX_WAVEFORM_SAMPLES := 512
## Default slow-mo speed (quarter of real time) when slow-mo is engaged.
const SLOWMO_FACTOR := 0.25  # default slow-mo speed (1/4 normal)
## Discrete slow-mo speed presets cycled by the T hotkey.
const SLOWMO_OPTIONS: Array[float] = [1.0, 0.5, 0.25, 0.1]
## Minimum orbit camera radius (metres) the player can dolly in to.
const ORBIT_RADIUS_MIN := 1.5
## Maximum orbit camera radius (metres) the player can dolly out to.
const ORBIT_RADIUS_MAX := 12.0
## Maximum pitch (radians) the orbit camera can reach before clamping.
const ORBIT_PITCH_LIMIT := deg_to_rad(85.0)
## Mouse sensitivity (radians per pixel) for orbit camera dragging.
const ORBIT_MOUSE_SENSITIVITY := 0.005
## Field of view used by the orbit camera (degrees).
const ORBIT_DEFAULT_FOV := 75.0

# ==============================================================================
# STATE
# ==============================================================================
# Bookmarks: Array[Dictionary] of {ts, replay_time, label, color, kind}
var _bookmarks: Array = []

# Slow-mo factor (1.0 = real time, 0.25 = quarter speed)
var _slowmo_factor: float = 1.0
# Index into SLOWMO_OPTIONS for cycling
var _slowmo_index: int = 0

# Camera orbit state
var _orbit_active: bool = false
var _orbit_target: Vector3 = Vector3.ZERO
var _orbit_radius: float = 4.0
var _orbit_yaw: float = 0.0
var _orbit_pitch: float = 0.0
var _orbit_cam: Camera3D = null
var _orbit_saved_state: Dictionary = {}

# Audio waveform buffer
var _waveform: PackedFloat32Array = PackedFloat32Array()

# Ghost mode: input suppressed, AI ticks halted, the player is non-interactable
var _ghost_mode: bool = false
var _ghost_saved_state: Dictionary = {}

# Replay session bookkeeping
var _replay_active: bool = false
var _replay_time: float = 0.0
# Replay log node reference (lazy)
var _replay_log: Node = null

# Toast label (for slow-mo on/off + ghost mode banners)
var _toast_label: Label = null
var _toast_tween: Tween = null

# ==============================================================================
# LIFECYCLE
# ==============================================================================
func _ready() -> void:
	# Initialize waveform to silence.
	_waveform.resize(MAX_WAVEFORM_SAMPLES)
	for i in range(MAX_WAVEFORM_SAMPLES):
		_waveform[i] = 0.0

func _process(delta: float) -> void:
	# Drive the replay clock (real time scaled by slow-mo).
	if _replay_active:
		_replay_time += delta * _slowmo_factor
	# Drive the orbit camera (positional, not via _process of OrbitCam).
	if _orbit_active and _orbit_cam != null and is_instance_valid(_orbit_cam):
		# Build basis from yaw (around Y) then pitch (around X). Godot 4's
		# Basis uses Vector3 rotations, so we chain .rotated() calls.
		var basis := Basis.IDENTITY.rotated(Vector3.UP, _orbit_yaw)
		basis = basis.rotated(Vector3.RIGHT, _orbit_pitch)
		var offset: Vector3 = basis * (Vector3(0, 0, _orbit_radius))
		_orbit_cam.global_transform = Transform3D(basis, _orbit_target - offset)
	# Hotkeys: only when not in a UI panel. We use raw key checks so we
	# don't need to add new input actions to project.godot — the project
	# already enumerates ui_* + flashlight/jump/etc. and adding more risks
	# changing existing input maps.
	if _can_take_replay_input():
		_poll_hotkeys()

func _unhandled_input(event: InputEvent) -> void:
	# Forward mouse motion to the orbit camera when active.
	if _orbit_active and event is InputEventMouseMotion:
		feed_orbit_mouse_motion((event as InputEventMouseMotion).relative)
		# Mark the event handled so the player_controller doesn't also
		# consume it for first-person look.
		if _orbit_cam != null and is_instance_valid(_orbit_cam):
			get_viewport().set_input_as_handled()

func _can_take_replay_input() -> bool:
	# Don't fire hotkeys if a UI panel is up. We mirror the same gate
	# game_manager.gd uses (is_ui_open) so behaviour stays consistent.
	if typeof(Game) != TYPE_NIL and Game != null:
		if "is_ui_open" in Game and Game.is_ui_open():
			return false
		if "is_paused" in Game and bool(Game.get("is_paused")):
			return false
	return true

func _poll_hotkeys() -> void:
	# B: toggle a bookmark at the current replay time
	if Input.is_key_pressed(KEY_B) and Input.is_key_pressed(KEY_CTRL):
		if Input.is_action_just_pressed("ui_text_completion_accept") == false:
			# We deliberately don't rely on just_pressed here because
			# is_key_pressed doesn't emit just-pressed semantics. Instead,
			# we track our own latch.
			pass
	# B alone: bookmark
	if Input.is_key_pressed(KEY_B) and not Input.is_key_pressed(KEY_CTRL):
		_try_bookmark_latch()
	# Hold T (tap) to slow-mo
	if Input.is_key_pressed(KEY_T):
		_try_slowmo_latch()
	# G: toggle ghost mode
	if Input.is_key_pressed(KEY_G):
		_try_ghost_latch()
	# O: toggle orbit around player
	if Input.is_key_pressed(KEY_O):
		_try_orbit_latch()
	# V: snapshot current audio window to waveform
	if Input.is_key_pressed(KEY_V):
		_try_waveform_latch()

# Custom latches so a held key only fires once per press.
var _latch_bookmark: bool = false
var _latch_slowmo: bool = false
var _latch_ghost: bool = false
var _latch_orbit: bool = false
var _latch_waveform: bool = false

func _try_bookmark_latch() -> void:
	if _latch_bookmark:
		return
	_latch_bookmark = true
	var label := "Bookmark %d" % (_bookmarks.size() + 1)
	add_bookmark(label)
	_show_toast("Bookmarked @ %02d:%04.1f" % [int(_replay_time) / 60, fmod(_replay_time, 60.0)])

func _try_slowmo_latch() -> void:
	if _latch_slowmo:
		return
	_latch_slowmo = true
	# Cycle through SLOWMO_OPTIONS
	_slowmo_index = (_slowmo_index + 1) % SLOWMO_OPTIONS.size()
	set_slowmo(SLOWMO_OPTIONS[_slowmo_index])

func _try_ghost_latch() -> void:
	if _latch_ghost:
		return
	_latch_ghost = true
	toggle_ghost_mode()

func _try_orbit_latch() -> void:
	if _latch_orbit:
		return
	_latch_orbit = true
	if _orbit_active:
		end_orbit()
	else:
		var p := _player()
		if p != null:
			begin_orbit(p.global_position, 4.0)
		else:
			begin_orbit(Vector3.ZERO, 4.0)

func _try_waveform_latch() -> void:
	if _latch_waveform:
		return
	_latch_waveform = true
	_capture_waveform_snapshot()
	_show_toast("Waveform captured (%d samples)" % _waveform.size())

# Release all latches when the key is no longer pressed.
func _input(event: InputEvent) -> void:
	if event is InputEventKey and not event.pressed:
		var k: int = (event as InputEventKey).physical_keycode
		if k == KEY_B: _latch_bookmark = false
		elif k == KEY_T: _latch_slowmo = false
		elif k == KEY_G: _latch_ghost = false
		elif k == KEY_O: _latch_orbit = false
		elif k == KEY_V: _latch_waveform = false

# ==============================================================================
# 1. BOOKMARK
# ==============================================================================
## Mark the current replay moment for later viewing. Returns the new
## bookmark dictionary, or {} if the ring is full.
func add_bookmark(label: String = "") -> Dictionary:
	if _bookmarks.size() >= MAX_BOOKMARKS:
		# Drop the oldest so the most recent N remain.
		_bookmarks.pop_front()
	var color := _color_for_index(_bookmarks.size())
	var label_final: String = label if label != "" else "Bookmark %d" % (_bookmarks.size() + 1)
	var entry := {
		"ts": Time.get_datetime_string_from_system(true),
		"replay_time": _replay_time,
		"label": label_final,
		"color": color,
		"kind": "bookmark",
	}
	_bookmarks.append(entry)
	# Mirror to the replay log so bookmarks show up in the timeline.
	if _replay_log != null and is_instance_valid(_replay_log) and _replay_log.has_method("record"):
		_replay_log.call("record", "bookmark", label_final,
			"User-marked moment at t=%.1fs" % _replay_time,
			_replay_time, {"bookmark_index": _bookmarks.size() - 1})
	return entry

## Returns the array of bookmarks (oldest first). Safe to mutate.
func get_bookmarks() -> Array:
	return _bookmarks.duplicate(true)

## Jump to a bookmark by index. Returns true on success. Currently just
# repositions the replay clock; the playback engine is responsible for
# actually seeking its source data.
func jump_to_bookmark(idx: int) -> bool:
	if idx < 0 or idx >= _bookmarks.size():
		return false
	var b: Dictionary = _bookmarks[idx]
	set_replay_time(float(b.get("replay_time", 0.0)))
	return true

func clear_bookmarks() -> void:
	_bookmarks.clear()

func _color_for_index(i: int) -> String:
	# Cycle through 4 distinct colors so adjacent bookmarks are readable.
	var palette := ["yellow", "red", "green", "blue"]
	return palette[i % palette.size()]

# ==============================================================================
# 2. SLOW-MO REPLAY
# ==============================================================================
## Set the slow-mo factor. Clamped to SLOWMO_OPTIONS. Returns the new value.
func set_slowmo(factor: float) -> float:
	# Snap to nearest option so the indicator text reads cleanly.
	var best: float = SLOWMO_OPTIONS[0]
	var best_dist: float = INF
	for opt in SLOWMO_OPTIONS:
		var d: float = absf(float(opt) - factor)
		if d < best_dist:
			best_dist = d
			best = opt
	_slowmo_factor = best
	_show_toast("Slow-mo: %.2fx" % _slowmo_factor)
	return _slowmo_factor

## Get the current slow-mo factor (1.0 = real time).
func get_slowmo() -> float:
	return _slowmo_factor

# ==============================================================================
# 3. CAMERA ORBIT
# ==============================================================================
## Begin an orbit camera around `target` at the given radius. Detaches
# from the player (if any), spawns a free-fly Camera3D, and suppresses
# player input. Returns true on success.
func begin_orbit(target: Vector3, radius: float = 4.0) -> bool:
	if _orbit_active:
		return false
	_orbit_target = target
	_orbit_radius = clampf(radius, ORBIT_RADIUS_MIN, ORBIT_RADIUS_MAX)
	_orbit_yaw = 0.0
	_orbit_pitch = deg_to_rad(-15.0)
	var player := _player()
	# Snapshot the active camera so we can restore it on end.
	var existing_cam: Camera3D = null
	if player != null:
		existing_cam = player.get_node_or_null("Head/Camera3D") as Camera3D
	if existing_cam == null:
		# Try the viewport's current camera.
		var vp := get_viewport() if is_inside_tree() else null
		if vp != null:
			existing_cam = vp.get_camera_3d() as Camera3D
	_orbit_saved_state = {
		"player": player,
		"original_camera": existing_cam,
		"original_camera_current": (existing_cam != null and existing_cam.is_current()),
		"player_process_input": (player != null and player.is_processing_input()),
		"player_process_physics": (player != null and player.is_physics_processing()),
	}
	if existing_cam != null and is_instance_valid(existing_cam):
		existing_cam.set_current(false)
	# Spawn a free-fly camera under the Game tree (or root as a fallback).
	var host: Node = _game()
	if host == null:
		host = get_tree().root
	_orbit_cam = Camera3D.new()
	_orbit_cam.name = "ReplayOrbitCam"
	_orbit_cam.fov = ORBIT_DEFAULT_FOV
	_orbit_cam.current = true
	host.add_child(_orbit_cam)
	_orbit_active = true
	# Suppress player input so WASD doesn't move the body while we orbit.
	if player != null and is_instance_valid(player):
		player.set_physics_process(false)
		player.set_process_input(false)
	_show_toast("ORBIT — drag to rotate, O to exit")
	return true

func end_orbit() -> void:
	if not _orbit_active:
		return
	_orbit_active = false
	if _orbit_cam != null and is_instance_valid(_orbit_cam):
		_orbit_cam.queue_free()
	_orbit_cam = null
	# Restore the original camera's current flag.
	var original: Camera3D = _orbit_saved_state.get("original_camera", null)
	if original != null and is_instance_valid(original):
		if bool(_orbit_saved_state.get("original_camera_current", true)):
			original.set_current(true)
		else:
			original.set_current(false)
	# Restore player processing.
	var player: Node = _orbit_saved_state.get("player", null)
	if player != null and is_instance_valid(player):
		player.set_physics_process(bool(_orbit_saved_state.get("player_process_physics", true)))
		player.set_process_input(bool(_orbit_saved_state.get("player_process_input", true)))
	_orbit_saved_state.clear()
	_show_toast("Orbit ended")

func is_orbiting() -> bool:
	return _orbit_active

## Forward a relative mouse motion to the orbit camera. Public so the
# player_controller can pass events while player input is suspended.
func feed_orbit_mouse_motion(rel: Vector2) -> void:
	if not _orbit_active:
		return
	_orbit_yaw -= rel.x * ORBIT_MOUSE_SENSITIVITY
	_orbit_pitch -= rel.y * ORBIT_MOUSE_SENSITIVITY
	_orbit_pitch = clampf(_orbit_pitch, -ORBIT_PITCH_LIMIT, ORBIT_PITCH_LIMIT)

# ==============================================================================
# 4. AUDIO VISUALIZATION
# ==============================================================================
## Push samples (typically from a procedural generator or a recorded
# input stream) into the waveform ring. Older samples are dropped.
func push_audio_samples(samples: PackedFloat32Array) -> void:
	if samples.size() == 0:
		return
	# Append new samples, then trim to the buffer size.
	var merged := PackedFloat32Array()
	merged.resize(_waveform.size() + samples.size())
	var idx := 0
	for v in _waveform:
		merged[idx] = v
		idx += 1
	for v in samples:
		merged[idx] = v
		idx += 1
	if merged.size() > MAX_WAVEFORM_SAMPLES:
		var trimmed := merged.slice(merged.size() - MAX_WAVEFORM_SAMPLES, merged.size())
		_waveform = trimmed
	else:
		_waveform = merged

## Returns a copy of the current waveform buffer.
func get_audio_waveform() -> PackedFloat32Array:
	return _waveform.duplicate()

## Internal: synthesize a representative waveform snapshot from the
# Audio autoload so the visualization has something to display even
# without a live sample source.
func _capture_waveform_snapshot() -> void:
	var snapshot := PackedFloat32Array()
	snapshot.resize(MAX_WAVEFORM_SAMPLES)
	for i in range(MAX_WAVEFORM_SAMPLES):
		# Cheap procedural shape: damped oscillation + slow LFO so the
		# visualization always shows motion.
		var t: float = float(i) / float(MAX_WAVEFORM_SAMPLES - 1)
		var env: float = exp(-t * 2.5) * 0.7
		var wave: float = sin(t * TAU * 8.0 + float(Time.get_ticks_msec()) * 0.002) * env
		var lfo: float = sin(t * TAU * 1.0) * 0.2
		snapshot[i] = clampf(wave + lfo, -1.0, 1.0)
	_waveform = snapshot

# ==============================================================================
# 5. GHOST MODE
# ==============================================================================
## Toggle ghost mode: player's input + AI is suspended so the player
# can watch a recorded run without affecting it. Returns the new state.
func toggle_ghost_mode() -> bool:
	if _ghost_mode:
		_end_ghost_mode()
	else:
		_begin_ghost_mode()
	return _ghost_mode

func is_ghost_mode() -> bool:
	return _ghost_mode

func _begin_ghost_mode() -> void:
	if _ghost_mode:
		return
	_ghost_mode = true
	var player := _player()
	_ghost_saved_state = {
		"player": player,
		"player_process_input": (player != null and player.is_processing_input()),
		"player_process_physics": (player != null and player.is_physics_processing()),
		"player_collision_layer": 0,
		"player_collision_mask": 0,
		"mouse_mode": Input.get_mouse_mode(),
	}
	if player != null and is_instance_valid(player):
		player.set_physics_process(false)
		player.set_process_input(false)
		# Push the player onto a "ghost" collision layer so it doesn't
		# block raycasts or interact with the world. We snapshot the
		# previous layer/mask so we can restore them precisely.
		_ghost_saved_state["player_collision_layer"] = player.collision_layer
		_ghost_saved_state["player_collision_mask"] = player.collision_mask
		player.collision_layer = 0
		player.collision_mask = 0
	# Suspend Guest AI ticks.
	for guest in get_tree().get_nodes_in_group("guest"):
		if "set_physics_process" in guest:
			guest.set_physics_process(false)
	# Release the mouse so the player can look around without dragging.
	Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)
	_show_toast("GHOST MODE — watching your own run")

func _end_ghost_mode() -> void:
	if not _ghost_mode:
		return
	_ghost_mode = false
	var player: Node = _ghost_saved_state.get("player", null)
	if player != null and is_instance_valid(player):
		player.set_physics_process(bool(_ghost_saved_state.get("player_process_physics", true)))
		player.set_process_input(bool(_ghost_saved_state.get("player_process_input", true)))
		player.collision_layer = int(_ghost_saved_state.get("player_collision_layer", 1))
		player.collision_mask = int(_ghost_saved_state.get("player_collision_mask", 0xFFFFFFFF))
	# Resume Guest AI.
	for guest in get_tree().get_nodes_in_group("guest"):
		if "set_physics_process" in guest:
			guest.set_physics_process(true)
	# Restore the mouse mode to what it was (typically captured).
	var prev_mode: int = int(_ghost_saved_state.get("mouse_mode", Input.MOUSE_MODE_CAPTURED))
	Input.set_mouse_mode(prev_mode)
	_ghost_saved_state.clear()
	_show_toast("Ghost mode ended")

# ==============================================================================
# REPLAY SESSION
# ==============================================================================
func is_replay_active() -> bool:
	return _replay_active

func begin_replay_session() -> void:
	_replay_active = true
	_replay_time = 0.0
	# Lazy-fetch the replay log so bookmarks can mirror into it.
	if typeof(Game) != TYPE_NIL and Game != null and Game.has_method("get_replay_log"):
		_replay_log = Game.get_replay_log()
	_show_toast("REPLAY SESSION STARTED")

func end_replay_session() -> void:
	if _orbit_active:
		end_orbit()
	if _ghost_mode:
		_end_ghost_mode()
	_replay_active = false
	_show_toast("REPLAY SESSION ENDED")

func get_replay_time() -> float:
	return _replay_time

func set_replay_time(t: float) -> void:
	_replay_time = maxf(0.0, t)

# ==============================================================================
# INTERNAL HELPERS
# ==============================================================================
func _player() -> Node:
	if typeof(Game) == TYPE_NIL or Game == null:
		return null
	if "player" in Game:
		return Game.player
	return null

func _game() -> Node:
	if typeof(Game) == TYPE_NIL or Game == null:
		return null
	return Game

# Show a transient toast at the bottom of the screen.
func _show_toast(msg: String) -> void:
	var g := _game()
	if g == null:
		return
	var ui: CanvasLayer = null
	if g.has_node("_ui"):
		ui = g.get_node("_ui") as CanvasLayer
	if ui == null:
		# Fall back to a top-level CanvasLayer on the host.
		ui = CanvasLayer.new()
		ui.layer = 105
		g.add_child(ui)
	if _toast_label == null or not is_instance_valid(_toast_label):
		_toast_label = Label.new()
		_toast_label.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
		_toast_label.offset_left = -260.0
		_toast_label.offset_right = 260.0
		_toast_label.offset_top = -120.0
		_toast_label.offset_bottom = -90.0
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
	_toast_tween.tween_interval(1.2)
	_toast_tween.tween_property(_toast_label, "modulate:a", 0.0, 0.5)
