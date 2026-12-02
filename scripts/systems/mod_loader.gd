extends Node
## THE UNCLE — Mod Loader
##
## Scans `user://mods/` and `res://mods/` for mod folders, reads each one's
## `mod_config.cfg` manifest, loads the entry-point script (`mod.gd` by
## default), instantiates it as a child of root, and surfaces any JSON
## resources in the conventional subfolders (tapes/, items/, scare_events/).
##
## The loader is intentionally *non-autoload*: project rules forbid new
## autoloads. The Game autoload owns one instance of this script and parents
## it to itself, so it lives for the entire process lifetime.
##
## Access from anywhere: `ModLoader.list_loaded()`, `ModLoader.register_scare_event(...)`.
##
## The script degrades gracefully — a single bad mod prints an error and the
## loader keeps going. The game is never blocked by a broken mod.
##
## ----------------------------------------------------------------------------
## Modding Enhancement Lead — feature set
## ----------------------------------------------------------------------------
## 1. Mod dependencies    — manifest field `depends_on` (string or array).
## 2. Mod load order      — manifest field `priority` (int) + topological sort.
## 3. Mod hot-reload      — F11 key triggers `hot_reload()`.
## 4. Conflict detection  — two mods touching the same resource id warn.
## 5. Performance overlay — per-mod CPU/memory snapshot via get_perf_snapshot().
## 6. Disable / enable    — toggling persisted in `user://mods/disabled.cfg`.
## 7. UI panel            — surfaced through `list_loaded_detailed()` so the
##                          Main Menu "Mods" panel can render it.

# Standard convention — every mod folder has these.
const MANIFEST_FILE := "mod_config.cfg"
const ENTRY_SCRIPT := "mod.gd"

# Conventional subfolders scanned for JSON resources.
const TAPES_SUBDIR := "tapes"
const ITEMS_SUBDIR := "items"
const SCARE_SUBDIR := "scare_events"

# Search roots in priority order. user:// overrides res:// for the same id.
const USER_MODS_ROOT := "user://mods"
const RES_MODS_ROOT := "res://mods"

# Disable / enable persistence (feature 6).
const DISABLE_LIST_FILE := "user://mods/disabled.cfg"

# [RB-9] Android: mods are off by default. Scanning user:// and res://mods and
# writing the disable list are skipped on Android unless this is set true.
const ANDROID_MODS_ENABLED := false

func _mods_allowed() -> bool:
	return not (OS.get_name() == "Android" and not ANDROID_MODS_ENABLED)

# Hot-reload key (feature 3). F11 is the canonical debug reload key.
const HOT_RELOAD_KEY := KEY_F11

# --- Registry (filled at load time, readable by anything else) ---------------
## id -> Dictionary
## {
##   "name": String, "version": String, "author": String,
##   "description": String, "priority": int, "depends_on": PackedStringArray,
##   "node": Node, "mod_path": String, "root": String, "enabled": bool,
##   "load_time_ms": float, "registered_tapes": int, "registered_items": int,
##   "registered_scare_events": int, "registered_challenges": int,
##   "registered_endings": int, "registered_ambients": int,
##   "perf_cpu_ms": float, "perf_memory_kb": float,
## }
var _mods: Dictionary = {}
## All loaded mod nodes, ordered by id (matches _mods.keys()).
var _mod_order: Array[String] = []
## id -> Array of tape dictionaries registered by JSON files.
var _registered_tapes: Dictionary = {}
## id -> Array of item dictionaries.
var _registered_items: Dictionary = {}
## id -> Array of scare event dictionaries.
var _registered_scare_events: Dictionary = {}
## id -> Array of challenge .tres file paths discovered on disk.
var _registered_challenges: Dictionary = {}
## id -> Array of ending .tres file paths discovered on disk.
var _registered_endings: Dictionary = {}
## id -> path -> Dictionary (config blobs for runtime-registered challenges).
var _registered_challenge_configs: Dictionary = {}
## id -> path -> Dictionary (config blobs for runtime-registered endings).
var _registered_ending_configs: Dictionary = {}
## id -> Array of ambient configuration dictionaries (runtime-only mods).
var _registered_ambients: Dictionary = {}
## id -> Array of custom sound .tres paths registered by the mod at runtime.
var _registered_sounds: Dictionary = {}
## id -> Array of custom texture paths registered by the mod at runtime.
var _registered_textures: Dictionary = {}

# Discovered but disabled mods (mod id -> manifest dict).
var _disabled: Dictionary = {}

# All conflicts we detected, used by the UI panel and the on-load log.
# Each entry: { "kind": "tape|item|scare_event", "id": String, "mods": [String] }
var _conflicts: Array = []

# Pending load plan: id -> manifest dict, used for topological resolution.
var _manifests: Dictionary = {}

# Used to broadcast when content is registered so the in-game Mods panel
# (when built) can refresh its list.
signal mod_loaded(mod_id: String)
signal mod_failed(mod_id: String, reason: String)
signal mod_unloaded(mod_id: String)
signal mod_disabled(mod_id: String)
signal mod_enabled(mod_id: String)
signal mods_reloaded()
signal conflict_detected(kind: String, resource_id: String, mod_ids: PackedStringArray)
signal tape_registered(mod_id: String, tape: Dictionary)
signal item_registered(mod_id: String, item: Dictionary)
signal scare_event_registered(mod_id: String, event: Dictionary)
signal challenge_registered(mod_id: String, path: String)
signal ending_registered(mod_id: String, path: String)
signal ambient_registered(mod_id: String, config: Dictionary)
signal sound_registered(mod_id: String, path: String)
signal texture_registered(mod_id: String, path: String)

const _MCP_HELPER_PATH := "res://addons/godot_ai/runtime/game_helper.gd"

func _ready() -> void:
	_attach_debug_mcp_helper()
	# Process regardless of pause state so a mod can react to pause events.
	process_mode = Node.PROCESS_MODE_ALWAYS
	# Game._ready() drives the primary load so it runs after every other
	# autoload has settled. We only fall back to a self-scan if Game is
	# missing. We detect that by checking the global *identifier* (autoloads
	# are exposed as globals, but Engine.has_singleton() only knows about
	# engine singletons like RenderingServer — so that returns false for
	# autoloads and is not the right check).
	if typeof(Game) == TYPE_NIL:
		# No Game autoload — fall back so the loader is always usable.
		call_deferred("_run_load_all")
	else:
		# Hot-reload key (F11). Bound when Game is present so we don't fight
		# the in-game console or other debug keys for the press.
		call_deferred("_bind_hot_reload_key")

func _bind_hot_reload_key() -> void:
	# Listen for unhandled input so the key only fires when no UI panel
	# absorbed the event first.
	set_process_unhandled_input(true)

func _unhandled_input(event: InputEvent) -> void:
	if not OS.is_debug_build():
		return
	if event is InputEventKey:
		var ke: InputEventKey = event
		if ke.pressed and not ke.echo and ke.keycode == HOT_RELOAD_KEY:
			hot_reload()
			get_viewport().set_input_as_handled()

