extends CanvasLayer

## Cinematic Intro (30-second opening).
##
## Plays after the player presses START on the main menu and BEFORE the house
## scene loads. Builds a full-screen black overlay with text labels and uses
## only procedural audio (no assets). The flow:
##
##   1. Fade to black, hold 1s
##   2. Old voicemail click + procedural voicemail tone (filtered noise + low voice tone)
##   3. Black screen, missed calls counter ticking up "MISSED CALL 1...2...3..." (8s, stops at 47)
##   4. Car engine starting, then driving
##   5. Fade in: player is standing outside the house (exterior view, dark windows)
##   6. Text overlay: "Aarav — you shouldn't have come home."
##   7. Fade to black, hold 1s
##   8. Fade in: player is at the front door (interior, entry hall spawn point). Game begins.
##
## The intro lives in its own CanvasLayer so it overlays everything. The exterior
## shot is a static black bg + window grid drawn with ColorRects (no model).
##
## Once finished the intro emits `intro_finished` and frees itself; the main
## menu (or house scene, depending on who is driving) is then free to continue.

signal intro_finished

# Procedural audio caches (built once on _ready)
var _voicemail_click: AudioStreamWAV = null
var _voicemail_tone: AudioStreamWAV = null
var _engine_start: AudioStreamWAV = null
var _engine_drive: AudioStreamWAV = null

# UI nodes
var _bg: ColorRect
var _voicemail_label: Label
var _counter_label: Label
var _counter_sub_label: Label
var _exterior_windows: Array[ColorRect] = []
var _exterior_door: ColorRect
var _message_label: Label

var _step: int = 0          # current beat in the intro
var _step_t: float = 0.0    # time spent in current beat
var _player: AudioStreamPlayer
var _voicemail_player: AudioStreamPlayer
var _ambient_drone: AudioStreamPlayer


func _ready() -> void:
	layer = 200  # above everything, including the Game UI (which is at 100)
	_build_ui()
	_build_audio()
	_player = AudioStreamPlayer.new()
	_player.bus = "Master"
	add_child(_player)
	_voicemail_player = AudioStreamPlayer.new()
	_voicemail_player.bus = "Master"
	add_child(_voicemail_player)
	_ambient_drone = AudioStreamPlayer.new()
	_ambient_drone.bus = "Master"
	_ambient_drone.volume_db = -22.0
	add_child(_ambient_drone)
	# Kick off the loop manually so we don't have to inherit Node and use _process
	set_process(true)
	_begin_step()


func _process(delta: float) -> void:
	_step_t += delta
	# Allow the player to skip the intro at any time after the voicemail plays.
	if Input.is_action_just_pressed("ui_accept"):
		if _step > 1 and _step < 8:
			_finish_intro()
			return
	# Animate the missed-call counter (step 2)
	if _step == 2:
		_tick_counter(_step_t)
	# Ambient engine drone volume (step 3, 4)
	if _step == 3 and _ambient_drone:
		_ambient_drone.volume_db = lerpf(-30.0, -8.0, clampf(_step_t / 1.0, 0.0, 1.0))
	elif _step == 4 and _ambient_drone:
		_ambient_drone.volume_db = lerpf(-8.0, -28.0, clampf(_step_t / 1.5, 0.0, 1.0))
	# Subtle window flicker on exterior (step 5)
	if _step == 5:
		for w in _exterior_windows:
			if randf() < 0.02:
				w.color.a = randf_range(0.0, 0.05)
	# Hold: skip after a long time
	if _step_t > 30.0:
		_finish_intro()
		return
	# Step machine
	match _step:
		0:
			if _step_t >= 1.0:
				_advance()
		1:
			if _step_t >= 4.5:
				_advance()
		2:
			if _step_t >= 8.0:
				_advance()
		3:
			if _step_t >= 1.5:
				_advance()
		4:
			if _step_t >= 2.0:
				_advance()
		5:
			if _step_t >= 3.5:
				_advance()
		6:
			if _step_t >= 1.0:
				_advance()
		7:
			if _step_t >= 1.5:
				_finish_intro()


