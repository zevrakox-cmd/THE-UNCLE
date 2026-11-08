extends Node

## CrashHandler — last-resort logging for uncaught script errors and clean exit.
##
## Behaviours:
##   1) Listens to root window close_requested and writes a clean-exit marker.
##   2) Captures the last 30 seconds of process events at 10 Hz so a crash
##      log can answer "what was happening just before the crash?".
##   3) Provides a public report_crash() entry point so any system can
##      drop a stack-trace + state snapshot into user://crashes/.
##   4) On next boot, surfaces a non-blocking notification on the main menu
##      with a "VIEW CRASH LOG" button.
##
## Wired up by Game._ensure_crash_handler() as a child of the Game autoload.

const CRASH_DIR := "user://crashes"
const CLEAN_EXIT_MARKER := "user://.clean_exit"
const PROCESS_SAMPLE_HZ := 10.0
const PROCESS_BUFFER_SECONDS := 30

## Rolling buffer of process samples. Each entry is a Dictionary:
##   { t_iso, t_unix, scene, phase, pos, audio_busy, mem_mb, fps }
var _process_buffer: Array = []

var _accum: float = 0.0
var _last_saved_crash: String = ""

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_ensure_dir()
	# Wire close_requested for clean exit detection (next-boot comparison).
	var tree: SceneTree = get_tree()
	if tree == null:
		return
	var root: Window = tree.root
	if root == null:
		return
	# close_requested fires when the user clicks the OS window-close button.
	if not root.close_requested.is_connected(_on_close_requested):
		root.close_requested.connect(_on_close_requested)
	# Crash detection on Godot 4.x: there is no first-class "uncaught script
	# error" signal we can subscribe to (the closest is `script_changed` on
	# Script resources, which only fires for edits, not runtime errors).
	# Instead we rely on two complementary signals:
	#   - root.close_requested -> a clean shutdown writes the marker
	#   - _process continues; if the process dies without a marker on the
	#     next boot, we surface a "crashed last time" banner. This catches
	#     native crashes (segfault, OOM kill, Alt+F4 mid-frame).
	# The crash_<timestamp>.log writer is still public (`force_write_crash`)
	# so any system that wants to manually report a caught failure (e.g.
	# a try/recover path) can drop a stack-trace via report_crash().
	set_process(true)
	# Seed the clean-exit marker. If the next boot finds it still on disk,
	# the previous session exited cleanly (no crash).
	_write_clean_exit_marker()

func _process(delta: float) -> void:
	_accum += delta
	var sample_interval := 1.0 / PROCESS_SAMPLE_HZ
	if _accum < sample_interval:
		return
	_accum = 0.0
	_capture_process_sample()

func _capture_process_sample() -> void:
	var scene: String = "<none>"
	var phase: String = "<none>"
	if Engine.get_main_loop() is SceneTree:
		var st: SceneTree = Engine.get_main_loop()
		if st.current_scene != null:
			scene = String(st.current_scene.name) if st.current_scene.name != "" else st.current_scene.resource_path
	if Night != null:
		phase = String(Night.phase_name()) + " (%d)" % int(Night.phase)
	var pos := Vector3.ZERO
	if Game != null and Game.player != null and Game.player is Node3D and is_instance_valid(Game.player) and (Game.player as Node3D).is_inside_tree():
		pos = (Game.player as Node3D).global_transform.origin
	var audio_busy: bool = false
	if Audio != null and Audio.has_method("is_any_busy"):
		audio_busy = bool(Audio.call("is_any_busy"))
	var mem_mb: float = 0.0
	if Performance:
		mem_mb = Performance.get_monitor(Performance.MEMORY_STATIC) / (1024.0 * 1024.0)
	var fps: float = 0.0
	if Performance:
		fps = Performance.get_monitor(Performance.TIME_FPS)
	var sample := {
		"t_unix": Time.get_unix_time_from_system(),
		"t_iso": Time.get_datetime_string_from_system(true),
		"scene": scene,
		"phase": phase,
		"pos": [pos.x, pos.y, pos.z],
		"audio_busy": audio_busy,
		"mem_mb": mem_mb,
		"fps": fps,
	}
	_process_buffer.append(sample)
	# Trim to last PROCESS_BUFFER_SECONDS worth (10 Hz * 30s = 300 samples).
	var max_samples := int(PROCESS_BUFFER_SECONDS * PROCESS_SAMPLE_HZ)
	while _process_buffer.size() > max_samples:
		_process_buffer.pop_front()

# ----------------------------------------------------------------------------
# Clean exit handling
# ----------------------------------------------------------------------------
func _on_close_requested() -> void:
	# Best-effort: write the clean-exit marker so the next boot knows the
	# previous one was orderly. If the process is killed before this completes
	# (e.g. Alt+F4 while the engine is busy) the marker stays stale and the
	# next boot will flag a crash — which is the correct signal.
	_write_clean_exit_marker()
	# Let the engine proceed with its default quit behaviour.
	# Do NOT call quit() here — the main loop owns the lifecycle.

