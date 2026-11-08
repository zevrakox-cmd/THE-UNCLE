extends Node
## Cutscenes — eight short in-game cinematic beats the player experiences
## only once per run (or once per Act, where it makes sense).
##
## All eight are *self-contained* async-style functions that compose tweens,
## Camera nudges, color flashes, vignette pulses, and short procedural SFX.
## Each is one-shot per run (`_fired_*` flags) so the player doesn't get
## spammed the same beat on repeat visits. They run as a child of Game so
## they inherit `PROCESS_MODE_ALWAYS` (cuts keep working under pause/notes).
##
## Public entry points (called from existing scripts; these scripts are
## the only integration points — we don't touch the rest):
##   - first_window_glance(window_node)         from the window glance raycast
##   - first_tape_pickup(tape_node)             from Game.add_tape (via callable)
##   - first_knock(door_node)                   from knocking_door._trigger_knocking
##   - first_flashlight_off()                   from player_controller._toggle_flashlight
##   - first_hide()                             from hiding_spot._enter_hide
##   - first_ending_card(letter, title)         from ending_sequences.show_end_card
##   - tick_last_30_seconds()                   from Night.phase_changed (ACT_4 enter)
##   - first_outside_glance()                   from a back-door interact check in ACT_4
##
## Each function:
##   * Returns immediately if its one-shot flag is set (or if a UI overlay
##     is currently open — we don't stomp on notes/pause/endcards).
##   * Builds and owns its tween(s); one tween per beat is the budget.
##   * Is interruptible by close-of-the-UI / Game.is_ui_open().

# --- One-shot flags ---------------------------------------------------------
var _fired_window: bool = false
var _fired_tape: bool = false
var _fired_knock: bool = false
var _fired_flashlight_off: bool = false
var _fired_hide: bool = false
var _fired_ending_card: bool = false
var _fired_outside_glance: bool = false

# Last-30-seconds is a *continuous* timer once enabled, so we just gate by
# `last30_active` and `last30_done`.
var last30_active: bool = false
var last30_done: bool = false

# Tick the clock bus volume (set every frame during the last 30s).
var _last30_clock_bus_idx: int = -1
var _last30_clock_base_db: float = 0.0

# Window glance raycast — used to detect "first time looking at a window".
var _window_ray: RayCast3D = null

# Cached reference to the active tween so we can interrupt cleanly.
var _tween: Tween = null


func _ready() -> void:
	# Cuts tick under pause / UI so card-style beats aren't skipped.
	process_mode = Node.PROCESS_MODE_ALWAYS
	# Build the window-glance raycast lazily. We update its direction each
	# physics frame from the player's camera forward.
	_window_ray = RayCast3D.new()
	_window_ray.target_position = Vector3(0, 0, -8.0)
	_window_ray.collide_with_areas = true
	_window_ray.collide_with_bodies = true
	_window_ray.enabled = false
	add_child(_window_ray)


# =============================================================================
# 1. FIRST WINDOW GLANCE
# =============================================================================
## Trigger: the player aims at any window quad/area for the first time.
## Beat: a soft sepia/blue overlay fades in for ~1.2s with a faded memory
##       of "what was there before" — a translucent ColorRect labelled
##       "the street was quiet" (text-only), then fades back out.
## Length: 1.2s.
func first_window_glance(window_node: Node = null) -> void:
	if _fired_window:
		return
	if _ui_busy():
		return
	_fired_window = true
	# Run the rest in a coroutine so the caller returns immediately.
	_run_first_window_glance(window_node)


