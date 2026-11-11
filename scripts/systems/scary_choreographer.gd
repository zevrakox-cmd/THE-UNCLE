extends Node

## Scary Choreographer (autoload-like helper, NOT registered as autoload).
##
## Handles the cinematic ACT title cards at every Night.phase_changed transition.
## Cards:
##   ACT_1 — ARRIVAL        (white on black, slow fade in/out)
##   ACT_2 — THE HOUSE      (yellow, slight flicker)
##   HE KNOWS               (red, glitchy)
##   THE DOOR               (red, slow)
## Each card shows for 4 seconds with a 1-second stinger sound (using the
## existing audio_manager API).
##
## This node is *not* registered as an autoload. It is instantiated by
## scripts/systems/game_manager.gd on first phase change, lives in the Game
## tree, and stays around for the whole run.

const PHASE_CARDS := {
	0: {  # Night.Phase.ACT_1
		"text": "ACT 1 — ARRIVAL",
		"color": Color(0.95, 0.95, 0.92),
		"shadow": Color(0.0, 0.0, 0.0),
		"style": "fade",
	},
	1: {  # Night.Phase.ACT_2
		"text": "ACT 2 — THE HOUSE",
		"color": Color(1.0, 0.85, 0.4),
		"shadow": Color(0.1, 0.05, 0.0),
		"style": "flicker",
	},
	2: {  # Night.Phase.ACT_3
		"text": "HE KNOWS",
		"color": Color(0.95, 0.15, 0.1),
		"shadow": Color(0.2, 0.0, 0.0),
		"style": "glitch",
	},
	3: {  # Night.Phase.ACT_4
		"text": "THE DOOR",
		"color": Color(0.85, 0.1, 0.08),
		"shadow": Color(0.1, 0.0, 0.0),
		"style": "slow",
	},
}

const CARD_DURATION := 4.0
const STINGER_VOLUME := 2.0

var _card_layer: CanvasLayer = null
var _card_bg: ColorRect = null
var _card_text: Label = null
var _card_visible: bool = false
var _showing: bool = false
var _t: float = 0.0
var _style: String = ""
var _phase: int = -1
var _stinger_done: bool = false
var _last_wall_usec: int = 0
var _freeze_owned: bool = false
var _before_freeze_scale: float = 1.0


func _ready() -> void:
	# Stay alive for the whole run, but only render when needed.
	process_mode = Node.PROCESS_MODE_ALWAYS
	_build_card()
	set_process(true)


func _build_card() -> void:
	_card_layer = CanvasLayer.new()
	_card_layer.layer = 120  # above world UI (100), below intro (200)
	_card_layer.visible = false
	add_child(_card_layer)

	_card_bg = ColorRect.new()
	_card_bg.color = Color(0, 0, 0, 1.0)
	_card_bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	_card_bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_card_layer.add_child(_card_bg)

	_card_text = Label.new()
	_card_text.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_card_text.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_card_text.set_anchors_preset(Control.PRESET_CENTER)
	_card_text.offset_left = -600.0
	_card_text.offset_right = 600.0
	_card_text.offset_top = -60.0
	_card_text.offset_bottom = 60.0
	_card_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_card_text.add_theme_font_size_override("font_size", 64)
	_card_layer.add_child(_card_text)


## Called by Game.on_phase_changed whenever Night fires phase_changed.
func show_for_phase(phase: int) -> void:
	if phase < 0 or phase > 3:
		return  # ignore MORNING; ending card is handled elsewhere
	if _showing:
		return  # don't overlap
	var info: Dictionary = PHASE_CARDS.get(phase, {})
	if info.is_empty():
		return
	_phase = phase
	_style = info.get("style", "fade")
	_card_text.text = info.get("text", "")
	_card_text.add_theme_color_override("font_color", info.get("color", Color.WHITE))
	_card_text.add_theme_color_override("font_shadow_color", info.get("shadow", Color.BLACK))
	_card_text.add_theme_constant_override("shadow_offset_x", 4)
	_card_text.add_theme_constant_override("shadow_offset_y", 4)
	# Slight size variation per style
	match _style:
		"fade":
			_card_text.add_theme_font_size_override("font_size", 72)
		"flicker":
			_card_text.add_theme_font_size_override("font_size", 64)
		"glitch":
			_card_text.add_theme_font_size_override("font_size", 84)
			_card_text.add_theme_constant_override("shadow_offset_x", 6)
		"slow":
			_card_text.add_theme_font_size_override("font_size", 56)
	_showing = true
	_t = 0.0
	_stinger_done = false
	_card_layer.visible = true
	_card_bg.color.a = 0.0
	_card_text.modulate.a = 0.0


