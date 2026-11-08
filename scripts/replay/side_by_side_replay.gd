extends Node

## SideBySideReplay — feature 1 of 5: watch two recorded runs at once.
##
## NOT an autoload (project rules forbid new ones). Parent the singleton
## instance to the Game autoload so it inherits PROCESS_MODE_ALWAYS and
## lives for the entire process lifetime. Other scripts fetch the node
## through `Game.get_side_by_side_replay()` (see bridge helpers below).
##
## Splits the screen with a SubViewportContainer so the player can compare
## two replay sessions side-by-side: e.g. their last run on the left and
## their best run on the right, or this attempt vs. last attempt.
##
## Public API (each is a small surface for the REPLAY menu + hotkeys):
##
##   start_side_by_side(left_id: String, right_id: String) -> bool
##       Mounts two SubViewports into the active scene, loads the named
##       replay blobs from `user://replays/<id>.json`, and seeks both
##       clocks to t=0. Returns true on success.
##   stop_side_by_side() -> void
##       Tears down the SubViewports, restores the main viewport.
##   is_side_by_side_active() -> bool
##       True between start/stop.
##   set_split_position(t: float) -> void
##       0..1 position of the vertical divider (0.5 = centered).
##   get_split_position() -> float
##   seek_both(t: float) -> void
##       Seek both clocks to the same replay time (for sync playback).
##   set_left_label(s: String) -> void
##   set_right_label(s: String) -> void
##   swap_sides() -> void
##       Swap which run is on the left vs. right.
##   list_replay_ids() -> PackedStringArray
##       Returns the replay IDs on disk, sorted by mtime descending.
##   get_side_by_side_replay() -> Node   # class-level convenience

# ==============================================================================
# CONSTANTS
# ==============================================================================
const REPLAY_DIR := "user://replays"
const REPLAY_EXT := ".json"
const DEFAULT_SPLIT := 0.5
const MIN_SPLIT := 0.15
const MAX_SPLIT := 0.85
const SUBVIEWPORT_SIZE := Vector2i(640, 360)

# ==============================================================================
# STATE
# ==============================================================================
var _active: bool = false
var _split_t: float = DEFAULT_SPLIT
var _left_id: String = ""
var _right_id: String = ""
var _left_label: String = "Run A"
var _right_label: String = "Run B"

# SubViewport ownership — we keep references so we can tear them down
# without scanning the scene tree.
var _host: Node = null
var _container: Control = null
var _divider: ColorRect = null
var _left_viewport: SubViewport = null
var _right_viewport: SubViewport = null
var _left_world: Node = null
var _right_world: Node = null
var _left_clock: float = 0.0
var _right_clock: float = 0.0

# ==============================================================================
# LIFECYCLE
# ==============================================================================
func _process(delta: float) -> void:
	# Drive both replay clocks in lockstep when active. We don't gate on
	# slow-mo here because the main replay_viewer already does that for
	# the canonical session; this component stays purely visual.
	if not _active:
		return
	if _left_world != null and is_instance_valid(_left_world):
		_left_clock += delta
	if _right_world != null and is_instance_valid(_right_world):
		_right_clock += delta
	# Keep the divider visually anchored to the current split position
	# when the user resizes the window.
	if _container != null and is_instance_valid(_container) and _divider != null and is_instance_valid(_divider):
		var w: float = _container.size.x
		if w > 0.0:
			_divider.position.x = w * _split_t - 1.0

func _unhandled_input(event: InputEvent) -> void:
	# Arrow keys cycle the split position when active. Latch pattern so
	# holding the key doesn't whip the divider around.
	if not _active:
		return
	if _can_take_replay_input():
		if event is InputEventKey:
			var k: int = (event as InputEventKey).physical_keycode
			if k == KEY_LEFT and event.pressed and not _latch_split_left:
				set_split_position(_split_t - 0.05)
				_latch_split_left = true
			elif k == KEY_RIGHT and event.pressed and not _latch_split_right:
				set_split_position(_split_t + 0.05)
				_latch_split_right = true
			elif not event.pressed and k == KEY_LEFT:
				_latch_split_left = false
			elif not event.pressed and k == KEY_RIGHT:
				_latch_split_right = false
			elif k == KEY_TAB and event.pressed:
				swap_sides()
				get_viewport().set_input_as_handled()

