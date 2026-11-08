extends SceneTree
func _initialize():
	var h = load('res://scenes/environment/house.tscn').instantiate()
	root.add_child(h)
	await process_frame
	await process_frame
	var uncle = h.find_child('UncleRaviActor', true, false)
	uncle.rotation_degrees = Vector3(0, -90, 0)
	
	var door_mesh = h.find_child('Door', true, false) as MeshInstance3D
	if door_mesh: door_mesh.rotation_degrees.y = 95.0
	
	var player = h.find_child('Player', true, false) as CharacterBody3D
	player.global_position = Vector3(2.04, 0.45, -0.6)
	var head: Node3D = player.get_node('Head')
	var cam: Camera3D = player.get_node('Head/Camera3D')
	head.rotation = Vector3.ZERO
	cam.position = Vector3.ZERO
	player.look_at(Vector3(2.04, player.global_position.y, -2.4), Vector3.UP)
	head.look_at(Vector3(2.04, 1.45, -2.4), Vector3.UP)
	
	for i in range(10): await process_frame
	var img = root.get_viewport().get_texture().get_image()
	img.save_png('G:/Games For Playstore/the-uncle/debug_tools/test_uncle_facing_cam.png')
	quit(0)
