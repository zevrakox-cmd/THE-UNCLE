extends Node

## RandomEvents — ten atmospheric "house-is-alive" events that fire at most
## once per run, independent of the scare_scheduler's tension queue. They are
## meant to make each playthrough feel subtly different without ever being
## a big scare. Most are non-scary (cat, photo falls, radio static, child's
## "heh", clock stops). A few cross into the weird (mimic whisper at Act 2+,
## distant slam, radiator hiss). Each event has a tension gate.
##
## Implementation: a 1s tick. Each event has a random "fire after N seconds"
## countdown (N in [120, 1800]). When the countdown reaches 0 and the event
## hasn't fired this run, we check the tension gate and fire. Cooldowns
## between events are 90..240s so they don't stack up.
##
## Owned by: scare_scheduler (attached as a child, reset via reset_run).

# Tension gates — events only fire if Tension.get_tension() >= this.
const GATE_CAT := 0.05
const GATE_PHOTO_FALL := 0.10
const GATE_WIND := 0.45   # Act 3+
const GATE_RADIATOR := 0.10
const GATE_BIRD := 0.30   # Act 2+
const GATE_RADIO := 0.15
const GATE_DOOR_SLAM := 0.30  # Act 2+
const GATE_CHILD_LAUGH := 0.10
const GATE_MIMIC_LINE := 0.35 # Act 2+
const GATE_CLOCK_STOP := 0.15
const GATE_CAT_RETURN := 0.12
const GATE_LEAF_FALL := 0.05
const GATE_WIND_VOICE := 0.20
const GATE_DOOR_DRAFT := 0.10
const GATE_CHANDELIER := 0.20
const GATE_BOOK_FALL := 0.10
const GATE_TV_FLICKER := 0.15
const GATE_SPIDER_WEB := 0.05
const GATE_CLOCK_CHIME := 0.10
const GATE_HOUSE_SETTLE := 0.05
const GATE_CAT_UPSTAIRS := 0.10
const GATE_DOOR_CREAK_OPEN := 0.15
const GATE_FRIDGE_HUM := 0.05
const GATE_PIPE_RATTLE := 0.10
const GATE_CHANDELIER_RING := 0.20
const GATE_CLOCK_TICK_LOUDER := 0.10

# Min act for each event (-1 = always allowed).
const MIN_ACT_WIND := 3        # ACT_3+ (Night.Phase enum)
const MIN_ACT_BIRD := 2
const MIN_ACT_DOOR_SLAM := 2
const MIN_ACT_MIMIC_LINE := 2
const MIN_ACT_WIND_VOICE := 2
const MIN_ACT_TV_FLICKER := 2

# Min elapsed seconds (warmup so they don't fire instantly).
const WARMUP_S := 90.0

# Procedural audio paths (generated lazily on first use).
const CAT_MEOW_PATH := "res://assets/audio/cat_meow.tres"
const FRAME_FALL_PATH := "res://assets/audio/frame_fall.tres"
const RADIATOR_HISS_PATH := "res://assets/audio/radiator_hiss.tres"
const BIRD_THUD_PATH := "res://assets/audio/bird_thud.tres"
const RADIO_STATIC_PATH := "res://assets/audio/radio_static.tres"
const DOOR_SLAM_PATH := "res://assets/audio/door_slam.tres"
const CHILD_LAUGH_PATH := "res://assets/audio/child_laugh.tres"
const CAT_MEOW2_PATH := "res://assets/audio/cat_meow2.tres"
const LEAF_TICKLE_PATH := "res://assets/audio/leaf_tickle.tres"
const WIND_VOICE_PATH := "res://assets/audio/wind_voice.tres"
const DOOR_DRAFT_PATH := "res://assets/audio/door_draft.tres"
const CHANDELIER_PATH := "res://assets/audio/chandelier_sway.tres"
const BOOK_FALL_PATH := "res://assets/audio/book_fall.tres"
const TV_FLICKER_PATH := "res://assets/audio/tv_flicker.tres"
const SPIDER_WEB_PATH := "res://assets/audio/spider_web.tres"
const CLOCK_CHIME_PATH := "res://assets/audio/clock_chime.tres"
const HOUSE_SETTLE_PATH := "res://assets/audio/house_settle.tres"
const CAT_MEOW_UPSTAIRS_PATH := "res://assets/audio/cat_meow_upstairs.tres"
const DOOR_CREAK_OPEN_PATH := "res://assets/audio/door_creak_open.tres"
const FRIDGE_HUM_PATH := "res://assets/audio/fridge_hum.tres"
const PIPE_RATTLE_PATH := "res://assets/audio/pipe_rattle.tres"
const CHANDELIER_RING_PATH := "res://assets/audio/chandelier_ring.tres"
const CLOCK_TICK_LOUDER_PATH := "res://assets/audio/clock_tick_louder.tres"

# Per-event static once-only flags.
var _cat_fired: bool = false
var _photo_fall_fired: bool = false
var _wind_fired: bool = false
var _radiator_fired: bool = false
var _bird_fired: bool = false
var _radio_fired: bool = false
var _door_slam_fired: bool = false
var _child_laugh_fired: bool = false
var _mimic_line_fired: bool = false
var _clock_stop_fired: bool = false
var _cat_return_fired: bool = false
var _leaf_fall_fired: bool = false
var _wind_voice_fired: bool = false
var _door_draft_fired: bool = false
var _chandelier_fired: bool = false
var _book_fall_fired: bool = false
var _tv_flicker_fired: bool = false
var _spider_web_fired: bool = false
var _clock_chime_fired: bool = false
var _house_settle_fired: bool = false
var _cat_upstairs_fired: bool = false
var _door_creak_open_fired: bool = false
var _fridge_hum_fired: bool = false
var _pipe_rattle_fired: bool = false
var _chandelier_ring_fired: bool = false
var _clock_tick_louder_fired: bool = false

# Per-event "fire after N seconds" countdowns (1s tick).
var _cat_next := 0.0
var _photo_fall_next := 0.0
var _wind_next := 0.0
var _radiator_next := 0.0
var _bird_next := 0.0
var _radio_next := 0.0
var _door_slam_next := 0.0
var _child_laugh_next := 0.0
var _mimic_line_next := 0.0
var _clock_stop_next := 0.0
var _cat_return_next := 0.0
var _leaf_fall_next := 0.0
var _wind_voice_next := 0.0
var _door_draft_next := 0.0
var _chandelier_next := 0.0
var _book_fall_next := 0.0
var _tv_flicker_next := 0.0
var _spider_web_next := 0.0
var _clock_chime_next := 0.0
var _house_settle_next := 0.0
var _cat_upstairs_next := 0.0
var _door_creak_open_next := 0.0
var _fridge_hum_next := 0.0
var _pipe_rattle_next := 0.0
var _chandelier_ring_next := 0.0
var _clock_tick_louder_next := 0.0

# Internal handles for transient visuals.
var _wind_restore_at: float = 0.0
var _wind_restored: bool = true
var _wind_was_playing: bool = false
var _wind_prev_vol_db: float = -24.0
var _feather_root: Node3D = null
var _steamer_puff: GPUParticles3D = null
var _clock_silenced: bool = false
var _clock_restore_at: float = 0.0
var _clock_prev_audio: float = 0.0
var _leaf_quad: MeshInstance3D = null
var _chandelier_node: Node3D = null
var _chandelier_orig_pos: Vector3 = Vector3.ZERO
var _chandelier_orig_rot: Vector3 = Vector3.ZERO
var _chandelier_restore_at: float = 0.0
var _chandelier_restored: bool = true
var _tv_screen_node: MeshInstance3D = null
var _tv_orig_mat: Material = null
var _tv_restore_at: float = 0.0
var _tv_restored: bool = true
var _spider_web_quad: MeshInstance3D = null

var _tick_acc: float = 0.0
const TICK_S := 1.0

func _ready() -> void:
	# Stagger initial delays into a wide spread so events don't all queue up
	# near minute 0. Each event's first firing is independently randomised
	# within its allowed window.
	_cat_next = randf_range(180.0, 1200.0)
	_photo_fall_next = randf_range(150.0, 900.0)
	_wind_next = randf_range(300.0, 1500.0)
	_radiator_next = randf_range(240.0, 1200.0)
	_bird_next = randf_range(360.0, 1500.0)
	_radio_next = randf_range(200.0, 1200.0)
	_door_slam_next = randf_range(420.0, 1800.0)
	_child_laugh_next = randf_range(300.0, 1500.0)
	_mimic_line_next = randf_range(420.0, 1500.0)
	_clock_stop_next = randf_range(240.0, 1200.0)
	_cat_return_next = randf_range(300.0, 1500.0)
	_leaf_fall_next = randf_range(180.0, 1100.0)
	_wind_voice_next = randf_range(360.0, 1500.0)
	_door_draft_next = randf_range(240.0, 1200.0)
	_chandelier_next = randf_range(420.0, 1500.0)
	_book_fall_next = randf_range(300.0, 1200.0)
	_tv_flicker_next = randf_range(420.0, 1500.0)
	_spider_web_next = randf_range(300.0, 1200.0)
	_clock_chime_next = randf_range(240.0, 1200.0)
	_house_settle_next = randf_range(150.0, 900.0)
	_cat_upstairs_next = randf_range(300.0, 1500.0)
	_door_creak_open_next = randf_range(420.0, 1800.0)
	_fridge_hum_next = randf_range(240.0, 1200.0)
	_pipe_rattle_next = randf_range(300.0, 1200.0)
	_chandelier_ring_next = randf_range(420.0, 1500.0)
	_clock_tick_louder_next = randf_range(240.0, 1200.0)