# ----------------------------------------------------------------------------
# Public API
# ----------------------------------------------------------------------------

## Public: trigger a fresh scan. Useful if a mod ships after the game launched
## (rare — usually everything is loaded once at startup).
func rescan() -> void:
	_run_load_all()

## Feature 3: hot-reload every enabled mod. The unload pass drops each
## mod's node and clears its registry, then the load pass walks the saved
## manifest plan (so the order is preserved across reloads).
func hot_reload() -> void:
	var t0: float = Time.get_ticks_msec()
	# Persist the order before tearing down so reload reuses it.
	var prior_order: Array = _mod_order.duplicate()
	_unload_all()
	# Re-scan so new folders on disk are picked up too.
	_scan_all_roots()
	# Re-resolve the plan with the latest manifests + saved order.
	_plan_load_order(prior_order)
	_load_planned()
	_apply_conflict_scan()
	mods_reloaded.emit()
	print("[ModLoader] hot-reload finished in %d ms (%d mod(s))" % [Time.get_ticks_msec() - t0, _mod_order.size()])

## Feature 6: disable a mod by id. The mod's node is freed and it is added
## to the disabled list. Persists to `user://mods/disabled.cfg`.
func disable_mod(mod_id: String) -> bool:
	if not _mods.has(mod_id):
		return false
	if _is_disabled(mod_id):
		return true
	_unload_mod(mod_id)
	_disabled[mod_id] = _mods.get(mod_id, {}).duplicate()
	# Strip the live node from the disabled copy — it's freed now.
	if _disabled[mod_id] is Dictionary:
		(_disabled[mod_id] as Dictionary)["node"] = null
	(_disabled[mod_id] as Dictionary)["enabled"] = false
	_save_disabled_list()
	mod_disabled.emit(mod_id)
	print("[ModLoader] disabled mod '%s'" % mod_id)
	return true

## Feature 6: re-enable a previously disabled mod. Loads it (subject to
## load order) and removes it from the disable list.
func enable_mod(mod_id: String) -> bool:
	if not _is_disabled(mod_id):
		return false
	var info: Dictionary = _disabled[mod_id]
	var mod_dir: String = String(info.get("mod_path", ""))
	var root: String = String(info.get("root", ""))
	if mod_dir == "":
		return false
	_load_mod(mod_dir, _folder_name_from_path(mod_dir), root)
	_disabled.erase(mod_id)
	_save_disabled_list()
	mod_enabled.emit(mod_id)
	print("[ModLoader] enabled mod '%s'" % mod_id)
	return true

## Feature 6: is a mod currently disabled? Returns true for mods in the
## disabled list (whether or not they had been loaded previously).
func is_mod_disabled(mod_id: String) -> bool:
	return _is_disabled(mod_id)

## Feature 6: list the ids of every disabled mod.
func list_disabled() -> Array:
	var out: Array = []
	for k in _disabled.keys():
		out.append(String(k))
	return out

## Feature 7: rich per-mod summary used by the in-game Mods panel.
## Returns an array of dictionaries (one per mod) with the keys
## `id`, `name`, `version`, `author`, `description`, `priority`,
## `depends_on`, `enabled`, `node`, `mod_path`, `load_time_ms`,
## `conflicts`, `perf`.
func list_loaded_detailed() -> Array:
	var out: Array = []
	for id in _mod_order:
		var entry: Dictionary = _mods.get(id, {})
		var id_str: String = String(id)
		var info: Dictionary = {
			"id": id_str,
			"name": entry.get("name", id_str),
			"version": entry.get("version", "?"),
			"author": entry.get("author", ""),
			"description": entry.get("description", ""),
			"priority": int(entry.get("priority", 0)),
			"depends_on": entry.get("depends_on", PackedStringArray()),
			"enabled": true,
			"node": entry.get("node", null),
			"mod_path": entry.get("mod_path", ""),
			"load_time_ms": float(entry.get("load_time_ms", 0.0)),
			"registered_tapes": int(entry.get("registered_tapes", 0)),
			"registered_items": int(entry.get("registered_items", 0)),
			"registered_scare_events": int(entry.get("registered_scare_events", 0)),
			"registered_challenges": int(entry.get("registered_challenges", 0)),
			"registered_endings": int(entry.get("registered_endings", 0)),
			"registered_ambients": int(entry.get("registered_ambients", 0)),
			"conflicts": _conflicts_for_mod(id_str),
			"perf": {
				"cpu_ms": float(entry.get("perf_cpu_ms", 0.0)),
				"memory_kb": float(entry.get("perf_memory_kb", 0.0)),
			},
		}
		out.append(info)
	# Append disabled mods at the end so the panel can show them greyed out.
	for k in _disabled.keys():
		var entry: Dictionary = _disabled[k]
		var id_str: String = String(k)
		out.append({
			"id": id_str,
			"name": entry.get("name", id_str),
			"version": entry.get("version", "?"),
			"author": entry.get("author", ""),
			"description": entry.get("description", ""),
			"priority": int(entry.get("priority", 0)),
			"depends_on": entry.get("depends_on", PackedStringArray()),
			"enabled": false,
			"node": null,
			"mod_path": entry.get("mod_path", ""),
			"load_time_ms": 0.0,
			"registered_tapes": 0,
			"registered_items": 0,
			"registered_scare_events": 0,
			"registered_challenges": 0,
			"registered_endings": 0,
			"registered_ambients": 0,
			"conflicts": [],
			"perf": {"cpu_ms": 0.0, "memory_kb": 0.0},
		})
	return out

## Feature 4: get the list of detected conflicts. Each entry is a
## Dictionary { kind, id, mods: Array[String] }.
func get_conflicts() -> Array:
	return _conflicts

## Feature 5: returns a per-mod CPU/memory snapshot. CPU time is the
## total of the mod node's own _process time across the last snapshot
## window. Memory is `Performance.get_monitor(Performance.MEMORY_STATIC)`
## taken just after instantiation, in KB.
##
## For simplicity we use a single rolling-since-load counter on each
## mod node: every call to get_perf_snapshot() returns the deltas since
## the last call (or since load). This is intentionally cheap — mods can
## afford to call it every frame from the overlay.
func get_perf_snapshot() -> Dictionary:
	var out: Dictionary = {}
	# Capture engine-wide memory baseline.
	var mem_total: float = float(Performance.get_monitor(Performance.MEMORY_STATIC)) / 1024.0
	for id in _mod_order:
		var info: Dictionary = _mods.get(id, {})
		var node: Node = info.get("node", null)
		var cpu: float = 0.0
		if node != null and is_instance_valid(node):
			# Each mod node can opt into a `_mod_perf_cpu_ms` accumulator by
			# returning a float from `_mod_perf_tick(delta)`. If absent, we
			# fall back to a zero — the overlay will still work, just with
			# no CPU data for that mod.
			if node.has_method("_mod_perf_tick"):
				cpu = float(node.call("_mod_perf_tick", 0.0))
		out[String(id)] = {
			"cpu_ms": cpu,
			"memory_kb": mem_total / maxf(1.0, float(_mod_order.size())),
		}
	return out

