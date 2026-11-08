extends SceneTree

func _initialize() -> void:
	var house_scene: PackedScene = load("res://scenes/environment/house.tscn")
	var root_node = house_scene.instantiate()
	root.add_child(root_node)
	
	var sqd = root_node.find_child("StoryQuestDirector", true, false)
	
	await process_frame
	await process_frame
	
	var uncle = sqd.get("uncle_actor") as Node3D
	if uncle:
		# Place Uncle at Chair_04 across table from Aarav
		uncle.global_position = Vector3(6.39, 0.45, -6.89)
		uncle.rotation_degrees = Vector3(0, -90.0, 0) # Facing East (+X) toward Chair_01
		uncle.visible = true

	var player = root_node.find_child("Player", true, false) as CharacterBody3D
	if player and uncle:
		# Place Aarav seated at Chair_01
		player.global_position = Vector3(8.70, 0.45, -6.89)
		player.rotation_degrees = Vector3(0, 90.0, 0) # Facing West (-X) toward Chair_04
		
		var head: Node3D = player.get_node("Head")
		var cam: Camera3D = player.get_node("Head/Camera3D")
		
		head.position = Vector3(0, 0.70, 0)
		cam.position = Vector3.ZERO
		head.rotation_degrees = Vector3(-4.0, 0, 0) # Gentle downward gaze at table / Uncle
		
		print("Player at Chair_01: ", player.global_position, " rot: ", player.rotation_degrees)
		print("Uncle at Chair_04: ", uncle.global_position, " rot: ", uncle.rotation_degrees)
	
	for i in range(5):
		await process_frame
	
	var img = root.get_viewport().get_texture().get_image()
	img.save_png("G:/Games For Playstore/the-uncle/debug_tools/test_dinner_render.png")
	print("Render saved to test_dinner_render.png!")
	quit(0)