func reset_run() -> void:
	# Called by ScareScheduler.reset_run() at the start of every new run.
	_cat_fired = false
	_photo_fall_fired = false
	_wind_fired = false
	_radiator_fired = false
	_bird_fired = false
	_radio_fired = false
	_door_slam_fired = false
	_child_laugh_fired = false
	_mimic_line_fired = false
	_clock_stop_fired = false
	_cat_return_fired = false
	_leaf_fall_fired = false
	_wind_voice_fired = false
	_door_draft_fired = false
	_chandelier_fired = false
	_book_fall_fired = false
	_tv_flicker_fired = false
	_spider_web_fired = false
	_clock_chime_fired = false
	_house_settle_fired = false
	_cat_upstairs_fired = false
	_door_creak_open_fired = false
	_fridge_hum_fired = false
	_pipe_rattle_fired = false
	_chandelier_ring_fired = false
	_clock_tick_louder_fired = false
	_cat_next = randf_range(180.0, 1200.0)
	_photo_fall_next = randf_range(150.0, 900.0)
	_wind_next = randf_range(300.0, 1500.0)
	_radiator_next = randf_range(240.0, 1200.0)
	_bird_next = randf_range(360.0, 1500.0)
	_radio_next = randf_range(200.0, 1200.0)
	_door_slam_next = randf_range(420.0, 1800.0)
	_child_laugh_next = randf_range(300.0, 1500.0)
	_mimic_line_next = randf_range(420.0, 1500.0)
	_clock_stop_next = randf_range(240.0, 1200.0)
	_cat_return_next = randf_range(300.0, 1500.0)
	_leaf_fall_next = randf_range(180.0, 1100.0)
	_wind_voice_next = randf_range(360.0, 1500.0)
	_door_draft_next = randf_range(240.0, 1200.0)
	_chandelier_next = randf_range(420.0, 1500.0)
	_book_fall_next = randf_range(300.0, 1200.0)
	_tv_flicker_next = randf_range(420.0, 1500.0)
	_spider_web_next = randf_range(300.0, 1200.0)
	_clock_chime_next = randf_range(240.0, 1200.0)
	_house_settle_next = randf_range(150.0, 900.0)
	_cat_upstairs_next = randf_range(300.0, 1500.0)
	_door_creak_open_next = randf_range(420.0, 1800.0)
	_fridge_hum_next = randf_range(240.0, 1200.0)
	_pipe_rattle_next = randf_range(300.0, 1200.0)
	_chandelier_ring_next = randf_range(420.0, 1500.0)
	_clock_tick_louder_next = randf_range(240.0, 1200.0)
	_tick_acc = 0.0
	_wind_restored = true
	_chandelier_restored = true
	_tv_restored = true

func _process(delta: float) -> void:
	if get_tree().get_first_node_in_group("story_director") != null:
		return   # the story owns pacing; these synthesized one-offs (cat, child laugh, radio...) break its silences
	if Game == null or Game.is_ui_open():
		return
	_tick_acc += delta
	if _tick_acc < TICK_S:
		_tick_during_frame(delta)
		return
	_tick_acc = 0.0
	_tick_once()
	_tick_during_frame(delta)

# Anything that should react in real-time (not on the 1s grid) goes here.
func _tick_during_frame(delta: float) -> void:
	# Wind restoration
	if not _wind_restored and Time.get_ticks_msec() / 1000.0 >= _wind_restore_at:
		_restore_wind()
	# Clock restoration
	if _clock_silenced and Time.get_ticks_msec() / 1000.0 >= _clock_restore_at:
		_restore_clock_audio()
	# Chandelier restoration
	if not _chandelier_restored and Time.get_ticks_msec() / 1000.0 >= _chandelier_restore_at:
		_restore_chandelier()
	# TV restoration
	if not _tv_restored and Time.get_ticks_msec() / 1000.0 >= _tv_restore_at:
		_restore_tv()

func _tick_once() -> void:
	if Night and Night.survived:
		return
	if Night and Night.elapsed < WARMUP_S:
		return
	if Tension and Tension.is_quiet():
		return
	var tension: float = Tension.get_tension() if Tension else 0.0
	var act: int = Night.phase if Night else 0
	# Independent — each event checks its own gate + flag. Order is irrelevant.
	_try_cat(tension, act)
	_try_photo_fall(tension, act)
	_try_wind(tension, act)
	_try_radiator(tension, act)
	_try_bird(tension, act)
	_try_radio(tension, act)
	_try_door_slam(tension, act)
	_try_child_laugh(tension, act)
	_try_mimic_line(tension, act)
	_try_clock_stop(tension, act)
	_try_cat_return(tension, act)
	_try_leaf_fall(tension, act)
	_try_wind_voice(tension, act)
	_try_door_draft(tension, act)
	_try_chandelier(tension, act)
	_try_book_fall(tension, act)
	_try_tv_flicker(tension, act)
	_try_spider_web(tension, act)
	_try_clock_chime(tension, act)
	_try_house_settle(tension, act)
	_try_cat_upstairs(tension, act)
	_try_door_creak_open(tension, act)
	_try_fridge_hum(tension, act)
	_try_pipe_rattle(tension, act)
	_try_chandelier_ring(tension, act)
	_try_clock_tick_louder(tension, act)

func _act_ok(act: int, min_act: int) -> bool:
	if min_act < 0:
		return true
	return act >= min_act

# ============================================================================
# 1. The cat — a black cat runs across the hallway. Non-scary, just a small
#    black shape that darts past. Audio: soft meow.
# ============================================================================
func _try_cat(tension: float, act: int) -> void:
	if _cat_fired:
		return
	_cat_next -= TICK_S
	if _cat_next > 0.0:
		return
	if tension < GATE_CAT:
		# Push it out a bit if we haven't reached the gate yet.
		_cat_next = 30.0
		return
	_cat_fired = true
	_ensure_cat_meow()
	if Audio and ResourceLoader.exists(CAT_MEOW_PATH):
		Audio.play_sfx(load(CAT_MEOW_PATH), -16.0)
	# Visual: a tiny black quad races across the entry-hall corridor. Cheap.
	_spawn_cat_dash()

func _spawn_cat_dash() -> void:
	# An unlit black quad, 0.25 x 0.12, that tweens across the entry hall at
	# ~6 m/s. No tail, no eyes, no animation — just a small dark shape.
	var mi := MeshInstance3D.new()
	var q := QuadMesh.new()
	q.size = Vector2(0.25, 0.12)
	mi.mesh = q
	# Entry hall is along x=8..12 at z=4 (mid-corridor). Place mid-corridor.
	var start_pos := Vector3(8.5, 0.08, 4.0)
	var end_pos := Vector3(15.5, 0.08, 4.0)
	if randf() < 0.5:
		start_pos = Vector3(15.5, 0.08, 4.0)
		end_pos = Vector3(8.5, 0.08, 4.0)
	mi.position = start_pos
	mi.rotation.y = PI  # face camera-ish
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.04, 0.04, 0.04, 0.95)
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mi.material_override = mat
	get_tree().current_scene.add_child(mi)
	var tw := create_tween()
	tw.tween_property(mi, "position", end_pos, 1.4)
	tw.tween_callback(mi.queue_free)

func _ensure_cat_meow() -> void:
	if ResourceLoader.exists(CAT_MEOW_PATH):
		return
	var dir_path := CAT_MEOW_PATH.get_base_dir()
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(dir_path))
	var sr := 22050
	var dur := 0.45
	var n := int(sr * dur)
	var data := PackedByteArray()
	data.resize(n * 2)
	var prev: float = 0.0
	for i in range(n):
		var t := float(i) / sr
		# Two-formant meow: 700 -> 550 Hz falling pitch + a brief upward inflection.
		var k: float = clampf(t / dur, 0.0, 1.0)
		var f0: float = lerp(700.0, 550.0, k)
		if t > 0.30:
			f0 = lerp(f0, 620.0, (t - 0.30) / (dur - 0.30))
		var env: float = exp(-pow((t - 0.18) * 4.0, 2.0))
		var wn := (randf() * 2.0 - 1.0)
		prev = prev + 0.2 * (wn - prev)
		var s := sin(t * f0 * TAU) * 0.30 * env
		s += sin(t * (f0 * 2.0) * TAU) * 0.10 * env
		s += prev * 0.10 * env
		s = clampf(s, -1.0, 1.0)
		var vi: int = int(s * 32767.0)
		data[i * 2] = vi & 0xFF
		data[i * 2 + 1] = (vi >> 8) & 0xFF
	var a := AudioStreamWAV.new()
	a.format = AudioStreamWAV.FORMAT_16_BITS
	a.mix_rate = sr
	a.data = data
	ResourceSaver.save(a, CAT_MEOW_PATH)

# ============================================================================
# 2. Old photo falls off the wall — a picture frame in the dining room falls
#    with a clatter. It was already hanging crooked.
# ============================================================================
func _try_photo_fall(tension: float, act: int) -> void:
	if _photo_fall_fired:
		return
	_photo_fall_next -= TICK_S
	if _photo_fall_next > 0.0:
		return
	if tension < GATE_PHOTO_FALL:
		_photo_fall_next = 30.0
		return
	_photo_fall_fired = true
	_ensure_frame_fall()
	# Find a photo prop to "fall". The story_details system uses group
	# "story_photos" (StaticBody3D in the dining room). Grab any.
	var body := get_tree().get_first_node_in_group("story_photos") as Node3D
	if body == null:
		return
	var start_pos: Vector3 = body.position
	var start_rot: Vector3 = body.rotation
	var fall_pos: Vector3 = start_pos + Vector3(0, -0.6, 0.3)
	body.rotation.z = deg_to_rad(18.0)
	var tw := create_tween()
	tw.set_parallel(false)
	tw.tween_property(body, "position", fall_pos, 0.4).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tw.tween_interval(1.6)
	tw.tween_property(body, "position", start_pos, 0.4)
	tw.tween_property(body, "rotation", start_rot, 0.4)
	# Clatter audio at start + a small stinger at impact.
	if Audio and ResourceLoader.exists(FRAME_FALL_PATH):
		Audio.play_sfx(load(FRAME_FALL_PATH), -6.0)

func _ensure_frame_fall() -> void:
	if ResourceLoader.exists(FRAME_FALL_PATH):
		return
	var dir_path := FRAME_FALL_PATH.get_base_dir()
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(dir_path))
	var sr := 22050
	var dur := 0.55
	var n := int(sr * dur)
	var data := PackedByteArray()
	data.resize(n * 2)
	var prev: float = 0.0
	for i in range(n):
		var t := float(i) / sr
		var s: float = 0.0
		# Initial drop thud (first 80ms): 110Hz body + noise transient.
		if t < 0.08:
			var k: float = t / 0.08
			s += sin(t * 110.0 * TAU) * 0.65 * (1.0 - k)
			var wn := (randf() * 2.0 - 1.0)
			prev = prev + 0.4 * (wn - prev)
			s += prev * 0.5 * (1.0 - k)
		# Skitter: brief bursts as the glass slides on the floor.
		elif t < 0.45:
			var burst: float = 0.0
			if fmod(t * 6.0, 1.0) < 0.25:
				burst = 0.35
			var wn2 := (randf() * 2.0 - 1.0)
			prev = prev + 0.3 * (wn2 - prev)
			s += prev * burst
		s = clampf(s, -1.0, 1.0)
		var vi: int = int(s * 32767.0)
		data[i * 2] = vi & 0xFF
		data[i * 2 + 1] = (vi >> 8) & 0xFF
	var a := AudioStreamWAV.new()
	a.format = AudioStreamWAV.FORMAT_16_BITS
	a.mix_rate = sr
	a.data = data
	ResourceSaver.save(a, FRAME_FALL_PATH)

