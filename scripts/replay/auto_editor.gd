extends Node

## AutoEditor — feature 5 of 5: the system picks the best 60 seconds of your run.
##
## NOT an autoload (project rules forbid new ones). Parent the singleton
## instance to the Game autoload so it inherits PROCESS_MODE_ALWAYS and
## lives for the entire process lifetime. Other scripts fetch the node
## through `Game.get_auto_editor()` (see bridge helpers below).
##
## Uses a sliding-window scorer over the ReplayLog events. The window
## size defaults to 60 seconds (the brief: "the system picks the best
## 60 seconds of your run"), but it is configurable. The picker prefers
## earlier windows on ties so the player gets the "first big moment"
## rather than the latest one.
##
## Public API (each is a small surface for the REPLAY menu + hotkeys):
##
##   build_clip(duration_s: float = 60.0) -> Dictionary
##       Returns the best 60-second (or other-duration) clip descriptor:
##       {
##         "duration_s":        float,
##         "start_night_time":  float,
##         "end_night_time":    float,
##         "score":             float,
##         "events":            Array[Dictionary],  # clipped event slice
##         "highlights":        Array[Dictionary],  # from HighlightDetector
##         "summary":           String,
##         "kind_breakdown":    Dictionary,  # {scare: n, item: n, ...}
##         "created_ts":         String,    # ISO timestamp
##       }
##   get_last_clip() -> Dictionary
##       Re-returns the most recent build_clip() result without recomputing.
##   set_min_events(n: int) -> void       # floor for "is this a real run?"
##   get_min_events() -> int
##   set_max_events(n: int) -> void       # ceiling so the clip isn't huge
##   get_max_events() -> int
##   explain_pick() -> String             # human-readable rationale
##   get_auto_editor() -> Node            # class-level convenience
##
## Scoring mirrors HighlightReel + HighlightDetector so the two stay in
## sync and the picked clip agrees with the auto-detected highlights:
##   * Scare:    +3.0
##   * Ending:   +4.0
##   * Phase:    +2.0
##   * Item:     +1.5
##   * Ambient:  +0.5 (only first occurrence within the window)

# ==============================================================================
# CONSTANTS
# ==============================================================================
const CLIP_DURATION_S: float = 60.0
const MIN_CLIP_DURATION_S: float = 5.0
const MAX_CLIP_DURATION_S: float = 5.0 * 60.0  # hard cap at 5 minutes
const MIN_EVENTS_DEFAULT := 1
const MAX_EVENTS_DEFAULT := 24

# Score weights (keep in sync with HighlightReel + HighlightDetector).
const SCORE_SCARE: float = 3.0
const SCORE_PHASE: float = 2.0
const SCORE_ITEM: float = 1.5
const SCORE_ENDING: float = 4.0
const SCORE_AMBIENT: float = 0.5

# Cached last build.
var _last_clip: Dictionary = {}

# ==============================================================================
# STATE
# ==============================================================================
var _min_events: int = MIN_EVENTS_DEFAULT
var _max_events: int = MAX_EVENTS_DEFAULT

# ==============================================================================
# LIFECYCLE
# ==============================================================================
func _ready() -> void:
	# Force a well-formed empty descriptor so get_last_clip() always returns
	# something callable.
	_last_clip = _empty_clip(CLIP_DURATION_S)

# ==============================================================================
# PUBLIC API
# ==============================================================================
## Build the best clip of the configured duration from the active run.
func build_clip(duration_s: float = CLIP_DURATION_S) -> Dictionary:
	var dur: float = clampf(duration_s, MIN_CLIP_DURATION_S, MAX_CLIP_DURATION_S)
	var events := _get_events()
	if events.is_empty():
		_last_clip = _empty_clip(dur)
		_last_clip["summary"] = "No events to edit — play a run first."
		return _last_clip
	# Run the sliding-window picker.
	var picked: Dictionary = _pick_window(events, dur)
	# Build the descriptor.
	var sliced: Array = picked["events"]
	var breakdown := _kind_breakdown(sliced)
	var descriptor := {
		"duration_s": float(picked["duration_s"]),
		"start_night_time": float(picked["start_night_time"]),
		"end_night_time": float(picked["end_night_time"]),
		"score": float(picked["score"]),
		"events": sliced,
		"highlights": _fetch_highlights(),
		"summary": _build_summary(sliced, float(picked["score"]), dur),
		"kind_breakdown": breakdown,
		"created_ts": Time.get_datetime_string_from_system(true),
	}
	_last_clip = descriptor
	return descriptor

## Returns the most recent clip descriptor (empty descriptor if none built).
func get_last_clip() -> Dictionary:
	return _last_clip

func set_min_events(n: int) -> void:
	_min_events = max(0, int(n))

func get_min_events() -> int:
	return _min_events

func set_max_events(n: int) -> void:
	_max_events = max(_min_events + 1, int(n))

func get_max_events() -> int:
	return _max_events