func _run_first_window_glance(window_node: Node) -> void:
	# Subtle desaturation overlay — full-screen ColorRect with low alpha.
	var rect := _make_overlay_rect("WindowGlanceOverlay", Color(0.95, 0.78, 0.55, 0.0))
	Game._ui.add_child(rect)
	# Faint memory line — a single Label centered high on screen.
	var lbl := Label.new()
	lbl.text = "The street was quieter, then."
	lbl.add_theme_font_size_override("font_size", 22)
	lbl.add_theme_color_override("font_color", Color(0.95, 0.85, 0.7, 0.0))
	lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lbl.set_anchors_preset(Control.PRESET_CENTER_TOP)
	lbl.offset_top = 60.0
	lbl.offset_bottom = 100.0
	lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	rect.add_child(lbl)
	# Tween in 0.6s, hold 0.0s (the label does the work), fade out 0.6s.
	var t := create_tween()
	_tween = t
	t.set_parallel(true)
	t.tween_property(rect, "color:a", 0.18, 0.6)
	t.tween_property(lbl, "modulate:a", 0.85, 0.6)
	t.set_parallel(false)
	t.tween_interval(0.0)
	t.set_parallel(true)
	t.tween_property(rect, "color:a", 0.0, 0.6)
	t.tween_property(lbl, "modulate:a", 0.0, 0.6)
	t.set_parallel(false)
	t.tween_callback(func() -> void:
		if is_instance_valid(rect):
			rect.queue_free()
		_tween = null
	)


# =============================================================================
# 2. FIRST TAPE PICKUP
# =============================================================================
## Trigger: Game.add_tape() is called for the first time (id not in
## tapes_found yet). Slow zoom on the tape node, then fade back.
## Length: ~1.8s.
func first_tape_pickup(tape_node: Node = null) -> void:
	if _fired_tape:
		return
	if _ui_busy():
		return
	_fired_tape = true
	_run_first_tape_pickup(tape_node)


func _run_first_tape_pickup(tape_node: Node) -> void:
	var player := Game.player
	if player == null:
		return
	var head: Node3D = player.get_node_or_null("Head") as Node3D
	var cam: Camera3D = player.get_node_or_null("Head/Camera3D") as Camera3D
	if head == null or cam == null:
		return
	# Aim target: the tape if we have one; otherwise a point 1m in front of
	# the camera (a "look down at the tape in your hand" beat).
	var center: Vector3
	if tape_node and is_instance_valid(tape_node) and tape_node is Node3D:
		center = (tape_node as Node3D).global_position
	else:
		center = cam.global_position + (-cam.global_transform.basis.z) * 1.0 + Vector3(0, -0.15, 0)
	# Snapshot current transform so we can restore it cleanly.
	var snap_pos := cam.position
	var snap_rot := head.rotation
	# Aim: rotate the head so its forward points at `center`.
	var to_target := center - head.global_position
	if to_target.length() < 0.01:
		return
	var aim_yaw := atan2(-to_target.x, -to_target.z)
	var aim_pitch := clampf(-atan2(to_target.y, Vector2(to_target.x, to_target.z).length()), -0.6, 0.4)
	# Beat 1: tilt down toward the tape (0.9s), push camera forward 0.15m.
	var t := create_tween()
	_tween = t
	t.set_parallel(true)
	t.tween_property(head, "rotation:y", aim_yaw, 0.9)
	t.tween_property(head, "rotation:x", aim_pitch, 0.9)
	t.tween_property(cam, "position", snap_pos + Vector3(0, 0, -0.15), 0.9)
	t.set_parallel(false)
	t.tween_interval(0.2)
	t.set_parallel(true)
	t.tween_property(head, "rotation:y", snap_rot.y, 0.6)
	t.tween_property(head, "rotation:x", snap_rot.x, 0.6)
	t.tween_property(cam, "position", snap_pos, 0.6)
	t.set_parallel(false)
	t.tween_callback(func() -> void: _tween = null)
	# Subtle haptic + message — "you tuck it away."
	A11y.vibrate("light")
	Game.show_message("You pocket the tape.", 1.8)


# =============================================================================
# 3. FIRST KNOCK
# =============================================================================
## Trigger: the first time knocking_door._trigger_knocking() fires its
## knock sequence (player idles 60s near the front door in Act 3+).
## Beat: a slow camera pan toward the front door over 0.8s, hold for
##       the duration of the warning line, then return.
## Length: ~3.0s (mirrors the warning-line duration).
func first_knock(door_node: Node = null) -> void:
	if _fired_knock:
		return
	if _ui_busy():
		return
	_fired_knock = true
	_run_first_knock(door_node)


