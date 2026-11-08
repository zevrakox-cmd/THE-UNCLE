extends Node
## FirstMoments — eight small one-shot cinematic beats the FIRST TIME the
## player encounters a familiar verb. These are the tiny "the game
## acknowledges you" beats that make a horror title feel hand-crafted.
##
## Unlike the larger Cutscenes orchestrator, these are *subtle* — short
## (0.5–1.6s), procedural, no scripted assets, no narrating voice. They
## read as "the world reacting to the player" rather than "a cutscene played".
##
## Beats (in canonical order):
##   1. First photo examined     — the viewfinder zooms slowly (0.8s)
##   2. First tape picked up     — a brief VHS-insert ribbon slides onto
##                                  screen (1.0s)
##   3. First door opened        — the player's view drops to the hand
##                                  on the door + a creak (0.6s)
##   4. First flashlight toggle  — the beam sweeps left-to-right (1.2s)
##   5. First clock glance       — the night-clock time string pauses
##                                  briefly then resumes (0.7s)
##   6. First landline ring      — a "flinch" camera kick + red border
##                                  pulse (0.4s)
##   7. First TV turn-on         — frame-in noise then content overlay
##                                  (1.0s, gated by the existing TV build
##                                  so it doesn't stomp the CRT overlay)
##   8. First chair sit          — a subtle "settle" hush + slow breath
##                                  tween on the camera (0.9s)
##
## Public API (called from existing scripts via Game.get_first_moments()):
##   - notify_photo_examined(photo_node)
##   - notify_tape_picked_up(tape_node)
##   - notify_door_opened(door_node)
##   - notify_flashlight_toggled(is_on)
##   - notify_clock_glanced()
##   - notify_phone_ring()
##   - notify_tv_turned_on()
##   - notify_chair_sat()
##
## All beats are one-shot per run; reset_run() clears the flags so a fresh
## run gets the beats again. We deliberately do NOT stash per-beat tween
## refs — each beat is short enough that two beats stacking is fine, and
## the beats gate on `_ui_busy()` so notes/pause/etc. take priority.

# --- One-shot flags ---------------------------------------------------------
var _fired_photo: bool = false
var _fired_tape: bool = false
var _fired_door: bool = false
var _fired_flashlight: bool = false
var _fired_clock: bool = false
var _fired_phone: bool = false
var _fired_tv: bool = false
var _fired_chair: bool = false

# Saved Night baseline so we can pause + restore Night.running around the
# clock-glance beat without stomping the autoload's lifecycle.
var _night_was_running: bool = true

# Cached snapshot of the player's camera for the flashlight-beam sweep +
# chair-settle beats. We don't keep the Camera3D in a long-lived field —
# we look it up at fire time.

# Constants kept on the class (not per-beat) so they're easy to tune in
# one place if the timing reads too fast / slow.
const PHOTO_ZOOM_DURATION := 0.8
const TAPE_INSERT_DURATION := 1.0
const DOOR_LOOK_DURATION := 0.6
const FLASHLIGHT_SWEEP_DURATION := 1.2
const CLOCK_PAUSE_DURATION := 0.7
const PHONE_FLINCH_DURATION := 0.4
const TV_TURN_ON_DURATION := 1.0
const CHAIR_RELAX_DURATION := 0.9


func _ready() -> void:
	# Cuts tick under pause / UI so the photo + door beats don't fight an
	# open note. Same pattern as the existing cinematic_* nodes.
	process_mode = Node.PROCESS_MODE_ALWAYS


# --- Reset (called by game_manager.reset_run) -------------------------------
func reset_run() -> void:
	_fired_photo = false
	_fired_tape = false
	_fired_door = false
	_fired_flashlight = false
	_fired_clock = false
	_fired_phone = false
	_fired_tv = false
	_fired_chair = false
	# Restore Night if a previous run died mid-clock-pause.
	if Night and not _night_was_running:
		Night.running = true
		_night_was_running = true


# --- UI-busy gate (reused from the same idea in cutscenes.gd) --------------
func _ui_busy() -> bool:
	if Game and Game.has_method("is_ui_open") and Game.is_ui_open():
		return true
	return false


# =============================================================================
# 1. FIRST PHOTO EXAMINED
# =============================================================================
## Trigger: family_photo.gd calls notify_photo_examined() inside _show_photo.
## Beat: a slow zoom into the photo overlay — we nudge the existing
##       viewfinder's modulate scale from 0.85 to 1.0 over PHOTO_ZOOM_DURATION.
##       Reads as "you're leaning closer to the photo."
## Length: 0.8s.
func notify_photo_examined(photo_node: Node = null) -> void:
	if _fired_photo or _ui_busy():
		return
	_fired_photo = true
	_run_photo_zoom()


