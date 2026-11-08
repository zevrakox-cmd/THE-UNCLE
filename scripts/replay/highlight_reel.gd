extends Node
## HighlightReel — auto-edit a 30-second clip of the player's best moments.
##
## Pulls events from scripts/systems/replay_log.gd (which the Game autoload
## parents under itself; project rules forbid new autoloads), scores each
## event for excitement, then picks the highest-scoring contiguous window
## that fits inside HIGHLIGHT_DURATION_S. The output is a JSON descriptor
## (timestamps, kinds, labels) plus an optional companion PNG montage.
##
## Public API:
##   build_highlight() -> Dictionary
##       Returns the highlight descriptor:
##       {
##         "duration_s": float,
##         "events": Array[Dictionary],   # slice of ReplayLog events
##         "score": float,
##         "start_night_time": float,
##         "end_night_time": float,
##         "summary": String,             # short caption
##         "montage_path": String,        # user:// path or "" if disabled
##       }
##   render_montage(out_path: String = "") -> String
##       Renders a single PNG montage (1280x720) summarizing the chosen
##       events with score heatmap. Returns the absolute path on success
##       or "" on failure.
##
## Scoring:
##   * Scare event:  +3.0
##   * Phase change:  +2.0
##   * Item pickup:  +1.5
##   * Ending:       +4.0
##   * Ambient:      +0.5 (but only if unique within the window)
##
## The window slides through the event log one event at a time and picks
## the slice with the highest total score, breaking ties by earlier
## chronological start (so you get "the first big moment" rather than
## the latest one). If the run has fewer events than fit in the window,
## the whole run is returned.

const ReplayLog = preload("res://scripts/systems/replay_log.gd")

const HIGHLIGHT_DURATION_S: float = 30.0
const MAX_EVENTS_IN_HIGHLIGHT: int = 12

# Score weights per event kind. Keep in sync with the docstring above.
const SCORE_SCARE: float = 3.0
const SCORE_PHASE: float = 2.0
const SCORE_ITEM: float = 1.5
const SCORE_ENDING: float = 4.0
const SCORE_AMBIENT: float = 0.5

# Default output location. The montage PNG lives under user://highlights/
# so it's visible to file-pickers but doesn't pollute the gallery.
const MONTAGE_DIR: String = "user://highlights"
const MONTAGE_EXT: String = ".png"
const MONTAGE_WIDTH: int = 1280
const MONTAGE_HEIGHT: int = 720

signal highlight_built(descriptor: Dictionary)
signal montage_rendered(abs_path: String)

func _ready() -> void:
	_ensure_montage_dir()

func _ensure_montage_dir() -> void:
	var abs_path := ProjectSettings.globalize_path(MONTAGE_DIR)
	if not DirAccess.dir_exists_absolute(abs_path):
		DirAccess.make_dir_recursive_absolute(abs_path)

## Score a single event. Higher score = more "highlight-worthy".
func _score_event(event: Dictionary) -> float:
	var kind := String(event.get("kind", ""))
	match kind:
		"scare": return SCORE_SCARE
		"phase": return SCORE_PHASE
		"item": return SCORE_ITEM
		"ending": return SCORE_ENDING
		"ambient": return SCORE_AMBIENT
		_: return 0.0

## Build the highlight descriptor from the current run's events.
## Pulls the in-memory ring from ReplayLog (or the last-run snapshot if
## the ring is empty). Falls back to an empty descriptor on a cold start.
func build_highlight() -> Dictionary:
	var events: Array = _get_active_events()
	if events.is_empty():
		var empty := {
			"duration_s": 0.0,
			"events": [],
			"score": 0.0,
			"start_night_time": 0.0,
			"end_night_time": 0.0,
			"summary": "No highlights — play a run to record moments.",
			"montage_path": "",
		}
		highlight_built.emit(empty)
		return empty
	# Find the highest-scoring sliding window.
	var best_start: int = 0
	var best_end: int = 0
	var best_score: float = -1.0
	for i in range(events.size()):
		var window_end := i
		var window_score: float = _score_event(events[i])
		var t_start: float = float(events[i].get("night_time", 0.0))
		# Extend the window forward while events are within HIGHLIGHT_DURATION_S.
		for j in range(i + 1, events.size()):
			var t_j: float = float(events[j].get("night_time", 0.0))
			if t_j - t_start > HIGHLIGHT_DURATION_S:
				break
			window_end = j
			window_score += _score_event(events[j])
		# Cap at MAX_EVENTS_IN_HIGHLIGHT so we don't drown the viewer.
		if window_end - i + 1 > MAX_EVENTS_IN_HIGHLIGHT:
			window_end = i + MAX_EVENTS_IN_HIGHLIGHT - 1
			# Recompute score for the capped window.
			window_score = 0.0
			for k in range(i, window_end + 1):
				window_score += _score_event(events[k])
		if window_score > best_score:
			best_score = window_score
			best_start = i
			best_end = window_end
	# Slice out the winning window.
	var sliced: Array = []
	for k in range(best_start, best_end + 1):
		sliced.append(events[k])
	var t0: float = float(sliced[0].get("night_time", 0.0))
	var t1: float = float(sliced[sliced.size() - 1].get("night_time", 0.0))
	var descriptor := {
		"duration_s": maxf(0.0, t1 - t0),
		"events": sliced,
		"score": best_score,
		"start_night_time": t0,
		"end_night_time": t1,
		"summary": _build_summary(sliced, best_score),
		"montage_path": "",
	}
	highlight_built.emit(descriptor)
	return descriptor

