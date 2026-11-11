extends Node

## ScareScheduler — pacing & event orchestration for THE UNCLE.
##
## Responsibilities:
##   1. Maintain a SCENE QUEUE of scare "scenes" with tension_gate, weight,
##      cooldown. Pick a weighted random from scenes whose gate <= current
##      tension. Apply per-scene cooldowns scaled by tension. This is the
##      Chilla's Art-style "build, breathe, spike harder" rhythm.
##   2. Fire ACT TRANSITION events when Night.phase changes (loud house settle
##      + flicker + message; "He knows" line; door chain rattle).
##   3. Respect QUIET MOMENTS — after chair-turn / blackout / flashlight-die /
##      player_caught, freeze the queue for 60..120s.
##   4. During ENDGAME (Act 4 last 10 min): blackout cadence every 60..90s,
##      scheduled flashlight dies, plus tension auto-ramp (handled in
##      TensionManager).
##   5. Emit Noise + Brainrot post-stingers + the sprint T-pose gag (unchanged).
##   6. TIME-SPACE effects (Act 2+): time_skip, time_reverse, light_flicker_cascade,
##      footstep_echo_phantom, shadow_duplicate. Gated + long cooldown so each
##      only fires a handful of times per run.
##
## Owned files:
##   - scripts/systems/scare_scheduler.gd (this file)
##   - scripts/systems/tension_manager.gd (Tension autoload)
##
## Untouched systems (do not edit): guest_ai, player_controller, audio_manager,
## game_manager, house_builder, psx_effects.

# ---------------------------------------------------------------------------
# Whisper / line content (unchanged text, just consumed by scenes now)
# ---------------------------------------------------------------------------
@export var whispers: Array[String] = [
	"aarav.",
	"you left the door open.",
	"shh.",
	"it's cold in here.",
	"come sit down.",
	"he waited.",
]

@export var fake_sounds: Array[String] = [
	"A door slams, upstairs.",
	"Something small falls over in the kitchen. Then nothing.",
	"The floorboard at the end of the hall creaks. Twice.",
	"Rain starts against the windows. It wasn't supposed to rain.",
	"The fridge hums louder for a moment, then stops.",
]

@export var act3_lines: Array[String] = [
	"The humming is closer than it has ever been.",
	"Every door you closed is open again.",
	"He knows you're awake.",
	"Your name, whispered from the wrong direction.",
]

@export var brainrot_stingers: Array[String] = [
	"he's just standing there... MENACINGLY",
	"bro thought it was locked",
	"the math is mathing: you are NOT escaping",
	"skill issue",
	"dinner's getting cold (again)",
]

# ---------------------------------------------------------------------------
# Per-run once-only flags
# ---------------------------------------------------------------------------
var _chair_turn_done: bool = false
var _flashlight_die_done: bool = false
var _mimic_tried: bool = false
var _brainrot_index: int = -1
var _ng_plus_tape_added: bool = false

# Sprint T-pose
var _sprint_timer: float = 0.0
var _tpose_active: bool = false

# ---------------------------------------------------------------------------
# Scene queue
# ---------------------------------------------------------------------------
## A "scene" is one possible event the scheduler can pick. tension_gate is the
## minimum Tension.get_tension() at which the scene is eligible. weight biases
## the random pick among eligible scenes. cooldown_s is the per-scene cooldown
## after firing (scaled up by tension — higher tension = longer breath).
class Scene:
	var id: String
	var tension_gate: float
	var weight: float
	var cooldown_s: float
	var last_fired_at: float = -10000.0
	var min_act: int = -1  # -1 = always allowed; else Night.Phase value
	var is_big_scare: bool = false

	func _init(p_id: String, p_gate: float, p_weight: float, p_cd: float, p_min_act: int = -1, p_big: bool = false) -> void:
		id = p_id
		tension_gate = p_gate
		weight = p_weight
		cooldown_s = p_cd
		min_act = p_min_act
		is_big_scare = p_big

	func can_fire(current_tension: float, current_act: int, now_s: float) -> bool:
		if min_act >= 0 and current_act < min_act:
			return false
		if current_tension < tension_gate:
			return false
		if now_s - last_fired_at < cooldown_s:
			return false
		return true

	func scaled_cooldown(tension: float) -> float:
		# High tension => longer cooldown (so a single scene can't spam the
		# final act). Lower bound keeps cooldown meaningful even at 0.
		var mul: float = 0.7 + tension * 1.5  # 0.7 .. 2.2
		# NG+ integration: harder runs tighten cooldowns proportionally to the
		# Guest hearing multiplier so the world reacts faster.
		if NGPlus:
			var hearing: float = NGPlus.get_modifier("guest_hearing")
			if hearing > 1.0:
				mul /= hearing
		return cooldown_s * mul

var _scenes: Array[Scene] = []
var _queue_blocked_until: float = 0.0   # hard "breath" cooldown
var _endgame_blackout_at: float = 0.0
var _endgame_flashlight_at: float = 0.0
var _endgame_active_local: bool = false

# ---------------------------------------------------------------------------
# Story pacing tweaks (scare_scheduler owns the time-window ones)
#   Tweak 1: small "welcome" scare at minute 5 so the player feels the house
#   Tweak 2: long plateau in the middle — queue is frozen, calm is enforced
#   Tweak 4: variable pacing — every night shifts windows so timing never repeats
# ---------------------------------------------------------------------------
const PACING_WELCOME_AT_S: float = 300.0         # minute 5
const PACING_WELCOME_WINDOW_S: float = 20.0     # +/- jitter
const PACING_PLATEAU_START_S: float = 720.0     # minute 12
const PACING_PLATEAU_END_S: float = 1500.0      # minute 25
var _pacing_welcome_fired: bool = false
var _pacing_night_offset_s: float = 0.0         # Tweak 4 per-night shift

# ---------------------------------------------------------------------------
# Story beats — five once-per-run timed beats pinned to specific clock times.
# The clock spans 2:13 AM (t=0.0) to 6:00 AM (t=1.0). Each beat fires when
# Night.elapsed crosses the threshold derived from its target clock minute, so
# the trigger lines up with what the player sees on the HUD regardless of
# speed modifiers. Each beat is gated on Night existing and the run not having
# already survived.
# ---------------------------------------------------------------------------
const STORY_BEAT_WIND_DURATION_S: float = 4.5
# Per-beat fired flags so a beat only triggers once per run.
var _beat_shh_fired: bool = false              # 2:30 AM
var _beat_chimes_fired: bool = false           # 3:13 AM
var _beat_wind_fired: bool = false             # 3:45 AM
var _beat_almost_done_fired: bool = false      # 4:44 AM
var _beat_birds_fired: bool = false            # 5:00 AM

# ---------------------------------------------------------------------------
# Lifecycle
# ---------------------------------------------------------------------------
const _RandomEventsRef := preload("res://scripts/ambient/random_events.gd")
var _random_events: Node = null

func _ready() -> void:
	_build_scenes()
	if Night and Night.has_signal("phase_changed"):
		Night.phase_changed.connect(_on_phase_changed)
	if Tension:
		Tension.endgame_ramp_started.connect(_on_endgame_started)
		# Re-evaluate endgame flag if tension manager boots first.
		if Tension.is_endgame():
			_on_endgame_started()
	# Tweak 4: variable pacing — derive a stable per-night offset from NG+ level
	# (0 base, +90s per level plus a small per-level jitter). Stays in sync
	# with the run, so Act-1 spike + plateau window all move together.
	if NGPlus and NGPlus.has_method("get_ng_level"):
		var lvl: int = int(NGPlus.get_ng_level())
		_pacing_night_offset_s = float(lvl) * 90.0 + randf_range(0.0, 45.0)
	else:
		_pacing_night_offset_s = randf_range(0.0, 30.0)
	# Attach the random-events ambient system as a child so it inherits
	# processing automatically. Per-run static flags live there.
	_random_events = _RandomEventsRef.new()
	_random_events.name = "RandomEvents"
	add_child(_random_events)

func _process(delta: float) -> void:
	if get_tree().get_first_node_in_group("story_director") != null:
		return # story encounters own timing; legacy survival scares must not overlap dialogue
	if Game == null or Game.is_ui_open():
		return
	_pacing_tick(delta)   # Tweak 1: early welcome scare + Tweak 2 plateau gate
	_cooldown_tick(delta)
	_endgame_tick(delta)
	_story_beat_tick(delta)
	_track_sprint(delta)