func _build_ui() -> void:
	# Fullscreen background — start fully opaque black.
	_bg = ColorRect.new()
	_bg.color = Color(0, 0, 0, 1.0)
	_bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	_bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_bg)

	# Voicemail line label (step 1) — single static line in old phone type.
	_voicemail_label = Label.new()
	_voicemail_label.text = "“Aarav. It’s your uncle.\nI found your number again.\nJust... come home.\nThe house misses you.”"
	_voicemail_label.add_theme_font_size_override("font_size", 22)
	_voicemail_label.add_theme_color_override("font_color", Color(0.7, 0.65, 0.55))
	_voicemail_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_voicemail_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_voicemail_label.modulate.a = 0.0
	_voicemail_label.set_anchors_preset(Control.PRESET_CENTER)
	_voicemail_label.offset_left = -360.0
	_voicemail_label.offset_right = 360.0
	_voicemail_label.offset_top = -120.0
	_voicemail_label.offset_bottom = 120.0
	add_child(_voicemail_label)

	# Missed-call counter label (step 2) — big monospaced count.
	_counter_label = Label.new()
	_counter_label.text = "MISSED CALL  0"
	_counter_label.add_theme_font_size_override("font_size", 56)
	_counter_label.add_theme_color_override("font_color", Color(0.85, 0.15, 0.1))
	_counter_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_counter_label.modulate.a = 0.0
	_counter_label.set_anchors_preset(Control.PRESET_CENTER)
	add_child(_counter_label)

	# Tiny line under the counter — "UNCLE NADEEM" in dim red. Gives the missed
	# calls a name and a weight.
	_counter_sub_label = Label.new()
	_counter_sub_label.text = "UNCLE NADEEM"
	_counter_sub_label.add_theme_font_size_override("font_size", 22)
	_counter_sub_label.add_theme_color_override("font_color", Color(0.55, 0.10, 0.08))
	_counter_sub_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_counter_sub_label.modulate.a = 0.0
	_counter_sub_label.set_anchors_preset(Control.PRESET_CENTER)
	_counter_sub_label.offset_top = 80
	_counter_sub_label.offset_bottom = 110
	add_child(_counter_sub_label)

	# Exterior house overlay (step 5) — drawn with ColorRects: a dark sky band,
	# a house silhouette, two rows of windows (all dark), a door, ground line.
	var ext := Control.new()
	ext.name = "Exterior"
	ext.set_anchors_preset(Control.PRESET_FULL_RECT)
	ext.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ext.modulate.a = 0.0  # we fade it in
	ext.visible = false
	add_child(ext)

	# Sky band — dark blue-gray
	var sky := ColorRect.new()
	sky.color = Color(0.025, 0.035, 0.07, 1.0)
	sky.set_anchors_preset(Control.PRESET_FULL_RECT)
	ext.add_child(sky)

	# House silhouette (mid-grey rectangle, slightly off-center, two stories)
	var house_silhouette := ColorRect.new()
	house_silhouette.color = Color(0.07, 0.07, 0.09, 1.0)
	house_silhouette.anchor_left = 0.18
	house_silhouette.anchor_right = 0.82
	house_silhouette.anchor_top = 0.18
	house_silhouette.anchor_bottom = 0.78
	ext.add_child(house_silhouette)

	# Roof triangle — a small darker band on top
	var roof := ColorRect.new()
	roof.color = Color(0.04, 0.04, 0.06, 1.0)
	roof.anchor_left = 0.16
	roof.anchor_right = 0.84
	roof.anchor_top = 0.14
	roof.anchor_bottom = 0.18
	ext.add_child(roof)

	# Two rows of windows — 4 columns each. Some are warm-yellow (lit) and
	# some are dark. Pattern: lit, dark, lit, dark in each row, so the house
	# reads as "lived in" from outside without being too bright.
	for row in range(2):
		for col in range(4):
			var w := ColorRect.new()
			# Lit on columns 0 and 2; dark on 1 and 3.
			var lit: bool = (col == 0 or col == 2)
			if lit:
				w.color = Color(1.0, 0.78, 0.42, 0.85)
			else:
				w.color = Color(0.005, 0.005, 0.01, 1.0)
			w.anchor_left = 0.22 + col * 0.14
			w.anchor_right = 0.30 + col * 0.14
			w.anchor_top = 0.32 + row * 0.16
			w.anchor_bottom = 0.42 + row * 0.16
			ext.add_child(w)
			_exterior_windows.append(w)

	# Door rectangle — also dark
	_exterior_door = ColorRect.new()
	_exterior_door.color = Color(0.02, 0.02, 0.025, 1.0)
	_exterior_door.anchor_left = 0.45
	_exterior_door.anchor_right = 0.55
	_exterior_door.anchor_top = 0.55
	_exterior_door.anchor_bottom = 0.78
	ext.add_child(_exterior_door)

	# Ground line
	var ground := ColorRect.new()
	ground.color = Color(0.01, 0.01, 0.015, 1.0)
	ground.anchor_left = 0.0
	ground.anchor_right = 1.0
	ground.anchor_top = 0.78
	ground.anchor_bottom = 1.0
	ext.add_child(ground)

	# The "Aarav — you shouldn't have come home." message (step 5)
	_message_label = Label.new()
	_message_label.text = "Aarav — you shouldn’t have come home."
	_message_label.add_theme_font_size_override("font_size", 32)
	_message_label.add_theme_color_override("font_color", Color(0.9, 0.85, 0.7))
	_message_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_message_label.modulate.a = 0.0
	_message_label.set_anchors_preset(Control.PRESET_CENTER_TOP)
	_message_label.offset_top = 60.0
	_message_label.offset_bottom = 110.0
	add_child(_message_label)


