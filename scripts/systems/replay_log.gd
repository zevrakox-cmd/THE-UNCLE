extends Node

## ReplayLog — per-run event recorder for the REPLAY feature.
##
## NOT an autoload (project rules forbid new ones). Parent the singleton
## instance to the Game autoload so it inherits PROCESS_MODE_ALWAYS and
## lives for the entire process lifetime. Other scripts fetch the node
## through `Game.get_replay_log()`.
##
## Records every meaningful in-game event for the player to re-experience
## later from the main menu's REPLAY screen:
##
##   * Scare events (jumpscare, jump-scare-with-image, mimic appearance,
##     chair-turn, blackout, flashlight-die).
##   * Ambient events (clock drift, light burnout, fake knock, mimic
##     whisper, door creak, drip, dust-mote storm, breath on window).
##   * Phase transitions (Act 1 -> Act 2 -> ... -> Morning).
##   * Item pickups (tape, key, fuse, battery, photo).
##   * Ending triggers (which letter, at which night-time).
##
## Each event is a Dictionary with a stable schema so the REPLAY UI and
## cinematic replay can read it without per-event branching:
##
##   {
##     "kind":      String  ("scare" / "ambient" / "phase" / "item" / "ending"),
##     "label":     String  (short, human-readable name),
##     "detail":    String  (longer description for the side panel),
##     "color":     String  ("blue" / "red" / "green" / "yellow"),
##     "night_time": float  (seconds into the 45:00 night when it fired),
##     "ts":        String  (ISO timestamp at the moment of capture),
##     "extra":     Dictionary (kind-specific metadata: scare_id, item_id, ...)
##   }

const SaveManager = preload("res://scripts/systems/save_manager.gd")

# In-memory ring of events captured this run. Bounded so a long replay
# session with hundreds of scares can't grow without limit.
const MAX_EVENTS := 500

# Per-event "color" hints — used by the timeline and the REPLAY UI lists.
# Blue  = phase transition
# Red   = scare (any flavour)
# Green = item pickup
# Yellow = ending
const COLOR_PHASE := "blue"
const COLOR_SCARE := "red"
const COLOR_ITEM := "green"
const COLOR_ENDING := "yellow"
const COLOR_AMBIENT := "grey"

var events: Array = []

# Track which kinds we've already seen this run so we can de-duplicate
# noisy ambient things (e.g. dust-motes flicker every frame).
var _last_kind_at: Dictionary = {}

# Reference to the most recent run's events for the REPLAY menu when the
# player hasn't started a new run yet. We persist a copy to a sidecar
# JSON so the REPLAY menu survives across sessions.
const REPLAY_LOG_PATH := "user://replay_log.json"

# Snapshot the most recent completed run's events. Saved on run end so the
# REPLAY menu can show "what just happened" even after the player returns
# to the title screen.
var _last_run_snapshot: Array = []

func _ready() -> void:
	# Load any persisted last-run snapshot so the REPLAY menu can show
	# events from the previous session.
	_load_snapshot()

## Returns true when the named kind has fired within the last `cooldown_s`
# seconds. Lets callers avoid spamming the log with per-frame ambient noise.
func is_recent(kind: String, cooldown_s: float) -> bool:
	if not _last_kind_at.has(kind):
		return false
	return Night.elapsed - float(_last_kind_at[kind]) < cooldown_s

## Append an event to the in-memory log. Safe to call every frame (we cap
# the ring size). Optional `night_time` overrides Night.elapsed for tests
# / cinematic replays that re-play events out of chronological order.
func record(kind: String, label: String, detail: String = "", night_time: float = -1.0, extra: Dictionary = {}) -> void:
	var color := _color_for_kind(kind)
	var ts_seconds: float = night_time if night_time >= 0.0 else Night.elapsed
	var entry := {
		"kind": kind,
		"label": label,
		"detail": detail,
		"color": color,
		"night_time": ts_seconds,
		"ts": Time.get_datetime_string_from_system(true),
		"extra": extra.duplicate(),
	}
	events.append(entry)
	_last_kind_at[kind] = ts_seconds
	# Cap the in-memory ring.
	if events.size() > MAX_EVENTS:
		events = events.slice(events.size() - MAX_EVENTS, events.size())

func _color_for_kind(kind: String) -> String:
	match kind:
		"phase": return COLOR_PHASE
		"scare": return COLOR_SCARE
		"item": return COLOR_ITEM
		"ending": return COLOR_ENDING
		"ambient": return COLOR_AMBIENT
		_: return "white"

## Convenience wrappers so callers don't have to remember the schema.
func record_phase(phase_index: int, phase_name: String) -> void:
	record("phase", phase_name, "The night shifts into a new act.", -1.0, {"phase_index": phase_index})

func record_scare(label: String, detail: String = "", extra: Dictionary = {}) -> void:
	record("scare", label, detail, -1.0, extra)

func record_ambient(label: String, detail: String = "", extra: Dictionary = {}) -> void:
	record("ambient", label, detail, -1.0, extra)

func record_item(item_id: String, label: String, detail: String = "") -> void:
	record("item", label, detail, -1.0, {"item_id": item_id})

func record_ending(letter: String, label: String, detail: String = "") -> void:
	record("ending", "%s — %s" % [letter, label], detail, -1.0, {"letter": letter})

## Snapshot the current event log for the REPLAY menu and persist it to
# disk so it survives a return to the title screen.
func finalize_run(ending_letter: String = "") -> void:
	_last_run_snapshot = events.duplicate(true)
	_save_snapshot(ending_letter)

## Drop everything in preparation for a fresh run. Called from Game.reset_run.
func reset_run() -> void:
	events.clear()
	_last_kind_at.clear()

## Returns all events captured this run, oldest first.
func get_events() -> Array:
	return events.duplicate(true)

## Returns the snapshot taken at the end of the most recent completed run,
# or [] if there is no snapshot yet.
func get_last_run_events() -> Array:
	return _last_run_snapshot.duplicate(true)

## Returns events filtered by kind, in chronological order.
func get_events_by_kind(kind: String) -> Array:
	var out: Array = []
	for e in events:
		if String(e.get("kind", "")) == kind:
			out.append(e)
	return out

# -----------------------------------------------------------------------------
# Persistence (the REPLAY menu reads from the JSON snapshot file).
# -----------------------------------------------------------------------------
func _save_snapshot(ending_letter: String) -> void:
	var data := {
		"saved_at_iso": Time.get_datetime_string_from_system(true),
		"ending_letter": ending_letter,
		"events": _last_run_snapshot,
	}
	var f := FileAccess.open(REPLAY_LOG_PATH, FileAccess.WRITE)
	if f == null:
		push_warning("[ReplayLog] could not write %s" % REPLAY_LOG_PATH)
		return
	f.store_string(JSON.stringify(data, "\t"))
	f.close()

func _load_snapshot() -> void:
	if not FileAccess.file_exists(REPLAY_LOG_PATH):
		return
	var f := FileAccess.open(REPLAY_LOG_PATH, FileAccess.READ)
	if f == null:
		return
	var text := f.get_as_text()
	f.close()
	var parsed: Variant = JSON.parse_string(text)
	if typeof(parsed) != TYPE_DICTIONARY:
		return
	var data: Dictionary = parsed
	var ev: Variant = data.get("events", [])
	if typeof(ev) != TYPE_ARRAY:
		return
	_last_run_snapshot = []
	for entry in ev:
		if typeof(entry) == TYPE_DICTIONARY:
			_last_run_snapshot.append(entry)