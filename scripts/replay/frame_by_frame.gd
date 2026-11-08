extends Node

## FrameByFrame — feature 3 of 5: arrow-key stepping through replay frames.
##
## NOT an autoload (project rules forbid new ones). Parent the singleton
## instance to the Game autoload so it inherits PROCESS_MODE_ALWAYS and
## lives for the entire process lifetime. Other scripts fetch the node
## through `Game.get_frame_by_frame()` (see bridge helpers below).
##
## Lets the player freeze the replay clock and step one replay "frame" at
## a time with the left / right keys. A frame is treated as a fixed
## `step_seconds` slice (default 1/30s) — the project runs at variable FPS
## and the replay log records events at sub-second resolution, so we
## standardize on a single step size for predictable scrubbing.
##
## Public API (each is a small surface for the REPLAY menu + hotkeys):
##
##   enable_frame_by_frame() -> void         # freezes the slow-mo clock
##   disable_frame_by_frame() -> void
##   is_enabled() -> bool
##   step_frames(n: int = 1) -> float         # returns new clock value
##   step_back(n: int = 1) -> float
##   step_one() -> float                      # alias for step_frames(1)
##   goto_frame(frame: int) -> float          # by absolute frame index
##   goto_time(t: float) -> float
##   get_current_frame() -> int
##   get_current_time() -> float
##   set_step_seconds(s: float) -> void       # default 1/30
##   get_step_seconds() -> float
##   get_total_frames() -> int
##   set_total_duration_s(s: float) -> void
##   get_total_duration_s() -> float
##   get_frame_by_frame() -> Node             # class-level convenience

# ==============================================================================
# CONSTANTS
# ==============================================================================
const DEFAULT_STEP_S := 1.0 / 30.0  # 30 FPS step granularity — matches
#   most real-time replay scrubbers and matches the visual feel of the
#   game's flicker-light ambient tick.
const MIN_STEP_S := 1.0 / 240.0
const MAX_STEP_S := 1.0
const DEFAULT_TOTAL_S := 45.0 * 60.0  # a single in-game night (45 minutes)

# ==============================================================================
# STATE
# ==============================================================================
var _enabled: bool = false
var _step_seconds: float = DEFAULT_STEP_S
var _current_time: float = 0.0
var _total_duration_s: float = DEFAULT_TOTAL_S
# While enabled, _process ignores clock advancement (we want manual steps).
# The slow-mo replay clock still ticks via SlowmoReplay, but the
# frame-by-frame UI presents this view's time.

# Latches so holding arrow keys doesn't whip through every frame.
var _latch_left: bool = false
var _latch_right: bool = false

# ==============================================================================
# LIFECYCLE
# ==============================================================================
func _ready() -> void:
	_step_seconds = DEFAULT_STEP_S

func _process(_delta: float) -> void:
	# When frame-by-frame is enabled, we don't advance the clock
	# automatically. The arrow-key step methods below are the only way to
	# change `_current_time`. The replay_viewer's slow-mo clock still runs
	# independently, so we don't fight over its state.
	pass

func _unhandled_input(event: InputEvent) -> void:
	if not _enabled:
		return
	if not _can_take_replay_input():
		return
	if event is InputEventKey:
		var ek := event as InputEventKey
		var k: int = ek.physical_keycode
		var shift_held := ek.shift_pressed
		# Step size modifier: shift = 1 second, plain = single frame.
		var step_n: int = 1
		if shift_held:
			step_n = int(roundf(1.0 / _step_seconds))
			if step_n < 1:
				step_n = 1
		if k == KEY_LEFT and ek.pressed and not _latch_left:
			step_back(step_n)
			_latch_left = true
		elif k == KEY_RIGHT and ek.pressed and not _latch_right:
			step_frames(step_n)
			_latch_right = true
		elif k == KEY_HOME and ek.pressed:
			goto_time(0.0)
		elif k == KEY_END and ek.pressed:
			goto_time(_total_duration_s)
		elif not ek.pressed and k == KEY_LEFT:
			_latch_left = false
		elif not ek.pressed and k == KEY_RIGHT:
			_latch_right = false
		# Block the replay clock from auto-advancing while we're scrubbing
		# — set_input_as_handled so other replay UIs don't see these.
		if k == KEY_LEFT or k == KEY_RIGHT or k == KEY_HOME or k == KEY_END:
			if ek.pressed:
				get_viewport().set_input_as_handled()