func _build_audio() -> void:
	# Procedural voicemail "click" — short decaying high-noise burst + filter
	_voicemail_click = _make_click_stream(0.05, 4200)
	# Procedural voicemail voice — low rumble with band-passed noise, ~4s
	_voicemail_tone = _make_voicemail_tone(4.0)
	# Engine start — low rumble spinning up
	_engine_start = _make_engine_start(1.4)
	# Engine driving — a continuous low rumble we loop
	_engine_drive = _make_engine_drive(2.5)


# --- Procedural audio (mirrors audio_manager.gd's pattern) ----------------

func _save_wav(path: String, sr: int, data: PackedByteArray) -> AudioStreamWAV:
	var a := AudioStreamWAV.new()
	a.format = AudioStreamWAV.FORMAT_16_BITS
	a.mix_rate = sr
	a.loop_mode = AudioStreamWAV.LOOP_DISABLED
	a.data = data
	return a

func _save_wav_loop(path: String, sr: int, data: PackedByteArray, loop_end: int) -> AudioStreamWAV:
	var a := AudioStreamWAV.new()
	a.format = AudioStreamWAV.FORMAT_16_BITS
	a.mix_rate = sr
	a.loop_mode = AudioStreamWAV.LOOP_FORWARD
	a.loop_begin = 0
	a.loop_end = loop_end
	a.data = data
	return a

func _make_click_stream(dur: float, lp_alpha: float) -> AudioStreamWAV:
	var sr := 22050
	var n := int(sr * dur)
	var data := PackedByteArray()
	data.resize(n * 2)
	var prev: float = 0.0
	for i in range(n):
		var t := float(i) / sr
		var env: float = exp(-t * 80.0)
		var noise: float = (randf() * 2.0 - 1.0) * 0.5 * env
		prev = prev + lp_alpha / 22050.0 * (noise - prev)
		var s: float = clampf(prev, -1.0, 1.0)
		var v: int = int(s * 32767.0)
		data[i * 2] = v & 0xFF
		data[i * 2 + 1] = (v >> 8) & 0xFF
	return _save_wav("", sr, data)

