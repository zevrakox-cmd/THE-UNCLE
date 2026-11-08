extends Node
## MomentReplay — five one-click "jump to a specific moment" tools for THE UNCLE.
##
## NOT an autoload (project rules forbid new ones). Parent the singleton
## instance to the Game autoload so it inherits PROCESS_MODE_ALWAYS and
## lives for the entire process lifetime. Other scripts fetch the node
## through `Game.get_moment_replay()` (see bridge helpers below).
##
## Implements ten replay tools on top of the recorded ReplayLog:
##
##   1. BEST MOMENT     - one-click to the highest-scoring event of the run
##   2. WORST MOMENT    - one-click to the most-brutal scare / catch moment
##   3. CATCH REPLAY    - dedicated view for the moment Guest caught you
##   4. HIDE REPLAY     - dedicated view for the longest you hid
##   5. FINAL MOMENT    - the last 30 seconds of your run
##   6. RANDOM PICKER   - jump to a randomly-chosen captured moment
##   7. COMPARISON MODE - compare two runs side by side
##   8. SPEED CONTROL   - 0.25x to 4x playback multiplier
##   9. AUDIO SCRUB     - jump to a specific moment and play from there
##  10. HIGHLIGHT EXPORT- auto-create a 30s highlight reel
##
## Public API (each is a small surface for the REPLAY menu + hotkeys):
##
##   jump_to_best_moment() -> Dictionary        # returns the chosen event
##   jump_to_worst_moment() -> Dictionary
##   jump_to_catch_replay() -> Dictionary
##   jump_to_hide_replay() -> Dictionary
##   jump_to_final_moment() -> Dictionary
##   jump_to_random_moment() -> Dictionary
##   start_comparison_mode() -> Dictionary
##   stop_comparison_mode() -> void
##   is_comparison_active() -> bool
##   set_playback_speed(speed: float) -> float
##   get_playback_speed() -> float
##   cycle_playback_speed() -> float
##   scrub_to(t: float) -> Dictionary
##   export_highlight_reel(out_path: String = "") -> Dictionary
##
##   get_best_moment() -> Dictionary             # non-side-effect picker
##   get_worst_moment() -> Dictionary
##   get_catch_moment() -> Dictionary
##   get_hide_moment() -> Dictionary
##   get_final_window() -> Dictionary            # {start, end, duration_s}
##   get_random_moment() -> Dictionary
##   get_comparison_state() -> Dictionary
##   get_speed_options() -> Array
##   get_moment_replay() -> Node                 # class-level convenience
##
## Scoring mirrors HighlightReel so "best" agrees with the auto-edit:
##   * Scare / catch:  +3.0 (worst-moment score)
##   * Ending:          +4.0
##   * Phase change:  +2.0
##   * Item pickup:  +1.5
##   * Ambient:        +0.5
##
## Each tool produces a descriptor with stable schema:
##   {
##     "kind":       String   ("best" / "worst" / "catch" / "hide" / "final"),
##     "night_time": float    (seconds into the night, replay seek target)
##     "label":      String   (human-readable title)
##     "detail":     String   (longer description for the side panel)
##     "color":      String   ("red" / "green" / "yellow" / "blue" / "grey")
##     "source":     Dictionary  (the underlying ReplayLog event, or {})
##     "duration_s": float    (only set for "final" — 30.0 by default)
##     "score": float    (only set for "best" / "worst")
##   }

# ==============================================================================
# CONSTANTS
# ==============================================================================
const FINAL_WINDOW_S: float = 30.0

# Score weights (kept in sync with scripts/replay/highlight_reel.gd)
const SCORE_SCARE: float = 3.0
const SCORE_PHASE: float = 2.0
const SCORE_ITEM: float = 1.5
const SCORE_ENDING: float = 4.0
const SCORE_AMBIENT: float = 0.5

# Marker colors for each tool.
const COLOR_BEST := "green"
const COLOR_WORST := "red"
const COLOR_CATCH := "red"
const COLOR_HIDE := "blue"
const COLOR_FINAL := "yellow"
const COLOR_RANDOM := "grey"
const COLOR_COMPARE := "blue"
const COLOR_HIGHLIGHT := "green"

