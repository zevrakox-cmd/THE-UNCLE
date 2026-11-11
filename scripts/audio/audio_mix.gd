extends RefCounted
## One place to tune every level: data/audio_mix.json (dB). Code asks AudioMix.db("doors.thud", -9.0); the default is
## used when the key is missing, so the file can stay small. Edit the JSON, restart the scene, listen.
##   const AudioMix := preload("res://scripts/audio/audio_mix.gd")
##   p.volume_db = AudioMix.db("footsteps.walk", -12.0)

const PATH := "res://data/audio_mix.json"
static var _data: Dictionary = {}
static var _loaded := false


static func db(key: String, fallback: float) -> float:
	if not _loaded:
		_loaded = true
		if FileAccess.file_exists(PATH):
			var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(PATH))
			if parsed is Dictionary:
				_data = parsed
	var node: Variant = _data
	for part in key.split("."):
		if node is Dictionary and (node as Dictionary).has(part):
			node = (node as Dictionary)[part]
		else:
			return fallback
	return float(node) if (node is float or node is int) else fallback
