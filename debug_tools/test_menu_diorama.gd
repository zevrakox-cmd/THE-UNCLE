@tool
extends SceneTree

func _init() -> void:
	var vp := SubViewport.new()
	vp.size = Vector2i(1280, 720)
	vp.own_world_3d = true
	root.add_child(vp)

	var diorama := Node3D.new()
	vp.add_child(diorama)

	# Environment
	var we := WorldEnvironment.new()
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.02, 0.025, 0.035)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.06, 0.07, 0.09)
	env.ambient_light_energy = 1.0
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.tonemap_exposure = 1.0
	env.fog_enabled = true
	env.fog_light_color = Color(0.03, 0.035, 0.05)
	env.fog_density = 0.02
	we.environment = env
	diorama.add_child(we)

	# Floor
	var floor_mi := MeshInstance3D.new()
	var f_mesh := BoxMesh.new()
	f_mesh.size = Vector3(14.0, 0.2, 12.0)
	floor_mi.mesh = f_mesh
	floor_mi.position = Vector3(0.0, -0.1, 0.0)
	var floor_mat := StandardMaterial3D.new()
	var wtex: Texture2D = load("res://assets/environment/house/Textures/WoodPlanks.jpg")
	if wtex:
		floor_mat.albedo_texture = wtex
		floor_mat.uv1_scale = Vector3(3.5, 3.5, 3.5)
	floor_mat.roughness = 0.75
	floor_mi.material_override = floor_mat
	diorama.add_child(floor_mi)

	# Wall
	var wall_mi := MeshInstance3D.new()
	var w_mesh := BoxMesh.new()
	w_mesh.size = Vector3(14.0, 5.0, 0.3)
	wall_mi.mesh = w_mesh
	wall_mi.position = Vector3(0.0, 2.4, -2.5)
	var wall_mat := StandardMaterial3D.new()
	var wp_tex: Texture2D = load("res://assets/interior/geometry/wallWallpaper_albedo.png")
	if wp_tex:
		wall_mat.albedo_texture = wp_tex
		wall_mat.uv1_scale = Vector3(5.0, 2.5, 1.0)
	wall_mat.albedo_color = Color(0.65, 0.60, 0.55)
	wall_mat.roughness = 0.85
	wall_mi.material_override = wall_mat
	diorama.add_child(wall_mi)

	# Baseboard / Skirting
	var baseboard := MeshInstance3D.new()
	var b_mesh := BoxMesh.new()
	b_mesh.size = Vector3(14.0, 0.22, 0.06)
	baseboard.mesh = b_mesh
	baseboard.position = Vector3(0.0, 0.11, -2.36)
	var b_mat := StandardMaterial3D.new()
	b_mat.albedo_color = Color(0.18, 0.13, 0.09)
	b_mat.roughness = 0.7
	baseboard.material_override = b_mat
	diorama.add_child(baseboard)

	# Door
	var door_scene: PackedScene = load("res://assets/interior/geometry/doorWood.glb")
	if door_scene:
		var door: Node3D = door_scene.instantiate()
		door.position = Vector3(1.65, 0.0, -2.44)
		door.rotation_degrees = Vector3(0, -6.0, 0)
		diorama.add_child(door)

	# Table
	var table_scene: PackedScene = load("res://assets/interior/props/tableSmall.glb")
	if table_scene:
		var table: Node3D = table_scene.instantiate()
		table.position = Vector3(1.65, 0.0, -0.6)
		diorama.add_child(table)

	# Radio
	var radio_scene: PackedScene = load("res://assets/props/interior/radio.glb")
	if radio_scene:
		var radio: Node3D = radio_scene.instantiate()
		radio.position = Vector3(1.65, 0.64, -0.6)
		radio.rotation_degrees = Vector3(0, -35.0, 0)
		diorama.add_child(radio)

	# Clock
	var clock_scene: PackedScene = load("res://assets/props/interior/clock.glb")
	if clock_scene:
		var clock: Node3D = clock_scene.instantiate()
		clock.position = Vector3(1.65, 2.2, -2.44)
		clock.rotation_degrees = Vector3(0, 90.0, 0)
		diorama.add_child(clock)

	# Framed Portrait
	var frame := MeshInstance3D.new()
	var fr_mesh := BoxMesh.new()
	fr_mesh.size = Vector3(0.68, 0.84, 0.04)
	frame.mesh = fr_mesh
	frame.position = Vector3(-0.90, 1.85, -2.44)
	var fr_mat := StandardMaterial3D.new()
	fr_mat.albedo_color = Color(0.18, 0.13, 0.09)
	fr_mat.roughness = 0.65
	frame.material_override = fr_mat
	diorama.add_child(frame)

	var portrait := MeshInstance3D.new()
	var p_mesh := QuadMesh.new()
	p_mesh.size = Vector2(0.60, 0.76)
	portrait.mesh = p_mesh
	portrait.position = Vector3(-0.90, 1.85, -2.41)
	var p_mat := StandardMaterial3D.new()
	p_mat.albedo_texture = load("res://assets/story_art/family_portrait.png")
	p_mat.roughness = 0.8
	portrait.material_override = p_mat
	diorama.add_child(portrait)

	# Uncle Nadeem
	var uncle_scene: PackedScene = load("res://assets/animations/guest_idle.glb")
	var uncle: Node3D = uncle_scene.instantiate()
	uncle.position = Vector3(0.55, 0.0, 0.1)
	uncle.rotation_degrees = Vector3(0.0, -92.0, 0.0)
	diorama.add_child(uncle)

	for a in uncle.find_children("*", "AnimationPlayer", true, false):
		var ap: AnimationPlayer = a
		if ap.has_animation("guest_idle"):
			var anim = ap.get_animation("guest_idle")
			anim.loop_mode = Animation.LOOP_LINEAR
			ap.play("guest_idle")
			print("Playing guest_idle loop on Uncle!")
		break

	# Lighting
	# Warm table lamp / amber light
	var lamp := OmniLight3D.new()
	lamp.position = Vector3(1.65, 1.15, -0.6)
	lamp.light_color = Color(1.0, 0.75, 0.45)
	lamp.light_energy = 2.4
	lamp.omni_range = 6.0
	lamp.shadow_enabled = false
	diorama.add_child(lamp)

	# Cool moonlight from left
	var moon := OmniLight3D.new()
	moon.position = Vector3(-2.2, 2.0, 0.5)
	moon.light_color = Color(0.28, 0.42, 0.70)
	moon.light_energy = 1.2
	moon.omni_range = 7.0
	moon.shadow_enabled = false
	diorama.add_child(moon)

	# Camera
	var cam := Camera3D.new()
	cam.fov = 43.0
	cam.position = Vector3(0.0, 1.15, 2.65)
	cam.current = true
	diorama.add_child(cam)

	# Wait 20 frames so animation is evaluated and rendered
	for i in range(20):
		await process_frame

	var img := vp.get_texture().get_image()
	img.save_png("res://evidence/baseline/test_diorama_rendered.png")
	print("Saved test_diorama_rendered.png")
	quit(0)
