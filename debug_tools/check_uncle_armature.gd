extends SceneTree

func _init() -> void:
	var uncle_scene: PackedScene = load("res://assets/animations/guest_idle.glb")
	var uncle: Node3D = uncle_scene.instantiate()
	root.add_child(uncle)

	for c in uncle.get_children():
		print("Child: ", c.name, " transform: ", c.transform)
		for gc in c.get_children():
			print("  Grandchild: ", gc.name, " transform: ", gc.transform)

	uncle.free()
	quit()
