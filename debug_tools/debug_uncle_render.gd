extends SceneTree

func _initialize() -> void:
	var house_scene: PackedScene = load("res://scenes/environment/house.tscn")
	var root_node = house_scene.instantiate()
	root.add_child(root_node)
	
	var sqd = root_node.find_child("StoryQuestDirector", true, false)
	
	await process_frame
	await process_frame
	
	var uncle = sqd.get("uncle_actor") as Node3D
	var player = root_node.find_child("Player", true, false) as CharacterBody3D
	var cam: Camera3D = player.get_node("Head/Camera3D")
	
	var f = FileAccess.open("G:/Games For Playstore/the-uncle/debug_tools/uncle_render_debug.txt", FileAccess.WRITE)
	f.store_line("=== CAMERA ===")
	f.store_line("cull_mask: %d" % cam.cull_mask)
	f.store_line("near: %f, far: %f" % [cam.near, cam.far])
	
	f.store_line("=== UNCLE ACTOR ===")
	f.store_line("uncle is null: %s" % str(uncle == null))
	if uncle:
		f.store_line("uncle name: %s, class: %s" % [uncle.name, uncle.get_class()])
		f.store_line("uncle visible: %s, in tree: %s" % [str(uncle.visible), str(uncle.is_inside_tree())])
		f.store_line("uncle global_pos: %s" % str(uncle.global_position))
		f.store_line("uncle scale: %s" % str(uncle.scale))
		
		for mi in uncle.find_children("*", "MeshInstance3D", true, false):
			var m := mi as MeshInstance3D
			f.store_line("--- MeshInstance3D: %s ---" % m.name)
			f.store_line("  visible: %s, in tree: %s" % [str(m.visible), str(m.is_visible_in_tree())])
			f.store_line("  layers: %d" % m.layers)
			f.store_line("  cast_shadow: %d" % m.cast_shadow)
			f.store_line("  global_pos: %s" % str(m.global_position))
			f.store_line("  mesh: %s" % str(m.mesh))
			f.store_line("  skin: %s" % str(m.skin))
			f.store_line("  skeleton: %s" % str(m.skeleton))
			f.store_line("  material_override: %s" % str(m.material_override))
			for s in range(m.get_surface_override_material_count()):
				f.store_line("  surface_%d: %s" % [s, str(m.get_surface_override_material(s))])
			if m.mesh:
				for s in range(m.mesh.get_surface_count()):
					f.store_line("  mesh_mat_%d: %s" % [s, str(m.mesh.surface_get_material(s))])
	f.close()
	quit(0)