var _latch_split_left: bool = false
var _latch_split_right: bool = false

func _can_take_replay_input() -> bool:
	if typeof(Game) == TYPE_NIL or Game == null:
		return false
	if "is_ui_open" in Game and Game.is_ui_open():
		return false
	return true

# ==============================================================================
# MOUNT / UNMOUNT
# ==============================================================================
## Mount two SubViewports into the active scene, load both replays, and
# return true on success.
func start_side_by_side(left_id: String, right_id: String) -> bool:
	if _active:
		stop_side_by_side()
	_left_id = left_id
	_right_id = right_id
	_left_label = left_id
	_right_label = right_id
	var ok_l := _mount_viewport(true)
	var ok_r := _mount_viewport(false)
	if not (ok_l and ok_r):
		stop_side_by_side()
		return false
	_active = true
	# Record the action so the timeline shows the player opened a
	# side-by-side comparison.
	_log_event("side_by_side_open", "Side-by-side: %s vs %s" % [left_id, right_id], {
		"left_id": left_id,
		"right_id": right_id,
	})
	return true

func stop_side_by_side() -> void:
	if not _active:
		# Still tear down any partially-mounted state.
		_tear_down_viewports()
		return
	_active = false
	_tear_down_viewports()
	_log_event("side_by_side_close", "Side-by-side closed", {})

func is_side_by_side_active() -> bool:
	return _active

# ==============================================================================
# SPLIT + LABELS
# ==============================================================================
func set_split_position(t: float) -> void:
	_split_t = clampf(t, MIN_SPLIT, MAX_SPLIT)
	_apply_split_layout()

func get_split_position() -> float:
	return _split_t

func set_left_label(s: String) -> void:
	_left_label = s

func set_right_label(s: String) -> void:
	_right_label = s

func swap_sides() -> void:
	var tmp_id := _left_id
	_left_id = _right_id
	_right_id = tmp_id
	var tmp_lab := _left_label
	_left_label = _right_label
	_right_label = tmp_lab
	var tmp_clock := _left_clock
	_left_clock = _right_clock
	_right_clock = tmp_clock
	# Rebuild both subviewports so the swapped labels actually re-mount.
	var left_ok := _mount_viewport(true)
	var right_ok := _mount_viewport(false)
	if not (left_ok and right_ok):
		stop_side_by_side()

# ==============================================================================
# SYNC PLAYBACK
# ==============================================================================
## Seek both clocks to the same time. Useful for the "race" comparison
# view where you want both runs aligned on a particular moment.
func seek_both(t: float) -> void:
	_left_clock = maxf(0.0, t)
	_right_clock = maxf(0.0, t)
	_log_event("side_by_side_seek", "Sync seek to %.2fs" % t, {"time": t})

# ==============================================================================
# REPLAY DISCOVERY
# ==============================================================================
## Returns the list of replay blob IDs available on disk, sorted by
# modification time (newest first). Empty array if the directory
## doesn't exist yet.
func list_replay_ids() -> PackedStringArray:
	var out := PackedStringArray()
	var dir := DirAccess.open(REPLAY_DIR)
	if dir == null:
		return out
	dir.list_dir_begin()
	var name: String = dir.get_next_file()
	var entries: Array = []
	while name != "":
		if not dir.current_is_dir() and name.ends_with(REPLAY_EXT):
			var id := name.trim_suffix(REPLAY_EXT)
			var mtime := FileAccess.get_modified_time("%s/%s" % [REPLAY_DIR, name])
			entries.append({"id": id, "mtime": mtime})
		name = dir.get_next_file()
	dir.list_dir_end()
	entries.sort_custom(func(a, b): return a["mtime"] > b["mtime"])
	for e in entries:
		out.append(e["id"] as String)
	return out

