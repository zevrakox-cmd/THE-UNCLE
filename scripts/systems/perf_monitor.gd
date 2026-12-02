extends CanvasLayer
## Performance monitor / debug overlay.
##
## Two responsibilities:
## 1) On-screen F1 overlay: live FPS, frame time, draw calls, primitives,
##    object count, physics time, memory.
## 2) Every SAMPLE_INTERVAL_FRAMES frames, append a one-line rolling summary
##    to stdout AND user://perf.log so we can profile a release build.
##    Targets Snapdragon 7-series (Adreno 640 / Mali-G57) at 60fps / 16.6ms.
##    Anything > 16.6ms is logged RED; 14.0-16.6ms is YELLOW.

const UPDATE_INTERVAL: float = 0.25  ## Overlay refresh (4x per second).
const SAMPLE_INTERVAL_FRAMES: int = 60  ## One summary per second @ 60fps.
const LOG_PATH: String = "user://perf.log"
const SPIKE_LOG_PATH: String = "user://perf_spikes.log"

# --- Spike detection (post-launch performance telemetry) ---------------------
## A frame is "spiky" when its process time exceeds SPIKE_THRESHOLD_MS.
## We require SPIKE_CONSECUTIVE_REQUIRED consecutive spiky frames before
## logging, so a single hitch (load, OS pop-up) doesn't get flagged.
const SPIKE_THRESHOLD_MS: float = 33.0     # 2x the 60fps budget
const SPIKE_CONSECUTIVE_REQUIRED: int = 3
const SPIKE_BUFFER_SECONDS: int = 10
const SPIKE_BUFFER_HZ: float = 10.0
const SPIKE_BUFFER_MAX: int = int(SPIKE_BUFFER_SECONDS * SPIKE_BUFFER_HZ)

# --- Light census (gl_compatibility forward-render cost is per visible light) --
## There is no Performance monitor for visible lights, so we measure it directly:
## a light counts when its volume contains the viewpoint. This is the number that
## drives fragment cost on a phone, not the number of lights in the scene tree.
## The tree walk is cached because it is O(nodes); the per-frame cost is only the
## O(cached lights) distance test.
const LIGHT_CACHE_INTERVAL: float = 5.0      # max tree-walk rate; spikes refresh on demand
const LIGHT_BUDGETS: Array = [2, 3, 4, 4]    # mirrors light_budget.gd BUDGETS, by graphics tier (Low..Ultra)
const DRAW_RED_FROM: int = 300               # P2-13: Mali-G52 / Adreno 610 class; draw calls are RED only from here
const GS_PATH: String = "res://scripts/systems/graphics_settings.gd"
var _light_cache: Array = []                 # Array of Light3D (untyped, matches _spike_buffer)
var _light_cache_age: float = 999.0
var _light_cache_scene_id: int = -1
var _sum_lights_active: int = 0
var _sum_lights_total: int = 0
var _lights_now: Dictionary = {}             # latest census, read by the overlay + spike line

var _label: Label

var _visible: bool = false
var _touches := {}   # finger index -> down, for the three-finger overlay toggle on phones
var _accum: float = 0.0
var _frames: int = 0
var _fps: float = 0.0
var _frame_time_ms: float = 0.0

# Periodic-log accumulators (averaged over SAMPLE_INTERVAL_FRAMES frames).
var _frame_counter: int = 0
var _sum_frame_time_ms: float = 0.0
var _sum_draw_calls: int = 0
var _sum_vertices: int = 0
var _sum_memory_mb: float = 0.0
var _sum_physics_ms: float = 0.0
var _max_frame_time_ms: float = 0.0
var _min_fps: float = INF
var _last_frame_usec: int = 0
var _wall_frame_ms: float = 0.0

# --- Rolling 10Hz frame-time buffer (for the post-launch perf report) -------
var _spike_buffer: Array = []                  # Array of { t_unix, frame_ms }
var _spike_buffer_accum: float = 0.0
var _spike_streak: int = 0                     # consecutive spiky frames
var _last_logged_streak_at: float = 0.0        # throttle to avoid duplicates

func _get_game() -> Node:
	if Engine.has_singleton("Game"):
		return Engine.get_singleton("Game")
	if Engine.get_main_loop() is SceneTree and (Engine.get_main_loop() as SceneTree).root != null:
		return (Engine.get_main_loop() as SceneTree).root.get_node_or_null("Game")
	return null

func _get_night() -> Node:
	if Engine.has_singleton("Night"):
		return Engine.get_singleton("Night")
	if Engine.get_main_loop() is SceneTree and (Engine.get_main_loop() as SceneTree).root != null:
		return (Engine.get_main_loop() as SceneTree).root.get_node_or_null("Night")
	return null

# ----------------------------------------------------------------------------
# Developer debug tools (DEBUG TOOL LEAD).
# 1) Debug console (~ tilde) — type commands like "teleport dining",
#    "give all_items", "end ending_a".
# 2) Noclip mode (F11) — toggle walk-through-walls on the player.
# 3) Speed control (+/-) — change Engine.time_scale (slowmo / fast-fwd).
# 4) Frame step (F12 to pause, arrow keys to step one frame).
# 5) Visual debug (F10) — show physics colliders, AI nav paths, audio emitters.
# ----------------------------------------------------------------------------
const TIME_SCALE_STEP: float = 0.25       ## Step size for +/- speed keys.
const TIME_SCALE_MIN: float = 0.1
const TIME_SCALE_MAX: float = 4.0
const TIME_SCALE_DEFAULT: float = 1.0
const FRAME_STEP_DELTA: float = 1.0 / 60.0  ## Wallclock delta used for one frame step.

