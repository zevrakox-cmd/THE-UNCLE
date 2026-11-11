extends Node
var failures := 0

func _ready() -> void:
	A11y.master_volume_db = -6
	A11y.music_volume_db = -14
	A11y.sfx_volume_db = -21
	A11y.ambient_volume_db = -18
	A11y.voice_volume_db = -30
	A11y.apply_audio()
	await get_tree().create_timer(.6).timeout
	for bus: String in ["Master","Music","SFX","Ambient","Voice"]:
		check(absf(level(bus)-A11y.effective_audio_db(bus)) < .05, bus+" preference survives live mix")
	Audio.call("_begin_voice_duck", .5)
	await get_tree().create_timer(.2).timeout
	check(level("Music") < A11y.effective_audio_db("Music") - .5, "dialogue ducks below chosen music level")
	A11y.music_volume_db = -7
	await get_tree().create_timer(.15).timeout
	check(absf(level("Music") - A11y.effective_audio_db("Music",float(Audio.get("_duck_current_db")))) < .05, "music change during dialogue takes effect")
	await get_tree().create_timer(2).timeout
	check(absf(level("Music") - A11y.effective_audio_db("Music")) < .08, "duck returns to chosen level without drift")
	A11y.music_volume_db = -80
	A11y.sfx_volume_db = -80
	A11y.ambient_volume_db = -80
	Audio.set("_sfx_bus_boost_current", 6.0)
	Audio.set("_amb_db_current", -8.0)
	Audio.call("_begin_voice_duck", .5)
	await get_tree().create_timer(.2).timeout
	for bus: String in ["Music","SFX","Ambient"]:
		check(level(bus) <= -79.9, bus+" mute survives dynamic gains")
	A11y.ambient_volume_db = 0
	A11y.voice_volume_db = 0
	check(is_equal_approx(A11y.effective_audio_db("Ambient"),-4), "default preserves authored ambient bus")
	check(is_equal_approx(A11y.effective_audio_db("Voice"),-1), "default preserves authored voice bus")
	print("[AUDIO-SETTINGS] FINISHED failures=",failures)
	get_tree().quit(0 if failures == 0 else 1)

func level(bus: String) -> float:
	return AudioServer.get_bus_volume_db(AudioServer.get_bus_index(bus))

func check(ok: bool, message: String) -> void:
	print("[AUDIO-SETTINGS] ","PASS " if ok else "FAIL ",message)
	if not ok: failures += 1
