extends RefCounted

## SaveManager — static utility for THE UNCLE.
## Referenced as `SaveManager.method()` from consumer scripts. The
## consumer scripts preload this file once and bind the const `SaveManager`
## to the class symbol so we don't depend on the global class_name cache.
##
## Two distinct kinds of persistence:
##
##   1) Settings (A11y):   user://settings.cfg        — ConfigFile, owned by A11y
##   2) Run saves:         user://saves/slot_0..3.json — JSON, debuggable
##
## Slots:
##   slot 0 = quicksave / auto-save / death-save (overwritten often)
##   slot 1..3 = manual save slots chosen from the pause menu
##
## Saved state (run):
##   - Night.elapsed, Night.phase, Night.survived
##   - Game.inventory, Game.tapes_found, Game._catch_count
##   - Player.global_transform (full 3D pose)
##   - For every Interactable in the current scene:
##       * its node path
##       * whether it has been picked_up (meta "picked_up" == true)
##         OR queued_freed (we record its path so a future load can skip it)
##       * for Door: is_open, locked
##       * for HidingSpot: _player_inside (player.global_transform is used to
##         teleport the player back into the hide position if true)
##
## On load we:
##   - Restore state, fade to black, restore camera, resume.
##   - For every interactable that's still in the scene and matches a saved
##     "picked_up" path: queue_free() it. Missing ones are logged + skipped.

## SaveManager — static utility for THE UNCLE.
##
## Two distinct kinds of persistence:
##
##   1) Settings (A11y):   user://settings.cfg        — ConfigFile, owned by A11y
##   2) Run saves:         user://saves/slot_0..3.json — JSON, debuggable
##
## Slots:
##   slot 0 = quicksave / auto-save / death-save (overwritten often)
##   slot 1..3 = manual save slots chosen from the pause menu
##
## Saved state (run):
##   - Night.elapsed, Night.phase, Night.survived
##   - Game.inventory, Game.tapes_found, Game._catch_count
##   - Player.global_transform (full 3D pose)
##   - For every Interactable in the current scene:
##       * its node path
##       * whether it has been picked_up (meta "picked_up" == true)
##         OR queued_freed (we record its path so a future load can skip it)
##       * for Door: is_open, locked
##       * for HidingSpot: _player_inside (player.global_transform is used to
##         teleport the player back into the hide position if true)
##
## On load we:
##   - Restore state, fade to black, restore camera, resume.
##   - For every interactable that's still in the scene and matches a saved
##     "picked_up" path: queue_free() it. Missing ones are logged + skipped.

## Filesystem directory under user:// where all save slots live.
const SAVE_DIR := "user://saves"
## Number of save slots (slot 0 = quicksave/auto-save/death-save, slots 1..3 = manual).
const SLOT_COUNT := 4               # slot 0 (quicksave) + slots 1..3
## Current save format version — bump when the dictionary shape changes incompatibly.
const CURRENT_FORMAT_VERSION := 3
const StoryCheckpoint := preload("res://scripts/systems/story_checkpoint.gd")
static var pending_story_restore: Dictionary = {}

# Pending Guest variant to honour on next Guest _ready(). Set by apply_save
# from the saved dict; read by guest_ai._assign_variant_for_run() in the same
# scene-load frame. -1 = no pinned variant (roll a new one).
static var _pending_guest_variant: int = -1

## Push a Guest variant to be picked up by the next Guest to call
## _assign_variant_for_run(). Called by apply_save after we read the saved
## value. -1 clears the pending value.
static func set_pending_variant(v: int) -> void:
	_pending_guest_variant = v

## Read + clear the pending variant. Guest calls this in its _ready().
static func get_pending_variant() -> int:
	var v: int = _pending_guest_variant
	_pending_guest_variant = -1
	return v

# -----------------------------------------------------------------------------
# Public API: slots
# -----------------------------------------------------------------------------
static func slot_path(slot: int) -> String:
	return "%s/slot_%d.json" % [SAVE_DIR, slot]

static func ensure_save_dir() -> void:
	if not DirAccess.dir_exists_absolute(ProjectSettings.globalize_path(SAVE_DIR)):
		DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(SAVE_DIR))

## Returns true if the given slot has a save file.
static func has_save(slot: int) -> bool:
	_boot_once()
	if slot < 0 or slot >= SLOT_COUNT:
		return false
	# [P1-13] primary only: a lone .bak is not a save (delete_slot removes the primary and must not resurrect it).
	# read_slot still falls back to the .bak when the primary exists but is broken.
	return FileAccess.file_exists(slot_path(slot))

## Returns the saved timestamp string for a slot (or "" if empty / invalid).
static func slot_timestamp(slot: int) -> String:
	if not has_save(slot):
		return ""
	var fa := FileAccess.open(slot_path(slot), FileAccess.READ)
	if fa == null:
		return ""
	var text := fa.get_as_text()
	fa.close()
	var parsed: Variant = JSON.parse_string(text)
	if typeof(parsed) != TYPE_DICTIONARY:
		return ""
	var dict: Dictionary = parsed
	return String(dict.get("saved_at_iso", ""))

## Returns a short human label for the slot, e.g. "2:47 AM" / "Quicksave".
static func slot_label(slot: int) -> String:
	if not has_save(slot):
		return "(empty)"
	var fa := FileAccess.open(slot_path(slot), FileAccess.READ)
	if fa == null:
		return "(empty)"
	var text := fa.get_as_text()
	fa.close()
	var parsed: Variant = JSON.parse_string(text)
	if typeof(parsed) != TYPE_DICTIONARY:
		return "(corrupt)"
	var dict: Dictionary = parsed
	if bool(dict.get("is_quicksave", false)):
		return "Quicksave"
	var night: Dictionary = dict.get("night", {})
	var time_str: String = String(night.get("time_string", ""))
	if time_str != "":
		return time_str
	return String(dict.get("saved_at_iso", ""))

## Deletes a slot file (no-op if missing).
static func delete_slot(slot: int) -> void:
	# [P1-13] remove the .bak too, so a stale backup cannot be copied back over a new primary by _boot_once
	for p: String in [slot_path(slot), slot_path(slot) + ".bak"]:
		if FileAccess.file_exists(p):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(p))

# -----------------------------------------------------------------------------
# SAVE SLOT METADATA — rename, notes, color, favorite, archive.
# All five store their value inside the slot's JSON dictionary under stable
# top-level keys (slot_name / slot_note / slot_color / slot_favorite /
# slot_archived). Each setter re-writes the slot file using the existing
# write_slot() helper so the metadata is durable across runs. All getters
# are safe to call on empty / corrupt slots — they return the documented
# default value (empty string, neutral color, false).
# -----------------------------------------------------------------------------
const META_KEY_NAME := "slot_name"
const META_KEY_NOTE := "slot_note"
const META_KEY_COLOR := "slot_color"
const META_KEY_FAVORITE := "slot_favorite"
const META_KEY_ARCHIVED := "slot_archived"
const MAX_NAME_LEN := 32
const MAX_NOTE_LEN := 240
const DEFAULT_SLOT_COLOR := "neutral"
const SLOT_COLORS := ["neutral", "red", "orange", "yellow", "green", "teal", "blue", "purple"]

## Internal helper — read the slot's dictionary or null. Centralised so the
## setters below all behave identically on missing / corrupt saves.
static func _read_slot_dict(slot: int) -> Variant:
	if slot < 0 or slot >= SLOT_COUNT:
		return null
	if not has_save(slot):
		return null
	return read_slot(slot)

## Internal helper — coerce the value at the given dict key to a String,
## stripping trailing whitespace. Used for slot_name / slot_note.
static func _string_at(d: Variant, key: String, fallback: String) -> String:
	if typeof(d) != TYPE_DICTIONARY:
		return fallback
	var dict: Dictionary = d
	if not dict.has(key):
		return fallback
	return String(dict[key])

# === 1) SAVE SLOT RENAME ====================================================
## Returns the player-assigned name for the slot (or "" if unset / invalid).
## Names are capped at MAX_NAME_LEN characters; longer values are truncated
## by set_slot_name() before they hit disk.
static func get_slot_name(slot: int) -> String:
	var d: Variant = _read_slot_dict(slot)
	return _string_at(d, META_KEY_NAME, "")

## Set the player-assigned name for a slot. Names are trimmed, capped at
## MAX_NAME_LEN characters, and persisted into the slot file. Empty names
## clear the metadata (the slot falls back to the auto-generated label).
## Returns true on success.
static func set_slot_name(slot: int, name: String) -> bool:
	if slot < 0 or slot >= SLOT_COUNT:
		push_warning("[SaveManager] set_slot_name: invalid slot %d" % slot)
		return false
	if not has_save(slot):
		push_warning("[SaveManager] set_slot_name: slot %d has no save" % slot)
		return false
	var trimmed: String = name.strip_edges()
	if trimmed.length() > MAX_NAME_LEN:
		trimmed = trimmed.substr(0, MAX_NAME_LEN)
	var d_v: Variant = read_slot(slot)
	if typeof(d_v) != TYPE_DICTIONARY:
		return false
	var d: Dictionary = d_v
	if trimmed == "":
		d.erase(META_KEY_NAME)
	else:
		d[META_KEY_NAME] = trimmed
	d["name_updated_at_iso"] = Time.get_datetime_string_from_system(true)
	return write_slot(slot, d)

