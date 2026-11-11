@tool
extends SceneTree

func _init() -> void:
	var fbx_scene: PackedScene = load("res://assets/raw_animations/Breathing_Idle.fbx")
	var fbx_inst: Node = fbx_scene.instantiate()
	for n in fbx_inst.find_children("*", "Node3D", true, false):
		print(n.name, " transform: ", (n as Node3D).transform)
	quit(0)
