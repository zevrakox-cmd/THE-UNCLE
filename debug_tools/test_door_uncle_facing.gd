extends SceneTree

func _initialize() -> void:
	var house_scene: PackedScene = load("res://scenes/environment/house.tscn")
	var root_node = house_scene.instantiate()
	root.add_child(root_node)
	
	# Instantiate Uncle and add directly to House
	var uncle_scene: PackedScene = load("res://assets/animations/guest_idle.glb")
	var uncle = uncle_scene.instantiate()
	root_node.add_child(uncle)
	uncle.position = Vector3(2.04, 0.45, -2.4)
	uncle.rotation_degrees = Vector3(0, 0, 0) # Facing South directly at porch
	
	await process_frame
	await process_frame
	
	# Open front door leaf directly
	var door_mesh = root_node.find_child("Door", true, false) as MeshInstance3D
	if door_mesh:
		door_mesh.rotation_degrees.y = 95.0
	
	var player = root_node.find_child("Player", true, false) as CharacterBody3D
	player.global_position = Vector3(2.04, 0.45, -0.6)
	var head: Node3D = player.get_node("Head")
	var cam: Camera3D = player.get_node("Head/Camera3D")
	head.rotation = Vector3.ZERO
	cam.position = Vector3.ZERO
	
	# Look at Uncle's face
	player.look_at(Vector3(2.04, player.global_position.y, -2.4), Vector3.UP)
	head.look_at(Vector3(2.04, 1.45, -2.4), Vector3.UP)
	
	for i in range(10):
		await process_frame
		
	var img = root.get_viewport().get_texture().get_image()
	img.save_png("G:/Games For Playstore/the-uncle/debug_tools/test_door_uncle_facing.png")
	print("Door uncle facing test saved!")
	quit(0)
