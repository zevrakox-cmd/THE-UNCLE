@tool
extends SceneTree

func _init():
	var root_node = Node3D.new()
	root.add_child(root_node)
	
	var cam = Camera3D.new()
	cam.current = true
	cam.fov = 75.0
	cam.near = 0.05
	cam.position = Vector3(0, 1.6, 0)
	root_node.add_child(cam)
	
	var arms_scene = load("res://assets/player/arms/arms_rig.glb")
	var arms = arms_scene.instantiate()
	cam.add_child(arms)
	
	# Try positioning arms in front of camera
	arms.position = Vector3(0.0, -1.35, -0.2)
	
	var anim_player: AnimationPlayer = arms.find_child("AnimationPlayer", true, false)
	if anim_player:
		anim_player.play("grab_R")
		anim_player.seek(0.5, true)
	
	var env = WorldEnvironment.new()
	var e = Environment.new()
	e.background_mode = Environment.BG_COLOR
	e.background_color = Color(0.2, 0.25, 0.3)
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color = Color(1.0, 1.0, 1.0)
	e.ambient_light_energy = 1.0
	env.environment = e
	root_node.add_child(env)
	
	var light = DirectionalLight3D.new()
	light.light_energy = 1.5
	light.rotation_degrees = Vector3(-45, -45, 0)
	root_node.add_child(light)
	
	for i in range(15):
		await process_frame
	
	var vp = root.get_viewport()
	var img = vp.get_texture().get_image()
	if img:
		img.save_png("C:/Users/error/.gemini/antigravity/brain/1c2ce6e8-dd51-40e7-9082-5b120d255961/test_arms_view.png")
		print("SUCCESS: test_arms_view.png saved!")
	quit(0)
