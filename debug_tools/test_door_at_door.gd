extends SceneTree

func _initialize() -> void:
	var house_scene: PackedScene = load("res://scenes/environment/house.tscn")
	var root_node = house_scene.instantiate()
	root.add_child(root_node)
	
	var sqd = root_node.find_child("StoryQuestDirector", true, false)
	
	await process_frame
	await process_frame
	
	# Open front door leaf directly
	var door_mesh = root_node.find_child("Door", true, false) as MeshInstance3D
	if door_mesh:
		door_mesh.rotation_degrees.y = 95.0
	
	var uncle = sqd.get("uncle_actor") as Node3D
	if uncle:
		uncle.global_position = Vector3(2.04, 0.45, -2.4)
		uncle.rotation_degrees = Vector3(0, 180, 0)
		uncle.visible = true
		var ap: AnimationPlayer = uncle.find_child("AnimationPlayer", true, false)
		if ap and ap.has_animation("guest_idle"):
			ap.play("guest_idle")
	
	var player = root_node.find_child("Player", true, false) as CharacterBody3D
	player.global_position = Vector3(2.04, 0.45, -0.6)
	var head: Node3D = player.get_node("Head")
	var cam: Camera3D = player.get_node("Head/Camera3D")
	head.rotation = Vector3.ZERO
	cam.position = Vector3.ZERO
	
	# Look directly at Uncle's upper chest / face
	var face_pos := Vector3(2.04, 1.45, -2.4)
	player.look_at(Vector3(face_pos.x, player.global_position.y, face_pos.z), Vector3.UP)
	head.look_at(face_pos, Vector3.UP)
	
	for i in range(10):
		await process_frame
		
	var img = root.get_viewport().get_texture().get_image()
	img.save_png("G:/Games For Playstore/the-uncle/debug_tools/test_door_uncle_at_door.png")
	print("Door uncle at door saved!")
	quit(0)
