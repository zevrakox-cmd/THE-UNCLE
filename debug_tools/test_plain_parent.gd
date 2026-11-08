extends SceneTree

func _initialize() -> void:
	var root3d = Node3D.new()
	root.add_child(root3d)
	
	# Plain node parent
	var plain = Node.new()
	root3d.add_child(plain)
	
	# Cube mesh under plain node
	var mi = MeshInstance3D.new()
	mi.mesh = BoxMesh.new()
	mi.position = Vector3(0, 0, -3)
	plain.add_child(mi)
	
	var cam = Camera3D.new()
	cam.position = Vector3(0, 0, 0)
	root3d.add_child(cam)
	
	var light = DirectionalLight3D.new()
	root3d.add_child(light)
	
	for i in range(5):
		await process_frame
	
	var img = root.get_viewport().get_texture().get_image()
	img.save_png("G:/Games For Playstore/the-uncle/debug_tools/test_plain_render.png")
	print("Saved test_plain_render.png!")
	quit(0)