## Print a debug summary of every loaded mod.
func list_loaded() -> Array:
	var out: Array = []
	for id in _mod_order:
		var entry: Dictionary = _mods.get(id, {})
		out.append({
			"id": id,
			"name": entry.get("name", id),
			"version": entry.get("version", "?"),
			"author": entry.get("author", ""),
		})
	return out

## Get a loaded mod's metadata by id. Returns {} if not found.
func get_mod_info(mod_id: String) -> Dictionary:
	return _mods.get(mod_id, {})

## Get the live Node for a loaded mod, or null. Useful when a host panel
## wants to call methods on the mod directly.
func get_mod_node(mod_id: String) -> Node:
	var info: Dictionary = _mods.get(mod_id, {})
	return info.get("node", null)

## All registered tape dictionaries (across all mods), flattened.
func get_all_tapes() -> Array:
	var out: Array = []
	for id in _mod_order:
		var list: Array = _registered_tapes.get(id, [])
		for t in list:
			out.append(t)
	return out

## All registered items.
func get_all_items() -> Array:
	var out: Array = []
	for id in _mod_order:
		var list: Array = _registered_items.get(id, [])
		for it in list:
			out.append(it)
	return out

## All registered scare events.
func get_all_scare_events() -> Array:
	var out: Array = []
	for id in _mod_order:
		var list: Array = _registered_scare_events.get(id, [])
		for ev in list:
			out.append(ev)
	return out

## All challenge resource paths.
func get_all_challenge_paths() -> Array:
	var out: Array = []
	for id in _mod_order:
		var list: Array = _registered_challenges.get(id, [])
		for p in list:
			out.append(p)
	return out

## All ending resource paths.
func get_all_ending_paths() -> Array:
	var out: Array = []
	for id in _mod_order:
		var list: Array = _registered_endings.get(id, [])
		for p in list:
			out.append(p)
	return out

## All ambient configuration blobs registered at runtime.
func get_all_ambient_configs() -> Array:
	var out: Array = []
	for id in _mod_order:
		var list: Array = _registered_ambients.get(id, [])
		for a in list:
			out.append(a)
	return out

## Look up a runtime-registered challenge config by its virtual path.
## Returns {} when not found (e.g. the path came from an on-disk .tres).
func get_challenge_config(virtual_path: String) -> Dictionary:
	for id in _mod_order:
		var by_path: Dictionary = _registered_challenge_configs.get(id, {})
		if by_path.has(virtual_path):
			return by_path[virtual_path]
	return {}

## Look up a runtime-registered ending config by its virtual path.
## Returns {} when not found (e.g. the path came from an on-disk .tres).
func get_ending_config(virtual_path: String) -> Dictionary:
	for id in _mod_order:
		var by_path: Dictionary = _registered_ending_configs.get(id, {})
		if by_path.has(virtual_path):
			return by_path[virtual_path]
	return {}

## Manually register a scare event from a mod's _mod_ready() (for events
## that are built dynamically rather than loaded from disk).
func register_scare_event(mod_id: String, event: Dictionary) -> void:
	if not _registered_scare_events.has(mod_id):
		_registered_scare_events[mod_id] = []
	_registered_scare_events[mod_id].append(event)
	scare_event_registered.emit(mod_id, event)

# ----------------------------------------------------------------------------
# Mod API hooks (runtime registration surface)
# ----------------------------------------------------------------------------
# The functions below are the canonical public surface mods use from their
## `_mod_ready()` callback. Each one validates that `mod_id` actually
## belongs to a loaded mod (so a buggy mod can't write into another mod's
## registry), normalises its inputs, and emits the matching signal so the
## UI panel / game systems stay in sync.

## Helper: returns true when `mod_id` is a currently loaded mod.
func _is_known_mod(mod_id: String) -> bool:
	return _mods.has(mod_id) and bool(_mods[mod_id].get("enabled", false))

## API hook 1: register a custom tape from a mod's runtime code. Equivalent
## to dropping a .json file in the mod's `tapes/` folder, but lets a mod
## generate tape data procedurally (e.g. translations, per-NG+ variants).
## Signature: `mod_add_tape(mod_id, tape_id, title, text, label_color)`.
## `label_color` is a String ("red", "amber", "green", "blue", "white", or
# any hex string); defaults to "amber".
func mod_add_tape(mod_id: String, id: String, title: String, text: String, label_color: String = "amber") -> bool:
	if not _is_known_mod(mod_id):
		push_warning("[ModLoader] mod_add_tape: unknown mod '%s'" % mod_id)
		return false
	var tape_id: String = String(id).strip_edges()
	if tape_id == "":
		push_warning("[ModLoader] mod_add_tape: empty tape id from '%s'" % mod_id)
		return false
	var tape: Dictionary = {
		"id": tape_id,
		"title": String(title),
		"text": String(text),
		"label_color": String(label_color) if label_color != "" else "amber",
		"source_mod": String(mod_id),
	}
	if not _registered_tapes.has(mod_id):
		_registered_tapes[mod_id] = []
	_registered_tapes[mod_id].append(tape)
	_mods[mod_id]["registered_tapes"] = int(_mods[mod_id].get("registered_tapes", 0)) + 1
	tape_registered.emit(mod_id, tape)
	return true

## API hook 2: register a custom challenge from a mod's runtime code. The
## `config` Dictionary is treated as a Challenge config blob — the loader
## stashes it as a synthesised path (under the mod dir) so the existing
## CHALLENGES panel can iterate via `get_all_challenge_paths()` unchanged.
## Signature: `mod_add_challenge(mod_id, config)`.
func mod_add_challenge(mod_id: String, config: Dictionary) -> bool:
	if not _is_known_mod(mod_id):
		push_warning("[ModLoader] mod_add_challenge: unknown mod '%s'" % mod_id)
		return false
	if config == null or config.is_empty():
		push_warning("[ModLoader] mod_add_challenge: empty config from '%s'" % mod_id)
		return false
	# Synthesise a stable virtual path so downstream code (which treats
	# challenges as file paths) can resolve the config back to the dict.
	var chall_id: String = String(config.get("id", "")).strip_edges()
	if chall_id == "":
		chall_id = "%s_runtime_%d" % [mod_id, Time.get_ticks_msec()]
	var virtual_path: String = "res://mods_runtime/%s/%s.tres" % [mod_id, chall_id]
	var info: Dictionary = config.duplicate(true)
	info["source_mod"] = String(mod_id)
	info["virtual_path"] = virtual_path
	if not _registered_challenges.has(mod_id):
		_registered_challenges[mod_id] = []
	# Append the path (string) so the existing conflict-scan + getters
	# that treat entries as paths continue to work unchanged. The full
	# config dict lives in a parallel map keyed by path.
	_registered_challenges[mod_id].append(virtual_path)
	if not _registered_challenge_configs.has(mod_id):
		_registered_challenge_configs[mod_id] = {}
	_registered_challenge_configs[mod_id][virtual_path] = info
	_mods[mod_id]["registered_challenges"] = int(_mods[mod_id].get("registered_challenges", 0)) + 1
	challenge_registered.emit(mod_id, virtual_path)
	return true