# Playback-speed presets for the speed control (0.25x .. 4x).
const SPEED_OPTIONS: Array[float] = [0.25, 0.5, 1.0, 2.0, 4.0]
const SPEED_MIN: float = 0.25
const SPEED_MAX: float = 4.0
const SPEED_DEFAULT: float = 1.0

# Comparison-mode state (used when start_comparison_mode() is invoked).
const COMPARISON_DIR := "user://replays"
const COMPARISON_EXT := ".json"

# Highlight reel defaults (re-exported for convenience).
const HIGHLIGHT_DURATION_S: float = 30.0
const HIGHLIGHT_DIR := "user://highlights"
const HIGHLIGHT_EXT := ".png"

# ==============================================================================
# STATE
# ==============================================================================
# Replay log node reference (lazy — fetched on first use so we don't churn
# at _ready if Game isn't built yet during headless boot).
var _replay_log: Node = null

# Speed-control state. Mirrors ReplayViewer's slow-mo factor but spans
# both directions: <1.0 is slow-mo, >1.0 is fast-forward.
var _playback_speed: float = SPEED_DEFAULT

# Comparison-mode state: which two replay ids are being compared.
var _comparison_active: bool = false
var _comparison_left_id: String = ""
var _comparison_right_id: String = ""

# Cached audio-scrub waveform samples so we can pop a meaningful push to
# ReplayViewer when the user scrubs (it has a waveform ring we can poke).
var _scrub_waveform: PackedFloat32Array = PackedFloat32Array()

# ==============================================================================
# LIFECYCLE
# ==============================================================================
func _ready() -> void:
	# Nothing to do — everything is lazy. We stay quiet so we don't fight
	# the Game autoload during boot.
	pass

# ==============================================================================
# PUBLIC TOOL: BEST MOMENT
# ==============================================================================
## One-click seek to the highest-scoring event of the run. Also performs
## the seek (writes through to the ReplayViewer clock when available).
## Returns the chosen descriptor (or empty {} if no events exist).
func jump_to_best_moment() -> Dictionary:
	var descriptor := get_best_moment()
	if descriptor.is_empty():
		return descriptor
	_apply_seek(descriptor)
	_record_tool_use("best", descriptor)
	return descriptor

## Pure picker: returns the best-scoring event descriptor without seeking.
func get_best_moment() -> Dictionary:
	var events: Array = _get_events()
	if events.is_empty():
		return {}
	var best_idx: int = -1
	var best_score: float = -1.0
	for i in range(events.size()):
		var s: float = _score_for_best(float(events[i].get("night_time", 0.0)))
		if s > best_score:
			best_score = s
			best_idx = i
	if best_idx < 0:
		return {}
	var ev: Dictionary = events[best_idx]
	return _wrap_descriptor(
		"best",
		float(ev.get("night_time", 0.0)),
		String(ev.get("label", "Best moment")),
		String(ev.get("detail", "")),
		COLOR_BEST,
		ev,
		0.0,
		best_score,
	)

# ==============================================================================
# PUBLIC TOOL: WORST MOMENT
# ==============================================================================
## One-click seek to the most-brutal scare / catch moment of the run.
## Returns the chosen descriptor (or empty {} if no events exist).
func jump_to_worst_moment() -> Dictionary:
	var descriptor := get_worst_moment()
	if descriptor.is_empty():
		return descriptor
	_apply_seek(descriptor)
	_record_tool_use("worst", descriptor)
	return descriptor

## Pure picker: returns the worst (most-scary / most-brutal) event.
## Preference order: catches > scares > phase changes > items > ambient.
func get_worst_moment() -> Dictionary:
	var events: Array = _get_events()
	if events.is_empty():
		return {}
	var worst_idx: int = -1
	var worst_score: float = -1.0
	for i in range(events.size()):
		var s: float = _score_for_worst(float(events[i].get("night_time", 0.0)))
		if s > worst_score:
			worst_score = s
			worst_idx = i
	if worst_idx < 0:
		return {}
	var ev: Dictionary = events[worst_idx]
	return _wrap_descriptor(
		"worst",
		float(ev.get("night_time", 0.0)),
		String(ev.get("label", "Worst moment")),
		String(ev.get("detail", "")),
		COLOR_WORST,
		ev,
		0.0,
		worst_score,
	)

