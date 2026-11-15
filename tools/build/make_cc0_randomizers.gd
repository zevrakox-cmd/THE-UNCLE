extends SceneTree
## Builds one AudioStreamRandomizer (.tres) per folder of assets/audio/real/cc0/ (random take, no repeats, small pitch
## spread). Run: Godot --headless --path . --script res://tools/build/make_cc0_randomizers.gd
const ROOT := "res://assets/audio/real/cc0/"

func _init() -> void:
	var d := DirAccess.open(ROOT)
	for cat in d.get_directories():
		var r := AudioStreamRandomizer.new()
		r.playback_mode = AudioStreamRandomizer.PLAYBACK_RANDOM_NO_REPEATS
		r.random_pitch = 1.06
		r.random_volume_offset_db = 1.5
		var files := DirAccess.get_files_at(ROOT + cat)
		var n := 0
		for f in files:
			if f.ends_with(".ogg"):
				var s := load(ROOT + cat + "/" + f) as AudioStream
				if s != null:
					r.add_stream(n, s, 1.0)
					n += 1
		if n > 0:
			ResourceSaver.save(r, ROOT + cat + ".tres")
			print("RAND ", cat, " ", n)
	quit()
