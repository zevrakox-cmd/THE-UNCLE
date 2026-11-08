extends SceneTree

func _initialize() -> void:
	var f = FileAccess.open("debug_tools/audio_diag.txt", FileAccess.WRITE)
	f.store_line("AudioServer bus_count: " + str(AudioServer.bus_count))
	for i in range(AudioServer.bus_count):
		f.store_line("Bus %d: %s, vol=%f, mute=%s" % [i, AudioServer.get_bus_name(i), AudioServer.get_bus_volume_db(i), str(AudioServer.is_bus_mute(i))])
		for e in range(AudioServer.get_bus_effect_count(i)):
			f.store_line("   FX %d: %s enabled=%s" % [e, AudioServer.get_bus_effect(i, e).get_class(), str(AudioServer.is_bus_effect_enabled(i, e))])
	var asp = AudioStreamPlayer.new()
	asp.bus = "Master"
	asp.stream = load("res://assets/audio/voice/aarav_dinner_line1.mp3")
	f.store_line("Stream: " + str(asp.stream) + " length=" + str(asp.stream.get_length() if asp.stream else 0))
	f.close()
	quit(0)
