extends RefCounted
## One place to tune every level: data/audio_mix.json (dB).
## Code asks AudioMix.db("doors.thud", -9.0); the default is used when the key is missing.
## Also owns runtime mix policy: gentle scares (accessibility), sidechain ducking settings, and mobile profile detection.

const PATH := "res://data/audio_mix.json"
static var _data: Dictionary = {}
static var _loaded := false
static var _gentle_scares := false


static func _ensure_loaded() -> void:
	if _loaded:
		return
	_loaded = true
	if FileAccess.file_exists(PATH):
		var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(PATH))
		if parsed is Dictionary:
			_data = parsed
	if Engine.has_meta("gentle_scares"):
		_gentle_scares = bool(Engine.get_meta("gentle_scares", false))
	else:
		_gentle_scares = flag("accessibility.gentle_scares", false)


static func reload() -> void:
	_loaded = false
	_data.clear()
	_ensure_loaded()


static func _lookup(key: String) -> Variant:
	_ensure_loaded()
	var node: Variant = _data
	for part: String in key.split("."):
		if node is Dictionary and (node as Dictionary).has(part):
			node = (node as Dictionary)[part]
		else:
			return null
	return node


static func db(key: String, fallback: float) -> float:
	var val: Variant = _lookup(key)
	return float(val) if (val is float or val is int) else fallback


static func flag(key: String, fallback: bool) -> bool:
	var val: Variant = _lookup(key)
	return bool(val) if (val is bool) else fallback


## Accessibility: "no sudden loud sounds" toggle.
## Caps scare stingers at -6 dB and swaps loud scare hits for their _soft.ogg variants.
static func set_gentle_scares(on: bool) -> void:
	_ensure_loaded()
	_gentle_scares = on
	Engine.set_meta("gentle_scares", on)


static func is_gentle_scares() -> bool:
	_ensure_loaded()
	if Engine.has_meta("gentle_scares"):
		_gentle_scares = bool(Engine.get_meta("gentle_scares", false))
	return _gentle_scares


## Enforce both pacing research item 18 (stinger <= +6 dB over ambient floor) and gentle scares (-6 dB cap).
static func cap_stinger_db(requested_db: float, ambient_floor_db: float = -24.0) -> float:
	var max_above: float = db("sting.max_above_ambient_db", 6.0)
	var capped: float = minf(requested_db, ambient_floor_db + max_above)
	if is_gentle_scares():
		var gentle_cap: float = db("accessibility.gentle_stinger_cap_db", -6.0)
		capped = minf(capped, gentle_cap)
	return capped


## Returns the soft variant path (<stem>_soft.ogg) when gentle_scares is enabled and the variant exists.
static func resolve_scare_stream_path(path: String) -> String:
	if not is_gentle_scares() or path.is_empty():
		return path
	var base: String = path.get_basename()
	var ext: String = path.get_extension()
	var soft_path: String = "%s_soft.%s" % [base, ext]
	if ResourceLoader.exists(soft_path):
		return soft_path
	var file_soft: String = "res://assets/audio/real/scares/%s_soft.ogg" % path.get_file().get_basename()
	if ResourceLoader.exists(file_soft):
		return file_soft
	return path


static func is_mobile_profile() -> bool:
	if bool(Engine.get_meta("force_mobile_mix", false)):
		return true
	return OS.has_feature("mobile") or OS.has_feature("android") or OS.has_feature("ios")


static func sidechain_duck_enabled() -> bool:
	return flag("ducking.enabled", true)


static func sidechain_duck_db() -> float:
	return db("ducking.db", -7.0)


static func sidechain_attack_s() -> float:
	return maxf(0.02, db("ducking.attack_s", 0.15))


static func sidechain_release_s() -> float:
	return maxf(0.05, db("ducking.release_s", 0.60))