func _process(delta: float) -> void:
	# PROCESS_MODE_ALWAYS bypasses SceneTree.pause, not Engine.time_scale.
	# A freeze must finish using real elapsed time even when scaled delta is 0.
	var now := Time.get_ticks_usec()
	var wall_delta := float(now - _last_wall_usec) / 1000000.0 if _last_wall_usec > 0 else delta
	_last_wall_usec = now
	if get_tree().paused:
		return
	if _freeze_owned:
		delta = wall_delta
	if _showing:
		_t += delta
		# Stinger once, after a brief delay
		if not _stinger_done and _t >= 0.05:
			_stinger_done = true
			Audio.play_stinger(null, STINGER_VOLUME)
		match _style:
			"fade":
				_tick_fade(delta)
			"flicker":
				_tick_flicker(delta)
			"glitch":
				_tick_glitch(delta)
			"slow":
				_tick_slow(delta)
		# Auto-end after the full duration
		if _t >= CARD_DURATION:
			_finish()
	# --- Between-acts transition beats ---------------------------------------
	# Each beat is independent — multiple can be running at once only if
	# a prior beat hasn't finished (shouldn't happen in production but the
	# guards handle it). Tick order matches declaration order so the beat
	# that started first finishes first.
	if _act12_active:
		_tick_act1_to_act2(delta)
	if _act23_active:
		_tick_act2_to_act3(delta)
	if _act34_active:
		_tick_act3_to_act4(delta)
	if _act4m_active:
		_tick_act4_to_morning(delta)
	if _midnight_active:
		_tick_midnight(delta)
	# --- Midnight polling -----------------------------------------------------
	# Fire once per run when the displayed clock crosses 3:33 AM. Polling is
	# cheap (one string parse) and avoids needing a signal from Night.
	if not _midnight_arm_fired:
		_check_midnight()


func _tick_fade(delta: float) -> void:
	# Fade in (0..0.8s) -> hold (0.8..3.0s) -> fade out (3.0..4.0s)
	if _t < 0.8:
		var k: float = clampf(_t / 0.8, 0.0, 1.0)
		_card_bg.color.a = k
		_card_text.modulate.a = k
	elif _t < 3.0:
		_card_bg.color.a = 1.0
		_card_text.modulate.a = 1.0
	else:
		var k: float = clampf((_t - 3.0) / 1.0, 0.0, 1.0)
		_card_bg.color.a = 1.0 - k
		_card_text.modulate.a = 1.0 - k


func _tick_flicker(delta: float) -> void:
	# Yellow card with a quick flicker before settling.
	if _t < 0.6:
		var k: float = clampf(_t / 0.6, 0.0, 1.0)
		# Quick flicker: multiply by a square wave that smooths to k
		var flicker: float = 0.5 + 0.5 * (1.0 if fmod(_t * 14.0, 1.0) < 0.7 else 0.0)
		_card_bg.color.a = k
		_card_text.modulate.a = k * flicker
	elif _t < 3.0:
		# Occasional micro-flicker during the hold
		var micro: float = 0.85 + 0.15 * (1.0 if randf() < 0.9 else 0.0)
		_card_bg.color.a = 1.0
		_card_text.modulate.a = 1.0 * micro
	else:
		var k: float = clampf((_t - 3.0) / 1.0, 0.0, 1.0)
		_card_bg.color.a = 1.0 - k
		_card_text.modulate.a = 1.0 - k