# ---------------------------------------------------------------------------
# Scene construction (the "catalog")
# ---------------------------------------------------------------------------
func _build_scenes() -> void:
	_scenes.clear()
	# Each entry: id, gate, weight, cooldown_s, min_act, is_big
	# Low tier (Act 1 dread)
	_scenes.append(Scene.new("fake_sound",        0.05, 3.0, 60.0))
	_scenes.append(Scene.new("distant_footsteps", 0.20, 4.0, 70.0))
	_scenes.append(Scene.new("settle_house",       0.25, 3.0, 80.0))
	# Mid tier (Act 2-3)
	_scenes.append(Scene.new("whisper",           0.30, 5.0, 55.0, Night.Phase.ACT_2))
	_scenes.append(Scene.new("flicker_short",     0.30, 4.0, 50.0, Night.Phase.ACT_2))
	_scenes.append(Scene.new("mimic_doorway",     0.35, 2.0, 90.0, Night.Phase.ACT_2))
	_scenes.append(Scene.new("whisper_in_ear",    0.40, 2.0, 80.0, Night.Phase.ACT_2))
	_scenes.append(Scene.new("act3_line",         0.45, 3.0, 60.0, Night.Phase.ACT_3))
	_scenes.append(Scene.new("light_drops_out",   0.50, 3.0, 65.0, Night.Phase.ACT_2))
	# Diversity tier (Act 2-4) — new scare types, each gated to fire AT MOST
	# once per run via ScareDiversity's per-run flags. Long cooldowns ensure
	# they only appear in the eligible window.
	_scenes.append(Scene.new("footstep_echo",     0.20, 1.5, 120.0, Night.Phase.ACT_2))
	_scenes.append(Scene.new("whisper_echo_arm",  0.25, 1.5, 120.0, Night.Phase.ACT_2))
	_scenes.append(Scene.new("window_light",      0.35, 1.5, 120.0, Night.Phase.ACT_2))
	_scenes.append(Scene.new("bathroom_door",     0.40, 1.5, 120.0, Night.Phase.ACT_2))
	_scenes.append(Scene.new("wall_shadow",       0.45, 1.5, 120.0, Night.Phase.ACT_2))
	_scenes.append(Scene.new("tv_burst",          0.55, 1.5, 120.0, Night.Phase.ACT_3))
	_scenes.append(Scene.new("knock_outs_fake",   0.70, 1.5, 120.0, Night.Phase.ACT_4))
	# High tier (Act 3+)
	_scenes.append(Scene.new("chair_turn",        0.55, 1.0, 9999.0, Night.Phase.ACT_3, true))
	_scenes.append(Scene.new("flashlight_die",    0.65, 1.0, 9999.0, Night.Phase.ACT_3, true))
	_scenes.append(Scene.new("blackout",          0.60, 3.0, 70.0, Night.Phase.ACT_3))
	_scenes.append(Scene.new("guest_in_doorway",  0.70, 1.0, 110.0, Night.Phase.ACT_3))
	# === FINAL SCARE POLISH — five "this should not be happening" beats. ===
	# Each gates to Act 2+ so the dread arrives early, but cooldowns are long
	# so the player only sees each one a handful of times per run. They lean on
	# existing nodes (mirror / doors / lights / phone / TV) so the world
	# itself feels wrong without spawning new props.
	_scenes.append(Scene.new("mirror_crack",       0.35, 1.4, 140.0, Night.Phase.ACT_2))
	_scenes.append(Scene.new("door_slam_alone",    0.40, 1.4, 130.0, Night.Phase.ACT_2))
	_scenes.append(Scene.new("bulb_explode",       0.45, 1.4, 130.0, Night.Phase.ACT_2))
	_scenes.append(Scene.new("phone_ring_once",    0.40, 1.4, 150.0, Night.Phase.ACT_2))
	_scenes.append(Scene.new("tv_turns_on_alone",  0.55, 1.4, 160.0, Night.Phase.ACT_3))
	# SCARECRAFT techniques (Act 2+). Each is a contained "what-was-that" beat
	# drawn from the panic-the-player-into-doubting-the-engine playbook.
	_scenes.append(Scene.new("audio_shift",       0.30, 1.4, 110.0, Night.Phase.ACT_2))
	_scenes.append(Scene.new("frame_skip",        0.35, 1.4, 110.0, Night.Phase.ACT_2))
	_scenes.append(Scene.new("color_drain",       0.40, 1.4, 110.0, Night.Phase.ACT_2))
	_scenes.append(Scene.new("time_skip",         0.45, 1.4, 120.0, Night.Phase.ACT_2))
	_scenes.append(Scene.new("hallway_light",     0.50, 1.4, 120.0, Night.Phase.ACT_2))
	# Apex tier (Act 4)
	_scenes.append(Scene.new("blackout_apex",     0.80, 2.0, 60.0, Night.Phase.ACT_4, true))
	_scenes.append(Scene.new("blackout_guest_step", 0.80, 1.0, 95.0, Night.Phase.ACT_4, true))
	_scenes.append(Scene.new("knock_outs_real",   0.85, 1.0, 9999.0, Night.Phase.ACT_4, true))
	# TIME-SPACE effects (Act 2+). The clock is unreliable, lights cascade,
	# footsteps echo from elsewhere, and the player's shadow appears in two
	# places. Gated to Act 2 so the dread arrives early, but cooldowns are
	# long so each only fires a handful of times per run.
	_scenes.append(Scene.new("time_reverse",          0.45, 1.4, 140.0, Night.Phase.ACT_2))
	_scenes.append(Scene.new("light_flicker_cascade", 0.50, 1.4, 130.0, Night.Phase.ACT_2))
	_scenes.append(Scene.new("footstep_echo_phantom", 0.55, 1.4, 130.0, Night.Phase.ACT_3))
	_scenes.append(Scene.new("shadow_duplicate",      0.70, 1.4, 160.0, Night.Phase.ACT_3))
	# SCARE POLISH FINAL — five "what was that?" beats. Each is small in
	# surface but tuned to land on the player's peripheral awareness (a face
	# in the mirror you weren't looking at, a door that opens, lights that
	# flicker for a heartbeat, a whisper you can't place, footsteps overhead).
	# Gated to Act 2 so the dread arrives with the rest of the scares, and
	# tuned with mid-weight + long cooldowns so they only fire a handful of
	# times per run.
	_scenes.append(Scene.new("mirror_ghost",       0.32, 1.3, 130.0, Night.Phase.ACT_2))
	_scenes.append(Scene.new("door_opens_alone",   0.35, 1.3, 140.0, Night.Phase.ACT_2))
	_scenes.append(Scene.new("light_flicker_brief", 0.30, 1.3, 90.0, Night.Phase.ACT_2))
	_scenes.append(Scene.new("whisper_behind",     0.40, 1.3, 110.0, Night.Phase.ACT_2))
	_scenes.append(Scene.new("footstep_above",     0.38, 1.3, 120.0, Night.Phase.ACT_2))

# ---------------------------------------------------------------------------
# Pacing ticks — early welcome scare + plateau breath
# ---------------------------------------------------------------------------
# Tweak 1: a small "welcome" scare around minute 5 so the player feels the
# house is alive before the long plateau. Tweak 2: a deliberate plateau in
# the middle (minute 12-25) where the queue is forced to breathe so the
# player has time to explore.
func _pacing_tick(_delta: float) -> void:
	if Night == null:
		return
	# Tweak 1 — welcome scare (one-shot per run). Trigger the settle_house
	# scene if the queue is eligible, OR force a small message if not.
	if not _pacing_welcome_fired and Night.elapsed >= PACING_WELCOME_AT_S:
		_pacing_welcome_fired = true
		_trigger_welcome_scare()
	# Tweak 2 — plateau breath. While the elapsed clock is in the plateau
	# window, force a slightly longer minimum breath between events. This
	# gives the player a calm section to explore / read / find batteries.
	# We don't block the queue outright (Act 2/3 escalations still need to
	# be possible), we just bias the system toward a longer cooldown.
	if Night.elapsed >= PACING_PLATEAU_START_S and Night.elapsed <= PACING_PLATEAU_END_S:
		# Plateau threshold: if our current breath is shorter than 18s, lift
		# it to 18s. Reads as "the house is holding its breath with you".
		_minimum_breath(18.0)

# Helper: ensure the breath timer is at least `seconds` from now.
func _minimum_breath(seconds: float) -> void:
	var now: float = Time.get_ticks_msec() / 1000.0
	var target_until: float = now + seconds
	if _queue_blocked_until < target_until:
		_queue_blocked_until = target_until
	if Tension:
		# Mirror the local breath into Tension's quiet so the scheduler
		# picks up the plateau on the next _cooldown_tick too.
		var remaining: float = _queue_blocked_until - now
		if remaining > 0.0:
			Tension.request_quiet(remaining)

# Tweak 1 helper: fire a small "the house is awake" beat. Prefer a
# settle_house scene if it's eligible; otherwise print a soft message.
func _trigger_welcome_scare() -> void:
	if Game == null:
		return
	# Best path: a settle_house scene (a pipe knock, a creak, a small
	# audio stinger) is the perfect "hello, the house is real" beat.
	for s in _scenes:
		if s.id == "settle_house":
			var now: float = Time.get_ticks_msec() / 1000.0
			# Force the scene eligible: clear its cooldown so the welcome
			# scare can fire even if the player just had a recent one.
			s.last_fired_at = -10000.0
			if s.can_fire(0.0, Night.phase if Night else 0, now):
				s.last_fired_at = now
				_play_scene(s)
				_force_breath(randf_range(10.0, 16.0))
				return
	# Fallback: just deliver a soft message and a flicker.
	Game.show_message("The house is awake.", 3.0)
	_flicker()

# ---------------------------------------------------------------------------
# Queue scheduling
# ---------------------------------------------------------------------------
func _cooldown_tick(delta: float) -> void:
	_queue_blocked_until -= delta
	if _queue_blocked_until > 0.0:
		return
	if Tension and Tension.is_quiet():
		return
	if Night and Night.phase == Night.Phase.MORNING:
		return
	# Pick next scene
	var now: float = Time.get_ticks_msec() / 1000.0
	var tension: float = Tension.get_tension() if Tension else 0.0
	var act: int = Night.phase if Night else 0
	var pick := _pick_scene(tension, act, now)
	if pick == null:
		return
	pick.last_fired_at = now
	_play_scene(pick)
	# Force a short breath after any big scare so spikes don't chain instantly.
	if pick.is_big_scare:
		_force_breath(randf_range(60.0, 90.0))
	else:
		# Lighter events also create a tiny breath (10-20s) to avoid spam
		_force_breath(randf_range(8.0, 14.0))

func _pick_scene(tension: float, act: int, now_s: float) -> Scene:
	var eligible: Array[Scene] = []
	var total_w: float = 0.0
	for s in _scenes:
		if s.can_fire(tension, act, now_s):
			eligible.append(s)
			total_w += s.weight
	if eligible.is_empty():
		return null
	var r: float = randf() * total_w
	for s in eligible:
		if r < s.weight:
			return s
		r -= s.weight
	return eligible[eligible.size() - 1]

