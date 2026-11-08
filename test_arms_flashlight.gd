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
	
	arms.scale = Vector3(0.75, 0.75, 0.75)
	arms.position = Vector3(0.02, -1.35, -0.12)
	arms.rotation_degrees = Vector3(15, 180, 0)
	
	var skel: Skeleton3D = arms.find_child("Skeleton3D", true, false)
	if skel:
		var bone_att = BoneAttachment3D.new()
		bone_att.bone_name = "hand.R"
		skel.add_child(bone_att)
		
		var fl_scene = load("res://assets/player/flashlight/FlashLight_001.glb")
		var fl = fl_scene.instantiate()
		fl.scale = Vector3(0.8, 0.8, 0.8)
		# Orient flashlight forward out of hand
		fl.rotation_degrees = Vector3(0, 90, 90)
		fl.position = Vector3(0.02, 0.05, 0.0)
		bone_att.add_child(fl)
	
	var anim_player: AnimationPlayer = arms.find_child("AnimationPlayer", true, false)
	if anim_player:
		anim_player.play("grab_R")
		anim_player.seek(0.5, true)
	
	var env = WorldEnvironment.new()
	var e = Environment.new()
	e.background_mode = Environment.BG_COLOR
	e.background_color = Color(0.12, 0.14, 0.18)
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color = Color(0.8, 0.85, 0.9)
	e.ambient_light_energy = 1.0
	env.environment = e
	root_node.add_child(env)
	
	var light = DirectionalLight3D.new()
	light.light_energy = 1.2
	light.rotation_degrees = Vector3(-45, -30, 0)
	root_node.add_child(light)
	
	for i in range(15):
		await process_frame
	
	var vp = root.get_viewport()
	var img = vp.get_texture().get_image()
	if img:
		img.save_png("C:/Users/error/.gemini/antigravity/brain/1c2ce6e8-dd51-40e7-9082-5b120d255961/test_arms_flashlight.png")
		print("SUCCESS: test_arms_flashlight.png saved!")
	quit(0)
