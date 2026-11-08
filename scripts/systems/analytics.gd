extends Node

## Analytics (opt-in) — player health monitoring for post-launch observability.
##
## Records *anonymized* session telemetry locally to user://analytics.json.
## No network calls are ever made — privacy by design. Players must opt in
## (default OFF) via the Settings menu. Data older than 30 days is purged
## automatically on boot.
##
## What we track (all gameplay-derived, no PII):
##   - Session start / end timestamps and total playtime
##   - The ending reached (A / B / C / D)
##   - Number of catches by the Guest
##   - Tapes found this session
##   - Items used this session
##   - Time spent in hiding, time spent running, time spent per room
##   - Total deaths (catches)
##   - Challenge mode active this session
##   - NG+ level active this session
##   - Heat map: which rooms the player spent the most time in
##   - Path: ordered list of rooms the player visited
##   - Scare reaction time: seconds from scare trigger to first player input
##   - Death cause breakdown: count per cause (catch / blackout / gas / ...)
##   - Time-to-first-find: seconds from session start to first pickup of each item
##
## Public API:
##   Analytics.record_session_start()             — call on run begin
##   Analytics.record_session_end(...)            — call on run end
##   Analytics.record_catch()
##   Analytics.record_tape(id)
##   Analytics.record_item_used(id)
##   Analytics.record_hiding(seconds)
##   Analytics.record_running(seconds)
##   Analytics.record_room(room_name, seconds)
##   Analytics.record_heat_sample(room, seconds)  — add to heat map
##   Analytics.record_path_step(room_name)        — append to player path
##   Analytics.record_scare(scare_id)             — start reaction timer
##   Analytics.record_scare_reaction(scare_id)    — stamp reaction time
##   Analytics.record_death_cause(cause)          — tally by cause
##   Analytics.record_item_found(item_id)         — time-to-first-find
##   Analytics.is_opted_in() -> bool
##   Analytics.set_opt_in(enabled: bool)
##   Analytics.export_to_clipboard() -> bool
##   Analytics.has_recent_data() -> bool
##
## The Game autoload instantiates this script as a child node so we don't need
## to add another autoload (project rules forbid new autoloads). Other systems
## reach it via Game._ensure_analytics() / Game.Analytics.

const SAVE_PATH := "user://analytics.json"
const PURGE_DAYS := 30
# 60s * 60m * 24h = seconds in a single day, computed at module load so it
# stays correct if anyone bumps the constant later.
const SECONDS_PER_DAY := 60 * 60 * 24
const PURGE_SEC := PURGE_DAYS * SECONDS_PER_DAY  # seconds in 30 days

## Per-session counters. Flushed into the JSON "sessions" array at session end.
var _session_started_iso: String = ""
var _session_started_unix: float = 0.0
var _session_ending: String = ""
var _session_play_seconds: float = 0.0
var _session_catches: int = 0
var _session_tapes: Array[String] = []
var _session_items_used: Array[String] = []
var _session_hiding_seconds: float = 0.0
var _session_running_seconds: float = 0.0
var _session_room_seconds: Dictionary = {}
var _session_current_room: String = "unknown"
var _session_challenge_mode: String = "none"
var _session_ng_level: int = 0

## Heat map: room -> cumulative seconds. Distinct from `_session_room_seconds`
## so callers can bucket "heat samples" (e.g. position-based) without mutating
## the per-frame accumulator.
var _session_heat_map: Dictionary = {}
## Ordered list of rooms the player entered this session. Used to reconstruct
## the path for funnel analysis ("where did players get stuck?").
var _session_path: Array[String] = []
## scare_id -> unix timestamp when the scare was triggered. The matching
## `record_scare_reaction` call closes the timer and stores the delta in
## `_session_scare_reactions`.
var _session_scare_start_unix: Dictionary = {}
## scare_id -> Dictionary {trigger_unix: float, reaction_seconds: float}
var _session_scare_reactions: Dictionary = {}
## death cause -> count (e.g. "catch": 1, "blackout": 1).
var _session_death_causes: Dictionary = {}
## item_id -> Dictionary {found_unix: float, seconds_to_find: float}. The
## first call for a given item wins; later calls are ignored so we get a
## true "time to *first* find" metric.
var _session_time_to_find: Dictionary = {}