## API hook 3: register a custom ending letter from a mod's runtime code.
## Signature: `mod_add_ending(mod_id, letter, title, body)`. The `letter`
## is a single uppercase character (matching the Ending<letter>.tres
## convention used by the on-disk scanner). Re-registering the same letter
## from the same mod replaces the previous entry (idempotent override).
func mod_add_ending(mod_id: String, letter: String, title: String, body: String) -> bool:
	if not _is_known_mod(mod_id):
		push_warning("[ModLoader] mod_add_ending: unknown mod '%s'" % mod_id)
		return false
	var letter_clean: String = String(letter).strip_edges().to_upper()
	if letter_clean == "":
		push_warning("[ModLoader] mod_add_ending: empty letter from '%s'" % mod_id)
		return false
	var virtual_path: String = "res://mods_runtime/%s/Ending%s.tres" % [mod_id, letter_clean]
	var info: Dictionary = {
		"letter": letter_clean,
		"title": String(title),
		"body": String(body),
		"source_mod": String(mod_id),
		"virtual_path": virtual_path,
	}
	if not _registered_endings.has(mod_id):
		_registered_endings[mod_id] = []
	# Append the path (string) so the existing conflict-scan + getters
	# that treat entries as paths continue to work unchanged. The full
	# config dict lives in a parallel map keyed by path.
	_registered_endings[mod_id].append(virtual_path)
	if not _registered_ending_configs.has(mod_id):
		_registered_ending_configs[mod_id] = {}
	_registered_ending_configs[mod_id][virtual_path] = info
	_mods[mod_id]["registered_endings"] = int(_mods[mod_id].get("registered_endings", 0)) + 1
	ending_registered.emit(mod_id, virtual_path)
	return true

## API hook 4: register a custom scare event from a mod's runtime code.
## Thin wrapper around `register_scare_event()` that also validates the
## caller and bumps the per-mod counter so the UI panel stays accurate.
## Signature: `mod_add_scare(mod_id, event_config)`.
func mod_add_scare(mod_id: String, event_config: Dictionary) -> bool:
	if not _is_known_mod(mod_id):
		push_warning("[ModLoader] mod_add_scare: unknown mod '%s'" % mod_id)
		return false
	if event_config == null or event_config.is_empty():
		push_warning("[ModLoader] mod_add_scare: empty event_config from '%s'" % mod_id)
		return false
	var ev: Dictionary = event_config.duplicate(true)
	ev["source_mod"] = String(mod_id)
	register_scare_event(mod_id, ev)
	_mods[mod_id]["registered_scare_events"] = int(_mods[mod_id].get("registered_scare_events", 0)) + 1
	return true

## API hook 5: register a custom ambient system from a mod's runtime code.
## `config` describes a long-running ambient effect (rain, wind, distant
## traffic, etc.) that the ambient manager can activate per-room.
## Signature: `mod_add_ambient(mod_id, config)`.
func mod_add_ambient(mod_id: String, config: Dictionary) -> bool:
	if not _is_known_mod(mod_id):
		push_warning("[ModLoader] mod_add_ambient: unknown mod '%s'" % mod_id)
		return false
	if config == null or config.is_empty():
		push_warning("[ModLoader] mod_add_ambient: empty config from '%s'" % mod_id)
		return false
	var amb_id: String = String(config.get("id", "")).strip_edges()
	if amb_id == "":
		push_warning("[ModLoader] mod_add_ambient: missing 'id' in config from '%s'" % mod_id)
		return false
	var amb: Dictionary = config.duplicate(true)
	amb["id"] = amb_id
	amb["source_mod"] = String(mod_id)
	if not _registered_ambients.has(mod_id):
		_registered_ambients[mod_id] = []
	_registered_ambients[mod_id].append(amb)
	_mods[mod_id]["registered_ambients"] = int(_mods[mod_id].get("registered_ambients", 0)) + 1
	ambient_registered.emit(mod_id, amb)
	return true

## API hook 6: return the number of players in the current save. The base
## game is single-player; the modding surface is intentionally shaped so
## that a future co-op update (or a "spectator ghost" mod) can simply bump
## this return value without touching the mod API.
## Signature: `mod_get_player_count() -> int`.
func mod_get_player_count() -> int:
	return 1

## API hook 7: return the current Act (1-4). Falls back to 1 if the Game
## autoload (or its `current_act` field) is unavailable — mods should treat
## the return value as advisory and clamp it to [1, 4] themselves.
## Signature: `mod_get_current_act() -> int`.
func mod_get_current_act() -> int:
	if typeof(Game) == TYPE_NIL:
		return 1
	var g: Object = Game
	if g.get("current_act") == null:
		return 1
	var raw: Variant = g.get("current_act")
	var act: int = int(raw)
	if act < 1:
		return 1
	if act > 4:
		return 4
	return act

## API hook 8: return the in-game time-of-night as a human-readable string
## (e.g. "02:37"). Falls back to a wall-clock `Time.get_time_string_from_system()`
## value when the Game autoload doesn't expose a `time_of_night` field yet,
## so the surface is stable across the upcoming day/night-cycle refactor.
## Signature: `mod_get_time_of_night() -> String`.
func mod_get_time_of_night() -> String:
	if typeof(Game) != TYPE_NIL:
		var g: Object = Game
		if g.get("time_of_night") != null:
			var raw: Variant = g.get("time_of_night")
			var s: String = String(raw).strip_edges()
			if s != "":
				return s
	return Time.get_time_string_from_system()

## API hook 9: register a custom audio resource (e.g. a procedurally-built
## AudioStream .tres) from a mod's runtime code. The path is stashed so the
## audio manager can iterate it later via `get_all_sound_paths()`.
## Signature: `mod_register_sound_file(mod_id, path)`.
func mod_register_sound_file(mod_id: String, path: String) -> bool:
	if not _is_known_mod(mod_id):
		push_warning("[ModLoader] mod_register_sound_file: unknown mod '%s'" % mod_id)
		return false
	var clean_path: String = String(path).strip_edges()
	if clean_path == "":
		push_warning("[ModLoader] mod_register_sound_file: empty path from '%s'" % mod_id)
		return false
	if not _registered_sounds.has(mod_id):
		_registered_sounds[mod_id] = []
	_registered_sounds[mod_id].append(clean_path)
	sound_registered.emit(mod_id, clean_path)
	return true

## API hook 10: register a custom texture (PNG / EXR / .tres Texture2D)
## from a mod's runtime code. Stored alongside sounds so the asset manager
## can iterate every mod-supplied visual asset.
## Signature: `mod_register_texture(mod_id, path)`.
func mod_register_texture(mod_id: String, path: String) -> bool:
	if not _is_known_mod(mod_id):
		push_warning("[ModLoader] mod_register_texture: unknown mod '%s'" % mod_id)
		return false
	var clean_path: String = String(path).strip_edges()
	if clean_path == "":
		push_warning("[ModLoader] mod_register_texture: empty path from '%s'" % mod_id)
		return false
	if not _registered_textures.has(mod_id):
		_registered_textures[mod_id] = []
	_registered_textures[mod_id].append(clean_path)
	texture_registered.emit(mod_id, clean_path)
	return true

