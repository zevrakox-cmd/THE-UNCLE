@tool
extends SceneTree

func _init():
	var player_scene = load("res://scenes/player/Player.tscn")
	var player = player_scene.instantiate()
	var arms_scene = load("res://assets/player/arms/arms_rig.glb")
	var arms = arms_scene.instantiate()
	var cam = player.find_child("Camera3D", true, false)
	cam.add_child(arms)
	
	# Adjust arms transform under Camera3D
	# Since Arms AABB Y is around 1.17 to 1.65, offset down by 1.35m and forward by 0.1m
	arms.position = Vector3(0.0, -1.35, -0.05)
	
	var anim_player: AnimationPlayer = arms.find_child("AnimationPlayer", true, false)
	print("Found anim player: ", anim_player)
	if anim_player:
		anim_player.play("grab_R")
		anim_player.seek(0.5, true)
	
	# Create offscreen subviewport to render test frame
	var vp = SubViewport.new()
	vp.size = Vector2i(1280, 720)
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	var root_node = Node3D.new()
	vp.add_child(root_node)
	root_node.add_child(player)
	
	# Add an ambient light and flashlight
	var light = DirectionalLight3D.new()
	light.light_energy = 0.5
	light.rotation_degrees = Vector3(-45, 45, 0)
	root_node.add_child(light)
	
	var spot = SpotLight3D.new()
	spot.spot_range = 15.0
	spot.spot_angle = 45.0
	spot.light_energy = 2.0
	cam.add_child(spot)
	
	# Add to tree
	root.add_child(vp)
	
	# Wait for render
	for i in range(10):
		await process_frame
	
	var img = vp.get_texture().get_image()
	if img:
		img.save_png("C:/Users/error/.gemini/antigravity/brain/1c2ce6e8-dd51-40e7-9082-5b120d255961/test_arms_view.png")
		print("Saved test_arms_view.png!")
	quit(0)
