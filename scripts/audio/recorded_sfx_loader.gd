extends ResourceFormatLoader
## Whitelisted compatibility redirect: existing .tres loads (including protected cinematics)
## receive recorded streams. Everything outside this explicit list uses Godot's normal loader.
const Recordings := preload("res://scripts/audio/recorded_sfx.gd")
const Dialogue := preload("res://scripts/audio/packaged_dialogue.gd")
static var _language_observer_requested: bool = false
var _export_paths: Dictionary = {}


func _init() -> void:
	# Export converts .tres to binary resources before loader selection. Remember
	# those read-only remaps as well as the authored paths, including on Android.
	for legacy_path: String in Recordings.LEGACY:
		_index_export_remap(legacy_path, legacy_path + ".remap")
	for legacy_path: String in Dialogue.LEGACY:
		_index_export_remap(legacy_path, legacy_path + ".remap")
	if not _language_observer_requested:
		var tree: SceneTree = Engine.get_main_loop() as SceneTree
		if tree != null:
			_language_observer_requested = true
			var observer: Node = (preload("res://scripts/audio/voice_language_cache.gd") as GDScript).new()
			tree.root.add_child.call_deferred(observer)
	var project_remaps: PackedStringArray = ProjectSettings.get_setting("path_remap/remapped_paths", PackedStringArray())
	for remap_index: int in range(0, project_remaps.size() - 1, 2):
		_remember_export_path(project_remaps[remap_index], project_remaps[remap_index + 1])


func _index_export_remap(legacy_path: String, remap_file: String) -> void:
	if not FileAccess.file_exists(remap_file):
		return
	var remap: ConfigFile = ConfigFile.new()
	if remap.load(remap_file) == OK:
		_remember_export_path(legacy_path, String(remap.get_value("remap", "path", "")))


func _remember_export_path(legacy_path: String, exported_path: String) -> void:
	if (Recordings.LEGACY.has(legacy_path) or Dialogue.LEGACY.has(legacy_path)) and not exported_path.is_empty():
		_export_paths[exported_path] = legacy_path


func _legacy_path(path: String) -> String:
	return path if Recordings.LEGACY.has(path) or Dialogue.LEGACY.has(path) else String(_export_paths.get(path, ""))


func _get_recognized_extensions() -> PackedStringArray:
	return PackedStringArray(["tres", "res", "ogg", "mp3"])


func _recognize_path(path: String, _resource_type: StringName) -> bool:
	return not _legacy_path(path).is_empty()


func _handles_type(resource_type: StringName) -> bool:
	return resource_type == &"" or resource_type == &"Resource" or String(resource_type).begins_with("AudioStream")


func _get_resource_type(path: String) -> String:
	return "AudioStreamOggVorbis" if not _legacy_path(path).is_empty() else ""


func _exists(path: String) -> bool:
	var legacy: String = _legacy_path(path)
	if Dialogue.LEGACY.has(legacy):
		return ResourceLoader.exists(Dialogue.source_path(String(Dialogue.LEGACY[legacy])))
	var cue_id: String = String(Recordings.LEGACY.get(_legacy_path(path), ""))
	return Recordings.PATHS.has(cue_id) and ResourceLoader.exists(String(Recordings.PATHS[cue_id]))


func _get_dependencies(path: String, add_types: bool) -> PackedStringArray:
	var legacy: String = _legacy_path(path)
	if Dialogue.LEGACY.has(legacy):
		var spoken_id: String = String(Dialogue.LEGACY[legacy])
		var suffix: String = "::AudioStreamOggVorbis" if add_types else ""
		return PackedStringArray([Dialogue.source_path(spoken_id, "en") + suffix, Dialogue.source_path(spoken_id, "ur") + suffix])
	var cue_id: String = String(Recordings.LEGACY.get(_legacy_path(path), ""))
	if not Recordings.PATHS.has(cue_id):
		return PackedStringArray()
	var source_path: String = String(Recordings.PATHS[cue_id])
	return PackedStringArray([source_path + ("::AudioStreamOggVorbis" if add_types else "")])


func _load(path: String, original_path: String, _use_sub_threads: bool, _cache_mode: int) -> Variant:
	var legacy_path: String = _legacy_path(original_path)
	if legacy_path.is_empty():
		legacy_path = _legacy_path(path)
	if legacy_path.is_empty():
		return ERR_FILE_UNRECOGNIZED
	if Dialogue.LEGACY.has(legacy_path):
		var speech: AudioStream = Dialogue.stream(legacy_path)
		return speech if speech != null else ERR_FILE_CANT_READ
	var recording: AudioStream = Recordings.stream(legacy_path)
	return recording if recording != null else ERR_FILE_CANT_READ