func _play_scene(s: Scene) -> void:
	match s.id:
		"mirror_crack":
			_mirror_crack()
		"door_slam_alone":
			_door_slam_alone()
		"bulb_explode":
			_bulb_explode()
		"phone_ring_once":
			_phone_ring_once()
		"tv_turns_on_alone":
			_tv_turns_on_alone()
		"fake_sound":
			Game.show_message(fake_sounds[randi() % fake_sounds.size()], 3.0)
		"distant_footsteps":
			Game.show_message("Footsteps above you. Slow. Then none.", 3.0)
		"settle_house":
			# A subtle house-settle pop sound (handled by audio_manager if registered)
			Game.show_message("The house settles. A pipe knocks twice.", 2.5)
			if Audio and Audio.has_method("play_stinger"):
				Audio.play_stinger()
		"whisper":
			Game.show_message(whispers[randi() % whispers.size()], 2.5)
		"flicker_short":
			_flicker()
		"mimic_doorway":
			_try_mimic()
		"whisper_in_ear":
			Game.show_message("Something whispers. Right behind your ear. Nothing there.", 2.5)
			Tension.notify_saw_guest()
		"act3_line":
			Game.show_message(act3_lines[randi() % act3_lines.size()], 3.0)
		"light_drops_out":
			# Lighter than blackout, just an unplugged-room feel
			Game.flash_screen(Color(0, 0, 0), 0.7, 0.18)
		"footstep_echo":
			if ScareDiversity and ScareDiversity.has_method("try_footstep_echo"):
				ScareDiversity.try_footstep_echo()
		"whisper_echo_arm":
			if ScareDiversity and ScareDiversity.has_method("try_arm_whisper_echo"):
				ScareDiversity.try_arm_whisper_echo()
		"window_light":
			if ScareDiversity and ScareDiversity.has_method("try_window_light"):
				ScareDiversity.try_window_light()
		"bathroom_door":
			if ScareDiversity and ScareDiversity.has_method("try_bathroom_door_open"):
				ScareDiversity.try_bathroom_door_open()
		"wall_shadow":
			if ScareDiversity and ScareDiversity.has_method("try_wall_shadow"):
				ScareDiversity.try_wall_shadow()
		"tv_burst":
			if ScareDiversity and ScareDiversity.has_method("try_tv_burst"):
				ScareDiversity.try_tv_burst()
		"knock_outs_fake":
			if ScareDiversity and ScareDiversity.has_method("try_knock_fake_round"):
				ScareDiversity.try_knock_fake_round()
		"knock_outs_real":
			if ScareDiversity and ScareDiversity.has_method("try_knock_real"):
				ScareDiversity.try_knock_real()
		"chair_turn":
			_chair_turn_scared()
		"flashlight_die":
			_flashlight_die_scared()
		"blackout":
			_blackout()
		"guest_in_doorway":
			Game.show_message("You see the Guest in a doorway. You don't remember turning to look.", 3.0)
			Tension.notify_saw_guest()
		"blackout_apex":
			_blackout()
		"blackout_guest_step":
			_blackout()  # same behavior as blackout (steps + flash)
		"audio_shift":
			_audio_shift()
		"frame_skip":
			_frame_skip()
		"color_drain":
			_color_drain()
		"time_skip":
			_time_skip_scarecraft()
		"hallway_light":
			_hallway_light()
		"time_reverse":
			_time_reverse()
		"light_flicker_cascade":
			_light_flicker_cascade()
		"footstep_echo_phantom":
			_footstep_echo_phantom()
		"shadow_duplicate":
			_shadow_duplicate()
		"mirror_ghost":
			_mirror_ghost()
		"door_opens_alone":
			_door_opens_alone()
		"light_flicker_brief":
			_light_flicker_brief()
		"whisper_behind":
			_whisper_behind()
		"footstep_above":
			_footstep_above()
		_:
			pass

# ---------------------------------------------------------------------------
# Act transitions (the "events" of the story)
# ---------------------------------------------------------------------------
func _on_phase_changed(phase: int, name: String) -> void:
	# Big message banner
	Game.show_message(name, 5.0)
	# Force a breath at act boundary so the new rhythm has space to begin
	_force_breath(randf_range(20.0, 35.0))
	if phase == Night.Phase.ACT_2:
		# "The house wakes up"
		_act1_to_2()
	elif phase == Night.Phase.ACT_3:
		# "He knows"
		_act2_to_3()
	elif phase == Night.Phase.ACT_4:
		# "The door"
		_act3_to_4()
	elif phase == Night.Phase.MORNING:
		_endgame_active_local = false

func _act1_to_2() -> void:
	# One loud house settle sound, all lights flicker once, a new photo appears
	if Audio and Audio.has_method("play_stinger"):
		Audio.play_stinger()
	_flicker()
	Game.show_message("The house wakes up.", 3.0)
	_spawn_photo()

func _act2_to_3() -> void:
	# Guest line #2 if near front door; clocks tick backwards; humming +2dB
	if Game.player:
		var door_pos := Vector3.ZERO
		var front_door := get_tree().get_first_node_in_group("front_door")
		if front_door:
			door_pos = (front_door as Node3D).global_position
		if Game.player.global_position.distance_to(door_pos) < 10.0:
			Game.show_message(act3_lines[1], 3.0)
	# Clocks tick backwards (small audio cue if available)
	if Audio and Audio.has_method("play_stinger"):
		Audio.play_stinger()
	# Humming +2dB
	if Audio and "_humming" in Audio and Audio._humming:
		Audio._humming.volume_db = clampf(Audio._humming.volume_db + 2.0, -30.0, 6.0)
	Game.show_message("He knows you're awake.", 3.0)

func _act3_to_4() -> void:
	# Front door chain rattles (sound)
	if Audio and Audio.has_method("play_stinger"):
		Audio.play_stinger()
	Game.show_message("The chain rattles.", 3.0)
	# Car becomes reachable -- handled by interactable spawn (car node listens
	# for ACT_4 via its own group lookup). We just flag it here.
	get_tree().call_group_flags(0, "car_interactable", "on_act4_reached")
	# Guest speed: base +15%, stacked with NG+ modifier if active.
	var speed_mul: float = 1.15
	if NGPlus:
		var ng_speed: float = NGPlus.get_modifier("guest_speed")
		if ng_speed > 1.0:
			speed_mul *= ng_speed
	get_tree().call_group_flags(0, "guest", "set_speed_multiplier", speed_mul)

# ---------------------------------------------------------------------------
# Endgame (Act 4 last 10 min)
# ---------------------------------------------------------------------------
func _on_endgame_started() -> void:
	_endgame_active_local = true
	var now: float = Time.get_ticks_msec() / 1000.0
	_endgame_blackout_at = now + randf_range(15.0, 35.0)
	_endgame_flashlight_at = now + randf_range(60.0, 110.0)
	Game.show_message("The house is closing in.", 4.0)

func _endgame_tick(_delta: float) -> void:
	if not _endgame_active_local:
		return
	var now: float = Time.get_ticks_msec() / 1000.0
	if now >= _endgame_blackout_at:
		if Tension and Tension.is_quiet():
			_endgame_blackout_at = now + 5.0
		else:
			_blackout()
			_endgame_blackout_at = now + randf_range(60.0, 90.0)
	if now >= _endgame_flashlight_at:
		_flashlight_die_scared(true)
		_endgame_flashlight_at = now + 120.0

# ---------------------------------------------------------------------------
# Story beats — five once-per-run timed beats anchored to specific in-game
# clock times. The clock spans 2:13 AM (elapsed = 0.0) to 6:00 AM
# (elapsed = night_length_real), with the start-minute offset baked into the
# threshold helper. Each beat fires the first tick after Night.elapsed crosses
# its threshold; if a beat's threshold has already passed on _ready (rare, but
# possible if Night was already running), it fires immediately so nothing
# gets skipped.
# ---------------------------------------------------------------------------
func _story_beat_tick(_delta: float) -> void:
	if Night == null:
		return
	if Night.survived:
		return
	var length: float = Night.night_length_real
	if length <= 0.0:
		return
	var elapsed: float = Night.elapsed
	# 2:30 AM (beat 1) — Guest whispers "shh."
	if not _beat_shh_fired and elapsed >= _story_beat_threshold_s(2, 30, length):
		_beat_shh_fired = true
		_story_beat_shh()
	# 3:13 AM (beat 2) — clocks chime in unison.
	if not _beat_chimes_fired and elapsed >= _story_beat_threshold_s(3, 13, length):
		_beat_chimes_fired = true
		_story_beat_chimes()
	# 3:45 AM (beat 3) — wind picks up briefly.
	if not _beat_wind_fired and elapsed >= _story_beat_threshold_s(3, 45, length):
		_beat_wind_fired = true
		_story_beat_wind()
	# 4:44 AM (beat 4) — Guest whispers "almost done."
	if not _beat_almost_done_fired and elapsed >= _story_beat_threshold_s(4, 44, length):
		_beat_almost_done_fired = true
		_story_beat_almost_done()
	# 5:00 AM (beat 5) — birds outside (very faint).
	if not _beat_birds_fired and elapsed >= _story_beat_threshold_s(5, 0, length):
		_beat_birds_fired = true
		_story_beat_birds()

## Map a target clock time (e.g. 3:13 AM) to the Night.elapsed threshold that
# the player must cross for the clock to read that time on the HUD. Mirrors the
# formula in Night.time_string: minutes = 133 + t * 227.
func _story_beat_threshold_s(hour: int, minute: int, length: float) -> float:
	var start_minutes: float = 2.0 * 60.0 + 13.0   # 2:13 AM
	var total_minutes: float = 3.0 * 60.0 + 47.0   # span to 6:00 AM
	var target_minutes: float = float(hour) * 60.0 + float(minute)
	# Clamp so out-of-range hours (e.g. 4:44 AM when start > 4:44) still give
	# a finite, non-negative threshold. Beats outside the night window simply
	# never fire (their threshold is past night end).
	var t: float = clampf((target_minutes - start_minutes) / total_minutes, 0.0, 1.0)
	return t * length

# --- Beat 1: 2:30 AM — a soft "shh" from the Guest.
func _story_beat_shh() -> void:
	Game.show_message("shh.", 1.8)

# --- Beat 2: 3:13 AM — clocks chime in unison.
func _story_beat_chimes() -> void:
	# Three soft chime pulses, ~0.55s apart, sells "clocks chiming in unison"
	# without needing per-clock nodes. The visual cue is a brief dim flicker
	# so the player reads the chime as a house-wide event.
	Game.show_message("Every clock in the house chimes at once.", 2.4)
	if Audio and Audio.has_method("play_stinger"):
		Audio.play_stinger()
	for i in 3:
		var delay: float = 0.0 + 0.55 * float(i)
		var t := get_tree().create_timer(delay)
		t.timeout.connect(func() -> void:
			if Game and Game.has_method("flash_screen"):
				Game.flash_screen(Color(0.0, 0.0, 0.0), 0.06, 0.04))