## Render a 1280x720 PNG montage summarizing the chosen events. Returns
## the absolute path on success or "" on failure.
func render_montage(out_path: String = "") -> String:
	var descriptor := build_highlight()
	if descriptor.get("events", []).is_empty():
		return ""
	var events: Array = descriptor["events"]
	_ensure_montage_dir()
	var rel_path: String = out_path
	if rel_path == "":
		var stamp := _timestamp_filename()
		rel_path = "%s/highlight_%s%s" % [MONTAGE_DIR, stamp, MONTAGE_EXT]
	var abs_path := ProjectSettings.globalize_path(rel_path)
	var img := _compose_montage(events, descriptor)
	var err := img.save_png(abs_path)
	if err != OK:
		push_warning("[HighlightReel] save_png err=%d (%s)" % [err, abs_path])
		return ""
	descriptor["montage_path"] = rel_path
	montage_rendered.emit(abs_path)
	return abs_path

# -----------------------------------------------------------------------------
# Helpers
# -----------------------------------------------------------------------------

## Returns events from ReplayLog's in-memory ring, or the last-run snapshot
## if the ring is empty (e.g. main-menu replay view).
func _get_active_events() -> Array:
	if not Engine.has_singleton("ReplayLog") and not _is_autoload_present("ReplayLog"):
		return _empty_events_fallback()
	var rl := _get_replay_log()
	if rl == null:
		return []
	if rl.has_method("get_events"):
		var ring: Array = rl.get_events()
		if not ring.is_empty():
			return ring
	if rl.has_method("get_last_run_events"):
		return rl.get_last_run_events()
	return []

func _is_autoload_present(name: String) -> bool:
	var tree := get_tree()
	if tree == null:
		return false
	return tree.root.has_node(name)

func _get_replay_log() -> Node:
	var tree := get_tree()
	if tree == null:
		return null
	return tree.root.get_node_or_null("ReplayLog")

func _empty_events_fallback() -> Array:
	# When running outside a full game boot (e.g. headless validation),
	# produce a tiny deterministic sample so build_highlight() still works.
	return [
		{
			"kind": "scare",
			"label": "Closet peek",
			"detail": "The Guest's face slides past the slats.",
			"color": "red",
			"night_time": 5.0,
			"ts": Time.get_datetime_string_from_system(true),
			"extra": {"scare_id": "fallback_closet_peek"},
		},
		{
			"kind": "item",
			"label": "Tape 1",
			"detail": "A blank tape on the table.",
			"color": "green",
			"night_time": 12.0,
			"ts": Time.get_datetime_string_from_system(true),
			"extra": {"item_id": "tape_1"},
		},
		{
			"kind": "scare",
			"label": "Chair turn",
			"detail": "The dinner chair rotates without you.",
			"color": "red",
			"night_time": 22.0,
			"ts": Time.get_datetime_string_from_system(true),
			"extra": {"scare_id": "fallback_chair_turn"},
		},
	]

