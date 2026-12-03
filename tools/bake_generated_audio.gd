extends SceneTree

## Headless bake for procedurally generated audio (P2-11).
##
## Runtime code never writes to res:// (read-only on Android). Every generated
## sound is either a committed file already, or is produced here.
##
## Run (headless, no window; redirect output and grep it):
##   godot --headless --path <project> --script res://tools/bake_generated_audio.gd
##
## Behaviour:
##   - Only paths that do not exist yet are generated. Committed files are never rewritten.
##   - Newly baked files go to res://assets/audio/generated/ (see the path constants in audio_manager.gd).
##   - Exit code 0 when every STINGER_REGISTRY and MUSIC_REGISTRY entry resolves to a loadable
##     AudioStream, 1 otherwise. Missing entries are listed as [BakeAudio] MISSING lines.

const AudioManagerScript := preload("res://scripts/systems/audio_manager.gd")


func _initialize() -> void:
	# Enables the generator path inside audio_manager.gd (it is off at runtime).
	AudioManagerScript.bake_mode = true
	var mgr: Node = AudioManagerScript.new()
	mgr._ensure_audio_files()

	var missing: Array[String] = []
	var checked := 0
	for registry: Dictionary in [AudioManagerScript.STINGER_REGISTRY, AudioManagerScript.MUSIC_REGISTRY]:
		for id in registry:
			var path: String = String(registry[id])
			checked += 1
			var stream = load(path) if ResourceLoader.exists(path) else null
			if stream == null or not (stream is AudioStream):
				missing.append("%s -> %s" % [id, path])

	# Latency check: Bluetooth on must add at least the 150 ms allowance on top of the engine value.
	mgr.set_bluetooth_audio(true)
	if mgr.get_audio_latency_sec() < AudioManagerScript.BLUETOOTH_EXTRA_LATENCY_SEC:
		missing.append("latency: bluetooth allowance not applied")

	mgr.free()
	if missing.is_empty():
		print("[BakeAudio] OK: %d registered streams resolve." % checked)
		quit(0)
	else:
		for line in missing:
			print("[BakeAudio] MISSING ", line)
		print("[BakeAudio] FAIL: %d missing." % missing.size())
		quit(1)