# --- Beat 3: 3:45 AM — the wind picks up briefly.
func _story_beat_wind() -> void:
	# Lean on the audio manager's wind track if available; otherwise nudge the
	# ambient volume and reset after STORY_BEAT_WIND_DURATION_S so the beat
	# has a clear "picks up briefly" envelope.
	Game.show_message("The wind outside picks up. Then stops.", 2.2)
	if Audio and Audio.has_method("set_ambient_wind_gain"):
		Audio.set_ambient_wind_gain(1.0)
		var t := get_tree().create_timer(STORY_BEAT_WIND_DURATION_S)
		t.timeout.connect(func() -> void:
			if Audio and Audio.has_method("set_ambient_wind_gain"):
				Audio.set_ambient_wind_gain(0.4))
	elif Audio and Audio.has_method("play_stinger"):
		# Fallback: a single stinger so the beat still has audible presence.
		Audio.play_stinger()

# --- Beat 4: 4:44 AM — the Guest whispers "almost done."
func _story_beat_almost_done() -> void:
	Game.show_message("almost done.", 2.0)

# --- Beat 5: 5:00 AM — birds outside (very faint).
func _story_beat_birds() -> void:
	# A very faint dawn-cue: a small message, no audio gain tricks. The audio
	# manager exposes a dedicated "birds" channel if present; otherwise we
	# rely on the text cue only so the beat stays understated.
	if Audio and Audio.has_method("play_birds_faint"):
		Audio.play_birds_faint()
	Game.show_message("A single bird, somewhere outside.", 2.0)

# ---------------------------------------------------------------------------
# Quiet moments (the "breaths")
# ---------------------------------------------------------------------------
func _force_breath(seconds: float) -> void:
	if Tension:
		Tension.request_quiet(seconds)
	else:
		var now: float = Time.get_ticks_msec() / 1000.0
		_queue_blocked_until = maxf(_queue_blocked_until, seconds)

# ---------------------------------------------------------------------------
# Helpers: flicker, blackout, big scares
# ---------------------------------------------------------------------------
func _flicker() -> void:
	Game.flash_screen(Color(0, 0, 0), 0.55, 0.12)

func _blackout() -> void:
	Game.flash_screen(Color(0, 0, 0), 1.0, 1.2)
	if Audio and Audio.has_method("play_stinger"):
		Audio.play_stinger()
	# Guest takes a step closer during the blackout
	var guest := get_tree().get_first_node_in_group("guest")
	if guest and Game.player:
		var to_p: Vector3 = (Game.player.global_position - guest.global_position)
		to_p.y = 0
		if to_p.length() > 0.1:
			guest.global_position += to_p.normalized() * 1.2
	if Audio and "_humming" in Audio and Audio._humming:
		Audio._humming.volume_db = -2.0
		var t := get_tree().create_timer(1.0)
		t.timeout.connect(func() -> void:
			if Audio and Audio._humming:
				Audio._humming.volume_db = -8.0)
	_force_breath(randf_range(70.0, 110.0))
	_maybe_brainrot_after(true)

# ==============================================================================
# SCARECRAFT TECHNIQUES — small "what just happened?" beats that subtly break
# the player's trust in their own eyes/ears. Each one restores baseline state
# so the world keeps working afterward (no permanently crippled game).
# ==============================================================================

## AUDIO SHIFT — Engine.time_scale dips and the voice/humming pitch bends
## down briefly, so the audio feels "out of sync" with the visuals. Returns
## to baseline by itself.
func _audio_shift() -> void:
	var prev_scale: float = Engine.time_scale
	Engine.time_scale = 0.55
	if Audio and Audio.has_method("set_voice_pitch"):
		Audio.set_voice_pitch(0.82)
	Game.show_message("Something in the sound lags behind your eyes.", 2.5)
	var t := get_tree().create_timer(1.6)
	t.timeout.connect(func() -> void:
		Engine.time_scale = prev_scale
		if Audio and Audio.has_method("set_voice_pitch"):
			Audio.set_voice_pitch(1.0))

## FRAME SKIP — Engine.time_scale drops to near-zero for a moment, so the
## game effectively skips a few process ticks. Motion looks jerky and
## "stutter glitched" for half a second, then snaps back. Pure illusion:
## nothing actually drops frames.
func _frame_skip() -> void:
	var prev_scale: float = Engine.time_scale
	Engine.time_scale = 0.05
	Game.show_message("The picture skips.", 1.6)
	var t := get_tree().create_timer(0.55)
	t.timeout.connect(func() -> void:
		Engine.time_scale = prev_scale)

## COLOR DRAIN — push a grayscale overlay over the screen for 0.5s so every
## surface briefly looks black-and-white. We use a CanvasLayer added at a
## high layer so it sits above world + UI; it removes itself after.
func _color_drain() -> void:
	var scene := get_tree().current_scene
	if scene == null:
		return
	var canvas := CanvasLayer.new()
	canvas.layer = 100
	scene.add_child(canvas)
	var tint := ColorRect.new()
	tint.color = Color(0.5, 0.5, 0.5, 0.0)
	tint.set_anchors_preset(Control.PRESET_FULL_RECT)
	tint.mouse_filter = Control.MOUSE_FILTER_IGNORE
	canvas.add_child(tint)
	# Rise to peak desaturation over 0.15s, hold briefly, then fade. The gray
	# tint at 0.85 alpha reads as "all color pulled out" without needing a
	# custom shader.
	var tween := create_tween()
	tween.tween_property(tint, "color:a", 0.85, 0.15)
	tween.tween_interval(0.2)
	tween.tween_property(tint, "color:a", 0.0, 0.15)
	tween.tween_callback(canvas.queue_free)

## TIME SKIP — the in-game clock jumps forward 5 minutes. The visual clock on
## the HUD reads the new time; the player feels like they lost a chunk of
## the night. Tension is nudged up slightly to match the lost time.
##
## Note: a pre-existing `_time_skip()` lives below in the TIME-SPACE EFFECTS
## block; this one is the scarecraft-specific dispatcher (different message
## + visual flicker), so it gets its own name to avoid the collision.
func _time_skip_scarecraft() -> void:
	if Night == null or Night.survived:
		return
	Night.elapsed = minf(Night.elapsed + 300.0, Night.night_length_real)
	# Re-evaluate phase so the player lands in the correct Act if the boundary
	# was crossed by the skip.
	Night._update_phase()
	if Tension and Tension.has_method("notify_saw_guest"):
		# The skip itself feels like being watched — small tension bump.
		Tension.notify_saw_guest()
	if Game and Game.has_method("flash_screen"):
		Game.flash_screen(Color(0.92, 0.88, 0.78), 0.18, 0.10)
	Game.show_message("The clock reads %s. You don't remember it ticking." % Night.time_string(), 3.5)

## HALLWAY LIGHT — a light snaps on in a dark area near the player and they
## glimpse a quick figure before the light dies again. Implemented as a
## transient OmniLight3D parented to the scene, plus a brief message so the
## player hears the switch.
func _hallway_light() -> void:
	var scene := get_tree().current_scene
	if scene == null:
		return
	var player := Game.player
	if player == null:
		return
	# Pick a point in front of the player, ~5.5m away, slightly off-center.
	var cam: Camera3D = player.get_node_or_null("Head/Camera3D") as Camera3D
	var origin: Vector3 = player.global_position
	var forward: Vector3 = -Vector3.FORWARD
	if cam:
		forward = -cam.global_transform.basis.z
	forward.y = 0
	if forward.length() < 0.01:
		forward = Vector3.FORWARD
	forward = forward.normalized()
	var side: Vector3 = forward.cross(Vector3.UP).normalized()
	var lateral: float = -1.0 if (randi() % 2) == 0 else 1.0
	var light_pos: Vector3 = origin + forward * 5.5 + side * lateral * 1.4
	var light := OmniLight3D.new()
	light.light_color = Color(1.0, 0.92, 0.78)
	light.light_energy = 0.0
	light.omni_range = 4.5
	light.position = light_pos
	scene.add_child(light)
	Game.show_message("A light clicks on, down the hall.", 2.0)
	if Audio and Audio.has_method("play_stinger"):
		Audio.play_stinger()
	# Quick ramp on, hold briefly, then ramp off so the glimpse is fleeting.
	var on_tween := create_tween()
	on_tween.tween_property(light, "light_energy", 2.5, 0.12)
	on_tween.tween_interval(0.18)
	on_tween.tween_property(light, "light_energy", 0.0, 0.22)
	on_tween.tween_callback(light.queue_free)

# ==============================================================================
# CHAIR TURN (once per run, requires player near chair in ACT_3+)
# ==============================================================================
func _chair_turn_scared() -> void:
	if _chair_turn_done:
		return
	if Night.phase < Night.Phase.ACT_3:
		return
	var player := Game.player
	if player == null:
		return
	var chair_pos := Vector3(16.0, 0.5, 2.0)
	if player.global_position.distance_to(chair_pos) > 6.0:
		return
	_chair_turn_done = true
	var chair: Node = _find_chair()
	if chair == null:
		return
	var start_y: float = chair.rotation.y
	var tween := create_tween()
	tween.tween_property(chair, "rotation:y", start_y + PI, 2.0)
	if Audio and Audio.has_method("play_stinger"):
		Audio.play_stinger()
	Game.show_message("The chair at the head of the table is facing you.", 3.0)
	_maybe_brainrot_after(true)
	_force_breath(randf_range(75.0, 100.0))

func _find_chair() -> Node:
	var root := get_tree().current_scene
	if root == null:
		return null
	for child in root.get_children():
		if child.name == "DinnerChair":
			return child
	return _find_node_recursive(root, "DinnerChair")

func _find_node_recursive(parent: Node, name: String) -> Node:
	if parent.name == name:
		return parent
	for child in parent.get_children():
		var hit: Node = _find_node_recursive(child, name)
		if hit:
			return hit
	return null

