extends Node

## Featured Mod (live ops feature 4/5)
##
## A "mod of the day" spotlight. We rotate the spotlight across all mods
## the ModLoader currently has loaded. Every calendar day, one mod gets
## the badge in the main menu and is auto-enabled (if the player hasn't
## disabled it explicitly).
##
## Rules:
##   - We never *force-load* a mod the player has disabled. The spotlight
##     is a marketing surface only — it doesn't override the mod's
##     enabled/disabled state on disk.
##   - If no mods are loaded, the feature is a no-op (returns {} and emits
##     nothing).
##
## Access:
##   Game.get_ops_featured_mod().get_today()          -> Dictionary (mod info)
##   Game.get_ops_featured_mod().get_history(days)    -> Array of past spotlights
##   Game.get_ops_featured_mod().is_today(mod_id)     -> bool
##
## Returns the same shape as ModLoader.get_mod_info() so the main menu
## "Featured Mod" badge can reuse the existing mod-card renderer:
##   { "id": String, "name": String, "version": String, "author": String,
##     "description": String, "tagline": String, "date_key": "2026-09-03",
##     "index_today": int, "pool_size": int }

# --- Persistence ------------------------------------------------------------
## Last N featured mod ids, with the date each was featured. Used to drive
## the "Recently Featured" sub-panel and to ensure we never spotlight the
## same mod twice in a row.
const HISTORY_PATH := "user://featured_mod_history.tres"
const HISTORY_LIMIT := 7

# --- Cached state ----------------------------------------------------------
var _today_id: String = ""
var _today_key: String = ""
var _today_info: Dictionary = {}

signal featured_changed(mod_id: String, info: Dictionary)

func _ready() -> void:
	# Roll today's pick at boot.
	refresh_if_new_day()

## Same YYYYMMDD convention as daily_challenge.gd. Stable per day.
func today_seed() -> int:
	var d := Time.get_datetime_dict_from_system()
	return int(d.year) * 10000 + int(d.month) * 100 + int(d.day)

func today_key() -> String:
	var d := Time.get_datetime_dict_from_system()
	return "%04d-%02d-%02d" % [int(d.year), int(d.month), int(d.day)]

## Returns the mod dictionary for today's spotlight. Empty dict if no
## mods are loaded.
func get_today() -> Dictionary:
	if not _is_cache_valid():
		refresh_if_new_day()
	return _today_info

## Convenience: just the mod id (or "" if no spotlight).
func get_today_id() -> String:
	return String(get_today().get("id", ""))

## Convenience: was the given mod spotlighted today?
func is_today(mod_id: String) -> bool:
	return get_today_id() == mod_id

## Returns the most-recently-featured mods as a list of
## {id, name, date_key} dicts, newest first. Length is bounded by
## HISTORY_LIMIT. Used by the "Recent" sub-panel.
func get_history(days: int = HISTORY_LIMIT) -> Array:
	var hist := _read_history()
	var out: Array = []
	var n := mini(days, hist.size())
	for i in range(n):
		out.append(hist[i])
	return out

## Force a recompute. Cheap — only iterates ModLoader's loaded mod list.
## Skips the previous day's pick so we never spotlight the same mod
## twice in a row when the mod pool is small.
func refresh_if_new_day() -> Dictionary:
	if _is_cache_valid():
		return _today_info
	var info := _pick_today()
	_today_info = info
	_today_id = String(info.get("id", ""))
	_today_key = today_key()
	if _today_id != "":
		_append_history(_today_id)
		featured_changed.emit(_today_id, info)
	return info

# --- Internals --------------------------------------------------------------
func _is_cache_valid() -> bool:
	if _today_key == "":
		return false
	return _today_key == today_key()