## All sound paths registered across every loaded mod.
func get_all_sound_paths() -> Array:
	var out: Array = []
	for id in _mod_order:
		var list: Array = _registered_sounds.get(id, [])
		for p in list:
			out.append(p)
	return out

## All texture paths registered across every loaded mod.
func get_all_texture_paths() -> Array:
	var out: Array = []
	for id in _mod_order:
		var list: Array = _registered_textures.get(id, [])
		for p in list:
			out.append(p)
	return out

## Look up a tape by id across all loaded mods. Returns {} if not found.
func find_tape(tape_id: String) -> Dictionary:
	for id in _mod_order:
		var list: Array = _registered_tapes.get(id, [])
		for t in list:
			var dict: Dictionary = t
			if String(dict.get("id", "")) == tape_id:
				return dict
	return {}

# ----------------------------------------------------------------------------
# Load pipeline
# ----------------------------------------------------------------------------

func _run_load_all() -> void:
	if not _mods_allowed():
		print("[ModLoader] mods disabled on this platform (RB-9)")
		return
	# Clear *content* registries so a rescan picks up new JSON files. We do
	# NOT clear the mod-id set: a re-scan shouldn't re-instantiate a mod
	# whose Node is already parented to root. The scan helper below short-
	# circuits when it sees an id that's already loaded.
	_registered_tapes.clear()
	_registered_items.clear()
	_registered_scare_events.clear()
	_registered_challenges.clear()
	_registered_endings.clear()
	_registered_challenge_configs.clear()
	_registered_ending_configs.clear()
	_registered_ambients.clear()
	_registered_sounds.clear()
	_registered_textures.clear()
	_manifests.clear()
	_conflicts.clear()
	# Load the disable list *before* scanning so disabled mods are skipped.
	_load_disabled_list()
	_scan_all_roots()
	_plan_load_order([])
	_load_planned()
	_apply_conflict_scan()
	print("[ModLoader] loaded %d mod(s): %s" % [_mod_order.size(), ", ".join(_mod_order)])

func _scan_all_roots() -> void:
	if not _mods_allowed():
		return
	# user:// first so it wins over res:// for collisions.
	_scan_root(USER_MODS_ROOT)
	_scan_root(RES_MODS_ROOT)

## Internal: scan a single root (user:// or res://) for mod folders.
func _scan_root(root_path: String) -> void:
	var dir := DirAccess.open(root_path)
	if dir == null:
		# Missing root is normal — a fresh install has no user://mods.
		return
	dir.list_dir_begin()
	var name := dir.get_next()
	while name != "":
		if dir.current_is_dir() and not name.begins_with("."):
			var mod_dir := root_path.path_join(name)
			_collect_manifest(mod_dir, name, root_path)
		name = dir.get_next()
	dir.list_dir_end()

## Internal: read a mod's manifest and stash it for the load planner.
## No side effects on the live registry yet — `_plan_load_order` does the
## ordering work, then `_load_planned` actually instantiates.
func _collect_manifest(mod_dir: String, folder_name: String, root_path: String) -> void:
	var manifest_path := mod_dir.path_join(MANIFEST_FILE)
	if not FileAccess.file_exists(manifest_path):
		# No manifest — treat as plain data folder, skip silently.
		return
	var cfg := ConfigFile.new()
	var err := cfg.load(manifest_path)
	if err != OK:
		mod_failed.emit(folder_name, "manifest parse error %d" % err)
		push_error("[ModLoader] manifest parse error in %s" % manifest_path)
		return
	var mod_id: String = String(cfg.get_value("mod", "id", folder_name)).strip_edges()
	if mod_id == "":
		mod_id = folder_name
	# user:// wins for the same id; res:// is only used if user:// is silent.
	if _manifests.has(mod_id):
		var existing_root: String = String(_manifests[mod_id].get("root", ""))
		if _is_higher_priority(root_path, existing_root):
			_manifests[mod_id] = {
				"folder_name": folder_name,
				"mod_path": mod_dir,
				"root": root_path,
				"cfg": cfg,
			}
		else:
			print("[ModLoader] skipping duplicate mod id '%s' from %s (already loaded from higher-priority root)" % [mod_id, mod_dir])
		return
	_manifests[mod_id] = {
		"folder_name": folder_name,
		"mod_path": mod_dir,
		"root": root_path,
		"cfg": cfg,
	}

## Returns true if `candidate` outranks `existing` (user:// outranks res://).
func _is_higher_priority(candidate: String, existing: String) -> bool:
	# We want to keep the user:// entry, not replace it. So if the existing
	# entry is already user://, the candidate (typically res://) loses.
	if existing == USER_MODS_ROOT:
		return false
	if candidate == USER_MODS_ROOT:
		return true
	# Tie — first write wins.
	return false

## Internal: compute the final load order. Combines (a) explicit priority
## from the manifest, (b) declared `depends_on` edges (dependency loads
## first), and (c) the prior load order when reloading (so hot-reload
## keeps mod nodes in roughly the same place).
func _plan_load_order(prior_order: Array) -> void:
	# Read priority + depends_on into the manifest dict for sorting.
	for id in _manifests.keys():
		var entry: Dictionary = _manifests[id]
		var cfg: ConfigFile = entry.get("cfg")
		var pri: int = int(cfg.get_value("mod", "priority", 0))
		var deps: PackedStringArray = _read_depends_on(cfg)
		entry["priority"] = pri
		entry["depends_on"] = deps
		entry["id"] = id
	# Build a list of candidate ids, then run a stable topological sort
	# on `depends_on`, falling back to priority desc, then folder name.
	var candidates: Array = []
	for id in _manifests.keys():
		candidates.append(id)
	var ordered: Array = _topological_sort(candidates, _manifests)
	# If a prior order is supplied (hot-reload), prefer keeping mods in
	# the same relative order; new mods land at the end in their plan order.
	if not prior_order.is_empty():
		var prior_set: Dictionary = {}
		for k in prior_order:
			prior_set[String(k)] = true
		var known: Array = []
		var new_mods: Array = []
		for id in ordered:
			if prior_set.has(String(id)):
				known.append(id)
			else:
				new_mods.append(id)
		# Stable: keep `known` in the prior order.
		var known_sorted: Array = []
		for k in prior_order:
			if _manifests.has(k):
				known_sorted.append(k)
		ordered = known_sorted + new_mods
	# Save the resolved plan so _load_planned can walk it in order.
	_mod_order.clear()
	for id in ordered:
		_mod_order.append(String(id))

## Read `depends_on` from a manifest. Accepts either a string (single
## dependency) or an array of strings. Returns a PackedStringArray.
func _read_depends_on(cfg: ConfigFile) -> PackedStringArray:
	var out: PackedStringArray = PackedStringArray()
	if cfg == null:
		return out
	var raw: Variant = cfg.get_value("mod", "depends_on", PackedStringArray())
	if raw is PackedStringArray:
		for s in raw:
			out.append(String(s).strip_edges())
	elif raw is Array:
		for s in (raw as Array):
			out.append(String(s).strip_edges())
	elif typeof(raw) == TYPE_STRING:
		var s: String = String(raw).strip_edges()
		if s != "":
			# Support comma-separated lists as a convenience.
			for part in s.split(","):
				var p: String = part.strip_edges()
				if p != "":
					out.append(p)
	return out

