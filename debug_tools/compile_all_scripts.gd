extends SceneTree

func _initialize() -> void:
	var all_scripts: Array = []
	_scan("res://scripts/", all_scripts)
	_scan("res://scenes/", all_scripts)
	_scan("res://mods/", all_scripts)
	print("Scanning %d scripts for compile/load errors..." % all_scripts.size())
	
	var fail_count: int = 0
	for path: String in all_scripts:
		var script: Resource = ResourceLoader.load(path)
		if script == null:
			print("FAIL: ", path)
			fail_count += 1
		else:
			# Verify script can instantiate
			if script is GDScript:
				var err = script.can_instantiate()
				if not err:
					print("CANNOT INSTANTIATE: ", path)
					fail_count += 1

	print("=================================================")
	print("Total scripts tested: %d | Failures: %d" % [all_scripts.size(), fail_count])
	print("=================================================")
	quit(fail_count)

func _scan(dir_path: String, out: Array) -> void:
	var dir := DirAccess.open(dir_path)
	if dir:
		dir.list_dir_begin()
		var file_name := dir.get_next()
		while file_name != "":
			if file_name.begins_with("."):
				file_name = dir.get_next()
				continue
			var full_path := dir_path.path_join(file_name)
			if dir.current_is_dir():
				_scan(full_path + "/", out)
			elif file_name.ends_with(".gd"):
				out.append(full_path)
			file_name = dir.get_next()
