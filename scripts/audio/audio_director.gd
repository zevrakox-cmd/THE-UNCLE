extends Node
## AudioDirector: owns positional room sources, sidechain dialogue ducking,
## smooth silence_window(), mobile mix profile (OS.has_feature("mobile")),
## and adaptive multi-stem tension music (wired in Part 7).

const AudioMix := preload("res://scripts/audio/audio_mix.gd")
const I18N := preload("res://scripts/systems/i18n.gd")
const TV_STATIC := "res://assets/audio/ambience/fs_alt_tv_static_loop.ogg"
const TV_STAGE := 6 # StoryStage.TV_EVENING in story_quest_director.gd.
const TV_FALLBACK_POSITION := Vector3(9.25, 1.9, -2.23)

var director: Node = null
var player: Node3D = null
var uncle_actor: Node3D = null
var cellar_world: Node3D = null
var _tv: AudioStreamPlayer3D = null
var _tv_on := false
var _tick := 0.0
var _night_audio: Node = null

# Sidechain dialogue ducking state (bus-level Amplify effect on Ambient & Music)
var _duck_fx: Dictionary = {}
var _duck_db: float = 0.0
var _duck_hold_t: float = 0.0

# Smooth silence_window state (separate Amplify effect so it composes cleanly with ducking)
var _silence_fx: Dictionary = {}
var _silence_tween: Tween = null
var _silence_active: bool = false

# Mobile mix profile effects
var _mobile_applied: bool = false

# Adaptive 4-layer tension stems (90 BPM / 32.0 s matched loops)
const ADAPTIVE_STEMS := {
	"drone": "res://assets/audio/music/adaptive/stem_drone.ogg",
	"pulse": "res://assets/audio/music/adaptive/stem_pulse.ogg",
	"strings": "res://assets/audio/music/adaptive/stem_strings.ogg",
	"percussion": "res://assets/audio/music/adaptive/stem_percussion.ogg",
}
var _stem_players: Dictionary = {}
var _stem_weights: Dictionary = {"drone": 0.0, "pulse": 0.0, "strings": 0.0, "percussion": 0.0}
var _stem_started: bool = false


func setup(story_director: Node) -> void:
	director = story_director
	player = story_director.get("player") as Node3D
	uncle_actor = story_director.get("uncle_actor") as Node3D
	cellar_world = story_director.get("cellar_world") as Node3D
	_setup_bus_effects()
	_apply_mobile_profile()
	_setup_adaptive_music()
	call_deferred("_create_tv_source")
	_night_audio = (preload("res://scripts/audio/night_audio.gd") as GDScript).new()
	add_child(_night_audio)
	_night_audio.call("setup", story_director)
	Engine.set_meta("audio_director_sidechain_active", AudioMix.sidechain_duck_enabled())


func _setup_bus_effects() -> void:
	for bus_name: String in ["Ambient", "Music"]:
		var idx: int = AudioServer.get_bus_index(bus_name)
		if idx < 0:
			continue
		var duck_fx := AudioEffectAmplify.new()
		duck_fx.volume_db = 0.0
		AudioServer.add_bus_effect(idx, duck_fx)
		_duck_fx[bus_name] = duck_fx

		var sil_fx := AudioEffectAmplify.new()
		sil_fx.volume_db = 0.0
		AudioServer.add_bus_effect(idx, sil_fx)
		_silence_fx[bus_name] = sil_fx