# === 2) SAVE SLOT NOTES ====================================================
## Returns the player note attached to the slot (or "" if unset / invalid).
## Notes are short free-form strings capped at MAX_NOTE_LEN characters.
static func get_slot_note(slot: int) -> String:
	var d: Variant = _read_slot_dict(slot)
	return _string_at(d, META_KEY_NOTE, "")

## Set the player note for a slot. Notes are trimmed and capped at
## MAX_NOTE_LEN characters before being persisted. Empty notes clear the
## metadata so slot_label() reports only the auto-generated portion.
static func set_slot_note(slot: int, note: String) -> bool:
	if slot < 0 or slot >= SLOT_COUNT:
		push_warning("[SaveManager] set_slot_note: invalid slot %d" % slot)
		return false
	if not has_save(slot):
		push_warning("[SaveManager] set_slot_note: slot %d has no save" % slot)
		return false
	var trimmed: String = note.strip_edges()
	if trimmed.length() > MAX_NOTE_LEN:
		trimmed = trimmed.substr(0, MAX_NOTE_LEN)
	var d_v: Variant = read_slot(slot)
	if typeof(d_v) != TYPE_DICTIONARY:
		return false
	var d: Dictionary = d_v
	if trimmed == "":
		d.erase(META_KEY_NOTE)
	else:
		d[META_KEY_NOTE] = trimmed
	d["note_updated_at_iso"] = Time.get_datetime_string_from_system(true)
	return write_slot(slot, d)

# === 3) SAVE SLOT COLOR =====================================================
## Returns the color tag for the slot (one of SLOT_COLORS, or
## DEFAULT_SLOT_COLOR when unset). Unknown values fall back to neutral.
static func get_slot_color(slot: int) -> String:
	var d: Variant = _read_slot_dict(slot)
	var raw: String = _string_at(d, META_KEY_COLOR, DEFAULT_SLOT_COLOR)
	if SLOT_COLORS.has(raw):
		return raw
	return DEFAULT_SLOT_COLOR

## Set the color tag for a slot. Tag must be one of SLOT_COLORS (the empty
## string also clears the metadata, returning the slot to neutral). Returns
## true on success, false on invalid tag / missing slot.
static func set_slot_color(slot: int, color_tag: String) -> bool:
	if slot < 0 or slot >= SLOT_COUNT:
		push_warning("[SaveManager] set_slot_color: invalid slot %d" % slot)
		return false
	if not has_save(slot):
		push_warning("[SaveManager] set_slot_color: slot %d has no save" % slot)
		return false
	var cleaned: String = color_tag.strip_edges().to_lower()
	if cleaned != "" and not SLOT_COLORS.has(cleaned):
		push_warning("[SaveManager] set_slot_color: unknown color tag '%s'" % color_tag)
		return false
	var d_v: Variant = read_slot(slot)
	if typeof(d_v) != TYPE_DICTIONARY:
		return false
	var d: Dictionary = d_v
	if cleaned == "" or cleaned == DEFAULT_SLOT_COLOR:
		d.erase(META_KEY_COLOR)
	else:
		d[META_KEY_COLOR] = cleaned
	d["color_updated_at_iso"] = Time.get_datetime_string_from_system(true)
	return write_slot(slot, d)

## Returns the Godot Color matching the slot's color tag. UI code can use
## this directly to tint slot rows in the load picker. Unknown tags fall
## back to a neutral grey.
static func get_slot_color_value(slot: int) -> Color:
	match get_slot_color(slot):
		"red":    return Color(0.85, 0.30, 0.30)
		"orange": return Color(0.90, 0.55, 0.25)
		"yellow": return Color(0.90, 0.80, 0.30)
		"green":  return Color(0.45, 0.75, 0.40)
		"teal":   return Color(0.30, 0.75, 0.75)
		"blue":   return Color(0.35, 0.55, 0.85)
		"purple": return Color(0.65, 0.45, 0.85)
		_:        return Color(0.65, 0.62, 0.58)

# === 4) SAVE SLOT FAVORITE ==================================================
## Returns true if the slot is marked as a favorite.
static func is_slot_favorite(slot: int) -> bool:
	var d: Variant = _read_slot_dict(slot)
	if typeof(d) != TYPE_DICTIONARY:
		return false
	return bool((d as Dictionary).get(META_KEY_FAVORITE, false))

## Mark / unmark a slot as a favorite. Returns true on success.
static func set_slot_favorite(slot: int, favorite: bool) -> bool:
	if slot < 0 or slot >= SLOT_COUNT:
		push_warning("[SaveManager] set_slot_favorite: invalid slot %d" % slot)
		return false
	if not has_save(slot):
		push_warning("[SaveManager] set_slot_favorite: slot %d has no save" % slot)
		return false
	var d_v: Variant = read_slot(slot)
	if typeof(d_v) != TYPE_DICTIONARY:
		return false
	var d: Dictionary = d_v
	if favorite:
		d[META_KEY_FAVORITE] = true
		d["favorited_at_iso"] = Time.get_datetime_string_from_system(true)
	else:
		d.erase(META_KEY_FAVORITE)
	return write_slot(slot, d)

## Toggle the favorite flag for a slot. Returns the new favorite state, or
## false if the slot is invalid / missing.
static func toggle_slot_favorite(slot: int) -> bool:
	var current := is_slot_favorite(slot)
	if not has_save(slot):
		return false
	var ok := set_slot_favorite(slot, not current)
	return ok and (not current)

# === 5) SAVE SLOT ARCHIVE ===================================================
## Returns true if the slot is archived. Archived slots are still on disk
## and can be loaded — they just don't show up in the active-slot picker.
static func is_slot_archived(slot: int) -> bool:
	var d: Variant = _read_slot_dict(slot)
	if typeof(d) != TYPE_DICTIONARY:
		return false
	return bool((d as Dictionary).get(META_KEY_ARCHIVED, false))

## Archive a slot. Returns true on success. The slot file stays on disk
## so the player can un-archive it later; existing backups are untouched.
static func archive_slot(slot: int) -> bool:
	if slot < 0 or slot >= SLOT_COUNT:
		push_warning("[SaveManager] archive_slot: invalid slot %d" % slot)
		return false
	if not has_save(slot):
		push_warning("[SaveManager] archive_slot: slot %d has no save" % slot)
		return false
	var d_v: Variant = read_slot(slot)
	if typeof(d_v) != TYPE_DICTIONARY:
		return false
	var d: Dictionary = d_v
	d[META_KEY_ARCHIVED] = true
	d["archived_at_iso"] = Time.get_datetime_string_from_system(true)
	return write_slot(slot, d)

## Un-archive a slot (or no-op if it wasn't archived). Returns true on a
## successful rewrite; false on invalid slot.
static func unarchive_slot(slot: int) -> bool:
	if slot < 0 or slot >= SLOT_COUNT:
		push_warning("[SaveManager] unarchive_slot: invalid slot %d" % slot)
		return false
	if not has_save(slot):
		return false
	if not is_slot_archived(slot):
		return true
	var d_v: Variant = read_slot(slot)
	if typeof(d_v) != TYPE_DICTIONARY:
		return false
	var d: Dictionary = d_v
	d.erase(META_KEY_ARCHIVED)
	d["unarchived_at_iso"] = Time.get_datetime_string_from_system(true)
	return write_slot(slot, d)

## Returns Array of slot indices that are currently archived (newest-first
## by saved_at_unix). Useful for an "Archived saves" sub-panel.
static func list_archived() -> Array:
	var out: Array = []
	for slot in range(SLOT_COUNT):
		if not has_save(slot):
			continue
		if not is_slot_archived(slot):
			continue
		var d_v: Variant = read_slot(slot)
		if typeof(d_v) != TYPE_DICTIONARY:
			continue
		var d: Dictionary = d_v
		out.append({
			"slot": slot,
			"saved_at_unix": float(d.get("saved_at_unix", 0.0)),
			"saved_at_iso": String(d.get("saved_at_iso", "")),
			"name": get_slot_name(slot),
			"note": get_slot_note(slot),
			"color": get_slot_color(slot),
		})
	out.sort_custom(func(a, b) -> bool:
		return float(a.get("saved_at_unix", 0.0)) > float(b.get("saved_at_unix", 0.0)))
	return out

## Returns Array of slot indices that are NOT archived, in numeric order.
## The picker UI can use this to decide which slots to list as "live".
static func list_active_slots() -> Array:
	var out: Array = []
	for slot in range(SLOT_COUNT):
		if not has_save(slot):
			continue
		if is_slot_archived(slot):
			continue
		out.append(slot)
	return out

## Returns true if at least one of the live (non-archived) slots exists.
static func has_any_active_save() -> bool:
	return not list_active_slots().is_empty()

