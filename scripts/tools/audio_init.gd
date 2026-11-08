extends Node

## AudioInit — runs at game start. If the lullaby .wav doesn't exist,
## generates it procedurally so the game has the audio signature from day 1.
## Also generates a basic footstep sample and a stinger.

const LULLABY_PATH := "res://assets/audio/lullaby.wav"
const FOOTSTEP_PATH := "res://assets/audio/footstep.wav"
const STINGER_PATH := "res://assets/audio/stinger.wav"

func _ready() -> void:
	# Generate files in editor-time only - in the running game we just check existence
	pass

static func ensure_all() -> void:
	_ensure(LULLABY_PATH, _generate_lullaby)
	_ensure(FOOTSTEP_PATH, _generate_footstep)
	_ensure(STINGER_PATH, _generate_stinger)

static func _ensure(path: String, gen: Callable) -> void:
	if not ResourceLoader.exists(path):
		DirAccess.make_dir_recursive_absolute(path.get_base_dir())
		gen.call(path)
		print("[AudioInit] Generated " + path)

static func _generate_lullaby(path: String) -> void:
	_lullaby_gen_script().call("_generate", path)

static func _generate_footstep(path: String) -> void:
	# Short crunchy footstep: filtered noise burst
	var sr := 22050
	var n := int(sr * 0.18)
	var data := PackedByteArray()
	data.resize(n * 2)
	for i in range(n):
		var t := float(i) / sr
		var env := exp(-t * 25.0)  # sharp decay
		var s := (randf() * 2.0 - 1.0) * 0.4 * env
		# Lowpass-ish: average with previous sample
		if i > 0:
			s = (s + float(data[(i-1) * 2]) / 32768.0) * 0.5
		var v := int(clampf(s, -1.0, 1.0) * 32767.0)
		data[i * 2] = v & 0xFF
		data[i * 2 + 1] = (v >> 8) & 0xFF
	var a := AudioStreamWAV.new()
	a.format = AudioStreamWAV.FORMAT_16_BITS
	a.mix_rate = sr
	a.data = data
	ResourceSaver.save(a, path)

static func _generate_stinger(path: String) -> void:
	# Sharp dissonant stinger: low frequency + noise burst
	var sr := 22050
	var n := int(sr * 0.6)
	var data := PackedByteArray()
	data.resize(n * 2)
	for i in range(n):
		var t := float(i) / sr
		var env := exp(-t * 6.0)
		var s := sin(t * 80.0 * TAU) * 0.5 * env  # low rumble
		s += sin(t * 150.0 * TAU) * 0.3 * env     # dissonant
		s += (randf() * 2.0 - 1.0) * 0.4 * exp(-t * 18.0)  # noise burst
		var v := int(clampf(s, -1.0, 1.0) * 32767.0)
		data[i * 2] = v & 0xFF
		data[i * 2 + 1] = (v >> 8) & 0xFF
	var a := AudioStreamWAV.new()
	a.format = AudioStreamWAV.FORMAT_16_BITS
	a.mix_rate = sr
	a.data = data
	ResourceSaver.save(a, path)

static func _lullaby_gen_script() -> GDScript:
	return load("res://scripts/tools/lullaby_gen.gd")