func _make_voicemail_tone(dur: float) -> AudioStreamWAV:
	# A low "voice" tone: ~110Hz fundamental + 1st/2nd harmonics + filtered noise
	# to fake formant texture. Plus pitch wobble, breathing pauses, and a
	# trailing static tail so the voicemail sounds broken, distant, scared.
	var sr := 22050
	var n := int(sr * dur)
	var data := PackedByteArray()
	data.resize(n * 2)
	var prev_lp: float = 0.0
	# Phase accumulator so the wobble keeps continuity across cycles.
	var phase_acc: float = 0.0
	for i in range(n):
		var t := float(i) / sr
		# Slow tremolo so it sounds like a breathy voice
		var trem: float = 0.5 + 0.5 * sin(t * 6.0 * TAU)
		# Pitch wobble: ±6 Hz around 110 Hz on a 1.5s cycle. Implemented by
		# moving the base frequency of the phase integrator.
		var wobble: float = 6.0 * sin(t * (TAU / 1.5))
		var freq: float = 110.0 + wobble
		# Breathing envelope: a slow swell every 3s makes it sound like a real
		# person catching their breath.
		var breath: float = 0.7 + 0.3 * sin(t * (TAU / 3.0) - 0.4)
		# Phase integration so the wobble reads as smooth pitch drift instead
		# of clicks.
		phase_acc += freq / sr
		var s: float = 0.0
		s += sin(phase_acc * TAU) * 0.32 * trem * breath
		s += sin(phase_acc * TAU * 2.0) * 0.16 * trem * breath
		s += sin(phase_acc * TAU * 3.0) * 0.08 * trem * breath
		# Filtered noise band-passed around voice frequencies
		var noise: float = (randf() * 2.0 - 1.0) * 0.18 * trem
		prev_lp = prev_lp + 0.08 * (noise - prev_lp)
		s += prev_lp
		# Trailing static: starts at t > 2.6s and ramps up sharply. Reads as
		# the line cutting out / interference.
		var static_env: float = maxf(0.0, (t - (dur - 1.0)) / 0.4)
		var static_n: float = (randf() * 2.0 - 1.0) * 0.35 * static_env
		# High-pass the static a bit by differencing — cheap.
		s += static_n
		# Gentle fade-in/out
		var env: float = 1.0
		if t < 0.15:
			env = t / 0.15
		elif t > dur - 0.4:
			env = maxf(0.0, (dur - t) / 0.4)
		s *= env
		s = clampf(s, -0.9, 0.9)
		var v: int = int(s * 32767.0)
		data[i * 2] = v & 0xFF
		data[i * 2 + 1] = (v >> 8) & 0xFF
	return _save_wav("", sr, data)

func _make_engine_start(dur: float) -> AudioStreamWAV:
	# Low rumble ramping up
	var sr := 22050
	var n := int(sr * dur)
	var data := PackedByteArray()
	data.resize(n * 2)
	for i in range(n):
		var t := float(i) / sr
		var k: float = clampf(t / dur, 0.0, 1.0)
		# Frequency rises from 35Hz to 80Hz
		var freq: float = lerpf(35.0, 80.0, k)
		var s: float = sin(t * freq * TAU) * 0.5
		s += (randf() * 2.0 - 1.0) * 0.15 * k
		s *= k  # fade in
		s = clampf(s, -0.9, 0.9)
		var v: int = int(s * 32767.0)
		data[i * 2] = v & 0xFF
		data[i * 2 + 1] = (v >> 8) & 0xFF
	return _save_wav("", sr, data)

func _make_engine_drive(dur: float) -> AudioStreamWAV:
	# Continuous low rumble (loopable)
	var sr := 22050
	var n := int(sr * dur)
	var data := PackedByteArray()
	data.resize(n * 2)
	var prev: float = 0.0
	for i in range(n):
		var t := float(i) / sr
		var rumble: float = sin(t * 55.0 * TAU) * 0.4
		rumble += sin(t * 110.0 * TAU) * 0.12
		var noise: float = (randf() * 2.0 - 1.0) * 0.1
		prev = prev + 0.05 * (noise - prev)
		var s: float = clampf(rumble + prev, -0.9, 0.9)
		var v: int = int(s * 32767.0)
		data[i * 2] = v & 0xFF
		data[i * 2 + 1] = (v >> 8) & 0xFF
	return _save_wav_loop("", sr, data, n)


# --- Step machine ----------------------------------------------------------

func _begin_step() -> void:
	_step = 0
	_step_t = 0.0
	# Start with a fully black screen.
	_bg.color = Color(0, 0, 0, 1.0)