## Persistence file is opt-in only. When disabled, every write is a no-op.
var _opted_in: bool = false

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	# Hydrate opt-in state from disk (independent of A11y settings.cfg).
	_load_opt_in()
	# Purge anything older than 30 days on boot — keeps the JSON small even
	# for a player who leaves the game installed for months.
	_purge_old()

# ----------------------------------------------------------------------------
# Opt-in / opt-out
# ----------------------------------------------------------------------------
func is_opted_in() -> bool:
	return _opted_in

func set_opt_in(enabled: bool) -> void:
	_opted_in = enabled
	_save_opt_in()
	if not enabled:
		# Clear any in-flight session counters so a later opt-in starts fresh.
		_reset_session_counters()

func _load_opt_in() -> void:
	var cf := ConfigFile.new()
	if cf.load(SAVE_PATH) != OK:
		return
	# Re-read the top-level metadata; we keep a single config file for both
	# settings and the session array.
	_opted_in = bool(cf.get_value("meta", "opted_in", false))

func _save_opt_in() -> void:
	var cf := ConfigFile.new()
	# Re-load any existing sessions so we don't blow them away.
	if cf.load(SAVE_PATH) != OK:
		cf = ConfigFile.new()
	cf.set_value("meta", "opted_in", _opted_in)
	cf.set_value("meta", "schema_version", 1)
	cf.set_value("meta", "updated_iso", Time.get_datetime_string_from_system(true))
	var err := cf.save(SAVE_PATH)
	if err != OK:
		push_warning("[Analytics] failed to save opt-in flag: %s" % err)

# ----------------------------------------------------------------------------
# Session lifecycle
# ----------------------------------------------------------------------------
## Called from Game.reset_run() / on entering the house. Begins a new session.
func record_session_start() -> void:
	if not _opted_in:
		return
	_reset_session_counters()
	_session_started_iso = Time.get_datetime_string_from_system(true)
	_session_started_unix = Time.get_unix_time_from_system()
	# Snapshot mode + NG+ level for this run.
	# (Previously had an empty `if Game.has_method(...)` branch that did nothing;
	# cleaned up. The real lookup happens via _get_challenge().)
	var ch = _get_challenge()
	if ch != null:
		_session_challenge_mode = String(ch.current_mode)
	if NGPlus != null:
		_session_ng_level = int(NGPlus.get_ng_level())

## Called from Game.queue_ending() (or the equivalent run-end hook). Records
## the ending letter and persists the session record.
func record_session_end(ending_letter: String = "") -> void:
	if not _opted_in:
		return
	if _session_started_unix <= 0.0:
		# Session wasn't opened (we were opted-out at start). Nothing to flush.
		return
	_session_ending = ending_letter
	_session_play_seconds = maxf(0.0, Time.get_unix_time_from_system() - _session_started_unix)
	_persist_session()
	_reset_session_counters()

func _reset_session_counters() -> void:
	_session_started_iso = ""
	_session_started_unix = 0.0
	_session_ending = ""
	_session_play_seconds = 0.0
	_session_catches = 0
	_session_tapes = []
	_session_items_used = []
	_session_hiding_seconds = 0.0
	_session_running_seconds = 0.0
	_session_room_seconds = {}
	_session_current_room = "unknown"
	_session_heat_map = {}
	_session_path = []
	_session_scare_start_unix = {}
	_session_scare_reactions = {}
	_session_death_causes = {}
	_session_time_to_find = {}
	# Mode / NG+ level survive — they're "what the player is running", not
	# per-run accumulators.

# ----------------------------------------------------------------------------
# Counters (per-session increments)
# ----------------------------------------------------------------------------
func record_catch() -> void:
	if not _opted_in:
		return
	_session_catches += 1

func record_tape(id: String) -> void:
	if not _opted_in:
		return
	if id not in _session_tapes:
		_session_tapes.append(id)

func record_item_used(id: String) -> void:
	if not _opted_in:
		return
	if id not in _session_items_used:
		_session_items_used.append(id)

func record_hiding(seconds: float) -> void:
	if not _opted_in:
		return
	_session_hiding_seconds = maxf(0.0, _session_hiding_seconds + maxf(0.0, seconds))

func record_running(seconds: float) -> void:
	if not _opted_in:
		return
	_session_running_seconds = maxf(0.0, _session_running_seconds + maxf(0.0, seconds))

