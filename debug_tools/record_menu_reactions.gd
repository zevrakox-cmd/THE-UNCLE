extends SceneTree

var menu_scene: Control = null
var current_step := 0
var step_frames := 0

func _init() -> void:
	var scene: PackedScene = load("res://scenes/ui/main_menu.tscn")
	menu_scene = scene.instantiate()
	root.add_child(menu_scene)
	process_frame.connect(_on_frame)

func _on_frame() -> void:
	step_frames += 1

	match current_step:
		0:
			# Step 0: Idle base state (15 frames to settle initial breathing)
			if step_frames >= 20:
				_save_screenshot("menu_react_0_idle.png")
				print("[Proof] Saved menu_react_0_idle.png")
				# Now focus New Game
				menu_scene._on_action_focused("new_game")
				current_step = 1
				step_frames = 0
		1:
			# Step 1: New Game focused (turns to player)
			if step_frames >= 25:
				_save_screenshot("menu_react_1_newgame_focus.png")
				print("[Proof] Saved menu_react_1_newgame_focus.png")
				# Now focus Continue
				menu_scene._on_action_focused("continue")
				current_step = 2
				step_frames = 0
		2:
			# Step 2: Continue focused (looks down at wristwatch)
			if step_frames >= 25:
				_save_screenshot("menu_react_2_continue_focus.png")
				print("[Proof] Saved menu_react_2_continue_focus.png")
				# Now focus Settings
				menu_scene._on_action_focused("settings")
				current_step = 3
				step_frames = 0
		3:
			# Step 3: Settings focused (turns to radio)
			if step_frames >= 25:
				_save_screenshot("menu_react_3_settings_focus.png")
				print("[Proof] Saved menu_react_3_settings_focus.png")
				# Now focus Quit
				menu_scene._on_action_focused("quit")
				current_step = 4
				step_frames = 0
		4:
			# Step 4: Quit focused (freezes, stares straight at player)
			if step_frames >= 25:
				_save_screenshot("menu_react_4_quit_focus.png")
				print("[Proof] Saved menu_react_4_quit_focus.png")
				# Now test opening Settings panel
				menu_scene._open_settings()
				current_step = 5
				step_frames = 0
		5:
			# Step 5: Settings panel opened
			if step_frames >= 15:
				_save_screenshot("menu_react_5_settings_panel.png")
				print("[Proof] Saved menu_react_5_settings_panel.png")
				current_step = 6
				quit()

func _save_screenshot(filename: String) -> void:
	var vp: Viewport = root.get_viewport()
	if vp:
		var img := vp.get_texture().get_image()
		if img:
			var path := "res://evidence/baseline/" + filename
			img.save_png(path)