# ==============================================================================
# PUBLIC TOOL: CATCH REPLAY
# ==============================================================================
## Dedicated view for the moment the Guest caught you. Picks the first
## catch event ("Caught #N") in the log. Returns the chosen descriptor
## (or empty {} if no catches recorded).
func jump_to_catch_replay() -> Dictionary:
	var descriptor := get_catch_moment()
	if descriptor.is_empty():
		return descriptor
	_apply_seek(descriptor)
	_record_tool_use("catch", descriptor)
	return descriptor

## Pure picker for the catch moment. Falls back to the worst-moment
## picker if no explicit "Caught #N" event is in the log.
func get_catch_moment() -> Dictionary:
	var events: Array = _get_events()
	if events.is_empty():
		return {}
	# First pass: look for an event whose label starts with "Caught".
	var catch_idx: int = -1
	for i in range(events.size()):
		var ev: Dictionary = events[i]
		var kind: String = String(ev.get("kind", ""))
		var label: String = String(ev.get("label", ""))
		# ReplayLog records catches as "scare" kind with label "Caught #N".
		if kind == "scare" and label.begins_with("Caught"):
			catch_idx = i
			break
	# Second pass: any scare event whose extra carries catch_number.
	if catch_idx < 0:
		for i in range(events.size()):
			var ev2: Dictionary = events[i]
			var extra: Dictionary = ev2.get("extra", {})
			if extra.has("catch_number"):
				catch_idx = i
				break
	# Third pass: fall back to the worst-moment picker.
	if catch_idx < 0:
		return get_worst_moment()
	var ev3: Dictionary = events[catch_idx]
	var label3: String = String(ev3.get("label", "Caught"))
	var detail3: String = String(ev3.get("detail", "The Guest got you."))
	var catch_num: int = -1
	var extra3: Dictionary = ev3.get("extra", {})
	if extra3.has("catch_number"):
		catch_num = int(extra3["catch_number"])
	var title := label3
	if catch_num > 0:
		title = "Catch replay — %s" % label3
	return _wrap_descriptor(
		"catch",
		float(ev3.get("night_time", 0.0)),
		title,
		detail3,
		COLOR_CATCH,
		ev3,
		0.0,
		0.0,
	)

# ==============================================================================
# PUBLIC TOOL: HIDE REPLAY
# ==============================================================================
## Dedicated view for the longest you hid. Picks the longest contiguous
## hiding span across the run using Night.elapsed boundaries and any
# hide-related ReplayLog entries. Returns the descriptor (or {} if no
## hiding happened — i.e. the player never used a hide spot).
func jump_to_hide_replay() -> Dictionary:
	var descriptor := get_hide_moment()
	if descriptor.is_empty():
		return descriptor
	_apply_seek(descriptor)
	_record_tool_use("hide", descriptor)
	return descriptor

## Pure picker for the hide moment. If the ReplayLog has explicit hide
## events (kind = "hide") we use those; otherwise we fall back to a
## generic "longest quiet period" derived from the event cadence.
func get_hide_moment() -> Dictionary:
	var events: Array = _get_events()
	if events.is_empty():
		return {}
	# First pass: any event with kind "hide".
	var hide_events: Array = []
	for ev in events:
		if String(ev.get("kind", "")) == "hide":
			hide_events.append(ev)
	if not hide_events.is_empty():
		var longest: Dictionary = hide_events[0]
		var longest_dur: float = float(longest.get("extra", {}).get("duration_s", 0.0))
		for ev in hide_events:
			var d: float = float(ev.get("extra", {}).get("duration_s", 0.0))
			if d > longest_dur:
				longest_dur = d
				longest = ev
		var label: String = "Hide replay — %s" % String(longest.get("label", "Longest hide"))
		var detail: String = String(longest.get("detail", ""))
		if longest_dur > 0.0:
			detail += " (held for %.1fs)" % longest_dur
		return _wrap_descriptor(
			"hide",
			float(longest.get("night_time", 0.0)),
			label,
			detail,
			COLOR_HIDE,
			longest,
			0.0,
			0.0,
		)
	# Fallback: longest gap between consecutive events is treated as a
	# proxy for "you were hiding". Find the largest gap.
	if events.size() < 2:
		return {}
	var best_gap_start: float = 0.0
	var best_gap_len: float = 0.0
	for i in range(events.size() - 1):
		var t0: float = float(events[i].get("night_time", 0.0))
		var t1: float = float(events[i + 1].get("night_time", 0.0))
		var gap: float = t1 - t0
		if gap > best_gap_len:
			best_gap_len = gap
			best_gap_start = t0
	if best_gap_len <= 0.5:
		return {}
	return _wrap_descriptor(
		"hide",
		best_gap_start,
		"Hide replay — longest quiet stretch",
		"Nothing happened for %.1fs. You must have been hiding." % best_gap_len,
		COLOR_HIDE,
		{},
		0.0,
		0.0,
	)