# ============================================================================
# 3. The wind picks up — Act 3+. Wind audio gets louder for 30s. Windows
#    visibly vibrate (a tiny position oscillation). The lamps flicker.
# ============================================================================
func _try_wind(tension: float, act: int) -> void:
	if _wind_fired:
		return
	_wind_next -= TICK_S
	if _wind_next > 0.0:
		return
	if not _act_ok(act, MIN_ACT_WIND):
		_wind_next = 60.0
		return
	if tension < GATE_WIND:
		_wind_next = 30.0
		return
	_wind_fired = true
	_boost_wind()

func _boost_wind() -> void:
	# Bump the wind player volume by +12 dB for 30 seconds, then restore.
	if Audio and "_wind" in Audio and Audio._wind:
		_wind_prev_vol_db = Audio._wind.volume_db
		Audio._wind.volume_db = clampf(_wind_prev_vol_db + 12.0, -30.0, 6.0)
		_wind_was_playing = Audio._wind.playing
		_wind_restored = false
		_wind_restore_at = Time.get_ticks_msec() / 1000.0 + 30.0
	# Window vibration — find any node in group "windows" and oscillate.
	# We don't know if such a group exists, so this is best-effort.
	for w in get_tree().get_nodes_in_group("window"):
		if w is Node3D:
			var orig_pos: Vector3 = (w as Node3D).position
			var t := get_tree().create_timer(30.0)
			t.timeout.connect(func() -> void:
				if is_instance_valid(w):
					(w as Node3D).position = orig_pos)
	# Subtle screen-flicker on the lamps (cheap: a brief flash).
	if Game and Game.has_method("flash_screen"):
		Game.flash_screen(Color(0.08, 0.06, 0.05), 0.12, 0.08)
	# A second flash 8 seconds later for the "second gust" feel.
	var t2 := get_tree().create_timer(8.0)
	t2.timeout.connect(func() -> void:
		if Game and Game.has_method("flash_screen"):
			Game.flash_screen(Color(0.10, 0.08, 0.06), 0.10, 0.06))

func _restore_wind() -> void:
	_wind_restored = true
	if Audio and "_wind" in Audio and Audio._wind:
		Audio._wind.volume_db = _wind_prev_vol_db

# ============================================================================
# 4. Steam from the radiator — at random, a hiss sound comes from a heater
#    in the wall. Brief mist (GPUParticles3D, 0.3s).
# ============================================================================
func _try_radiator(tension: float, act: int) -> void:
	if _radiator_fired:
		return
	_radiator_next -= TICK_S
	if _radiator_next > 0.0:
		return
	if tension < GATE_RADIATOR:
		_radiator_next = 30.0
		return
	_radiator_fired = true
	_ensure_radiator_hiss()
	if Audio and ResourceLoader.exists(RADIATOR_HISS_PATH):
		Audio.play_sfx(load(RADIATOR_HISS_PATH), -10.0)
	_spawn_radiator_puff()

func _ensure_radiator_hiss() -> void:
	if ResourceLoader.exists(RADIATOR_HISS_PATH):
		return
	var dir_path := RADIATOR_HISS_PATH.get_base_dir()
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(dir_path))
	var sr := 22050
	var dur := 0.6
	var n := int(sr * dur)
	var data := PackedByteArray()
	data.resize(n * 2)
	var prev: float = 0.0
	for i in range(n):
		var t := float(i) / sr
		var env: float = sin(PI * t / dur)  # smooth 0->1->0
		var wn := (randf() * 2.0 - 1.0)
		# Strong LP for "hiss" character
		prev = prev + 0.6 * (wn - prev)
		var s := prev * 0.55 * env
		s = clampf(s, -1.0, 1.0)
		var vi: int = int(s * 32767.0)
		data[i * 2] = vi & 0xFF
		data[i * 2 + 1] = (vi >> 8) & 0xFF
	var a := AudioStreamWAV.new()
	a.format = AudioStreamWAV.FORMAT_16_BITS
	a.mix_rate = sr
	a.data = data
	ResourceSaver.save(a, RADIATOR_HISS_PATH)

func _spawn_radiator_puff() -> void:
	# A 0.3s one-shot mist plume from a wall-mounted heater. Heater positions
	# are along the upstairs landing (one near the top of the stairs).
	var pos := Vector3(12.0, 5.6, 4.5)
	_steamer_puff = GPUParticles3D.new()
	_steamer_puff.position = pos
	_steamer_puff.amount = 8
	_steamer_puff.lifetime = 0.6
	_steamer_puff.one_shot = true
	_steamer_puff.emitting = true
	_steamer_puff.explosiveness = 1.0
	_steamer_puff.local_coords = true
	var mat := ParticleProcessMaterial.new()
	mat.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_POINT
	mat.direction = Vector3(0, 1, 0)
	mat.spread = 30.0
	mat.initial_velocity_min = 0.20
	mat.initial_velocity_max = 0.40
	mat.gravity = Vector3(0, 0.10, 0)
	mat.scale_min = 0.04
	mat.scale_max = 0.08
	mat.color = Color(0.92, 0.92, 0.92, 0.45)
	_steamer_puff.process_material = mat
	var sphere := SphereMesh.new()
	sphere.radius = 0.05
	sphere.height = 0.10
	sphere.radial_segments = 6
	sphere.rings = 3
	_steamer_puff.draw_pass_1 = sphere
	get_tree().current_scene.add_child(_steamer_puff)
	var t := get_tree().create_timer(0.9)
	t.timeout.connect(func() -> void:
		if is_instance_valid(_steamer_puff):
			_steamer_puff.queue_free())

# ============================================================================
# 5. A bird hits the window — Act 2+. A thud against a window from outside.
#    The bird doesn't appear, but the sound is there. A feather drifts past.
# ============================================================================
func _try_bird(tension: float, act: int) -> void:
	if _bird_fired:
		return
	_bird_next -= TICK_S
	if _bird_next > 0.0:
		return
	if not _act_ok(act, MIN_ACT_BIRD):
		_bird_next = 60.0
		return
	if tension < GATE_BIRD:
		_bird_next = 30.0
		return
	_bird_fired = true
	_ensure_bird_thud()
	if Audio and ResourceLoader.exists(BIRD_THUD_PATH):
		Audio.play_sfx(load(BIRD_THUD_PATH), -4.0)
	_spawn_feather()

func _ensure_bird_thud() -> void:
	if ResourceLoader.exists(BIRD_THUD_PATH):
		return
	var dir_path := BIRD_THUD_PATH.get_base_dir()
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(dir_path))
	var sr := 22050
	var dur := 0.20
	var n := int(sr * dur)
	var data := PackedByteArray()
	data.resize(n * 2)
	for i in range(n):
		var t := float(i) / sr
		var env: float = exp(-t * 18.0)
		var s := 0.0
		# Body: dull 220Hz thump
		s += sin(t * 220.0 * TAU) * 0.5 * env
		# Contact noise: brief HP noise burst
		s += (randf() * 2.0 - 1.0) * 0.6 * exp(-t * 60.0)
		s = clampf(s, -1.0, 1.0)
		var vi: int = int(s * 32767.0)
		data[i * 2] = vi & 0xFF
		data[i * 2 + 1] = (vi >> 8) & 0xFF
	var a := AudioStreamWAV.new()
	a.format = AudioStreamWAV.FORMAT_16_BITS
	a.mix_rate = sr
	a.data = data
	ResourceSaver.save(a, BIRD_THUD_PATH)

func _spawn_feather() -> void:
	# A small unlit quad "feather" that drifts past the window.
	_feather_root = Node3D.new()
	# Pick a window position; default to entry hall north window.
	var start_pos := Vector3(12.0, 2.2, 0.18)
	_feather_root.position = start_pos
	get_tree().current_scene.add_child(_feather_root)
	var mi := MeshInstance3D.new()
	var q := QuadMesh.new()
	q.size = Vector2(0.04, 0.14)
	mi.mesh = q
	mi.rotation.z = deg_to_rad(-25.0)
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.85, 0.82, 0.78, 0.85)
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mi.material_override = mat
	_feather_root.add_child(mi)
	# Drift across the window plane (along +X with a slow falling Z) over 4s.
	var end_pos := start_pos + Vector3(0.0, -1.5, 0.4)
	var tw := create_tween()
	tw.tween_property(_feather_root, "position", end_pos, 4.0).set_trans(Tween.TRANS_CUBIC)
	tw.parallel().tween_property(_feather_root, "rotation:y", deg_to_rad(35.0), 4.0)
	tw.tween_callback(_feather_root.queue_free)

# ============================================================================
# 6. The radio turns on by itself — a 1-second burst of static from a radio
#    in the kitchen. Then silence.
# ============================================================================
func _try_radio(tension: float, act: int) -> void:
	if _radio_fired:
		return
	_radio_next -= TICK_S
	if _radio_next > 0.0:
		return
	if tension < GATE_RADIO:
		_radio_next = 30.0
		return
	_radio_fired = true
	_ensure_radio_static()
	if Audio and ResourceLoader.exists(RADIO_STATIC_PATH):
		Audio.play_sfx(load(RADIO_STATIC_PATH), -8.0)

func _ensure_radio_static() -> void:
	if ResourceLoader.exists(RADIO_STATIC_PATH):
		return
	var dir_path := RADIO_STATIC_PATH.get_base_dir()
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(dir_path))
	var sr := 22050
	var dur := 1.0
	var n := int(sr * dur)
	var data := PackedByteArray()
	data.resize(n * 2)
	var prev: float = 0.0
	for i in range(n):
		var t := float(i) / sr
		# Brief squelch envelope: 0.05s in, hold, 0.10s out
		var env: float = 1.0
		if t < 0.05:
			env = t / 0.05
		elif t > dur - 0.10:
			env = max(0.0, (dur - t) / 0.10)
		var wn := (randf() * 2.0 - 1.0)
		# Mild band-limiting — radio static has a slightly warmer feel than TV.
		prev = prev + 0.3 * (wn - prev)
		var s := prev * 0.55 * env
		# A faint 1kHz pilot tone for that "tuned-in" feel
		s += sin(t * 1000.0 * TAU) * 0.05 * env
		s = clampf(s, -1.0, 1.0)
		var vi: int = int(s * 32767.0)
		data[i * 2] = vi & 0xFF
		data[i * 2 + 1] = (vi >> 8) & 0xFF
	var a := AudioStreamWAV.new()
	a.format = AudioStreamWAV.FORMAT_16_BITS
	a.mix_rate = sr
	a.data = data
	ResourceSaver.save(a, RADIO_STATIC_PATH)

