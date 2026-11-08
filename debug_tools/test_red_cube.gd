extends SceneTree

func _initialize() -> void:
	var house_scene: PackedScene = load("res://scenes/environment/house.tscn")
	var root_node = house_scene.instantiate()
	root.add_child(root_node)
	
	await process_frame
	await process_frame
	
	# Open front door leaf directly
	var door_mesh = root_node.find_child("Door", true, false) as MeshInstance3D
	if door_mesh:
		door_mesh.rotation_degrees.y = 95.0
	
	# Create bright red test cube
	var cube := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = Vector3(0.5, 1.8, 0.5)
	cube.mesh = box
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(1, 0, 0, 1) # BRIGHT RED
	mat.shading_mode = StandardMaterial3D.SHADING_MODE_UNSHADED
	cube.material_override = mat
	cube.position = Vector3(2.04, 1.0, -2.4)
	root_node.add_child(cube)
	
	var player = root_node.find_child("Player", true, false) as CharacterBody3D
	player.global_position = Vector3(2.04, 0.45, -0.6)
	var head: Node3D = player.get_node("Head")
	var cam: Camera3D = player.get_node("Head/Camera3D")
	head.rotation = Vector3.ZERO
	cam.position = Vector3.ZERO
	
	# Look at cube
	player.look_at(Vector3(2.04, player.global_position.y, -2.4), Vector3.UP)
	head.look_at(Vector3(2.04, 1.0, -2.4), Vector3.UP)
	
	for i in range(10):
		await process_frame
		
	var img = root.get_viewport().get_texture().get_image()
	img.save_png("G:/Games For Playstore/the-uncle/debug_tools/test_red_cube.png")
	print("Red cube test saved!")
	quit(0)
