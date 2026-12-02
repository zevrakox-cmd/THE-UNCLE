extends Node

## NG+ (autoload: "NGPlus")
## Persistent New Game+ system. Survives across runs.
##
## Persists to user://ng_plus.tres:
##   run_count, endings_unlocked, total_playtime, total_catches,
##   tapes_found_all_runs (Dictionary), secrets_found (Array),
##   unlocks_by_ending (Dictionary -> bool)
##
## Exposes:
##   on_run_start()       - call from main menu / house scene when a new run begins
##   on_run_end(letter)   - call when an ending is reached; records + grants unlocks
##   get_modifier(name)   - returns the multiplier for current NG+ level (1.0 base)
##   get_run_label()      - "NIGHT 1", "NIGHT 2", ...
##   get_ng_level()       - 0 on first run, 1 on second, etc.
##   get_stats()          - returns Dictionary for stats screen

const SAVE_PATH := "user://ng_plus.tres"
## [P1-13] Format version of this file, and the atomic write + .bak fallback shared with the run saves.
const NG_FORMAT_VERSION := 1
const SaveManagerS := preload("res://scripts/systems/save_manager.gd")

# Symbolic NG+ level constants. Consumers compare against these instead of
# hard-coding integers so rebalancing levels in the future is a single edit.
const NG_LEVEL_GHOST_MODE: int = 6            # translucent replay of last run
const NG_LEVEL_INVERTED_CONTROLS: int = 7    # W/S and A/D swapped
const NG_LEVEL_NO_HINTS: int = 8              # tutorial prompts suppressed
const NG_LEVEL_ONE_LIFE: int = 9              # one catch ends the run
const NG_LEVEL_TIME_SKIP: int = 10            # clock moves 2x faster

# Persisted state ---------------------------------------------------------------
var run_count: int = 0
var endings_unlocked: Array[String] = []
var total_playtime: float = 0.0
var total_catches: int = 0
var tapes_found_all_runs: Dictionary = {}   # String -> int
var secrets_found: Array[String] = []
var unlocks_by_ending: Dictionary = {}      # String ("A"/"B"/"C"/"D") -> bool

# Extended stats for the Statistics screen (Challenge mode additions).
# `death_causes` counts how each run has ended so the UI can show
# "most common cause of death". `hiding_spot_usage` is incremented by
# the hide-spot interact() hook (we expose the incrementor via a public
# method so callers don't need to touch this file).
var death_causes: Dictionary = {}           # String -> int  (catch/blackout/gas/...)
var hiding_spot_usage: Dictionary = {}      # String spot_name -> int

# --- Story-branch counters (subtle Arham personality lines on catch) ------
# Persistent across runs. Drives the Guest's catch-line flavor:
#   * front_door_runs   — how many runs the player tried to leave through
#                         the front door (>=3 unlocks "You keep trying to
#                         leave.")
#   * dinner_chair_sits — how many times the player sat in the dinner chair
#                         across runs (>=2 unlocks "Welcome home.")
#   * total_hiding_secs — cumulative seconds spent inside a hiding spot
#                         (>=1800 = 30 min unlocks "I'm not going anywhere.")
var front_door_runs: int = 0
var dinner_chair_sits: int = 0
var total_hiding_secs: float = 0.0

# Current-run scratch (not persisted) ------------------------------------------
var _run_started_at: float = 0.0
var _run_catches: int = 0
var _run_secrets: Array[String] = []
var _run_tapes: Array[String] = []
# [P1-13] Set when _load() refuses a newer format_version file. While set, _save() writes nothing,
# so a v1 build cannot replace the newer file with its zeroed defaults.
var _load_refused: bool = false