func _run_photo_zoom() -> void:
	# We don't rebuild the photo overlay (family_photo.gd owns it). Instead
	# we add a thin vignette that scales from 1.18 -> 1.0 in 0.8s while
	# fading from 0.6 alpha to 0.0. Reads as "the photo pulled into focus".
	if Game == null:
		return
	var ui := Game.get("_ui") as CanvasLayer
	if ui == null:
		return
	var zoom_rect := ColorRect.new()
	zoom_rect.color = Color(0.05, 0.02, 0.0, 0.0)
	zoom_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	zoom_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	zoom_rect.pivot_offset = Vector2(640.0, 360.0)
	zoom_rect.scale = Vector2(1.18, 1.18)
	ui.add_child(zoom_rect)
	var t := create_tween()
	t.set_parallel(true)
	t.tween_property(zoom_rect, "scale", Vector2(1.0, 1.0), PHOTO_ZOOM_DURATION) \
		.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	t.tween_property(zoom_rect, "color:a", 0.55, PHOTO_ZOOM_DURATION * 0.4)
	t.chain().tween_property(zoom_rect, "color:a", 0.0, PHOTO_ZOOM_DURATION * 0.6)
	t.tween_callback(func() -> void:
		if is_instance_valid(zoom_rect):
			zoom_rect.queue_free()
	)


# =============================================================================
# 2. FIRST TAPE PICKED UP
# =============================================================================
## Trigger: tape_pickup.gd calls notify_tape_picked_up() inside interact().
## Beat: a "VHS insert" feel — a thin horizontal ribbon slides in from the
##       bottom (gold-bronze), holds, slides out — reading as the cassette
##       being inserted into the TV slot above.
## Length: 1.0s.
func notify_tape_picked_up(tape_node: Node = null) -> void:
	if _fired_tape or _ui_busy():
		return
	_fired_tape = true
	_run_tape_insert(tape_node)


func _run_tape_insert(tape_node: Node) -> void:
	if Game == null:
		return
	var ui := Game.get("_ui") as CanvasLayer
	if ui == null:
		return
	var ribbon := ColorRect.new()
	ribbon.color = Color(0.85, 0.65, 0.32, 0.95)
	ribbon.set_anchors_preset(Control.PRESET_CENTER)
	ribbon.offset_left = -260.0
	ribbon.offset_right = 260.0
	ribbon.offset_top = -22.0
	ribbon.offset_bottom = 22.0
	ribbon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ribbon.modulate.a = 0.0
	# Slot-in from below the screen (position offset), settle, slide out.
	ribbon.position.y += 220.0
	ui.add_child(ribbon)
	var t := create_tween()
	t.tween_property(ribbon, "modulate:a", 1.0, 0.12)
	t.parallel().tween_property(ribbon, "position:y", ribbon.position.y - 220.0, 0.35) \
		.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	t.tween_interval(0.35)
	t.tween_property(ribbon, "modulate:a", 0.0, 0.25)
	t.tween_callback(func() -> void:
		if is_instance_valid(ribbon):
			ribbon.queue_free()
	)


# =============================================================================
# 3. FIRST DOOR OPENED
# =============================================================================
## Trigger: door.gd calls notify_door_opened() the first time is_open flips
##       to true on a regular door (not front_door — the chain-break
##       cinematic owns that one).
## Beat: a small downward camera tilt on the player's Head + a procedural
##       creak SFX — reads as "you put your hand on the door and pushed."
## Length: 0.6s.
func notify_door_opened(door_node: Node = null) -> void:
	if _fired_door or _ui_busy():
		return
	_fired_door = true
	_run_door_look(door_node)


func _run_door_look(door_node: Node) -> void:
	# Brief camera tilt on the player's Head.
	var player := Game.player if Game else null
	if player:
		var head: Node3D = player.get_node_or_null("Head") as Node3D
		if head:
			var pitch_initial: float = head.rotation.x
			var t := create_tween()
			t.tween_property(head, "rotation:x", pitch_initial - 0.18, DOOR_LOOK_DURATION * 0.5) \
				.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
			t.tween_property(head, "rotation:x", pitch_initial, DOOR_LOOK_DURATION * 0.5) \
				.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
	# Procedural creak — same approach landline_cinematic uses: build a
	# short AudioStreamWAV and route through Audio.play_sfx().
	_play_creak_sfx()