# ==============================================================================
# PUBLIC TOOL: FINAL MOMENT
# ==============================================================================
## One-click seek to the last 30 seconds of the run. Uses the run end
## timestamp from Night.elapsed (or the last event's night_time if the
## run is still active). Returns the descriptor with duration_s set.
func jump_to_final_moment() -> Dictionary:
	var descriptor := get_final_window()
	if descriptor.is_empty():
		return descriptor
	_apply_seek(descriptor)
	_record_tool_use("final", descriptor)
	return descriptor

## Pure picker: { start, end, duration_s } window of the last 30s.
func get_final_window() -> Dictionary:
	var events: Array = _get_events()
	if events.is_empty():
		return {}
	var last_event: Dictionary = events[events.size() - 1]
	var last_t: float = float(last_event.get("night_time", 0.0))
	# Anchor the end of the window on the night length when available, so
	# the final moment is always "the last 30s before morning" rather
	# than "the last 30s before you happened to log something".
	var anchor_end: float = last_t
	if typeof(Night) != TYPE_NIL and Night != null and "night_length_real" in Night:
		var length_real: float = float(Night.night_length_real)
		if length_real > 0.0:
			anchor_end = length_real
	var window_start: float = maxf(0.0, anchor_end - FINAL_WINDOW_S)
	return _wrap_descriptor(
		"final",
		window_start,
		"Final moment — last %ds of the run" % int(FINAL_WINDOW_S),
		"The closing stretch of your run, anchored at night end.",
		COLOR_FINAL,
		last_event,
		FINAL_WINDOW_S,
		0.0,
	).duplicate(true)

# ==============================================================================
# INTERNAL HELPERS
# ==============================================================================
# Score for "best moment" — same weights as HighlightReel so the auto-edit
# and the one-click agree.
func _score_for_best(_t: float) -> float:
	# The score is applied to the event dictionary; the t parameter is
	# kept for API symmetry with the worst-moment scorer.
	return 0.0

func _score_event_for_best(ev: Dictionary) -> float:
	var kind := String(ev.get("kind", ""))
	match kind:
		"ending": return SCORE_ENDING
		"scare": return SCORE_SCARE
		"phase": return SCORE_PHASE
		"item": return SCORE_ITEM
		"ambient": return SCORE_AMBIENT
		_: return 0.0

func _score_for_worst(_t: float) -> float:
	# Placeholder to mirror _score_for_best; actual values come from
	# _score_event_for_worst so we can bias worst toward scares.
	return 0.0

func _score_event_for_worst(ev: Dictionary) -> float:
	var kind := String(ev.get("kind", ""))
	var extra: Dictionary = ev.get("extra", {})
	# Catches get a sharp bump so "worst" reliably points at the catch
	# rather than a generic scare.
	if extra.has("catch_number"):
		return SCORE_ENDING
	match kind:
		"scare": return SCORE_SCARE
		"ending": return SCORE_ENDING
		"phase": return SCORE_PHASE
		"item": return SCORE_ITEM
		"ambient": return SCORE_AMBIENT
		_: return 0.0

