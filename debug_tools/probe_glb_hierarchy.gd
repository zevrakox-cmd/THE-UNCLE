@tool
extends SceneTree

func _init() -> void:
	var s: PackedScene = load("res://assets/animations/guest_idle.glb")
	var inst = s.instantiate()
	_print_tree(inst, "")
	quit(0)

func _print_tree(n: Node, indent: String) -> void:
	print(indent, n.name, " (", n.get_class(), ")")
	if n is Node3D:
		print(indent, "  pos:", (n as Node3D).position, " rot:", (n as Node3D).rotation_degrees)
	for c in n.get_children():
		_print_tree(c, indent + "  ")
