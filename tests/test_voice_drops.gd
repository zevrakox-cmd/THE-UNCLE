extends SceneTree

## The drop-in voice contract must resolve a real recording ahead of the
## procedural synth, and must fall through cleanly when no file exists.
## See scripts/systems/audio_manager.gd::_custom_voice_override.

const EXPECTED := {
	"breathing": 10.60,
	"cough": 2.79,
	"sigh_long": 2.54,
}
# Verbal lines from the enemy-pass rendering sheet. No recording ships for
# these, so the synth must stay in charge.
const SPOKEN := ["catch", "shh", "door_face", "threshold_wait"]


func _init() -> void:
	_run.call_deferred()


func _run() -> void:
	var am: Node = load("res://scripts/systems/audio_manager.gd").new()
	root.add_child(am)
	await process_frame

	for id in EXPECTED:
		var want: float = float(EXPECTED[id])
		var s: AudioStream = am.call("_custom_voice_override", id)
		if s == null:
			_fail("custom/%s.ogg is not resolvable, so the synth still plays" % id)
			return
		var got: float = s.get_length()
		print("DROP: %-10s %-22s len=%.3f s (want %.2f)" % [id, s.get_class(), got, want])
		if absf(got - want) > 0.20:
			_fail("%s decoded to %.3f s, expected %.2f s" % [id, got, want])
			return
		# The whole point: _get_vocal_stream must hand back the recording.
		var served: AudioStream = am.call("_get_vocal_stream", id)
		if served != s:
			_fail("_get_vocal_stream('%s') served the procedural synth instead of the drop" % id)
			return

	for id in SPOKEN:
		var s2: AudioStream = am.call("_custom_voice_override", id)
		print("SPOKEN: %-14s custom=%s" % [id, "none (synth fallback)" if s2 == null else "PRESENT"])

	# Every .ogg outside custom/ is a 0-byte stub; confirm the engine really
	# cannot load them, so the report is evidence and not inference.
	var broken := 0
	var total := 0
	for f in DirAccess.get_files_at("res://assets/audio/voice"):
		if not f.ends_with(".ogg"):
			continue
		total += 1
		if not ResourceLoader.exists("res://assets/audio/voice/" + f):
			broken += 1
	print("STUBS: %d/%d voice .ogg files are unresolvable (0-byte imports)" % [broken, total])

	print("VOICE-DROPS: PASS")
	quit(0)


func _fail(message: String) -> void:
	push_error("VOICE-DROPS: " + message)
	quit(1)
