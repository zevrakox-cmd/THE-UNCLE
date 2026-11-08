extends SceneTree

func _initialize() -> void:
	var house_scene: PackedScene = load("res://scenes/environment/house.tscn")
	var root_node = house_scene.instantiate()
	root.add_child(root_node)
	
	# Instantiate Uncle and add directly to House (root_node)
	var uncle_scene: PackedScene = load("res://assets/animations/guest_idle.glb")
	var uncle = uncle_scene.instantiate()
	uncle.name = "TestUncle"
	root_node.add_child(uncle)
	
	# Open front door
	var rig = root_node.find_child("HouseDoorRig", true, false)
	var door = root_node.find_child("HouseDoor", true, false)
	if door and door.has_method("open"):
		door.call("open")
	
	# Place Uncle at doorway
	uncle.global_position = Vector3(2.04, 0.45, -2.4)
	uncle.rotation_degrees = Vector3(0, 180, 0)
	
	var ap: AnimationPlayer = uncle.find_child("AnimationPlayer", true, false)
	if ap and ap.has_animation("guest_idle"):
		ap.play("guest_idle")
	
	var player = root_node.find_child("Player", true, false) as CharacterBody3D
	player.global_position = Vector3(2.04, 0.45, -0.6)
	var head: Node3D = player.get_node("Head")
	var cam: Camera3D = player.get_node("Head/Camera3D")
	head.rotation = Vector3.ZERO
	cam.position = Vector3.ZERO
	
	# Look directly at Uncle's face
	var face_pos := Vector3(2.04, 1.6, -2.4)
	player.look_at(Vector3(face_pos.x, player.global_position.y, face_pos.z), Vector3.UP)
	head.look_at(face_pos, Vector3.UP)
	
	# Wait 10 frames
	for i in range(10):
		await process_frame
		
	var img = root.get_viewport().get_texture().get_image()
	img.save_png("G:/Games For Playstore/the-uncle/debug_tools/test_uncle_visible.png")
	print("Captured test_uncle_visible.png!")
	quit(0)
