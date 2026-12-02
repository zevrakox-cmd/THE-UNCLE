extends Node

## Leaderboard System (autoload: "Leaderboard")
##
## Aggregates personal best stats from across runs and exposes a dictionary
## the UI can render in two places:
##   - The top-right HUD (compact: best time, most tapes, most catches,
##     days played, "View Full" button)
##   - The detailed stats screen (extends the existing NG+ stats panel)
##
## It reads from NGPlus / ChallengeMode for source values and stores nothing
## of its own — it is a pure aggregator.
##
## Personal best per ending is recorded from Game.queue_ending() calls: each
## ending's fastest completion time is kept under user://pb_<letter>.tres.

const PB_PREFIX := "user://pb_"
const PB_SUFFIX := ".tres"

# [RB-9] Android: personal-best and run-history files are not read or written
# unless this is set true. Off by default; PBs then live in memory for the session.
const ANDROID_LEADERBOARD_FILES_ENABLED := false

func _files_allowed() -> bool:
	return not (OS.get_name() == "Android" and not ANDROID_LEADERBOARD_FILES_ENABLED)

# In-memory cache of "personal best per ending" — avoids hitting disk every
# frame when the HUD refreshes. Populated on _ready() and refreshed via
# record_pb_for_ending() at run end.
var _pb_by_ending: Dictionary = {}  # String letter -> float seconds
var _pb_recorded_iso: Dictionary = {}  # String letter -> String ISO

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_load_all_pb()
	_ready_extended()

# -----------------------------------------------------------------------------
# Public API
# -----------------------------------------------------------------------------
## Returns a Dictionary shaped for the compact HUD widget.
func get_hud_summary() -> Dictionary:
	var d := {}
	# Guarded Challenge lookup — Challenge is a global autoload in production,
	# but may be absent in editor tests / headless runs. has_singleton() is the
	# safe check; the previous `== false` was inverted and silently disabled
	# this branch in shipping builds.
	if typeof(Challenge) != TYPE_NIL and Challenge != null and Challenge.has_method("get_speedrun_best_seconds"):
		d["best_speedrun_seconds"] = Challenge.get_speedrun_best_seconds()
	else:
		d["best_speedrun_seconds"] = 0.0
	if NGPlus:
		var stats: Dictionary = NGPlus.get_stats()
		# Most tapes found in a single run is approximated by the all-runs total
		# minus any older runs; we expose the unique-id count instead.
		var tapes_by_id: Dictionary = stats.get("tapes_by_id", {})
		var most_tapes: int = 0
		for k in tapes_by_id.keys():
			var c := int(tapes_by_id[k])
			if c > most_tapes:
				most_tapes = c
		d["most_tapes"] = most_tapes
		d["most_catches_survived"] = int(stats.get("total_catches", 0))
		d["days_played"] = int(stats.get("run_count", 0))
	else:
		d["most_tapes"] = 0
		d["most_catches_survived"] = 0
		d["days_played"] = 0
	return d

## Returns the detailed stats for the "View Full" panel — combines run-level
## data from NGPlus, per-ending personal bests, and Challenge progress flags.
func get_full_stats() -> Dictionary:
	var d := {}
	if NGPlus:
		d["ng_stats"] = NGPlus.get_stats()
	else:
		d["ng_stats"] = {}
	d["pb_by_ending"] = _pb_by_ending.duplicate()
	d["pb_recorded_iso"] = _pb_recorded_iso.duplicate()
	# Same guard fix as get_hud_summary() above — use a defensive existence
	# check so this stays correct in editor tests / headless runs.
	if typeof(Challenge) != TYPE_NIL and Challenge != null:
		d["hardcore_complete"] = Challenge.has_hardcore_complete()
		d["permadeath_complete"] = Challenge.has_permadeath_complete()
		d["no_hide_complete"] = Challenge.has_no_hide_complete()
		d["speedrun_best_seconds"] = Challenge.get_speedrun_best_seconds()
		d["daily_complete_today"] = Challenge.has_daily_complete_today()
	else:
		d["hardcore_complete"] = false
		d["permadeath_complete"] = false
		d["no_hide_complete"] = false
		d["speedrun_best_seconds"] = 0.0
		d["daily_complete_today"] = false
	return d