func _run_first_knock(door_node: Node) -> void:
	var player := Game.player
	if player == null:
		return
	var head: Node3D = player.get_node_or_null("Head") as Node3D
	if head == null:
		return
	# Resolve door target: prefer passed-in node; else look up by group.
	var target: Node3D = null
	if door_node and is_instance_valid(door_node) and door_node is Node3D:
		target = door_node as Node3D
	else:
		var kd := get_tree().get_first_node_in_group("knocking_door")
		if kd and kd is Node3D:
			target = kd as Node3D
	if target == null:
		return
	# Snapshot rotation for restore.
	var snap_rot := head.rotation
	var to := target.global_position - head.global_position
	if to.length() < 0.01:
		return
	var aim_yaw := atan2(-to.x, -to.z)
	# Beat 1: slow pan toward the door (0.8s).
	var t := create_tween()
	_tween = t
	t.tween_property(head, "rotation:y", aim_yaw, 0.8)
	t.tween_interval(2.0)  # player reads the warning line
	t.tween_property(head, "rotation:y", snap_rot.y, 0.4)
	t.tween_callback(func() -> void: _tween = null)
	# Quiet the ambient bus very slightly so the knock reads.
	var ambient_idx: int = AudioServer.get_bus_index("Ambient")
	var prev_db: float = 0.0
	if ambient_idx != -1:
		prev_db = AudioServer.get_bus_volume_db(ambient_idx)
		AudioServer.set_bus_volume_db(ambient_idx, prev_db - 2.0)
	var rt: SceneTreeTimer = get_tree().create_timer(3.0)
	rt.timeout.connect(func() -> void:
		if ambient_idx != -1:
			AudioServer.set_bus_volume_db(ambient_idx, prev_db)
	)


# =============================================================================
# 4. FIRST FLASHLIGHT OFF
# =============================================================================
## Trigger: player toggles the flashlight off for the first time.
## Beat: room ambient drops to near-silence; a "breath" is heard behind the
##       player; flashlight dim re-enables on its own after 1.6s so the
##       player isn't trapped in the dark — but the breath lingers.
## Length: 1.6s blackout + 0.4s tail.
func first_flashlight_off() -> void:
	if _fired_flashlight_off:
		return
	if _ui_busy():
		return
	_fired_flashlight_off = true
	_run_first_flashlight_off()


func _run_first_flashlight_off() -> void:
	# 1. Heavy room-ambient duck.
	var ambient_idx: int = AudioServer.get_bus_index("Ambient")
	var prev_db: float = 0.0
	if ambient_idx != -1:
		prev_db = AudioServer.get_bus_volume_db(ambient_idx)
		AudioServer.set_bus_volume_db(ambient_idx, -45.0)
	# 2. Breath SFX: a short procedural whisper — generated once, played via
	#    Audio.play_sfx so it sits on the SFX bus (not Ambient).
	var sr := 22050
	var dur := 1.0
	var n := int(sr * dur)
	var data := PackedByteArray()
	data.resize(n * 2)
	var prev_lp: float = 0.0
	for i in range(n):
		var t: float = float(i) / sr
		# Two breaths: inhale/exhale cycles with a slow attack.
		var env: float = 0.5 + 0.5 * sin(t * (TAU / 0.5))
		var wn: float = (randf() * 2.0 - 1.0) * 0.5 * env
		var lp: float = prev_lp + 0.06 * (wn - prev_lp)
		prev_lp = lp
		var sub: float = sin(t * 80.0 * TAU) * 0.25 * env
		var s: float = clampf(lp + sub, -1.0, 1.0)
		var v: int = int(s * 32767.0)
		data[i * 2] = v & 0xFF
		data[i * 2 + 1] = (v >> 8) & 0xFF
	var stream := AudioStreamWAV.new()
	stream.data = data
	stream.mix_rate = sr
	stream.format = AudioStreamWAV.FORMAT_16_BITS
	stream.stereo = false
	Audio.play_sfx(stream, -3.0)
	# 3. Vignette pulse on the PSX overlay — boost vignette so the screen reads
	#    as "the room went dark". Find psx_effects like player_controller does.
	var psx := _find_psx()
	var prev_vig: float = 0.35
	if psx and psx.get_shader_parameter("vignette_strength") != null:
		prev_vig = float(psx.get_shader_parameter("vignette_strength"))
	if psx:
		psx.set_shader_parameter("vignette_strength", prev_vig + 0.45)
	# 4. Restore ambient + vignette after 1.6s. The breath ring-out plays 0.4s
	#    longer (decay envelope ends at ~1.0s) so the player hears it fade
	#    out as the room comes back.
	var rt: SceneTreeTimer = get_tree().create_timer(1.6)
	rt.timeout.connect(func() -> void:
		if ambient_idx != -1:
			AudioServer.set_bus_volume_db(ambient_idx, prev_db)
		if psx:
			psx.set_shader_parameter("vignette_strength", prev_vig)
	)
	# Subtle haptic — the flashlight click felt different this time.
	A11y.vibrate("medium")