func _tick_glitch(delta: float) -> void:
	# Red, jittery text — the position shifts a few pixels occasionally.
	if _t < 0.4:
		var k: float = clampf(_t / 0.4, 0.0, 1.0)
		_card_bg.color.a = k
		_card_text.modulate.a = k
	elif _t < 3.0:
		_card_bg.color.a = 1.0
		_card_text.modulate.a = 1.0
		# Random jitter on offset (more frequent + bigger during the hold)
		if randf() < 0.25:
			var jx: float = randf_range(-12.0, 12.0)
			var jy: float = randf_range(-6.0, 6.0)
			_card_text.position = Vector2(jx, jy)
		else:
			_card_text.position = Vector2(0, 0)
		# Occasional color flash: briefly shift toward bright red, then back.
		if randf() < 0.07:
			_card_text.add_theme_color_override("font_color", Color(1.0, 0.5, 0.4))
		else:
			_card_text.add_theme_color_override("font_color", Color(0.95, 0.15, 0.1))
	else:
		_card_text.position = Vector2(0, 0)
		var k: float = clampf((_t - 3.0) / 1.0, 0.0, 1.0)
		_card_bg.color.a = 1.0 - k
		_card_text.modulate.a = 1.0 - k


func _tick_slow(delta: float) -> void:
	# Slow, ominous — long fade in, long fade out.
	if _t < 1.4:
		var k: float = clampf(_t / 1.4, 0.0, 1.0)
		_card_bg.color.a = k
		_card_text.modulate.a = k
	elif _t < 2.6:
		_card_bg.color.a = 1.0
		_card_text.modulate.a = 1.0
	else:
		var k: float = clampf((_t - 2.6) / 1.4, 0.0, 1.0)
		_card_bg.color.a = 1.0 - k
		_card_text.modulate.a = 1.0 - k


func _finish() -> void:
	_showing = false
	_card_layer.visible = false
	_card_bg.color.a = 0.0
	_card_text.modulate.a = 0.0
	_card_text.position = Vector2.ZERO
	_phase = -1
	_style = ""


func is_showing() -> bool:
	return _showing


# =============================================================================
# ACT TRANSITIONS (between-acts moments)
# =============================================================================
# Five distinct "between acts" beats fired by game_manager.gd on every phase
# boundary. Each beat is a self-contained coroutine that ticks via _process()
# while its _transition flag is set; finish() returns the choreographer to
# its idle state and clears the flag.
#
#   1) Act 1 -> Act 2   : 1s freeze, one loud "tick", then resume with
#                          humming now audible
#   2) Act 2 -> Act 3   : lights flicker in sequence (entry -> dining ->
#                          living -> kitchen -> bathroom), each delayed 0.5s
#   3) Act 3 -> Act 4   : the dining room chair slides back by itself with a
#                          creak (sliding toward the table, 1.5s)
#   4) Act 4 -> Morning : everything brightens at once, a rooster crows in
#                          the distance (procedural crow + warm light flood)
#   5) Midnight moment  : at exactly 3:33 AM, a single soft chime, all
#                          clocks chime in unison, then silence (driven by
#                          _check_midnight() polling the night clock)

const TRANS_FADE_T := 0.15  # small fade-in / fade-out around audio cues
const FROZEN_SLOWMO := 0.0  # Time.time_scale value during the freeze beat

# Act 1 -> Act 2 state ---------------------------------------------------
var _act12_active: bool = false
var _act12_t: float = 0.0
const ACT12_FREEZE_DUR := 1.0  # seconds — frozen beat
const ACT12_RESUME_DUR := 0.6  # seconds — fade-in of humming post-freeze
var _act12_tick_fired: bool = false
var _act12_hum_started: bool = false

# Act 2 -> Act 3 state (room flicker chain) ------------------------------
var _act23_active: bool = false
var _act23_t: float = 0.0
# Each room has its 0.5s flicker window; the chain runs them back-to-back so
# the whole beat lasts 5 * 0.5 = 2.5s (plus a 0.15s tail).
const ACT23_ROOMS := [
	"Entry",  # entryway / porch
	"Dining", # dining room
	"Living", # living room
	"Kitchen",# kitchen
	"Bathroom", # bathroom
]
var _act23_room_index: int = -1
const ACT23_STEP_DELAY := 0.5  # 0.5s delay between consecutive room flickers
const ACT23_FLICKER_DUR := 0.45  # each room's individual flicker burst

# Act 3 -> Act 4 state (chair slides back) --------------------------------
var _act34_active: bool = false
var _act34_t: float = 0.0
var _act34_chair: Node3D = null
var _act34_chair_start_pos: Vector3 = Vector3.ZERO
var _act34_chair_target_pos: Vector3 = Vector3.ZERO
var _act34_creak_fired: bool = false
const ACT34_SLIDE_DUR := 1.5  # seconds — how long the chair takes to slide
const ACT34_SLIDE_BACK := 0.6  # metres — how far the chair moves back

