extends SceneTree
## Exercises lazy IDs plus ResourceLoader and AudioManager language caches.
const Dialogue := preload("res://scripts/audio/packaged_dialogue.gd")
const I18N := preload("res://scripts/systems/i18n.gd")
var _failures: int = 0

func _initialize() -> void:
	_run.call_deferred()

func _check(condition: bool, explanation: String) -> void:
	if not condition:
		_failures += 1
		push_error(explanation)

func _run() -> void:
	await process_frame
	var preferences: Node = root.get_node_or_null("A11y")
	_check(preferences != null, "A11y unavailable")
	if preferences == null:
		quit(1)
		return
	var previous: Variant = preferences.get("voice_language")
	for selected: String in ["en", "ur", "en"]:
		preferences.set("voice_language", selected)
		await create_timer(0.4).timeout
		_check(Dialogue.language == selected, "Voice observer did not change language")
		for legacy_path: String in Dialogue.LEGACY:
			_check(ResourceLoader.exists(legacy_path), "Missing alias: " + legacy_path)
			var speech: AudioStream = load(legacy_path) as AudioStream
			_check(speech is AudioStreamOggVorbis, "Legacy voice is not packaged Vorbis: " + legacy_path)
			if speech != null:
				var expected: String = Dialogue.source_path(String(Dialogue.LEGACY[legacy_path]), selected)
				_check(String(speech.get_meta("packaged_dialogue_source", "")) == expected, "Stale cached language: " + legacy_path)
				_check(speech.get_length() > 0.2, "Empty voice: " + legacy_path)
	preferences.set("voice_language", previous)
	var previous_ui: Variant = preferences.get("ui_language")
	preferences.set("ui_language", "en")
	_check(I18N.t("Arham / Aarav / Chacha / Uncle Ravi") == "Noor / Noor / Chachu / Chachu Nadeem", "Legacy character presentation was not migrated")
	_check(I18N.t("res://assets/audio/voice/aarav_arrive_1.ogg") == "res://assets/audio/voice/aarav_arrive_1.ogg", "Migration modified an internal resource path")
	preferences.set("ui_language", "ur")
	_check(I18N.t("Noor") == "نور", "Canonical Urdu player name missing")
	_check("ندیم" in I18N.t("Ravi's Confession"), "Old Urdu uncle name survived canonical lookup")
	_check(I18N.t("راوی") == "راوی", "Narrator was incorrectly renamed")
	preferences.set("ui_language", previous_ui)
	print("PACKAGED_DIALOGUE: ", Dialogue.LEGACY.size(), " IDs; en/ur/en cache cycle; failures=", _failures)
	quit(0 if _failures == 0 else 1)