func _apply_mobile_profile() -> void:
	if _mobile_applied or not AudioMix.is_mobile_profile():
		return
	_mobile_applied = true
	Engine.set_meta("mobile_mix_active", true)

	# Music -3 dB on mobile speakers so dialogue & spatial cues cut through.
	var music_idx: int = AudioServer.get_bus_index("Music")
	if music_idx >= 0:
		var m_trim := AudioEffectAmplify.new()
		m_trim.volume_db = AudioMix.db("mobile.music_trim_db", -3.0)
		AudioServer.add_bus_effect(music_idx, m_trim)

	# Phone speakers roll off sharply below ~200 Hz: trim sub-160 Hz rumble and boost 200-800 Hz presence
	# on Ambient so drones and thunder translate on mobile speakers without clipping.
	var amb_idx: int = AudioServer.get_bus_index("Ambient")
	if amb_idx >= 0:
		var eq := AudioEffectEQ6.new()
		eq.set_band_gain_db(0, AudioMix.db("mobile.sub_trim_db", -4.0))       # ~32 Hz
		eq.set_band_gain_db(1, AudioMix.db("mobile.sub_trim_db", -4.0) * 0.5) # ~100 Hz
		eq.set_band_gain_db(2, AudioMix.db("mobile.presence_boost_db", 4.0))  # ~320 Hz (200-800 Hz band)
		eq.set_band_gain_db(3, AudioMix.db("mobile.presence_boost_db", 4.0) * 0.5) # ~1000 Hz edge
		AudioServer.add_bus_effect(amb_idx, eq)

	# Gentle compressor on Master for small-speaker consistency.
	var master_idx: int = AudioServer.get_bus_index("Master")
	if master_idx >= 0:
		var comp := AudioEffectCompressor.new()
		comp.threshold = AudioMix.db("mobile.master_compressor.threshold_db", -16.0)
		comp.ratio = AudioMix.db("mobile.master_compressor.ratio", 2.5)
		comp.attack_us = AudioMix.db("mobile.master_compressor.attack_us", 12.0)
		comp.release_ms = AudioMix.db("mobile.master_compressor.release_ms", 140.0)
		comp.gain = AudioMix.db("mobile.master_compressor.gain_db", 1.5)
		AudioServer.add_bus_effect(master_idx, comp)


## Smooth engineered silence across all ambient beds and music players.
## Never mutes Voice or SFX buses so dialogue and the following scare hit cleanly.
func silence_window(hold: float = 3.0, depth_db: float = -52.0, fade_down_s: float = -1.0) -> void:
	var down_s: float = AudioMix.db("silence.fade_down_s", 0.55) if fade_down_s < 0.0 else maxf(0.05, fade_down_s)
	var up_s: float = AudioMix.db("silence.fade_up_s", 1.35)
	var target_depth: float = clampf(depth_db, -60.0, 0.0)
	if _silence_tween != null and _silence_tween.is_valid():
		_silence_tween.kill()
	_silence_active = true
	_silence_tween = create_tween().set_parallel(false)
	for bus_name: String in _silence_fx.keys():
		var fx: AudioEffectAmplify = _silence_fx[bus_name]
		if is_instance_valid(fx):
			_silence_tween.parallel().tween_property(fx, "volume_db", target_depth, down_s).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	var beds: Node = director.get("_beds") as Node if is_instance_valid(director) else null
	if is_instance_valid(beds) and beds.has_method("set_silence_attenuation"):
		beds.call("set_silence_attenuation", target_depth, down_s)
	if is_instance_valid(_night_audio) and _night_audio.has_method("set_silence_attenuation"):
		_night_audio.call("set_silence_attenuation", target_depth, down_s)
	_silence_tween.tween_interval(maxf(hold, 0.0))
	_silence_tween.tween_callback(func() -> void:
		if is_instance_valid(beds) and beds.has_method("set_silence_attenuation"):
			beds.call("set_silence_attenuation", 0.0, up_s)
		if is_instance_valid(_night_audio) and _night_audio.has_method("set_silence_attenuation"):
			_night_audio.call("set_silence_attenuation", 0.0, up_s))
	for bus_name: String in _silence_fx.keys():
		var fx_up: AudioEffectAmplify = _silence_fx[bus_name]
		if is_instance_valid(fx_up):
			_silence_tween.parallel().tween_property(fx_up, "volume_db", 0.0, up_s).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	_silence_tween.tween_callback(func() -> void: _silence_active = false)


func _create_tv_source() -> void:
	if not ResourceLoader.exists(TV_STATIC) or get_parent() == null:
		return
	var stream := load(TV_STATIC)
	if stream is AudioStreamOggVorbis:
		(stream as AudioStreamOggVorbis).loop = true
	_tv = AudioStreamPlayer3D.new()
	_tv.name = "LivingRoomTVStatic"
	_tv.stream = stream
	_tv.bus = "Ambient"
	_tv.volume_db = -80.0
	_tv.unit_size = 2.0
	_tv.max_distance = 15.0
	_tv.attenuation_model = AudioStreamPlayer3D.ATTENUATION_INVERSE_DISTANCE
	_tv.attenuation_filter_cutoff_hz = 4200.0
	get_parent().add_child(_tv)
	_tv.global_position = _tv_position()
	_tv.play()