# Console state.
var _console_open: bool = false
var _console_input: LineEdit
var _console_history: PackedStringArray = PackedStringArray()
var _console_history_idx: int = -1
var _console_output: Label

# Noclip state — remember original layer/mask to restore on toggle off.
var _noclip_on: bool = false
var _noclip_player: CharacterBody3D = null
var _noclip_orig_layer: int = 0
var _noclip_orig_mask: int = 0

# Frame-step state. F12 freezes Engine.time_scale, arrows issue one process tick.
var _frame_step_paused: bool = false

# Visual debug state. F10 toggles DebugDraw/collision overlays.
var _visual_debug_on: bool = false

func _ready() -> void:
	# The diagnostic's tree census and synchronous log writes are opt-in
	# for release builds. Retain profiling via -- perf-review when needed.
	if not OS.is_debug_build() and not "perf-review" in OS.get_cmdline_user_args():
		set_process(false)
		set_process_input(false)
		return
	if DisplayServer.get_name() != "headless":
		RenderingServer.viewport_set_measure_render_time(get_viewport().get_viewport_rid(), true)
	# Build the readout label in code so this autoload is self-contained.
	_label = Label.new()
	_label.name = "Readout"
	_label.add_theme_color_override("font_color", Color(0.95, 0.95, 0.95, 1.0))
	_label.add_theme_color_override("font_outline_color", Color(0, 0, 0, 1.0))
	_label.add_theme_constant_override("outline_size", 4)
	_label.position = Vector2(8, 4)
	_label.text = "perf: F1 to toggle | F10 vis | F11 noclip | F12 pause | ~ console"
	add_child(_label)

	_console_input = LineEdit.new()
	_console_input.name = "ConsoleInput"
	_console_input.placeholder_text = "type a debug command then Enter"
	_console_input.visible = false
	_console_input.set_anchors_preset(Control.PRESET_TOP_LEFT)
	_console_input.position = Vector2(8, 660)
	_console_input.size = Vector2(1264, 28)
	_console_input.add_theme_color_override("font_color", Color(0.95, 0.95, 0.95, 1.0))
	_console_input.add_theme_color_override("caret_color", Color(1, 1, 1, 1))
	_console_input.add_theme_stylebox_override("normal", _make_console_stylebox())
	_console_input.text_submitted.connect(_on_console_submit)
	add_child(_console_input)

	_console_output = Label.new()
	_console_output.name = "ConsoleOutput"
	_console_output.visible = false
	_console_output.position = Vector2(8, 540)
	_console_output.size = Vector2(1264, 110)
	_console_output.add_theme_color_override("font_color", Color(0.85, 1.0, 0.85, 1.0))
	_console_output.add_theme_color_override("font_outline_color", Color(0, 0, 0, 1.0))
	_console_output.add_theme_constant_override("outline_size", 4)
	_console_output.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	add_child(_console_output)

	# Hidden by default. F1 toggles.
	visible = _visible
	set_process_input(true)
	set_process(true)
	set_process_unhandled_input(true)
	print("[PerfMonitor] Online — sampling every %d frames." % SAMPLE_INTERVAL_FRAMES)

func _input(event: InputEvent) -> void:
	if not OS.is_debug_build():
		return # no noclip, time scale, console or frame-step cheats in release
	# Phone test builds: a three-finger tap toggles the FPS overlay (there is no F1 on a phone).
	if event is InputEventScreenTouch:
		var t := event as InputEventScreenTouch
		if t.pressed:
			_touches[t.index] = true
			if _touches.size() == 3:
				_toggle()
		else:
			_touches.erase(t.index)
		return
	if event is InputEventKey and event.pressed and not event.echo:
		var key_event: InputEventKey = event
		match key_event.keycode:
			KEY_F1:
				_toggle()
			KEY_F10:
				_toggle_visual_debug()
			KEY_F11:
				_toggle_noclip()
			KEY_F12:
				_toggle_frame_step_pause()
			KEY_QUOTELEFT:  # tilde / backtick
				_toggle_console()
			KEY_EQUAL, KEY_PLUS, KEY_KP_ADD:
				_adjust_time_scale(TIME_SCALE_STEP)
			KEY_MINUS, KEY_KP_SUBTRACT:
				_adjust_time_scale(-TIME_SCALE_STEP)

func _unhandled_input(event: InputEvent) -> void:
	# Arrow-key frame-stepping. We grab the arrow events here so the player
	# doesn't consume them while frame-stepping is active.
	if not _frame_step_paused:
		return
	if event is InputEventKey and event.pressed and not event.echo:
		var k: InputEventKey = event
		if k.keycode == KEY_RIGHT or k.keycode == KEY_DOWN:
			_step_one_frame()
			get_viewport().set_input_as_handled()
		elif k.keycode == KEY_LEFT or k.keycode == KEY_UP:
			_step_one_frame()
			get_viewport().set_input_as_handled()