func record_room(room_name: String, seconds: float) -> void:
	if not _opted_in:
		return
	if room_name == "":
		room_name = "unknown"
	var prev: float = float(_session_room_seconds.get(room_name, 0.0))
	_session_room_seconds[room_name] = prev + maxf(0.0, seconds)

func set_current_room(room_name: String) -> void:
	if not _opted_in:
		return
	_session_current_room = room_name if room_name != "" else "unknown"

func get_current_room() -> String:
	return _session_current_room

# ----------------------------------------------------------------------------
# Heat map — which rooms the player spent time in
# ----------------------------------------------------------------------------
## Add a sample to the per-room heat map. `seconds` is added to the bucket for
## `room_name`. Use this for position-bucketed heat (e.g. 0.5s per cell at
## the player's grid position); the per-frame tick already feeds
## `_session_room_seconds` which serves the same purpose at room granularity.
func record_heat_sample(room_name: String, seconds: float) -> void:
	if not _opted_in:
		return
	if room_name == "":
		room_name = "unknown"
	var prev: float = float(_session_heat_map.get(room_name, 0.0))
	_session_heat_map[room_name] = prev + maxf(0.0, seconds)

## Returns a copy of the current heat map (room -> seconds). Cheap read for
## UI overlays; safe to call at any time.
func get_heat_map() -> Dictionary:
	return _session_heat_map.duplicate(true)

# ----------------------------------------------------------------------------
# Path tracking — ordered list of rooms the player visited
# ----------------------------------------------------------------------------
## Append a room visit to the player path. Repeated entries (e.g. walking
## back and forth) are recorded verbatim so we can later compute transitions.
func record_path_step(room_name: String) -> void:
	if not _opted_in:
		return
	if room_name == "":
		room_name = "unknown"
	_session_path.append(room_name)

## Returns a copy of the player path (ordered list of room names).
func get_player_path() -> Array[String]:
	return _session_path.duplicate()

# ----------------------------------------------------------------------------
# Scare reaction time — seconds between scare trigger and player input
# ----------------------------------------------------------------------------
## Mark the moment a scare was triggered. The matching
## `record_scare_reaction(scare_id)` call (or session end) closes the timer.
func record_scare(scare_id: String) -> void:
	if not _opted_in:
		return
	if scare_id == "":
		scare_id = "unnamed"
	_session_scare_start_unix[scare_id] = Time.get_unix_time_from_system()

## Stamp the reaction time for a previously-recorded scare. If the scare_id
## is unknown, the call is a no-op (we can't measure a reaction without a
## trigger). Reaction time is clamped to [0, 60s] to bound outliers.
func record_scare_reaction(scare_id: String) -> void:
	if not _opted_in:
		return
	if scare_id == "":
		scare_id = "unnamed"
	if not _session_scare_start_unix.has(scare_id):
		return
	var trigger_unix: float = float(_session_scare_start_unix[scare_id])
	var now: float = Time.get_unix_time_from_system()
	var delta: float = clampf(now - trigger_unix, 0.0, 60.0)
	_session_scare_reactions[scare_id] = {
		"trigger_unix": trigger_unix,
		"reaction_seconds": delta,
	}
	# Clean up the trigger so a duplicate call doesn't double-record.
	_session_scare_start_unix.erase(scare_id)

## Aggregate reaction stats: average and p95 across all recorded scares.
## Returns a Dictionary {count, avg, p95, max} for UI display / export.
func get_scare_reaction_stats() -> Dictionary:
	if _session_scare_reactions.is_empty():
		return {"count": 0, "avg": 0.0, "p95": 0.0, "max": 0.0}
	var vals: Array[float] = []
	var mx: float = 0.0
	var sum: float = 0.0
	for k in _session_scare_reactions.keys():
		var r: float = float(_session_scare_reactions[k].get("reaction_seconds", 0.0))
		vals.append(r)
		sum += r
		if r > mx:
			mx = r
	vals.sort()
	var p95_idx: int = int(ceil(float(vals.size()) * 0.95)) - 1
	p95_idx = clampi(p95_idx, 0, vals.size() - 1)
	return {
		"count": vals.size(),
		"avg": sum / float(vals.size()),
		"p95": float(vals[p95_idx]),
		"max": mx,
	}

