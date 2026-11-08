extends Node

func _ready() -> void:
	var sc: PackedScene = load("res://assets/models/vehicles/Suspicious Car.blend")
	if sc:
		var inst = sc.instantiate()
		_print_tree(inst, "")
	get_tree().quit(0)

func _print_tree(n: Node, indent: String) -> void:
	print("%s%s (%s)" % [indent, n.name, n.get_class()])
	for c in n.get_children():
		_print_tree(c, indent + "  ")
