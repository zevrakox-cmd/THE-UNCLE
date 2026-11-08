extends Node

## SlowmoReplay — feature 2 of 5: replay playback speed control.
##
## NOT an autoload (project rules forbid new ones). Parent the singleton
## instance to the Game autoload so it inherits PROCESS_MODE_ALWAYS and
## lives for the entire process lifetime. Other scripts fetch the node
## through `Game.get_slowmo_replay()` (see bridge helpers below).
##
## Discrete speed table: 0.1x, 0.25x, 0.5x, 1.0x. The slow-mo clock
## drives the ReplayViewer's `_replay_time` deltas, and any other replay
## systems (side-by-side, frame-by-frame) can read it via `get_factor()`.
##
## Public API (each is a small surface for the REPLAY menu + hotkeys):
##
##   set_factor(f: float) -> float         # snaps to nearest option
##   get_factor() -> float
##   cycle_speed(direction: int = 1) -> float   # +1 / -1
##   get_options() -> Array[float]         # [0.1, 0.25, 0.5, 1.0]
##   is_active() -> bool                   # factor != 1.0
##   begin_slowmo_session() -> void
##   end_slowmo_session() -> void
##   is_session_active() -> bool
##   get_elapsed_replay_time() -> float    # slow-mo-scaled clock
##   seek(t: float) -> void
##   reset_clock() -> void
##   get_slowmo_replay() -> Node           # class-level convenience

# ==============================================================================
# CONSTANTS
# ==============================================================================
# Discrete table; order is slowest -> fastest so `cycle(+1)` accelerates.
const SPEED_OPTIONS: Array[float] = [0.1, 0.25, 0.5, 1.0]
const DEFAULT_SPEED: float = 1.0
# Slow-mo session must always present at least one speed below real time.
const MIN_NON_TRIVIAL_FRAMES := 4

# ==============================================================================
# STATE
# ==============================================================================
var _factor: float = DEFAULT_SPEED
var _option_index: int = max(0, SPEED_OPTIONS.find(DEFAULT_SPEED))
var _session_active: bool = false
var _elapsed: float = 0.0  # real time elapsed in replay (scaled)
# A wall-clock accumulator so we can report `get_real_elapsed()` for UIs.
var _real_elapsed: float = 0.0

# ==============================================================================
# LIFECYCLE
# ==============================================================================
func _ready() -> void:
	# Snap to a known good default so first-frame reads are deterministic.
	_factor = SPEED_OPTIONS[_option_index]

func _process(delta: float) -> void:
	# Drive the slow-mo clock. We accumulate in real seconds and scale
	# by `_factor` so a 0.25x speed actually advances `_elapsed` four
	# times slower than wall time.
	if not _session_active:
		return
	_real_elapsed += delta
	_elapsed += delta * _factor

func _unhandled_input(event: InputEvent) -> void:
	if not _session_active or not _can_take_replay_input():
		return
	if event is InputEventKey:
		var ek := event as InputEventKey
		var k: int = ek.physical_keycode
		if k == KEY_BRACKETLEFT and ek.pressed and not _latch_slower:
			cycle_speed(-1)
			_latch_slower = true
		elif k == KEY_BRACKETRIGHT and ek.pressed and not _latch_faster:
			cycle_speed(1)
			_latch_faster = true
		elif not ek.pressed and k == KEY_BRACKETLEFT:
			_latch_slower = false
		elif not ek.pressed and k == KEY_BRACKETRIGHT:
			_latch_faster = false
		elif k == KEY_BACKSLASH and ek.pressed:
			set_factor(DEFAULT_SPEED)

var _latch_slower: bool = false
var _latch_faster: bool = false

func _can_take_replay_input() -> bool:
	if typeof(Game) == TYPE_NIL or Game == null:
		return false
	if "is_ui_open" in Game and Game.is_ui_open():
		return false
	return true

# ==============================================================================
# SPEED CONTROL
# ==============================================================================
## Set the playback speed to the nearest option in SPEED_OPTIONS and
# return the new factor.
func set_factor(f: float) -> float:
	var best: float = SPEED_OPTIONS[0]
	var best_d: float = INF
	for opt in SPEED_OPTIONS:
		var d: float = absf(float(opt) - f)
		if d < best_d:
			best_d = d
			best = opt
	_factor = best
	_option_index = SPEED_OPTIONS.find(best)
	_log_speed_change()
	return _factor

## Returns the current playback factor (1.0 = real time, 0.25 = quarter speed).
func get_factor() -> float:
	return _factor

## Cycle through the speed table. +1 picks the next faster option, -1
# the next slower. Wraps at the ends. Returns the new factor.
func cycle_speed(direction: int = 1) -> float:
	var n := SPEED_OPTIONS.size()
	_option_index = ((_option_index + int(direction)) % n + n) % n
	_factor = SPEED_OPTIONS[_option_index]
	_log_speed_change()
	return _factor

## Returns the discrete speed table (slowest -> fastest).
func get_options() -> Array[float]:
	return SPEED_OPTIONS.duplicate()

## True whenever the slow-mo factor deviates from 1.0 (i.e. the player
# is actually watching a slow or fast playback).
func is_active() -> bool:
	return not is_equal_approx(_factor, 1.0)

# ==============================================================================
# SESSION CONTROL
# ==============================================================================
## Start a slow-mo session. Resets the scaled clock to zero. If a session
# is already active this is a no-op (call end_slowmo_session() first).
func begin_slowmo_session() -> void:
	if _session_active:
		return
	_session_active = true
	_elapsed = 0.0
	_real_elapsed = 0.0
	_log_event("slowmo_open", "Slow-mo session @ %.2fx" % _factor, {"factor": _factor})

## End the slow-mo session. Clock freezes; future calls to
# `get_elapsed_replay_time()` continue to return the last value.
func end_slowmo_session() -> void:
	if not _session_active:
		return
	_session_active = false
	_log_event("slowmo_close", "Slow-mo session ended", {"factor": _factor})

func is_session_active() -> bool:
	return _session_active

func get_elapsed_replay_time() -> float:
	return _elapsed

func seek(t: float) -> void:
	_elapsed = maxf(0.0, t)

func reset_clock() -> void:
	_elapsed = 0.0
	_real_elapsed = 0.0

func get_real_elapsed() -> float:
	return _real_elapsed

# ==============================================================================
# INTERNAL HELPERS
# ==============================================================================
func _log_speed_change() -> void:
	_log_event("slowmo_set", "Speed: %.2fx" % _factor, {"factor": _factor})

func _log_event(kind: String, label: String, extra: Dictionary) -> void:
	if typeof(Game) == TYPE_NIL or Game == null:
		return
	if not Game.has_method("get_replay_log"):
		return
	var log := Game.get_replay_log()
	if log == null:
		return
	if log.has_method("record"):
		log.call("record", kind, label, label, _elapsed, extra)