func _tv_position() -> Vector3:
	if director != null and director.get_parent() != null:
		var house := director.get_parent().get_node_or_null("HouseModel")
		if house != null:
			var tv_mesh := house.find_child("TV_03", true, false) as Node3D
			if tv_mesh != null:
				return tv_mesh.global_position
	return TV_FALLBACK_POSITION


func _is_voice_active() -> bool:
	var voice_idx: int = AudioServer.get_bus_index("Voice")
	if voice_idx >= 0:
		var peak_l: float = AudioServer.get_bus_peak_volume_left_db(voice_idx, 0)
		var peak_r: float = AudioServer.get_bus_peak_volume_right_db(voice_idx, 0)
		if maxf(peak_l, peak_r) > -48.0:
			return true
	if is_instance_valid(director):
		var dlg: Variant = director.get("_audio_dialogue")
		if dlg is AudioStreamPlayer and (dlg as AudioStreamPlayer).playing:
			return true
	return false


func _tick_sidechain_ducking(delta: float) -> void:
	var enabled: bool = AudioMix.sidechain_duck_enabled()
	Engine.set_meta("audio_director_sidechain_active", enabled)
	if not enabled:
		_duck_hold_t = 0.0
		_duck_db = move_toward(_duck_db, 0.0, (7.0 / 0.2) * delta)
	else:
		var speaking: bool = _is_voice_active()
		if speaking:
			_duck_hold_t = 0.12
		else:
			_duck_hold_t = maxf(0.0, _duck_hold_t - delta)
		var dialogue_duck_db: float = AudioMix.sidechain_duck_db() * (1.0 if I18N.voices_on() else 0.45)
		var target_db: float = dialogue_duck_db if (_duck_hold_t > 0.0) else 0.0
		var rate: float = absf(dialogue_duck_db) / (AudioMix.sidechain_attack_s() if target_db < _duck_db else AudioMix.sidechain_release_s())
		_duck_db = move_toward(_duck_db, target_db, rate * delta)

	for bus_name: String in _duck_fx:
		var fx: AudioEffectAmplify = _duck_fx[bus_name]
		if is_instance_valid(fx):
			fx.volume_db = _duck_db


func _setup_adaptive_music() -> void:
	var music_bus: String = "Music" if AudioServer.get_bus_index("Music") >= 0 else "Master"
	for stem_id: String in ADAPTIVE_STEMS:
		var path: String = String(ADAPTIVE_STEMS[stem_id])
		var stream: AudioStream = null
		if ResourceLoader.exists(path):
			stream = load(path) as AudioStream
		elif FileAccess.file_exists(path):
			stream = AudioStreamOggVorbis.load_from_file(ProjectSettings.globalize_path(path))
		if stream == null:
			continue
		var dup: AudioStream = stream.duplicate() as AudioStream
		if dup is AudioStreamOggVorbis:
			(dup as AudioStreamOggVorbis).loop = true
		var p := AudioStreamPlayer.new()
		p.name = "Adaptive_" + stem_id
		p.bus = music_bus
		p.stream = dup
		p.volume_db = -80.0
		add_child(p)
		_stem_players[stem_id] = p


func _is_chasing() -> bool:
	if bool(Engine.get_meta("hunter_chasing", false)):
		return true
	var tree: SceneTree = get_tree()
	if tree != null:
		for g: Node in tree.get_nodes_in_group("guest"):
			if is_instance_valid(g) and g.is_inside_tree():
				var st: Variant = g.get("state")
				if st != null and int(st) == 2:
					return true
	return false


