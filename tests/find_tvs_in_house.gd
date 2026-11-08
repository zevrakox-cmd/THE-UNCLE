extends SceneTree

func _init() -> void:
	call_deferred("_run")

func _run() -> void:
	var house_scene: PackedScene = load("res://scenes/environment/house.tscn")
	var house: Node = house_scene.instantiate()
	root.add_child(house)
	await process_frame
	
	print("--- INSPECTING HOUSE TVS ---")
	_inspect_node(house)
	house.queue_free()
	quit(0)

func _inspect_node(node: Node) -> void:
	if "TV" in node.name.to_upper():
		print("Node: ", node.name, " Class: ", node.get_class(), " Path: ", node.get_path())
		if node is Node3D:
			print("  Global Pos: ", (node as Node3D).global_position)
	if "REMOTE" in node.name.to_upper():
		print("Node: ", node.name, " Class: ", node.get_class(), " Path: ", node.get_path())
		if node is Node3D:
			print("  Global Pos: ", (node as Node3D).global_position)
	for c in node.get_children():
		_inspect_node(c)