# ==============================================================================
# FLASHLIGHT DIES
# ==============================================================================
func _flashlight_die_scared(force: bool = false) -> void:
	if not force and _flashlight_die_done:
		return
	if not force and Night.phase < Night.Phase.ACT_3:
		return
	if not force and Night.elapsed < 600.0:
		return
	var player := Game.player
	if player == null:
		return
	if not player.has_method("is_flashlight_on"):
		return
	if not force and not player.is_flashlight_on():
		return
	if not force:
		_flashlight_die_done = true

	Game.flash_screen(Color(0, 0, 0), 1.0, 0.0)
	if Audio and Audio.has_method("play_stinger"):
		Audio.play_stinger()
	var guest := get_tree().get_first_node_in_group("guest")
	if guest:
		var to_p: Vector3 = (player.global_position - guest.global_position)
		to_p.y = 0
		if to_p.length() > 0.1:
			guest.global_position += to_p.normalized() * 2.0
	var t := get_tree().create_timer(2.0)
	t.timeout.connect(func() -> void:
		Game.flash_screen(Color(0, 0, 0), 0.0, 0.8)
		Game.show_message("The flashlight sputters.", 2.5))
	_maybe_brainrot_after(true)
	_force_breath(randf_range(80.0, 110.0))

# ==============================================================================
# DOORWAY MIMIC
# ==============================================================================
func _try_mimic() -> void:
	if _mimic_tried:
		return
	if not _MimicRef.can_spawn():
		return
	var player := Game.player
	if player == null:
		return
	var spawn_pos: Vector3 = _pick_doorway_pos(player.global_position)
	if spawn_pos == Vector3.INF:
		return
	_mimic_tried = true
	_MimicRef.mark_spawned()
	var packed: PackedScene = load("res://scripts/interactables/mimic.gd") as PackedScene
	if packed != null:
		var node := packed.instantiate()
		get_tree().current_scene.add_child(node)
		node.global_position = spawn_pos
		return
	var script: Script = load("res://scripts/interactables/mimic.gd") as Script
	if script == null:
		return
	var mimic := Node3D.new()
	mimic.set_script(script)
	get_tree().current_scene.add_child(mimic)
	mimic.global_position = spawn_pos

func _pick_doorway_pos(player_pos: Vector3) -> Vector3:
	# A mimic should look like something waiting at an entrance, so prefer a
	# real doorway. The old version threw it 8-12m from the player with no
	# validation, which in a house this small usually placed it outside the
	# shell — and on whatever storey the player happened to be standing on.
	var best: Vector3 = Vector3.INF
	var best_dist: float = 1e9
	for d in get_tree().get_nodes_in_group("door"):
		var d3: Node3D = d as Node3D
		if d3 == null or not is_instance_valid(d3):
			continue
		if d3.is_in_group("front_door"):
			continue
		if "locked" in d3 and bool(d3.get("locked")):
			continue
		var dist: float = player_pos.distance_to(d3.global_position)
		if dist > 14.0:
			continue
		if dist < best_dist:
			best_dist = dist
			best = d3.global_position
	if best != Vector3.INF:
		var spawn: Vector3 = best
		spawn.y = player_pos.y
		var away: Vector3 = Vector3(player_pos.x - spawn.x, 0.0, player_pos.z - spawn.z)
		if away.length() > 0.01:
			spawn += away.normalized() * 0.6
		return spawn
	# Fallback: a short lateral throw beside the player. Deliberately kept
	# under the house's narrowest interior span so it cannot leave the shell.
	var cam: Camera3D = Game.player.get_node_or_null("Head/Camera3D") as Camera3D
	if cam == null:
		return Vector3.INF
	var cam_fwd: Vector3 = -cam.global_transform.basis.z
	cam_fwd.y = 0
	if cam_fwd.length() <= 0.01:
		return Vector3.INF
	cam_fwd = cam_fwd.normalized()
	var side: Vector3 = cam_fwd.cross(Vector3.UP).normalized()
	if randf() < 0.5:
		side = -side
	return player_pos + side * randf_range(2.5, 3.5) + cam_fwd * randf_range(-0.8, 1.5)

const _MimicRef := preload("res://scripts/interactables/mimic.gd")

# ==============================================================================
# BRAINROT STINGERS
# ==============================================================================
func _maybe_brainrot_after(is_big_scare: bool) -> void:
	if not is_big_scare:
		return
	if randf() >= 0.35:
		return
	if brainrot_stingers.is_empty():
		return
	var idx: int = randi() % brainrot_stingers.size()
	if idx == _brainrot_index and brainrot_stingers.size() > 1:
		idx = (idx + 1) % brainrot_stingers.size()
	_brainrot_index = idx
	var line: String = brainrot_stingers[idx]
	var t := get_tree().create_timer(1.0)
	t.timeout.connect(func() -> void: Game.show_message(line, 2.5))

# ==============================================================================
# SPRINT T-POSE (brainrot gag)
# ==============================================================================
func _track_sprint(delta: float) -> void:
	var player := Game.player
	if player == null:
		_sprint_timer = 0.0
		return
	var sprinting: bool = false
	if player.has_method("is_sprinting"):
		sprinting = player.is_sprinting()
	elif "is_sprinting" in player:
		sprinting = bool(player.get("is_sprinting"))
	else:
		_sprint_timer = 0.0
		return

	if sprinting:
		_sprint_timer += delta
	else:
		_sprint_timer = 0.0
		return

	if _sprint_timer >= 10.0 and not _tpose_active:
		_tpose_active = true
		_sprint_timer = 0.0
		_do_tpose()
		var t := get_tree().create_timer(15.0)
		t.timeout.connect(func() -> void: _tpose_active = false)

func _do_tpose() -> void:
	var guest := get_tree().get_first_node_in_group("guest")
	if guest == null:
		return
	var model: Node = guest.get_node_or_null("Model")
	if model == null:
		return
	var start_x: float = model.rotation.x
	var tween := create_tween()
	tween.tween_property(model, "rotation:x", deg_to_rad(90.0), 0.25)
	tween.tween_property(model, "rotation:x", start_x, 0.25)
	Game.show_message("he's just standing there... MENACINGLY", 2.5)

# ==============================================================================
# ACT 1 -> 2 prop
# ==============================================================================
func _spawn_photo() -> void:
	# Find any group "new_photo_spot" and trigger it. House can listen and
	# reveal a hidden photo prop. No-op if the group is absent.
	get_tree().call_group_flags(0, "new_photo_spot", "reveal_photo")

# ==============================================================================
# TIME-SPACE EFFECTS
# Five "the house is wrong" beats. The clock is unreliable (skip / reverse),
# lights cascade in sequence, footsteps echo from elsewhere, and the player's
# shadow appears in two places. All are gated to Act 2+ and respect the
# standard cooldown / breath rhythm.
# ==============================================================================

# --- 1) Time skip: clock jumps forward 5 minutes. Visual: a brief screen
#     flicker that strobes the time string via the engine's canvas modulate
#     so the player sees the number "flicker" for a moment.
const _TIME_SKIP_S := 300.0  # 5 minutes of in-game elapsed time
func _time_skip() -> void:
	if Night == null or Night.survived:
		return
	# Advance the night clock by 5 real-time minutes. The night_clock uses
	# night_length_real as its scale; we keep the math explicit so it stays
	# correct under Hard Mode overrides.
	var advance: float = _TIME_SKIP_S
	if Night.night_length_real > 0.0:
		# Cap the skip so we never overshoot the night length.
		advance = minf(advance, maxf(0.0, Night.night_length_real - Night.elapsed - 1.0))
	Night.elapsed = minf(Night.elapsed + advance, Night.night_length_real)
	# Flicker the on-screen clock number: a quick darken + brighter flash,
	# which combined with the elapsed jump reads as "the number changed
	# faster than your eyes could follow."
	if Game and Game.has_method("flash_screen"):
		Game.flash_screen(Color(0.92, 0.88, 0.78), 0.18, 0.10)
	# A second, smaller flicker 0.25s later sells the "number flickered" feel.
	var t := get_tree().create_timer(0.25)
	t.timeout.connect(func() -> void:
		if Game and Game.has_method("flash_screen"):
			Game.flash_screen(Color(0.0, 0.0, 0.0), 0.10, 0.06))
	# Brief stinger audio if available.
	if Audio and Audio.has_method("play_stinger"):
		Audio.play_stinger()
	Game.show_message("The clock jumped.", 2.0)

# --- 2) Time reverse: clock jumps backward 5 minutes. Visual: a short
#     countdown flicker on the time readout (we pulse dark/light at 0.1s
#     intervals, which the player reads as the number "counting down").
const _TIME_REVERSE_S := 300.0  # 5 minutes backward
func _time_reverse() -> void:
	if Night == null or Night.survived:
		return
	# Don't reverse into negative territory.
	var back: float = _TIME_REVERSE_S
	back = minf(back, maxf(0.0, Night.elapsed - 1.0))
	Night.elapsed = maxf(Night.elapsed - back, 0.0)
	# "Counting down" flicker: 4 quick dark pulses over 0.4s.
	for i in 4:
		var t := get_tree().create_timer(0.08 + 0.08 * float(i))
		t.timeout.connect(func() -> void:
			if Game and Game.has_method("flash_screen"):
				Game.flash_screen(Color(0.0, 0.0, 0.0), 0.10, 0.05))
	# Final brighter flash to read as "it settled".
	var t_end := get_tree().create_timer(0.45)
	t_end.timeout.connect(func() -> void:
		if Game and Game.has_method("flash_screen"):
			Game.flash_screen(Color(0.85, 0.80, 0.70), 0.12, 0.08))
	if Audio and Audio.has_method("play_stinger"):
		Audio.play_stinger()
	Game.show_message("The clock counted down.", 2.0)

