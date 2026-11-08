extends SceneTree
func _initialize():
	var h = load('res://scenes/environment/house.tscn').instantiate()
	root.add_child(h)
	await process_frame
	await process_frame
	
	var sqd = h.find_child('StoryQuestDirector', true, false)
	var fd = sqd.get('front_door')
	print('Front door found: ', fd != null)
	if fd:
		fd.call('open')
		
	var player = h.find_child('Player', true, false) as CharacterBody3D
	player.global_position = Vector3(2.04, 0.45, -0.6)
	var head: Node3D = player.get_node('Head')
	var cam: Camera3D = player.get_node('Head/Camera3D')
	head.rotation = Vector3.ZERO
	cam.position = Vector3.ZERO
	player.look_at(Vector3(2.04, player.global_position.y, -2.4), Vector3.UP)
	head.look_at(Vector3(2.04, 1.45, -2.4), Vector3.UP)
	
	for i in range(30): # wait for door open tween
		await process_frame
		
	var img = root.get_viewport().get_texture().get_image()
	img.save_png('G:/Games For Playstore/the-uncle/debug_tools/test_door_open_with_uncle.png')
	quit(0)