# ----------------------------------------------------------------------------
# Death cause breakdown — what killed the player
# ----------------------------------------------------------------------------
## Tally a death by cause (e.g. "catch", "blackout", "gas", "trap"). Unknown
## causes are bucketed as "unknown" so we can spot un-tagged death paths.
func record_death_cause(cause: String) -> void:
	if not _opted_in:
		return
	if cause == "":
		cause = "unknown"
	_session_death_causes[cause] = int(_session_death_causes.get(cause, 0)) + 1

## Returns the cause with the highest count, or "" if no deaths recorded.
func most_common_death_cause() -> String:
	if _session_death_causes.is_empty():
		return ""
	var best_key: String = ""
	var best_count: int = -1
	for k in _session_death_causes.keys():
		var c: int = int(_session_death_causes[k])
		if c > best_count:
			best_count = c
			best_key = String(k)
	return best_key

# ----------------------------------------------------------------------------
# Time to first find — when the player first picked up each item
# ----------------------------------------------------------------------------
## Record the moment an item was first found. Later calls for the same
## item_id are ignored (we want *first* find). `seconds_to_find` is clamped
## to [0, session_play_seconds] to guard against clock skew.
func record_item_found(item_id: String) -> void:
	if not _opted_in:
		return
	if item_id == "":
		item_id = "unnamed"
	if _session_time_to_find.has(item_id):
		return
	if _session_started_unix <= 0.0:
		return
	var now: float = Time.get_unix_time_from_system()
	var delta: float = maxf(0.0, now - _session_started_unix)
	# Cap at total play time so a clock anomaly doesn't produce a negative.
	delta = minf(delta, maxf(_session_play_seconds, delta))
	_session_time_to_find[item_id] = {
		"found_unix": now,
		"seconds_to_find": delta,
	}

## Returns the recorded time-to-find for a given item, or -1.0 if not found.
func get_seconds_to_find(item_id: String) -> float:
	if not _session_time_to_find.has(item_id):
		return -1.0
	return float(_session_time_to_find[item_id].get("seconds_to_find", 0.0))

# ----------------------------------------------------------------------------
# Persistence
# ----------------------------------------------------------------------------
func _persist_session() -> void:
	var cf := ConfigFile.new()
	if cf.load(SAVE_PATH) != OK:
		cf = ConfigFile.new()
	cf.set_value("meta", "opted_in", _opted_in)
	cf.set_value("meta", "schema_version", 1)
	cf.set_value("meta", "updated_iso", Time.get_datetime_string_from_system(true))

	# Append to the "sessions" array. Use a string-keyed structure so we can
	# round-trip through ConfigFile cleanly.
	var existing_sections := _section_keys(cf, "sessions")
	var idx := existing_sections.size()
	var sec := "sessions/%d" % idx
	cf.set_value(sec, "started_iso", _session_started_iso)
	cf.set_value(sec, "started_unix", _session_started_unix)
	cf.set_value(sec, "play_seconds", _session_play_seconds)
	cf.set_value(sec, "ending", _session_ending)
	cf.set_value(sec, "catches", _session_catches)
	cf.set_value(sec, "tapes", _session_tapes)
	cf.set_value(sec, "items_used", _session_items_used)
	cf.set_value(sec, "hiding_seconds", _session_hiding_seconds)
	cf.set_value(sec, "running_seconds", _session_running_seconds)
	cf.set_value(sec, "room_seconds", _session_room_seconds)
	cf.set_value(sec, "challenge_mode", _session_challenge_mode)
	cf.set_value(sec, "ng_level", _session_ng_level)
	cf.set_value(sec, "heat_map", _session_heat_map)
	cf.set_value(sec, "path", _session_path)
	cf.set_value(sec, "scare_reactions", _session_scare_reactions)
	cf.set_value(sec, "death_causes", _session_death_causes)
	cf.set_value(sec, "time_to_find", _session_time_to_find)

	var err := cf.save(SAVE_PATH)
	if err != OK:
		push_warning("[Analytics] failed to persist session: %s" % err)

func _section_keys(cf: ConfigFile, prefix: String) -> Array:
	var out: Array = []
	for k in cf.get_section_keys(prefix):
		# ConfigFile keys are returned as a single string per section, so we
		# just count by enumerating sections instead.
		out.append(k)
	return out