func _toggle() -> void:
	_visible = not _visible
	visible = _visible
	if _visible and _label != null:
		_label.text = "perf: ..."

func _process(delta: float) -> void:
	var now := Time.get_ticks_usec()
	_wall_frame_ms = float(now - _last_frame_usec) / 1000.0 if _last_frame_usec > 0 else delta * 1000.0
	_last_frame_usec = now
	# Live overlay values.
	_frames += 1
	_accum += delta

	# Periodic summary values.
	_sample_frame(delta)

	# Spike detection runs every frame (cheap: O(1)).
	_sample_frame_for_spike(delta)

	if _accum >= UPDATE_INTERVAL:
		_fps = float(_frames) / _accum
		_frame_time_ms = (_accum / float(_frames)) * 1000.0
		_accum = 0.0
		_frames = 0
		if _visible and _label != null:
			_label.text = _build_text()

func _sample_frame(delta: float) -> void:
	# Snapshot Performance counters this frame.
	# TIME_PROCESS can lag up to a second; repeated samples of it are not
	# consecutive rendered frames and must not be converted into rolling FPS.
	var frame_time: float = _wall_frame_ms
	var physics_time: float = Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS) * 1000.0
	var draw_calls: int = int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME))
	var vertices: int = int(Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME))
	var mem_static: float = Performance.get_monitor(Performance.MEMORY_STATIC) / (1024.0 * 1024.0)

	_lights_now = _census_lights(delta)

	_frame_counter += 1
	_sum_frame_time_ms += frame_time
	_sum_draw_calls += draw_calls
	_sum_vertices += vertices
	_sum_memory_mb += mem_static
	_sum_physics_ms += physics_time
	_sum_lights_active += int(_lights_now.get("active", 0))
	_sum_lights_total += int(_lights_now.get("total", 0))

	if frame_time > _max_frame_time_ms:
		_max_frame_time_ms = frame_time
	var fps: float = 1000.0 / maxf(frame_time, 0.001)
	if fps < _min_fps:
		_min_fps = fps

	if _frame_counter >= SAMPLE_INTERVAL_FRAMES:
		_emit_summary()
		_reset_counters()

func _reset_counters() -> void:
	_frame_counter = 0
	_sum_frame_time_ms = 0.0
	_sum_draw_calls = 0
	_sum_vertices = 0
	_sum_memory_mb = 0.0
	_sum_physics_ms = 0.0
	_sum_lights_active = 0
	_sum_lights_total = 0
	_max_frame_time_ms = 0.0
	_min_fps = INF

## P2-13: the light budget of the current graphics tier (matches light_budget.gd), not a flat 4.
func _light_budget() -> int:
	var gs := load(GS_PATH) as GDScript
	var tier: int = clampi(int(gs.call("current_tier")) if gs != null else 2, 0, 3)
	return int(LIGHT_BUDGETS[tier])


## P2-13: frame budget from the fps cap in use (0 = uncapped, judged against 60 fps).
func _frame_budget_ms() -> float:
	var gs := load(GS_PATH) as GDScript
	var cap: int = int(gs.call("fps_cap")) if gs != null else 0
	return 1000.0 / float(cap if cap > 0 else 60)


func _emit_summary() -> void:
	var n: float = float(SAMPLE_INTERVAL_FRAMES)
	var avg_frame_ms: float = _sum_frame_time_ms / n
	var avg_fps: float = 1000.0 / maxf(avg_frame_ms, 0.001)
	var avg_draw_calls: int = _sum_draw_calls / int(n)
	var avg_vertices: int = _sum_vertices / int(n)
	var avg_mem_mb: float = _sum_memory_mb / n
	var avg_physics_ms: float = _sum_physics_ms / n
	var avg_lights: float = float(_sum_lights_active) / n
	var avg_lights_total: float = float(_sum_lights_total) / n

	# P2-13: the frame budget follows the fps cap (a 30 fps phone is 33.3 ms, not 16.6 ms, so it was always RED)
	var budget_ms: float = _frame_budget_ms()
	var tag: String = "OK"
	if avg_frame_ms > budget_ms:
		tag = "RED"  # over budget
	elif avg_frame_ms > budget_ms * 0.85:
		tag = "YEL"  # borderline (15% headroom)

	var draw_tag: String = "OK" if avg_draw_calls < DRAW_RED_FROM else "RED"

	var line: String = "[Perf %s] fps=%.1f frame=%.2fms(max=%.2fms min_fps=%.1f) draw=%d(%s) verts=%d vram=%.1fMB phys=%.2fms lights=%.1f/%.1f(%s)" % [
		tag,
		avg_fps, avg_frame_ms, _max_frame_time_ms, _min_fps,
		avg_draw_calls, draw_tag, avg_vertices, avg_mem_mb,
		avg_physics_ms,
		avg_lights, avg_lights_total,
		"OK" if avg_lights <= float(_light_budget()) else "RED",
	]
	print(line)
	if DisplayServer.get_name() != "headless":
		var viewport := get_viewport().get_viewport_rid()
		print("[RenderCost] CPU=%.2fms GPU=%.2fms setup=%.2fms" % [RenderingServer.viewport_get_measured_render_time_cpu(viewport), RenderingServer.viewport_get_measured_render_time_gpu(viewport), RenderingServer.get_frame_setup_time_cpu()])
	_append_log(line)