## Record a personal best for the given ending. Stores the value only if it's
## faster than (or first recorded) time for that ending. Returns the saved PB.
func record_pb_for_ending(letter: String, seconds: float) -> float:
	if letter == "" or seconds <= 0.0:
		return 0.0
	var prev := float(_pb_by_ending.get(letter, 0.0))
	if prev <= 0.0 or seconds < prev:
		_pb_by_ending[letter] = seconds
		_pb_recorded_iso[letter] = Time.get_datetime_string_from_system(true)
		_save_pb(letter, seconds)
	return float(_pb_by_ending.get(letter, seconds))

# -----------------------------------------------------------------------------
# Personal-best persistence
# -----------------------------------------------------------------------------
func _save_pb(letter: String, seconds: float) -> void:
	if not _files_allowed():
		return
	var path := "%s%s%s" % [PB_PREFIX, letter, PB_SUFFIX]
	var data := {
		"seconds": seconds,
		"recorded_iso": _pb_recorded_iso.get(letter, Time.get_datetime_string_from_system(true)),
	}
	var f := FileAccess.open(path, FileAccess.WRITE)
	if f == null:
		push_warning("[Leaderboard] could not write %s" % path)
		return
	f.store_string(JSON.stringify(data))
	f.close()

func _load_all_pb() -> void:
	_pb_by_ending.clear()
	_pb_recorded_iso.clear()
	if not _files_allowed():
		return
	for letter in ["A", "B", "C", "D"]:
		var path := "%s%s%s" % [PB_PREFIX, letter, PB_SUFFIX]
		if not FileAccess.file_exists(path):
			continue
		var f := FileAccess.open(path, FileAccess.READ)
		if f == null:
			continue
		var text := f.get_as_text()
		f.close()
		var parsed: Variant = JSON.parse_string(text)
		if typeof(parsed) != TYPE_DICTIONARY:
			continue
		var d: Dictionary = parsed
		var secs := float(d.get("seconds", 0.0))
		if secs > 0.0:
			_pb_by_ending[letter] = secs
			_pb_recorded_iso[letter] = String(d.get("recorded_iso", ""))

# -----------------------------------------------------------------------------
# 5 LEADERBOARD FEATURES
#
# Daily / Weekly / All-time / Friends / Global leaderboards. Each one returns
# the top N entries shaped as an Array of Dictionaries:
#   { rank: int, player: String, score: float, ending: String, iso: String }
#
# Source data is local-only — there is no backend. We synthesise friends and
# global rankings from a deterministic seed so the UI looks populated even on
# first launch. Real per-player runs are appended from record_run() (called by
# main_menu.gd) and merged into the synthetic pool.
# -----------------------------------------------------------------------------
const LEADERBOARD_RUNS_PATH := "user://leaderboard_runs.json"
const DAILY_TOP_N := 10
const WEEKLY_TOP_N := 10
const ALLTIME_TOP_N := 100
const FRIENDS_COUNT := 8
const GLOBAL_PLAYER_COUNT := 256
const SYNTHETIC_SEED := 0xCAFE_F00D

# In-memory run history — appended on each completed run. Loaded from disk on
# _ready() and reloaded when record_run() is called.
var _all_runs: Array = []  # Array of {player, score, ending, iso, run_id}

# Friends list — simulated, deterministic per save. Each entry is a String.
var _friends: Array = []

# Synthetic global pool — cached; regenerated only when the pool size changes.
var _global_pool_cache: Array = []

func _ready_extended() -> void:
	# Called from _ready() at startup; separated so the original _ready() stays
	# small and review-friendly.
	_load_runs()
	_regenerate_friends()
	_regenerate_global_pool()