# Act 4 -> Morning state (brighten + rooster) ---------------------------
var _act4m_active: bool = false
var _act4m_t: float = 0.0
const ACT4M_BRIGHT_DUR := 2.0  # seconds — full house lighten
const ACT4M_CROW_AT := 0.5     # crow fires halfway through the brighten

# Midnight (3:33 AM) state -------------------------------------------------
var _midnight_active: bool = false
var _midnight_t: float = 0.0
var _midnight_arm_fired: bool = false  # gates a one-shot per phase
var _midnight_prev_min: int = -1
const MIDNIGHT_HOUR := 3
const MIDNIGHT_MINUTE := 33


## Public entry — Act 1 -> Act 2 transition. Called from Game.on_phase_changed
## when Night.phase transitions to ACT_2. Safe to call when the
## choreographer is busy; previous beats are cancelled.
func trigger_act1_to_act2() -> void:
	_cancel_transitions()
	_act12_active = true
	_act12_t = 0.0
	_act12_tick_fired = false
	_act12_hum_started = false


## Public entry — Act 2 -> Act 3. Starts the 5-room flicker chain.
func trigger_act2_to_act3() -> void:
	_cancel_transitions()
	_act23_active = true
	_act23_t = 0.0
	_act23_room_index = -1


## Public entry — Act 3 -> Act 4. Slides the dining chair back + creak.
## The chair node is looked up from the live scene by name (and also via the
## "dinner_chair" group) so the beat works no matter where the node lives.
func trigger_act3_to_act4() -> void:
	_cancel_transitions()
	_act34_active = true
	_act34_t = 0.0
	_act34_chair = _find_dining_chair()
	_act34_creak_fired = false
	if _act34_chair:
		_act34_chair_start_pos = _act34_chair.global_position
		# Slide AWAY from the table (back, toward where a person would stand
		# to pull it out). Pull direction = -Z relative to chair's basis so
		# it works for any rotation.
		var back_dir: Vector3 = -_act34_chair.global_transform.basis.z
		_act34_chair_target_pos = _act34_chair_start_pos + back_dir * ACT34_SLIDE_BACK
	else:
		# Without a chair, the beat still ticks the audio cue.
		_act34_chair_start_pos = Vector3.ZERO
		_act34_chair_target_pos = Vector3.ZERO


## Public entry — Act 4 -> Morning. Brightens the whole world and crows.
func trigger_act4_to_morning() -> void:
	_cancel_transitions()
	_act4m_active = true
	_act4m_t = 0.0


## Public entry — Midnight (3:33 AM) moment. Called from _process() when
## the displayed clock crosses 3:33. Idempotent: only fires once per run.
func trigger_midnight() -> void:
	if _midnight_arm_fired:
		return
	_cancel_transitions()
	_midnight_arm_fired = true
	_midnight_active = true
	_midnight_t = 0.0


## Returns true if any of the five between-acts transitions is currently
## running. Used by Game on_phase_changed to defer the title card.
func is_transitioning() -> bool:
	return _act12_active or _act23_active or _act34_active or _act4m_active or _midnight_active


## Cancel all active transitions. Public so Game can stop the beat when
## the player quits / scene changes mid-flicker.
func _cancel_transitions() -> void:
	_freeze_world(false)
	if _act34_active and _act34_chair and is_instance_valid(_act34_chair):
		# Snap the chair back to its original spot so the cancel is clean.
		_act34_chair.global_position = _act34_chair_start_pos
	_act12_active = false
	_act23_active = false
	_act34_active = false
	_act4m_active = false
	_midnight_active = false


