extends Node
## ChachaVoice: what you hear of him while he hunts in the captive house (Granny-style taunts, Resident Evil-style presence).
## Watches the hunter's AI state and the player, and speaks from his head in 3D, with cooldowns so he never spams:
##   PATROL   -> now and then, to himself ("This house tells me everything, beta.", a low chuckle)
##   SEARCH   -> calling for you ("Arham... where are you?", "I know you're in here.")
##   CHASE    -> the moment he sees you ("I can see you!", "There you are!", "Don't run from family!")
##   you hidden within 4 m while he searches -> "I can hear you breathing...", "Are you in here? Hmm?", a laugh
##   shot     -> "Aagh! You... you shot your Chacha?!"
##   after a catch, when the next night starts -> "Another night together, beta."
## Lines: data/chacha_barks.json; audio: assets/audio/voice_final/<lang>/barks/<stem>.ogg (Gemini TTS, tools/gemini_revoice.py).

const BARKS := "res://data/chacha_barks.json"
const I18N := preload("res://scripts/systems/i18n.gd")
const PATROL := 1
const CHASE := 2
const SEARCH := 3
const STORY_BARK_DUCK_DB := -12.0
const STORY_BARK_DUCK_IN_S := 0.045
const STORY_BARK_DUCK_OUT_S := 0.25

var guest: Node3D = null
var sqd: Node = null
var _voice: AudioStreamPlayer3D
var _groups: Dictionary = {}     # group -> [stem]
var _text: Dictionary = {}       # stem -> {"en":..., "ur":...}
var _last_state := -1
var _cool := 8.0
var _patrol_t := 30.0
var _near_t := 0.0
var _last_stem := ""
var _was_staggered := false
var _catches_seen := 0
var _pending_memory_taunt: String = ""
var _memory_wait: float = 0.0


func setup(g: Node3D, director: Node) -> void:
	guest = g
	sqd = director
	name = "ChachaVoice"
	var f := FileAccess.open(BARKS, FileAccess.READ)
	if f != null:
		var data: Dictionary = JSON.parse_string(f.get_as_text())
		for stem in data:
			if String(stem).begins_with("_"):
				continue
			var b: Dictionary = data[stem]
			_text[stem] = b
			var grp := String(b.get("group", "search"))
			if not _groups.has(grp):
				_groups[grp] = []
			(_groups[grp] as Array).append(stem)
	_voice = AudioStreamPlayer3D.new()
	_voice.name = "ChachaVoice3D"
	_voice.unit_size = 5.0
	_voice.max_distance = 45.0
	_voice.attenuation_filter_cutoff_hz = 3500.0   # through walls and from far away he sounds muffled
	_voice.attenuation_filter_db = -18.0
	_voice.bus = "Voice" if AudioServer.get_bus_index("Voice") >= 0 else ("SFX" if AudioServer.get_bus_index("SFX") >= 0 else "Master")
	g.add_child(_voice)
	_voice.position = Vector3(0, 1.62, 0)
	_catches_seen = int(sqd.get("_captive_catches")) if sqd != null else 0


## This actor has a separate Voice player. Ambient/Music sidechain does not
## turn him down under a story line, so balance only his bark player.
func _story_voice_playing() -> bool:
	if not is_instance_valid(sqd):
		return false
	var line := sqd.get("_audio_dialogue") as AudioStreamPlayer
	return is_instance_valid(line) and line.playing and not line.stream_paused


func _bark_mix_target_db() -> float:
	return STORY_BARK_DUCK_DB if I18N.voices_on() and _story_voice_playing() else 0.0


func _bark_subtitle_slot_free() -> bool:
	return is_instance_valid(sqd) and not _story_voice_playing() and not bool(sqd.get("_say_busy")) and float(sqd.get("_subtitle_timer")) <= 0.0


