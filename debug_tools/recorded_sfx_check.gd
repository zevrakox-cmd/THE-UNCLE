extends Node
## Project-aware compile and resource integration checks. Does not play audio or alter saves.
const Recordings := preload("res://scripts/audio/recorded_sfx.gd")
var _failures: Array[String] = []


func _ready() -> void:
	_run.call_deferred()


func _check(condition: bool, message: String) -> void:
	if not condition:
		_failures.append(message)
		push_error("[RECORDED-SFX] " + message)


func _check_export_remap(audio: Node) -> void:
	# Simulate Godot's text-to-binary export remap in user://, never in the package.
	var redirect: ResourceFormatLoader = audio.get("_recording_loader") as ResourceFormatLoader
	_check(redirect != null, "Recording resource loader missing")
	if redirect == null:
		return
	var fixture_dir: String = "user://recorded_sfx_test_%d_%d" % [OS.get_process_id(), Time.get_ticks_usec()]
	_check(DirAccess.make_dir_recursive_absolute(fixture_dir) == OK, "Cannot create export-remap fixture")
	var authored_path: String = fixture_dir + "/exported_click.tres"
	var binary_path: String = fixture_dir + "/exported_click.res"
	_check(ResourceSaver.save(Resource.new(), binary_path) == OK, "Cannot save binary remap fixture")
	var remap: ConfigFile = ConfigFile.new()
	remap.set_value("remap", "path", binary_path)
	_check(remap.save(authored_path + ".remap") == OK, "Cannot save export remap fixture")
	redirect.call("_index_export_remap", "res://assets/audio/click.tres", authored_path + ".remap")
	_check(ResourceLoader.exists(authored_path), "Export-remapped alias does not exist")
	var exported: AudioStream = ResourceLoader.load(authored_path, "", ResourceLoader.CACHE_MODE_IGNORE) as AudioStream
	_check(exported is AudioStreamOggVorbis, "Binary export remap bypassed the recording loader")
	if exported != null:
		_check(String(exported.get_meta("recorded_sfx_cue", "")) == "light_click", "Binary export selected the wrong recording")
	_check(not bool(redirect.call("_recognize_path", "res://unrelated.res", &"")), "Loader intercepted an unrelated binary resource")
	DirAccess.remove_absolute(authored_path + ".remap")
	DirAccess.remove_absolute(binary_path)
	DirAccess.remove_absolute(fixture_dir)
	print("[RECORDED-SFX] binary export remap checked")


func _run() -> void:
	var audio: Node = get_node_or_null("/root/Audio")
	_check(audio != null, "Audio autoload missing")
	if audio != null:
		_check_export_remap(audio)
		_check(not bool(audio.call("_can_generate_audio")), "Gameplay must not generate audio, even from the editor executable")
		var explicit_sting: AudioStream = Recordings.stream("gasp")
		audio.call("play_stinger", explicit_sting, -80.0)
		var stinger_player: AudioStreamPlayer = audio.get("_stinger") as AudioStreamPlayer
		_check(stinger_player != null and stinger_player.stream == explicit_sting, "Explicit stinger was replaced by the default")
		if stinger_player != null:
			stinger_player.stop()
		for cue_id: String in ["breathing", "cough", "sigh_long", "hum"]:
			var vocal: AudioStream = audio.call("_get_vocal_stream", cue_id) as AudioStream
			_check(vocal != null and vocal.has_meta("recorded_sfx_source"), "Nonverbal playback bypassed the curated recording: " + cue_id)
	for cue_id: String in Recordings.PATHS:
		var recording: AudioStream = Recordings.stream(cue_id)
		_check(recording is AudioStreamOggVorbis, "Cue is not a recording: " + cue_id)
		if recording is AudioStreamOggVorbis:
			_check(recording.get_length() > 0.02, "Empty recording: " + cue_id)
			_check((recording as AudioStreamOggVorbis).loop == (cue_id in Recordings.LOOPS), "Wrong loop flag: " + cue_id)
	for legacy: String in Recordings.LEGACY:
		_check(ResourceLoader.exists(legacy), "Legacy alias does not exist: " + legacy)
		var recording: AudioStream = load(legacy) as AudioStream
		_check(recording is AudioStreamOggVorbis, "Legacy load still returns synthesized PCM: " + legacy)
		if recording != null:
			var expected_key: String = String(Recordings.LEGACY[legacy])
			_check(String(recording.get_meta("recorded_sfx_source", "")) == String(Recordings.PATHS[expected_key]), "Wrong recording source / loader bypass: " + legacy)
		var uncached: AudioStream = ResourceLoader.load(legacy, "", ResourceLoader.CACHE_MODE_IGNORE) as AudioStream
		_check(uncached is AudioStreamOggVorbis, "Uncached legacy load bypassed redirect: " + legacy)
	var first: AudioStreamOggVorbis = Recordings.stream("water_loop") as AudioStreamOggVorbis
	var second: AudioStreamOggVorbis = Recordings.stream("water_loop") as AudioStreamOggVorbis
	if first != null and second != null:
		first.loop = false
		_check(second.loop, "Loop mutation leaked between consumers")
	for material: String in ["wood", "carpet", "tile", "grass"]:
		var last: int = -1
		for sample_index: int in 30:
			Recordings.footstep(material)
			var surface: String = "concrete" if material == "tile" else material
			var chosen: int = int(Recordings._last_step[surface])
			_check(chosen != last, "Immediate repeated footstep: " + material)
			last = chosen
	# The protected PhoneUI creates its vibration before inserting a player. Check the exact hook contract.
	var phone_host: Node = Node.new()
	phone_host.add_to_group("phone_ui")
	add_child(phone_host)
	var vibration_player: AudioStreamPlayer = AudioStreamPlayer.new()
	vibration_player.stream = AudioStreamWAV.new()
	phone_host.add_child(vibration_player)
	_check(vibration_player.stream is AudioStreamOggVorbis, "Protected phone vibration was not replaced")
	_check(String(vibration_player.stream.get_meta("recorded_sfx_cue", "")) == "phone_vibrate", "Phone got the wrong recording")
	phone_host.queue_free()
	var phone_script: GDScript = load("res://scripts/ui/phone_ui.gd") as GDScript
	var real_phone: Node = phone_script.new() as Node
	add_child(real_phone)
	var buzz_sentinel: AudioStreamWAV = real_phone.get("_buzz_stream") as AudioStreamWAV
	_check(buzz_sentinel != null and buzz_sentinel.data.is_empty(), "Protected phone still needs to synthesize its buzz")
	real_phone.call("_buzz")
	var recorded_vibration: bool = false
	for child: Node in real_phone.get_children():
		if child is AudioStreamPlayer:
			var output: AudioStreamPlayer = child as AudioStreamPlayer
			if output.stream != null and String(output.stream.get_meta("recorded_sfx_cue", "")) == "phone_vibrate":
				recorded_vibration = true
			output.stop()
	_check(recorded_vibration, "Actual PhoneUI did not play the recorded vibration")
	real_phone.queue_free()
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string("res://docs/real_sfx_code_changes_2026-11-14.json"))
	if parsed is Array:
		for script_path: String in parsed:
			var script: GDScript = load("res://" + script_path) as GDScript
			_check(script != null and script.can_instantiate(), "Changed script failed compilation: " + script_path)
	else:
		_check(false, "Changed-script manifest unavailable")
	print("[RECORDED-SFX] cues=", Recordings.PATHS.size(), " aliases=", Recordings.LEGACY.size(), " failures=", _failures.size())
	await get_tree().process_frame
	get_tree().quit(0 if _failures.is_empty() else 1)