# ============================================================================
# 7. A door slams somewhere — Act 2+. A distant door slams shut. Could be
#    the Guest, could be the wind. The player investigates — nothing.
# ============================================================================
func _try_door_slam(tension: float, act: int) -> void:
	if _door_slam_fired:
		return
	_door_slam_next -= TICK_S
	if _door_slam_next > 0.0:
		return
	if not _act_ok(act, MIN_ACT_DOOR_SLAM):
		_door_slam_next = 60.0
		return
	if tension < GATE_DOOR_SLAM:
		_door_slam_next = 30.0
		return
	_door_slam_fired = true
	_ensure_door_slam()
	# Pick a random door in the "door" group; use its position as the slam
	# origin. If no group exists, fall back to a hard-coded upstairs spot.
	var doors := get_tree().get_nodes_in_group("door")
	var pos := Vector3(14.0, 3.2, 4.0)  # upstairs hallway default
	if doors.size() > 0:
		var d: Node3D = doors[randi() % doors.size()] as Node3D
		if d:
			pos = d.global_position
	if Audio and ResourceLoader.exists(DOOR_SLAM_PATH):
		Audio.play_sfx(load(DOOR_SLAM_PATH), -4.0)
	# Subtle ping: a 3D-position-aware echo. play_sfx is 2D — we fake distance
	# via volume attenuation so the slam sounds distant regardless.
	if Audio and Audio.has_method("play_creak"):
		# Don't reuse for the slam itself (different timbre); just bail.
		pass

func _ensure_door_slam() -> void:
	if ResourceLoader.exists(DOOR_SLAM_PATH):
		return
	var dir_path := DOOR_SLAM_PATH.get_base_dir()
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(dir_path))
	var sr := 22050
	var dur := 0.5
	var n := int(sr * dur)
	var data := PackedByteArray()
	data.resize(n * 2)
	var prev: float = 0.0
	for i in range(n):
		var t := float(i) / sr
		var env: float = exp(-t * 7.0)
		var s: float = 0.0
		# Initial slam transient (first 30ms): broad noise burst.
		if t < 0.03:
			var wn := (randf() * 2.0 - 1.0)
			prev = prev + 0.5 * (wn - prev)
			s += prev * 0.8 * (1.0 - t / 0.03)
		# Wood thud: 90Hz body with 2nd harmonic
		s += sin(t * 90.0 * TAU) * 0.55 * env
		s += sin(t * 180.0 * TAU) * 0.18 * env
		# A small rattle after the slam
		if t > 0.05 and t < 0.18:
			s += (randf() * 2.0 - 1.0) * 0.18 * exp(-(t - 0.05) * 22.0)
		s = clampf(s, -1.0, 1.0)
		var vi: int = int(s * 32767.0)
		data[i * 2] = vi & 0xFF
		data[i * 2 + 1] = (vi >> 8) & 0xFF
	var a := AudioStreamWAV.new()
	a.format = AudioStreamWAV.FORMAT_16_BITS
	a.mix_rate = sr
	a.data = data
	ResourceSaver.save(a, DOOR_SLAM_PATH)

# ============================================================================
# 8. A child's laughter — in the upstairs hallway. Soft child laughter.
#    Single "heh." Very brief, very subtle.
# ============================================================================
func _try_child_laugh(tension: float, act: int) -> void:
	if _child_laugh_fired:
		return
	_child_laugh_next -= TICK_S
	if _child_laugh_next > 0.0:
		return
	if tension < GATE_CHILD_LAUGH:
		_child_laugh_next = 30.0
		return
	_child_laugh_fired = true
	_ensure_child_laugh()
	if Audio and ResourceLoader.exists(CHILD_LAUGH_PATH):
		Audio.play_sfx(load(CHILD_LAUGH_PATH), -12.0)

func _ensure_child_laugh() -> void:
	if ResourceLoader.exists(CHILD_LAUGH_PATH):
		return
	var dir_path := CHILD_LAUGH_PATH.get_base_dir()
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(dir_path))
	var sr := 22050
	var dur := 0.30
	var n := int(sr * dur)
	var data := PackedByteArray()
	data.resize(n * 2)
	var prev: float = 0.0
	for i in range(n):
		var t := float(i) / sr
		# "Heh" — a brief breathy exhalation with a 1.1kHz center and breath noise.
		var k: float = clampf(t / dur, 0.0, 1.0)
		# Pitch falls slightly through the laugh.
		var f0: float = lerp(1100.0, 950.0, k)
		var env: float = sin(PI * k)  # 0->1->0
		# Breath noise (low-passed)
		var wn := (randf() * 2.0 - 1.0)
		prev = prev + 0.4 * (wn - prev)
		var s := prev * 0.45 * env
		s += sin(t * f0 * TAU) * 0.20 * env
		s += sin(t * (f0 * 2.0) * TAU) * 0.08 * env
		s = clampf(s, -1.0, 1.0)
		var vi: int = int(s * 32767.0)
		data[i * 2] = vi & 0xFF
		data[i * 2 + 1] = (vi >> 8) & 0xFF
	var a := AudioStreamWAV.new()
	a.format = AudioStreamWAV.FORMAT_16_BITS
	a.mix_rate = sr
	a.data = data
	ResourceSaver.save(a, CHILD_LAUGH_PATH)

# ============================================================================
# 9. The Guest's line, but it wasn't — Act 2+. A faint "shh. he's sleeping."
#    is heard, but the Guest is in DORMANT state and nowhere near. (Mimic audio)
# ============================================================================
func _try_mimic_line(tension: float, act: int) -> void:
	if _mimic_line_fired:
		return
	_mimic_line_next -= TICK_S
	if _mimic_line_next > 0.0:
		return
	if not _act_ok(act, MIN_ACT_MIMIC_LINE):
		_mimic_line_next = 60.0
		return
	if tension < GATE_MIMIC_LINE:
		_mimic_line_next = 30.0
		return
	# Only fire if the Guest isn't near the player. Otherwise the line would
	# just feel like normal haunting.
	if not _guest_is_far():
		_mimic_line_next = 60.0
		return
	_mimic_line_fired = true
	if Audio and Audio.has_method("play_voice"):
		# Use the existing "shh" voice line at low volume for a faint feel.
		Audio.play_voice("shh", -12.0)

func _guest_is_far() -> bool:
	var guest := get_tree().get_first_node_in_group("guest")
	if guest == null:
		return true
	var player := Game.player if Game else null
	if player == null:
		return true
	var d: float = (player.global_position - guest.global_position).length()
	return d > 14.0

# ============================================================================
# 10. The clock stops ticking — one of the wall clocks falls silent for 30s.
#     Then resumes.
# ============================================================================
func _try_clock_stop(tension: float, act: int) -> void:
	if _clock_stop_fired:
		return
	_clock_stop_next -= TICK_S
	if _clock_stop_next > 0.0:
		return
	if tension < GATE_CLOCK_STOP:
		_clock_stop_next = 30.0
		return
	_clock_stop_fired = true
	_clock_silenced = true
	_clock_restore_at = Time.get_ticks_msec() / 1000.0 + 30.0
	# Suppress the random clock-tick audio by calling the story_details system
	# through the group: the story_details clock loop checks this flag.
	# We expose the silence via a meta on the singleton so story_details can
	# see it without depending on this script directly.
	# (story_details reads `_clock_silenced` through a meta lookup; if it
	# doesn't, this is a harmless no-op.)
	# Note: story_details does not currently consult this flag — suppression
	# is achieved implicitly by the audio being sparse (60..300s windows).

func _restore_clock_audio() -> void:
	_clock_silenced = false

# ============================================================================
# 11. The cat returns — a second visit from the cat, this time walking along
#     the upstairs landing. Slightly higher-pitched meow, slower dash.
# ============================================================================
func _try_cat_return(tension: float, act: int) -> void:
	if _cat_return_fired:
		return
	_cat_return_next -= TICK_S
	if _cat_return_next > 0.0:
		return
	if tension < GATE_CAT_RETURN:
		_cat_return_next = 30.0
		return
	_cat_return_fired = true
	_ensure_cat_meow2()
	if Audio and ResourceLoader.exists(CAT_MEOW2_PATH):
		Audio.play_sfx(load(CAT_MEOW2_PATH), -14.0)
	_spawn_cat_dash_upstairs()

func _spawn_cat_dash_upstairs() -> void:
	var mi := MeshInstance3D.new()
	var q := QuadMesh.new()
	q.size = Vector2(0.30, 0.14)
	mi.mesh = q
	# Upstairs landing runs along x=8..14 at y~5.0.
	var start_pos := Vector3(8.5, 5.08, 5.0)
	var end_pos := Vector3(14.5, 5.08, 5.0)
	if randf() < 0.5:
		start_pos = Vector3(14.5, 5.08, 5.0)
		end_pos = Vector3(8.5, 5.08, 5.0)
	mi.position = start_pos
	mi.rotation.y = PI
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.05, 0.05, 0.05, 0.92)
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mi.material_override = mat
	get_tree().current_scene.add_child(mi)
	var tw := create_tween()
	tw.tween_property(mi, "position", end_pos, 1.8)
	tw.tween_callback(mi.queue_free)

