@tool
extends SceneTree

func _init() -> void:
	var resolutions = [
		Vector2i(1280, 720),
		Vector2i(1600, 900),
		Vector2i(1920, 1080)
	]

	var settings_script: GDScript = load("res://scripts/ui/settings_menu.gd")

	for res in resolutions:
		var vp := SubViewport.new()
		vp.size = res
		vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
		root.add_child(vp)

		var menu = settings_script.new()
		vp.add_child(menu)
		menu.show_menu()

		for i in range(10): await process_frame

		var img := vp.get_texture().get_image()
		var out_path := "res://evidence/baseline/settings_%dx%d.png" % [res.x, res.y]
		img.save_png(out_path)
		print("Saved: ", out_path)

		# Also test Controls tab
		menu._on_tab_pressed(3) # Controls
		for i in range(10): await process_frame
		img = vp.get_texture().get_image()
		var out_controls := "res://evidence/baseline/settings_controls_%dx%d.png" % [res.x, res.y]
		img.save_png(out_controls)
		print("Saved: ", out_controls)

		# Also test Accessibility tab
		menu._on_tab_pressed(4) # Accessibility
		for i in range(10): await process_frame
		img = vp.get_texture().get_image()
		var out_a11y := "res://evidence/baseline/settings_a11y_%dx%d.png" % [res.x, res.y]
		img.save_png(out_a11y)
		print("Saved: ", out_a11y)

		menu.queue_free()
		vp.queue_free()

	print("All resolution tests completed successfully!")
	quit(0)