# -----------------------------------------------------------------------------
# Build the save dictionary from current game state.
# -----------------------------------------------------------------------------
static func build_save_dict(is_quicksave: bool = false) -> Dictionary:
	var save := {
		"format_version": CURRENT_FORMAT_VERSION,
		"saved_at_iso": Time.get_datetime_string_from_system(true),
		"saved_at_unix": Time.get_unix_time_from_system(),
		"is_quicksave": is_quicksave,
	}
	# Night clock
	var night := {
		"elapsed": Night.elapsed,
		"phase": int(Night.phase),
		"survived": Night.survived,
		"survived_handled": Night.survived_handled,
		"running": Night.running,
	}
	save["night"] = night
	# Player pose
	var player_pos := [0.0, 0.0, 0.0]
	var player_basis := [Vector3(1,0,0), Vector3(0,1,0), Vector3(0,0,1)]
	if Game.player and Game.player is Node3D:
		var t: Transform3D = (Game.player as Node3D).global_transform
		var o: Vector3 = t.origin
		player_pos = [o.x, o.y, o.z]
		var b: Basis = t.basis
		player_basis = [b.x, b.y, b.z]
	var player := {
		"origin": player_pos,
		"basis": [
			[player_basis[0].x, player_basis[0].y, player_basis[0].z],
			[player_basis[1].x, player_basis[1].y, player_basis[1].z],
			[player_basis[2].x, player_basis[2].y, player_basis[2].z],
		],
	}
	# Player rotation (y) — convenience for restoring camera angle.
	if Game.player and Game.player is Node3D:
		player["rotation_y"] = (Game.player as Node3D).rotation.y
	save["player"] = player
	# Game state
	var game := {
		"difficulty": Game.selected_difficulty,
		"inventory": Game.inventory.duplicate(),
		"tapes_found": Game.tapes_found.duplicate(),
		"catch_count": Game._catch_count,
		"flashlight_energy": Game._flashlight_energy,
		"flashlight_depleted": Game._flashlight_depleted,
		"guest_variant": _read_guest_variant(),
	}
	save["game"] = game
	# Interactables
	save["interactables"] = _collect_interactables()
	var director := (Engine.get_main_loop() as SceneTree).get_first_node_in_group("story_director")
	if director != null:
		save["story"] = StoryCheckpoint.capture(director)
	return save

## Pull the active Guest variant from the live scene if present. Returns -1
## if there is no Guest in the tree yet (saves created before the Guest is
## instantiated still parse cleanly).
static func _read_guest_variant() -> int:
	var ml := Engine.get_main_loop()
	if ml == null:
		return -1
	var root: Window = ml.root
	if root == null:
		return -1
	var guest_nodes := root.get_tree().get_nodes_in_group("guest")
	for n in guest_nodes:
		if n.has_method("save_guest_variant"):
			return int(n.call("save_guest_variant"))
	return -1

static func _collect_interactables() -> Array:
	var out: Array = []
	var ml := Engine.get_main_loop()
	if ml == null:
		return out
	var root: Window = ml.root
	if root == null:
		return out
	# Find all Interactable descendants of the current scene.
	# Scene root for the house is the current_scene's root.
	var scene_tree: SceneTree = root.get_tree()
	if scene_tree == null:
		return out
	var scene: Node = scene_tree.current_scene
	if scene == null:
		return out
	_collect_into(scene, out)
	return out

static func _collect_into(n: Node, out: Array) -> void:
	for c in n.get_children():
		_collect_into(c, out)
	if n.get_script() == null:
		return
	# Anything that extends Interactable (the base) or is a known subclass.
	var class_name_str := ""
	if "get_global_name" in n: # placeholder, never true
		pass
	var is_interactable := false
	var picked_up := false
	var extra: Dictionary = {}
	# Heuristic: any node that's in the "interactable" group, OR a Door/HidingSpot,
	# OR has item_id / tape_id / key_for — we record it.
	if n.is_in_group("interactable") or n.is_in_group("door") \
			or n.is_in_group("hiding_spot") or n.is_in_group("front_door"):
		is_interactable = true
	# Also: any node with a pickup-shaped script
	var script_class := ""
	var s: Variant = n.get_script()
	if s != null:
		var path: String = s.resource_path
		if path.find("/interactables/") != -1:
			is_interactable = true
			script_class = path.get_file()
	if not is_interactable:
		return
	# Is it marked as picked up?
	if n.has_meta("picked_up"):
		picked_up = bool(n.get_meta("picked_up"))
	# Is it inside the tree? (queue_free'd nodes may still be in tree briefly.)
	var in_tree := n.is_inside_tree()
	# Door state
	if "is_open" in n:
		extra["is_open"] = bool(n.get("is_open"))
	if "locked" in n:
		extra["locked"] = bool(n.get("locked"))
	# HidingSpot player-inside
	if "_player_inside" in n:
		extra["player_inside"] = bool(n.get("_player_inside"))
	var entry := {
		"path": String(n.get_path()),
		"name": String(n.name),
		"in_tree": in_tree,
		"picked_up": picked_up,
	}
	if script_class != "":
		entry["script"] = script_class
	for k in extra.keys():
		entry[k] = extra[k]
	out.append(entry)

# -----------------------------------------------------------------------------
# Write / read a save
# -----------------------------------------------------------------------------
static func write_slot(slot: int, data: Dictionary) -> bool:
	if slot < 0 or slot >= SLOT_COUNT:
		push_error("[SaveManager] invalid slot %d" % slot)
		return false
	ensure_save_dir()
	return write_atomic_json(slot_path(slot), data)

## Stage a complete file, retain the last valid primary, then replace it.
## The backup also covers Windows' remove-then-rename replacement behavior.
static func write_atomic_json(path: String, data: Dictionary) -> bool:
	var temp := path + ".tmp"
	var fa := FileAccess.open(temp, FileAccess.WRITE)
	if fa == null:
		return false
	fa.store_string(JSON.stringify(data, "\t"))
	fa.flush()
	var error := fa.get_error()
	fa.close()
	if error != OK or typeof(_read_json(temp)) != TYPE_DICTIONARY:
		return false
	if typeof(_read_json(path)) == TYPE_DICTIONARY:
		if DirAccess.copy_absolute(path, path + ".bak") != OK:
			return false
	var replaced := DirAccess.rename_absolute(temp, path)
	if replaced != OK:
		if not FileAccess.file_exists(path) and FileAccess.file_exists(path + ".bak"):
			DirAccess.copy_absolute(path + ".bak", path)
		return false
	return true

static func _read_json(path: String) -> Variant:
	if not FileAccess.file_exists(path):
		return null
	var parser := JSON.new()
	return parser.data if parser.parse(FileAccess.get_file_as_string(path)) == OK else null

static func read_json_with_backup(path: String) -> Variant:
	for candidate in [path, path + ".bak"]:
		var value: Variant = _read_json(candidate)
		if typeof(value) == TYPE_DICTIONARY:
			return value
	return null

static func read_slot(slot: int) -> Variant:
	_boot_once()
	if not has_save(slot):
		return null
	for path: String in [slot_path(slot), slot_path(slot) + ".bak"]:
		var data: Variant = _read_json(path)
		if data is Dictionary:
			data = migrate_save(data)
		if is_valid_save(data):
			return data
	return null

## [P1-13] Format migrations, run in order (1 -> 2 -> 3) before validation. Each step only fills keys a save may lack,
## with the defaults apply_save already uses, so a migrated save reads like a current one. The v1 and v2 shapes are not
## in git history (the baseline commit is the only one), so these steps are conservative by design.
static func migrate_save(data: Dictionary) -> Dictionary:
	var v := int(data.get("format_version", 1))
	if v < 1 or v > CURRENT_FORMAT_VERSION:
		return data   # newer than this build, or junk: is_valid_save rejects it
	while v < CURRENT_FORMAT_VERSION:
		if v == 1:
			_migrate_1_to_2(data)
		elif v == 2:
			_migrate_2_to_3(data)
		v += 1
		data["format_version"] = v
	return data

static func _migrate_1_to_2(data: Dictionary) -> void:
	if not data.get("interactables") is Array:
		data["interactables"] = []
	if data.get("night") is Dictionary:
		var night: Dictionary = data.night
		if not night.get("running") is bool:
			night["running"] = true
		if not night.get("survived_handled") is bool:
			night["survived_handled"] = false

static func _migrate_2_to_3(data: Dictionary) -> void:
	if data.get("game") is Dictionary:
		var game: Dictionary = data.game
		if not game.get("difficulty") is String:
			game["difficulty"] = "normal"
		if not (game.get("flashlight_energy") is float or game.get("flashlight_energy") is int):
			game["flashlight_energy"] = 1.0
		if not game.get("flashlight_depleted") is bool:
			game["flashlight_depleted"] = false

## [P1-13] Startup housekeeping, run once before the first slot read (the main menu reads slot 0 on boot). Deletes the
## stale *.tmp files a killed write leaves behind, and puts a valid .bak in place of a primary that exists but is broken.
## A primary that is missing is left alone: delete_slot removes only the primary, so its .bak must not come back.
static var _booted := false