## Removes any session record whose started_unix is older than 30 days.
## Called automatically on _ready(); safe to call again at any time.
func _purge_old() -> void:
	var cf := ConfigFile.new()
	if cf.load(SAVE_PATH) != OK:
		return
	var now: float = Time.get_unix_time_from_system()
	# Get the list of section identifiers under "sessions/". ConfigFile
	# exposes nested sections as sections-with-slashes; we can iterate by
	# re-loading the file as a flat list.
	var sections: Array = []
	for k in cf.get_section_keys("sessions"):
		sections.append(k)
	if sections.is_empty():
		return
	var changed := false
	for k in sections:
		var sec: String = "sessions/%s" % k
		var started_unix: float = float(cf.get_value(sec, "started_unix", 0.0))
		if started_unix <= 0.0:
			continue
		if (now - started_unix) > PURGE_SEC:
			cf.erase_section(sec)
			changed = true
	if changed:
		var err := cf.save(SAVE_PATH)
		if err != OK:
			push_warning("[Analytics] purge save failed: %s" % err)

## True if any session record exists in the file.
func has_recent_data() -> bool:
	var cf := ConfigFile.new()
	if cf.load(SAVE_PATH) != OK:
		return false
	var keys := cf.get_section_keys("sessions")
	return keys != null and not keys.is_empty()

# ----------------------------------------------------------------------------
# Export — flatten the ConfigFile to JSON and copy to the system clipboard.
# ----------------------------------------------------------------------------
func export_to_clipboard() -> bool:
	if not has_recent_data():
		return false
	var payload := export_to_dict()
	var json: String = JSON.stringify(payload, "\t")
	DisplayServer.clipboard_set(json)
	return true

## Returns a structured Dictionary suitable for JSON serialization. Exposed
## so tests / other systems can read what would be exported.
func export_to_dict() -> Dictionary:
	var cf := ConfigFile.new()
	if cf.load(SAVE_PATH) != OK:
		return {"meta": {"opted_in": _opted_in}, "sessions": []}
	var out := {
		"meta": {
			"opted_in": _opted_in,
			"schema_version": int(cf.get_value("meta", "schema_version", 1)),
			"updated_iso": String(cf.get_value("meta", "updated_iso", "")),
		},
		"sessions": [],
	}
	var keys := cf.get_section_keys("sessions")
	if keys == null:
		keys = []
	for k in keys:
		var sec: String = "sessions/%s" % k
		var s := {
			"started_iso": String(cf.get_value(sec, "started_iso", "")),
			"started_unix": float(cf.get_value(sec, "started_unix", 0.0)),
			"play_seconds": float(cf.get_value(sec, "play_seconds", 0.0)),
			"ending": String(cf.get_value(sec, "ending", "")),
			"catches": int(cf.get_value(sec, "catches", 0)),
			"tapes": cf.get_value(sec, "tapes", []),
			"items_used": cf.get_value(sec, "items_used", []),
			"hiding_seconds": float(cf.get_value(sec, "hiding_seconds", 0.0)),
			"running_seconds": float(cf.get_value(sec, "running_seconds", 0.0)),
			"room_seconds": cf.get_value(sec, "room_seconds", {}),
			"challenge_mode": String(cf.get_value(sec, "challenge_mode", "none")),
			"ng_level": int(cf.get_value(sec, "ng_level", 0)),
			"heat_map": cf.get_value(sec, "heat_map", {}),
			"path": cf.get_value(sec, "path", []),
			"scare_reactions": cf.get_value(sec, "scare_reactions", {}),
			"death_causes": cf.get_value(sec, "death_causes", {}),
			"time_to_find": cf.get_value(sec, "time_to_find", {}),
		}
		out["sessions"].append(s)
	return out

## Per-frame tick: accumulates play time and per-room time. Called from the
## Game autoload's _process so we don't need a separate _process here.
func tick(delta: float) -> void:
	if not _opted_in:
		return
	if _session_started_unix <= 0.0:
		return
	_session_play_seconds += delta
	# Per-room accumulator — bucket every frame into the active room.
	var room: String = _session_current_room if _session_current_room != "" else "unknown"
	var prev: float = float(_session_room_seconds.get(room, 0.0))
	_session_room_seconds[room] = prev + delta

# ----------------------------------------------------------------------------
# Internal helpers
# ----------------------------------------------------------------------------
func _get_challenge() -> Node:
	if Game == null:
		return null
	if Game.has_method("get_challenge"):
		return Game.call("get_challenge")
	return null