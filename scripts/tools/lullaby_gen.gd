@tool
extends EditorScript

## Procedural lullaby generator. Builds a small AudioStreamWAV that the
## Audio autoload can use as the humming lullaby - so the game has audio
## from day 1 even before we ship real sound files.
## Run this from the editor (File > Run) to regenerate res://assets/audio/lullaby.wav
## (kept as a tool script, but also called at runtime as a fallback)

## Editor entry-point: regenerates the bundled lullaby.wav under res://assets/audio/.
func _run() -> void:
	_generate("res://assets/audio/lullaby.wav")

## Procedurally generates a 24-second A-minor lullaby loop and writes it to `path`.
static func _generate(path: String) -> void:
	var sample_rate := 22050
	var duration := 24.0  # 24 seconds - looped
	var sample_count := int(sample_rate * duration)

	var audio := AudioStreamWAV.new()
	audio.format = AudioStreamWAV.FORMAT_16_BITS
	audio.mix_rate = sample_rate
	audio.stereo = false
	audio.loop_mode = AudioStreamWAV.LOOP_FORWARD
	audio.loop_begin = 0
	audio.loop_end = sample_count

	var data := PackedByteArray()
	data.resize(sample_count * 2)

	# Lullaby: A simple minor-key melody, hummed-style (no attack, no decay)
	# Notes: A, C, E, D (a minor chord arpeggio)
	var notes := [
		[220.0, 0.0, 1.5],   # A3
		[261.63, 1.5, 1.5],  # C4
		[329.63, 3.0, 1.5],  # E4
		[293.66, 4.5, 1.5],  # D4
		[261.63, 6.0, 1.0],  # C4
		[220.0, 7.0, 2.0],   # A3 (long)
		[196.0, 9.0, 1.5],   # G3
		[220.0, 10.5, 1.5],  # A3
		[261.63, 12.0, 1.5], # C4
		[329.63, 13.5, 1.5], # E4
		[293.66, 15.0, 1.5], # D4
		[220.0, 16.5, 3.0],  # A3 (long)
		[0.0, 19.5, 4.5],    # silence
	]

	for i in range(sample_count):
		var t := float(i) / sample_rate
		var s: float = 0.0
		for n in notes:
			var freq: float = n[0]
			var start: float = n[1]
			var length: float = n[2]
			if t >= start and t < start + length and freq > 0.0:
				# Soft sine with a touch of harmonic for "voice" feel
				var phase := (t - start) * freq * TAU
				# Envelope: soft attack, gentle decay
				var env := 1.0
				var local := t - start
				if local < 0.15:
					env = local / 0.15
				elif local > length - 0.4:
					env = max(0.0, (length - local) / 0.4)
				s += sin(phase) * 0.4 * env
				s += sin(phase * 2.0) * 0.08 * env  # 2nd harmonic
		# Reverb-ish: light delay tail
		var delayed_i := i - int(sample_rate * 0.18)
		if delayed_i > 0 and delayed_i * 2 < data.size():
			s += float(data[delayed_i * 2]) / 32768.0 * 0.15
		# Clamp
		s = clampf(s, -0.85, 0.85)
		# Convert to int16
		var v: int = int(s * 32767.0)
		data[i * 2] = v & 0xFF
		data[i * 2 + 1] = (v >> 8) & 0xFF

	audio.data = data

	# Save
	var dir_path := path.get_base_dir()
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(dir_path))
	var f := FileAccess.open(path, FileAccess.WRITE)
	if f:
		# Need to save the AudioStreamWAV as a .sample resource
		ResourceSaver.save(audio, path)
		print("Saved lullaby to " + path)
		f.close()