static func _boot_once() -> void:
	if _booted:
		return
	_booted = true
	ensure_save_dir()
	_remove_tmp_files(SAVE_DIR)
	for slot in range(SLOT_COUNT):
		_remove_tmp_files(backup_dir(slot))
		var path := slot_path(slot)
		if FileAccess.file_exists(path) and not is_valid_save(_migrated(_read_json(path))):
			if is_valid_save(_migrated(_read_json(path + ".bak"))):
				DirAccess.copy_absolute(path + ".bak", path)
				push_warning("[SaveManager] slot %d primary was unreadable; restored it from .bak" % slot)

static func _migrated(value: Variant) -> Variant:
	return migrate_save(value) if value is Dictionary else value

static func _remove_tmp_files(dir_path: String) -> void:
	var da := DirAccess.open(dir_path)
	if da == null:
		return
	for file_name: String in da.get_files():
		if file_name.ends_with(".tmp"):
			da.remove(file_name)

static func is_valid_save(data: Variant) -> bool:
	if not data is Dictionary or int(data.get("format_version", 1)) > CURRENT_FORMAT_VERSION:
		return false
	for key: String in ["player", "game", "night"]:
		if not data.get(key) is Dictionary: return false
	var origin: Variant = data.player.get("origin")
	var basis: Variant = data.player.get("basis")
	if not _valid_vector(origin) or not basis is Array or basis.size() != 3: return false
	for axis: Variant in basis:
		if not _valid_vector(axis): return false
	if data.has("story"):
		# [P1-13] the story block is checked field by field; a bad one makes read_slot fall back to the .bak copy
		if not data.story is Dictionary or not data.story.get("flags") is Dictionary: return false
		if not StoryCheckpoint.validate(data.story): return false
	return true

static func _valid_vector(value: Variant) -> bool:
	if not value is Array or value.size() != 3: return false
	for number: Variant in value:
		if not (number is int or number is float) or not is_finite(float(number)): return false
	return true

static func restore_difficulty(data: Dictionary) -> void:
	var difficulty := String((data.get("game", {}) as Dictionary).get("difficulty", "normal"))
	if difficulty in ["practice", "normal", "hard", "nightmare"]:
		Game.selected_difficulty = difficulty

# -----------------------------------------------------------------------------
# Apply a save dict to the live scene.
# Called from the pause menu / main menu's "CONTINUE" flow after we change
# to house.tscn. The caller is responsible for waiting until the scene has
# finished _ready() before invoking this (we wait one frame internally too).
# -----------------------------------------------------------------------------
static func apply_save(data: Dictionary) -> bool:
	if typeof(data) != TYPE_DICTIONARY:
		push_warning("[SaveManager] apply_save: data is not a dictionary")
		return false
	restore_difficulty(data)
	# Night clock
	if data.has("night"):
		var night: Dictionary = data["night"]
		Night.elapsed = float(night.get("elapsed", 0.0))
		Night.phase = int(night.get("phase", Night.Phase.ACT_1))
		Night.survived = bool(night.get("survived", false))
		Night.survived_handled = bool(night.get("survived_handled", false))
		Night.running = bool(night.get("running", true))
	# Game state
	if data.has("game"):
		var g: Dictionary = data["game"]
		Game.inventory.clear()
		var inv: Variant = g.get("inventory", [])
		if typeof(inv) == TYPE_ARRAY:
			for it in inv:
				Game.inventory.append(String(it))
		Game.tapes_found.clear()
		var tapes: Variant = g.get("tapes_found", [])
		if typeof(tapes) == TYPE_ARRAY:
			for it in tapes:
				Game.tapes_found.append(String(it))
		Game._catch_count = int(g.get("catch_count", 0))
		Game._flashlight_energy = float(g.get("flashlight_energy", 1.0))
		Game._flashlight_depleted = bool(g.get("flashlight_depleted", false))
		# Guest variant: -1 if missing (older saves). The Guest's _ready()
		# will pull this from get_pending_variant() before assigning a new
		# random one, so the saved variant survives scene reloads.
		if g.has("guest_variant"):
			set_pending_variant(int(g.get("guest_variant", -1)))
	# Player pose
	if data.has("player") and Game.player:
		var pd: Dictionary = data["player"]
		var origin_arr: Array = pd.get("origin", [0,0,0])
		var basis_arr: Array = pd.get("basis", [[1,0,0],[0,1,0],[0,0,1]])
		var o := Vector3(float(origin_arr[0]), float(origin_arr[1]), float(origin_arr[2]))
		var rows: Array = basis_arr
		var bx := Vector3(float(rows[0][0]), float(rows[0][1]), float(rows[0][2]))
		var by := Vector3(float(rows[1][0]), float(rows[1][1]), float(rows[1][2]))
		var bz := Vector3(float(rows[2][0]), float(rows[2][1]), float(rows[2][2]))
		var t := Transform3D(Basis(bx, by, bz), o)
		Game.player.global_transform = t
		if Game.player is CharacterBody3D:
			(Game.player as CharacterBody3D).velocity = Vector3.ZERO
	# Interactables — skip / free / restore
	if data.has("interactables"):
		var list: Array = data["interactables"]
		for entry in list:
			_apply_interactable_entry(entry)
	# Notify systems that care
	if Night.phase_changed.is_connected(Game._on_phase_changed):
		# Already connected — fine. Game._on_phase_changed will not re-run
		# because the phase value didn't *change*, but the audio manager /
		# scare scheduler want to know we loaded.
		pass
	return true

static func _apply_interactable_entry(entry: Variant) -> void:
	if typeof(entry) != TYPE_DICTIONARY:
		return
	var e: Dictionary = entry
	var saved_path: String = String(e.get("path", ""))
	if saved_path == "":
		return
	# Try exact path first.
	var node: Node = Engine.get_main_loop().root.get_node_or_null(saved_path)
	if node == null:
		# Path may have moved one level. Try matching by name in the same
		# parent group (doors / hiding_spots / interactable).
		var name: String = String(e.get("name", ""))
		node = _find_by_name(name, e)
	if node == null:
		# The node was probably removed in an update — log + skip.
		print("[SaveManager] save references missing node %s — skipping" % saved_path)
		return
	# Picked up -> mark + queue_free (no longer interactable).
	if bool(e.get("picked_up", false)):
		node.set_meta("picked_up", true)
		node.set("enabled", false)
		# Don't queue_free() until the scene finishes settling. queue_free is
		# safe — it's deferred until the idle frame.
		node.queue_free()
	# Door state
	if "is_open" in e:
		node.set("is_open", bool(e["is_open"]))
	if "locked" in e:
		node.set("locked", bool(e["locked"]))
	# Hiding-spot
	if "player_inside" in e and bool(e["player_inside"]):
		if Game.player:
			var spot := node
			if spot.has_method("enter_hide_at_save"):
				spot.call("enter_hide_at_save", Game.player)
			else:
				# Best-effort: place the player at the spot and flag it.
				spot.set("_player_inside", true)
				spot.set("_player", Game.player)

static func _find_by_name(name: String, e: Dictionary) -> Node:
	if name == "":
		return null
	# Doors live in "door" group, hiding spots in "hiding_spot" group, etc.
	var groups: Array = []
	if "is_open" in e or "locked" in e:
		groups = ["door", "front_door"]
	elif "player_inside" in e:
		groups = ["hiding_spot"]
	else:
		groups = ["interactable", "pickup"]
	for g in groups:
		for n in Engine.get_main_loop().root.get_tree().get_nodes_in_group(g):
			if String(n.name) == name:
				return n
	return null

# -----------------------------------------------------------------------------
# Convenience: capture a full save to slot 0 (quicksave) with a marker.
# -----------------------------------------------------------------------------
static func quick_save() -> bool:
	if not _story_can_save():
		return false
	var d := build_save_dict(true)
	d["slot"] = 0
	_emit_saving("quick", 0)
	var ok := write_slot(0, d)
	if ok:
		backup_slot(0)
	_emit_saved("quick", 0, ok)
	return ok

static func save_to_slot(slot: int) -> bool:
	if not _story_can_save():
		return false
	if slot <= 0 or slot >= SLOT_COUNT:
		push_warning("[SaveManager] save_to_slot out of range: %d" % slot)
		return false
	var d := build_save_dict(false)
	d["slot"] = slot
	_emit_saving("manual", slot)
	var ok := write_slot(slot, d)
	if ok:
		backup_slot(slot)
	_emit_saved("manual", slot, ok)
	return ok

static func auto_save() -> bool:
	if not _story_can_save():
		return false
	# Auto-saves go to slot 0 with a quiet flag (no overwrite-protection
	# because slot 0 is the "latest" slot).
	_preserve_quicksave()
	var d := build_save_dict(false)
	d["is_autosave"] = true
	_emit_saving("auto")
	var ok := write_slot(0, d)
	_emit_saved("auto", 0, ok)
	return ok