## One handle for the whole run (opening, seeking and closing a 30 MB log every second made Windows re-scan the file:
## a 110-140 ms hitch each time, 17 Nov). Started fresh above 4 MB; flushed, never closed, between lines.
var _log_file: FileAccess = null

func _append_log(line: String) -> void:
	# user:// may not be writable in headless / exported; fail silent.
	if _log_file == null:
		var big := FileAccess.file_exists(LOG_PATH) and FileAccess.get_size(LOG_PATH) > 4 * 1024 * 1024
		_log_file = FileAccess.open(LOG_PATH, FileAccess.WRITE if big else FileAccess.READ_WRITE)
		if _log_file == null:
			_log_file = FileAccess.open(LOG_PATH, FileAccess.WRITE)
		if _log_file == null:
			return
		_log_file.seek_end()
	_log_file.store_line(line)

# ----------------------------------------------------------------------------
# Spike detection (post-launch performance telemetry)
# ----------------------------------------------------------------------------
## Captures a frame-time sample at ~10Hz into a rolling buffer and counts
## consecutive frames that exceed SPIKE_THRESHOLD_MS. When the streak hits
## SPIKE_CONSECUTIVE_REQUIRED, we log a spike event with context (scene,
## phase, what's running) to user://perf_spikes.log.
func _sample_frame_for_spike(delta: float) -> void:
	var frame_ms: float = _wall_frame_ms
	# Buffer accumulator — only enqueue at ~10Hz so the file stays compact.
	_spike_buffer_accum += delta
	var sample_interval := 1.0 / SPIKE_BUFFER_HZ
	if _spike_buffer_accum >= sample_interval:
		_spike_buffer_accum = 0.0
		_spike_buffer.append({
			"t_unix": Time.get_unix_time_from_system(),
			"frame_ms": frame_ms,
		})
		while _spike_buffer.size() > SPIKE_BUFFER_MAX:
			_spike_buffer.pop_front()
	# Streak counter — updates every frame.
	if frame_ms > SPIKE_THRESHOLD_MS:
		_spike_streak += 1
		if _spike_streak == SPIKE_CONSECUTIVE_REQUIRED:
			# Only log once per spike event (don't spam every additional
			# frame in the streak). Throttle re-arms after a cooldown.
			var now := Time.get_unix_time_from_system()
			if now - _last_logged_streak_at >= 5.0:
				_last_logged_streak_at = now
				_log_spike_event(frame_ms)
	else:
		_spike_streak = 0

func _log_spike_event(frame_ms: float) -> void:
	var scene: String = "<none>"
	if Engine.get_main_loop() is SceneTree:
		var st: SceneTree = Engine.get_main_loop()
		if st.current_scene != null:
			scene = String(st.current_scene.name) if st.current_scene.name != "" else st.current_scene.resource_path
	var phase: String = "<none>"
	var n_node: Node = _get_night()
	if n_node != null and n_node.has_method("phase_name"):
		phase = String(n_node.call("phase_name"))
	var pos := Vector3.ZERO
	var g_node: Node = _get_game()
	if g_node != null and "player" in g_node and is_instance_valid(g_node.player) and g_node.player is Node3D and g_node.player.is_inside_tree():
		pos = (g_node.player as Node3D).global_transform.origin
	# "What's running" — a small snapshot we can read off the main menu
	# to help a playtester describe what they were doing.
	var running := PackedStringArray()
	if g_node != null and "tapes_found" in g_node and g_node.tapes_found:
		running.append("tapes_found=%d" % g_node.tapes_found.size())
	if n_node != null and "running" in n_node and not n_node.running:
		running.append("night_paused")
	if g_node != null and "_is_paused" in g_node and g_node._is_paused:
		running.append("paused")
	# Force a fresh census: a spike is exactly the moment we want this data, and
	# the 5s cache may be describing where the player was before the hitch.
	_light_cache_age = LIGHT_CACHE_INTERVAL
	var lights: Dictionary = _census_lights(0.0)
	var draws: int = int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME))
	var prims: int = int(Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME))
	var line := "[SPIKE] %s frame=%.1fms (>%dms x%d) scene=%s phase=%s pos=(%.1f,%.1f,%.1f) lights=%d/%d(o%d s%d d%d) draw=%d prims=%d ctx=%s" % [
		Time.get_datetime_string_from_system(true),
		frame_ms,
		int(SPIKE_THRESHOLD_MS),
		_SPIKE_CONSECUTIVE_REQUIRED_HELPER(),
		scene,
		phase,
		pos.x, pos.y, pos.z,
		int(lights.get("active", 0)), int(lights.get("total", 0)),
		int(lights.get("omni", 0)), int(lights.get("spot", 0)), int(lights.get("dir", 0)),
		draws, prims,
		",".join(running),
	]
	print(line)
	# Persist to the spike log (append-only; one line per spike event).
	var f: FileAccess = FileAccess.open(SPIKE_LOG_PATH, FileAccess.READ_WRITE)
	if f == null:
		f = FileAccess.open(SPIKE_LOG_PATH, FileAccess.WRITE)
	else:
		f.seek_end()
	if f != null:
		f.store_line(line)
		f.close()