func _can_take_replay_input() -> bool:
	if typeof(Game) == TYPE_NIL or Game == null:
		return false
	if "is_ui_open" in Game and Game.is_ui_open():
		return false
	return true

# ==============================================================================
# ENABLE / DISABLE
# ==============================================================================
## Freeze the replay clock and enter scrub mode.
func enable_frame_by_frame() -> void:
	_enabled = true
	# Snap to nearest frame boundary so the display is consistent.
	_current_time = roundf(_current_time / _step_seconds) * _step_seconds
	_log_event("fbf_open", "Frame-by-frame ON (step=%.4fs)" % _step_seconds, {
		"step_seconds": _step_seconds,
		"current_time": _current_time,
	})

## Exit scrub mode and resume normal replay playback.
func disable_frame_by_frame() -> void:
	if not _enabled:
		return
	_enabled = false
	_log_event("fbf_close", "Frame-by-frame OFF", {"current_time": _current_time})

func is_enabled() -> bool:
	return _enabled

# ==============================================================================
# STEPPING
# ==============================================================================
## Advance `n` frames forward. Returns the new clock value.
func step_frames(n: int = 1) -> float:
	_current_time = clampf(_current_time + float(n) * _step_seconds, 0.0, _total_duration_s)
	_propagate_to_viewer()
	return _current_time

## Step `n` frames backward. Returns the new clock value.
func step_back(n: int = 1) -> float:
	_current_time = clampf(_current_time - float(n) * _step_seconds, 0.0, _total_duration_s)
	_propagate_to_viewer()
	return _current_time

## Convenience: step one frame forward.
func step_one() -> float:
	return step_frames(1)

## Seek to an absolute frame index. Returns the resulting clock value.
func goto_frame(frame: int) -> float:
	var t: float = float(frame) * _step_seconds
	_current_time = clampf(t, 0.0, _total_duration_s)
	_propagate_to_viewer()
	return _current_time

## Seek to an absolute replay time (seconds).
func goto_time(t: float) -> float:
	_current_time = clampf(t, 0.0, _total_duration_s)
	_propagate_to_viewer()
	return _current_time

# ==============================================================================
# QUERIES
# ==============================================================================
func get_current_frame() -> int:
	return int(roundf(_current_time / _step_seconds))

func get_current_time() -> float:
	return _current_time

func get_total_frames() -> int:
	return int(floorf(_total_duration_s / _step_seconds))

func get_total_duration_s() -> float:
	return _total_duration_s

func set_total_duration_s(s: float) -> void:
	_total_duration_s = maxf(0.0, s)
	if _current_time > _total_duration_s:
		_current_time = _total_duration_s

# ==============================================================================
# STEP SIZE
# ==============================================================================
func set_step_seconds(s: float) -> void:
	_step_seconds = clampf(s, MIN_STEP_S, MAX_STEP_S)

func get_step_seconds() -> float:
	return _step_seconds

# ==============================================================================
# INTERNAL
# ==============================================================================
# Mirror our clock into the ReplayViewer so the world reflects the scrubbed
# moment. No-op if the bridge isn't wired up.
func _propagate_to_viewer() -> void:
	if typeof(Game) == TYPE_NIL or Game == null:
		return
	if not Game.has_method("get_replay_viewer"):
		return
	var viewer: Node = Game.get_replay_viewer()
	if viewer == null:
		return
	if viewer.has_method("set_replay_time"):
		viewer.call("set_replay_time", _current_time)

func _log_event(kind: String, label: String, extra: Dictionary) -> void:
	if typeof(Game) == TYPE_NIL or Game == null:
		return
	if not Game.has_method("get_replay_log"):
		return
	var log := Game.get_replay_log()
	if log == null:
		return
	if log.has_method("record"):
		log.call("record", kind, label, label, _current_time, extra)