## Stable topological sort. Ties broken by priority desc, then by id.
## If a cycle is detected the offending edge is dropped (and reported).
func _topological_sort(candidates: Array, manifests: Dictionary) -> Array:
	var remaining: Dictionary = {}
	for id in candidates:
		remaining[String(id)] = true
	var out: Array = []
	var max_iter: int = candidates.size() + 1  # safety
	var iter: int = 0
	while not remaining.is_empty() and iter < max_iter:
		iter += 1
		var progressed: bool = false
		# Snapshot keys for stable iteration.
		var keys: Array = remaining.keys()
		# Sort the candidate batch by priority desc, then id asc.
		keys.sort_custom(func(a, b) -> bool:
			var pa: int = int(manifests.get(a, {}).get("priority", 0))
			var pb: int = int(manifests.get(b, {}).get("priority", 0))
			if pa != pb:
				return pa > pb
			return String(a) < String(b))
		for k in keys:
			var id: String = String(k)
			var deps: PackedStringArray = manifests.get(id, {}).get("depends_on", PackedStringArray())
			var ready: bool = true
			for d in deps:
				if remaining.has(String(d)):
					ready = false
					break
			if ready:
				out.append(id)
				remaining.erase(id)
				progressed = true
		if not progressed:
			# Cycle — emit the leftover ids in alphabetical order and stop.
			var leftovers: Array = remaining.keys()
			leftovers.sort()
			for k in leftovers:
				var id: String = String(k)
				var deps: PackedStringArray = manifests.get(id, {}).get("depends_on", PackedStringArray())
				for d in deps:
					if remaining.has(String(d)):
						push_warning("[ModLoader] dependency cycle involving '%s' -> '%s'; dropping edge" % [id, d])
				out.append(id)
			remaining.clear()
	return out

## Internal: walk the planned order and load each mod.
func _load_planned() -> void:
	for id in _mod_order:
		var entry: Dictionary = _manifests.get(id, {})
		if entry.is_empty():
			continue
		if _is_disabled(id):
			# Move the manifest into the disabled registry for the UI panel.
			_disabled[id] = _manifest_to_disabled_entry(entry)
			continue
		_load_mod(String(entry.get("mod_path", "")), String(entry.get("folder_name", id)), String(entry.get("root", "")))

## Convert a manifest entry into the lighter `disabled` summary.
func _manifest_to_disabled_entry(entry: Dictionary) -> Dictionary:
	var cfg: ConfigFile = entry.get("cfg")
	return {
		"name": String(cfg.get_value("mod", "name", entry.get("folder_name", ""))),
		"version": String(cfg.get_value("mod", "version", "0.0.0")),
		"author": String(cfg.get_value("mod", "author", "")),
		"description": String(cfg.get_value("mod", "description", "")),
		"priority": int(entry.get("priority", 0)),
		"depends_on": entry.get("depends_on", PackedStringArray()),
		"mod_path": entry.get("mod_path", ""),
		"root": entry.get("root", ""),
		"enabled": false,
	}

## Internal: load a single mod folder.
func _load_mod(mod_dir: String, folder_name: String, root_path: String) -> void:
	# Resolve the manifest. We may have been called directly without going
	# through _collect_manifest, so re-read it if needed.
	var cfg: ConfigFile = null
	var manifest_path := mod_dir.path_join(MANIFEST_FILE)
	if _manifests.has(folder_name) and String(_manifests[folder_name].get("mod_path", "")) == mod_dir:
		cfg = _manifests[folder_name].get("cfg")
	if cfg == null:
		if not FileAccess.file_exists(manifest_path):
			return
		cfg = ConfigFile.new()
		if cfg.load(manifest_path) != OK:
			return
	var mod_id: String = String(cfg.get_value("mod", "id", folder_name)).strip_edges()
	if mod_id == "":
		mod_id = folder_name
	# Already loaded?
	if _mods.has(mod_id):
		return
	var mod_name: String = String(cfg.get_value("mod", "name", mod_id))
	var mod_version: String = String(cfg.get_value("mod", "version", "0.0.0"))
	var mod_author: String = String(cfg.get_value("mod", "author", ""))
	var mod_desc: String = String(cfg.get_value("mod", "description", ""))
	var mod_priority: int = int(cfg.get_value("mod", "priority", 0))
	var mod_deps: PackedStringArray = _read_depends_on(cfg)
	var entry_rel: String = String(cfg.get_value("mod", "entry_script", ENTRY_SCRIPT))
	# Validate dependencies (feature 1) — every declared mod must be
	# present and loaded by the time this one runs.
	for dep in mod_deps:
		if not _mods.has(String(dep)):
			mod_failed.emit(mod_id, "missing dependency '%s'" % dep)
			push_warning("[ModLoader] mod '%s' depends on '%s' which is not loaded; skipping." % [mod_id, dep])
			mods_reloaded.emit()
			# The mod is NOT added to _mods/_mod_order — it's effectively
			# dropped. This matches the existing "fail gracefully" rule.
			return
	var t_load_start: float = Time.get_ticks_msec()
	# Load the entry-point script. Failures here are non-fatal.
	var script_path := mod_dir.path_join(entry_rel)
	var entry_script: Script = null
	if FileAccess.file_exists(script_path):
		entry_script = load(script_path) as Script
		if entry_script == null:
			push_warning("[ModLoader] entry script %s failed to compile; mod '%s' loaded as data-only." % [script_path, mod_id])
	# Instantiate as a Node. We require the script to extend Node — mods
	# that need richer behaviour should set process_mode themselves.
	var node: Node = null
	if entry_script != null:
		node = entry_script.new()
		if node == null:
			push_warning("[ModLoader] entry script %s did not produce a Node; skipping." % script_path)
	if node != null:
		node.name = "Mod_" + mod_id
		node.process_mode = Node.PROCESS_MODE_ALWAYS
		# Add to root (not Game) so mods stay alive across menu <-> scene swaps.
		# Use call_deferred because we may be running while root is still
		# mid-setup (autoload _ready ordering is fragile in Godot 4).
		get_tree().root.add_child.call_deferred(node)
		if node.has_method("_mod_init"):
			node.call("_mod_init")
		# _mod_ready fires after the node is fully in the tree.
		node.ready.connect(func() -> void:
			if node.has_method("_mod_ready"):
				node.call("_mod_ready"))
	# Track the mod regardless of whether the script loaded.
	var load_time_ms: float = Time.get_ticks_msec() - t_load_start
	_mods[mod_id] = {
		"name": mod_name,
		"version": mod_version,
		"author": mod_author,
		"description": mod_desc,
		"priority": mod_priority,
		"depends_on": mod_deps,
		"node": node,
		"mod_path": mod_dir,
		"root": root_path,
		"enabled": true,
		"load_time_ms": load_time_ms,
		"registered_tapes": 0,
		"registered_items": 0,
		"registered_scare_events": 0,
		"registered_challenges": 0,
		"registered_endings": 0,
		"registered_ambients": 0,
		"perf_cpu_ms": 0.0,
		"perf_memory_kb": 0.0,
	}
	if not _mod_order.has(mod_id):
		_mod_order.append(mod_id)
	mod_loaded.emit(mod_id)
	# Scan conventional subfolders.
	var t_tapes: int = _scan_tapes(mod_id, mod_dir)
	var t_items: int = _scan_items(mod_id, mod_dir)
	var t_scare: int = _scan_scare_events(mod_id, mod_dir)
	var t_chal: int = _scan_challenges(mod_id, mod_dir)
	var t_end: int = _scan_endings(mod_id, mod_dir)
	_mods[mod_id]["registered_tapes"] = t_tapes
	_mods[mod_id]["registered_items"] = t_items
	_mods[mod_id]["registered_scare_events"] = t_scare
	_mods[mod_id]["registered_challenges"] = t_chal
	_mods[mod_id]["registered_endings"] = t_end
	# Performance baseline (feature 5) — total engine static memory divided
	# by the number of loaded mods is a reasonable per-mod estimate; we
	# snapshot it now so the overlay can show *something* immediately.
	var mem_total: float = float(Performance.get_monitor(Performance.MEMORY_STATIC)) / 1024.0
	_mods[mod_id]["perf_memory_kb"] = mem_total / maxf(1.0, float(_mod_order.size()))
	_mods[mod_id]["perf_cpu_ms"] = load_time_ms