# =============================================================================
# 5. FIRST HIDE
# =============================================================================
## Trigger: the player enters a hiding spot (hiding_spot._enter_hide()).
## Beat: vignette pulse (boost for 0.6s, decay over 0.8s), breath SFX,
##       message: "[ hold ]".
## Length: ~1.6s.
func first_hide() -> void:
	if _fired_hide:
		return
	if _ui_busy():
		return
	_fired_hide = true
	_run_first_hide()


func _run_first_hide() -> void:
	# Vignette pulse on PSX.
	var psx := _find_psx()
	var prev_vig: float = 0.35
	if psx and psx.get_shader_parameter("vignette_strength") != null:
		prev_vig = float(psx.get_shader_parameter("vignette_strength"))
	if psx:
		psx.set_shader_parameter("vignette_strength", prev_vig + 0.55)
	# Procedural breath — shorter + softer than the flashlight-off one.
	var sr := 22050
	var dur := 0.9
	var n := int(sr * dur)
	var data := PackedByteArray()
	data.resize(n * 2)
	var prev_lp: float = 0.0
	for i in range(n):
		var t: float = float(i) / sr
		var env: float = 0.5 + 0.5 * sin(t * (TAU / 0.45))
		var wn: float = (randf() * 2.0 - 1.0) * 0.4 * env
		var lp: float = prev_lp + 0.07 * (wn - prev_lp)
		prev_lp = lp
		var s: float = clampf(lp, -1.0, 1.0)
		var v: int = int(s * 32767.0)
		data[i * 2] = v & 0xFF
		data[i * 2 + 1] = (v >> 8) & 0xFF
	var stream := AudioStreamWAV.new()
	stream.data = data
	stream.mix_rate = sr
	stream.format = AudioStreamWAV.FORMAT_16_BITS
	stream.stereo = false
	Audio.play_sfx(stream, -6.0)
	# Vignette pulse: pulse twice over the next 0.8s, then restore.
	var t := create_tween()
	_tween = t
	t.set_loops(2)
	t.tween_property(psx, "shader_parameter/vignette_strength", prev_vig + 0.55, 0.2)
	t.tween_property(psx, "shader_parameter/vignette_strength", prev_vig + 0.40, 0.2)
	# After the loop finishes, restore the original vignette.
	t.tween_callback(func() -> void:
		if psx:
			psx.set_shader_parameter("vignette_strength", prev_vig)
		_tween = null
	)
	# Quiet whisper line so the player knows they're hidden.
	Game.show_message("Don't. Breathe.", 1.6)


# =============================================================================
# 6. FIRST ENDING CARD
# =============================================================================
## Trigger: ending_sequences.show_end_card() fires for the first time
## (any letter). Slow reveal of the end-card title before the typewriter
## starts — extra 0.6s of beat.
## Length: 0.6s reveal + standard end-card flow.
func first_ending_card(letter: String, title: String) -> void:
	if _fired_ending_card:
		return
	if _ui_busy():
		return
	_fired_ending_card = true
	_run_first_ending_card(letter, title)


