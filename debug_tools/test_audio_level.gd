extends SceneTree

func _initialize() -> void:
	var asp = AudioStreamPlayer.new()
	asp.bus = "Master"
	asp.stream = load("res://assets/audio/voice/aarav_dinner_line1.mp3")
	asp.volume_db = 0.0
	root.add_child(asp)
	asp.play()
	print("Audio length: ", asp.stream.get_length())
	var t = create_tween()
	t.tween_interval(asp.stream.get_length() + 0.5)
	t.tween_callback(func(): quit(0))