## [P1-13] Slot 0 is shared by the quicksave and the autosave. Before an autosave (or a death save) takes over slot 0,
## a quicksave sitting there moves into the rolling backups (bak_0 of slot 0), so an autosave never silently discards it.
static func _preserve_quicksave() -> void:
	var current: Variant = _read_json(slot_path(0))
	if current is Dictionary and bool((current as Dictionary).get("is_quicksave", false)):
		backup_slot(0)

static func _story_can_save() -> bool:
	var director := (Engine.get_main_loop() as SceneTree).get_first_node_in_group("story_director")
	return director == null or StoryCheckpoint.can_save(director)

static func death_save() -> bool:
	# Pre-catch save: snapshot current state, overwrite slot 0. The player
	# can quickload to dodge. Deleted after respawn by the caller.
	# [P1-13] now guarded like every other save (no callers today): a blocked state is never written.
	if not _story_can_save():
		return false
	_preserve_quicksave()
	var d: Dictionary = build_save_dict(false)
	d["is_death_save"] = true
	return write_slot(0, d)

static func clear_death_save() -> void:
	# Remove the autosave/deathsave file once the player has respawned.
	if not has_save(0):
		return
	var d_v: Variant = read_slot(0)
	if typeof(d_v) == TYPE_DICTIONARY and bool(d_v.get("is_death_save", false)):
		delete_slot(0)

# -----------------------------------------------------------------------------
# AUTO-SAVE INDICATOR — signals for "Saving..." / "Saved" UI overlays.
# -----------------------------------------------------------------------------
## Hidden singleton that holds the save-event signals. SaveManager is a
## static utility (no instance state); we expose a singleton-style event bus
## so UI overlays can connect() to a real `signal` from anywhere.
class _SaveEvents:
	extends RefCounted
	signal save_started(kind: String, slot: int)
	signal save_finished(kind: String, slot: int, ok: bool)
	signal cloud_action(action: String, slot: int)

static var _events: _SaveEvents = null

## Lazily-built singleton accessor so consumers can do
## `SaveManager.events().save_started.connect(_on_saving)`.
static func events() -> _SaveEvents:
	if _events == null:
		_events = _SaveEvents.new()
	return _events

static func _emit_saving(kind: String, slot: int = 0) -> void:
	if _events != null:
		_events.save_started.emit(kind, slot)

static func _emit_saved(kind: String, slot: int, ok: bool) -> void:
	if _events != null:
		_events.save_finished.emit(kind, slot, ok)

# -----------------------------------------------------------------------------
# SAVE BACKUP — keep last 3 backups per slot, in case of corruption.
# -----------------------------------------------------------------------------
## Filesystem directory under user:// that holds rolling per-slot backups.
const BACKUP_DIR := "user://saves/backup"
## Number of historical backups kept per slot (newest first, oldest dropped on rotate).
const BACKUP_KEEP := 3

## Per-slot backup directory helper.
static func backup_dir(slot: int) -> String:
	return "%s/slot_%d" % [BACKUP_DIR, slot]

static func backup_path(slot: int, idx: int) -> String:
	return "%s/bak_%d.json" % [backup_dir(slot), idx]

## Ensure the backup dir for a slot exists.
static func ensure_backup_dir(slot: int) -> void:
	var dir := backup_dir(slot)
	if not DirAccess.dir_exists_absolute(ProjectSettings.globalize_path(dir)):
		DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(dir))

## Snapshot the current contents of a slot into the rotation of backups.
## Called automatically by quick_save / save_to_slot / auto_save after a
## successful write so we always have up to BACKUP_KEEP historical copies.
static func backup_slot(slot: int) -> bool:
	if slot < 0 or slot >= SLOT_COUNT:
		return false
	if not has_save(slot):
		return false
	ensure_backup_dir(slot)
	# Rotate: bak_N -> bak_(N-1) (drop the oldest), then write new bak_0.
	for i in range(BACKUP_KEEP - 1, 0, -1):
		var src := backup_path(slot, i - 1)
		var dst := backup_path(slot, i)
		if FileAccess.file_exists(src):
			var sfa := FileAccess.open(src, FileAccess.READ)
			if sfa != null:
				var content := sfa.get_as_text()
				sfa.close()
				var dfa := FileAccess.open(dst, FileAccess.WRITE)
				if dfa != null:
					dfa.store_string(content)
					dfa.close()
	# Read the live slot and write it to bak_0.
	var fa := FileAccess.open(slot_path(slot), FileAccess.READ)
	if fa == null:
		return false
	var text := fa.get_as_text()
	fa.close()
	var nfa := FileAccess.open(backup_path(slot, 0), FileAccess.WRITE)
	if nfa == null:
		return false
	nfa.store_string(text)
	nfa.close()
	return true

## Returns Array of backup timestamps for a slot, newest first.
## Empty entries mean that backup is missing.
static func list_backups(slot: int) -> Array:
	var out: Array = []
	if slot < 0 or slot >= SLOT_COUNT:
		return out
	for i in range(BACKUP_KEEP):
		var p := backup_path(slot, i)
		if FileAccess.file_exists(p):
			var fa := FileAccess.open(p, FileAccess.READ)
			if fa != null:
				var t := fa.get_as_text()
				fa.close()
				var parsed: Variant = JSON.parse_string(t)
				if typeof(parsed) == TYPE_DICTIONARY:
					out.append({
						"index": i,
						"path": p,
						"saved_at_iso": String((parsed as Dictionary).get("saved_at_iso", "")),
					})
				else:
					out.append({"index": i, "path": p, "saved_at_iso": "(corrupt)"})
			else:
				out.append({"index": i, "path": p, "saved_at_iso": "(unreadable)"})
		else:
			out.append({"index": i, "path": p, "saved_at_iso": "(missing)"})
	return out

## Returns the parsed save data for backup `idx` (0 = newest), or null.
static func read_backup(slot: int, idx: int) -> Variant:
	if idx < 0 or idx >= BACKUP_KEEP:
		return null
	var p := backup_path(slot, idx)
	if not FileAccess.file_exists(p):
		return null
	var fa := FileAccess.open(p, FileAccess.READ)
	if fa == null:
		return null
	var t := fa.get_as_text()
	fa.close()
	return JSON.parse_string(t)

## Restore backup `idx` into the live slot. Returns true on success.
static func restore_backup(slot: int, idx: int) -> bool:
	var d_v: Variant = read_backup(slot, idx)
	if typeof(d_v) != TYPE_DICTIONARY:
		return false
	return write_slot(slot, d_v)

# -----------------------------------------------------------------------------
# SAVE DIFF — show what changed between two saves.
# -----------------------------------------------------------------------------
## Diff two save dicts. Returns an Array of change-entries describing each
# field whose value changed between A and B. Format:
##   { key_path: String, kind: "added"|"removed"|"changed", before: Variant, after: Variant }
## Top-level keys that change every save (saved_at_iso, saved_at_unix) are
## excluded by default; pass include_metadata = true to include them.
static func diff_dicts(dict_a: Dictionary, dict_b: Dictionary, include_metadata: bool = false) -> Array:
	var changes: Array = []
	var skip: Array = ["saved_at_iso", "saved_at_unix"]
	var keys: Dictionary = {}
	for k in dict_a.keys():
		keys[k] = true
	for k in dict_b.keys():
		keys[k] = true
	for k in keys.keys():
		var key_str := String(k)
		if not include_metadata and skip.has(key_str):
			continue
		var has_a: bool = dict_a.has(k)
		var has_b: bool = dict_b.has(k)
		if has_a and not has_b:
			changes.append({
				"key_path": key_str,
				"kind": "removed",
				"before": dict_a[k],
				"after": null,
			})
		elif has_b and not has_a:
			changes.append({
				"key_path": key_str,
				"kind": "added",
				"before": null,
				"after": dict_b[k],
			})
		else:
			var va: Variant = dict_a[k]
			var vb: Variant = dict_b[k]
			if not _variants_equal(va, vb):
				changes.append({
					"key_path": key_str,
					"kind": "changed",
					"before": va,
					"after": vb,
				})
	# Also diff key sub-trees of interest (night, game, player).
	for sub in ["night", "game", "player", "interactables"]:
		if dict_a.has(sub) and dict_b.has(sub) \
				and typeof(dict_a[sub]) == TYPE_DICTIONARY \
				and typeof(dict_b[sub]) == TYPE_DICTIONARY:
			var sub_changes := diff_dicts(dict_a[sub], dict_b[sub], include_metadata)
			for c in sub_changes:
				var ce: Dictionary = c
				ce["key_path"] = "%s.%s" % [sub, String(ce.get("key_path", ""))]
				changes.append(ce)
	return changes

static func _variants_equal(a: Variant, b: Variant) -> bool:
	if typeof(a) != typeof(b):
		return false
	match typeof(a):
		TYPE_DICTIONARY:
			var da: Dictionary = a
			var db: Dictionary = b
			if da.size() != db.size():
				return false
			for k in da.keys():
				if not db.has(k):
					return false
				if not _variants_equal(da[k], db[k]):
					return false
			return true
		TYPE_ARRAY:
			var aa: Array = a
			var ab: Array = b
			if aa.size() != ab.size():
				return false
			for i in range(aa.size()):
				if not _variants_equal(aa[i], ab[i]):
					return false
			return true
		_:
			return a == b