# ----------------------------------------------------------------------------
# Light census — the answer to "how many lights is this frame actually paying for"
# ----------------------------------------------------------------------------
## There is no Performance monitor for visible lights, so measure it directly.
## A light counts as "active" when its volume contains the viewpoint, which is
## what drives per-fragment cost under gl_compatibility's forward model — the
## number of lights in the scene tree is not the cost.
## KNOWN UNDERCOUNT: a light whose sphere crosses the frustum but misses the eye
## still costs fragments and is not counted here, so treat active as a lower
## bound. Also, in a SubViewport scene (the main menu diorama) this measures
## against the window camera, not the viewport's own camera.
## The scene-tree walk is the expensive (O nodes) part, so the candidate list is
## cached; only the O(lights) distance test runs per frame.
## The light list is kept by the tree's own add / remove signals: one walk at start, never again. The old timed walk
## of the whole tree (5000+ nodes in GDScript) was itself the 110-140 ms hitch every few seconds in debug runs, and a
## spike forced another walk (17 Nov spike hunt: without this monitor, 0 spikes and a 15 ms worst frame).
var _light_tracking := false

func _census_lights(_delta: float) -> Dictionary:
	if not _light_tracking:
		_light_tracking = true
		_refresh_light_cache()
		get_tree().node_added.connect(func(n: Node) -> void:
			if n is Light3D:
				_light_cache.append(n))
		get_tree().node_removed.connect(func(n: Node) -> void:
			if n is Light3D:
				_light_cache.erase(n))
	return _measure_lights(_viewpoint_origin())


func _refresh_light_cache() -> void:
	_light_cache.clear()
	var st: SceneTree = get_tree()
	if st == null:
		return
	_collect_lights(st.root)


func _collect_lights(node: Node) -> void:
	for c in node.get_children():
		if c is Light3D:
			_light_cache.append(c)
		_collect_lights(c)


## First-person: the camera is the reference point, not the player body.
func _viewpoint_origin() -> Vector3:
	var vp: Viewport = get_viewport()
	if vp != null:
		var cam: Camera3D = vp.get_camera_3d()
		if cam != null and is_instance_valid(cam) and cam.is_inside_tree():
			return cam.global_transform.origin
	var g_node: Node = _get_game()
	if g_node != null and "player" in g_node and g_node.player != null and g_node.player is Node3D and is_instance_valid(g_node.player) and (g_node.player as Node3D).is_inside_tree():
		return (g_node.player as Node3D).global_transform.origin
	return Vector3.ZERO


func _measure_lights(origin: Vector3) -> Dictionary:
	var active: int = 0
	var omni: int = 0
	var spot: int = 0
	var dir: int = 0
	for entry in _light_cache:
		if not is_instance_valid(entry):
			continue
		var light: Light3D = entry as Light3D
		if light == null or not light.is_inside_tree() or not light.visible:
			continue
		var node3d: Node3D = light as Node3D
		# Ranges are local units, so a scaled parent scales the volume too.
		var light_scale: float = maxf(node3d.global_transform.basis.get_scale().x, 0.001)
		if light is DirectionalLight3D:
			dir += 1
			active += 1
			continue
		var to_viewer: Vector3 = origin - node3d.global_transform.origin
		var dist: float = to_viewer.length()
		if light is OmniLight3D:
			if dist <= (light as OmniLight3D).omni_range * light_scale:
				omni += 1
				active += 1
		elif light is SpotLight3D:
			var sl: SpotLight3D = light as SpotLight3D
			if dist <= sl.spot_range * light_scale:
				# Godot's spot cone opens along the node's -Z axis.
				var fwd: Vector3 = -node3d.global_transform.basis.z
				if fwd.normalized().dot(to_viewer.normalized()) >= cos(sl.spot_angle):
					spot += 1
					active += 1
	return {
		"active": active,
		"total": _light_cache.size(),
		"omni": omni,
		"spot": spot,
		"dir": dir,
	}


func _SPIKE_CONSECUTIVE_REQUIRED_HELPER() -> int:
	return SPIKE_CONSECUTIVE_REQUIRED

# ----------------------------------------------------------------------------
# Public API for the main menu Performance Report panel
# ----------------------------------------------------------------------------
## Returns the number of spike events recorded across *all* sessions. The
## main menu uses this to decide whether to surface the panel.
func spike_count() -> int:
	return _count_lines(SPIKE_LOG_PATH)

## Wipes the spike log — called after the player dismisses the panel so
## the count doesn't keep nagging them on every boot.
func clear_spike_log() -> void:
	if FileAccess.file_exists(SPIKE_LOG_PATH):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(SPIKE_LOG_PATH))

## Returns the most recent N spike log lines (for an inline preview).
func recent_spikes(max_lines: int = 8) -> PackedStringArray:
	var out := PackedStringArray()
	if not FileAccess.file_exists(SPIKE_LOG_PATH):
		return out
	var f: FileAccess = FileAccess.open(SPIKE_LOG_PATH, FileAccess.READ)
	if f == null:
		return out
	var all := PackedStringArray()
	while not f.eof_reached():
		var line := f.get_line()
		if line != "":
			all.append(line)
	f.close()
	# Tail only.
	var start: int = max(0, all.size() - max_lines)
	for i in range(start, all.size()):
		out.append(all[i])
	return out

