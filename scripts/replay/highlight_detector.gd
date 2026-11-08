extends Node

## HighlightDetector — feature 4 of 5: auto-find the best moments of a run.
##
## NOT an autoload (project rules forbid new ones). Parent the singleton
## instance to the Game autoload so it inherits PROCESS_MODE_ALWAYS and
## lives for the entire process lifetime. Other scripts fetch the node
## through `Game.get_highlight_detector()` (see bridge helpers below).
##
## Unlike HighlightReel (which picks one contiguous window), this module
## ranks *individual* events by their excitement, applies a recency bias,
## and de-duplicates near-identical moments so the player gets a clean
## list of distinct highlights rather than 14 chair-turns in a row.
##
## Public API (each is a small surface for the REPLAY menu + hotkeys):
##
##   detect_highlights(max_count: int = 5) -> Array[Dictionary]
##       Returns up to max_count ranked highlights.
##       Schema per item:
##         {
##           "rank":            int,
##           "night_time":     float,   # replay seek target
##           "label":           String,
##           "kind":            String,
##           "color":           String,
##           "score":           float,    # raw excitement score
##           "weighted":        float,    # score * recency_bias
##           "reasons":         Array[String],  # why it's a highlight
##           "source":          Dictionary,  # the underlying event
##         }
##   detect_top_one() -> Dictionary
##       Convenience: returns the single best highlight (or {} if none).
##   get_highlight_count() -> int
##   set_min_score_gap(g: float) -> void    # de-dup similar events
##   get_min_score_gap() -> float
##   reset() -> void                      # clears the cached ranking
##   get_highlight_detector() -> Node     # class-level convenience

# ==============================================================================
# CONSTANTS
# ==============================================================================
# Per-kind excitement weights. Mirrors HighlightReel so the two stay in sync.
const SCORE_SCARE: float = 3.0
const SCORE_PHASE: float = 2.0
const SCORE_ITEM: float = 1.5
const SCORE_ENDING: float = 4.0
const SCORE_AMBIENT: float = 0.5

# Recency: events that happen later in the night get a small boost so a
# big moment near the end isn't buried by earlier phase transitions.
const RECENCY_BIAS_MIN := 0.85
const RECENCY_BIAS_MAX := 1.20

# Minimum spread in `night_time` so we don't return 6 scare events that all
# happened in the same second as a "highlights list".
const MIN_TIME_SPREAD_S := 4.0

# Cap on cached highlights so memory stays bounded.
const MAX_CACHED := 16

# ==============================================================================
# STATE
# ==============================================================================
var _cached: Array = []
var _min_score_gap: float = 0.75  # events within this score are merged
var _cached_at_ms: int = 0  # wall-clock when _cached was built

# ==============================================================================
# LIFECYCLE
# ==============================================================================
func _ready() -> void:
	# Nothing to do; the detector is stateless until detect_highlights()
	# is called for the first time.
	pass

# ==============================================================================
# PUBLIC API
# ==============================================================================
## Detect up to `max_count` ranked highlights from the active replay log.
## Returns an empty array if no events are available.
func detect_highlights(max_count: int = 5) -> Array:
	if max_count <= 0:
		return []
	var events := _get_events()
	if events.is_empty():
		return []
	var ranked := _rank_all(events)
	var deduped := _dedupe(ranked)
	# Trim to max_count, but never exceed the deduped length.
	var limit: int = min(max_count, deduped.size())
	var out: Array = []
	for i in range(limit):
		var item: Dictionary = deduped[i]
		# Stamp the rank before emitting.
		item["rank"] = i + 1
		out.append(item)
	_cached = out
	_cached_at_ms = Time.get_ticks_msec()
	if out.size() > MAX_CACHED:
		_cached = out.slice(0, MAX_CACHED)
	return out

## Returns the single best highlight, or {} if no highlights exist.
func detect_top_one() -> Dictionary:
	var top := detect_highlights(1)
	if top.is_empty():
		return {}
	return top[0]

## Returns how many highlights are currently cached (from the last call).
func get_highlight_count() -> int:
	return _cached.size()

## Threshold below which two events with similar scores are considered
# duplicates. 0 = never dedupe by score, large = aggressive dedupe.
func set_min_score_gap(g: float) -> void:
	_min_score_gap = maxf(0.0, g)

func get_min_score_gap() -> float:
	return _min_score_gap

## Reset the cached ranking (e.g. when a new run starts).
func reset() -> void:
	_cached.clear()
	_cached_at_ms = 0

