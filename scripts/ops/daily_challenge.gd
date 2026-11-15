extends Node

## Daily Challenge Seed (live ops feature 1/5)
##
## Generates *today's* challenge config deterministically from the calendar
## date. Wraps and extends the existing Challenge system so the daily the
## player sees is reproducible across every device, no matter the timezone
## (we use the system local date — the player and their friends play the
## same nightly seed within ±1 day of each other).
##
## Why a separate file (not in challenge_mode.gd):
##   - challenge_mode is gameplay-authoritative. This file is *marketing / ops
##     facing* — it controls the daily message, badge, and the share-string
##     the player can paste on Discord.
##   - We can A/B-test the daily prompt copy without touching gameplay.
##
## Access:
##   Game.get_ops_daily().get_today_payload()
##   Game.get_ops_daily().get_share_string()
##   Game.get_ops_daily().is_completed_today()
##   Game.get_ops_daily().mark_completed_today()
##
## This file does NOT add new autoloads. It is parented to the Game autoload
## at runtime (see Game._ensure_ops_nodes).

# --- Public payload constants ----------------------------------------------
## Modifiers we roll for the daily. The pick is deterministic per date.
const POOL_TACTICS := [
	{"id": "sprint",      "label": "SPRINT",      "hint": "speed run — clock is your enemy"},
	{"id": "stealth",     "label": "STEALTH",     "hint": "no noise — he hears everything"},
	{"id": "torch",       "label": "TORCH",       "hint": "flashlight only — keep it close"},
	{"id": "no_tapes",    "label": "NO TAPES",    "hint": "skip the recordings — go straight"},
	{"id": "hide_master", "label": "HIDE MASTER", "hint": "hiding is your only weapon"},
	{"id": "pacifist",    "label": "PACIFIST",    "hint": "no traps — just survive"},
]

const POOL_THREATS := [
	{"id": "hungry",    "label": "HUNGRY GUEST",   "hint": "the Guest patrols twice as fast"},
	{"id": "lights",    "label": "LIGHTS OUT",     "hint": "every flicker costs ten seconds"},
	{"id": "patience",  "label": "THE LONG NIGHT", "hint": "the night is 20% longer"},
	{"id": "whispers",  "label": "WHISPERS",       "hint": "the radios keep you up"},
]

const POOL_FLAVOURS := [
	"SIDE: KITCHEN",
	"SIDE: BEDROOM",
	"SIDE: ATTIC",
	"SIDE: BASEMENT",
	"SIDE: HALLWAY",
	"SIDE: STUDY",
	"GUEST IS HUNGRY",
	"THE HOUSE REMEMBERS",
	"NO LIGHT TONIGHT",
	"DINNER FOR TWO",
	"DO NOT ANSWER",
	"NADEEM WAITS",
	"EVERY DOOR STICKS",
	"THE CLOCK IS WRONG",
	"HE LEFT A NOTE",
	"THE DINNER TABLE IS SET",
]

# --- Persistence ------------------------------------------------------------
const COMPLETED_PATH := "user://daily_completed.tres"

# --- Cached state -----------------------------------------------------------
var _cached_seed: int = 0
var _cached_date_key: String = ""
var _cached_payload: Dictionary = {}

signal daily_changed(seed: int, payload: Dictionary)
signal daily_completed(seed: int)

func _ready() -> void:
	# Pre-roll today's payload at boot so a UI panel that mounts after _ready
	# (most of them) gets an instant result.
	refresh_if_new_day()

## Returns today's date as YYYYMMDD integer (local time). Stable for the
## whole calendar day — every call inside the same day returns the same int.
func today_seed() -> int:
	var d := Time.get_datetime_dict_from_system()
	return int(d.year) * 10000 + int(d.month) * 100 + int(d.day)

## Returns the human-friendly date key ("2026-09-03"). Used to invalidate
## the in-memory cache if the day rolls over while the game is running.
func today_key() -> String:
	var d := Time.get_datetime_dict_from_system()
	return "%04d-%02d-%02d" % [int(d.year), int(d.month), int(d.day)]