func _count_lines(path: String) -> int:
	if not FileAccess.file_exists(path):
		return 0
	var f: FileAccess = FileAccess.open(path, FileAccess.READ)
	if f == null:
		return 0
	var n: int = 0
	while not f.eof_reached():
		var line := f.get_line()
		if line != "":
			n += 1
	f.close()
	return n

func _build_text() -> String:
	var draw_calls: int = int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME))
	var primitives: int = int(Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME))
	var objects: int = int(Performance.get_monitor(Performance.OBJECT_COUNT))
	var nodes: int = int(Performance.get_monitor(Performance.OBJECT_NODE_COUNT))
	var physics_time: float = Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS)
	var mem_static: float = Performance.get_monitor(Performance.MEMORY_STATIC)
	var line1: String = "FPS: %.1f   frame: %.2f ms" % [_fps, _frame_time_ms]
	var l_active: int = int(_lights_now.get("active", 0))
	var l_total: int = int(_lights_now.get("total", 0))
	var light_note: String = "  lights: %d/%d%s" % [
		l_active, l_total,
		"  [OVER BUDGET]" if l_active > _light_budget() else "",
	]
	var line2: String = "draws: %d   prims: %d   objs: %d   nodes: %d%s" % [
		draw_calls, primitives, objects, nodes, light_note
	]
	var line3: String = "phys: %.2f ms   static: %.1f MiB" % [
		physics_time, mem_static / (1024.0 * 1024.0)
	]
	var line4: String = "time_scale=%.2f noclip=%s vis_dbg=%s frame_step=%s" % [
		Engine.time_scale,
		"ON" if _noclip_on else "off",
		"ON" if _visual_debug_on else "off",
		"ON" if _frame_step_paused else "off",
	]
	return "%s\n%s\n%s\n%s" % [line1, line2, line3, line4]

# ----------------------------------------------------------------------------
# Debug tool: console (~ tilde)
# ----------------------------------------------------------------------------
func _make_console_stylebox() -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0, 0, 0, 0.75)
	sb.border_color = Color(0.4, 1.0, 0.4, 0.6)
	sb.border_width_left = 1
	sb.border_width_top = 1
	sb.border_width_right = 1
	sb.border_width_bottom = 1
	return sb

func _toggle_console() -> void:
	_console_open = not _console_open
	_console_input.visible = _console_open
	_console_output.visible = _console_open
	if _console_open:
		_console_input.grab_focus()
		_console_output.text = "console ready. try: help, teleport dining, give all_items, end ending_a, noclip, time_scale 2.0"
	else:
		_console_input.release_focus()

func _on_console_submit(text: String) -> void:
	var cmd: String = text.strip_edges()
	_console_input.text = ""
	if cmd == "":
		return
	_console_history.append(cmd)
	_console_history_idx = _console_history.size()
	var result: String = _run_console_command(cmd)
	_console_output.text = "> " + cmd + "\n" + result
	print("[Console] > %s -> %s" % [cmd, result])

func _run_console_command(cmd: String) -> String:
	var parts := cmd.split(" ", false)
	if parts.is_empty():
		return "empty command"
	var head: String = parts[0].to_lower()
	match head:
		"help":
			return "commands: help | teleport <room> | give <id|all_items|all_tapes> | end <letter> | noclip | time_scale <v> | vis | pause | fps"
		"fps":
			return "FPS=%.1f frame=%.2fms objects=%d" % [
				_fps,
				_frame_time_ms,
				int(Performance.get_monitor(Performance.OBJECT_COUNT)),
			]
		"noclip":
			_toggle_noclip()
			return "noclip %s" % ("ON" if _noclip_on else "off")
		"vis":
			_toggle_visual_debug()
			return "visual debug %s" % ("ON" if _visual_debug_on else "off")
		"pause":
			_toggle_frame_step_pause()
			return "frame-step pause %s" % ("ON" if _frame_step_paused else "off")
		"time_scale", "speed":
			if parts.size() < 2:
				return "usage: time_scale <value 0.1-4.0>"
			var v: float = float(parts[1])
			_set_time_scale(clampf(v, TIME_SCALE_MIN, TIME_SCALE_MAX))
			return "time_scale=%.2f" % Engine.time_scale
		"teleport", "tp":
			if parts.size() < 2:
				return "usage: teleport <room>"
			return _cmd_teleport_room(parts[1].to_lower())
		"give":
			if parts.size() < 2:
				return "usage: give <id|all_items|all_tapes>"
			return _cmd_give(parts[1].to_lower())
		"end", "ending":
			if parts.size() < 2:
				return "usage: end <a|b|c|d|e|f|g>"
			return _cmd_end(parts[1].to_lower())
		_:
			return "unknown command: '%s'. type 'help'." % head

func _cmd_teleport_room(room: String) -> String:
	var g_node: Node = _get_game()
	if g_node == null or not ("player" in g_node) or g_node.player == null:
		return "no Game.player"
	var player: Node3D = g_node.player
	if not player is Node3D:
		return "player is not a Node3D"
	var dest: Vector3 = _room_marker_position(room)
	if dest == Vector3.INF:
		return "unknown room '%s'. try: dining, kitchen, living, bathroom, bedroom, grandma, entry, attic" % room
	player.global_position = dest
	return "teleported to %s at (%.1f, %.1f, %.1f)" % [room, dest.x, dest.y, dest.z]