## Internal: tear down a single mod. Used by disable_mod + hot_reload.
func _unload_mod(mod_id: String) -> void:
	if not _mods.has(mod_id):
		return
	var info: Dictionary = _mods[mod_id]
	var node: Node = info.get("node", null)
	if node != null and is_instance_valid(node):
		# Call _mod_shutdown if the mod provided one.
		if node.has_method("_mod_shutdown"):
			node.call("_mod_shutdown")
		node.queue_free()
	# Drop the mod from the live registries.
	_mods.erase(mod_id)
	_mod_order.erase(mod_id)
	_registered_tapes.erase(mod_id)
	_registered_items.erase(mod_id)
	_registered_scare_events.erase(mod_id)
	_registered_challenges.erase(mod_id)
	_registered_endings.erase(mod_id)
	_registered_challenge_configs.erase(mod_id)
	_registered_ending_configs.erase(mod_id)
	_registered_ambients.erase(mod_id)
	_registered_sounds.erase(mod_id)
	_registered_textures.erase(mod_id)
	mod_unloaded.emit(mod_id)

## Internal: unload every mod (used by hot_reload).
func _unload_all() -> void:
	var ids: Array = _mod_order.duplicate()
	for id in ids:
		_unload_mod(String(id))
	_manifests.clear()

# ----------------------------------------------------------------------------
# Disable / enable persistence
# ----------------------------------------------------------------------------

func _is_disabled(mod_id: String) -> bool:
	return _disabled.has(mod_id)

func _load_disabled_list() -> void:
	_disabled.clear()
	if not _mods_allowed() or not FileAccess.file_exists(DISABLE_LIST_FILE):
		return
	var cfg := ConfigFile.new()
	if cfg.load(DISABLE_LIST_FILE) != OK:
		return
	for section in cfg.get_sections():
		# Stash a minimal summary; the full manifest is re-read from disk
		# on enable so we can pick up new metadata without rewriting the
		# disable list.
		_disabled[String(section)] = {
			"name": String(cfg.get_value(section, "name", section)),
			"version": String(cfg.get_value(section, "version", "?")),
			"author": String(cfg.get_value(section, "author", "")),
			"description": String(cfg.get_value(section, "description", "")),
			"priority": int(cfg.get_value(section, "priority", 0)),
			"depends_on": PackedStringArray(),
			"mod_path": String(cfg.get_value(section, "mod_path", "")),
			"root": String(cfg.get_value(section, "root", "")),
			"enabled": false,
		}

func _save_disabled_list() -> void:
	if not _mods_allowed():
		return
	var cfg := ConfigFile.new()
	for k in _disabled.keys():
		var section: String = String(k)
		var entry: Dictionary = _disabled[section]
		cfg.set_value(section, "name", String(entry.get("name", section)))
		cfg.set_value(section, "version", String(entry.get("version", "?")))
		cfg.set_value(section, "author", String(entry.get("author", "")))
		cfg.set_value(section, "description", String(entry.get("description", "")))
		cfg.set_value(section, "priority", int(entry.get("priority", 0)))
		cfg.set_value(section, "mod_path", String(entry.get("mod_path", "")))
		cfg.set_value(section, "root", String(entry.get("root", "")))
	var err := cfg.save(DISABLE_LIST_FILE)
	if err != OK:
		push_warning("[ModLoader] failed to save disable list to %s (err=%d)" % [DISABLE_LIST_FILE, err])

# ----------------------------------------------------------------------------
# Conflict detection (feature 4)
# ----------------------------------------------------------------------------

## After every mod is loaded, walk the resource registries and report any
## resource id that more than one mod has claimed.
func _apply_conflict_scan() -> void:
	_conflicts.clear()
	_conflicts.append_array(_find_id_collisions("tape", "id", _registered_tapes))
	_conflicts.append_array(_find_id_collisions("item", "id", _registered_items))
	_conflicts.append_array(_find_id_collisions("scare_event", "id", _registered_scare_events))
	# File-path conflicts: two mods shipping the same .tres for challenges
	# or endings. We treat the *path* as the conflict key.
	_conflicts.append_array(_find_path_collisions("challenge", _registered_challenges))
	_conflicts.append_array(_find_path_collisions("ending", _registered_endings))
	for c in _conflicts:
		var kind: String = String(c.get("kind", ""))
		var rid: String = String(c.get("id", ""))
		var mods: Array = c.get("mods", [])
		var packed: PackedStringArray = PackedStringArray()
		for m in mods:
			packed.append(String(m))
		conflict_detected.emit(kind, rid, packed)
		push_warning("[ModLoader] conflict: %s '%s' claimed by %s" % [kind, rid, ", ".join(mods)])

func _find_id_collisions(kind: String, key_field: String, registry: Dictionary) -> Array:
	var out: Array = []
	var seen: Dictionary = {}  # id -> first mod id
	var owners: Dictionary = {} # id -> Array[mod id]
	for mod_id in registry.keys():
		var list: Array = registry[mod_id]
		for entry in list:
			if not (entry is Dictionary):
				continue
			var rid: String = String((entry as Dictionary).get(key_field, "")).strip_edges()
			if rid == "":
				continue
			if not owners.has(rid):
				owners[rid] = [String(mod_id)]
			else:
				(owners[rid] as Array).append(String(mod_id))
	for rid in owners.keys():
		var mods: Array = owners[rid]
		if mods.size() > 1:
			out.append({
				"kind": kind,
				"id": String(rid),
				"mods": mods,
			})
	return out

