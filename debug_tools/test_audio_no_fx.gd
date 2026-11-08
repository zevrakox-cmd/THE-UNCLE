extends SceneTree

func _initialize() -> void:
	for e in range(AudioServer.get_bus_effect_count(0)):
		AudioServer.set_bus_effect_enabled(0, e, false)
	var asp = AudioStreamPlayer.new()
	asp.bus = "Master"
	asp.stream = load("res://assets/audio/voice/aarav_dinner_line1.mp3")
	asp.volume_db = 0.0
	root.add_child(asp)
	asp.play()
	var t = create_tween()
	t.tween_interval(asp.stream.get_length() + 0.5)
	t.tween_callback(func(): quit(0))