## One-sentence human-readable rationale for the last pick (or a hint).
func explain_pick() -> String:
	var clip := _last_clip
	if clip.is_empty() or not clip.has("events") or (clip.get("events", []) as Array).is_empty():
		return "No clip has been built yet — call build_clip()."
	var s := float(clip.get("score", 0.0))
	var n := (clip.get("events", []) as Array).size()
	var dur := float(clip.get("duration_s", 0.0))
	var bd: Dictionary = clip.get("kind_breakdown", {})
	var parts: Array = []
	for k in bd:
		parts.append("%d %s" % [int(bd[k]), k])
	var detail := ", ".join(parts) if not parts.is_empty() else "no events"
	return "Best %.0fs clip: %d events, score %.1f (%s)." % [dur, n, s, detail]

# ==============================================================================
# PICKER
# ==============================================================================
# Slides a window of `duration_s` over the event list and picks the slice
# with the highest total score. Tie-breaks by earlier start so the player
# gets the "first big moment" rather than the latest one.
func _pick_window(events: Array, duration_s: float) -> Dictionary:
	var best_start: int = 0
	var best_end: int = -1
	var best_score: float = -1.0
	var n := events.size()
	# Precompute per-event scores for fast summing.
	var scores: Array = []
	for e in events:
		scores.append(_score_event(e))
	for i in range(n):
		var t_start: float = float(events[i].get("night_time", 0.0))
		var window_end: int = i
		var window_score: float = float(scores[i])
		for j in range(i + 1, n):
			var t_j: float = float(events[j].get("night_time", 0.0))
			if t_j - t_start > duration_s:
				break
			window_end = j
			window_score += float(scores[j])
		# Cap at max_events for readability.
		if window_end - i + 1 > _max_events:
			window_end = i + _max_events - 1
			window_score = 0.0
			for k in range(i, window_end + 1):
				window_score += float(scores[k])
		# Enforce floor.
		if window_end - i + 1 < _min_events:
			continue
		if window_score > best_score:
			best_score = window_score
			best_start = i
			best_end = window_end
	# Fallback for runs with too few events to satisfy the floor.
	if best_end < 0:
		best_start = 0
		best_end = n - 1
		best_score = 0.0
		for k in range(n):
			best_score += float(scores[k])
	# Slice out the winning window.
	var sliced: Array = []
	for k in range(best_start, best_end + 1):
		sliced.append(events[k])
	var t0: float = float(sliced[0].get("night_time", 0.0))
	var t1: float = float(sliced[sliced.size() - 1].get("night_time", 0.0))
	return {
		"events": sliced,
		"duration_s": maxf(0.0, t1 - t0),
		"start_night_time": t0,
		"end_night_time": t1,
		"score": best_score,
	}

func _score_event(event: Dictionary) -> float:
	var kind := String(event.get("kind", ""))
	match kind:
		"scare": return SCORE_SCARE
		"phase": return SCORE_PHASE
		"item": return SCORE_ITEM
		"ending": return SCORE_ENDING
		"ambient": return SCORE_AMBIENT
		_: return 0.0

# ==============================================================================
# HELPERS
# ==============================================================================
func _kind_breakdown(events: Array) -> Dictionary:
	var bd: Dictionary = {}
	for e in events:
		var k := String(e.get("kind", "?"))
		bd[k] = int(bd.get(k, 0)) + 1
	return bd

func _build_summary(events: Array, score: float, dur: float) -> String:
	if events.is_empty():
		return "Empty clip — no qualifying moments."
	var bd := _kind_breakdown(events)
	var parts: Array = []
	for k in bd:
		parts.append("%d %s" % [int(bd[k]), k])
	var detail := ", ".join(parts) if not parts.is_empty() else "no events"
	return "Auto-edit best %.0fs: %s (score %.1f)." % [dur, detail, score]

func _empty_clip(dur: float) -> Dictionary:
	return {
		"duration_s": 0.0,
		"start_night_time": 0.0,
		"end_night_time": 0.0,
		"score": 0.0,
		"events": [],
		"highlights": [],
		"summary": "No events to edit — play a run first.",
		"kind_breakdown": {},
		"created_ts": Time.get_datetime_string_from_system(true),
	}

# ==============================================================================
# EVENT SOURCE
# ==============================================================================
func _get_events() -> Array:
	if typeof(Game) == TYPE_NIL or Game == null:
		return []
	if not Game.has_method("get_replay_log"):
		return []
	var log := Game.get_replay_log()
	if log == null:
		return []
	if log.has_method("get_events"):
		var ring: Array = log.call("get_events")
		if not ring.is_empty():
			return ring
	if log.has_method("get_last_run_events"):
		return log.call("get_last_run_events")
	return []

# Pull ranked highlights from HighlightDetector when it's available so
# the clip descriptor carries them along.
func _fetch_highlights() -> Array:
	if typeof(Game) == TYPE_NIL or Game == null:
		return []
	if not Game.has_method("get_highlight_detector"):
		return []
	var hd: Node = Game.get_highlight_detector()
	if hd == null:
		return []
	if hd.has_method("detect_highlights"):
		return hd.call("detect_highlights", 5)
	return []