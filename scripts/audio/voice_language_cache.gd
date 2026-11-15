extends Node
## Keep lazy legacy voice caches aligned with the player's voice-language setting.
const I18N := preload("res://scripts/systems/i18n.gd")
const Dialogue := preload("res://scripts/audio/packaged_dialogue.gd")
var _previous: String = ""
var _check_left: float = 0.0

func _ready() -> void:
	name = "VoiceLanguageCache"
	process_mode = Node.PROCESS_MODE_ALWAYS
	_sync()

func _process(delta: float) -> void:
	_check_left -= delta
	if _check_left <= 0.0:
		_check_left = 0.25
		_sync()

func _sync() -> void:
	var selected: String = I18N.voice_lang()
	if selected == _previous:
		return
	_previous = selected
	Dialogue.set_language(selected)
	# AudioManager and ResourceLoader both cache the older voice-id resources.
	# Replace only resources already loaded; leave the rest lazy on mobile.
	for legacy_path: String in Dialogue.LEGACY:
		if ResourceLoader.has_cached(legacy_path):
			ResourceLoader.load(legacy_path, "", ResourceLoader.CACHE_MODE_REPLACE)
	var manager: Node = get_tree().root.get_node_or_null("Audio")
	if manager != null:
		var cached: Variant = manager.get("_voice_loaded")
		if cached is Dictionary:
			(cached as Dictionary).clear()
		var vocal_cache: Variant = manager.get("_vocal_loaded")
		if vocal_cache is Dictionary:
			(vocal_cache as Dictionary).clear()