func _process(delta: float) -> void:
	# Restore the nominal level even if an existing cue is still finishing
	# after a focus/visibility/stage change. This doesn't start or stop audio.
	if is_instance_valid(_voice):
		var target_db := _bark_mix_target_db()
		var fade_s := STORY_BARK_DUCK_IN_S if target_db < _voice.volume_db else STORY_BARK_DUCK_OUT_S
		_voice.volume_db = move_toward(_voice.volume_db, target_db, absf(STORY_BARK_DUCK_DB) * delta / fade_s)
	if guest == null or not is_instance_valid(guest) or sqd == null or not guest.visible:
		return
	if int(sqd.get("current_stage")) != int(sqd.StoryStage.CAPTIVE_ESCAPE) or bool(sqd.get("_catch_active")):
		return
	_cool -= delta
	_patrol_t -= delta
	var player := sqd.get("player") as Node3D
	var dist := guest.global_position.distance_to(player.global_position) if player != null else 99.0
	var st := int(guest.get("state"))
	# shot: always, at once
	var stag := float(guest.get("_stagger_t")) if guest.get("_stagger_t") != null else 0.0
	if stag > 0.1 and not _was_staggered:
		_say(["hurt"], true)
	_was_staggered = stag > 0.1
	# a new night after a catch
	var catches := int(sqd.get("_captive_catches"))
	if catches > _catches_seen:
		_catches_seen = catches
		var chapter: Node = sqd.get("captive")
		var memory: Node = chapter.get("memory") if is_instance_valid(chapter) else null
		_pending_memory_taunt = String(memory.get("last_taunt")) if is_instance_valid(memory) else ""
		_memory_wait = 9.0
		if _pending_memory_taunt == "":
			# [20 Nov bug hunt] not after the last night (it played over the bad ending), not over a running line
			if catches < int(sqd.call("captive_nights")):
				get_tree().create_timer(9.0, false).timeout.connect(func() -> void:
					if is_instance_valid(self) and is_instance_valid(sqd) and not bool(sqd.get("game_ended")) and not bool(sqd.get("_catch_active")):
						_say(["night"], not _voice.playing))
	if st != _last_state:
		_last_state = st
		match st:
			CHASE:
				_say(["chase"], true)
			SEARCH:
				_say(["noise", "search"] if randf() < 0.5 else ["search", "lost"])
	# you are hiding and he is close: he knows, or acts like it
	if bool(sqd.get("is_hiding")) and dist < 4.0 and st in [PATROL, SEARCH]:
		_near_t += delta
		if _near_t > 2.5:
			_say(["near_hidden", "laugh"])
			_near_t = -14.0
	else:
		_near_t = maxf(_near_t - delta, 0.0) if _near_t > 0.0 else minf(_near_t + delta, 0.0)
	_memory_wait = maxf(0.0, _memory_wait - delta)
	if _pending_memory_taunt != "" and _memory_wait <= 0.0 and _cool <= 0.0 and not _voice.playing and dist < 14.0 and st in [PATROL, SEARCH] and _bark_subtitle_slot_free():
		var entry: Dictionary = _text.get(_pending_memory_taunt, {})
		if not entry.is_empty():
			var source: String = String(entry.get("en", ""))
			sqd.call("show_subtitle", "Chachu Nadeem", source, 3.2)
			_cool = 12.0
		_pending_memory_taunt = ""
	# to himself, now and then, while he walks the house
	if st == PATROL and _patrol_t <= 0.0:
		_say(["patrol", "laugh", "search"])
		_patrol_t = randf_range(24.0, 48.0)


var _said_at := {}   # stem -> ticks msec when last said

func _say(groups: Array, force := false) -> void:
	if not force and (_cool > 0.0 or _voice.playing):
		return
	var pool: Array = []
	for g in groups:
		pool.append_array(_groups.get(g, []))
	var lang := "ur" if I18N.voice_lang() == "ur" else "en"
	pool = pool.filter(func(s: String) -> bool: return s != _last_stem and (ResourceLoader.exists(_path(lang, s)) or ResourceLoader.exists(_path("en", s))))
	if pool.is_empty():
		return
	# [21 Nov] the tester: his chase lines repeat too often. Nothing said in the last 60 s comes back; if the whole group
	# was used that recently, the one said longest ago does
	var now := Time.get_ticks_msec()
	var fresh := pool.filter(func(s: String) -> bool: return now - int(_said_at.get(s, -1000000)) > 60000)
	var stem: String
	if not fresh.is_empty():
		stem = fresh[randi() % fresh.size()]
	else:
		stem = pool[0]
		for s2 in pool:
			if int(_said_at.get(s2, 0)) < int(_said_at.get(stem, 0)):
				stem = s2
	_said_at[stem] = now
	var path := _path(lang, stem)
	if not ResourceLoader.exists(path):
		path = _path("en", stem)
	_voice.stream = load(path)
	_voice.pitch_scale = 1.0
	_voice.volume_db = _bark_mix_target_db()
	_voice.play()
	print("[ChachaVoice] %s (%s)" % [stem, lang])
	_last_stem = stem
	_cool = randf_range(7.0, 13.0)
	# Close barks may use a free slot; never replace active story/quest text.
	var player := sqd.get("player") as Node3D
	if player != null and guest.global_position.distance_to(player.global_position) < 14.0 and I18N.sub_lang() != "off" and _bark_subtitle_slot_free():
		var line: String = String((_text[stem] as Dictionary).get("ur" if I18N.sub_lang() == "ur" else "en", ""))
		sqd.call("_show_subtitle_raw", I18N.speaker("Chachu Nadeem"), line, 2.6)


func _path(lang: String, stem: String) -> String:
	return "res://assets/audio/voice_final/%s/barks/%s.ogg" % [lang, stem]