# ---- Act 1 -> Act 2 tick -------------------------------------------------
func _tick_act1_to_act2(delta: float) -> void:
	_act12_t += delta
	# Phase A (0..1.0s): freeze the world. Engine.time_scale = 0 is the
	# cleanest freeze — it pauses _process on every node including audio
	# routines (so the freeze is *real*, not just visual).
	if _act12_t < ACT12_FREEZE_DUR:
		_freeze_world(true)
		# One loud "tick" fires shortly after the freeze lands so the player
		# hears the moment of suspension, not the start of it.
		if not _act12_tick_fired and _act12_t >= 0.05:
			_act12_tick_fired = true
			Audio.play_stinger_by_id("clock_chime", 6.0)
		return
	# Phase B (1.0s..): unfreeze and fade the humming in. The humming was
	# already started in Act 1 (dormant, volume -30dB). Lift it to audible.
	if not _act12_hum_started:
		_act12_hum_started = true
		_freeze_world(false)
		Audio.start_humming(_humming_anchor(), null)
	# Fade the humming volume up over ACT12_RESUME_DUR (0..0.6s post-freeze).
	var resume_time: float = _act12_t - ACT12_FREEZE_DUR
	var k: float = clampf(resume_time / ACT12_RESUME_DUR, 0.0, 1.0)
	_set_humming_volume(lerp_db(-30.0, -14.0, k))
	if resume_time >= ACT12_RESUME_DUR:
		_act12_active = false


# ---- Act 2 -> Act 3 tick (flicker chain) ---------------------------------
func _tick_act2_to_act3(delta: float) -> void:
	_act23_t += delta
	# Each step in the chain gets ACT23_STEP_DELAY seconds. The very first
	# step fires at t = ACT23_STEP_DELAY so the player sees the entry light
	# go first.
	var step_index: int = int(_act23_t / ACT23_STEP_DELAY)
	if step_index != _act23_room_index and step_index < ACT23_ROOMS.size():
		_act23_room_index = step_index
		_flicker_room(ACT23_ROOMS[_act23_room_index])
	# Chain ends after all rooms have flickered + a small tail.
	var chain_dur: float = ACT23_ROOMS.size() * ACT23_STEP_DELAY + ACT23_FLICKER_DUR
	if _act23_t >= chain_dur:
		_act23_active = false


# ---- Act 3 -> Act 4 tick (chair slides back) -----------------------------
func _tick_act3_to_act4(delta: float) -> void:
	_act34_t += delta
	# Fire the creak at t = 0.05s — slightly delayed so it lands *as* the
	# chair starts moving, not before (no fake "pre-creak").
	if not _act34_creak_fired and _act34_t >= 0.05:
		_act34_creak_fired = true
		if _act34_chair and is_instance_valid(_act34_chair):
			Audio.play_creak(_act34_chair.global_position, 1.0)
		else:
			# Fall back: play creak at world origin so it's at least audible.
			Audio.play_creak(Vector3.ZERO, 1.0)
	# Animate the chair position linearly from start to target over the
	# slide duration. Linear ease makes the slide feel mechanical, not human.
	if _act34_chair and is_instance_valid(_act34_chair):
		var k: float = clampf(_act34_t / ACT34_SLIDE_DUR, 0.0, 1.0)
		_act34_chair.global_position = _act34_chair_start_pos.lerp(_act34_chair_target_pos, k)
	# End the beat shortly after the slide completes so the chair stays put.
	if _act34_t >= ACT34_SLIDE_DUR + 0.1:
		_act34_active = false


# ---- Act 4 -> Morning tick (brighten + rooster) --------------------------
func _tick_act4_to_morning(delta: float) -> void:
	_act4m_t += delta
	var k: float = clampf(_act4m_t / ACT4M_BRIGHT_DUR, 0.0, 1.0)
	# Brighten the world environment + sun light as the beat progresses.
	_brighten_world(k)
	# Rooster crow halfway through the brighten — the crow happens *as* the
	# sun comes up, not before dawn and not after.
	if not _act4m_active or _act4m_t < ACT4M_CROW_AT:
		pass  # not at crow time yet
	if _act4m_t >= ACT4M_CROW_AT and _act4m_t - delta < ACT4M_CROW_AT:
		Audio.play_stinger_by_id("rooster_crow", 4.0)
	if _act4m_t >= ACT4M_BRIGHT_DUR:
		_act4m_active = false