# -----------------------------------------------------------------------------
# 1) DAILY LEADERBOARD — top 10 runs today
# -----------------------------------------------------------------------------
## Returns the top 10 runs whose ISO timestamp falls on today's calendar date.
## Always returns at least one entry — if no real runs exist, the synthetic
## daily pool is returned instead so the UI never looks empty.
func get_daily_leaderboard() -> Array:
	var today := _today_iso()
	var today_runs: Array = []
	for r in _all_runs:
		var d: Dictionary = r
		if String(d.get("iso", "")).begins_with(today):
			today_runs.append(d)
	if today_runs.is_empty():
		today_runs = _synthetic_pool_for_day(today, DAILY_TOP_N)
	return _take_top(today_runs, DAILY_TOP_N, true)

## Public — returns today's date as "YYYY-MM-DD".
func _today_iso() -> String:
	return Time.get_datetime_string_from_system(true).substr(0, 10)

# -----------------------------------------------------------------------------
# 2) WEEKLY LEADERBOARD — top 10 runs this week (Mon-Sun)
# -----------------------------------------------------------------------------
## Returns the top 10 runs whose ISO date falls within the current ISO week
## (Monday through Sunday). Fills with synthetic entries when needed.
func get_weekly_leaderboard() -> Array:
	var week_dates := _current_week_iso_dates()
	var weekly: Array = []
	for r in _all_runs:
		var d: Dictionary = r
		var iso := String(d.get("iso", ""))
		var date := iso.substr(0, 10)
		if week_dates.has(date):
			weekly.append(d)
	if weekly.is_empty():
		weekly = _synthetic_pool_for_week(week_dates, WEEKLY_TOP_N)
	return _take_top(weekly, WEEKLY_TOP_N, true)

## Returns the 7 ISO date strings for the current week (Mon..Sun).
func _current_week_iso_dates() -> Array:
	var now := Time.get_datetime_dict_from_system()
	var today_key := "%d-%02d-%02d" % [int(now["year"]), int(now["month"]), int(now["day"])]
	var t := Time.get_unix_time_from_datetime_dict(now)
	# Convert Python/Godot's get_datetime_dict_from_system weekday (0=Sun..6=Sat)
	# into a Mon=0 offset.
	var py := int(now["weekday"])
	var monday_offset := (py + 6) % 7  # 0 if Mon, 6 if Sun
	var monday_t := t - float(monday_offset) * 86400.0
	var out := []
	for i in range(7):
		var dt := Time.get_datetime_dict_from_unix_time(int(monday_t) + i * 86400)
		out.append("%d-%02d-%02d" % [int(dt["year"]), int(dt["month"]), int(dt["day"])])
	return out

# -----------------------------------------------------------------------------
# 3) ALL-TIME LEADERBOARD — top 100 runs ever
# -----------------------------------------------------------------------------
## Returns the top 100 runs across all real recorded runs, augmented with
# synthetic players so the leaderboard always reads as populated.
func get_alltime_leaderboard() -> Array:
	var combined: Array = []
	combined.append_array(_all_runs)
	if combined.size() < ALLTIME_TOP_N:
		combined.append_array(_global_pool_cache)
	return _take_top(combined, ALLTIME_TOP_N, true)

# -----------------------------------------------------------------------------
# 4) FRIENDS LEADERBOARD — simulated friends list
# -----------------------------------------------------------------------------
## Returns the leaderboard restricted to the simulated friends list. Always
## returns exactly FRIENDS_COUNT entries — the local player is included so the
## panel feels personal even before any real run has been recorded.
func get_friends_leaderboard() -> Array:
	if _friends.is_empty():
		_regenerate_friends()
	var friends_set := {}
	for f in _friends:
		friends_set[String(f)] = true
	var friends_runs: Array = []
	for r in _all_runs:
		var d: Dictionary = r
		if friends_set.has(String(d.get("player", ""))):
			friends_runs.append(d)
	# Always include the local player at the bottom if not present.
	var local_present := false
	for r in friends_runs:
		if String(r.get("player", "")) == "You":
			local_present = true
			break
	if not local_present:
		friends_runs.append({
			"player": "You",
			"score": float(_get_local_player_score()),
			"ending": "PB",
			"iso": Time.get_datetime_string_from_system(true),
			"run_id": "local",
		})
	# Pad with synthetic friend runs so we hit FRIENDS_COUNT entries.
	if friends_runs.size() < FRIENDS_COUNT:
		friends_runs.append_array(_synthetic_pool_for_friends(FRIENDS_COUNT - friends_runs.size()))
	return _take_top(friends_runs, FRIENDS_COUNT, true)