func _play_creak_sfx() -> void:
	# Short wood-creak burst: 0.25s, amplitude-modulated noise, mid pitched.
	var sr := 22050
	var dur := 0.25
	var n := int(sr * dur)
	var data := PackedByteArray()
	data.resize(n * 2)
	for i in range(n):
		var t: float = float(i) / sr
		# Envelope: fast attack, slower decay.
		var env: float = clampf(t / 0.04, 0.0, 1.0) * exp(-t * 6.0)
		var wn: float = (randf() * 2.0 - 1.0) * env
		var v: int = int(clampf(wn * 0.5, -1.0, 1.0) * 32767.0)
		data[i * 2] = v & 0xFF
		data[i * 2 + 1] = (v >> 8) & 0xFF
	var stream := AudioStreamWAV.new()
	stream.format = AudioStreamWAV.FORMAT_16_BITS
	stream.mix_rate = sr
	stream.data = data
	if Audio:
		Audio.play_sfx(stream, -6.0)


# =============================================================================
# 4. FIRST FLASHLIGHT TOGGLE
# =============================================================================
## Trigger: player_controller._toggle_flashlight() calls
##       notify_flashlight_toggled(is_on) so we can react the first time
##       the player uses the light. We only fire on is_on=true (the
##       "I turned the flashlight on for the first time" moment).
## Beat: a slow left-to-right sweep of the flashlight beam — implemented
##       as a small yaw nudge on the player's Head, so the spotlight on
##       the flashlight mesh sweeps with the camera.
## Length: 1.2s.
func notify_flashlight_toggled(is_on: bool) -> void:
	if not is_on:
		return
	if _fired_flashlight or _ui_busy():
		return
	_fired_flashlight = true
	_run_flashlight_sweep()


func _run_flashlight_sweep() -> void:
	var player := Game.player if Game else null
	if player == null:
		return
	var head: Node3D = player.get_node_or_null("Head") as Node3D
	if head == null:
		return
	var t := create_tween()
	t.tween_property(head, "rotation:y", -0.18, FLASHLIGHT_SWEEP_DURATION * 0.33) \
		.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	t.tween_property(head, "rotation:y", 0.18, FLASHLIGHT_SWEEP_DURATION * 0.33) \
		.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	t.tween_property(head, "rotation:y", 0.0, FLASHLIGHT_SWEEP_DURATION * 0.34) \
		.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	# A tiny heartbeat-style audio cue so the player *hears* the light
	# click into the dark — 0.08s low thump on the SFX bus.
	_play_sweep_thump()


func _play_sweep_thump() -> void:
	var sr := 22050
	var dur := 0.18
	var n := int(sr * dur)
	var data := PackedByteArray()
	data.resize(n * 2)
	for i in range(n):
		var t: float = float(i) / sr
		# 60Hz-ish thump with a touch of noise — feels like a deep click.
		var env: float = clampf(t / 0.01, 0.0, 1.0) * exp(-t * 18.0)
		var thump: float = sin(t * TAU * 60.0) * env
		var noise: float = (randf() * 2.0 - 1.0) * 0.15 * env
		var v: int = int(clampf(thump + noise, -1.0, 1.0) * 32767.0)
		data[i * 2] = v & 0xFF
		data[i * 2 + 1] = (v >> 8) & 0xFF
	var stream := AudioStreamWAV.new()
	stream.format = AudioStreamWAV.FORMAT_16_BITS
	stream.mix_rate = sr
	stream.data = data
	if Audio:
		Audio.play_sfx(stream, -4.0)


# =============================================================================
# 5. FIRST CLOCK GLANCE
# =============================================================================
## Trigger: night_clock HUD is the only clock face the player ever sees
##       during play. The HUD rebuilds every frame; we use a one-shot
##       helper called by game_manager._on_phase_changed (the FIRST phase
##       change of a run = "the player just noticed the clock changed")
##       OR via notify_clock_glanced() if a future interaction drives it.
## Beat: the night-clock's running flag pauses for CLOCK_PAUSE_DURATION so
##       the time string freezes, then resumes. Reads as "time held its
##       breath for a second."
## Length: 0.7s.
func notify_clock_glanced() -> void:
	if _fired_clock or _ui_busy():
		return
	if Night == null:
		return
	_fired_clock = true
	_night_was_running = Night.running
	Night.running = false
	# A faint cyan rim lights up around the HUD clock — we add a thin
	# centered ColorRect that's visible only for the pause duration.
	_run_clock_pause()