func _tick_adaptive_music(delta: float) -> void:
	if _stem_players.is_empty():
		return
	var enabled: bool = AudioMix.flag("adaptive_music.enabled", true)
	var fade_s: float = maxf(0.1, AudioMix.db("adaptive_music.fade_s", 2.0))
	var menace: float = clampf(float(Engine.get_meta("hunter_menace", 0.0)), 0.0, 100.0)
	var chasing: bool = _is_chasing()
	var stage_val: Variant = director.get("current_stage") if is_instance_valid(director) else 0
	# the same stages the old story score played in (story_soundscape.gd): not during dinner, the conversations (< 15)
	# or the ending (25 / game over), where the scenes have their own sound
	var st_i: int = int(stage_val)
	var ended: bool = is_instance_valid(director) and bool(director.get("game_ended"))
	var active_horror: bool = enabled and not ended and ((st_i >= 15 and st_i != 25) or chasing)

	var targets := {"drone": 0.0, "pulse": 0.0, "strings": 0.0, "percussion": 0.0}
	if active_horror:
		targets["drone"] = 1.0 if menace <= 60.0 else lerpf(1.0, 0.55, clampf((menace - 60.0) / 40.0, 0.0, 1.0))
		targets["pulse"] = clampf((menace - 20.0) / 25.0, 0.0, 1.0) if menace >= 30.0 or chasing else clampf(menace / 30.0 * 0.15, 0.0, 0.15)
		targets["strings"] = clampf((menace - 55.0) / 30.0, 0.0, 1.0) if (menace >= 60.0 or chasing) else 0.0
		targets["percussion"] = 1.0 if chasing else 0.0

	var step: float = delta / fade_s
	var any_audible: bool = false
	for stem_id: String in _stem_players:
		var w_cur: float = float(_stem_weights.get(stem_id, 0.0))
		var w_tgt: float = float(targets.get(stem_id, 0.0))
		var w_next: float = move_toward(w_cur, w_tgt, step)
		_stem_weights[stem_id] = w_next
		if w_next > 0.005:
			any_audible = true

	if any_audible and not _stem_started:
		_stem_started = true
		for stem_id: String in _stem_players:
			var p0: AudioStreamPlayer = _stem_players[stem_id]
			if is_instance_valid(p0):
				p0.play(0.0)

	if not _stem_started:
		return

	var base_dbs := {
		"drone": AudioMix.db("adaptive_music.drone_db", -22.0),
		"pulse": AudioMix.db("adaptive_music.pulse_db", -20.0),
		"strings": AudioMix.db("adaptive_music.strings_db", -19.0),
		"percussion": AudioMix.db("adaptive_music.percussion_db", -16.0),
	}
	for stem_id: String in _stem_players:
		var p: AudioStreamPlayer = _stem_players[stem_id]
		if not is_instance_valid(p):
			continue
		var w: float = float(_stem_weights.get(stem_id, 0.0))
		p.volume_db = -80.0 if w <= 0.002 else (float(base_dbs[stem_id]) + linear_to_db(w))


func _process(delta: float) -> void:
	_tick_sidechain_ducking(delta)
	_tick_adaptive_music(delta)
	if director == null or not is_instance_valid(director) or _tv == null or not is_instance_valid(_tv):
		return
	_tick -= delta
	if _tick > 0.0:
		return
	_tick = 0.2
	var stage_value: Variant = director.get("current_stage")
	var should_play := int(stage_value) == TV_STAGE
	if should_play == _tv_on:
		return
	_tv_on = should_play
	var target_db := AudioMix.db("sources.tv.static", -35.0) if should_play else -80.0
	if should_play and not _tv.playing:
		_tv.play()
	var tween := create_tween()
	tween.tween_property(_tv, "volume_db", target_db, 0.45)
	if not should_play:
		tween.tween_callback(Callable(_tv, "stop"))


func _exit_tree() -> void:
	Engine.set_meta("audio_director_sidechain_active", false)
	if _silence_tween != null and _silence_tween.is_valid():
		_silence_tween.kill()
	for bus_name: String in _duck_fx:
		var idx: int = AudioServer.get_bus_index(bus_name)
		var fx: AudioEffect = _duck_fx[bus_name]
		if idx >= 0 and is_instance_valid(fx):
			for i: int in range(AudioServer.get_bus_effect_count(idx) - 1, -1, -1):
				if AudioServer.get_bus_effect(idx, i) == fx:
					AudioServer.remove_bus_effect(idx, i)
	for bus_name: String in _silence_fx:
		var idx2: int = AudioServer.get_bus_index(bus_name)
		var fx2: AudioEffect = _silence_fx[bus_name]
		if idx2 >= 0 and is_instance_valid(fx2):
			for i: int in range(AudioServer.get_bus_effect_count(idx2) - 1, -1, -1):
				if AudioServer.get_bus_effect(idx2, i) == fx2:
					AudioServer.remove_bus_effect(idx2, i)
	if is_instance_valid(_tv):
		_tv.stop()
	for stem_id: String in _stem_players:
		var p: AudioStreamPlayer = _stem_players[stem_id]
		if is_instance_valid(p):
			p.stop()