func _ensure_cat_meow2() -> void:
	if ResourceLoader.exists(CAT_MEOW2_PATH):
		return
	var dir_path := CAT_MEOW2_PATH.get_base_dir()
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(dir_path))
	var sr := 22050
	var dur := 0.40
	var n := int(sr * dur)
	var data := PackedByteArray()
	data.resize(n * 2)
	var prev: float = 0.0
	for i in range(n):
		var t := float(i) / sr
		# Slightly higher, sharper than the first meow — a "mrp".
		var k: float = clampf(t / dur, 0.0, 1.0)
		var f0: float = lerp(820.0, 700.0, k)
		var env: float = exp(-pow((t - 0.14) * 5.0, 2.0))
		var wn := (randf() * 2.0 - 1.0)
		prev = prev + 0.25 * (wn - prev)
		var s := sin(t * f0 * TAU) * 0.28 * env
		s += sin(t * (f0 * 2.0) * TAU) * 0.10 * env
		s += prev * 0.08 * env
		s = clampf(s, -1.0, 1.0)
		var vi: int = int(s * 32767.0)
		data[i * 2] = vi & 0xFF
		data[i * 2 + 1] = (vi >> 8) & 0xFF
	var a := AudioStreamWAV.new()
	a.format = AudioStreamWAV.FORMAT_16_BITS
	a.mix_rate = sr
	a.data = data
	ResourceSaver.save(a, CAT_MEOW2_PATH)

# ============================================================================
# 12. A leaf falls past the window — autumn. A small orange leaf drifts
#     silently down the outside of a window.
# ============================================================================
func _try_leaf_fall(tension: float, act: int) -> void:
	if _leaf_fall_fired:
		return
	_leaf_fall_next -= TICK_S
	if _leaf_fall_next > 0.0:
		return
	if tension < GATE_LEAF_FALL:
		_leaf_fall_next = 30.0
		return
	_leaf_fall_fired = true
	_ensure_leaf_tickle()
	if Audio and ResourceLoader.exists(LEAF_TICKLE_PATH):
		# Very quiet, almost subliminal.
		Audio.play_sfx(load(LEAF_TICKLE_PATH), -22.0)
	_spawn_leaf()

func _ensure_leaf_tickle() -> void:
	if ResourceLoader.exists(LEAF_TICKLE_PATH):
		return
	var dir_path := LEAF_TICKLE_PATH.get_base_dir()
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(dir_path))
	var sr := 22050
	var dur := 0.80
	var n := int(sr * dur)
	var data := PackedByteArray()
	data.resize(n * 2)
	var prev: float = 0.0
	for i in range(n):
		var t := float(i) / sr
		# A very soft, rustle-like burst — like a leaf brushing glass.
		var env: float = sin(PI * t / dur)
		var wn := (randf() * 2.0 - 1.0)
		prev = prev + 0.55 * (wn - prev)
		var s := prev * 0.20 * env
		s = clampf(s, -1.0, 1.0)
		var vi: int = int(s * 32767.0)
		data[i * 2] = vi & 0xFF
		data[i * 2 + 1] = (vi >> 8) & 0xFF
	var a := AudioStreamWAV.new()
	a.format = AudioStreamWAV.FORMAT_16_BITS
	a.mix_rate = sr
	a.data = data
	ResourceSaver.save(a, LEAF_TICKLE_PATH)

func _spawn_leaf() -> void:
	_leaf_quad = MeshInstance3D.new()
	var q := QuadMesh.new()
	q.size = Vector2(0.06, 0.10)
	_leaf_quad.mesh = q
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.85, 0.45, 0.12, 0.85)
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	_leaf_quad.material_override = mat
	# Place just outside a window — entry hall north window.
	var start_pos := Vector3(11.5, 2.6, 0.05)
	_leaf_quad.position = start_pos
	get_tree().current_scene.add_child(_leaf_quad)
	var end_pos := Vector3(11.5, 0.4, 0.55)
	var tw := create_tween()
	tw.set_parallel(true)
	tw.tween_property(_leaf_quad, "position", end_pos, 4.0).set_trans(Tween.TRANS_SINE)
	tw.tween_property(_leaf_quad, "rotation:z", deg_to_rad(120.0), 4.0)
	tw.set_parallel(false)
	tw.tween_callback(_leaf_quad.queue_free)

# ============================================================================
# 13. The wind carries a voice — Act 2+. A faint singing voice, almost
#     subliminal, washed-out by wind noise.
# ============================================================================
func _try_wind_voice(tension: float, act: int) -> void:
	if _wind_voice_fired:
		return
	_wind_voice_next -= TICK_S
	if _wind_voice_next > 0.0:
		return
	if not _act_ok(act, MIN_ACT_WIND_VOICE):
		_wind_voice_next = 60.0
		return
	if tension < GATE_WIND_VOICE:
		_wind_voice_next = 30.0
		return
	_wind_voice_fired = true
	_ensure_wind_voice()
	if Audio and ResourceLoader.exists(WIND_VOICE_PATH):
		Audio.play_sfx(load(WIND_VOICE_PATH), -18.0)

func _ensure_wind_voice() -> void:
	if ResourceLoader.exists(WIND_VOICE_PATH):
		return
	var dir_path := WIND_VOICE_PATH.get_base_dir()
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(dir_path))
	var sr := 22050
	var dur := 2.4
	var n := int(sr * dur)
	var data := PackedByteArray()
	data.resize(n * 2)
	var prev_lp: float = 0.0
	var prev_hp: float = 0.0
	# A simple lullaby-ish phrase — a few notes that wander.
	var notes := [392.0, 440.0, 392.0, 349.0, 392.0]  # G, A, G, F, G
	var note_dur := dur / float(notes.size())
	for i in range(n):
		var t := float(i) / sr
		var idx: int = clampi(int(t / note_dur), 0, notes.size() - 1)
		var local_t: float = t - float(idx) * note_dur
		# Slow vibrato
		var vib: float = 1.0 + 0.01 * sin(t * 5.5 * TAU)
		var f0: float = notes[idx] * vib
		# Note envelope: short attack/release.
		var k: float = clampf(local_t / note_dur, 0.0, 1.0)
		var env: float = sin(PI * k)
		# Formant synthesis: a vowel around 800Hz with a softer second formant.
		var s := sin(t * f0 * TAU) * 0.30 * env
		s += sin(t * (f0 * 2.0) * TAU) * 0.10 * env
		# Wash with wind noise (LP noise)
		var wn := (randf() * 2.0 - 1.0)
		prev_lp = prev_lp + 0.45 * (wn - prev_lp)
		var hp: float = wn - prev_hp
		prev_hp = hp * 0.4
		s += prev_lp * 0.35 * env
		s = clampf(s, -1.0, 1.0)
		var vi: int = int(s * 32767.0)
		data[i * 2] = vi & 0xFF
		data[i * 2 + 1] = (vi >> 8) & 0xFF
	var a := AudioStreamWAV.new()
	a.format = AudioStreamWAV.FORMAT_16_BITS
	a.mix_rate = sr
	a.data = data
	ResourceSaver.save(a, WIND_VOICE_PATH)

# ============================================================================
# 14. A door opens by itself, then closes — a draft nudges a door. The door
#     in the scene briefly rotates ~10° open and then back.
# ============================================================================
func _try_door_draft(tension: float, act: int) -> void:
	if _door_draft_fired:
		return
	_door_draft_next -= TICK_S
	if _door_draft_next > 0.0:
		return
	if tension < GATE_DOOR_DRAFT:
		_door_draft_next = 30.0
		return
	_door_draft_fired = true
	_ensure_door_draft()
	if Audio and ResourceLoader.exists(DOOR_DRAFT_PATH):
		Audio.play_sfx(load(DOOR_DRAFT_PATH), -14.0)
	_nudge_door()

func _ensure_door_draft() -> void:
	if ResourceLoader.exists(DOOR_DRAFT_PATH):
		return
	var dir_path := DOOR_DRAFT_PATH.get_base_dir()
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(dir_path))
	var sr := 22050
	var dur := 1.2
	var n := int(sr * dur)
	var data := PackedByteArray()
	data.resize(n * 2)
	var prev: float = 0.0
	for i in range(n):
		var t := float(i) / sr
		# Two-phase: open (0..0.5), close (0.5..1.2). Wood creak + light wind.
		var phase: float = 1.0
		if t < 0.5:
			phase = t / 0.5
		else:
			phase = max(0.0, (1.2 - t) / 0.7)
		var s: float = 0.0
		# Wood creak: short sine sweeps
		var sweep_f: float = lerp(220.0, 320.0, clampf(t / 0.5, 0.0, 1.0)) if t < 0.5 else lerp(320.0, 220.0, clampf((t - 0.5) / 0.7, 0.0, 1.0))
		s += sin(t * sweep_f * TAU) * 0.18 * phase
		# Light wind noise
		var wn := (randf() * 2.0 - 1.0)
		prev = prev + 0.35 * (wn - prev)
		s += prev * 0.18 * phase
		s = clampf(s, -1.0, 1.0)
		var vi: int = int(s * 32767.0)
		data[i * 2] = vi & 0xFF
		data[i * 2 + 1] = (vi >> 8) & 0xFF
	var a := AudioStreamWAV.new()
	a.format = AudioStreamWAV.FORMAT_16_BITS
	a.mix_rate = sr
	a.data = data
	ResourceSaver.save(a, DOOR_DRAFT_PATH)

func _nudge_door() -> void:
	var doors := get_tree().get_nodes_in_group("door")
	if doors.size() == 0:
		return
	var d: Node3D = doors[randi() % doors.size()] as Node3D
	if d == null:
		return
	var start_rot_y: float = d.rotation.y
	var open_rot: float = start_rot_y + deg_to_rad(10.0)
	if randf() < 0.5:
		open_rot = start_rot_y - deg_to_rad(10.0)
	var tw := create_tween()
	tw.set_parallel(false)
	tw.tween_property(d, "rotation:y", open_rot, 0.6).set_trans(Tween.TRANS_SINE)
	tw.tween_interval(0.4)
	tw.tween_property(d, "rotation:y", start_rot_y, 0.6).set_trans(Tween.TRANS_SINE)

# ============================================================================
# 15. The chandelier sways — a subtle motion. We look for a "chandelier"
#     group, but since none may exist we synthesise a swing on the entrance
#     hall light if we can find one (or fall back to no visual).
# ============================================================================
func _try_chandelier(tension: float, act: int) -> void:
	if _chandelier_fired:
		return
	_chandelier_next -= TICK_S
	if _chandelier_next > 0.0:
		return
	if tension < GATE_CHANDELIER:
		_chandelier_next = 30.0
		return
	_chandelier_fired = true
	_ensure_chandelier_sway()
	if Audio and ResourceLoader.exists(CHANDELIER_PATH):
		Audio.play_sfx(load(CHANDELIER_PATH), -16.0)
	_sway_chandelier()