func _run_first_ending_card(letter: String, _title: String) -> void:
	# Build a single-letter reveal rect — a large, dim, monospaced letter
	# in the center of the screen that fades in over 0.6s.
	var rect := ColorRect.new()
	rect.color = Color(0, 0, 0, 0.0)
	rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	Game._ui.add_child(rect)
	var lbl := Label.new()
	lbl.text = "ending %s" % letter.to_upper()
	lbl.add_theme_font_size_override("font_size", 96)
	lbl.add_theme_color_override("font_color", Color(0.92, 0.85, 0.7, 0.0))
	lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lbl.set_anchors_preset(Control.PRESET_CENTER)
	lbl.offset_top = -60.0
	lbl.offset_bottom = 60.0
	lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	rect.add_child(lbl)
	# Subtle low-end chord SFX for the reveal — a 110Hz sine for 0.6s with
	# fade-out envelope.
	var sr := 22050
	var dur := 0.6
	var n := int(sr * dur)
	var data := PackedByteArray()
	data.resize(n * 2)
	for i in range(n):
		var t: float = float(i) / sr
		var env: float = (1.0 - t / dur)
		var s: float = sin(t * 110.0 * TAU) * 0.45 * env
		var v: int = int(s * 32767.0)
		data[i * 2] = v & 0xFF
		data[i * 2 + 1] = (v >> 8) & 0xFF
	var stream := AudioStreamWAV.new()
	stream.data = data
	stream.mix_rate = sr
	stream.format = AudioStreamWAV.FORMAT_16_BITS
	stream.stereo = false
	Audio.play_sfx(stream, -8.0)
	var t := create_tween()
	_tween = t
	t.set_parallel(true)
	t.tween_property(rect, "color:a", 0.85, 0.6)
	t.tween_property(lbl, "modulate:a", 1.0, 0.6)
	t.set_parallel(false)
	t.tween_interval(0.0)
	# Hold the screen-darkened frame until the end-card body fade-in begins;
	# release it 0.4s later so the card body can fade in over the dark wash.
	t.tween_interval(0.4)
	t.set_parallel(true)
	t.tween_property(rect, "color:a", 0.0, 0.4)
	t.tween_property(lbl, "modulate:a", 0.0, 0.4)
	t.set_parallel(false)
	t.tween_callback(func() -> void:
		if is_instance_valid(rect):
			rect.queue_free()
		_tween = null
	)


# =============================================================================
# 7. LAST 30 SECONDS
# =============================================================================
## Trigger: when the player enters Act 4, schedule `last30_active = true`
## for the final 30 real-seconds of the night. Each frame we tick the
## clock-tick SFX louder + a tiny heartbeat.
## Length: 30s of continuous ticking (final 30s of the night).
func tick_last_30_seconds(delta: float) -> void:
	if not last30_active or last30_done:
		return
	# A simple clock-tick: a procedurally-generated short tick every 0.55s
	# (≈ 2 ticks per real second). We track our own phase.
	_last30_phase = fmod(_last30_phase + delta, 0.55)
	if _last30_phase < delta:
		_play_clock_tick()


var _last30_phase: float = 0.0


func _play_clock_tick() -> void:
	# Cheap tick: short 0.05s burst of high-Q sine @ 1800Hz with fast exp decay.
	var sr := 22050
	var dur := 0.05
	var n := int(sr * dur)
	var data := PackedByteArray()
	data.resize(n * 2)
	for i in range(n):
		var t: float = float(i) / sr
		var env: float = exp(-t * 80.0)
		var s: float = sin(t * 1800.0 * TAU) * 0.55 * env
		var v: int = int(s * 32767.0)
		data[i * 2] = v & 0xFF
		data[i * 2 + 1] = (v >> 8) & 0xFF
	var stream := AudioStreamWAV.new()
	stream.data = data
	stream.mix_rate = sr
	stream.format = AudioStreamWAV.FORMAT_16_BITS
	stream.stereo = false
	# Slightly louder as the night winds down — boost over the last 10s.
	var boost_db: float = -6.0
	if Night.elapsed / maxf(Night.night_length_real, 1.0) > 0.97:
		boost_db = -2.0
	Audio.play_sfx(stream, boost_db)