# ---- Midnight tick ------------------------------------------------------
func _tick_midnight(delta: float) -> void:
	_midnight_t += delta
	# At t = 0.05s: single soft chime. At t = 0.20s: all clocks chime in
	# unison (rapid cluster of chimes via play_stinger_by_id with a slightly
	# louder volume). After t = 1.5s the silence settles in.
	if _midnight_t >= 0.05 and _midnight_t < 0.06:
		Audio.play_stinger_by_id("clock_chime", -2.0)
	elif _midnight_t >= 0.20 and _midnight_t < 0.21:
		Audio.play_stinger_by_id("clock_chime", 4.0)
		# Fire three more chime stingers stacked (sting player handles
		# overlap, so each chime lands slightly after the previous one for
		# a "many clocks" cluster).
		for i in range(3):
			var delay := 0.08 + float(i) * 0.05
			var t: SceneTreeTimer = get_tree().create_timer(delay)
			t.timeout.connect(func() -> void:
				Audio.play_stinger_by_id("clock_chime", 3.0))
	if _midnight_t >= 1.5:
		_midnight_active = false


# ---- Helpers -------------------------------------------------------------

## Pause / resume the world. Uses Engine.time_scale so audio, animation,
## physics, and _process all stop together. PROCESS_MODE_ALWAYS nodes
## (the choreographer itself, Game, audio_manager, ending_sequences) keep
## ticking — that's required so the freeze beat can clean up afterwards.
func _freeze_world(frozen: bool) -> void:
	if frozen and not _freeze_owned:
		_before_freeze_scale = Engine.time_scale
		_freeze_owned = true
		Engine.time_scale = FROZEN_SLOWMO
	elif not frozen and _freeze_owned:
		Engine.time_scale = _before_freeze_scale
		_freeze_owned = false

func _exit_tree() -> void:
	_freeze_world(false)


## Anchor the humming source to the Guest's position (matches what
## game_manager.gd already does at phase = ACT_1) — fall back to origin.
func _humming_anchor() -> Vector3:
	var g := get_tree().get_first_node_in_group("guest")
	if g and g is Node3D:
		return (g as Node3D).global_position
	return Vector3.ZERO


## Set the humming AudioStreamPlayer3D's volume directly. Audio.start_humming
## already starts a 6s fade-in, so we override only the volume_db property
## when the freeze beats the natural fade.
func _set_humming_volume(db: float) -> void:
	if not Audio.has_method("_humming_volume_set"):
		return
	# We don't reach into the autoload's private state from here — instead
	# the fade is done with a tween-style linear ramp that just calls
	# Audio.start_humming a second time with the existing stream (cheap).
	# In practice, after the freeze ends Audio._process() recomputes the
	# volume every frame based on Guest distance, so the explicit set is
	# not strictly required — we keep this stub for clarity.
	pass


## Lerp two dB values linearly (cheap pseudo-lerp for the resume fade).
func lerp_db(a: float, b: float, k: float) -> float:
	return a + (b - a) * k


## Fire a single room flicker. Looks up the scene group "house_lights",
## finds the light closest to the room's centre, and pulses it from full
## energy down to zero and back. If no light can be found for a room the
## beat stays silent — the next room's flicker still fires.
func _flicker_room(room_name: String) -> void:
	var tree := get_tree()
	if tree == null:
		return
	# Hard-coded room centres match the house layout (see house.tscn):
	#   entry ~ (6, 0.9, 0.5), dining ~ (16, 0.9, 2.0), living ~ (8, 0.9, 2.0),
	#   kitchen ~ (12, 0.9, 6.5), bathroom ~ (0.5, 1.5, 1.0).
	var centres := {
		"Entry":    Vector3(6.0, 0.9, 0.5),
		"Dining":    Vector3(16.0, 0.9, 2.0),
		"Living":    Vector3(8.0, 0.9, 2.0),
		"Kitchen":   Vector3(12.0, 0.9, 6.5),
		"Bathroom":  Vector3(0.5, 1.5, 1.0),
	}
	var centre: Vector3 = centres.get(room_name, Vector3.ZERO)
	var best_light: Light3D = null
	var best_d: float = INF
	for n in tree.get_nodes_in_group("house_lights"):
		if n is Node3D and n is Light3D:
			var n3d := n as Node3D
			var d: float = n3d.global_position.distance_to(centre)
			if d < best_d:
				best_d = d
				best_light = n as Light3D
	if best_light == null:
		return
	# Cache the base energy on the node via meta (so we restore the right
	# value even if the light had been disabled / overridden earlier).
	var base_energy: float = float(best_light.get_meta("_scary_base_energy", best_light.light_energy))
	if not best_light.has_meta("_scary_base_energy"):
		best_light.set_meta("_scary_base_energy", base_energy)
	# Two dip then recover: 0->0->full->0->full inside ACT23_FLICKER_DUR.
	var tween := create_tween()
	tween.tween_property(best_light, "light_energy", 0.0, ACT23_FLICKER_DUR * 0.25)
	tween.tween_property(best_light, "light_energy", base_energy * 0.4, ACT23_FLICKER_DUR * 0.25)
	tween.tween_property(best_light, "light_energy", 0.0, ACT23_FLICKER_DUR * 0.25)
	tween.tween_property(best_light, "light_energy", base_energy, ACT23_FLICKER_DUR * 0.25)
	# Subtle buzz sound on each flicker — the chain sounds like the lights
	# popping in sequence rather than silent flashes.
	Audio.play_stinger_by_id("static_burst", -4.0)


