@tool
extends SceneTree

func _init() -> void:
	var f = FileAccess.open("res://godot_verify_result.txt", FileAccess.WRITE)
	f.store_line("=== VERIFYING IMPORTED GLB ASSETS IN GODOT 4.7 ===")
	var paths = [
		"res://assets/models/doors/door_wood_01.glb",
		"res://assets/animations/door_open_01.glb",
		"res://assets/animations/door_close_01.glb",
		"res://assets/models/enemy/guest_uncle.glb",
		"res://assets/animations/guest_idle.glb",
		"res://assets/animations/guest_walk.glb",
		"res://assets/animations/guest_chase.glb",
		"res://assets/animations/guest_grab.glb",
		"res://assets/models/furniture/couch_01.glb",
		"res://assets/models/furniture/bed_01.glb",
		"res://assets/models/furniture/bookshelf_01.glb"
	]
	
	for p in paths:
		if not ResourceLoader.exists(p):
			f.store_line("FAIL: Does not exist: " + p)
			continue
		var scn: PackedScene = load(p) as PackedScene
		if not scn:
			f.store_line("FAIL: Could not load PackedScene: " + p)
			continue
		var inst = scn.instantiate()
		var anim_names: Array[String] = []
		_find_anim_player(inst, anim_names)
		f.store_line("OK: " + p)
		f.store_line("    Root: " + inst.name + " (" + inst.get_class() + ")")
		if not anim_names.is_empty():
			f.store_line("    Animations (" + str(anim_names.size()) + "): " + str(anim_names))
		inst.free()

	f.store_line("=== VERIFICATION COMPLETE ===")
	f.close()
	quit(0)

func _find_anim_player(n: Node, anim_names: Array[String]) -> void:
	if n is AnimationPlayer:
		var ap = n as AnimationPlayer
		for lib_name in ap.get_animation_library_list():
			var lib = ap.get_animation_library(lib_name)
			for a in lib.get_animation_list():
				var full_name = a if lib_name == "" else lib_name + "/" + a
				anim_names.append(full_name)
	for c in n.get_children():
		_find_anim_player(c, anim_names)