# =============================================================================
# 8. FIRST OUTSIDE GLANCE
# =============================================================================
## Trigger: Act 4 + the player opens any "back_door" / outside door (we
## detect by checking the door_node is in group "back_door" or "outside").
## Beat: a brief night-sky vignette rect at the top of the screen, fade
##       out, with a soft wind SFX and the line "The street is empty."
## Length: 1.4s.
func first_outside_glance() -> void:
	if _fired_outside_glance:
		return
	if Night.phase != Night.Phase.ACT_4:
		return
	if _ui_busy():
		return
	_fired_outside_glance = true
	_run_first_outside_glance()


func _run_first_outside_glance() -> void:
	# Build a tall thin "night sky" rect at the top of the screen, with a
	# dim horizon line near its lower edge to suggest "the world out there".
	var rect := ColorRect.new()
	rect.color = Color(0.05, 0.08, 0.16, 0.0)
	rect.set_anchors_preset(Control.PRESET_TOP_WIDE)
	rect.offset_top = 0.0
	rect.offset_bottom = 160.0
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	Game._ui.add_child(rect)
	# A single thin horizon line + a few faint "stars" (white pixel dots).
	var horizon := ColorRect.new()
	horizon.color = Color(0.45, 0.5, 0.6, 0.0)
	horizon.set_anchors_preset(Control.PRESET_TOP_WIDE)
	horizon.offset_top = 156.0
	horizon.offset_bottom = 158.0
	horizon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	rect.add_child(horizon)
	# 6 star dots — tiny ColorRects.
	for i in range(6):
		var star := ColorRect.new()
		star.color = Color(0.9, 0.9, 1.0, 0.0)
		star.position = Vector2(120.0 + i * 180.0 + (i % 2) * 30.0, 30.0 + (i * 17 % 80))
		star.size = Vector2(2, 2)
		star.mouse_filter = Control.MOUSE_FILTER_IGNORE
		rect.add_child(star)
	# Caption.
	var lbl := Label.new()
	lbl.text = "The street is empty."
	lbl.add_theme_font_size_override("font_size", 20)
	lbl.add_theme_color_override("font_color", Color(0.85, 0.85, 0.95, 0.0))
	lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lbl.set_anchors_preset(Control.PRESET_TOP_WIDE)
	lbl.offset_top = 120.0
	lbl.offset_bottom = 150.0
	lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	rect.add_child(lbl)
	# Wind SFX — short procedural low-noise whoosh.
	var sr := 22050
	var dur := 1.2
	var n := int(sr * dur)
	var data := PackedByteArray()
	data.resize(n * 2)
	var prev_lp: float = 0.0
	for i in range(n):
		var t: float = float(i) / sr
		var env: float = sin(t * (PI / dur))
		var wn: float = (randf() * 2.0 - 1.0) * 0.4 * env
		var lp: float = prev_lp + 0.04 * (wn - prev_lp)
		prev_lp = lp
		var s: float = clampf(lp, -1.0, 1.0)
		var v: int = int(s * 32767.0)
		data[i * 2] = v & 0xFF
		data[i * 2 + 1] = (v >> 8) & 0xFF
	var stream := AudioStreamWAV.new()
	stream.data = data
	stream.mix_rate = sr
	stream.format = AudioStreamWAV.FORMAT_16_BITS
	stream.stereo = false
	Audio.play_sfx(stream, -10.0)
	# Tween: fade in 0.5s, hold 0.4s, fade out 0.5s.
	var t := create_tween()
	_tween = t
	t.set_parallel(true)
	t.tween_property(rect, "color:a", 0.65, 0.5)
	t.tween_property(horizon, "modulate:a", 0.7, 0.5)
	t.tween_property(lbl, "modulate:a", 0.85, 0.5)
	for child in rect.get_children():
		if child is ColorRect and child != horizon:
			t.tween_property(child, "modulate:a", 1.0, 0.5)
	t.set_parallel(false)
	t.tween_interval(0.4)
	t.set_parallel(true)
	t.tween_property(rect, "color:a", 0.0, 0.5)
	t.tween_property(horizon, "modulate:a", 0.0, 0.5)
	t.tween_property(lbl, "modulate:a", 0.0, 0.5)
	t.set_parallel(false)
	t.tween_callback(func() -> void:
		if is_instance_valid(rect):
			rect.queue_free()
		_tween = null
	)