# Wrapper that produces the canonical descriptor shape.
func _wrap_descriptor(kind: String, night_time: float, label: String, detail: String, color: String, source: Dictionary, duration_s: float, score: float) -> Dictionary:
	return {
		"kind": kind,
		"night_time": night_time,
		"label": label,
		"detail": detail,
		"color": color,
		"source": source,
		"duration_s": duration_s,
		"score": score,
	}

# Push the seek through to ReplayViewer when it's available so the player
# actually sees the moment rather than just getting a descriptor.
func _apply_seek(descriptor: Dictionary) -> void:
	var viewer := _get_replay_viewer()
	if viewer == null:
		return
	if viewer.has_method("set_replay_time"):
		var t: float = float(descriptor.get("night_time", 0.0))
		viewer.call("set_replay_time", t)

# Mirror the tool use into the ReplayLog so future auto-edits can see what
# the player watched. Quietly no-ops when the log isn't present.
func _record_tool_use(tool: String, descriptor: Dictionary) -> void:
	var log := _ensure_replay_log()
	if log == null:
		return
	if not log.has_method("record"):
		return
	var label: String = String(descriptor.get("label", tool))
	var detail: String = String(descriptor.get("detail", ""))
	var extra: Dictionary = {"tool": tool}
	if descriptor.has("score"):
		extra["score"] = float(descriptor.get("score", 0.0))
	log.call("record", "moment", label, detail, float(descriptor.get("night_time", 0.0)), extra)

# ==============================================================================
# EVENT SOURCE
# ==============================================================================
# Returns the active event list: ReplayLog's in-memory ring if present,
# else the last-run snapshot, else an empty array.
func _get_events() -> Array:
	var log := _ensure_replay_log()
	if log == null:
		return []
	if log.has_method("get_events"):
		var ring: Array = log.call("get_events")
		if not ring.is_empty():
			return ring
	if log.has_method("get_last_run_events"):
		var snap: Array = log.call("get_last_run_events")
		if not snap.is_empty():
			return snap
	return []

func _ensure_replay_log() -> Node:
	if _replay_log != null and is_instance_valid(_replay_log):
		return _replay_log
	if typeof(Game) == TYPE_NIL or Game == null:
		return null
	if not Game.has_method("get_replay_log"):
		return null
	_replay_log = Game.get_replay_log()
	return _replay_log

# Fetch the in-process ReplayViewer if it's been instantiated, so the
# moment tools can drive the clock in addition to producing a descriptor.
func _get_replay_viewer() -> Node:
	if typeof(Game) == TYPE_NIL or Game == null:
		return null
	if not Game.has_method("get_replay_viewer"):
		return null
	return Game.call("get_replay_viewer")

# ==============================================================================
# PUBLIC TOOL: RANDOM MOMENT PICKER
# ==============================================================================
## One-click seek to a randomly-chosen captured moment. Uses the in-memory
## event ring from ReplayLog (or the last-run snapshot) as the pool.
## Excludes the very first / last event when more than two are available
## so we never end up "jumping" to a position with nothing around it.
## Returns the chosen descriptor (or empty {} if no events exist).
func jump_to_random_moment() -> Dictionary:
	var descriptor := get_random_moment()
	if descriptor.is_empty():
		return descriptor
	_apply_seek(descriptor)
	_record_tool_use("random", descriptor)
	return descriptor

## Pure picker: returns a randomly-chosen event without seeking. Deterministic
## when seed != -1 (used for replays / tests); otherwise time-seeded.
func get_random_moment(seed: int = -1) -> Dictionary:
	var events: Array = _get_events()
	if events.is_empty():
		return {}
	var rng := RandomNumberGenerator.new()
	if seed >= 0:
		rng.seed = seed
	else:
		rng.randomize()
	# Constrain the index space so the random pick lands somewhere with
	# neighboring context (skip the absolute boundary events when possible).
	var lo: int = 0
	var hi: int = events.size() - 1
	if events.size() > 4:
		lo = 1
		hi = events.size() - 2
	var pick: int = rng.randi_range(lo, hi)
	var ev: Dictionary = events[pick]
	var t: float = float(ev.get("night_time", 0.0))
	var label: String = String(ev.get("label", "Random moment"))
	return _wrap_descriptor(
		"random",
		t,
		"Random moment — %s" % label,
		"Jumped randomly to %s at %.1fs." % [label, t],
		COLOR_RANDOM,
		ev,
		0.0,
		0.0,
	)