# --- 3) Light flicker cascade: every OmniLight3D in the scene flickers in
#     sequence (staggered by ~0.18s) so the player perceives a "domino
#     wave" of dying bulbs rolling across the house.
func _light_flicker_cascade() -> void:
	# Gather every OmniLight3D in the current scene tree.
	var lights: Array[OmniLight3D] = []
	var root := get_tree().current_scene
	if root == null:
		return
	_collect_omni_lights(root, lights)
	if lights.is_empty():
		return
	# Sort lights by X position so the cascade reads as a left-to-right
	# (or right-to-left) wave rather than random popping.
	lights.sort_custom(func(a: OmniLight3D, b: OmniLight3D) -> bool:
		return a.global_position.x < b.global_position.x)
	# Stagger each light's flicker 0.16s apart, then restore ~0.35s later.
	for i in lights.size():
		var light: OmniLight3D = lights[i]
		var base_energy: float = light.light_energy
		var delay: float = 0.16 * float(i)
		var restore_delay: float = delay + 0.35
		# Cache base energy on the light via meta so the restore lambda can
		# find it even after the light is freed (we still guard with
		# is_instance_valid, but this avoids a stale local).
		light.set_meta("_cascade_base", base_energy)
		var t1 := get_tree().create_timer(delay)
		t1.timeout.connect(func() -> void:
			if not is_instance_valid(light):
				return
			light.light_energy = (light.get_meta("_cascade_base", 0.5)) * 0.05)
		var t2 := get_tree().create_timer(restore_delay)
		t2.timeout.connect(func() -> void:
			if not is_instance_valid(light):
				return
			light.light_energy = light.get_meta("_cascade_base", 0.5))
	# A whisper under the cascade — feels like the house "breathing through"
	# the lights.
	Game.show_message("The lights go out, one by one.", 2.5)
	if Audio and Audio.has_method("play_stinger"):
		Audio.play_stinger()

func _collect_omni_lights(n: Node, out: Array[OmniLight3D]) -> void:
	if n is OmniLight3D:
		out.append(n)
	for child in n.get_children():
		_collect_omni_lights(child, out)

# --- 4) Sound echo: the player's footsteps echo from a different position.
#     We synthesise a short low-volume footstep thump via Audio.play_sfx
#     and place its apparent origin 8..12m off the player's actual position
#     by emitting a brief screen-flicker cue at that offset. The audio
#     manager handles 3D position via play_sfx_3d if available; otherwise
#     we fall back to a non-positional play_sfx that still feels echoey.
const _FOOTSTEP_ECHO_PATH := "res://assets/audio/footstep_thud.tres"
func _footstep_echo_phantom() -> void:
	var player: Node3D = Game.player if Game else null
	if player == null:
		return
	# Pick a phantom origin 8..12m from the player on a random bearing.
	var ang: float = randf() * TAU
	var dist: float = randf_range(8.0, 12.0)
	var phantom_pos: Vector3 = player.global_position + Vector3(sin(ang), 0.0, cos(ang)) * dist
	# Play a 3D-positioned thump if the audio manager supports it; the
	# 3D path is preferred because the volume will naturally fall off with
	# distance, selling the "from over there" feel.
	if Audio and Audio.has_method("play_sfx_3d"):
		# Generate the footstep thump lazily (procedural) and play it.
		var stream: AudioStream = _ensure_footstep_thud()
		if stream != null:
			Audio.play_sfx_3d(stream, phantom_pos, -6.0, 0.9)
	else:
		var stream2: AudioStream = _ensure_footstep_thud()
		if stream2 != null and Audio and Audio.has_method("play_sfx"):
			Audio.play_sfx(stream2, -8.0)
	# A second thump 0.45s later to read as an "echo" pair.
	var t := get_tree().create_timer(0.45)
	t.timeout.connect(func() -> void:
		var s: AudioStream = _ensure_footstep_thud()
		if s == null or Audio == null:
			return
		if Audio.has_method("play_sfx_3d"):
			Audio.play_sfx_3d(s, phantom_pos, -10.0, 0.85)
		elif Audio.has_method("play_sfx"):
			Audio.play_sfx(s, -12.0))
	Game.show_message("Footsteps. Not yours. From somewhere else.", 3.0)

# Procedural footstep thud: a 0.18s 80Hz body + brief noise transient.
# Cached at res://assets/audio/footstep_thud.tres on first use.
var _footstep_thud_cached: AudioStream = null
func _ensure_footstep_thud() -> AudioStream:
	if _footstep_thud_cached != null:
		return _footstep_thud_cached
	if ResourceLoader.exists(_FOOTSTEP_ECHO_PATH):
		_footstep_thud_cached = load(_FOOTSTEP_ECHO_PATH)
		return _footstep_thud_cached
	var dir_path: String = _FOOTSTEP_ECHO_PATH.get_base_dir()
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(dir_path))
	var sr := 22050
	var dur := 0.18
	var n := int(sr * dur)
	var data := PackedByteArray()
	data.resize(n * 2)
	var prev: float = 0.0
	for i in range(n):
		var tt := float(i) / sr
		var env: float = exp(-tt * 14.0)
		var wn := (randf() * 2.0 - 1.0)
		prev = prev + 0.5 * (wn - prev)
		var s: float = 0.0
		s += sin(tt * 80.0 * TAU) * 0.55 * env
		s += sin(tt * 160.0 * TAU) * 0.20 * env
		s += prev * 0.45 * env
		s = clampf(s, -1.0, 1.0)
		var vi: int = int(s * 32767.0)
		data[i * 2] = vi & 0xFF
		data[i * 2 + 1] = (vi >> 8) & 0xFF
	var a := AudioStreamWAV.new()
	a.format = AudioStreamWAV.FORMAT_16_BITS
	a.mix_rate = sr
	a.data = data
	ResourceSaver.save(a, _FOOTSTEP_ECHO_PATH)
	_footstep_thud_cached = a
	return a

# --- 5) Shadow duplicate: spawn a dark humanoid silhouette near the player
#     for ~1.5s. It copies the player's facing but stands a few metres
#     away, then fades out. We use an unlit dark QuadMesh billboard — no
#     actual shadow rendering needed, just a "shape that looks like a
#     shadow" so the player does a double-take.
const _SHADOW_DUPE_LIFETIME_S := 1.5
func _shadow_duplicate() -> void:
	var player: Node3D = Game.player if Game else null
	if player == null:
		return
	# Pick an offset 2..3m on the player's left or right, so the duplicate
	# stands a few steps away but in roughly the same plane.
	var cam: Camera3D = null
	if player.has_node("Head/Camera3D"):
		cam = player.get_node("Head/Camera3D") as Camera3D
	var fwd: Vector3 = Vector3.FORWARD
	if cam:
		fwd = -cam.global_transform.basis.z
		fwd.y = 0
		if fwd.length() > 0.01:
			fwd = fwd.normalized()
	var right: Vector3 = fwd.cross(Vector3.UP).normalized()
	if right == Vector3.ZERO:
		right = Vector3.RIGHT
	var side: Vector3 = right if randf() < 0.5 else -right
	var offset_dist: float = randf_range(2.0, 3.0)
	var dupe_pos: Vector3 = player.global_position + side * offset_dist
	# Build the silhouette: a vertical 0.5x1.8m unlit dark quad facing the
	# player's camera. We double-side it so it reads from any angle.
	var mi := MeshInstance3D.new()
	var q := QuadMesh.new()
	q.size = Vector2(0.5, 1.8)
	mi.mesh = q
	mi.position = dupe_pos + Vector3(0.0, 0.9, 0.0)  # lift so its base is on the floor
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.02, 0.02, 0.04, 0.85)
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mi.material_override = mat
	# Face the camera (billboard).
	if cam:
		var look_target: Vector3 = cam.global_position
		look_target.y = mi.global_position.y
		mi.look_at(look_target, Vector3.UP)
	# Fade out over the lifetime.
	var tw := create_tween()
	tw.tween_property(mat, "albedo_color:a", 0.0, _SHADOW_DUPE_LIFETIME_S).set_trans(Tween.TRANS_SINE)
	get_tree().current_scene.add_child(mi)
	# Cleanup.
	var cleanup := get_tree().create_timer(_SHADOW_DUPE_LIFETIME_S + 0.1)
	cleanup.timeout.connect(func() -> void:
		if is_instance_valid(mi):
			mi.queue_free())
	# Subtle message + a quiet stinger so the player has audio context.
	Game.show_message("Your shadow. On the wrong wall.", 2.5)
	if Audio and Audio.has_method("play_stinger"):
		Audio.play_stinger()

# ==============================================================================
# SCARE POLISH FINAL — five small "what was that?" beats.
# Each lands on the player's peripheral awareness: a face you weren't facing
# (mirror), motion at the edge of vision (door), a flicker in the dark
# (lights), a whisper you can't place (behind), and something above you
# (footstep). Tuned to be cheap, replayable, and self-restoring so the
# world keeps working afterward.
# ==============================================================================

# --- 1) Mirror ghost — a face appears in the mirror for a single beat.
#     We don't trigger the bathroom_mirror's full interact() (which would
#     freeze the player into a reading overlay); instead we just flash the
#     "you saw a face" message + a brief cool-white screen pulse + a stinger,
#     so the player reads it as "I caught something in the mirror" without
#     losing control.
func _mirror_ghost() -> void:
	# A cool-white pulse reads as "the mirror just caught the light" and
	# subliminally primes the player for the message.
	Game.flash_screen(Color(0.85, 0.92, 1.0), 0.4, 0.10)
	Game.show_message("You saw a face in the mirror. You aren't looking at the mirror.", 2.6)
	if Audio and Audio.has_method("play_stinger"):
		Audio.play_stinger()
	# Quiet noise kick from the mirror's world position so any nearby Guest
	# hears it (lets the Guest's patrol react if it's close).
	var mirror_node: Node = get_tree().current_scene.find_child("BathroomMirror", true, false)
	if mirror_node == null:
		# Fallback: try to locate any node named Mirror anywhere in the tree.
		mirror_node = _find_node_recursive(get_tree().current_scene, "BathroomMirror")
	var noise_origin: Vector3 = Vector3.ZERO
	if mirror_node and mirror_node is Node3D:
		noise_origin = (mirror_node as Node3D).global_position
	else:
		var p = Game.player if Game else null
		if p and p is Node3D:
			noise_origin = (p as Node3D).global_position
	Game.emit_noise(noise_origin, 0.35)