func _regenerate_friends() -> void:
	if not _friends.is_empty():
		return
	var names := [
		"Noor", "Mira", "Jonas", "Yuki", "Priya",
		"Liam", "Sasha", "Tomás", "Nia", "Nadeem",
		"Elif", "Hugo",
	]
	var rng := RandomNumberGenerator.new()
	rng.seed = SYNTHETIC_SEED ^ int(Time.get_unix_time_from_system() / 86400)
	_friends.clear()
	# Always include "You" so the local player appears on their friends list.
	_friends.append("You")
	var used := {"You": true}
	while _friends.size() < FRIENDS_COUNT:
		var n := String(names[rng.randi_range(0, names.size() - 1)])
		if used.has(n):
			continue
		used[n] = true
		_friends.append(n)

func _get_local_player_score() -> float:
	# Use the fastest PB across endings as the local player's representative
	# score on the friends board.
	var best := 0.0
	for letter in _pb_by_ending.keys():
		var s := float(_pb_by_ending[letter])
		if best <= 0.0 or s < best:
			best = s
	return best

# -----------------------------------------------------------------------------
# 5) GLOBAL LEADERBOARD — all players (local-only simulation)
# -----------------------------------------------------------------------------
## Returns a global leaderboard containing both real runs and a large synthetic
## pool of players. Local-only — there is no network round-trip. Pool is
## regenerated deterministically based on the day so the same calendar day
## yields the same "global" board, giving players a stable reference.
func get_global_leaderboard() -> Array:
	var combined: Array = []
	combined.append_array(_all_runs)
	combined.append_array(_global_pool_cache)
	return _take_top(combined, ALLTIME_TOP_N, true)

func _regenerate_global_pool() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = SYNTHETIC_SEED
	_global_pool_cache.clear()
	var name_pool := [
		"Alex", "Blake", "Casey", "Drew", "Emerson",
		"Finley", "Gray", "Harper", "Indigo", "Jordan",
		"Kai", "Logan", "Morgan", "Noor", "Oakley",
		"Parker", "Quinn", "Riley", "Sage", "Tatum",
		"Umberto", "Vesper", "Wren", "Xen", "Yael",
		"Zara",
	]
	var endings := ["A", "B", "C", "D"]
	for i in range(GLOBAL_PLAYER_COUNT):
		var nm := "%s%d" % [String(name_pool[rng.randi_range(0, name_pool.size() - 1)]), rng.randi_range(10, 99)]
		var score := rng.randf_range(180.0, 3600.0)
		var ending := String(endings[rng.randi_range(0, endings.size() - 1)])
		var iso := "%sT%02d:%02d:%02d" % [
			_today_iso(),
			rng.randi_range(0, 23),
			rng.randi_range(0, 59),
			rng.randi_range(0, 59),
		]
		_global_pool_cache.append({
			"player": nm,
			"score": score,
			"ending": ending,
			"iso": iso,
			"run_id": "synth-%d" % i,
		})

# -----------------------------------------------------------------------------
# Run persistence + synthetic pool helpers
# -----------------------------------------------------------------------------
## Public — record a run into the leaderboard history. Called by main_menu.gd.
func record_leaderboard_run(player: String, score: float, ending: String) -> void:
	var entry := {
		"player": player if player != "" else "You",
		"score": float(score),
		"ending": ending,
		"iso": Time.get_datetime_string_from_system(true),
		"run_id": "r%d" % Time.get_ticks_msec(),
	}
	_all_runs.append(entry)
	# Cap in-memory history so it doesn't grow without bound.
	const MAX_RUNS: int = 1024
	if _all_runs.size() > MAX_RUNS:
		_all_runs = _all_runs.slice(_all_runs.size() - MAX_RUNS, _all_runs.size())
	_save_runs()