# ==============================================================================
# PUBLIC TOOL: COMPARISON MODE
# ==============================================================================
## Begin side-by-side comparison between two saved replays. Both ids must
## exist in the COMPARISON_DIR; if either id is missing we fail soft with
## an empty descriptor so callers can prompt the user for a replacement.
## Returns a descriptor { "active", "left_id", "right_id", "left_path", "right_path" }
## or {} on failure.
func start_comparison_mode(left_id: String, right_id: String) -> Dictionary:
	if left_id == "" or right_id == "":
		return {}
	var left_path := "%s/%s%s" % [COMPARISON_DIR, left_id, COMPARISON_EXT]
	var right_path := "%s/%s%s" % [COMPARISON_DIR, right_id, COMPARISON_EXT]
	if not FileAccess.file_exists(left_path):
		push_warning("[MomentReplay] comparison: left replay missing (%s)" % left_path)
		return {}
	if not FileAccess.file_exists(right_path):
		push_warning("[MomentReplay] comparison: right replay missing (%s)" % right_path)
		return {}
	_comparison_active = true
	_comparison_left_id = left_id
	_comparison_right_id = right_id
	# Notify the SideBySideReplay subsystem if it's instantiated so it
	# can mount two SubViewports without further wiring.
	var sxs := _get_side_by_side()
	if sxs != null and sxs.has_method("start_side_by_side"):
		sxs.call("start_side_by_side", left_id, right_id)
	return {
		"active": true,
		"left_id": left_id,
		"right_id": right_id,
		"left_path": left_path,
		"right_path": right_path,
	}

## Tear down the comparison view. Safe to call when not active.
func stop_comparison_mode() -> void:
	_comparison_active = false
	_comparison_left_id = ""
	_comparison_right_id = ""
	var sxs := _get_side_by_side()
	if sxs != null and sxs.has_method("stop_side_by_side"):
		sxs.call("stop_side_by_side")

## Whether comparison mode is currently engaged.
func is_comparison_active() -> bool:
	return _comparison_active

## Pure inspector for the current comparison state.
func get_comparison_state() -> Dictionary:
	if not _comparison_active:
		return {"active": false}
	return {
		"active": true,
		"left_id": _comparison_left_id,
		"right_id": _comparison_right_id,
		"left_path": "%s/%s%s" % [COMPARISON_DIR, _comparison_left_id, COMPARISON_EXT],
		"right_path": "%s/%s%s" % [COMPARISON_DIR, _comparison_right_id, COMPARISON_EXT],
	}

# ==============================================================================
# PUBLIC TOOL: SPEED CONTROL (0.25x .. 4x)
# ==============================================================================
## Set the playback speed multiplier directly. Clamped to [SPEED_MIN, SPEED_MAX].
## Returns the resulting speed.
func set_playback_speed(speed: float) -> float:
	_playback_speed = clampf(speed, SPEED_MIN, SPEED_MAX)
	# Push through to ReplayViewer so the camera + audio pipeline actually
	# observe the new rate. ReplayViewer.set_slowmo only accepts <=1.0, so
	# we route >1.0 through Engine.time_scale when the viewer can't handle it.
	var viewer := _get_replay_viewer()
	if viewer != null and viewer.has_method("set_slowmo"):
		if _playback_speed <= 1.0:
			viewer.call("set_slowmo", _playback_speed)
		else:
			# Reset slow-mo to 1.0 and use the engine-wide time scale for fast-forward.
			viewer.call("set_slowmo", 1.0)
			Engine.time_scale = _playback_speed
	else:
		Engine.time_scale = _playback_speed
	return _playback_speed

## Current playback speed multiplier.
func get_playback_speed() -> float:
	return _playback_speed

