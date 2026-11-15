extends SceneTree
## One-off size pass (M4): the synthesized AudioStreamWAV .tres files under assets/audio/ hold raw 16-bit PCM
## (about 55 MB of the APK). Re-encode each one in place as QOA (Godot's built-in compressed WAV, about 5x smaller,
## decoded cheaply at play time). Paths stay the same, so no code changes. Loop points and loop mode are kept.
##   godot --headless --path . -s res://tools/build/compress_synth_audio.gd

func _init() -> void:
	var before := 0
	var after := 0
	var n := 0
	for path in _find("res://assets/audio"):
		var s := load(path) as AudioStreamWAV
		if s == null or s.format == AudioStreamWAV.FORMAT_QOA:
			continue
		var tmp := "user://_qoa_tmp.wav"
		if s.save_to_wav(tmp) != OK:
			push_warning("skip " + path)
			continue
		var q := AudioStreamWAV.load_from_file(ProjectSettings.globalize_path(tmp), {"compress/mode": 2})
		if q == null:
			push_warning("encode failed " + path)
			continue
		q.loop_mode = s.loop_mode
		q.loop_begin = s.loop_begin
		q.loop_end = s.loop_end
		before += s.data.size()
		after += q.data.size()
		if ResourceSaver.save(q, path) != OK:
			push_warning("save failed " + path)
			continue
		n += 1
	print("[QOA] files=%d  %.1f MB -> %.1f MB" % [n, before / 1048576.0, after / 1048576.0])
	quit()


func _find(dir: String) -> Array[String]:
	var out: Array[String] = []
	for f in DirAccess.get_files_at(dir):
		if f.ends_with(".tres"):
			out.append(dir.path_join(f))
	for d in DirAccess.get_directories_at(dir):
		out.append_array(_find(dir.path_join(d)))
	return out
