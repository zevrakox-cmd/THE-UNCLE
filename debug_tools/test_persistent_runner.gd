extends Node

var timer: float = 0.0

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	print("Persistent runner initialized in root! Parent: ", get_parent().name)

func _process(delta: float) -> void:
	timer += delta
	if timer > 1.0 and timer < 1.1:
		print("Persistent runner alive at timer: ", timer, " current_scene: ", get_tree().current_scene.name if get_tree().current_scene else "null")
		get_tree().quit(0)