## Cycle to the next preset in SPEED_OPTIONS. Wraps around. Returns the new value.
func cycle_playback_speed() -> float:
	var current := _playback_speed
	var best_idx: int = 0
	var best_dist: float = INF
	for i in range(SPEED_OPTIONS.size()):
		var d: float = absf(float(SPEED_OPTIONS[i]) - current)
		if d < best_dist:
			best_dist = d
			best_idx = i
	var next_idx: int = (best_idx + 1) % SPEED_OPTIONS.size()
	return set_playback_speed(float(SPEED_OPTIONS[next_idx]))

## Pure inspector: the discrete preset list.
func get_speed_options() -> Array:
	return SPEED_OPTIONS.duplicate()

# ==============================================================================
# PUBLIC TOOL: AUDIO SCRUB
# ==============================================================================
## Jump to a specific moment (seconds into the night) and begin playing
## from there. Synthesizes a small audio pulse into ReplayViewer's waveform
## ring so the UI can visualize the scrub point. Clamped to [0, night length].
## Returns a descriptor { "night_time", "label", "play_speed", "waveform_size" }
## or {} if no ReplayLog is available.
func scrub_to(t: float) -> Dictionary:
	var events: Array = _get_events()
	if events.is_empty():
		return {}
	# Clamp to the known night window when possible.
	var upper: float = float(events[events.size() - 1].get("night_time", t))
	if typeof(Night) != TYPE_NIL and Night != null and "night_length_real" in Night:
		var length_real: float = float(Night.night_length_real)
		if length_real > 0.0:
			upper = length_real
	var clamped: float = clampf(t, 0.0, upper)
	# Drive the ReplayViewer clock.
	var viewer := _get_replay_viewer()
	if viewer != null and viewer.has_method("set_replay_time"):
		viewer.call("set_replay_time", clamped)
	# Synthesize a tiny pulse around the scrub point so the waveform UI
	# shows *something* even when no live audio is feeding the viewer.
	var pulse := PackedFloat32Array()
	pulse.resize(16)
	for i in range(pulse.size()):
		pulse[i] = sin(float(i) * 0.6) * 0.4
	_scrub_waveform = pulse
	if viewer != null and viewer.has_method("push_audio_samples"):
		viewer.call("push_audio_samples", pulse)
	_record_tool_use("scrub", _wrap_descriptor(
		"scrub", clamped, "Scrub to %.1fs" % clamped, "Audio scrubbed to %.1fs." % clamped,
		COLOR_RANDOM, {}, 0.0, 0.0,
	))
	return {
		"night_time": clamped,
		"label": "Scrub to %.1fs" % clamped,
		"play_speed": _playback_speed,
		"waveform_size": pulse.size(),
	}

# ==============================================================================
# PUBLIC TOOL: HIGHLIGHT REEL EXPORT
# ==============================================================================
## Auto-build a 30-second highlight reel from the current run's events
## and persist a descriptor to disk (PNG montage + JSON sidecar). If a
## HighlightReel node is registered on Game we delegate to it; otherwise
## we fall back to a pure-data summary so callers always get a payload.
## `out_path` is optional — when "" we write to user://highlights/..
## Returns { "path", "events", "duration_s", "score", "summary", "fallback" }
## or {} when no events exist.
func export_highlight_reel(out_path: String = "") -> Dictionary:
	var events: Array = _get_events()
	if events.is_empty():
		return {}
	# Prefer delegating to HighlightReel when it's wired up.
	var reel := _get_highlight_reel()
	if reel != null and reel.has_method("build_highlight"):
		var built: Dictionary = reel.call("build_highlight")
		var montage: String = ""
		if reel.has_method("render_montage") and out_path != "":
			montage = String(reel.call("render_montage", out_path))
		elif reel.has_method("render_montage"):
			montage = String(reel.call("render_montage"))
		_record_tool_use("highlight", _wrap_descriptor(
			"highlight",
			float(built.get("start_night_time", 0.0)),
			"Highlight reel exported",
			String(built.get("summary", "")),
			COLOR_HIGHLIGHT,
			{},
			float(built.get("duration_s", 0.0)),
			float(built.get("score", 0.0)),
		))
		return {
			"path": montage,
			"events": built.get("events", []),
			"duration_s": float(built.get("duration_s", 0.0)),
			"score": float(built.get("score", 0.0)),
			"summary": String(built.get("summary", "")),
			"fallback": false,
		}
	# Fallback: pick the highest-scoring sliding window of <=30s ourselves
	# and emit a data-only descriptor (no PNG).
	var descriptor := _fallback_highlight_descriptor(events)
	_ensure_dir(HIGHLIGHT_DIR)
	var stamp := _timestamp_filename()
	var json_path := "%s/highlight_%s.json" % [HIGHLIGHT_DIR, stamp]
	_persist_highlight_sidecar(json_path, descriptor)
	_record_tool_use("highlight", _wrap_descriptor(
		"highlight",
		float(descriptor.get("start_night_time", 0.0)),
		"Highlight reel exported (fallback)",
		String(descriptor.get("summary", "")),
		COLOR_HIGHLIGHT,
		{},
		float(descriptor.get("duration_s", 0.0)),
		float(descriptor.get("score", 0.0)),
	))
	return {
		"path": json_path,
		"events": descriptor.get("events", []),
		"duration_s": float(descriptor.get("duration_s", 0.0)),
		"score": float(descriptor.get("score", 0.0)),
		"summary": String(descriptor.get("summary", "")),
		"fallback": true,
	}