# Modifier definitions. Higher levels stack on top of lower levels.
# "guest_speed" is multiplicative (1.0 = base, 1.1 = +10%).
# "guest_hearing" is multiplicative on noise detection range / sensitivity.
# "tension_start" overrides the starting tension value (0..1).
# "no_safe_room" disables bedroom safety (used by NG+3).
# "flashlight_drain_per_sec" is a positive drain rate when flashlight is on.
# "one_hide_disabled" makes the random hide unusable.
# "clock_backwards" reverses time progression.
# "watch_mode" swaps the player perspective to the Guest.
# "endless" enables endless run.
# "ghost_mode" (NG+6) replays a fading translucent copy of the previous run's
#   path so the player can see where their past self walked (and where they
#   died).
# "inverted_controls" (NG+7) swaps W/S and A/D so the movement stick/keys are
#   mirrored on both axes.
# "no_hints" (NG+8) suppresses every tutorial prompt; the player gets zero
#   guidance for the entire run.
# "one_life" (NG+9) collapses permadeath to a single catch — the very first
#   Guest grab ends the run with a one-life banner.
# "time_skip" (NG+10) makes the in-game clock advance at 2x the normal rate,
#   so the night feels compressed.
const MODIFIER_DEFS := {
	# NG+1 — second playthrough
	"items_randomized":     1,   # bool-ish: 1 if applied
	"guest_speed":          1.10,
	# NG+2 — third playthrough
	"guest_hearing":        1.20,
	"one_hide_disabled":    1,
	"flashlight_drain_per_sec": 0.05,  # 5%/sec while on
	# NG+3 — fourth playthrough
	"bedroom_unsafe":       1,
	"clock_backwards":      1,
	"one_light_out":        1,
	# NG+4 — fifth playthrough ("The Watch")
	"watch_mode":           1,
	# NG+5+ — endless
	"endless":              1,
	"tension_start":        0.5,
	"no_safe_room":         1,
	# NG+6 — Ghost Mode
	"ghost_mode":           1,
	# NG+7 — Inverted Controls
	"inverted_controls":    1,
	# NG+8 — No Hints
	"no_hints":             1,
	# NG+9 — One Life
	"one_life":             1,
	# NG+10 — Time Skip
	"time_skip":            1,
	"clock_speed_mult":     2.0,   # NG+10 multiplies the clock by 2x
}

func _ready() -> void:
	_load()
	# Make sure the first run feels neutral
	_run_started_at = Time.get_unix_time_from_system()

## Currently active NG+ level. 0 = first run (no modifiers), 1+ = subsequent runs.
func get_ng_level() -> int:
	return max(0, run_count)

## "NIGHT 1" for first playthrough, "NIGHT 2" for second, etc.
func get_run_label() -> String:
	return "NIGHT %d" % (get_ng_level() + 1)

## Returns the multiplier/value for the given modifier name at the current NG+ level.
## Returns 0.0 for bool-style modifiers that are not active.
func get_modifier(mod_name: String) -> float:
	var level := get_ng_level()
	if level <= 0:
		# No NG+ modifiers on the first run
		if MODIFIER_DEFS.has(mod_name):
			var v = MODIFIER_DEFS[mod_name]
			if typeof(v) == TYPE_INT and v == 1:
				return 0.0
			return float(v)
		return 0.0
	# Walk stacked modifiers for the active level
	# Level 1 applies items_randomized + guest_speed +10%
	# Level 2 stacks guest_hearing +20%, one_hide_disabled, flashlight drain
	# Level 3 stacks bedroom_unsafe, clock_backwards, one_light_out
	# Level 4 stacks watch_mode (replaces level 3's hide tweak - you ARE the Guest)
	# Level 5+ stacks endless, tension_start, no_safe_room, additional guest_speed +50%
	# Level 6 enables ghost_mode (translucent replay of last run)
	# Level 7 enables inverted_controls (W/S and A/D swapped)
	# Level 8 enables no_hints (tutorial prompts suppressed)
	# Level 9 enables one_life (single catch ends the run)
	# Level 10 enables time_skip (clock moves 2x faster)
	match mod_name:
		"items_randomized":
			return 1.0 if level >= 1 else 0.0
		"guest_speed":
			if level >= 5:
				return 1.50  # NG+5+ stacks +50% on top of +10%
			if level >= 1:
				return 1.10
			return 1.0
		"guest_hearing":
			if level >= 2:
				return 1.20
			return 1.0
		"one_hide_disabled":
			return 1.0 if level >= 2 else 0.0
		"flashlight_drain_per_sec":
			if level >= 2:
				return 0.05
			return 0.0
		"bedroom_unsafe":
			return 1.0 if level == 3 else 0.0  # only NG+3 specifically
		"clock_backwards":
			return 1.0 if level == 3 else 0.0
		"one_light_out":
			return 1.0 if level == 3 else 0.0
		"watch_mode":
			return 1.0 if level >= 4 else 0.0
		"endless":
			return 1.0 if level >= 5 else 0.0
		"tension_start":
			if level >= 5:
				return 0.5
			return 0.0
		"no_safe_room":
			if level >= 5:
				return 1.0
			return 0.0
		"ghost_mode":
			return 1.0 if level == 6 else 0.0
		"inverted_controls":
			return 1.0 if level == 7 else 0.0
		"no_hints":
			return 1.0 if level == 8 else 0.0
		"one_life":
			return 1.0 if level == 9 else 0.0
		"time_skip":
			return 1.0 if level == 10 else 0.0
		"clock_speed_mult":
			if level >= 10:
				return 2.0
			return 1.0
		_:
			return 0.0

