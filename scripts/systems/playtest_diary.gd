extends Node

## PlaytestDiary — local log of every note / tape the player has read.
##
## Each diary entry records:
##   - ISO timestamp
##   - The in-game scene at the time
##   - The first ~60 chars of the body (the "preview")
##   - The source kind: "note" or "tape"
##   - The source id (e.g. "note_3_body", "funeral")
##
## The main menu reads the diary back to populate "YOUR DIARY" panel.
## Entries are local-only — no network calls, no analytics.
##
## Wired up by Game._ensure_playtest_diary() as a child of Game (rules forbid
## new autoloads).

const DIARY_PATH := "user://diary.json"
const PREVIEW_CHARS := 60

## In-memory mirror so the main menu can read without round-tripping through
## ConfigFile. Entries are stored oldest-first.
var _entries: Array = []

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_load()

# ----------------------------------------------------------------------------
# Public API — called from Game.open_note() / Game.add_tape()
# ----------------------------------------------------------------------------
func record_note(title: String, body: String, source_id: String = "") -> void:
	_record("note", title, body, source_id)

func record_tape(title: String, body: String, source_id: String = "") -> void:
	_record("tape", title, body, source_id)

func _record(kind: String, title: String, body: String, source_id: String) -> void:
	var preview: String = _preview(body)
	var entry := {
		"t_iso": Time.get_datetime_string_from_system(true),
		"t_unix": Time.get_unix_time_from_system(),
		"kind": kind,
		"title": title,
		"preview": preview,
		"source_id": source_id,
		"scene": _current_scene_name(),
	}
	_entries.append(entry)
	# Persist every entry — the diary is a small JSON file.
	_save()

func _preview(body: String) -> String:
	# Replace newlines with spaces so the preview fits on one line.
	var flat := body.replace("\n", " ").replace("\r", " ")
	flat = flat.strip_edges()
	if flat.length() <= PREVIEW_CHARS:
		return flat
	return flat.substr(0, PREVIEW_CHARS) + "..."

func _current_scene_name() -> String:
	if Engine.get_main_loop() is SceneTree:
		var st: SceneTree = Engine.get_main_loop()
		if st.current_scene != null:
			if st.current_scene.name != "":
				return String(st.current_scene.name)
			return st.current_scene.resource_path
	return "<none>"

# ----------------------------------------------------------------------------
# Public read API — used by the main menu "YOUR DIARY" panel
# ----------------------------------------------------------------------------
func get_entries() -> Array:
	return _entries.duplicate()

func entry_count() -> int:
	return _entries.size()

func has_entries() -> bool:
	return not _entries.is_empty()

func clear() -> void:
	_entries.clear()
	_save()

# ----------------------------------------------------------------------------
# Persistence
# ----------------------------------------------------------------------------
func _load() -> void:
	_entries.clear()
	if not FileAccess.file_exists(DIARY_PATH):
		return
	var f: FileAccess = FileAccess.open(DIARY_PATH, FileAccess.READ)
	if f == null:
		return
	var raw: String = f.get_as_text()
	f.close()
	var parsed: Variant = JSON.parse_string(raw)
	if typeof(parsed) != TYPE_DICTIONARY:
		return
	var d: Dictionary = parsed
	var arr: Variant = d.get("entries", [])
	if typeof(arr) != TYPE_ARRAY:
		return
	for e in arr:
		if typeof(e) == TYPE_DICTIONARY:
			_entries.append((e as Dictionary).duplicate())

func _save() -> void:
	var f: FileAccess = FileAccess.open(DIARY_PATH, FileAccess.WRITE)
	if f == null:
		push_warning("[PlaytestDiary] failed to open %s for write" % DIARY_PATH)
		return
	var payload := {"entries": _entries}
	f.store_string(JSON.stringify(payload, "\t"))
	f.close()