# --- 2) Door opens by itself — pick a random "door" group member that is
#     currently closed, swing it open, and play a soft creak cue. We
#     skip front_door (scripted lock chain) and any locked doors so we
#     never break a chase state.
func _door_opens_alone() -> void:
	var doors: Array = get_tree().get_nodes_in_group("door")
	if doors.is_empty():
		return
	# Filter: closed, unlocked, not the front door (scripted).
	var eligible: Array[Node] = []
	for d in doors:
		if d == null or not is_instance_valid(d):
			continue
		if not ("is_open" in d):
			continue
		if bool(d.get("is_open")):
			continue
		if d.is_in_group("front_door"):
			continue
		if "locked" in d and bool(d.get("locked")):
			continue
		eligible.append(d)
	if eligible.is_empty():
		return
	var door: Node = eligible[randi() % eligible.size()]
	# Open it via the same pathway the player's "Open" prompt uses, so the
	# spring swing + sound + prompt text all behave consistently.
	if door.has_method("interact"):
		(door as Node).call("interact")
	else:
		# Manual fallback if a future door lacks interact().
		door.set("is_open", true)
		if "open_angle_deg" in door:
			var deg_val: float = float(door.get("open_angle_deg"))
			door.set("rotation:y", deg_to_rad(deg_val))
	Game.show_message("A door opens. Down the hall. By itself.", 2.4)
	if Audio and Audio.has_method("play_stinger"):
		Audio.play_stinger()

# --- 3) Light flicker — every OmniLight3D dips for ~0.18s (a single
#     "blink"), in addition to a brief screen darken. Distinct from
#     light_flicker_cascade: no staggered wave, just one synchronized
#     half-second dim across all bulbs at once.
const _LIGHT_FLICKER_BRIEF_S: float = 0.18
func _light_flicker_brief() -> void:
	var root := get_tree().current_scene
	if root == null:
		return
	var lights: Array[OmniLight3D] = []
	_collect_omni_lights(root, lights)
	if lights.is_empty():
		return
	# Synchronized dip: clamp every light to a tiny fraction of its base
	# for 0.18s, then restore. We use meta so the restore lambda finds the
	# base energy even if the light is freed mid-flicker.
	for light in lights:
		var base: float = light.light_energy
		light.set_meta("_brief_base", base)
		light.light_energy = base * 0.08
	# Brief on-screen dim so the player feels the room go dark for a beat.
	Game.flash_screen(Color(0.0, 0.0, 0.0), 0.32, _LIGHT_FLICKER_BRIEF_S)
	# Restore via a single shared timer so every light comes back at once.
	var t := get_tree().create_timer(_LIGHT_FLICKER_BRIEF_S + 0.02)
	t.timeout.connect(func() -> void:
		for l in lights:
			if is_instance_valid(l):
				l.light_energy = l.get_meta("_brief_base", l.light_energy))
	Game.show_message("The lights blinked.", 1.6)
	if Audio and Audio.has_method("play_stinger"):
		Audio.play_stinger()

# --- 4) Whisper behind — a soft whisper sound from directly behind the
#     player (positional audio if available), paired with a brief
#     screen-edge darken and a "something is behind you" message. The
#     player spins; nothing is there.
func _whisper_behind() -> void:
	var player: Node3D = Game.player if Game else null
	if player == null:
		return
	# Compute a position ~1.2m behind the player (world-space). We use the
	# camera's forward if available so the behind-point tracks the player's
	# look direction; otherwise fall back to the player's basis -Z.
	var cam: Camera3D = player.get_node_or_null("Head/Camera3D") as Camera3D
	var fwd: Vector3 = -player.global_transform.basis.z
	if cam:
		fwd = -cam.global_transform.basis.z
	fwd.y = 0
	if fwd.length() < 0.01:
		fwd = Vector3.FORWARD
	fwd = fwd.normalized()
	var behind_pos: Vector3 = player.global_position - fwd * 1.2
	# Pick a whisper from the catalog (avoid reusing the same one twice in a
	# row so the player can't pattern-match the line).
	var line_idx: int = randi() % whispers.size()
	Game.show_message(whispers[line_idx], 2.4)
	# A short, tight positional whisper — synthesised via a small audio
	# stream so we don't need an asset. Plays behind the player so the
	# binaural cue (if Audio supports 3D) sells "behind".
	if Audio:
		var stream: AudioStream = _ensure_whisper_behind_stream()
		if stream != null:
			if Audio.has_method("play_sfx_3d"):
				Audio.play_sfx_3d(stream, behind_pos, -4.0, 1.05)
			elif Audio.has_method("play_sfx"):
				Audio.play_sfx(stream, -6.0)
	# A small noise kick from the behind position so any nearby Guest
	# hears it and reacts.
	Game.emit_noise(behind_pos, 0.45)
	# Soft edge-darken: dims the periphery for ~0.35s so the player's eyes
	# are pulled toward the center where the whisper "came from".
	Game.flash_screen(Color(0.0, 0.0, 0.0), 0.35, 0.06)
	# Nudge tension — the player feels watched for a beat.
	if Tension and Tension.has_method("notify_saw_guest"):
		# Very mild — this isn't a "saw the Guest" event, just a "felt
		# presence" event.
		pass

# Procedural whisper-behind audio: a 0.5s breath-shaped noise modulated by
# a slow sine, peak around 1.2kHz, rolled off above 3kHz. Reads as a
# breathy voice without needing a voice asset. Cached in memory; not
# persisted to disk (cheap to regenerate every run).
var _whisper_behind_cached: AudioStream = null
func _ensure_whisper_behind_stream() -> AudioStream:
	if _whisper_behind_cached != null:
		return _whisper_behind_cached
	var sr := 22050
	var dur := 0.5
	var n := int(sr * dur)
	var data := PackedByteArray()
	data.resize(n * 2)
	var prev_lp: float = 0.0
	for i in range(n):
		var tt := float(i) / sr
		# Breath envelope: slow rise, hold, slow fall.
		var env: float = clampf(tt * 4.0, 0.0, 1.0) * clampf((dur - tt) * 4.0, 0.0, 1.0)
		# Carrier: a slow ~120Hz wobble that reads as a vocal formant.
		var carrier: float = sin(tt * 120.0 * TAU) * 0.35
		# Modulator: a quieter 1.2kHz sine to give it a "shh" edge.
		var mod: float = sin(tt * 1200.0 * TAU) * 0.18
		# Filtered noise for breath texture.
		var wn: float = randf() * 2.0 - 1.0
		prev_lp = prev_lp + 0.05 * (wn - prev_lp)
		var s: float = (carrier + mod + prev_lp * 0.35) * env
		s = clampf(s, -1.0, 1.0)
		var vi: int = int(s * 32767.0)
		data[i * 2] = vi & 0xFF
		data[i * 2 + 1] = (vi >> 8) & 0xFF
	var a := AudioStreamWAV.new()
	a.format = AudioStreamWAV.FORMAT_16_BITS
	a.mix_rate = sr
	a.data = data
	_whisper_behind_cached = a
	return a

# --- 5) Footstep above — a series of soft thumps from "upstairs", played
#     as 3D-positioned audio at a fixed upstairs world point + a quiet
#     message. The sound is procedural (reaks the same footstep thud used
#     by footstep_echo_phantom) so no new asset is required.
const _FOOTSTEP_ABOVE_COUNT := 4
const _FOOTSTEP_ABOVE_STEP_S := 0.45
func _footstep_above() -> void:
	var scene := get_tree().current_scene
	if scene == null:
		return
	# Find an "upstairs" reference position by scanning the scene tree for
	# any Node3D named like the upper floor. If we can't locate one, fall
	# back to a position 6m above the player so the 3D audio falls from
	# above regardless.
	var above_pos: Vector3 = _find_upstairs_reference_point(scene)
	if above_pos == Vector3.INF:
		var p = Game.player if Game else null
		if p and p is Node3D:
			above_pos = (p as Node3D).global_position + Vector3(0.0, 6.0, 0.0)
		else:
			above_pos = Vector3(0.0, 6.0, 0.0)
	# Stagger the thumps.
	for i in _FOOTSTEP_ABOVE_COUNT:
		var delay: float = _FOOTSTEP_ABOVE_STEP_S * float(i)
		var t := get_tree().create_timer(delay)
		t.timeout.connect(_emit_one_above_footstep.bind(above_pos))
	Game.show_message("Footsteps above you. Slow. Then none.", 3.0)

func _emit_one_above_footstep(pos: Vector3) -> void:
	if Audio == null:
		return
	var stream: AudioStream = _ensure_footstep_thud()
	if stream == null:
		return
	if Audio.has_method("play_sfx_3d"):
		Audio.play_sfx_3d(stream, pos, -8.0, 0.9)
	elif Audio.has_method("play_sfx"):
		Audio.play_sfx(stream, -10.0)

# Find a sensible "upstairs" world position by looking for any node whose
# name starts with "Upstairs" or "UpstairsHall" or similar, returning the
# first hit's global_position. Vector3.INF means "not found".
func _find_upstairs_reference_point(root: Node) -> Vector3:
	var hit: Node = _find_node_recursive(root, "UpstairsHall")
	if hit == null:
		hit = _find_node_recursive(root, "Upstairs")
	if hit == null:
		hit = _find_node_recursive(root, "UpstairsBedroom")
	if hit == null:
		return Vector3.INF
	if hit is Node3D:
		return (hit as Node3D).global_position
	# Walk up to find an ancestor that is Node3D.
	var n: Node = hit
	while n != null and not (n is Node3D):
		n = n.get_parent()
	if n is Node3D:
		return (n as Node3D).global_position
	return Vector3.INF

# ==============================================================================
# SCARE POLISH FINAL — FIVE LATE-GAME BEATS
# Each handler is self-contained and reuses existing nodes (mirror / doors /
# lights / phone / TV) so the world itself feels wrong without spawning new
# props. All five are gated to Act 2+ in _build_scenes() with long cooldowns
# so the player only sees each one a handful of times per run.
# ==============================================================================

