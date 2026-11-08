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
		# Place Uncle at Chair_02
		uncle.global_position = Vector3(7.51, 0.45, -7.54)
		uncle.rotation_degrees = Vector3(0, -118.7, 0)
		uncle.visible = true

	var player = root_node.find_child("Player", true, false) as CharacterBody3D
	if player and uncle:
		# Place Aarav seated at Chair_01
		player.global_position = Vector3(8.70, 0.45, -6.89)
		var head: Node3D = player.get_node("Head")
		var cam: Camera3D = player.get_node("Head/Camera3D")
		
		# Seated eye level: 1.15m above ground
		head.position = Vector3(0, 0.70, 0)
		cam.position = Vector3.ZERO
		
		# Point camera level across table at Uncle's face
		var target := Vector3(7.51, 1.60, -7.54)
		player.look_at(Vector3(target.x, player.global_position.y, target.z), Vector3.UP)
		head.look_at(target, Vector3.UP)
		
		print("Player global_pos: ", player.global_position)
		print("Player rot_deg: ", player.rotation_degrees)
		print("Head global_pos: ", head.global_position)
		print("Head rot_deg: ", head.rotation_degrees)
	
	for i in range(5):
		await process_frame
	
	var img = root.get_viewport().get_texture().get_image()
	img.save_png("G:/Games For Playstore/the-uncle/debug_tools/test_seated_render.png")
	print("Seated render saved!")
	quit(0)
