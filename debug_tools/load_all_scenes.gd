extends SceneTree

func _initialize() -> void:
	var all_scenes: Array = []
	_scan("res://scenes/", all_scenes)
	print("Scanning %d scenes for instantiate/dependency errors..." % all_scenes.size())
	
	var fail_count: int = 0
	for path: String in all_scenes:
		var scene: Resource = ResourceLoader.load(path)
		if scene == null:
			print("FAIL LOAD: ", path)
			fail_count += 1
		elif scene is PackedScene:
			var inst = scene.instantiate()
			if inst == null:
				print("FAIL INSTANTIATE: ", path)
				fail_count += 1
			else:
				inst.free()

	print("=================================================")
	print("Total scenes tested: %d | Failures: %d" % [all_scenes.size(), fail_count])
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
			elif file_name.ends_with(".tscn"):
				out.append(full_path)
			file_name = dir.get_next()
