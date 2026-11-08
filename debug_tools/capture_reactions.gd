extends Node

var menu_scene: Control = null
var current_step := 0
var step_frames := 0

func _ready() -> void:
	print("--- BEGIN MENU REACTION CAPTURE HARNESS ---")
	var scene: PackedScene = load("res://scenes/ui/main_menu.tscn")
	menu_scene = scene.instantiate()
	add_child(menu_scene)

func _process(_delta: float) -> void:
	step_frames += 1

	match current_step:
		0:
			# Base idle
			if step_frames >= 25:
				_save_frame("menu_react_0_idle.png")
				print("[Proof] Captured menu_react_0_idle.png")
				menu_scene._on_action_focused("new_game")
				current_step = 1
				step_frames = 0
		1:
			# New game focused (facing camera)
			if step_frames >= 25:
				_save_frame("menu_react_1_newgame_focus.png")
				print("[Proof] Captured menu_react_1_newgame_focus.png")
				menu_scene._on_action_focused("continue")
				current_step = 2
				step_frames = 0
		2:
			# Continue focused (looking down at wrist)
			if step_frames >= 25:
				_save_frame("menu_react_2_continue_focus.png")
				print("[Proof] Captured menu_react_2_continue_focus.png")
				menu_scene._on_action_focused("settings")
				current_step = 3
				step_frames = 0
		3:
			# Settings focused (looking at radio)
			if step_frames >= 25:
				_save_frame("menu_react_3_settings_focus.png")
				print("[Proof] Captured menu_react_3_settings_focus.png")
				menu_scene._on_action_focused("credits")
				current_step = 4
				step_frames = 0
		4:
			# Credits focused (looking up at family photo)
			if step_frames >= 25:
				_save_frame("menu_react_4_credits_focus.png")
				print("[Proof] Captured menu_react_4_credits_focus.png")
				menu_scene._on_action_focused("quit")
				current_step = 5
				step_frames = 0
		5:
			# Quit focused (staring frozen into lens)
			if step_frames >= 25:
				_save_frame("menu_react_5_quit_focus.png")
				print("[Proof] Captured menu_react_5_quit_focus.png")
				menu_scene._open_settings()
				current_step = 6
				step_frames = 0
		6:
			# Settings panel opened
			if step_frames >= 20:
				_save_frame("menu_react_6_settings_panel.png")
				print("[Proof] Captured menu_react_6_settings_panel.png")
				current_step = 7
				print("--- COMPLETED ALL PROOF CAPTURES ---")
				get_tree().quit()

func _save_frame(filename: String) -> void:
	var vp := get_viewport()
	if vp:
		var img := vp.get_texture().get_image()
		if img:
			var path := "res://evidence/baseline/" + filename
			img.save_png(path)