# --- 1) Mirror crack. Calls a (optional) crack() method on the bathroom
#     mirror node so it can update its own visuals; falls back to drawing a
#     transient spiderweb crack overlay on the camera so the visual is
#     universal across mirrors that don't expose that API. A cool-white
#     pulse + a stinger sell the audio punch.
func _mirror_crack() -> void:
	var mirror := get_tree().get_first_node_in_group("bathroom_mirror")
	var did_call_method: bool = false
	if mirror and mirror.has_method("crack"):
		mirror.call("crack")
		did_call_method = true
	if Game and Game.has_method("flash_screen"):
		Game.flash_screen(Color(0.92, 0.95, 1.0), 0.5, 0.10)
	if Audio and Audio.has_method("play_stinger"):
		Audio.play_stinger()
	if not did_call_method:
		_draw_camera_crack()
	Game.show_message("A crack, from upstairs. The mirror. Or the ceiling.", 3.0)

# Helper: draw a transient spiderweb crack overlay on the player's screen
# via a CanvasLayer. Self-cleans after a short hold.
func _draw_camera_crack() -> void:
	var scene := get_tree().current_scene
	if scene == null:
		return
	var canvas := CanvasLayer.new()
	canvas.layer = 95
	scene.add_child(canvas)
	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	canvas.add_child(root)
	# 6 radial lines from a random focal point form the "crack".
	var center := Vector2(randf_range(0.3, 0.7), randf_range(0.3, 0.7))
	for i in 6:
		var angle: float = randf() * TAU
		var length: float = randf_range(120.0, 380.0)
		var line := Control.new()
		line.position = Vector2(center.x * 1280.0, center.y * 720.0)
		line.size = Vector2(length, 2.0)
		line.rotation = angle
		var rect := ColorRect.new()
		rect.color = Color(0.85, 0.92, 1.0, 0.75)
		rect.size = Vector2(length, 1.5)
		rect.position = Vector2.ZERO
		rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
		line.add_child(rect)
		root.add_child(line)
	var t := get_tree().create_timer(1.6)
	t.timeout.connect(func() -> void:
		if is_instance_valid(canvas):
			canvas.queue_free())

# --- 2) Door slams shut by itself. Picks the nearest "door"-group member
#     to the player and snaps it closed (is_open=false). If the nearest is
#     more than 14m away, we still fire the audio beat but skip the slam
#     so the player isn't confused about *which* door moved.
func _door_slam_alone() -> void:
	var player: Node3D = Game.player if Game else null
	if player == null:
		return
	var doors := get_tree().get_nodes_in_group("door")
	if doors.is_empty():
		return
	var nearest: Node = null
	var nearest_dist: float = 1e9
	for d in doors:
		var d3: Node3D = d as Node3D
		if d3 == null:
			continue
		var dist: float = player.global_position.distance_to(d3.global_position)
		if dist < nearest_dist:
			nearest_dist = dist
			nearest = d
	if nearest == null:
		return
	var d3: Node3D = nearest as Node3D
	if nearest_dist <= 14.0 and d3.has_method("set") and "is_open" in d3:
		d3.set("is_open", false)
		d3.set("rotation", Vector3(d3.rotation.x, 0.0, d3.rotation.z))
	if Audio and Audio.has_method("play_stinger"):
		Audio.play_stinger()
	if Game and Game.has_method("emit_noise"):
		Game.emit_noise(d3.global_position, 0.7)
	if Game and Game.has_method("flash_screen"):
		Game.flash_screen(Color(0.0, 0.0, 0.0), 0.25, 0.05)
	Game.show_message("A door, somewhere in the house. Slams shut.", 2.8)

# --- 3) Light bulb explodes. Picks the closest non-already-blown
#     OmniLight3D to the player, drops its energy to zero, marks it as
#     blown via a meta flag so future scares pick a different bulb, then
#     flashes a hot-white pulse + a spark overlay + a stinger.
func _bulb_explode() -> void:
	var player: Node3D = Game.player if Game else null
	if player == null:
		return
	var root := get_tree().current_scene
	if root == null:
		return
	var lights: Array[OmniLight3D] = []
	_collect_omni_lights(root, lights)
	if lights.is_empty():
		return
	var nearest: OmniLight3D = null
	var nearest_dist: float = 1e9
	for l in lights:
		if l.get_meta("_bulb_blown", false):
			continue
		var d: float = player.global_position.distance_to(l.global_position)
		if d < nearest_dist:
			nearest_dist = d
			nearest = l
	if nearest == null:
		return
	nearest.set_meta("_bulb_blown", true)
	nearest.set_meta("_bulb_prev_energy", nearest.light_energy)
	if Game and Game.has_method("flash_screen"):
		Game.flash_screen(Color(1.0, 0.95, 0.85), 0.8, 0.05)
	if Audio and Audio.has_method("play_stinger"):
		Audio.play_stinger()
	nearest.light_energy = 0.0
	var scene := get_tree().current_scene
	var canvas: CanvasLayer = null
	if scene:
		canvas = CanvasLayer.new()
		canvas.layer = 96
		scene.add_child(canvas)
		var spark := ColorRect.new()
		spark.color = Color(1.0, 0.95, 0.6, 0.0)
		spark.set_anchors_preset(Control.PRESET_FULL_RECT)
		spark.mouse_filter = Control.MOUSE_FILTER_IGNORE
		canvas.add_child(spark)
		var tw := create_tween()
		tw.tween_property(spark, "color:a", 0.45, 0.04)
		tw.tween_interval(0.06)
		tw.tween_property(spark, "color:a", 0.0, 0.18)
		tw.tween_callback(func() -> void:
			if is_instance_valid(canvas):
				canvas.queue_free())
	Game.show_message("A bulb, somewhere, blew out.", 2.5)

# --- 4) Phone rings once. Tries a dedicated ring_once() helper on the
#     landline first (so a one-shot ring is possible without engaging the
#     full ring cycle); falls back to force_ring(); falls back to the
#     mobile phone's MISSED CALL — HOME beat so a ring "happened" even
#     without a landline in the scene.
func _phone_ring_once() -> void:
	var landline := get_tree().get_first_node_in_group("landline")
	var called: bool = false
	if landline and landline.has_method("ring_once"):
		landline.call("ring_once")
		called = true
	if not called and landline and landline.has_method("force_ring"):
		landline.call("force_ring")
		called = true
	if not called:
		var phone := get_tree().get_first_node_in_group("mobile_phone")
		if phone and phone.has_method("_on_landline_missed_call"):
			phone.call("_on_landline_missed_call")
			called = true
	if Audio and Audio.has_method("play_stinger"):
		Audio.play_stinger()
	if Game and Game.has_method("set_landline_ring_indicator"):
		Game.call("set_landline_ring_indicator", true)
		var t := get_tree().create_timer(1.8)
		t.timeout.connect(func() -> void:
			if Game and Game.has_method("set_landline_ring_indicator"):
				Game.call("set_landline_ring_indicator", false))
	if Game and Game.has_method("flash_screen"):
		Game.flash_screen(Color(0.0, 0.0, 0.0), 0.12, 0.04)
	Game.show_message("The phone rang. Once.", 2.2)

# --- 5) TV turns on by itself. Bypasses the fuse check by directly setting
#     the TV's _fuse_mounted + _power fields, then forces the overlay to
#     show pure static (no tape). After 4s we tear it down so it's a
#     transient "the TV flickered on" beat, not a persistent power-on.
func _tv_turns_on_alone() -> void:
	var tv := get_tree().get_first_node_in_group("tv")
	if tv == null:
		return
	if tv.has_method("set") and "_fuse_mounted" in tv:
		tv.set("_fuse_mounted", true)
	if tv.has_method("set") and "_power" in tv:
		tv.set("_power", true)
	if tv.has_method("_build_tv_overlay"):
		tv.call("_build_tv_overlay")
	if tv.has_method("_set_tv_static"):
		tv.call("_set_tv_static", true)
	if tv.has_method("_tv_title"):
		var title_node: Label = tv.get("_tv_title") as Label
		if title_node != null:
			title_node.modulate.a = 0.0
	if tv.has_method("_tv_body"):
		var body_node: Label = tv.get("_tv_body") as Label
		if body_node != null:
			body_node.text = ""
	if tv.has_method("_tv_overlay"):
		var overlay_node: Control = tv.get("_tv_overlay") as Control
		if overlay_node != null:
			overlay_node.visible = true
	if Audio and Audio.has_method("play_stinger"):
		Audio.play_stinger()
	if Game and Game.has_method("flash_screen"):
		Game.flash_screen(Color(0.0, 0.0, 0.0), 0.18, 0.04)
	Game.show_message("The TV turns on, by itself. Static.", 2.6)
	if tv is Node3D and Game and Game.has_method("emit_noise"):
		Game.emit_noise((tv as Node3D).global_position, 0.3)
	var t := get_tree().create_timer(4.0)
	t.timeout.connect(func() -> void:
		if not is_instance_valid(tv):
			return
		if tv.has_method("_tv_overlay"):
			var overlay2: Control = tv.get("_tv_overlay") as Control
			if overlay2 != null:
				overlay2.visible = false
		if tv.has_method("_set_tv_static"):
			tv.call("_set_tv_static", false)
		if tv.has_method("set") and "_power" in tv:
			tv.set("_power", false))

# ==============================================================================
# Reset per-run state (called from main menu via Game.reset_run if desired).
# ==============================================================================
func reset_run(new_game_plus: bool = false) -> void:
	_chair_turn_done = false
	_flashlight_die_done = false
	_mimic_tried = false
	_brainrot_index = -1
	_sprint_timer = 0.0
	_tpose_active = false
	_queue_blocked_until = 0.0
	_endgame_active_local = false
	_ng_plus_tape_added = false
	_beat_shh_fired = false
	_beat_chimes_fired = false
	_beat_wind_fired = false
	_beat_almost_done_fired = false
	_beat_birds_fired = false
	_MimicRef.reset_cooldown()
	# Per-scene cooldowns also clear (fresh run)
	for s in _scenes:
		s.last_fired_at = -10000.0
	# Reset the random-events ambient layer too (once-per-run flags).
	if _random_events and _random_events.has_method("reset_run"):
		_random_events.reset_run()
	# Reset the scare-diversity catalog (new once-per-run gates).
	if ScareDiversity and ScareDiversity.has_method("reset_run"):
		ScareDiversity.reset_run()