## True if the cached payload is still valid (i.e. we're on the same
## calendar day as the last refresh). If false, refresh_if_new_day() will
## recompute.
func _is_cache_valid() -> bool:
	if _cached_date_key == "":
		return false
	return _cached_date_key == today_key()

## Force a recompute if the day rolled over. Cheap — just three pool lookups.
func refresh_if_new_day() -> Dictionary:
	if _is_cache_valid():
		return _cached_payload
	var seed_val := today_seed()
	var payload := _build_payload(seed_val)
	_cached_seed = seed_val
	_cached_date_key = today_key()
	_cached_payload = payload
	daily_changed.emit(seed_val, payload)
	return payload

## Returns the deterministic challenge config for today. Always re-rolls if
## the date changed since last call. The shape is:
##   {
##     "seed": 20260903,
##     "date_key": "2026-09-03",
##     "tactic": {id, label, hint},
##     "threat": {id, label, hint},
##     "flavour": "SIDE: KITCHEN",
##     "mode_token": "daily_tactic-stealth_threat-hungry",
##     "share_string": "Daily 2026-09-03 — STEALTH vs HUNGRY GUEST — SIDE: KITCHEN",
##   }
func get_today_payload() -> Dictionary:
	return refresh_if_new_day()

## Convenience: re-fetch the daily as a Challenge-mode identifier (the
## MODE_* string consumed by Challenge.activate(MODE_DAILY)). The existing
## challenge_mode.daily_seed picks up the same int via _today_seed(), so the
## random shuffles in-game line up with this payload.
func get_today_mode_token() -> String:
	var p := get_today_payload()
	return String(p.get("mode_token", ""))

## The line the player copies onto Discord / Twitter after they finish
## today's run. Pre-baked so the share button has zero runtime cost.
func get_share_string() -> String:
	var p := get_today_payload()
	return String(p.get("share_string", ""))

## True if the player has already cleared today's daily. Used by the
## Challenges menu to render a checkmark on the daily tile.
func is_completed_today() -> bool:
	var p := get_today_payload()
	return _read_completed_seed() == int(p.get("seed", 0))

## Flip the daily-completed flag for today. Idempotent — calling twice on
## the same day is a no-op.
func mark_completed_today() -> void:
	var p := get_today_payload()
	var seed_val := int(p.get("seed", 0))
	_write_completed_seed(seed_val)
	daily_completed.emit(seed_val)

## Markers persisted to disk so the flag survives game restarts. We store
## the *seed* rather than a bool so the file self-heals: a stale seed is
## automatically ignored (the comparison only matches today's seed).
func _read_completed_seed() -> int:
	if not ResourceLoader.exists(COMPLETED_PATH):
		return 0
	var f := FileAccess.open(COMPLETED_PATH, FileAccess.READ)
	if f == null:
		return 0
	var raw := f.get_as_text().strip_edges()
	f.close()
	if not raw.is_valid_int():
		return 0
	return int(raw)

func _write_completed_seed(seed_val: int) -> void:
	var f := FileAccess.open(COMPLETED_PATH, FileAccess.WRITE)
	if f == null:
		return
	f.store_string(str(seed_val))
	f.close()

# --- Internal: build the payload from a seed -------------------------------
func _build_payload(seed_val: int) -> Dictionary:
	var date_key := today_key()
	var s := int(seed_val)
	var tactic_idx: int = (s / 1) % POOL_TACTICS.size()
	var threat_idx: int = (s / 7) % POOL_THREATS.size()
	var flavour_idx: int = (s / 13) % POOL_FLAVOURS.size()
	var tactic: Dictionary = POOL_TACTICS[tactic_idx]
	var threat: Dictionary = POOL_THREATS[threat_idx]
	var flavour: String = POOL_FLAVOURS[flavour_idx]
	var mode_token := "daily_tactic-%s_threat-%s" % [String(tactic.id), String(threat.id)]
	var share := "Daily %s — %s vs %s — %s" % [
		date_key,
		String(tactic.label),
		String(threat.label),
		flavour,
	]
	return {
		"seed": s,
		"date_key": date_key,
		"tactic": tactic,
		"threat": threat,
		"flavour": flavour,
		"mode_token": mode_token,
		"share_string": share,
	}
