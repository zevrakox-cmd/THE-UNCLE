extends SceneTree

func _initialize() -> void:
	var house_scene: PackedScene = load("res://scenes/environment/house.tscn")
	var root_node = house_scene.instantiate()
	root.add_child(root_node)
	
	var sqd = root_node.find_child("StoryQuestDirector", true, false)
	
	await process_frame
	await process_frame
	
	var player = root_node.find_child("Player", true, false) as CharacterBody3D
	player.global_position = Vector3(2.04, 0.45, -0.6)
	var head: Node3D = player.get_node("Head")
	var cam: Camera3D = player.get_node("Head/Camera3D")
	head.rotation = Vector3.ZERO
	cam.position = Vector3.ZERO
	
	# Point camera at Uncle's face in doorway
	var face_pos := Vector3(2.04, 1.5, -2.4)
	player.look_at(Vector3(face_pos.x, player.global_position.y, face_pos.z), Vector3.UP)
	head.look_at(face_pos, Vector3.UP)
	
	# Trigger the actual porch knock!
	sqd.call("interact_front_door_knock")
	
	# Wait 5.5 seconds (at 60 FPS = 330 frames) for knock, footsteps, latch, door swing, and Uncle greeting!
	for i in range(330):
		await process_frame
		
	var img = root.get_viewport().get_texture().get_image()
	img.save_png("G:/Games For Playstore/the-uncle/debug_tools/test_door_greeting_5s.png")
	print("Door greeting render saved to test_door_greeting_5s.png!")
	quit(0)