func _take_top(runs: Array, n: int, ascending_score: bool) -> Array:
	var sorted := runs.duplicate()
	# ascending_score == true means LOWER score is better (speedruns).
	# ascending_score == false means HIGHER score is better.
	sorted.sort_custom(func(a, b) -> bool:
		var sa := float(a.get("score", 0.0))
		var sb := float(b.get("score", 0.0))
		if ascending_score:
			return sa < sb
		return sa > sb
	)
	var slice: Array = sorted.slice(0, min(n, sorted.size()))
	var out := []
	for i in range(slice.size()):
		var d: Dictionary = slice[i]
		out.append({
			"rank": i + 1,
			"player": String(d.get("player", "?")),
			"score": float(d.get("score", 0.0)),
			"ending": String(d.get("ending", "")),
			"iso": String(d.get("iso", "")),
		})
	return out

func _synthetic_pool_for_day(day_iso: String, count: int) -> Array:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(day_iso) ^ SYNTHETIC_SEED
	var out := []
	var endings := ["A", "B", "C", "D"]
	for i in range(count):
		out.append({
			"player": "Runner%d" % rng.randi_range(1000, 9999),
			"score": rng.randf_range(240.0, 1800.0),
			"ending": String(endings[rng.randi_range(0, endings.size() - 1)]),
			"iso": "%sT%02d:%02d:%02d" % [day_iso, rng.randi_range(0, 23), rng.randi_range(0, 59), rng.randi_range(0, 59)],
			"run_id": "sd-%d" % i,
		})
	return out

func _synthetic_pool_for_week(week_dates: Array, count: int) -> Array:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(str(week_dates)) ^ SYNTHETIC_SEED
	var out := []
	var endings := ["A", "B", "C", "D"]
	for i in range(count):
		var day := String(week_dates[rng.randi_range(0, week_dates.size() - 1)])
		out.append({
			"player": "Weekly%d" % rng.randi_range(100, 999),
			"score": rng.randf_range(240.0, 3600.0),
			"ending": String(endings[rng.randi_range(0, endings.size() - 1)]),
			"iso": "%sT%02d:%02d:%02d" % [day, rng.randi_range(0, 23), rng.randi_range(0, 59), rng.randi_range(0, 59)],
			"run_id": "sw-%d" % i,
		})
	return out

func _synthetic_pool_for_friends(count: int) -> Array:
	if _friends.is_empty():
		_regenerate_friends()
	var rng := RandomNumberGenerator.new()
	rng.seed = SYNTHETIC_SEED ^ hash(str(_friends))
	var out := []
	var endings := ["A", "B", "C", "D"]
	for i in range(count):
		var name := String(_friends[rng.randi_range(0, _friends.size() - 1)])
		out.append({
			"player": name,
			"score": rng.randf_range(180.0, 1800.0),
			"ending": String(endings[rng.randi_range(0, endings.size() - 1)]),
			"iso": Time.get_datetime_string_from_system(true),
			"run_id": "sf-%d" % i,
		})
	return out

func _save_runs() -> void:
	if not _files_allowed():
		return
	var fa := FileAccess.open(LEADERBOARD_RUNS_PATH, FileAccess.WRITE)
	if fa == null:
		push_warning("[Leaderboard] could not write %s" % LEADERBOARD_RUNS_PATH)
		return
	fa.store_string(JSON.stringify(_all_runs, "\t"))
	fa.close()

func _load_runs() -> void:
	_all_runs.clear()
	if not _files_allowed() or not FileAccess.file_exists(LEADERBOARD_RUNS_PATH):
		return
	var fa := FileAccess.open(LEADERBOARD_RUNS_PATH, FileAccess.READ)
	if fa == null:
		return
	var text := fa.get_as_text()
	fa.close()
	var parsed: Variant = JSON.parse_string(text)
	if typeof(parsed) == TYPE_ARRAY:
		_all_runs = parsed