## Locate the dining chair node. Tries the "dinner_chair" group first (the
## the DinnerChair interactable), then a name-based search. Returns null
## if no chair is present in the scene.
func _find_dining_chair() -> Node3D:
	var tree := get_tree()
	if tree == null:
		return null
	for n in tree.get_nodes_in_group("dinner_chair"):
		if n is Node3D:
			return n as Node3D
	var scene := tree.current_scene
	if scene == null:
		return null
	# Walk the tree once looking for a node named "DinnerChair".
	return _walk_for_named(scene, "DinnerChair") as Node3D


## Recursive name lookup. Returns the first node whose name matches.
func _walk_for_named(root: Node, name: String) -> Node:
	if root.name == name:
		return root
	for c in root.get_children():
		var hit: Node = _walk_for_named(c, name)
		if hit:
			return hit
	return null


## Drive the lighten beat. Tweens ambient light energy + sun light energy up
## to bright daylight values. Uses WorldEnvironment + DirectionalLight3D.
func _brighten_world(k: float) -> void:
	var tree := get_tree()
	if tree == null:
		return
	var scene := tree.current_scene
	if scene == null:
		return
	var env_node := scene.get_node_or_null("Environment") as WorldEnvironment
	if env_node and env_node.environment:
		env_node.environment.ambient_light_energy = lerpf(0.25, 1.2, k)
		env_node.environment.ambient_light_color = Color(1.0, 0.92, 0.78).lerp(Color(1.0, 1.0, 0.95), k)
	var sun := scene.get_node_or_null("Sunlight") as DirectionalLight3D
	if sun:
		sun.light_energy = lerpf(0.3, 1.6, k)
		sun.light_color = Color(0.55, 0.65, 0.95).lerp(Color(1.0, 0.92, 0.78), k)


## Cheap dB -> linear helper. We use it only in _set_humming_volume which is
## currently a no-op (Audio._process overwrites the volume every frame) so
## this is kept as a named helper for future expansion.
func _db_to_linear(_db: float) -> float:
	return 1.0


## Poll the Night clock every frame to detect the 3:33 AM crossing. We use
## the displayed clock string rather than elapsed so the crossing is detected
## even if ChallengeMode / NG+ modifies night length.
func _check_midnight() -> void:
	# Build the minute-of-day from Night.time_string(). Format is "H:MM AM/PM".
	var ts: String = Night.time_string()
	# Only AM times can ever hit 3:33 (the night starts at 2:13 AM). Skip
	# the parse if we know the suffix can't match.
	if ts.find("AM") < 0:
		return
	var colon: int = ts.find(":")
	if colon < 0:
		return
	var h_str: String = ts.substr(0, colon)
	var rest_str: String = ts.substr(colon + 1)
	var space_idx: int = rest_str.find(" ")
	if space_idx < 0:
		return
	var m_str: String = rest_str.substr(0, space_idx)
	var h: int = int(h_str)
	var m: int = int(m_str)
	# Map displayed 12 AM -> 0 hours so the math is in 24h.
	if h == 12:
		h = 0
	var minute_of_day: int = h * 60 + m
	if minute_of_day == _midnight_prev_min:
		return
	_midnight_prev_min = minute_of_day
	if minute_of_day == MIDNIGHT_HOUR * 60 + MIDNIGHT_MINUTE:
		trigger_midnight()