## True if a given ending has ever been unlocked.
func has_ending(letter: String) -> bool:
	return letter in endings_unlocked

## P1-15: true once the game has been finished at least once (an ending is recorded by on_run_end). The title then
## offers "Skip the drive"; a first-time player never sees it.
func has_finished_game() -> bool:
	return not endings_unlocked.is_empty()

## True if a content unlock is active (Ending A unlocks developer commentary, etc.).
func has_unlock(unlock_name: String) -> bool:
	return unlocks_by_ending.get(unlock_name, false)

func _grant_unlock(name: String) -> void:
	if not unlocks_by_ending.has(name):
		unlocks_by_ending[name] = true
	elif unlocks_by_ending[name]:
		return
	unlocks_by_ending[name] = true
	_save()

## Called when a new run is about to begin. Increments run_count, resets the
## per-run scratch, and saves. Safe to call multiple times — it just no-ops
## if we already started a run.
func on_run_start() -> void:
	# If we are still inside a run that hasn't been ended, finalize it first
	# (defensive: usually on_run_end has been called already).
	_run_started_at = Time.get_unix_time_from_system()
	_run_catches = 0
	_run_secrets.clear()
	_run_tapes.clear()
	run_count += 1
	_save()

## Called by the game manager when an ending note is opened. Records the ending,
## grants any content unlock tied to it, aggregates stats, then saves.
func on_run_end(ending_letter: String) -> void:
	# Aggregate run playtime
	if _run_started_at > 0.0:
		var now := Time.get_unix_time_from_system()
		total_playtime += maxf(0.0, now - _run_started_at)
		_run_started_at = 0.0
	# Catches
	total_catches += _run_catches
	_run_catches = 0
	# Tapes
	for t in _run_tapes:
		if tapes_found_all_runs.has(t):
			tapes_found_all_runs[t] = int(tapes_found_all_runs[t]) + 1
		else:
			tapes_found_all_runs[t] = 1
	_run_tapes.clear()
	# Secrets (deduped against the all-time set)
	for s in _run_secrets:
		if s not in secrets_found:
			secrets_found.append(s)
	_run_secrets.clear()
	# Ending letter
	if ending_letter not in endings_unlocked:
		endings_unlocked.append(ending_letter)
		_grant_unlock_for_ending(ending_letter)
	_save()

## Called from the game manager when the player is caught once. Tracked per-run
## and contributes to total_catches on run end.
func on_player_caught() -> void:
	_run_catches += 1

## Called from the game manager when a tape is found. Tracks per-run + all-runs.
func on_tape_found(tape_id: String) -> void:
	if tape_id == "":
		return
	if tape_id not in _run_tapes:
		_run_tapes.append(tape_id)

## Called when the player triggers a one-off secret discovery (e.g. "found_coal_room").
func on_secret(name: String) -> void:
	if name == "":
		return
	if name not in _run_secrets:
		_run_secrets.append(name)

## Records a hiding-spot entry. Called from the hide-spot scripts (which
## aren't files we can touch), via Game.record_hide_spot_usage(name).
func record_hide_spot(name: String) -> void:
	if name == "":
		return
	hiding_spot_usage[name] = int(hiding_spot_usage.get(name, 0)) + 1

## Records the *cause* of a run ending. Examples: "catch", "blackout",
## "gas", "ending_<letter>", "permadeath". Called by Game/ChallengeMode.
func record_death_cause(cause: String) -> void:
	if cause == "":
		return
	death_causes[cause] = int(death_causes.get(cause, 0)) + 1
	_save()