# =============================================================================
# HELPERS
# =============================================================================

## Public reset hook — called from Game's run-reset path (next-run button,
## new save slot). All one-shots reset so the player can see them again.
func reset_all() -> void:
	_fired_window = false
	_fired_tape = false
	_fired_knock = false
	_fired_flashlight_off = false
	_fired_hide = false
	_fired_ending_card = false
	_fired_outside_glance = false
	last30_active = false
	last30_done = false
	_last30_phase = 0.0
	if _tween and _tween.is_valid():
		_tween.kill()
	_tween = null


## Public hook — called by Game on phase_changed. We arm the last-30s
## timer when the player enters ACT_4 and the elapsed time crosses the
## final 30s of the night-length budget.
func on_phase_tick() -> void:
	if last30_done:
		return
	# Arm when we enter the final 30s of the night. night_length_real is the
	# total budget; 30 seconds at the end is `>= night_length_real - 30`.
	if Night.phase == Night.Phase.ACT_4:
		var remaining := Night.night_length_real - Night.elapsed
		if remaining <= 30.0 and remaining > 0.0:
			last30_active = true
		else:
			last30_active = false
	elif Night.phase == Night.Phase.MORNING:
		last30_active = false
		last30_done = true
	else:
		last30_active = false


## Per-frame ticker — drives the last-30-seconds clock ticks.
func _process(delta: float) -> void:
	if last30_active and not last30_done:
		tick_last_30_seconds(delta)


## Look up the PSX shader overlay (same pattern as player_controller).
func _find_psx() -> ShaderMaterial:
	var root := get_tree().get_root()
	return _scan_for_psx(root)


func _scan_for_psx(n: Node) -> ShaderMaterial:
	if n is CanvasLayer:
		for c in n.get_children():
			if c is ColorRect and c.material is ShaderMaterial:
				var mat: ShaderMaterial = c.material as ShaderMaterial
				if mat.shader and mat.shader.code.find("hint_screen_texture") >= 0:
					return mat
	for child in n.get_children():
		var hit: ShaderMaterial = _scan_for_psx(child)
		if hit:
			return hit
	return null


## Build a fullscreen ColorRect overlay under the given name.
func _make_overlay_rect(name: String, color: Color) -> ColorRect:
	var r2 := ColorRect.new()
	r2.name = name
	r2.color = color
	r2.set_anchors_preset(Control.PRESET_FULL_RECT)
	r2.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return r2


## True if a UI overlay is open (notes / pause / keypad / ending card).
## We skip new cuts while a UI is up so we don't punch through overlays.
func _ui_busy() -> bool:
	if Game == null:
		return false
	if Game.has_method("is_ui_open") and bool(Game.is_ui_open()):
		return true
	# Ending card: Game.is_ui_open() doesn't track it; check the field.
	if "_ending_card_open" in Game and bool(Game._ending_card_open):
		return true
	return false


## Public accessor — scripts in other folders call this when the player
## looks at a window for the first time. The actual detection (raycast)
## happens in the front door / window detector; we just dispatch.
func notify_window_glance(window_node: Node = null) -> void:
	first_window_glance(window_node)


## Public accessor — called from Game.add_tape on first-tape-add.
func notify_first_tape(tape_node: Node = null) -> void:
	first_tape_pickup(tape_node)


## Public accessor — called from knocking_door._trigger_knocking on the
## first knock sequence (Act 3 entry).
func notify_first_knock(door_node: Node = null) -> void:
	first_knock(door_node)


## Public accessor — called from player_controller._toggle_flashlight on
## the first OFF transition.
func notify_first_flashlight_off() -> void:
	first_flashlight_off()


## Public accessor — called from hiding_spot._enter_hide on first hide.
func notify_first_hide() -> void:
	first_hide()


## Public accessor — called from ending_sequences.show_end_card on first
## end-card (any letter).
func notify_first_ending_card(letter: String, title: String) -> void:
	first_ending_card(letter, title)


## Public accessor — called from door.gd on the first time a "back_door"
## or "outside" tagged door is opened in ACT_4.
func notify_outside_glance() -> void:
	first_outside_glance()