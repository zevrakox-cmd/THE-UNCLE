extends Node

## Live Events (live ops feature 5/5)
##
## Placeholder for *time-limited* events: a Halloween weekend where
## every tape plays in reverse, a "speedrun weekend" that double-dips
## speedrun rewards, a community-wide "no light night" on the 13th of
## each month. The shape is deliberately small so adding a new event
## in production is just a one-line append to the EVENTS table.
##
## In this build we ship a single static calendar — there is no remote
## feed. When the live ops team is ready to flip events on/off from a
## backend, replace the EVENTS array load with an HTTP fetch (same
## pattern as server_puzzle.gd) and the rest of the system keeps
## working.
##
## Access:
##   Game.get_ops_live_events().get_active_event()   -> Dictionary (or {})
##   Game.get_ops_live_events().get_upcoming(limit)  -> Array
##   Game.get_ops_live_events().is_event_active(id)  -> bool
##   Game.get_ops_live_events().time_until_next()    -> float (seconds)
##
## Event shape:
##   {
##     "id":          String,   # unique
##     "name":        String,   # display name (e.g. "REVERSE TAPES WEEKEND")
##     "tagline":     String,   # short marketing line for the menu
##     "starts_unix": int,      # epoch seconds (UTC)
##     "ends_unix":   int,      # epoch seconds (UTC)
##     "modifiers":   Dictionary, # key/value flags the gameplay layer reads
##     "reward_id":   String,   # optional achievement / challenge id
##   }

# --- Static event calendar ------------------------------------------------
## In a real build this would be fetched from ops/the-uncle/events.json.
## For now we ship a small fixed list so the system is exercised
## end-to-end on every boot. Add a row, restart, the event is live.
var EVENTS: Array = [
	{
		"id": "reverse_tapes_weekend",
		"name": "REVERSE TAPES WEEKEND",
		"tagline": "every tape plays backward — the messages arrive first",
		"starts_unix": 0,  # filled at runtime
		"ends_unix": 0,
		"modifiers": {"reverse_tapes": true, "double_tape_reward": true},
		"reward_id": "event_reverse_tapes",
	},
	{
		"id": "speedrun_saturday",
		"name": "SPEEDRUN SATURDAY",
		"tagline": "clock is the boss today — finish in 12 minutes or less",
		"starts_unix": 0,
		"ends_unix": 0,
		"modifiers": {"speedrun_window_active": true, "leaderboard_xp_x2": true},
		"reward_id": "event_speedrun_saturday",
	},
	{
		"id": "no_light_night",
		"name": "NO LIGHT NIGHT",
		"tagline": "your flashlight is a suggestion. good luck.",
		"starts_unix": 0,
		"ends_unix": 0,
		"modifiers": {"flashlight_drain_x3": true, "no_flashlight_starts_off": true},
		"reward_id": "event_no_light_night",
	},
]

## Rolling 14-day offset from boot — gives the static calendar a sense of
## time without hardcoding calendar dates that go stale. Replace with a
## real backend feed in production.
## Length (days) of each event's active window in the rolling calendar.
const ROLLING_WINDOW_DAYS := 14

# --- Runtime state ---------------------------------------------------------
var _initialized: bool = false
var _cache_active: Dictionary = {}
var _cache_valid_until: float = 0.0

## Emitted when the active event changes and a new event has just started.
signal event_started(event: Dictionary)
## Emitted when the active event changes and the previous event has ended.
signal event_ended(event: Dictionary)

func _ready() -> void:
	_init_events()
	_refresh_active()

func _process(_delta: float) -> void:
	# Cheap poll — only the active-event lookup runs every frame. We
	# cache the result for 1 second so the gameplay layer can call
	# is_event_active(id) freely without paying for it.
	if Time.get_ticks_msec() > _cache_valid_until:
		_refresh_active()

## Returns the currently-active event, or {} if none. If two events
## overlap (rare with the current calendar), the first one in EVENTS
## wins.
func get_active_event() -> Dictionary:
	if Time.get_ticks_msec() > _cache_valid_until:
		_refresh_active()
	return _cache_active

## Returns up to `limit` future events sorted by start time ascending.
## If `limit` is -1, returns everything.
func get_upcoming(limit: int = 3) -> Array:
	_init_events()
	var now := _now_unix()
	var out: Array = []
	for ev in EVENTS:
		var e: Dictionary = ev
		if int(e.get("starts_unix", 0)) > now:
			out.append(e)
	out.sort_custom(func(a, b): return int(a.get("starts_unix", 0)) < int(b.get("starts_unix", 0)))
	if limit >= 0 and out.size() > limit:
		out = out.slice(0, limit)
	return out

## True if the event with the given id is currently active. Empty id
## always returns false. O(1) after the first poll.
func is_event_active(event_id: String) -> bool:
	if event_id == "":
		return false
	return String(get_active_event().get("id", "")) == event_id

## Seconds until the next event starts. -1 if there are no upcoming
## events. Used by the main-menu countdown badge.
func time_until_next() -> float:
	var nxt := get_upcoming(1)
	if nxt.is_empty():
		return -1.0
	var start := int((nxt[0] as Dictionary).get("starts_unix", 0))
	var now := _now_unix()
	return float(max(0, start - now))

# --- Internals --------------------------------------------------------------
## Assign rolling start/end times so the static calendar feels alive.
## In a real build this would be replaced by an HTTP fetch.
func _init_events() -> void:
	if _initialized:
		return
	var now := _now_unix()
	# Cycle through the events one at a time. Each runs for one
	# ROLLING_WINDOW_DAYS block, staggered by the same length.
	for i in range(EVENTS.size()):
		var start := now + i * ROLLING_WINDOW_DAYS * 86400
		var endd := start + ROLLING_WINDOW_DAYS * 86400
		(EVENTS[i] as Dictionary)["starts_unix"] = start
		(EVENTS[i] as Dictionary)["ends_unix"] = endd
	_initialized = true

## Recompute the cached active event. Emits event_started / event_ended
## when the active id changes.
func _refresh_active() -> void:
	_init_events()
	var now := _now_unix()
	var found: Dictionary = {}
	for ev in EVENTS:
		var e: Dictionary = ev
		var s := int(e.get("starts_unix", 0))
		var en := int(e.get("ends_unix", 0))
		if now >= s and now < en:
			found = e
			break
	var prev_id := String(_cache_active.get("id", ""))
	var new_id := String(found.get("id", ""))
	if new_id != prev_id:
		if prev_id != "":
			event_ended.emit(_cache_active)
		if new_id != "":
			event_started.emit(found)
	_cache_active = found
	_cache_valid_until = Time.get_ticks_msec() + 1000.0

## Current epoch seconds. Wrapped so tests can stub it if needed.
func _now_unix() -> int:
	return int(Time.get_unix_time_from_system())