func _run_clock_pause() -> void:
	if Game == null:
		return
	var ui := Game.get("_ui") as CanvasLayer
	if ui == null:
		return
	# Find the night-clock HUD label. It's a child of Game._ui; we look
	# for any Label whose text starts with a digit and contains "AM".
	var found: Label = null
	for child in ui.get_children():
		if child is Label:
			var lbl := child as Label
			var t: String = lbl.text
			if t.length() > 0 and (t.ends_with("AM") or t.ends_with("PM")):
				found = lbl
				break
	# Fallback: a full-screen cool-blue rim if we couldn't find the label.
	if found == null:
		var rim := ColorRect.new()
		rim.color = Color(0.2, 0.35, 0.5, 0.0)
		rim.set_anchors_preset(Control.PRESET_FULL_RECT)
		rim.mouse_filter = Control.MOUSE_FILTER_IGNORE
		ui.add_child(rim)
		var t := create_tween()
		t.tween_property(rim, "color:a", 0.18, CLOCK_PAUSE_DURATION * 0.5)
		t.tween_interval(CLOCK_PAUSE_DURATION * 0.2)
		t.tween_property(rim, "color:a", 0.0, CLOCK_PAUSE_DURATION * 0.5)
		t.tween_callback(func() -> void:
			if is_instance_valid(rim):
				rim.queue_free()
		)
	else:
		# Pulse the existing label's font color from normal to cyan and back.
		var base_color: Color = found.get_theme_color("font_color")
		var cyan := Color(0.5, 0.85, 1.0)
		var t := create_tween()
		t.tween_property(found, "modulate", Color(0.7, 1.0, 1.1, 1.0), CLOCK_PAUSE_DURATION * 0.4)
		t.tween_interval(CLOCK_PAUSE_DURATION * 0.3)
		t.tween_property(found, "modulate", Color(1, 1, 1, 1), CLOCK_PAUSE_DURATION * 0.3)
	# Schedule the resume.
	get_tree().create_timer(CLOCK_PAUSE_DURATION).timeout.connect(func() -> void:
		if Night:
			Night.running = _night_was_running
	)


# =============================================================================
# 6. FIRST LANDLINE RING
# =============================================================================
## Trigger: landline.gd calls notify_phone_ring() inside _start_ringing().
## Beat: a sharp "flinch" — camera kick + red border flash + a brief
##       voice-pitch spike so the heartbeat punches.
## Length: 0.4s.
func notify_phone_ring() -> void:
	if _fired_phone or _ui_busy():
		return
	_fired_phone = true
	_run_phone_flinch()


func _run_phone_flinch() -> void:
	# 1. Camera kick on the player Head.
	var player := Game.player if Game else null
	if player:
		var head: Node3D = player.get_node_or_null("Head") as Node3D
		if head:
			var pitch_initial: float = head.rotation.x
			var yaw_initial: float = head.rotation.y
			var t := create_tween()
			t.set_parallel(true)
			t.tween_property(head, "rotation:x", pitch_initial + 0.08, PHONE_FLINCH_DURATION * 0.3) \
				.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
			t.tween_property(head, "rotation:y", yaw_initial - 0.05, PHONE_FLINCH_DURATION * 0.3) \
				.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
			# Restore on a separate, sequential tween.
			var restore := create_tween()
			restore.set_parallel(true)
			restore.tween_property(head, "rotation:x", pitch_initial, PHONE_FLINCH_DURATION * 0.7) \
				.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
			restore.tween_property(head, "rotation:y", yaw_initial, PHONE_FLINCH_DURATION * 0.7) \
				.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	# 2. Red border flash overlay.
	if Game:
		var ui := Game.get("_ui") as CanvasLayer
		if ui:
			var ring := ColorRect.new()
			ring.name = "PhoneFlinchRing"
			ring.color = Color(0.85, 0.08, 0.05, 0.0)
			ring.set_anchors_preset(Control.PRESET_FULL_RECT)
			ring.mouse_filter = Control.MOUSE_FILTER_IGNORE
			ui.add_child(ring)
			var t := create_tween()
			t.tween_property(ring, "color:a", 0.55, PHONE_FLINCH_DURATION * 0.25)
			t.tween_property(ring, "color:a", 0.0, PHONE_FLINCH_DURATION * 0.75)
			t.tween_callback(func() -> void:
				if is_instance_valid(ring):
					ring.queue_free()
			)
	# 3. Voice (heartbeat) pitch spike.
	if Audio:
		Audio.set_voice_pitch(1.25)
		get_tree().create_timer(PHONE_FLINCH_DURATION).timeout.connect(func() -> void:
			if Audio:
				Audio.set_voice_pitch(1.0)
		)