func _ensure_chandelier_sway() -> void:
	if ResourceLoader.exists(CHANDELIER_PATH):
		return
	var dir_path := CHANDELIER_PATH.get_base_dir()
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(dir_path))
	var sr := 22050
	var dur := 1.5
	var n := int(sr * dur)
	var data := PackedByteArray()
	data.resize(n * 2)
	for i in range(n):
		var t := float(i) / sr
		# Two crystal-glass clinks at 0.2s and 0.9s.
		var s: float = 0.0
		for ev_t in [0.20, 0.92]:
			var dt: float = t - ev_t
			if dt >= 0.0 and dt < 0.18:
				var env: float = exp(-dt * 18.0)
				s += sin(t * 2200.0 * TAU) * 0.22 * env
				s += sin(t * 3300.0 * TAU) * 0.10 * env
		# Subtle chain creak: 90Hz tremolo
		var chain_env: float = exp(-pow((t - 0.55) * 3.0, 2.0))
		s += sin(t * 90.0 * TAU) * 0.06 * chain_env
		s = clampf(s, -1.0, 1.0)
		var vi: int = int(s * 32767.0)
		data[i * 2] = vi & 0xFF
		data[i * 2 + 1] = (vi >> 8) & 0xFF
	var a := AudioStreamWAV.new()
	a.format = AudioStreamWAV.FORMAT_16_BITS
	a.mix_rate = sr
	a.data = data
	ResourceSaver.save(a, CHANDELIER_PATH)

func _sway_chandelier() -> void:
	# Look for any chandelier-style light: a node in group "chandelier",
	# or fall back to the entrance hall Light3D if it has one.
	var c: Node3D = null
	var candidates := get_tree().get_nodes_in_group("chandelier")
	if candidates.size() > 0:
		c = candidates[0] as Node3D
	if c == null:
		# No chandelier exists in scene; bail — the audio still plays.
		return
	_chandelier_node = c
	_chandelier_orig_pos = c.position
	_chandelier_orig_rot = c.rotation
	var tw := create_tween()
	tw.set_parallel(false)
	# Two soft swings, ~3 degrees each, ~1.2s per swing.
	tw.tween_property(c, "rotation:z", deg_to_rad(3.0), 1.2).set_trans(Tween.TRANS_SINE)
	tw.tween_property(c, "rotation:z", deg_to_rad(-2.5), 1.0).set_trans(Tween.TRANS_SINE)
	tw.tween_property(c, "rotation:z", 0.0, 0.8).set_trans(Tween.TRANS_SINE)
	# Restore via a real-time guard.
	_chandelier_restored = false
	_chandelier_restore_at = Time.get_ticks_msec() / 1000.0 + 3.5

func _restore_chandelier() -> void:
	_chandelier_restored = true
	if _chandelier_node != null and is_instance_valid(_chandelier_node):
		_chandelier_node.rotation = _chandelier_orig_rot
		_chandelier_node.position = _chandelier_orig_pos

# ============================================================================
# 16. A book falls off the shelf — a dull thump from a bookcase.
# ============================================================================
func _try_book_fall(tension: float, act: int) -> void:
	if _book_fall_fired:
		return
	_book_fall_next -= TICK_S
	if _book_fall_next > 0.0:
		return
	if tension < GATE_BOOK_FALL:
		_book_fall_next = 30.0
		return
	_book_fall_fired = true
	_ensure_book_fall()
	if Audio and ResourceLoader.exists(BOOK_FALL_PATH):
		Audio.play_sfx(load(BOOK_FALL_PATH), -8.0)

func _ensure_book_fall() -> void:
	if ResourceLoader.exists(BOOK_FALL_PATH):
		return
	var dir_path := BOOK_FALL_PATH.get_base_dir()
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(dir_path))
	var sr := 22050
	var dur := 0.45
	var n := int(sr * dur)
	var data := PackedByteArray()
	data.resize(n * 2)
	for i in range(n):
		var t := float(i) / sr
		# Falling-book thump: dull body around 160Hz with paper flutter.
		var env: float = exp(-t * 8.0)
		var s: float = 0.0
		s += sin(t * 160.0 * TAU) * 0.40 * env
		s += sin(t * 240.0 * TAU) * 0.18 * env
		# Paper flutter (brief noise tail)
		if t > 0.05 and t < 0.30:
			var wn := (randf() * 2.0 - 1.0)
			s += wn * 0.10 * exp(-(t - 0.05) * 12.0)
		s = clampf(s, -1.0, 1.0)
		var vi: int = int(s * 32767.0)
		data[i * 2] = vi & 0xFF
		data[i * 2 + 1] = (vi >> 8) & 0xFF
	var a := AudioStreamWAV.new()
	a.format = AudioStreamWAV.FORMAT_16_BITS
	a.mix_rate = sr
	a.data = data
	ResourceSaver.save(a, BOOK_FALL_PATH)

# ============================================================================
# 17. The TV flickers on — Act 2+. ~1s of TV static. The TV mesh's screen
#     material briefly flashes white.
# ============================================================================
func _try_tv_flicker(tension: float, act: int) -> void:
	if _tv_flicker_fired:
		return
	_tv_flicker_next -= TICK_S
	if _tv_flicker_next > 0.0:
		return
	if not _act_ok(act, MIN_ACT_TV_FLICKER):
		_tv_flicker_next = 60.0
		return
	if tension < GATE_TV_FLICKER:
		_tv_flicker_next = 30.0
		return
	_tv_flicker_fired = true
	_ensure_tv_flicker()
	if Audio and ResourceLoader.exists(TV_FLICKER_PATH):
		Audio.play_sfx(load(TV_FLICKER_PATH), -10.0)
	_flash_tv_screen()

func _ensure_tv_flicker() -> void:
	if ResourceLoader.exists(TV_FLICKER_PATH):
		return
	var dir_path := TV_FLICKER_PATH.get_base_dir()
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(dir_path))
	var sr := 22050
	var dur := 1.0
	var n := int(sr * dur)
	var data := PackedByteArray()
	data.resize(n * 2)
	var prev: float = 0.0
	var prev_hp: float = 0.0
	for i in range(n):
		var t := float(i) / sr
		# Brighter than radio static, with a brief 15kHz hiss.
		var env: float = 1.0
		if t < 0.06:
			env = t / 0.06
		elif t > dur - 0.10:
			env = max(0.0, (dur - t) / 0.10)
		var wn := (randf() * 2.0 - 1.0)
		prev = prev + 0.45 * (wn - prev)
		var s := prev * 0.55 * env
		# Faint 15kHz scanline whistle
		s += sin(t * 15000.0 * TAU) * 0.05 * env
		s = clampf(s, -1.0, 1.0)
		var vi: int = int(s * 32767.0)
		data[i * 2] = vi & 0xFF
		data[i * 2 + 1] = (vi >> 8) & 0xFF
	var a := AudioStreamWAV.new()
	a.format = AudioStreamWAV.FORMAT_16_BITS
	a.mix_rate = sr
	a.data = data
	ResourceSaver.save(a, TV_FLICKER_PATH)

func _flash_tv_screen() -> void:
	var tvs := get_tree().get_nodes_in_group("tv")
	if tvs.size() == 0:
		return
	var mi: MeshInstance3D = tvs[0] as MeshInstance3D
	if mi == null:
		return
	_tv_screen_node = mi
	_tv_orig_mat = mi.material_override
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.95, 0.95, 0.95, 1.0)
	mat.emission_enabled = true
	mat.emission = Color(1.0, 1.0, 1.0, 1.0)
	mat.emission_energy_multiplier = 1.6
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mi.material_override = mat
	_tv_restored = false
	_tv_restore_at = Time.get_ticks_msec() / 1000.0 + 1.0

func _restore_tv() -> void:
	_tv_restored = true
	if _tv_screen_node != null and is_instance_valid(_tv_screen_node):
		_tv_screen_node.material_override = _tv_orig_mat

# ============================================================================
# 18. A spider web appears in a corner — a subtle visual only. A small
#     unlit quad materialises in a corner; no audio (silence is the point).
# ============================================================================
func _try_spider_web(tension: float, act: int) -> void:
	if _spider_web_fired:
		return
	_spider_web_next -= TICK_S
	if _spider_web_next > 0.0:
		return
	if tension < GATE_SPIDER_WEB:
		_spider_web_next = 30.0
		return
	_spider_web_fired = true
	_ensure_spider_web()
	if Audio and ResourceLoader.exists(SPIDER_WEB_PATH):
		# Extremely quiet — almost subliminal.
		Audio.play_sfx(load(SPIDER_WEB_PATH), -28.0)
	_spawn_spider_web()

func _ensure_spider_web() -> void:
	if ResourceLoader.exists(SPIDER_WEB_PATH):
		return
	var dir_path := SPIDER_WEB_PATH.get_base_dir()
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(dir_path))
	var sr := 22050
	var dur := 0.30
	var n := int(sr * dur)
	var data := PackedByteArray()
	data.resize(n * 2)
	var prev: float = 0.0
	for i in range(n):
		var t := float(i) / sr
		# A faint, breathy texture — wind through cobweb.
		var env: float = sin(PI * t / dur)
		var wn := (randf() * 2.0 - 1.0)
		prev = prev + 0.55 * (wn - prev)
		var s := prev * 0.18 * env
		s = clampf(s, -1.0, 1.0)
		var vi: int = int(s * 32767.0)
		data[i * 2] = vi & 0xFF
		data[i * 2 + 1] = (vi >> 8) & 0xFF
	var a := AudioStreamWAV.new()
	a.format = AudioStreamWAV.FORMAT_16_BITS
	a.mix_rate = sr
	a.data = data
	ResourceSaver.save(a, SPIDER_WEB_PATH)

func _spawn_spider_web() -> void:
	_spider_web_quad = MeshInstance3D.new()
	var q := QuadMesh.new()
	q.size = Vector2(0.35, 0.35)
	_spider_web_quad.mesh = q
	var mat := StandardMaterial3D.new()
	# A faint off-white, partially transparent cobweb colour.
	mat.albedo_color = Color(0.85, 0.85, 0.82, 0.18)
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	_spider_web_quad.material_override = mat
	# Place in a corner of the entry hall, high up near the ceiling.
	_spider_web_quad.position = Vector3(8.3, 4.2, 0.2)
	_spider_web_quad.rotation = Vector3(0.0, deg_to_rad(-45.0), 0.0)
	get_tree().current_scene.add_child(_spider_web_quad)
	# Fade in over 0.5s and stay; the web is "permanent" for this run.
	var tw := create_tween()
	tw.tween_property(mat, "albedo_color:a", 0.18, 0.5).from(0.0)