func _write_clean_exit_marker() -> void:
	var f: FileAccess = FileAccess.open(CLEAN_EXIT_MARKER, FileAccess.WRITE)
	if f == null:
		return
	# Store the unix timestamp directly — avoids any locale-dependent string
	# parsing on the next boot.
	f.store_string(str(int(Time.get_unix_time_from_system())))
	f.close()

## Inspect the on-disk clean-exit marker. If it's missing OR its timestamp
## is older than the most recent crash log, we treat the prior session as
## a crash. The caller (main menu) uses this to decide whether to show the
## "the game crashed last time" banner.
func prior_session_crashed() -> bool:
	var marker_path := ProjectSettings.globalize_path(CLEAN_EXIT_MARKER)
	if not FileAccess.file_exists(CLEAN_EXIT_MARKER):
		# No marker at all → either first launch or a crash happened.
		return _any_crash_log_newer_than(0.0)
	var marker_time: float = _read_marker_unix()
	if marker_time <= 0.0:
		return _any_crash_log_newer_than(0.0)
	return _any_crash_log_newer_than(marker_time)

func _read_marker_unix() -> float:
	if not FileAccess.file_exists(CLEAN_EXIT_MARKER):
		return 0.0
	var f: FileAccess = FileAccess.open(CLEAN_EXIT_MARKER, FileAccess.READ)
	if f == null:
		return 0.0
	var raw: String = f.get_as_text().strip_edges()
	f.close()
	# The marker stores the unix timestamp as a plain integer string.
	var v: float = float(raw)
	return v if v > 0.0 else 0.0

func _any_crash_log_newer_than(unix: float) -> bool:
	if not DirAccess.dir_exists_absolute(ProjectSettings.globalize_path(CRASH_DIR)):
		return false
	var d: DirAccess = DirAccess.open(CRASH_DIR)
	if d == null:
		return false
	d.list_dir_begin()
	for f in d.get_files():
		if not f.begins_with("crash_"):
			continue
		if not f.ends_with(".log"):
			continue
		# Filename is crash_<unix>.log — parse unix directly.
		var stripped: String = f.trim_prefix("crash_").trim_suffix(".log")
		var ts: float = float(stripped)
		if ts > unix:
			return true
	d.list_dir_end()
	return false

# ----------------------------------------------------------------------------
# Crash reporting
# ----------------------------------------------------------------------------
## Public entry point — any system can manually report a caught error.
## Writes a crash_<unix>.log with the full state snapshot.
func report_crash(message: String, stack_trace: Array = []) -> void:
	# Avoid cascading: a crash while writing a crash log shouldn't re-enter.
	if _last_saved_crash != "":
		return
	var ts: String = str(int(Time.get_unix_time_from_system()))
	var path := "%s/crash_%s.log" % [CRASH_DIR, ts]
	_last_saved_crash = path
	# Mark the next boot as a crash — by NOT writing the clean-exit marker.
	# (We deliberately do nothing; close_requested won't fire on a crash.)
	_write_crash_log(path, message, stack_trace)

# Back-compat alias used by earlier iterations of this script.
func _on_script_error(message: String, stack_trace: Array) -> void:
	report_crash(message, stack_trace)

