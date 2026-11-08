extends SceneTree

var menu_scene: Control = null
var current_step := 0
var step_frames := 0

# 60 FPS target
# Step timings:
# 0: Idle base breathing & sway (120 frames = 2.0s)
# 1: Hover New Game (120 frames = 2.0s)
# 2: Hover Continue (120 frames = 2.0s)
# 3: Hover Settings (120 frames = 2.0s)
# 4: Hover Credits (120 frames = 2.0s)
# 5: Hover Quit (120 frames = 2.0s)
# 6: Unfocus / Return to Idle (90 frames = 1.5s)
# 7: Open Settings - Graphics tab (70 frames = 1.16s)
# 8: Settings - Audio tab (60 frames = 1.0s)
# 9: Settings - Controls tab (60 frames = 1.0s)
# 10: Settings - Accessibility tab (60 frames = 1.0s)
# 11: Close Settings (60 frames = 1.0s)
# 12: Click New Game -> Open Setup (60 frames = 1.0s)
# 13: Confirm Enter House -> Door creak & transition (90 frames = 1.5s)
# Total frames: ~1040 frames (~17.3 seconds of continuous real-time video)

func _init() -> void:
	var scene: PackedScene = load("res://scenes/ui/main_menu.tscn")
	menu_scene = scene.instantiate()
	root.add_child(menu_scene)
	process_frame.connect(_on_frame)


func _on_frame() -> void:
	step_frames += 1

	match current_step:
		0:
			# Step 0: Idle base state
			if step_frames >= 120:
				print("[Record] Transitioning to: New Game Hover")
				menu_scene._on_action_focused("new_game")
				current_step = 1
				step_frames = 0
		1:
			# Step 1: New Game focused (warm welcoming posture + arm open)
			if step_frames >= 120:
				print("[Record] Transitioning to: Continue Hover")
				menu_scene._on_action_unfocused("new_game")
				menu_scene._on_action_focused("continue")
				current_step = 2
				step_frames = 0
		2:
			# Step 2: Continue focused (watch check gesture + head tilt)
			if step_frames >= 120:
				print("[Record] Transitioning to: Settings Hover")
				menu_scene._on_action_unfocused("continue")
				menu_scene._on_action_focused("settings")
				current_step = 3
				step_frames = 0
		3:
			# Step 3: Settings focused (turns full torso toward radio, reaches arm)
			if step_frames >= 120:
				print("[Record] Transitioning to: Credits Hover")
				menu_scene._on_action_unfocused("settings")
				menu_scene._on_action_focused("credits")
				current_step = 4
				step_frames = 0
		4:
			# Step 4: Credits focused (angles toward family portrait)
			if step_frames >= 120:
				print("[Record] Transitioning to: Quit Hover")
				menu_scene._on_action_unfocused("credits")
				menu_scene._on_action_focused("quit")
				current_step = 5
				step_frames = 0
		5:
			# Step 5: Quit focused (freezes all breathing, dead-still stare)
			if step_frames >= 120:
				print("[Record] Transitioning to: Unfocus / Return to Idle")
				menu_scene._on_action_unfocused("quit")
				current_step = 6
				step_frames = 0
		6:
			# Step 6: Idle return
			if step_frames >= 90:
				print("[Record] Opening Settings Menu")
				menu_scene._open_settings()
				current_step = 7
				step_frames = 0
		7:
			# Step 7: Settings Graphics Tab
			if step_frames >= 70:
				print("[Record] Settings: Audio Tab")
				if menu_scene._settings_panel != null and menu_scene._settings_panel.has_method("_on_tab_pressed"):
					menu_scene._settings_panel._on_tab_pressed(1) # Audio
				current_step = 8
				step_frames = 0
		8:
			# Step 8: Settings Audio Tab
			if step_frames >= 60:
				print("[Record] Settings: Controls Tab")
				if menu_scene._settings_panel != null and menu_scene._settings_panel.has_method("_on_tab_pressed"):
					menu_scene._settings_panel._on_tab_pressed(3) # Controls
				current_step = 9
				step_frames = 0
		9:
			# Step 9: Settings Controls Tab
			if step_frames >= 60:
				print("[Record] Settings: Accessibility Tab")
				if menu_scene._settings_panel != null and menu_scene._settings_panel.has_method("_on_tab_pressed"):
					menu_scene._settings_panel._on_tab_pressed(4) # Accessibility
				current_step = 10
				step_frames = 0
		10:
			# Step 10: Settings Accessibility Tab
			if step_frames >= 60:
				print("[Record] Closing Settings Menu")
				if menu_scene._settings_panel != null and menu_scene._settings_panel.has_method("close_menu"):
					menu_scene._settings_panel.close_menu()
				current_step = 11
				step_frames = 0
		11:
			# Step 11: Return to Menu, Click New Game
			if step_frames >= 45:
				print("[Record] Clicking New Game -> Open Setup")
				menu_scene._open_setup()
				current_step = 12
				step_frames = 0
		12:
			# Step 12: House Rules / Difficulty Dialog
			if step_frames >= 50:
				print("[Record] Confirming Enter House")
				menu_scene._confirm_new_game()
				current_step = 13
				step_frames = 0
		13:
			# Step 13: Door opens + transition beat
			if step_frames >= 90:
				print("[Record] Recording complete! Quitting.")
				quit(0)