# =============================================================================
# 7. FIRST TV TURN-ON
# =============================================================================
## Trigger: tv.gd calls notify_tv_turned_on() inside _play_tape_on_tv.
##       We intentionally don't stomp on the TV's own CRT overlay build —
##       the CRT frame + body typewriter is the player's primary experience.
##       Our beat is a SHORT pre-overlay: 0.4s of scanline-static that
##       the TV then builds on top of.
## Length: 1.0s (mostly overlap with the TV's own static phase).
func notify_tv_turned_on() -> void:
	if _fired_tv or _ui_busy():
		return
	_fired_tv = true
	_run_tv_static_settle()


func _run_tv_static_settle() -> void:
	# Drop room ambient briefly so the static reads louder; restore after.
	var ambient_idx: int = AudioServer.get_bus_index("Ambient")
	var prev_db: float = 0.0
	if ambient_idx != -1:
		prev_db = AudioServer.get_bus_volume_db(ambient_idx)
		AudioServer.set_bus_volume_db(ambient_idx, prev_db - 4.0)
	get_tree().create_timer(TV_TURN_ON_DURATION).timeout.connect(func() -> void:
		if ambient_idx != -1:
			AudioServer.set_bus_volume_db(ambient_idx, prev_db)
	)
	# A faint warm-amber tint sweeps across the screen so the player sees
	# the room react to the TV turning on.
	if Game:
		var ui := Game.get("_ui") as CanvasLayer
		if ui:
			var tint := ColorRect.new()
			tint.color = Color(0.55, 0.4, 0.2, 0.0)
			tint.set_anchors_preset(Control.PRESET_FULL_RECT)
			tint.mouse_filter = Control.MOUSE_FILTER_IGNORE
			ui.add_child(tint)
			var t := create_tween()
			t.tween_property(tint, "color:a", 0.18, TV_TURN_ON_DURATION * 0.4)
			t.tween_interval(TV_TURN_ON_DURATION * 0.2)
			t.tween_property(tint, "color:a", 0.0, TV_TURN_ON_DURATION * 0.4)
			t.tween_callback(func() -> void:
				if is_instance_valid(tint):
					tint.queue_free()
			)


# =============================================================================
# 8. FIRST CHAIR SIT
# =============================================================================
## Trigger: dinner_chair.gd calls notify_chair_sat() inside interact() so we
##       know the moment the player sits down for the first time.
## Beat: the camera drops slightly + a "settle" tween on the camera's
##       vertical position so the player *feels* the chair accept their
##       weight. Combined with a soft exhale-like low SFX.
## Length: 0.9s.
func notify_chair_sat(chair_node: Node = null) -> void:
	if _fired_chair or _ui_busy():
		return
	_fired_chair = true
	_run_chair_relax(chair_node)


func _run_chair_relax(chair_node: Node) -> void:
	var player := Game.player if Game else null
	if player == null:
		return
	var head: Node3D = player.get_node_or_null("Head") as Node3D
	if head:
		var pitch_initial: float = head.rotation.x
		var t := create_tween()
		t.tween_property(head, "rotation:x", pitch_initial + 0.12, CHAIR_RELAX_DURATION * 0.45) \
			.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
		t.tween_property(head, "rotation:x", pitch_initial + 0.06, CHAIR_RELAX_DURATION * 0.55) \
			.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	# Soft exhale: short low-frequency noise burst with slow envelope.
	_play_relax_sfx()


func _play_relax_sfx() -> void:
	var sr := 22050
	var dur := 0.6
	var n := int(sr * dur)
	var data := PackedByteArray()
	data.resize(n * 2)
	var prev: float = 0.0
	for i in range(n):
		var t: float = float(i) / sr
		# Long swell: 0.3s attack, 0.3s decay. Low-passed noise for a
		# warm "settling" feel — like the house exhaling.
		var env: float = sin(clampf(t / 0.3, 0.0, 1.0) * PI * 0.5) * clampf(1.0 - t / dur, 0.0, 1.0)
		var wn: float = (randf() * 2.0 - 1.0) * env * 0.4
		prev = prev + 0.08 * (wn - prev)
		var v: int = int(clampf(prev, -1.0, 1.0) * 32767.0)
		data[i * 2] = v & 0xFF
		data[i * 2 + 1] = (v >> 8) & 0xFF
	var stream := AudioStreamWAV.new()
	stream.format = AudioStreamWAV.FORMAT_16_BITS
	stream.mix_rate = sr
	stream.data = data
	if Audio:
		Audio.play_sfx(stream, -8.0)