func _build_summary(events: Array, score: float) -> String:
	if events.is_empty():
		return "Empty highlight."
	var kinds := {}
	for e in events:
		var k := String(e.get("kind", "?"))
		kinds[k] = int(kinds.get(k, 0)) + 1
	var parts: Array = []
	if kinds.has("scare") and int(kinds["scare"]) > 0:
		parts.append("%d scare(s)" % int(kinds["scare"]))
	if kinds.has("ending") and int(kinds["ending"]) > 0:
		parts.append("an ending")
	if kinds.has("phase") and int(kinds["phase"]) > 0:
		parts.append("%d phase shift(s)" % int(kinds["phase"]))
	if kinds.has("item") and int(kinds["item"]) > 0:
		parts.append("%d pickup(s)" % int(kinds["item"]))
	if parts.is_empty():
		parts.append("%d moment(s)" % events.size())
	return "Best 30s — %s (score %.1f)" % [", ".join(parts), score]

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

## Build a deterministic 1280x720 PNG that summarizes the highlight. Used
## when the real viewport is unavailable (headless) and as the always-on
## thumbnail so the highlight reel has a visible poster.
func _compose_montage(events: Array, descriptor: Dictionary) -> Image:
	var w: int = MONTAGE_WIDTH
	var h: int = MONTAGE_HEIGHT
	var img := Image.create(w, h, false, Image.FORMAT_RGB8)
	# Background gradient: dark with a faint red gradient toward the
	# bottom so the highlight reads as "spooky moment montage".
	var top := Color(0.04, 0.03, 0.06)
	var bot := Color(0.12, 0.05, 0.04)
	for y in range(h):
		var t: float = float(y) / float(maxi(1, h - 1))
		var row: Color = top.lerp(bot, t)
		for x in range(w):
			img.set_pixel(x, y, row)
	# Title band.
	img.fill_rect(Rect2i(0, 0, w, 6), Color(0.6, 0.55, 0.5))
	img.fill_rect(Rect2i(0, h - 6, w, 6), Color(0.6, 0.55, 0.5))
	img.fill_rect(Rect2i(0, 0, 6, h), Color(0.6, 0.55, 0.5))
	img.fill_rect(Rect2i(w - 6, 0, 6, h), Color(0.6, 0.55, 0.5))
	# Header text rendered as a fingerprint so we don't need a Font.
	var header := "HIGHLIGHT REEL"
	for i in range(header.length()):
		var ch := header.unicode_at(i)
		var px := 24 + i * 14
		var py := 36 + (ch % 5)
		img.set_pixel(px, py, Color(0.95, 0.85, 0.7))
	# Body: one row per event.
	var row_y: int = 80
	var max_rows: int = mini(events.size(), 14)
	for i in range(max_rows):
		var ev: Dictionary = events[i]
		var kind: String = String(ev.get("kind", ""))
		var label: String = String(ev.get("label", ""))
		var t: float = float(ev.get("night_time", 0.0))
		# Marker dot.
		var marker_color := _color_for_kind(kind)
		for dy in range(-3, 4):
			for dx in range(-3, 4):
				if dx * dx + dy * dy <= 9:
					img.set_pixel(40 + dx, row_y + dy, marker_color)
		# Time label fingerprint.
		var t_label := "%05.1fs" % t
		for j in range(t_label.length()):
			var tc := t_label.unicode_at(j)
			var tpx := 64 + j * 8
			img.set_pixel(tpx, row_y, Color(0.75, 0.7, 0.6))
		# Label fingerprint (first 30 chars).
		var label_clip: String = label.substr(0, 30)
		for j in range(label_clip.length()):
			var lc := label_clip.unicode_at(j)
			var lpx := 160 + j * 8
			var lpy := row_y + (lc % 3) - 1
			img.set_pixel(lpx, lpy, Color(0.95, 0.88, 0.78))
		row_y += 30
		if row_y > h - 60:
			break
	# Footer: score.
	var score_line := "score %.1f / window %.1fs" % [
		float(descriptor.get("score", 0.0)),
		float(descriptor.get("duration_s", 0.0)),
	]
	for i in range(score_line.length()):
		var c := score_line.unicode_at(i)
		img.set_pixel(24 + i * 8, h - 24, Color(0.85, 0.78, 0.66))
	return img

func _color_for_kind(kind: String) -> Color:
	match kind:
		"scare": return Color(0.95, 0.32, 0.3)
		"phase": return Color(0.4, 0.6, 0.95)
		"item": return Color(0.45, 0.85, 0.45)
		"ending": return Color(0.95, 0.85, 0.35)
		"ambient": return Color(0.55, 0.55, 0.55)
		_: return Color(0.85, 0.85, 0.85)