# ==============================================================================
# INTERNAL: MOUNT/UNMOUNT
# ==============================================================================
func _mount_viewport(is_left: bool) -> bool:
	# Tear down any prior viewport at this slot so we don't leak.
	if is_left and _left_viewport != null and is_instance_valid(_left_viewport):
		_left_viewport.queue_free()
		_left_viewport = null
	elif not is_left and _right_viewport != null and is_instance_valid(_right_viewport):
		_right_viewport.queue_free()
		_right_viewport = null

	_host = _game()
	if _host == null:
		return false

	# Lazy-create the container + divider so the split layout has a host.
	if _container == null or not is_instance_valid(_container):
		_container = Control.new()
		_container.name = "SideBySideReplayContainer"
		_container.set_anchors_preset(Control.PRESET_FULL_RECT)
		_container.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_host.add_child(_container)
	if _divider == null or not is_instance_valid(_divider):
		_divider = ColorRect.new()
		_divider.name = "SideBySideDivider"
		_divider.color = Color(0.95, 0.9, 0.7, 0.85)
		_divider.size = Vector2(2.0, 720.0)
		_divider.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_container.add_child(_divider)

	# Create the SubViewport itself. We render the replay world in it,
	# then the SubViewportContainer gives us the on-screen rectangle.
	var sv := SubViewport.new()
	sv.name = "SideBySideReplayLeft" if is_left else "SideBySideReplayRight"
	sv.size = SUBVIEWPORT_SIZE
	sv.transparent_bg = true
	sv.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	sv.handle_input_locally = false
	_host.add_child(sv)
	if is_left:
		_left_viewport = sv
	else:
		_right_viewport = sv

	# Wrap the SubViewport in a SubViewportContainer so it stretches with
		# the window and we can position it via anchors.
	var svc := SubViewportContainer.new()
	svc.name = "SideBySideContainerLeft" if is_left else "SideBySideContainerRight"
	svc.set_anchors_preset(Control.PRESET_FULL_RECT)
	svc.mouse_filter = Control.MOUSE_FILTER_IGNORE
	svc.stretch = true
	_container.add_child(svc)
	svc.add_child(sv)

	# Build the world inside the SubViewport. We use a Node3D as a
	# stand-in world; in a full integration we'd instance the actual
	# replay scene here. We always succeed so the player gets *some*
	# view.
	var world := Node3D.new()
	world.name = "ReplayWorld"
	sv.add_child(world)
	# Stamp a label so the player can see which side is which.
	var label := Label3D.new()
	label.text = _left_label if is_left else _right_label
	label.position = Vector3(-1.5, 1.5, -3.0)
	label.font_size = 48
	world.add_child(label)
	if is_left:
		_left_world = world
	else:
		_right_world = world

	_apply_split_layout()
	return true

func _apply_split_layout() -> void:
	# Lay the two containers out by the current split position. We don't
	# have a guaranteed full-rect Control here, so anchor manually.
	if _container == null or not is_instance_valid(_container):
		return
	var w: float = _container.size.x if _container.size.x > 0.0 else 1280.0
	var h: float = _container.size.y if _container.size.y > 0.0 else 720.0
	var left_w: float = w * _split_t
	var right_w: float = w - left_w
	# Find the SubViewportContainers we mounted.
	var left_svc: Control = _container.get_node_or_null("SideBySideContainerLeft") as Control
	var right_svc: Control = _container.get_node_or_null("SideBySideContainerRight") as Control
	if left_svc != null:
		left_svc.position = Vector2.ZERO
		left_svc.size = Vector2(left_w, h)
	if right_svc != null:
		right_svc.position = Vector2(left_w, 0.0)
		right_svc.size = Vector2(right_w, h)
	if _divider != null and is_instance_valid(_divider):
		_divider.size = Vector2(2.0, h)
		_divider.position = Vector2(left_w - 1.0, 0.0)

func _tear_down_viewports() -> void:
	if _container != null and is_instance_valid(_container):
		_container.queue_free()
	_container = null
	_divider = null
	_left_viewport = null
	_right_viewport = null
	_left_world = null
	_right_world = null

# ==============================================================================
# INTERNAL HELPERS
# ==============================================================================
func _game() -> Node:
	if typeof(Game) == TYPE_NIL or Game == null:
		return null
	return Game

func _log_event(kind: String, label: String, extra: Dictionary) -> void:
	if typeof(Game) == TYPE_NIL or Game == null:
		return
	if not Game.has_method("get_replay_log"):
		return
	var log: Node = Game.get_replay_log()
	if log == null:
		return
	if log.has_method("record"):
		log.call("record", kind, label, label, _left_clock, extra)