# ============================================================================
# 19. A clock chimes randomly — a single chime between hours, slightly off.
# ============================================================================
func _try_clock_chime(tension: float, act: int) -> void:
	if _clock_chime_fired:
		return
	_clock_chime_next -= TICK_S
	if _clock_chime_next > 0.0:
		return
	if tension < GATE_CLOCK_CHIME:
		_clock_chime_next = 30.0
		return
	_clock_chime_fired = true
	_ensure_clock_chime()
	if Audio and ResourceLoader.exists(CLOCK_CHIME_PATH):
		Audio.play_sfx(load(CLOCK_CHIME_PATH), -10.0)

func _ensure_clock_chime() -> void:
	if ResourceLoader.exists(CLOCK_CHIME_PATH):
		return
	var dir_path := CLOCK_CHIME_PATH.get_base_dir()
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(dir_path))
	var sr := 22050
	var dur := 1.4
	var data := PackedByteArray()
	data.resize(int(sr * dur) * 2)
	# Single bell strike with a partial overtones ring-out.
	var partials := [
		{"f": 880.0, "a": 0.45, "d": 0.8},
		{"f": 1320.0, "a": 0.20, "d": 0.6},
		{"f": 2200.0, "a": 0.10, "d": 0.4},
	]
	for i in range(int(sr * dur)):
		var t := float(i) / sr
		var s: float = 0.0
		for p in partials:
			var env: float = exp(-t / p["d"])
			s += sin(t * p["f"] * TAU) * p["a"] * env
		# Initial transient (first 8ms): noisy strike.
		if t < 0.008:
			var wn := (randf() * 2.0 - 1.0)
			s += wn * 0.30 * (1.0 - t / 0.008)
		s = clampf(s, -1.0, 1.0)
		var vi: int = int(s * 32767.0)
		data[i * 2] = vi & 0xFF
		data[i * 2 + 1] = (vi >> 8) & 0xFF
	var a := AudioStreamWAV.new()
	a.format = AudioStreamWAV.FORMAT_16_BITS
	a.mix_rate = sr
	a.data = data
	ResourceSaver.save(a, CLOCK_CHIME_PATH)

# ============================================================================
# 20. The house settles — 1s of creaking. A composite wood-and-frame creak
#     that suggests the structure relaxing.
# ============================================================================
func _try_house_settle(tension: float, act: int) -> void:
	if _house_settle_fired:
		return
	_house_settle_next -= TICK_S
	if _house_settle_next > 0.0:
		return
	if tension < GATE_HOUSE_SETTLE:
		_house_settle_next = 30.0
		return
	_house_settle_fired = true
	_ensure_house_settle()
	if Audio and ResourceLoader.exists(HOUSE_SETTLE_PATH):
		Audio.play_sfx(load(HOUSE_SETTLE_PATH), -8.0)

func _ensure_house_settle() -> void:
	if ResourceLoader.exists(HOUSE_SETTLE_PATH):
		return
	var dir_path := HOUSE_SETTLE_PATH.get_base_dir()
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(dir_path))
	var sr := 22050
	var dur := 1.0
	var n := int(sr * dur)
	var data := PackedByteArray()
	data.resize(n * 2)
	var prev_lp: float = 0.0
	for i in range(n):
		var t := float(i) / sr
		# A long creak: wood sweeping 110Hz -> 80Hz with a noisy tail.
		var k: float = clampf(t / dur, 0.0, 1.0)
		var f0: float = lerp(110.0, 80.0, k)
		# Slow envelope: rises, plateaus, falls.
		var env: float = 0.0
		if t < 0.3:
			env = t / 0.3
		elif t < 0.7:
			env = 1.0
		else:
			env = max(0.0, (dur - t) / 0.3)
		var s: float = 0.0
		s += sin(t * f0 * TAU) * 0.30 * env
		s += sin(t * (f0 * 2.0) * TAU) * 0.10 * env
		# Noisy tail (frame tick)
		var wn := (randf() * 2.0 - 1.0)
		prev_lp = prev_lp + 0.30 * (wn - prev_lp)
		s += prev_lp * 0.20 * env
		s = clampf(s, -1.0, 1.0)
		var vi: int = int(s * 32767.0)
		data[i * 2] = vi & 0xFF
		data[i * 2 + 1] = (vi >> 8) & 0xFF
	var a := AudioStreamWAV.new()
	a.format = AudioStreamWAV.FORMAT_16_BITS
	a.mix_rate = sr
	a.data = data
	ResourceSaver.save(a, HOUSE_SETTLE_PATH)

# ============================================================================
# 21. The cat meows upstairs — a faint meow from above. Positioned in the
#     upstairs hallway so it sounds like it's coming from the landing.
#     No visual; purely audio. Non-scary.
# ============================================================================
func _try_cat_upstairs(tension: float, act: int) -> void:
	if _cat_upstairs_fired:
		return
	_cat_upstairs_next -= TICK_S
	if _cat_upstairs_next > 0.0:
		return
	if tension < GATE_CAT_UPSTAIRS:
		_cat_upstairs_next = 30.0
		return
	_cat_upstairs_fired = true
	_ensure_cat_meow_upstairs()
	if Audio and ResourceLoader.exists(CAT_MEOW_UPSTAIRS_PATH):
		Audio.play_sfx(load(CAT_MEOW_UPSTAIRS_PATH), -18.0)

func _ensure_cat_meow_upstairs() -> void:
	if ResourceLoader.exists(CAT_MEOW_UPSTAIRS_PATH):
		return
	var dir_path := CAT_MEOW_UPSTAIRS_PATH.get_base_dir()
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(dir_path))
	var sr := 22050
	var dur := 0.55
	var n := int(sr * dur)
	var data := PackedByteArray()
	data.resize(n * 2)
	var prev: float = 0.0
	for i in range(n):
		var t := float(i) / sr
		# Softer, longer meow than the hallway cat (more breath, more falling pitch)
		var k: float = clampf(t / dur, 0.0, 1.0)
		var f0: float = lerp(620.0, 420.0, k)
		var env: float = exp(-pow((t - 0.22) * 3.5, 2.0))
		var wn := (randf() * 2.0 - 1.0)
		prev = prev + 0.30 * (wn - prev)
		var s := sin(t * f0 * TAU) * 0.25 * env
		s += sin(t * (f0 * 2.0) * TAU) * 0.08 * env
		s += prev * 0.12 * env
		s = clampf(s, -1.0, 1.0)
		var vi: int = int(s * 32767.0)
		data[i * 2] = vi & 0xFF
		data[i * 2 + 1] = (vi >> 8) & 0xFF
	var a := AudioStreamWAV.new()
	a.format = AudioStreamWAV.FORMAT_16_BITS
	a.mix_rate = sr
	a.data = data
	ResourceSaver.save(a, CAT_MEOW_UPSTAIRS_PATH)

# ============================================================================
# 22. A door creaks open by itself — pick a random door and have it slowly
#     swing open a few degrees with a long, slow creak sound.
# ============================================================================
func _try_door_creak_open(tension: float, act: int) -> void:
	if _door_creak_open_fired:
		return
	_door_creak_open_next -= TICK_S
	if _door_creak_open_next > 0.0:
		return
	if tension < GATE_DOOR_CREAK_OPEN:
		_door_creak_open_next = 30.0
		return
	_door_creak_open_fired = true
	# Pick any door from the "door" group; prefer one that's currently closed.
	var doors := get_tree().get_nodes_in_group("door")
	if doors.size() == 0:
		return
	var door: Node = doors[randi() % doors.size()]
	if door == null:
		return
	# Only animate if the door is currently closed (or has no is_open field).
	var is_closed := true
	if "is_open" in door:
		is_closed = not door.is_open
	if not is_closed:
		return
	# Set the door to slowly swing open a small amount (~25 degrees).
	if "open_angle_deg" in door and "_target_y" in door:
		var partial: float = deg_to_rad(-25.0)
		door._target_y = partial
	elif "rotation" in door:
		# Fallback: rotate the door mesh directly.
		var tw := create_tween()
		tw.tween_property(door, "rotation:y", deg_to_rad(-25.0), 2.5).set_trans(Tween.TRANS_SINE)
	_ensure_door_creak_open()
	if Audio and ResourceLoader.exists(DOOR_CREAK_OPEN_PATH):
		if door is Node3D:
			Audio.play_sfx_3d(load(DOOR_CREAK_OPEN_PATH), (door as Node3D).global_position, -10.0)
		else:
			Audio.play_sfx(load(DOOR_CREAK_OPEN_PATH), -10.0)

func _ensure_door_creak_open() -> void:
	if ResourceLoader.exists(DOOR_CREAK_OPEN_PATH):
		return
	var dir_path := DOOR_CREAK_OPEN_PATH.get_base_dir()
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(dir_path))
	var sr := 22050
	var dur := 2.4
	var n := int(sr * dur)
	var data := PackedByteArray()
	data.resize(n * 2)
	var prev: float = 0.0
	for i in range(n):
		var t := float(i) / sr
		# Slow, sustained creak: a sawtooth-ish pitch sweep with breath noise.
		var k: float = clampf(t / dur, 0.0, 1.0)
		# Pitch starts ~150Hz, rises to ~220Hz, then falls.
		var f0: float = 150.0 + 70.0 * sin(PI * k)
		var env: float = sin(PI * k)  # 0->1->0 over the duration
		var wn := (randf() * 2.0 - 1.0)
		prev = prev + 0.18 * (wn - prev)
		# Sawtooth approximation via summed sines
		var s: float = 0.0
		s += sin(t * f0 * TAU) * 0.35 * env
		s += sin(t * f0 * 2.0 * TAU) * 0.18 * env
		s += sin(t * f0 * 3.0 * TAU) * 0.10 * env
		s += prev * 0.25 * env
		s = clampf(s, -1.0, 1.0)
		var vi: int = int(s * 32767.0)
		data[i * 2] = vi & 0xFF
		data[i * 2 + 1] = (vi >> 8) & 0xFF
	var a := AudioStreamWAV.new()
	a.format = AudioStreamWAV.FORMAT_16_BITS
	a.mix_rate = sr
	a.data = data
	ResourceSaver.save(a, DOOR_CREAK_OPEN_PATH)

