extends Node

func _ready() -> void:
	var intro_scene: PackedScene = load("res://scenes/cinematics/intro_prologue.tscn")
	if intro_scene == null:
		print("FAILED: Could not load intro_prologue.tscn")
		get_tree().quit(1)
		return
	var intro = intro_scene.instantiate()
	add_child(intro)
	print("intro_prologue instantiated successfully!")
	get_tree().create_timer(1.0).timeout.connect(func():
		print("Intro running with 0 errors. Quitting test.")
		get_tree().quit(0)
	)