func get_cached_age_ms() -> int:
	if _cached_at_ms == 0:
		return 0
	return Time.get_ticks_msec() - _cached_at_ms

# ==============================================================================
# RANKING
# ==============================================================================
# Score every event individually, then apply a recency bias so late-night
# moments surface a little more reliably.
func _rank_all(events: Array) -> Array:
	# Compute the total run span so we can derive a 0..1 recency position.
	var t_min: float = INF
	var t_max: float = -INF
	for e in events:
		var t: float = float(e.get("night_time", 0.0))
		if t < t_min:
			t_min = t
		if t > t_max:
			t_max = t
	var span: float = maxf(1.0, t_max - t_min)
	var ranked: Array = []
	for e in events:
		var raw := _score_event(e)
		var t: float = float(e.get("night_time", 0.0))
		var pos01: float = clampf((t - t_min) / span, 0.0, 1.0)
		var bias: float = lerpf(RECENCY_BIAS_MIN, RECENCY_BIAS_MAX, pos01)
		var weighted: float = raw * bias
		var reasons := _reasons_for(e, raw, pos01)
		ranked.append({
			"night_time": t,
			"label": String(e.get("label", "")),
			"kind": String(e.get("kind", "")),
			"color": String(e.get("color", "grey")),
			"score": raw,
			"weighted": weighted,
			"reasons": reasons,
			"source": e,
		})
	# Sort by weighted score descending; ties broken by earlier time.
	ranked.sort_custom(func(a, b):
		if not is_equal_approx(float(a["weighted"]), float(b["weighted"])):
			return float(a["weighted"]) > float(b["weighted"])
		return float(a["night_time"]) < float(b["night_time"])
	)
	return ranked

func _score_event(event: Dictionary) -> float:
	var kind := String(event.get("kind", ""))
	match kind:
		"scare": return SCORE_SCARE
		"phase": return SCORE_PHASE
		"item": return SCORE_ITEM
		"ending": return SCORE_ENDING
		"ambient": return SCORE_AMBIENT
		_: return 0.0

# Generate human-readable reasons for why this moment is a highlight.
func _reasons_for(event: Dictionary, raw: float, recency_pos01: float) -> Array:
	var reasons: Array = []
	var kind := String(event.get("kind", ""))
	match kind:
		"scare":
			reasons.append("Scare event")
		"ending":
			reasons.append("Ending trigger")
		"phase":
			reasons.append("Phase shift")
		"item":
			reasons.append("Key pickup")
		"ambient":
			reasons.append("Ambient beat")
	if raw >= SCORE_ENDING:
		reasons.append("Top-tier excitement")
	if recency_pos01 >= 0.75:
		reasons.append("Late-night moment")
	if String(event.get("color", "")) == "red":
		reasons.append("High-tension color cue")
	return reasons

# ==============================================================================
# DE-DUPLICATION
# ==============================================================================
# Drop near-identical moments so the list reads cleanly. Two events are
# considered duplicates when their `kind` matches, their scores are within
# `_min_score_gap`, and they happen within MIN_TIME_SPREAD_S of each other.
# The lower-weighted of the two is dropped.
func _dedupe(ranked: Array) -> Array:
	var out: Array = []
	var seen_kinds: Array = []
	for cand in ranked:
		var drop := false
		for kept in out:
			if String(cand["kind"]) != String(kept["kind"]):
				continue
			var dt: float = absf(float(cand["night_time"]) - float(kept["night_time"]))
			if dt > MIN_TIME_SPREAD_S:
				continue
			var ds: float = absf(float(cand["weighted"]) - float(kept["weighted"]))
			if ds <= _min_score_gap:
				drop = true
				break
		if not drop:
			out.append(cand)
	# Track seen kinds for diagnostics (kept around for future extension).
	seen_kinds.clear()
	for r in out:
		seen_kinds.append(String(r["kind"]))
	return out

# ==============================================================================
# EVENT SOURCE
# ==============================================================================
func _get_events() -> Array:
	# Prefer the in-memory ring via Game.get_replay_log(); fall back to the
	# last-run snapshot for the main-menu replay view.
	if typeof(Game) == TYPE_NIL or Game == null:
		return []
	if not Game.has_method("get_replay_log"):
		return []
	var log: Node = Game.get_replay_log()
	if log == null:
		return []
	if log.has_method("get_events"):
		var ring: Array = log.call("get_events")
		if not ring.is_empty():
			return ring
	if log.has_method("get_last_run_events"):
		return log.call("get_last_run_events")
	return []