func _room_marker_position(room: String) -> Vector3:
	# Map room names to coordinates in the procedural house layout. The
	# HouseBuilder lays rooms on a ROOM (4m) grid with the entry at origin.
	const ROOM := 4.0
	match room:
		"entry", "foyer":
			return Vector3(ROOM * 0.5, 0.0, ROOM * 1.0)
		"dining":
			return Vector3(ROOM * 2.0, 0.0, ROOM * 0.5)
		"kitchen":
			return Vector3(ROOM * 4.0, 0.0, ROOM * 0.5)
		"living":
			return Vector3(ROOM * 4.0, 0.0, ROOM * 1.5)
		"bathroom":
			return Vector3(ROOM * 0.5, 0.0, ROOM * 0.5)
		"bedroom", "your_bedroom":
			return Vector3(ROOM * 1.0, 3.2, ROOM * 1.5)
		"grandma":
			return Vector3(ROOM * 3.0, 3.2, ROOM * 1.5)
		"guest_room":
			return Vector3(ROOM * 5.0, 3.2, ROOM * 1.5)
		"attic":
			return Vector3(ROOM * 3.0, 6.0, ROOM * 1.5)
		"basement":
			return Vector3(ROOM * 4.0, -3.2, ROOM * 1.5)
		"porch", "back_porch":
			return Vector3(ROOM * 5.0, 0.0, ROOM * 2.5)
	return Vector3.INF

func _cmd_give(target: String) -> String:
	var g_node: Node = _get_game()
	if g_node == null:
		return "no Game autoload"
	match target:
		"all_items":
			# Walk the current scene and trigger every pickup_item / tape_pickup
			# interact() so the player gets the full inventory in one go.
			var picked := _collect_all_pickups()
			return "picked up %d items/tapes" % picked
		"all_tapes":
			var tape_ids := PackedStringArray([
				"dinner1998", "promise", "funeral", "dinner2023",
				"hospital", "watch1979", "for_aarav",
			])
			for tid in tape_ids:
				if g_node.has_method("add_tape"):
					g_node.call("add_tape", tid)
			return "added %d tapes" % tape_ids.size()
		_:
			if g_node.has_method("add_item"):
				g_node.call("add_item", target)
				return "added item '%s'" % target
			return "no add_item on Game"

func _collect_all_pickups() -> int:
	var root := get_tree().current_scene
	if root == null:
		return 0
	var count: int = 0
	var stack: Array = [root]
	while not stack.is_empty():
		var n: Node = stack.pop_back()
		if n == null:
			continue
		if n.has_method("interact") and (n.is_in_group("interactable_pickup") or n.name.find("Pickup") != -1 or n.name.find("Tape") != -1):
			n.call("interact")
			count += 1
		for child in n.get_children():
			stack.append(child)
	return count

func _cmd_end(letter: String) -> String:
	# EndingSequences is exposed via Game.get_ending_sequences() (added by
	# the game manager). Fall back to the autoload-style name if needed.
	var endings: Node = null
	var g_node: Node = _get_game()
	if g_node != null and g_node.has_method("get_ending_sequences"):
		endings = g_node.call("get_ending_sequences")
	if endings == null:
		# Try direct autoload / scene lookup.
		var root := get_tree().current_scene
		if root != null:
			endings = root.find_child("EndingSequences", true, false)
	if endings == null:
		return "ending system not found"
	var method_name := "play_ending_" + letter
	if not endings.has_method(method_name):
		return "unknown ending '%s'. try a..g" % letter
	endings.call(method_name)
	return "playing ending %s" % letter

# ----------------------------------------------------------------------------
# Debug tool: noclip (F11)
# ----------------------------------------------------------------------------
func _toggle_noclip() -> void:
	if _noclip_on:
		_set_noclip(false)
	else:
		_set_noclip(true)

func _set_noclip(on: bool) -> void:
	var g_node: Node = _get_game()
	var player: Node = g_node.player if (g_node != null and "player" in g_node) else null
	if player == null or not player is CharacterBody3D:
		print("[Noclip] no CharacterBody3D player")
		return
	_noclip_player = player
	if on:
		_noclip_orig_layer = _noclip_player.collision_layer
		_noclip_orig_mask = _noclip_player.collision_mask
		# Zeroing the layer+mask makes the player invisible to the physics
		# world: it won't be collided against and it won't generate
		# collisions itself (its move_and_slide calls return freely).
		_noclip_player.collision_layer = 0
		_noclip_player.collision_mask = 0
		_noclip_on = true
	else:
		_noclip_player.collision_layer = _noclip_orig_layer
		_noclip_player.collision_mask = _noclip_orig_mask
		_noclip_on = false
	print("[Noclip] %s" % ("ON" if _noclip_on else "off"))

# ----------------------------------------------------------------------------
# Debug tool: speed control (+ / -)
# ----------------------------------------------------------------------------
func _adjust_time_scale(delta_scale: float) -> void:
	# When frame-step pause is on, +/- adjusts the *playback* rate for when
	# we resume, not the active scale (Engine.time_scale is held at 0).
	if _frame_step_paused:
		var new_target: float = clampf(Engine.time_scale + delta_scale, TIME_SCALE_MIN, TIME_SCALE_MAX)
		# We use a sentinel value above TIME_SCALE_MAX to mark "resume at this rate".
		_resume_time_scale = new_target
		_console_output.text = "frame-step paused. resume target = %.2f" % new_target
		return
	_set_time_scale(clampf(Engine.time_scale + delta_scale, TIME_SCALE_MIN, TIME_SCALE_MAX))

