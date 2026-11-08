extends SceneTree

func _initialize() -> void:
	var house_scene: PackedScene = load("res://scenes/environment/house.tscn")
	var root_node = house_scene.instantiate()
	root.add_child(root_node)
	
	# Instantiate Uncle and add directly to House
	var uncle_scene: PackedScene = load("res://assets/animations/guest_idle.glb")
	var uncle = uncle_scene.instantiate()
	root_node.add_child(uncle)
	
	# Uncle at Chair_04 across table from Chair_01
	uncle.position = Vector3(6.39, 0.45, -6.89)
	uncle.rotation_degrees = Vector3(0, 0, 0) # Test rotation for frontal view
	
	await process_frame
	await process_frame
	
	var player = root_node.find_child("Player", true, false) as CharacterBody3D
	player.global_position = Vector3(8.70, 0.45, -6.89)
	player.rotation_degrees = Vector3(0, 90.0, 0) # Facing West toward Uncle
	
	var head: Node3D = player.get_node("Head")
	var cam: Camera3D = player.get_node("Head/Camera3D")
	head.position = Vector3(0, 0.70, 0)
	cam.position = Vector3.ZERO
	head.rotation_degrees = Vector3(-4.0, 0, 0)
	
	for i in range(10):
		await process_frame
		
	var img = root.get_viewport().get_texture().get_image()
	img.save_png("G:/Games For Playstore/the-uncle/debug_tools/test_dinner_with_uncle.png")
	print("Dinner with uncle test saved!")
	quit(0)