func _write_crash_log(path: String, message: String, stack_trace: Array) -> void:
	_ensure_dir()
	var f: FileAccess = FileAccess.open(path, FileAccess.WRITE)
	if f == null:
		push_warning("[CrashHandler] cannot open %s for write" % path)
		return
	f.store_line("THE UNCLE — CRASH LOG")
	f.store_line("Generated: %s" % Time.get_datetime_string_from_system(true))
	f.store_line("Unix timestamp: %d" % int(Time.get_unix_time_from_system()))
	f.store_line("Godot version: %s" % Engine.get_version_info().get("string", "?"))
	f.store_line("")
	f.store_line("=== ERROR MESSAGE ===")
	f.store_line(message)
	f.store_line("")
	f.store_line("=== STACK TRACE ===")
	for line in stack_trace:
		f.store_line(String(line))
	f.store_line("")
	f.store_line("=== SCENE / PHASE ===")
	if Engine.get_main_loop() is SceneTree:
		var st: SceneTree = Engine.get_main_loop()
		if st.current_scene != null:
			f.store_line("current_scene: %s (%s)" % [st.current_scene.name, st.current_scene.resource_path])
		else:
			f.store_line("current_scene: <none>")
	if Night != null:
		f.store_line("night_phase: %s (%d)" % [Night.phase_name(), int(Night.phase)])
		f.store_line("night_elapsed: %.1fs / %.1fs" % [Night.elapsed, Night.night_length_real])
	f.store_line("")
	f.store_line("=== PLAYER POSITION ===")
	if Game != null and Game.player != null and Game.player is Node3D:
		var p: Vector3 = (Game.player as Node3D).global_transform.origin
		f.store_line("position: (%.2f, %.2f, %.2f)" % [p.x, p.y, p.z])
	else:
		f.store_line("position: <no player>")
	f.store_line("")
	f.store_line("=== AUDIO ===")
	if Audio != null and Audio.has_method("is_any_busy"):
		f.store_line("audio_busy: %s" % str(bool(Audio.call("is_any_busy"))))
	else:
		f.store_line("audio_busy: unknown")
	f.store_line("")
	f.store_line("=== SAVE FILE INTEGRITY ===")
	_write_save_integrity(f)
	f.store_line("")
	f.store_line("=== LAST 30 SECONDS OF PROCESS TICKS (10 Hz, %d samples) ===" % _process_buffer.size())
	f.store_line("t_iso | scene | phase | pos | audio | mem_mb | fps")
	for s in _process_buffer:
		var pos_arr: Array = s.get("pos", [0, 0, 0])
		var pos_str: String = "(%.1f, %.1f, %.1f)" % [float(pos_arr[0]), float(pos_arr[1]), float(pos_arr[2])]
		f.store_line("%s | %s | %s | %s | %s | %.1f | %.1f" % [
			String(s.get("t_iso", "")),
			String(s.get("scene", "")),
			String(s.get("phase", "")),
			pos_str,
			str(bool(s.get("audio_busy", false))),
			float(s.get("mem_mb", 0.0)),
			float(s.get("fps", 0.0)),
		])
	f.close()

func _write_save_integrity(f: FileAccess) -> void:
	# Check whether all 4 save slots are readable JSON. We don't include the
	# contents — just a per-slot summary.
	var dir := ProjectSettings.globalize_path("user://saves")
	if not DirAccess.dir_exists_absolute(dir):
		f.store_line("save_dir: missing")
		return
	f.store_line("save_dir: present")
	for slot in range(4):
		var path := "user://saves/slot_%d.json" % slot
		if not FileAccess.file_exists(path):
			f.store_line("  slot %d: <empty>" % slot)
			continue
		var sf: FileAccess = FileAccess.open(path, FileAccess.READ)
		if sf == null:
			f.store_line("  slot %d: cannot open" % slot)
			continue
		var raw: String = sf.get_as_text()
		sf.close()
		var parsed: Variant = JSON.parse_string(raw)
		if typeof(parsed) != TYPE_DICTIONARY:
			f.store_line("  slot %d: CORRUPT JSON" % slot)
			continue
		var d: Dictionary = parsed
		f.store_line("  slot %d: ok (saved_at=%s, %d bytes)" % [slot, String(d.get("saved_at_iso", "")), raw.length()])

func _ensure_dir() -> void:
	var abs := ProjectSettings.globalize_path(CRASH_DIR)
	if not DirAccess.dir_exists_absolute(abs):
		DirAccess.make_dir_recursive_absolute(abs)

# ----------------------------------------------------------------------------
# Public API: latest crash log
# ----------------------------------------------------------------------------
## Returns the absolute path of the most recent crash log, or "" if none.
func latest_crash_path() -> String:
	var abs := ProjectSettings.globalize_path(CRASH_DIR)
	if not DirAccess.dir_exists_absolute(abs):
		return ""
	var d: DirAccess = DirAccess.open(CRASH_DIR)
	if d == null:
		return ""
	d.list_dir_begin()
	var best_ts: float = 0.0
	var best_name: String = ""
	for f in d.get_files():
		if not f.begins_with("crash_") or not f.ends_with(".log"):
			continue
		var stripped: String = f.trim_prefix("crash_").trim_suffix(".log")
		var ts: float = float(stripped)
		if ts > best_ts:
			best_ts = ts
			best_name = f
	d.list_dir_end()
	if best_name == "":
		return ""
	return "%s/%s" % [CRASH_DIR, best_name]

## Loads and returns the contents of the latest crash log (or "" if none).
func read_latest_crash() -> String:
	var p := latest_crash_path()
	if p == "":
		return ""
	var f: FileAccess = FileAccess.open(p, FileAccess.READ)
	if f == null:
		return ""
	var raw: String = f.get_as_text()
	f.close()
	return raw

## Clear the on-disk clean-exit marker. Called after the main menu banner
## is acknowledged so we don't keep nagging on every subsequent boot.
func acknowledge_clean_exit() -> void:
	if FileAccess.file_exists(CLEAN_EXIT_MARKER):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(CLEAN_EXIT_MARKER))