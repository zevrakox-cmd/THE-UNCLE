extends RefCounted
## Preferences the A11y autoload does not declare yet. A11y.save_settings() rewrites settings.cfg from scratch (unknown
## keys are dropped), so these persist in their own file. Once A11y declares a property with the same name, that
## property is read and written instead and this file is ignored for it.

const PATH := "user://settings_extra.cfg"
const DEFAULTS := {"touch_left_handed": false, "film_grain_enabled": true, "head_bob_enabled": true}

static var _cache: Dictionary = {}
static var _loaded := false


static func _a11y() -> Node:
	var loop := Engine.get_main_loop() as SceneTree
	return loop.root.get_node_or_null("A11y") if loop != null else null


static func _load() -> void:
	if _loaded:
		return
	_loaded = true
	_cache = DEFAULTS.duplicate()
	var cf := ConfigFile.new()
	if cf.load(PATH) == OK:
		for key: String in DEFAULTS:
			_cache[key] = cf.get_value("prefs", key, DEFAULTS[key])


static func get_pref(key: String) -> Variant:
	var a := _a11y()
	if a != null and key in a:
		return a.get(key)
	_load()
	return _cache.get(key, DEFAULTS.get(key))


static func get_bool(key: String) -> bool:
	return bool(get_pref(key))


static func set_pref(key: String, value: Variant) -> void:
	var a := _a11y()
	if a != null and key in a:
		a.set(key, value)
	else:
		_load()
		_cache[key] = value
		var cf := ConfigFile.new()
		for k: String in _cache:
			cf.set_value("prefs", k, _cache[k])
		cf.save(PATH)
	# The debounced A11y save emits settings_changed, which the touch controls listen to.
	if a != null and a.has_method("mark_dirty"):
		a.mark_dirty()


static func reset() -> void:
	for key: String in DEFAULTS:
		set_pref(key, DEFAULTS[key])


## Film grain on every PSX post-effect layer in the tree (their authored strength is remembered and restored).
static func apply_grain(tree: SceneTree) -> void:
	if tree == null:
		return
	var on := get_bool("film_grain_enabled")
	for n in tree.root.find_children("*", "CanvasLayer", true, false):
		if n.has_method("set_dread_level") and "grain_strength" in n:
			if not n.has_meta("grain_orig"):
				n.set_meta("grain_orig", float(n.get("grain_strength")))
			n.set("grain_strength", float(n.get_meta("grain_orig")) if on else 0.0)