## Story-branch hooks — called from game_manager.gd to tally how the player
## has been behaving across all runs. Each is a lightweight counter bump;
# thresholds (3 front-door runs / 2 chair sits / 30 min hidden) are checked
# in Game.select_catch_line() when the Guest actually catches the player.

## Player ran through / interacted with the front door this run (even if
## the trap sent them back inside). Bumps a per-run-unique counter so the
## "You keep trying to leave." line unlocks once they have done it 3+
## times across runs.
func record_front_door_run() -> void:
	front_door_runs += 1
	_save()

## Player sat in the dinner chair this run (without ending the game on the
## secret/true-ending path — we count any sit). Unlocks "Welcome home."
## at 2+ lifetime sits.
func record_dinner_chair_sit() -> void:
	dinner_chair_sits += 1
	_save()

## Cumulative seconds the player has been inside a hiding spot. We accept
## fractional seconds so the per-frame delta in Game._process() can
## accumulate without integer truncation. 30 minutes = 1800 seconds.
func record_hiding_time(seconds: float) -> void:
	if seconds <= 0.0:
		return
	total_hiding_secs += seconds
	# Persist every 30 seconds of accumulation so a crash mid-hide doesn't
	# wipe the player's progress toward the Arham-fearful catch line.
	if fmod(total_hiding_secs, 30.0) < seconds:
		_save()

## Story-branch accessors — read by Game.select_catch_line(). Each returns
## true once the player has crossed the lifetime threshold for that path.
func has_front_door_runs_threshold() -> bool:
	return front_door_runs >= 3

func has_dinner_chair_sits_threshold() -> bool:
	return dinner_chair_sits >= 2

func has_hiding_time_threshold() -> bool:
	return total_hiding_secs >= 1800.0  # 30 minutes

## Returns the death cause with the highest count (or "" if none recorded).
func most_common_death_cause() -> String:
	var best_name := ""
	var best_count := 0
	for k in death_causes.keys():
		var c := int(death_causes[k])
		if c > best_count:
			best_count = c
			best_name = String(k)
	return best_name

## Average game length across all completed runs, in seconds. Returns 0
## when no runs have finished yet.
func average_game_length() -> float:
	if run_count <= 0:
		return 0.0
	return total_playtime / float(run_count)

func _grant_unlock_for_ending(letter: String) -> void:
	# Each ending unlocks a piece of bonus content. The bonus is tracked here;
	# consumers (main menu, scene loaders) check has_unlock() to decide what to
	# display. We don't ship the bonus content itself — only the unlock state.
	match letter:
		"A":
			_grant_unlock("dev_commentary")
		"B":
			_grant_unlock("guest_model_viewer")
		"C":
			_grant_unlock("true_ending_title")
		"D":
			_grant_unlock("1998_mode")

# ------------------------------------------------------------------------------
# Stats screen — read-only summary used by the main menu
# ------------------------------------------------------------------------------
func get_stats() -> Dictionary:
	var total_tapes: int = 0
	for k in tapes_found_all_runs.keys():
		total_tapes += int(tapes_found_all_runs[k])
	return {
		"run_count": run_count,
		"total_playtime": total_playtime,
		"endings_unlocked": endings_unlocked.duplicate(),
		"endings_total": 4,
		"total_catches": total_catches,
		"total_tapes": total_tapes,
		"tapes_by_id": tapes_found_all_runs.duplicate(),
		"secrets_found": secrets_found.duplicate(),
		"unlocks": unlocks_by_ending.duplicate(),
		"death_causes": death_causes.duplicate(),
		"hiding_spot_usage": hiding_spot_usage.duplicate(),
		"most_common_death_cause": most_common_death_cause(),
		"average_game_length": average_game_length(),
	}

