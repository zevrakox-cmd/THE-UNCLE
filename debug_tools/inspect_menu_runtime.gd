extends SceneTree

func _init() -> void:
	var f := FileAccess.open("res://debug_tools/inspect_menu_out.txt", FileAccess.WRITE)
	f.store_line("=== START INSPECT ===")
	var ps := load("res://scenes/ui/main_menu.tscn") as PackedScene
	var menu := ps.instantiate() as Control
	root.add_child(menu)
	var uncle: Node3D = menu.get_node_or_null("DioramaContainer/DioramaViewport/Diorama/UncleRavi")
	f.store_line("Uncle node: " + str(uncle))
	if uncle:
		f.store_line("Uncle visible: " + str(uncle.visible))
		f.store_line("Uncle position: " + str(uncle.position) + " global: " + str(uncle.global_position))
		f.store_line("Uncle scale: " + str(uncle.scale))
		f.store_line("Uncle rot: " + str(uncle.rotation_degrees))
		for c in uncle.get_children():
			f.store_line("  Child: " + c.name + " (" + c.get_class() + ")")
			if c is MeshInstance3D:
				f.store_line("    Mesh: " + str(c.mesh) + " mat: " + str(c.material_override))
				if c.material_override is StandardMaterial3D:
					var sm: StandardMaterial3D = c.material_override
					f.store_line("    albedo_col: " + str(sm.albedo_color) + " tex: " + str(sm.albedo_texture))
			for gc in c.get_children():
				f.store_line("    GC: " + gc.name + " (" + gc.get_class() + ")")
				if gc is MeshInstance3D:
					f.store_line("      Mesh: " + str(gc.mesh) + " mat: " + str(gc.material_override))
					if gc.material_override is StandardMaterial3D:
						var sm: StandardMaterial3D = gc.material_override
						f.store_line("      albedo_col: " + str(sm.albedo_color) + " tex: " + str(sm.albedo_texture))
	var cam: Camera3D = menu.get_node_or_null("DioramaContainer/DioramaViewport/Diorama/MenuCamera")
	if cam:
		f.store_line("Camera pos: " + str(cam.position) + " rot: " + str(cam.rotation_degrees) + " fov: " + str(cam.fov))
		if uncle:
			f.store_line("Uncle in frustum: " + str(cam.is_position_in_frustum(uncle.global_position)))
			f.store_line("Uncle unproject: " + str(cam.unproject_position(uncle.global_position)))
	var lights := menu.get_node_or_null("DioramaContainer/DioramaViewport/Diorama").find_children("*", "Light3D")
	for l in lights:
		if l is Light3D:
			f.store_line("Light: " + l.name + " energy: " + str(l.light_energy) + " col: " + str(l.light_color) + " pos: " + str(l.global_position))
	f.store_line("=== END INSPECT ===")
	f.close()
	menu.queue_free()
	quit()