## Returns the spotlight dict. Defensive against a missing or empty
## ModLoader. The mod dictionary we return is enriched with the
## featured-mod metadata (date_key, index_today, pool_size).
func _pick_today() -> Dictionary:
	var pool: Array = []
	# ModLoader is a project autoload; safe to read here.
	if typeof(ModLoader) != TYPE_NIL and ModLoader != null and ModLoader.has_method("list_loaded"):
		pool = ModLoader.list_loaded()
	if pool.is_empty():
		return {}
	# Stable per-day pick from the seed. Skip the previous day's id so
	# consecutive days don't repeat when the pool is small.
	var seed_val := today_seed()
	var prev := _read_last_history_id()
	var candidates: Array = []
	for m in pool:
		var mid := String((m as Dictionary).get("id", ""))
		if mid == "":
			continue
		if mid == prev:
			continue
		candidates.append(m)
	if candidates.is_empty():
		# Fallback: every mod is the "previous" one (e.g. 1-mod pool).
		# Just pick from the original pool.
		candidates = pool
	var idx: int = abs(seed_val) % candidates.size()
	var pick: Dictionary = candidates[idx]
	var out := (pick as Dictionary).duplicate()
	out["date_key"] = today_key()
	out["index_today"] = idx
	out["pool_size"] = pool.size()
	out["tagline"] = _tagline_for(String(out.get("id", "")))
	return out

## Curated taglines for known mod ids. Unknown mods get a generic one
## built from the mod name. Keeping this list in code (not data) so it's
## easy to grep when authoring a new mod.
func _tagline_for(mod_id: String) -> String:
	var taglines := {
		"whisper_radio": "the radios pick up another station tonight",
		"extra_tapes":   "more recordings, more questions",
		"hard_mode_pack":"a tougher night for the brave",
		"soundtrack_alt":"the uncle's lullaby, in a minor key",
	}
	if taglines.has(mod_id):
		return String(taglines[mod_id])
	return "spotlighted by the ops team"

# --- History file -----------------------------------------------------------
## History is a tiny line-based file: each line is
##   <YYYY-MM-DD>|<mod_id>
## Newest entries go at the top. We trim to HISTORY_LIMIT lines.
func _read_history() -> Array:
	if not ResourceLoader.exists(HISTORY_PATH):
		return []
	var f := FileAccess.open(HISTORY_PATH, FileAccess.READ)
	if f == null:
		return []
	var out: Array = []
	while not f.eof_reached():
		var line := f.get_line().strip_edges()
		if line == "":
			continue
		var parts := line.split("|", true, 1)
		if parts.size() != 2:
			continue
		var date_key := String(parts[0])
		var mod_id := String(parts[1])
		# Recover a name from ModLoader if the mod is still loaded.
		var name := mod_id
		if typeof(ModLoader) != TYPE_NIL and ModLoader != null and ModLoader.has_method("get_mod_info"):
			var info: Dictionary = ModLoader.get_mod_info(mod_id)
			if not info.is_empty():
				name = String(info.get("name", mod_id))
		out.append({"id": mod_id, "name": name, "date_key": date_key})
	f.close()
	return out

func _read_last_history_id() -> String:
	var hist := _read_history()
	if hist.is_empty():
		return ""
	return String((hist[0] as Dictionary).get("id", ""))

func _append_history(mod_id: String) -> void:
	if mod_id == "":
		return
	var existing := _read_history()
	# Don't double-add if we already have today's entry at the top.
	if not existing.is_empty():
		var first := existing[0] as Dictionary
		if String(first.get("id", "")) == mod_id and String(first.get("date_key", "")) == today_key():
			return
	var new_line := "%s|%s" % [today_key(), mod_id]
	existing.push_front({"id": mod_id, "name": mod_id, "date_key": today_key()})
	# Trim to HISTORY_LIMIT entries (we re-serialize every line).
	if existing.size() > HISTORY_LIMIT:
		existing = existing.slice(0, HISTORY_LIMIT)
	var f := FileAccess.open(HISTORY_PATH, FileAccess.WRITE)
	if f == null:
		return
	for entry in existing:
		var e: Dictionary = entry
		f.store_line("%s|%s" % [String(e.get("date_key", "")), String(e.get("id", ""))])
	f.close()
