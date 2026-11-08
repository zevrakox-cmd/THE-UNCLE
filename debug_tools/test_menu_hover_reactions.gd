@tool
extends SceneTree

func _init() -> void:
	var scene: PackedScene = load("res://scenes/ui/main_menu.tscn")
	var menu: Control = scene.instantiate()
	root.add_child(menu)

	# Wait for ready and diorama setup
	for i in range(30):
		await process_frame

	var actions: Array[String] = ["new_game", "settings", "quit"]
	for act in actions:
		menu._on_action_focused(act)
		# Slerp frames
		for i in range(25):
			await process_frame
		var vp := root.get_viewport()
		if vp != null:
			var img := vp.get_texture().get_image()
			var out_path: String = "res://evidence/baseline/menu_react_" + act + ".png"
			img.save_png(out_path)
			print("Saved: " + out_path)
		menu._on_action_unfocused(act)
		for i in range(10):
			await process_frame

	quit(0)
