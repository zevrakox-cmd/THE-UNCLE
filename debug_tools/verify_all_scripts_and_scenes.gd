extends Node

func _ready() -> void:
	print("========================================")
	print("VERIFYING ALL SCRIPTS AND SCENES IN RUNTIME")
	print("========================================")
	var failed_scripts: Array[String] = []
	var failed_scenes: Array[String] = []
	
	# Scan all scripts
	var dir := DirAccess.open("res://")
	var scripts := _get_all_files("res://scripts", ".gd")
	for s_path in scripts:
		var res = load(s_path)
		if res == null:
			failed_scripts.append(s_path)
			printerr("FAILED SCRIPT: ", s_path)
	
	# Scan all scenes
	var scenes := _get_all_files("res://scenes", ".tscn")
	for sc_path in scenes:
		var sc = load(sc_path)
		if sc == null:
			failed_scenes.append(sc_path)
			printerr("FAILED SCENE: ", sc_path)
		elif sc is PackedScene:
			# Try instantiating
			var inst = (sc as PackedScene).instantiate()
			if inst == null:
				failed_scenes.append(sc_path + " (instantiate)")
				printerr("FAILED INSTANTIATE: ", sc_path)
			else:
				inst.queue_free()
	
	print("Total scripts tested: ", scripts.size(), " | Failed: ", failed_scripts.size())
	print("Total scenes tested: ", scenes.size(), " | Failed: ", failed_scenes.size())
	if failed_scripts.size() == 0 and failed_scenes.size() == 0:
		print("ALL SCRIPTS AND SCENES LOAD AND INSTANTIATE CLEANLY!")
	else:
		printerr("Failures detected! Check stderr.")
	print("========================================")
	get_tree().quit(0 if (failed_scripts.size() == 0 and failed_scenes.size() == 0) else 1)

func _get_all_files(path: String, ext: String) -> Array[String]:
	var results: Array[String] = []
	var dir := DirAccess.open(path)
	if dir:
		dir.list_dir_begin()
		var file_name = dir.get_next()
		while file_name != "":
			if dir.current_is_dir() and not file_name.begins_with("."):
				results.append_array(_get_all_files(path.path_join(file_name), ext))
			elif file_name.ends_with(ext):
				results.append(path.path_join(file_name))
			file_name = dir.get_next()
	return results
