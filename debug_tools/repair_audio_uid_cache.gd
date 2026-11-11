extends SceneTree
## Native re-save of the SAME resource/UID; verifies every stored bus/effect property.
const PATH := "res://default_bus_layout.tres"
const UID := "uid://bhfkshffh5qdv"

func properties(resource: Resource) -> Dictionary:
	var data := {"class":resource.get_class()}
	for property: Dictionary in resource.get_property_list():
		var key := String(property.name)
		if (int(property.usage)&PROPERTY_USAGE_STORAGE) == 0 or key in ["resource_path","resource_scene_unique_id","resource_local_to_scene","script"]: continue
		var value: Variant = resource.get(key)
		data[key] = properties(value) if value is Resource else value
	return data

func _initialize() -> void:
	var before_text := FileAccess.get_file_as_string(PATH)
	FileAccess.open("res://evidence/codex_2026_11_11/audio_uid_before.tres",FileAccess.WRITE).store_string(before_text)
	var layout := load(PATH) as AudioBusLayout
	var before := properties(layout)
	var error := ResourceSaver.save(layout,PATH)
	# Runtime ResourceSaver can preserve the cached ID yet omit it on disk.
	# Persist it explicitly and inspect the header, never trust cache alone.
	if error == OK:
		error = ResourceSaver.set_uid(PATH,ResourceUID.text_to_id(UID))
	var after := ResourceLoader.load(PATH,"AudioBusLayout",ResourceLoader.CACHE_MODE_IGNORE) as AudioBusLayout
	var same := JSON.stringify(before) == JSON.stringify(properties(after))
	var uid_same := ResourceLoader.get_resource_uid(PATH) == ResourceUID.text_to_id(UID)
	var setting_same := String(ProjectSettings.get_setting("audio/buses/default_bus_layout")) == UID
	var header_same := FileAccess.get_file_as_string(PATH).get_slice("\n",0).contains('uid="'+UID+'"')
	print("[AUDIO-UID-REPAIR] save=",error," all_stored_properties_preserved=",same," uid_preserved=",uid_same," header_preserved=",header_same," project_setting_preserved=",setting_same)
	quit(0 if error == OK and same and uid_same and header_same and setting_same else 1)
