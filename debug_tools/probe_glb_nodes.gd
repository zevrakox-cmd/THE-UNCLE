@tool
extends SceneTree

func _init() -> void:
	var scene: PackedScene = load("res://assets/animations/guest_idle.glb")
	var uncle: Node = scene.instantiate()
	for n in uncle.find_children("*", "Node3D", true, false):
		print(n.name, " (", n.get_class(), ") transform=", (n as Node3D).transform)
	quit(0)
