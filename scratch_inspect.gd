extends SceneTree

func _init() -> void:
	var fl = load("res://assets/player/flashlight/FlashLight_001.glb") as PackedScene
	if fl:
		var inst = fl.instantiate()
		root.add_child(inst)
		print("FlashLight instantiated:")
		_dump(inst, "")
	quit(0)

func _dump(n: Node, indent: String) -> void:
	print(indent, "- ", n.name, " (", n.get_class(), ")")
	if n is Node3D:
		print(indent, "  pos: ", n.position, " rot: ", n.rotation_degrees, " scale: ", n.scale)
	if n is VisualInstance3D and n.has_method("get_aabb"):
		print(indent, "  aabb: ", n.get_aabb())
	for c in n.get_children():
		_dump(c, indent + "  ")