func _advance() -> void:
	_step += 1
	_step_t = 0.0
	match _step:
		1:
			_play_voicemail()
		2:
			_start_counter()
		3:
			_start_engine()
		4:
			_drive_engine()
		5:
			_show_exterior()
		6:
			_fade_to_black()
		7:
			_show_interior_spawn()


func _play_voicemail() -> void:
	# Click first
	_player.stream = _voicemail_click
	_player.volume_db = -2.0
	_player.play()
	# Then the tone ~0.15s later
	get_tree().create_timer(0.15).timeout.connect(func() -> void:
		_voicemail_player.stream = _voicemail_tone
		_voicemail_player.volume_db = 4.0
		_voicemail_player.play()
	)
	# Fade in the label
	var t := create_tween()
	t.tween_property(_voicemail_label, "modulate:a", 1.0, 1.2)


func _start_counter() -> void:
	# Hide voicemail label
	var t := create_tween()
	t.tween_property(_voicemail_label, "modulate:a", 0.0, 0.4)
	# Show the counter (already tweening in _process)
	_counter_label.modulate.a = 1.0
	# Show the dim "UNCLE NADEEM" sub-label with a slow fade-in
	_counter_sub_label.modulate.a = 1.0


func _tick_counter(t: float) -> void:
	# Map 0..8s -> 1..47 calls
	var v: int = clampi(int(round(lerpf(1.0, 47.0, clampf(t / 8.0, 0.0, 1.0)))), 1, 47)
	_counter_label.text = "MISSED CALL  %d" % v


func _start_engine() -> void:
	# Hide the counter + sub-label together.
	var t := create_tween()
	t.set_parallel(true)
	t.tween_property(_counter_label, "modulate:a", 0.0, 0.4)
	t.tween_property(_counter_sub_label, "modulate:a", 0.0, 0.4)
	# Engine start as ambient
	_ambient_drone.stream = _engine_start
	_ambient_drone.volume_db = -30.0
	_ambient_drone.play()


func _drive_engine() -> void:
	# Engine driving replaces the start tone after it finishes (~1.4s)
	_ambient_drone.stream = _engine_drive
	_ambient_drone.volume_db = -8.0
	_ambient_drone.play()


func _show_exterior() -> void:
	# Stop the engine drone, fade it out
	_ambient_drone.volume_db = -28.0
	# Stop the engine after a small fade
	get_tree().create_timer(1.5).timeout.connect(func() -> void:
		if _ambient_drone.playing:
			_ambient_drone.stop()
	)
	# Reveal the exterior control, fade it in, fade the message in
	var ext := get_node_or_null("Exterior")
	if ext:
		ext.visible = true
		var t := create_tween()
		t.set_parallel(true)
		t.tween_property(ext, "modulate:a", 1.0, 1.2)
		t.tween_property(_bg, "color:a", 0.0, 1.2)
		t.tween_property(_message_label, "modulate:a", 1.0, 1.2).set_delay(0.8)
	else:
		# Fallback: just fade the message in over black
		var t := create_tween()
		t.tween_property(_message_label, "modulate:a", 1.0, 1.0).set_delay(0.4)


func _fade_to_black() -> void:
	# Fade out the message + exterior, fade in the black
	var t := create_tween()
	t.set_parallel(true)
	var ext := get_node_or_null("Exterior")
	if ext:
		t.tween_property(ext, "modulate:a", 0.0, 0.6)
	t.tween_property(_message_label, "modulate:a", 0.0, 0.6)
	t.tween_property(_bg, "color:a", 1.0, 0.6)


func _show_interior_spawn() -> void:
	# Black again; the house scene will fade back in. We just keep this bg for
	# a 1.0s hold, then signal finish so the loader can swap scenes.
	pass


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and (event as InputEventMouseButton).pressed:
		_finish_intro()
	elif event is InputEventScreenTouch and (event as InputEventScreenTouch).pressed:
		_finish_intro()

func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel") or event.is_action_pressed("interact") or (event is InputEventKey and event.pressed and (event.physical_keycode == KEY_SPACE or event.physical_keycode == KEY_ENTER)):
		_finish_intro()

func _finish_intro() -> void:
	intro_finished.emit()
	queue_free()