var _resume_time_scale: float = TIME_SCALE_DEFAULT

func _set_time_scale(v: float) -> void:
	Engine.time_scale = clampf(v, TIME_SCALE_MIN, TIME_SCALE_MAX)
	print("[Speed] time_scale=%.2f" % Engine.time_scale)

# ----------------------------------------------------------------------------
# Debug tool: frame step (F12 pause, arrow keys step one frame)
# ----------------------------------------------------------------------------
func _toggle_frame_step_pause() -> void:
	_frame_step_paused = not _frame_step_paused
	if _frame_step_paused:
		_resume_time_scale = Engine.time_scale
		Engine.time_scale = 0.0
		# Also pause the SceneTree so physics stops until we step.
		var st := get_tree()
		if st != null:
			st.paused = true
		print("[FrameStep] paused (resume target %.2f). arrows = step." % _resume_time_scale)
	else:
		var st := get_tree()
		if st != null:
			st.paused = false
		Engine.time_scale = _resume_time_scale
		print("[FrameStep] resumed at %.2f" % Engine.time_scale)

func _step_one_frame() -> void:
	# Briefly unpause the tree, run one frame's worth of process at full
	# time_scale, then re-pause. Engine.time_scale stays at 0 so the *next*
	# frame won't tick until the user hits an arrow again.
	var st := get_tree()
	if st == null:
		return
	var was_paused: bool = st.paused
	var prev_scale: float = Engine.time_scale
	st.paused = false
	Engine.time_scale = 1.0
	# Force one physics + process tick via a one-shot timer so the engine
	# advances a deterministic delta regardless of wallclock jitter.
	st.create_timer(FRAME_STEP_DELTA, true, false, true).timeout.connect(
		func() -> void:
			Engine.time_scale = prev_scale
			st.paused = was_paused or true
	)
	print("[FrameStep] stepped 1 frame")

# ----------------------------------------------------------------------------
# Debug tool: visual debug (F10)
# ----------------------------------------------------------------------------
func _toggle_visual_debug() -> void:
	_visual_debug_on = not _visual_debug_on
	if _visual_debug_on:
		# Viewport.DebugDraw doesn't expose collision / nav flags, so we
		# flip wireframe + walk the tree to surface colliders, AI paths,
		# and audio emitters manually (see helpers below).
		get_viewport().debug_draw = Viewport.DEBUG_DRAW_WIREFRAME
		_highlight_audio_emitters(true)
		_show_collision_shapes(true)
		_show_navigation_paths(true)
	else:
		get_viewport().debug_draw = Viewport.DEBUG_DRAW_DISABLED
		_highlight_audio_emitters(false)
		_show_collision_shapes(false)
		_show_navigation_paths(false)
	print("[VisDebug] %s" % ("ON" if _visual_debug_on else "off"))

func _highlight_audio_emitters(on: bool) -> void:
	var root := get_tree().current_scene
	if root == null:
		return
	var stack: Array = [root]
	while not stack.is_empty():
		var n: Node = stack.pop_back()
		if n == null:
			continue
		if n is AudioStreamPlayer3D or n is AudioStreamPlayer2D:
			var asp := n as Node
			asp.visible = true if on else asp.visible
			# Mark on a meta so a future toggle restores correctly without
			# remembering the previous visibility state.
			if on:
				if not asp.has_meta("_dbg_was_visible"):
					asp.set_meta("_dbg_was_visible", asp.visible)
				asp.visible = true
			else:
				if asp.has_meta("_dbg_was_visible"):
					asp.visible = bool(asp.get_meta("_dbg_was_visible"))
					asp.remove_meta("_dbg_was_visible")
		for child in n.get_children():
			stack.append(child)

func _show_collision_shapes(on: bool) -> void:
	# CollisionShape3D / CollisionShape2D nodes have a `debug_shape` toggle
	# (visible-when-colliding). Flip them all at once.
	var root := get_tree().current_scene
	if root == null:
		return
	var stack: Array = [root]
	while not stack.is_empty():
		var n: Node = stack.pop_back()
		if n == null:
			continue
		if n is CollisionShape3D or n is CollisionShape2D or n is CollisionPolygon3D or n is CollisionPolygon2D:
			# The "debug_shape" property on Godot 4 is the visible-while-
			# playing flag (separate from `disabled`). Toggle it.
			if "debug_shape" in n:
				n.set("debug_shape", on)
		for child in n.get_children():
			stack.append(child)

func _show_navigation_paths(on: bool) -> void:
	# NavigationAgent3D exposes `path_debug` (visible agent path lines) and
	# NavigationRegion3D exposes `navigation_mesh` — for debug we just flip
	# `path_debug` on every agent.
	var root := get_tree().current_scene
	if root == null:
		return
	var stack: Array = [root]
	while not stack.is_empty():
		var n: Node = stack.pop_back()
		if n == null:
			continue
		if n is NavigationAgent3D:
			if "path_debug" in n:
				n.set("path_debug", on)
		for child in n.get_children():
			stack.append(child)