## Diff two save slots. Convenience wrapper that reads both slots and calls
## diff_dicts. Returns the Array of changes (empty list if both empty).
static func diff_saves(slot_a: int, slot_b: int, include_metadata: bool = false) -> Array:
	var va: Variant = read_slot(slot_a)
	var vb: Variant = read_slot(slot_b)
	var out: Array = []
	if typeof(va) != TYPE_DICTIONARY and typeof(vb) != TYPE_DICTIONARY:
		return out
	if typeof(va) != TYPE_DICTIONARY:
		out.append({"key_path": "<slot_%d>" % slot_a, "kind": "removed", "before": null, "after": vb})
		return out
	if typeof(vb) != TYPE_DICTIONARY:
		out.append({"key_path": "<slot_%d>" % slot_b, "kind": "removed", "before": va, "after": null})
		return out
	return diff_dicts(va, vb, include_metadata)

## Render a diff Array as a short human-readable string. Used by the UI to
## show "Inventory +1, Tapes 2->4, Player moved, ..." in the share panel.
static func format_diff(diff: Array, max_lines: int = 12) -> String:
	if diff == null:
		return ""
	if diff.is_empty():
		return "(no differences)"
	var lines := PackedStringArray()
	for c in diff:
		var ce: Dictionary = c
		var path: String = String(ce.get("key_path", ""))
		var kind: String = String(ce.get("kind", ""))
		var before: Variant = ce.get("before", null)
		var after: Variant = ce.get("after", null)
		var line := ""
		match kind:
			"added":
				line = "+ %s = %s" % [path, _short(after)]
			"removed":
				line = "- %s (was %s)" % [path, _short(before)]
			"changed":
				line = "~ %s : %s -> %s" % [path, _short(before), _short(after)]
			_:
				line = "? %s" % path
		lines.append(line)
		if lines.size() >= max_lines:
			lines.append("... (%d more)" % max(0, diff.size() - max_lines))
			break
	return "\n".join(lines)

static func _short(v: Variant) -> String:
	if v == null:
		return "null"
	var t := typeof(v)
	match t:
		TYPE_STRING:
			var s := String(v)
			if s.length() > 24:
				return "\"%s...\"" % s.substr(0, 24)
			return "\"%s\"" % s
		TYPE_ARRAY:
			var a: Array = v
			if a.is_empty():
				return "[]"
			return "[%d items]" % a.size()
		TYPE_DICTIONARY:
			var d: Dictionary = v
			return "{%d keys}" % d.size()
		_:
			return str(v)

# -----------------------------------------------------------------------------
# SAVE SHARING — base64-encoded snapshot a player can copy/paste.
# -----------------------------------------------------------------------------
## Magic prefix prepended to base64 save shares so imports can detect non-native data.
const SHARE_PREFIX := "UNCLE-SAVE-V2:"

## Encode a slot's save into a shareable base64 string with a magic prefix so
## we can detect / reject imports that aren't ours. Returns "" on error.
static func share_save(slot: int) -> String:
	var d_v: Variant = read_slot(slot)
	if typeof(d_v) != TYPE_DICTIONARY:
		push_warning("[SaveManager] share_save: slot %d is missing or corrupt" % slot)
		return ""
	var d: Dictionary = d_v
	var json: String = JSON.stringify(d)
	var b64: String = Marshalls.utf8_to_base64(json)
	return "%s%s" % [SHARE_PREFIX, b64]

## Encode any save dict (no slot lookup). Useful for sharing an in-progress
## snapshot that hasn't been written to disk yet.
static func share_dict(d: Dictionary) -> String:
	var json: String = JSON.stringify(d)
	return "%s%s" % [SHARE_PREFIX, Marshalls.utf8_to_base64(json)]

## Decode a base64 share string back to a Dictionary, or null if invalid.
static func decode_share(encoded: String) -> Variant:
	if not encoded.begins_with(SHARE_PREFIX):
		return null
	var raw: String = encoded.substr(SHARE_PREFIX.length())
	var json: String = Marshalls.base64_to_utf8(raw)
	if json == "":
		return null
	return JSON.parse_string(json)

## Import a share string into the given slot. Validates the magic prefix and
## round-trippability before writing. Returns true on success.
static func import_share(encoded: String, slot: int) -> bool:
	if slot < 0 or slot >= SLOT_COUNT:
		push_warning("[SaveManager] import_share: invalid slot %d" % slot)
		return false
	var d_v: Variant = decode_share(encoded)
	if typeof(d_v) != TYPE_DICTIONARY:
		push_warning("[SaveManager] import_share: decode failed")
		return false
	# Sanity-check minimum required keys.
	var d: Dictionary = d_v
	if not d.has("format_version"):
		return false
	# [P1-13] a shared save is untrusted: migrate it, then run the same checks as a local load
	d = migrate_save(d)
	if not is_valid_save(d):
		push_warning("[SaveManager] import_share: payload failed validation")
		return false
	# Mark the import so the player knows the data didn't originate here.
	d["imported_at_iso"] = Time.get_datetime_string_from_system(true)
	d["imported_from_share"] = true
	d["slot"] = slot
	return write_slot(slot, d)

# -----------------------------------------------------------------------------
# CLOUD SAVE — simulated cloud sync that uses local files but pretends to
# be a remote service. Lives under user://cloud/<profile>/slot_<N>.json so it
# is separate from the local saves the player actually plays from.
# -----------------------------------------------------------------------------
## Filesystem directory under user:// where simulated cloud save copies live.
const CLOUD_DIR := "user://cloud"
## Profile name for the simulated cloud-save scope (single profile for now).
const CLOUD_PROFILE := "default"

## Per-slot cloud path.
static func cloud_path(slot: int) -> String:
	return "%s/%s/slot_%d.json" % [CLOUD_DIR, CLOUD_PROFILE, slot]

## Ensure cloud dir exists.
static func ensure_cloud_dir() -> void:
	var d := "%s/%s" % [CLOUD_DIR, CLOUD_PROFILE]
	if not DirAccess.dir_exists_absolute(ProjectSettings.globalize_path(d)):
		DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(d))

## Returns true if a cloud copy exists for the slot.
static func cloud_has(slot: int) -> bool:
	if slot < 0 or slot >= SLOT_COUNT:
		return false
	return FileAccess.file_exists(cloud_path(slot))

## Push a local slot to cloud. Returns true on success.
static func cloud_upload(slot: int) -> bool:
	if slot < 0 or slot >= SLOT_COUNT:
		return false
	if not has_save(slot):
		push_warning("[SaveManager] cloud_upload: no local save for slot %d" % slot)
		return false
	ensure_cloud_dir()
	var src := FileAccess.open(slot_path(slot), FileAccess.READ)
	if src == null:
		return false
	var content := src.get_as_text()
	src.close()
	var dst := FileAccess.open(cloud_path(slot), FileAccess.WRITE)
	if dst == null:
		return false
	dst.store_string(content)
	dst.close()
	_emit_cloud("uploaded", slot)
	return true

## Pull a cloud slot back into local storage. Returns true on success.
static func cloud_download(slot: int) -> bool:
	if not cloud_has(slot):
		return false
	var src := FileAccess.open(cloud_path(slot), FileAccess.READ)
	if src == null:
		return false
	var content := src.get_as_text()
	src.close()
	# Only accept JSON we can decode + that looks like our save format.
	var parsed: Variant = JSON.parse_string(content)
	if typeof(parsed) != TYPE_DICTIONARY:
		return false
	var d: Dictionary = parsed
	if not d.has("format_version"):
		return false
	# [P1-13] a cloud copy goes through the same migration and checks as a local load before it can replace a slot
	d = migrate_save(d)
	if not is_valid_save(d):
		push_warning("[SaveManager] cloud_download: copy failed validation")
		return false
	d["cloud_pulled_at_iso"] = Time.get_datetime_string_from_system(true)
	return write_slot(slot, d)

## Remove a cloud slot copy (no-op if missing).
static func cloud_delete(slot: int) -> void:
	if not cloud_has(slot):
		return
	DirAccess.remove_absolute(ProjectSettings.globalize_path(cloud_path(slot)))

## Returns Array of cloud-slot info dicts (index, exists, iso).
static func cloud_list() -> Array:
	var out: Array = []
	for slot in range(SLOT_COUNT):
		var info := {
			"slot": slot,
			"exists": cloud_has(slot),
			"saved_at_iso": "",
		}
		if cloud_has(slot):
			var fa := FileAccess.open(cloud_path(slot), FileAccess.READ)
			if fa != null:
				var t := fa.get_as_text()
				fa.close()
				var parsed: Variant = JSON.parse_string(t)
				if typeof(parsed) == TYPE_DICTIONARY:
					info["saved_at_iso"] = String((parsed as Dictionary).get("saved_at_iso", ""))
		out.append(info)
	return out

static func _emit_cloud(action: String, slot: int) -> void:
	if _events != null and _events.has_signal("cloud_action"):
		_events.emit_signal("cloud_action", action, slot)