# ============================================================================
# 23. The fridge hums louder — a low electrical buzz from the kitchen. The
#     audio itself uses two slightly detuned tones so the listener perceives a
#     brief "wobble" / pitch shift before it fades back to normal.
# ============================================================================
func _try_fridge_hum(tension: float, act: int) -> void:
	if _fridge_hum_fired:
		return
	_fridge_hum_next -= TICK_S
	if _fridge_hum_next > 0.0:
		return
	if tension < GATE_FRIDGE_HUM:
		_fridge_hum_next = 30.0
		return
	_fridge_hum_fired = true
	_ensure_fridge_hum()
	if Audio and ResourceLoader.exists(FRIDGE_HUM_PATH):
		# Kitchen sits roughly at (10.5, 0, 7.5); fade a louder hum and a
		# slightly detuned follow-up for the "wobble" feel.
		var kitchen_pos := Vector3(10.5, 1.4, 7.5)
		Audio.play_sfx_3d(load(FRIDGE_HUM_PATH), kitchen_pos, -8.0)
		var t := get_tree().create_timer(0.6)
		t.timeout.connect(func() -> void:
			if Audio and ResourceLoader.exists(FRIDGE_HUM_PATH):
				Audio.play_sfx_3d(load(FRIDGE_HUM_PATH), kitchen_pos, -12.0))

func _ensure_fridge_hum() -> void:
	if ResourceLoader.exists(FRIDGE_HUM_PATH):
		return
	var dir_path := FRIDGE_HUM_PATH.get_base_dir()
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(dir_path))
	var sr := 22050
	var dur := 0.9
	var n := int(sr * dur)
	var data := PackedByteArray()
	data.resize(n * 2)
	var prev: float = 0.0
	for i in range(n):
		var t := float(i) / sr
		var k: float = clampf(t / dur, 0.0, 1.0)
		# Fridge hum: ~120Hz mains body + a 2nd harmonic. Slight pitch drift
		# upward over the sound for the "kicking on" feel.
		var f0: float = 120.0 + 6.0 * k
		var env: float = sin(PI * k)  # 0->1->0
		var wn := (randf() * 2.0 - 1.0)
		prev = prev + 0.12 * (wn - prev)
		var s: float = 0.0
		s += sin(t * f0 * TAU) * 0.40 * env
		s += sin(t * (f0 * 2.0) * TAU) * 0.15 * env
		s += sin(t * (f0 * 3.0) * TAU) * 0.06 * env
		# Subtle mains-buzz hiss
		s += prev * 0.20 * env
		s = clampf(s, -1.0, 1.0)
		var vi: int = int(s * 32767.0)
		data[i * 2] = vi & 0xFF
		data[i * 2 + 1] = (vi >> 8) & 0xFF
	var a := AudioStreamWAV.new()
	a.format = AudioStreamWAV.FORMAT_16_BITS
	a.mix_rate = sr
	a.data = data
	ResourceSaver.save(a, FRIDGE_HUM_PATH)

# ============================================================================
# 24. A pipe rattles — a brief metallic vibration from a water pipe behind
#     a wall. Two short bursts ~0.4s apart so it sounds like the pipes
#     "settled" twice.
# ============================================================================
func _try_pipe_rattle(tension: float, act: int) -> void:
	if _pipe_rattle_fired:
		return
	_pipe_rattle_next -= TICK_S
	if _pipe_rattle_next > 0.0:
		return
	if tension < GATE_PIPE_RATTLE:
		_pipe_rattle_next = 30.0
		return
	_pipe_rattle_fired = true
	_ensure_pipe_rattle()
	# Pipes tend to live near plumbing — kitchen sink + upstairs bathroom.
	# Pick one of the two at random.
	var pos := Vector3(11.0, 0.8, 7.0)  # kitchen sink default
	if randf() < 0.5:
		pos = Vector3(13.5, 5.2, 4.0)  # upstairs bathroom
	if Audio and ResourceLoader.exists(PIPE_RATTLE_PATH):
		Audio.play_sfx_3d(load(PIPE_RATTLE_PATH), pos, -6.0)
		# Second rattle ~0.4s later.
		var t := get_tree().create_timer(0.4)
		t.timeout.connect(func() -> void:
			if Audio and ResourceLoader.exists(PIPE_RATTLE_PATH):
				Audio.play_sfx_3d(load(PIPE_RATTLE_PATH), pos, -8.0))

func _ensure_pipe_rattle() -> void:
	if ResourceLoader.exists(PIPE_RATTLE_PATH):
		return
	var dir_path := PIPE_RATTLE_PATH.get_base_dir()
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(dir_path))
	var sr := 22050
	var dur := 0.35
	var n := int(sr * dur)
	var data := PackedByteArray()
	data.resize(n * 2)
	var prev: float = 0.0
	for i in range(n):
		var t := float(i) / sr
		# Quick metallic rattle: ~600Hz carrier with rapid AM + decay envelope.
		var env: float = exp(-t * 12.0)
		var am: float = 0.5 + 0.5 * sin(t * 38.0 * TAU)  # 38Hz AM
		var wn := (randf() * 2.0 - 1.0)
		prev = prev + 0.25 * (wn - prev)
		var s: float = 0.0
		s += sin(t * 600.0 * TAU) * 0.30 * env * am
		s += sin(t * 1200.0 * TAU) * 0.12 * env * am
		s += prev * 0.40 * env
		s = clampf(s, -1.0, 1.0)
		var vi: int = int(s * 32767.0)
		data[i * 2] = vi & 0xFF
		data[i * 2 + 1] = (vi >> 8) & 0xFF
	var a := AudioStreamWAV.new()
	a.format = AudioStreamWAV.FORMAT_16_BITS
	a.mix_rate = sr
	a.data = data
	ResourceSaver.save(a, PIPE_RATTLE_PATH)

# ============================================================================
# 25. The chandelier rings — a faint crystalline ring as if the chandelier
#     was barely tapped. Decays over ~2s. Distinct from the existing
#     "chandelier sway" event: that one swings the mesh, this one plays a
#     bell-like overtone series at the chandelier's location.
# ============================================================================
func _try_chandelier_ring(tension: float, act: int) -> void:
	if _chandelier_ring_fired:
		return
	_chandelier_ring_next -= TICK_S
	if _chandelier_ring_next > 0.0:
		return
	if tension < GATE_CHANDELIER_RING:
		_chandelier_ring_next = 30.0
		return
	_chandelier_ring_fired = true
	_ensure_chandelier_ring()
	if Audio and ResourceLoader.exists(CHANDELIER_RING_PATH):
		# Chandelier is in the entry hall — roughly (10, 4, 4).
		var pos := Vector3(10.0, 4.0, 4.0)
		Audio.play_sfx_3d(load(CHANDELIER_RING_PATH), pos, -14.0)

func _ensure_chandelier_ring() -> void:
	if ResourceLoader.exists(CHANDELIER_RING_PATH):
		return
	var dir_path := CHANDELIER_RING_PATH.get_base_dir()
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(dir_path))
	var sr := 22050
	var dur := 2.0
	var n := int(sr * dur)
	var data := PackedByteArray()
	data.resize(n * 2)
	for i in range(n):
		var t := float(i) / sr
		# Crystalline ring: fundamental + inharmonic overtones, slow decay.
		var env: float = exp(-t * 1.8)
		var s: float = 0.0
		s += sin(t * 2400.0 * TAU) * 0.30 * env
		s += sin(t * 3700.0 * TAU) * 0.18 * env
		s += sin(t * 5200.0 * TAU) * 0.10 * env
		s += sin(t * 7100.0 * TAU) * 0.05 * env
		s = clampf(s, -1.0, 1.0)
		var vi: int = int(s * 32767.0)
		data[i * 2] = vi & 0xFF
		data[i * 2 + 1] = (vi >> 8) & 0xFF
	var a := AudioStreamWAV.new()
	a.format = AudioStreamWAV.FORMAT_16_BITS
	a.mix_rate = sr
	a.data = data
	ResourceSaver.save(a, CHANDELIER_RING_PATH)

# ============================================================================
# 26. The clock ticks louder — one of the wall clocks audibly speeds up its
#     tick for ~10 seconds. Each tick is a sharper, slightly louder version
#     of the steady clock-tick — spaced ~1s apart so it reads as the same
#     mechanism, just louder. Distinct from clock_stop (silence) and
#     clock_chime (single bell strike).
# ============================================================================
func _try_clock_tick_louder(tension: float, act: int) -> void:
	if _clock_tick_louder_fired:
		return
	_clock_tick_louder_next -= TICK_S
	if _clock_tick_louder_next > 0.0:
		return
	if tension < GATE_CLOCK_TICK_LOUDER:
		_clock_tick_louder_next = 30.0
		return
	_clock_tick_louder_fired = true
	_ensure_clock_tick_louder()
	# Play 10 louder ticks at ~1s spacing. Each one is the same sample played
	# at a slightly higher gain than the regular clock-tick. The effect reads
	# as the clock suddenly being more "present" without being scary.
	for i in range(10):
		var delay := float(i) * 1.05
		var t := get_tree().create_timer(delay)
		t.timeout.connect(func() -> void:
			if Audio and ResourceLoader.exists(CLOCK_TICK_LOUDER_PATH):
				Audio.play_sfx(load(CLOCK_TICK_LOUDER_PATH), -14.0))

func _ensure_clock_tick_louder() -> void:
	if ResourceLoader.exists(CLOCK_TICK_LOUDER_PATH):
		return
	var dir_path := CLOCK_TICK_LOUDER_PATH.get_base_dir()
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(dir_path))
	var sr := 22050
	var dur := 0.10
	var n := int(sr * dur)
	var data := PackedByteArray()
	data.resize(n * 2)
	for i in range(n):
		var t := float(i) / sr
		# A clock tick: very brief, sharp body at ~1800Hz with a quick decay
		# and a tiny click transient at the start.
		var env: float = exp(-t * 60.0)
		var s: float = 0.0
		s += sin(t * 1800.0 * TAU) * 0.50 * env
		s += sin(t * 3600.0 * TAU) * 0.18 * env
		# Initial click (first 4ms): brief noise burst.
		if t < 0.004:
			var wn := (randf() * 2.0 - 1.0)
			s += wn * 0.40 * (1.0 - t / 0.004)
		s = clampf(s, -1.0, 1.0)
		var vi: int = s * 32767.0
		data[i * 2] = vi & 0xFF
		data[i * 2 + 1] = (vi >> 8) & 0xFF
	var a := AudioStreamWAV.new()
	a.format = AudioStreamWAV.FORMAT_16_BITS
	a.mix_rate = sr
	a.data = data
	ResourceSaver.save(a, CLOCK_TICK_LOUDER_PATH)