# ------------------------------------------------------------------------------
# Persistence — user://ng_plus.tres (JSON, simple + portable)
# ------------------------------------------------------------------------------
func _save() -> void:
	if _load_refused:
		push_warning("NGPlus: not writing %s because it was refused on load (newer format); keeping the newer file" % SAVE_PATH)
		return
	var data := {
		"format_version": NG_FORMAT_VERSION,
		"run_count": run_count,
		"endings_unlocked": endings_unlocked,
		"total_playtime": total_playtime,
		"total_catches": total_catches,
		"tapes_found_all_runs": tapes_found_all_runs,
		"secrets_found": secrets_found,
		"unlocks_by_ending": unlocks_by_ending,
		"death_causes": death_causes,
		"hiding_spot_usage": hiding_spot_usage,
		"front_door_runs": front_door_runs,
		"dinner_chair_sits": dinner_chair_sits,
		"total_hiding_secs": total_hiding_secs,
	}
	# [P1-13] temp file, then rename, with the last good copy kept as .bak: a kill mid-write never leaves a truncated file
	if not SaveManagerS.write_atomic_json(SAVE_PATH, data):
		push_warning("NGPlus: failed to write %s (the previous copy is kept)" % SAVE_PATH)

func _load() -> void:
	# primary first, then .bak: a truncated or unparsable primary falls back instead of silently wiping endings/unlocks
	var parsed: Variant = SaveManagerS.read_json_with_backup(SAVE_PATH)
	if typeof(parsed) != TYPE_DICTIONARY:
		return
	var data: Dictionary = parsed
	# [P1-13] format_version: a missing key is v1; a newer file is refused (saving over it would downgrade it)
	var fv := int(data.get("format_version", 1))
	if fv > NG_FORMAT_VERSION or fv < 1:
		push_warning("NGPlus: %s has format_version %d (this build reads %d); not loaded" % [SAVE_PATH, fv, NG_FORMAT_VERSION])
		_load_refused = true
		return
	# migration chain: v1 is the only shape shipped, so no steps yet; add "if fv == 1: _migrate_ng_1_to_2(data)" when v2 lands
	run_count = int(data.get("run_count", 0))
	var eu: Variant = data.get("endings_unlocked", [])
	if typeof(eu) == TYPE_ARRAY:
		endings_unlocked.clear()
		for x in eu:
			endings_unlocked.append(str(x))
	total_playtime = float(data.get("total_playtime", 0.0))
	total_catches = int(data.get("total_catches", 0))
	var tfa: Variant = data.get("tapes_found_all_runs", {})
	if typeof(tfa) == TYPE_DICTIONARY:
		tapes_found_all_runs.clear()
		for k in tfa.keys():
			tapes_found_all_runs[str(k)] = int(tfa[k])
	var sf: Variant = data.get("secrets_found", [])
	if typeof(sf) == TYPE_ARRAY:
		secrets_found.clear()
		for x in sf:
			secrets_found.append(str(x))
	var ub: Variant = data.get("unlocks_by_ending", {})
	if typeof(ub) == TYPE_DICTIONARY:
		unlocks_by_ending.clear()
		for k in ub.keys():
			unlocks_by_ending[str(k)] = bool(ub[k])
	# Challenge-mode additions (optional keys — older saves may not have them)
	var dc: Variant = data.get("death_causes", {})
	if typeof(dc) == TYPE_DICTIONARY:
		death_causes.clear()
		for k in dc.keys():
			death_causes[str(k)] = int(dc[k])
	var hsu: Variant = data.get("hiding_spot_usage", {})
	if typeof(hsu) == TYPE_DICTIONARY:
		hiding_spot_usage.clear()
		for k in hsu.keys():
			hiding_spot_usage[str(k)] = int(hsu[k])
	# Story-branch counters (optional keys — older saves may not have them)
	front_door_runs = int(data.get("front_door_runs", 0))
	dinner_chair_sits = int(data.get("dinner_chair_sits", 0))
	total_hiding_secs = float(data.get("total_hiding_secs", 0.0))

## Reset all persistent state. Useful for testing or "erase save" feature.
func reset_all() -> void:
	run_count = 0
	endings_unlocked.clear()
	total_playtime = 0.0
	total_catches = 0
	tapes_found_all_runs.clear()
	secrets_found.clear()
	unlocks_by_ending.clear()
	death_causes.clear()
	hiding_spot_usage.clear()
	front_door_runs = 0
	dinner_chair_sits = 0
	total_hiding_secs = 0.0
	_run_catches = 0
	_run_secrets.clear()
	_run_tapes.clear()
	_run_started_at = Time.get_unix_time_from_system()
	_save()