# -----------------------------------------------------------------------------
# 5 PRESET SYSTEMS
# -----------------------------------------------------------------------------
# 1) Settings presets  — bundled A11y value bundles for one-tap config
# 2) Quick load presets — synthetic save dicts representing run progress
# 3) Challenge presets — pre-baked Challenge.current_mode + modifier tables
# 4) Audio presets      — volume balance bundles (subset of settings presets)
#
# Each preset is a plain Dictionary of named keys → recommended values. The
# caller iterates the dict and writes the values into A11y / Challenge /
# Game / Night. We never mutate state from here — callers do.
# -----------------------------------------------------------------------------

# === Settings preset names ===
const SETTINGS_PRESET_CINEMA := "cinema"
const SETTINGS_PRESET_BALANCED := "balanced"
const SETTINGS_PRESET_HARDCORE := "hardcore"
const SETTINGS_PRESET_ACCESSIBILITY := "accessibility"

# === Quick load preset names ===
const QUICK_LOAD_JUST_STARTED := "just_started"
const QUICK_LOAD_HALFWAY := "halfway"
const QUICK_LOAD_ALMOST_DONE := "almost_done"

# === Challenge preset names ===
const CHALLENGE_PRESET_STANDARD := "standard"
const CHALLENGE_PRESET_HARDCORE := "hardcore"
const CHALLENGE_PRESET_SPEEDRUN := "speedrun"
const CHALLENGE_PRESET_PERMADEATH := "permadeath"
const CHALLENGE_PRESET_NO_HIDE := "no_hide"
const CHALLENGE_PRESET_FLASHLIGHT_ONLY := "flashlight_only"
const CHALLENGE_PRESET_LIGHTS_OUT := "lights_out"
const CHALLENGE_PRESET_SPRINT := "sprint"

# === Audio preset names ===
const AUDIO_PRESET_HEADPHONES := "headphones"
const AUDIO_PRESET_SPEAKERS := "speakers"
const AUDIO_PRESET_LATE_NIGHT := "late_night"

# Night-phase clock ranges — used by quick-load presets to compute the
# "elapsed seconds" payload. Default night is 2700s (45 minutes real time).
## Default real-time night length (45 minutes) used by quick-load presets.
const DEFAULT_NIGHT_SECONDS: float = 2700.0

# -----------------------------------------------------------------------------
# 1) SETTINGS PRESETS
# -----------------------------------------------------------------------------
# Returns a Dictionary mapping A11y property name → recommended value for the
# given preset name. Unknown preset names return the balanced default.
static func settings_preset(name: String) -> Dictionary:
	match name:
		SETTINGS_PRESET_CINEMA:
			# Lowest friction for recording / streaming — clear image, bright
			# scene, full audio.
			return {
				# Graphics
				"brightness": 1.15,
				# Audio — neutral, no late-night rolloff
				"master_volume_db": 0.0,
				"sfx_volume_db": 1.0,
				"ambient_volume_db": 0.0,
				"humming_volume_db": 0.5,
				# Gameplay
				"invert_y_axis": false,
				"sprint_toggle": true,
				"crouch_toggle": false,
				"prompt_size": A11y.PromptSize.MEDIUM,
				# Accessibility — off (we want the full experience for capture)
				"reduce_motion": false,
				"reduce_flashing": false,
				"high_contrast_prompts": false,
				"color_blind_mode": A11y.ColorBlind.NONE,
				"stinger_flash": false,
				"reduce_jump_scares": false,
				"haptic_enabled": false,
				"haptic_footsteps": false,
				"large_buttons": false,
				"show_direction_to_objective": false,
				"jump_toggle": false,
				"flashlight_toggle": true,
			}
		SETTINGS_PRESET_HARDCORE:
			# Lowest fidelity for weak devices — low brightness, low
			# ambient/humming to save CPU.
			return {
				"brightness": 0.85,
				"master_volume_db": -3.0,
				"sfx_volume_db": -3.0,
				"ambient_volume_db": -12.0,
				"humming_volume_db": -18.0,
				"invert_y_axis": false,
				"sprint_toggle": false,
				"crouch_toggle": false,
				"prompt_size": A11y.PromptSize.SMALL,
				"reduce_motion": true,   # skip expensive scene tweens
				"reduce_flashing": true,
				"high_contrast_prompts": false,
				"color_blind_mode": A11y.ColorBlind.NONE,
				"stinger_flash": false,
				"reduce_jump_scares": true,
				"haptic_enabled": false,
				"haptic_footsteps": false,
				"large_buttons": false,
				"show_direction_to_objective": false,
				"jump_toggle": false,
				"flashlight_toggle": false,
			}
		SETTINGS_PRESET_ACCESSIBILITY:
			# Max contrast, reduced motion, large prompts, full a11y safety.
			return {
				"brightness": 1.10,
				"master_volume_db": 2.0,
				"sfx_volume_db": 3.0,
				"ambient_volume_db": 1.0,
				"humming_volume_db": 0.0,
				"invert_y_axis": false,
				"sprint_toggle": true,
				"crouch_toggle": true,
				"prompt_size": A11y.PromptSize.LARGE,
				"reduce_motion": true,
				"reduce_flashing": true,
				"high_contrast_prompts": true,
				"color_blind_mode": A11y.ColorBlind.NONE,
				"stinger_flash": true,
				"reduce_jump_scares": true,
				"haptic_enabled": true,
				"haptic_footsteps": true,
				"large_buttons": true,
				"show_direction_to_objective": true,
				"jump_toggle": true,
				"flashlight_toggle": true,
			}
		_:
			# Balanced (default) — the values from _reset_defaults in
			# settings_menu.gd, plus accessibility defaults.
			return {
				"brightness": 1.0,
				"master_volume_db": 0.0,
				"sfx_volume_db": 0.0,
				"ambient_volume_db": 0.0,
				"humming_volume_db": 0.0,
				"invert_y_axis": false,
				"sprint_toggle": false,
				"crouch_toggle": false,
				"prompt_size": A11y.PromptSize.MEDIUM,
				"reduce_motion": false,
				"reduce_flashing": false,
				"high_contrast_prompts": false,
				"color_blind_mode": A11y.ColorBlind.NONE,
				"stinger_flash": false,
				"reduce_jump_scares": false,
				"haptic_enabled": true,
				"haptic_footsteps": false,
				"large_buttons": false,
				"show_direction_to_objective": false,
				"jump_toggle": false,
				"flashlight_toggle": false,
			}

## Applies the named settings preset to the A11y singleton and persists it.
## Returns the list of property names that were changed.
static func apply_settings_preset(name: String) -> Array:
	var preset := settings_preset(name)
	if preset.is_empty():
		return []
	var changed: Array = []
	for prop in preset.keys():
		if prop in A11y:
			A11y.set(prop, preset[prop])
			changed.append(prop)
	A11y.apply_audio()
	A11y.save_settings()
	return changed

## Returns the display label for a settings preset (e.g. "Balanced").
static func settings_preset_label(name: String) -> String:
	match name:
		SETTINGS_PRESET_CINEMA: return "Cinematic"
		SETTINGS_PRESET_BALANCED: return "Balanced"
		SETTINGS_PRESET_HARDCORE: return "Hardcore"
		SETTINGS_PRESET_ACCESSIBILITY: return "Accessibility"
		_: return name.capitalize()

## Lists every settings preset name in display order.
static func settings_preset_names() -> Array:
	return [SETTINGS_PRESET_CINEMA, SETTINGS_PRESET_BALANCED,
		SETTINGS_PRESET_HARDCORE, SETTINGS_PRESET_ACCESSIBILITY]

# -----------------------------------------------------------------------------
# 2) QUICK LOAD PRESETS
# -----------------------------------------------------------------------------
# Returns a synthetic save dict for the named quick-load preset. Caller is
# expected to call apply_save() on it after switching to house.tscn.
#
# Player origin is the same as the spawn point of the default run; only
# Night.elapsed / Night.phase / Game state vary.
static func quick_load_preset(name: String) -> Dictionary:
	var d := {
		"format_version": CURRENT_FORMAT_VERSION,
		"saved_at_iso": Time.get_datetime_string_from_system(true),
		"saved_at_unix": Time.get_unix_time_from_system(),
		"is_quicksave": false,
		"is_quick_load_preset": true,
		"quick_load_preset_name": name,
	}
	# Player spawn — same as build_save_dict() defaults.
	var player := {
		"origin": [0.0, 0.0, 0.0],
		"basis": [
			[1.0, 0.0, 0.0],
			[0.0, 1.0, 0.0],
			[0.0, 0.0, 1.0],
		],
		"rotation_y": 0.0,
	}
	# Game state — empty inventory, fresh flashlight, no catches.
	var game := {
		"inventory": [],
		"tapes_found": [],
		"catch_count": 0,
		"flashlight_energy": 1.0,
		"flashlight_depleted": false,
	}
	# Night — varies by preset.
	var night := {
		"elapsed": 0.0,
		"phase": int(Night.Phase.ACT_1),
		"survived": false,
		"survived_handled": false,
		"running": true,
	}
	match name:
		QUICK_LOAD_JUST_STARTED:
			night["elapsed"] = 0.0
			night["phase"] = int(Night.Phase.ACT_1)
		QUICK_LOAD_HALFWAY:
			night["elapsed"] = DEFAULT_NIGHT_SECONDS * 0.5
			night["phase"] = int(Night.Phase.ACT_2)
		QUICK_LOAD_ALMOST_DONE:
			night["elapsed"] = DEFAULT_NIGHT_SECONDS * 0.85
			night["phase"] = int(Night.Phase.ACT_3)
		_:
			night["elapsed"] = 0.0
			night["phase"] = int(Night.Phase.ACT_1)
	d["night"] = night
	d["player"] = player
	d["game"] = game
	d["interactables"] = []
	return d