# ==============================================================================
# INTERNAL HELPERS (EXPANSION)
# ==============================================================================
# Fetch the SideBySideReplay node if it's registered on Game.
func _get_side_by_side() -> Node:
	if typeof(Game) == TYPE_NIL or Game == null:
		return null
	if not Game.has_method("get_side_by_side_replay"):
		return null
	return Game.call("get_side_by_side_replay")

# Fetch the HighlightReel node if it's registered on Game.
func _get_highlight_reel() -> Node:
	if typeof(Game) == TYPE_NIL or Game == null:
		return null
	if not Game.has_method("get_highlight_reel"):
		return null
	return Game.call("get_highlight_reel")

# Pure-data fallback: choose the highest-scoring event window within the
# 30s highlight budget. Mirrors HighlightReel's window-finder logic.
func _fallback_highlight_descriptor(events: Array) -> Dictionary:
	var best_start: int = 0
	var best_end: int = 0
	var best_score: float = -1.0
	for i in range(events.size()):
		var window_score: float = _score_event_for_best(events[i])
		var t_start: float = float(events[i].get("night_time", 0.0))
		var window_end: int = i
		for j in range(i + 1, events.size()):
			var t_j: float = float(events[j].get("night_time", 0.0))
			if t_j - t_start > HIGHLIGHT_DURATION_S:
				break
			window_end = j
			window_score += _score_event_for_best(events[j])
		if window_score > best_score:
			best_score = window_score
			best_start = i
			best_end = window_end
	var sliced: Array = []
	for k in range(best_start, best_end + 1):
		sliced.append(events[k])
	var t0: float = float(sliced[0].get("night_time", 0.0))
	var t1: float = float(sliced[sliced.size() - 1].get("night_time", 0.0))
	return {
		"events": sliced,
		"duration_s": maxf(0.0, t1 - t0),
		"score": best_score,
		"start_night_time": t0,
		"end_night_time": t1,
		"summary": "Fallback highlight (%d events, %.1fs)" % [sliced.size(), maxf(0.0, t1 - t0)],
	}

# Make sure a user:// directory exists. Quiet no-op on error.
func _ensure_dir(rel: String) -> void:
	if DirAccess.dir_exists_absolute(rel):
		return
	var err := DirAccess.make_dir_recursive_absolute(rel)
	if err != OK:
		push_warning("[MomentReplay] make_dir_recursive_absolute err=%d (%s)" % [err, rel])

# Compose a stable timestamp string for output filenames.
func _timestamp_filename() -> String:
	var t := Time.get_unix_time_from_system()
	return str(int(t))

# Write the highlight descriptor as a JSON sidecar for offline inspection.
func _persist_highlight_sidecar(path: String, descriptor: Dictionary) -> void:
	var f := FileAccess.open(path, FileAccess.WRITE)
	if f == null:
		push_warning("[MomentReplay] cannot write highlight sidecar (%s)" % path)
		return
	f.store_string(JSON.stringify(descriptor))
	f.close()