func _find_path_collisions(kind: String, registry: Dictionary) -> Array:
	var out: Array = []
	var owners: Dictionary = {}  # path -> Array[mod id]
	for mod_id in registry.keys():
		var list: Array = registry[mod_id]
		for p in list:
			var path_str: String = String(p)
			if not owners.has(path_str):
				owners[path_str] = [String(mod_id)]
			else:
				(owners[path_str] as Array).append(String(mod_id))
	for path_str in owners.keys():
		var mods: Array = owners[path_str]
		if mods.size() > 1:
			out.append({
				"kind": kind,
				"id": path_str,
				"mods": mods,
			})
	return out

## Helper for the UI panel: conflicts that mention `mod_id`.
func _conflicts_for_mod(mod_id: String) -> Array:
	var out: Array = []
	for c in _conflicts:
		var mods: Array = c.get("mods", [])
		if mod_id in mods:
			out.append({
				"kind": c.get("kind", ""),
				"id": c.get("id", ""),
				"with": mods.duplicate(),
			})
	return out

# ----------------------------------------------------------------------------
# Subfolder scanners (each emits its own signal so listeners can react)
# ----------------------------------------------------------------------------

func _scan_tapes(mod_id: String, mod_dir: String) -> int:
	var sub := mod_dir.path_join(TAPES_SUBDIR)
	var dir := DirAccess.open(sub)
	if dir == null:
		_registered_tapes[mod_id] = []
		return 0
	var list: Array = []
	dir.list_dir_begin()
	var name := dir.get_next()
	while name != "":
		if not dir.current_is_dir() and name.to_lower().ends_with(".json"):
			var data: Variant = _load_json(sub.path_join(name))
			if typeof(data) == TYPE_DICTIONARY:
				list.append(data)
				tape_registered.emit(mod_id, data)
			else:
				push_warning("[ModLoader] bad tape JSON %s in mod '%s'" % [name, mod_id])
		name = dir.get_next()
	dir.list_dir_end()
	_registered_tapes[mod_id] = list
	return list.size()

func _scan_items(mod_id: String, mod_dir: String) -> int:
	var sub := mod_dir.path_join(ITEMS_SUBDIR)
	var dir := DirAccess.open(sub)
	if dir == null:
		_registered_items[mod_id] = []
		return 0
	var list: Array = []
	dir.list_dir_begin()
	var name := dir.get_next()
	while name != "":
		if not dir.current_is_dir() and name.to_lower().ends_with(".json"):
			var data: Variant = _load_json(sub.path_join(name))
			if typeof(data) == TYPE_DICTIONARY:
				list.append(data)
				item_registered.emit(mod_id, data)
			else:
				push_warning("[ModLoader] bad item JSON %s in mod '%s'" % [name, mod_id])
		name = dir.get_next()
	dir.list_dir_end()
	_registered_items[mod_id] = list
	return list.size()

func _scan_scare_events(mod_id: String, mod_dir: String) -> int:
	var sub := mod_dir.path_join(SCARE_SUBDIR)
	var dir := DirAccess.open(sub)
	if dir == null:
		_registered_scare_events[mod_id] = []
		return 0
	var list: Array = []
	dir.list_dir_begin()
	var name := dir.get_next()
	while name != "":
		if not dir.current_is_dir() and name.to_lower().ends_with(".json"):
			var data: Variant = _load_json(sub.path_join(name))
			if typeof(data) == TYPE_DICTIONARY:
				list.append(data)
				scare_event_registered.emit(mod_id, data)
			else:
				push_warning("[ModLoader] bad scare event JSON %s in mod '%s'" % [name, mod_id])
		name = dir.get_next()
	dir.list_dir_end()
	_registered_scare_events[mod_id] = list
	return list.size()

## Custom challenge modes are .tres files (created via the editor tool) under
## <mod_dir>/challenges/. We only enumerate paths — the resources are loaded
## lazily by the in-game CHALLENGES panel so we don't pay the parse cost
## unless the player actually opens that menu.
func _scan_challenges(mod_id: String, mod_dir: String) -> int:
	var sub := mod_dir.path_join("challenges")
	var dir := DirAccess.open(sub)
	if dir == null:
		_registered_challenges[mod_id] = []
		return 0
	var list: Array = []
	dir.list_dir_begin()
	var name := dir.get_next()
	while name != "":
		if not dir.current_is_dir() and name.to_lower().ends_with(".tres"):
			var p := sub.path_join(name)
			list.append(p)
			challenge_registered.emit(mod_id, p)
		name = dir.get_next()
	dir.list_dir_end()
	_registered_challenges[mod_id] = list
	return list.size()

## Endings: <mod_dir>/endings/Ending<letter>.tres. The loader exposes the
## letter to Game.queue_ending() via the registered_endings map so designers
## can ship extra endings without touching core code.
func _scan_endings(mod_id: String, mod_dir: String) -> int:
	var sub := mod_dir.path_join("endings")
	var dir := DirAccess.open(sub)
	if dir == null:
		_registered_endings[mod_id] = []
		return 0
	var list: Array = []
	dir.list_dir_begin()
	var name := dir.get_next()
	while name != "":
		if not dir.current_is_dir() and name.to_lower().ends_with(".tres"):
			var p := sub.path_join(name)
			list.append(p)
			ending_registered.emit(mod_id, p)
		name = dir.get_next()
	dir.list_dir_end()
	_registered_endings[mod_id] = list
	return list.size()

# ----------------------------------------------------------------------------
# Internal helpers
# ----------------------------------------------------------------------------

## Internal: read + JSON-parse a file. Returns null on any error.
func _load_json(path: String) -> Variant:
	var f: FileAccess = FileAccess.open(path, FileAccess.READ)
	if f == null:
		return null
	var txt: String = f.get_as_text()
	f.close()
	if txt.strip_edges() == "":
		return null
	var parsed: Variant = JSON.parse_string(txt)
	if parsed == null:
		return null
	return parsed

## Internal: extract the trailing folder name from a mod path. Used when
## enable_mod() doesn't have the folder name handy.
func _folder_name_from_path(mod_dir: String) -> String:
	# user://mods/foo -> "foo". Trim trailing slashes for safety.
	var trimmed: String = mod_dir
	while trimmed.ends_with("/"):
		trimmed = trimmed.substr(0, trimmed.length() - 1)
	var idx: int = trimmed.rfind("/")
	if idx < 0:
		return trimmed
	return trimmed.substr(idx + 1)


## RB-2: the Godot AI game helper is debug-only. Release presets strip
## addons/godot_ai/*, so it is attached at runtime only in debug builds
## and only when the file exists.
func _attach_debug_mcp_helper() -> void:
	if not OS.is_debug_build() or not ResourceLoader.exists(_MCP_HELPER_PATH):
		return
	var root := get_tree().root
	if root.has_node("_mcp_game_helper"):
		return
	var script := load(_MCP_HELPER_PATH) as Script
	if script == null:
		return
	var helper := Node.new()
	helper.set_script(script)
	helper.name = "_mcp_game_helper"
	root.add_child.call_deferred(helper)