## Writes the named quick-load preset into the given save slot. Returns true
## on success. The caller must switch scenes to house.tscn and then call
## apply_save() with read_slot(slot) to land in the preset state.
static func write_quick_load_preset(slot: int, name: String) -> bool:
	if slot < 0 or slot >= SLOT_COUNT:
		push_error("[SaveManager] write_quick_load_preset: invalid slot %d" % slot)
		return false
	var d := quick_load_preset(name)
	d["slot"] = slot
	d["preset_label"] = name
	return write_slot(slot, d)

## Returns the display label for a quick-load preset (e.g. "Halfway").
static func quick_load_preset_label(name: String) -> String:
	match name:
		QUICK_LOAD_JUST_STARTED: return "Just Started"
		QUICK_LOAD_HALFWAY: return "Halfway"
		QUICK_LOAD_ALMOST_DONE: return "Almost Done"
		_: return name.capitalize()

static func quick_load_preset_names() -> Array:
	return [QUICK_LOAD_JUST_STARTED, QUICK_LOAD_HALFWAY, QUICK_LOAD_ALMOST_DONE]

# -----------------------------------------------------------------------------
# 3) CHALLENGE PRESETS
# -----------------------------------------------------------------------------
# Returns a Dictionary describing the named challenge preset. The dict has
#   "mode": String                  — Challenge.MODE_* constant
#   "description": String           — human-readable tagline
#   "modifiers": Dictionary         — map of consumer-name → multiplier value
# Consumers (Night, Game, Tension, Guest AI) read this and apply the
# modifiers at run start.
static func challenge_preset(name: String) -> Dictionary:
	match name:
		CHALLENGE_PRESET_HARDCORE:
			return {
				"mode": Challenge.MODE_HARD,
				"description": "Hard mode — 25-min nights, +20% Guest speed, +30% hearing, 2x flashlight drain, +50% tension gain, no bed-hide.",
				"modifiers": {
					"night_seconds": 1500.0,
					"guest_speed_mult": 1.20,
					"guest_hearing_mult": 1.30,
					"flashlight_drain_mult": 2.0,
					"tension_gain_mult": 1.5,
					"bed_hide_disabled": true,
				},
			}
		CHALLENGE_PRESET_SPEEDRUN:
			return {
				"mode": Challenge.MODE_SPEEDRUN,
				"description": "Speedrun — timer starts on first frame, recorded for the leaderboard.",
				"modifiers": {
					"timer_active": true,
					"speedrun_tracked": true,
				},
			}
		CHALLENGE_PRESET_PERMADEATH:
			return {
				"mode": Challenge.MODE_PERMADEATH,
				"description": "Permadeath — one life. Catching ends the run.",
				"modifiers": {
					"permadeath": true,
					"delete_save_on_catch": true,
				},
			}
		CHALLENGE_PRESET_NO_HIDE:
			return {
				"mode": Challenge.MODE_NO_HIDE,
				"description": "No Hide — hiding spots are unusable. Survive on movement + line-of-sight.",
				"modifiers": {
					"hide_spots_disabled": true,
					"guest_speed_mult": 1.10,
				},
			}
		CHALLENGE_PRESET_FLASHLIGHT_ONLY:
			return {
				"mode": Challenge.MODE_FLASHLIGHT_ONLY,
				"description": "Flashlight Only — flashlight drains 3x faster but you start with 5 batteries.",
				"modifiers": {
					"flashlight_drain_mult": 3.0,
					"battery_count": 5,
				},
			}
		CHALLENGE_PRESET_LIGHTS_OUT:
			return {
				"mode": Challenge.MODE_LIGHTS_OUT,
				"description": "Lights Out — all in-scene lights are dead. You have one battery.",
				"modifiers": {
					"lights_disabled": true,
					"battery_count": 1,
				},
			}
		CHALLENGE_PRESET_SPRINT:
			return {
				"mode": Challenge.MODE_SPRINT,
				"description": "Sprint — Guest +50% faster, player +30% faster, 15-min night, 1.25x flashlight drain.",
				"modifiers": {
					"night_seconds": 900.0,
					"guest_speed_mult": 1.50,
					"player_speed_mult": 1.30,
					"flashlight_drain_mult": 1.25,
				},
			}
		_:
			# Standard / balanced — no mode, no modifiers.
			return {
				"mode": Challenge.MODE_NONE,
				"description": "Standard run — default night length, all systems on.",
				"modifiers": {},
			}

## Applies the named challenge preset to the Challenge singleton + returns
## the mode identifier. Callers are still responsible for telling Game /
## Night / Tension to refresh — but we set Challenge.current_mode here.
static func apply_challenge_preset(name: String) -> String:
	var preset := challenge_preset(name)
	var mode: String = String(preset.get("mode", Challenge.MODE_NONE))
	Challenge.current_mode = mode
	return mode

static func challenge_preset_label(name: String) -> String:
	match name:
		CHALLENGE_PRESET_STANDARD: return "Standard"
		CHALLENGE_PRESET_HARDCORE: return "Hardcore"
		CHALLENGE_PRESET_SPEEDRUN: return "Speedrun"
		CHALLENGE_PRESET_PERMADEATH: return "Permadeath"
		CHALLENGE_PRESET_NO_HIDE: return "No Hide"
		CHALLENGE_PRESET_FLASHLIGHT_ONLY: return "Flashlight Only"
		CHALLENGE_PRESET_LIGHTS_OUT: return "Lights Out"
		CHALLENGE_PRESET_SPRINT: return "Sprint"
		_: return name.capitalize()

static func challenge_preset_names() -> Array:
	return [CHALLENGE_PRESET_STANDARD, CHALLENGE_PRESET_HARDCORE,
		CHALLENGE_PRESET_SPEEDRUN, CHALLENGE_PRESET_PERMADEATH,
		CHALLENGE_PRESET_NO_HIDE, CHALLENGE_PRESET_FLASHLIGHT_ONLY,
		CHALLENGE_PRESET_LIGHTS_OUT, CHALLENGE_PRESET_SPRINT]

# -----------------------------------------------------------------------------
# 4) AUDIO PRESETS
# -----------------------------------------------------------------------------
# Volume-balance bundles (subset of settings presets). Each preset adjusts
# the four A11y volume buses (master / sfx / ambient / humming) for the
# described listening context.
static func audio_preset(name: String) -> Dictionary:
	match name:
		AUDIO_PRESET_HEADPHONES:
			return {
				"master_volume_db": 0.0,
				"sfx_volume_db": -1.0,     # headphones need less SFX to feel loud
				"ambient_volume_db": 2.0,  # ambient bed shines on headphones
				"humming_volume_db": 3.0,  # Guest humming is intimate & spatial
			}
		AUDIO_PRESET_SPEAKERS:
			return {
				"master_volume_db": 0.0,
				"sfx_volume_db": 2.0,      # boost SFX to cut through room
				"ambient_volume_db": 0.0,
				"humming_volume_db": 1.0,
			}
		AUDIO_PRESET_LATE_NIGHT:
			return {
				"master_volume_db": -6.0,  # overall quieter
				"sfx_volume_db": -3.0,     # SFX rolled off so they don't wake
				"ambient_volume_db": 0.0,  # ambient bed unchanged
				"humming_volume_db": -4.0, # humming rolled off hardest
			}
		_:
			return audio_preset(AUDIO_PRESET_SPEAKERS)

## Applies the named audio preset to A11y. Returns the list of properties
## that were updated. Calls apply_audio() so the bus volumes take effect
## immediately without restarting the AudioServer.
static func apply_audio_preset(name: String) -> Array:
	var preset := audio_preset(name)
	var changed: Array = []
	for prop in preset.keys():
		if prop in A11y:
			A11y.set(prop, preset[prop])
			changed.append(prop)
	A11y.apply_audio()
	A11y.save_settings()
	return changed

static func audio_preset_label(name: String) -> String:
	match name:
		AUDIO_PRESET_HEADPHONES: return "Headphones"
		AUDIO_PRESET_SPEAKERS: return "Speakers"
		AUDIO_PRESET_LATE_NIGHT: return "Late Night"
		_: return name.capitalize()

static func audio_preset_names() -> Array:
	return [AUDIO_PRESET_HEADPHONES, AUDIO_PRESET_SPEAKERS, AUDIO_PRESET_LATE_NIGHT]
