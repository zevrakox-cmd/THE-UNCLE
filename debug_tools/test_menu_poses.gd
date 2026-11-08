@tool
extends SceneTree

func _init() -> void:
	var vp := SubViewport.new()
	vp.size = Vector2i(1280, 720)
	vp.own_world_3d = true
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(vp)

	var diorama := Node3D.new()
	vp.add_child(diorama)

	# Environment
	var we := WorldEnvironment.new()
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.015, 0.018, 0.022)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.10, 0.11, 0.13)
	env.ambient_light_energy = 0.6
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.tonemap_exposure = 1.05
	we.environment = env
	diorama.add_child(we)

	# Floor
	var floor_mi := MeshInstance3D.new()
	var f_mesh := BoxMesh.new()
	f_mesh.size = Vector3(14.0, 0.2, 12.0)
	floor_mi.mesh = f_mesh
	floor_mi.position = Vector3(0.0, -0.1, 0.0)
	var floor_mat := StandardMaterial3D.new()
	floor_mat.albedo_texture = load("res://assets/environment/house/Textures/WoodFine_01.jpg")
	floor_mat.uv1_scale = Vector3(5.0, 5.0, 5.0)
	floor_mat.albedo_color = Color(0.24, 0.21, 0.18)
	floor_mat.roughness = 0.95
	floor_mi.material_override = floor_mat
	diorama.add_child(floor_mi)

	# Back Wall
	var wall_mi := MeshInstance3D.new()
	var w_mesh := BoxMesh.new()
	w_mesh.size = Vector3(14.0, 5.0, 0.3)
	wall_mi.mesh = w_mesh
	wall_mi.position = Vector3(0.0, 2.4, -2.5)
	var wall_mat := StandardMaterial3D.new()
	wall_mat.albedo_texture = load("res://assets/interior/geometry/wallPlaster_albedo.png")
	wall_mat.uv1_scale = Vector3(4.0, 2.0, 1.0)
	wall_mat.albedo_color = Color(0.38, 0.39, 0.36)
	wall_mat.roughness = 0.92
	wall_mi.material_override = wall_mat
	diorama.add_child(wall_mi)

	# Baseboard
	var baseboard := MeshInstance3D.new()
	var b_mesh := BoxMesh.new()
	b_mesh.size = Vector3(14.0, 0.22, 0.06)
	baseboard.mesh = b_mesh
	baseboard.position = Vector3(0.0, 0.11, -2.36)
	var b_mat := StandardMaterial3D.new()
	b_mat.albedo_color = Color(0.14, 0.11, 0.09)
	b_mat.roughness = 0.85
	baseboard.material_override = b_mat
	diorama.add_child(baseboard)

	# Door
	var door_scene: PackedScene = load("res://assets/models/doors/door_wood_01.glb")
	if door_scene:
		var door: Node3D = door_scene.instantiate()
		door.position = Vector3(1.65, 0.0, -2.42)
		door.rotation_degrees = Vector3(0.0, -6.0, 0.0)
		var d_mat := StandardMaterial3D.new()
		d_mat.albedo_texture = load("res://assets/environment/house/Textures/Wood_10.jpg")
		d_mat.albedo_color = Color(0.36, 0.31, 0.27)
		d_mat.roughness = 0.82
		for mi in door.find_children("*", "MeshInstance3D", true, false):
			mi.material_override = d_mat
		diorama.add_child(door)

	# Side Table
	var t_scene: PackedScene = load("res://assets/interior/props/tableSmall.glb")
	if t_scene:
		var table: Node3D = t_scene.instantiate()
		table.position = Vector3(1.55, 0.0, -0.55)
		var t_mat := StandardMaterial3D.new()
		t_mat.albedo_texture = load("res://assets/environment/house/Textures/Wood_10.jpg")
		t_mat.albedo_color = Color(0.32, 0.26, 0.22)
		t_mat.roughness = 0.85
		for mi in table.find_children("*", "MeshInstance3D", true, false):
			mi.material_override = t_mat
		diorama.add_child(table)

	# Radio
	var r_scene: PackedScene = load("res://assets/props/interior/radio.glb")
	if r_scene:
		var radio: Node3D = r_scene.instantiate()
		radio.position = Vector3(1.55, 0.64, -0.55)
		radio.rotation_degrees = Vector3(0, -32.0, 0)
		diorama.add_child(radio)

	# Wall Clock
	var clk_scene: PackedScene = load("res://assets/props/interior/clock.glb")
	if clk_scene:
		var clock: Node3D = clk_scene.instantiate()
		clock.position = Vector3(1.65, 2.1, -2.44)
		clock.rotation_degrees = Vector3(0, 90.0, 0)
		diorama.add_child(clock)

	# Framed Portrait
	var frame := MeshInstance3D.new()
	var fr_mesh := BoxMesh.new()
	fr_mesh.size = Vector3(0.68, 0.84, 0.04)
	frame.mesh = fr_mesh
	frame.position = Vector3(-0.90, 1.85, -2.44)
	var fr_mat := StandardMaterial3D.new()
	fr_mat.albedo_color = Color(0.15, 0.11, 0.08)
	fr_mat.roughness = 0.7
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

	# Lights
	var lamp := OmniLight3D.new()
	lamp.position = Vector3(1.55, 1.10, -0.55)
	lamp.light_color = Color(1.0, 0.75, 0.45)
	lamp.light_energy = 1.6
	lamp.omni_range = 4.5
	diorama.add_child(lamp)

	var key_sun := DirectionalLight3D.new()
	key_sun.rotation_degrees = Vector3(-25.0, -35.0, 0.0)
	key_sun.light_energy = 0.45
	key_sun.light_color = Color(1.0, 0.85, 0.70)
	diorama.add_child(key_sun)

	var moon := OmniLight3D.new()
	moon.position = Vector3(-2.2, 1.8, 0.5)
	moon.light_color = Color(0.18, 0.28, 0.45)
	moon.light_energy = 0.65
	moon.omni_range = 6.0
	diorama.add_child(moon)

	# Camera
	var cam := Camera3D.new()
	cam.fov = 43.0
	cam.position = Vector3(0.0, 1.15, 2.65)
	cam.current = true
	diorama.add_child(cam)

	# Uncle
	var s_guest: PackedScene = load("res://assets/animations/guest_idle.glb")
	var uncle: Node3D = s_guest.instantiate()
	uncle.position = Vector3(0.62, 0.0, 0.1)
	uncle.rotation_degrees = Vector3(0.0, -92.0, 0.0)
	diorama.add_child(uncle)

	var sk: Skeleton3D = uncle.find_children("*", "Skeleton3D", true, false)[0]
	var ap: AnimationPlayer = uncle.find_children("*", "AnimationPlayer", true, false)[0]
	if ap: ap.stop()

	# Bone Indices
	var b_hips = sk.find_bone("mixamorig_Hips")
	var b_spine = sk.find_bone("mixamorig_Spine")
	var b_spine1 = sk.find_bone("mixamorig_Spine1")
	var b_spine2 = sk.find_bone("mixamorig_Spine2")
	var b_neck = sk.find_bone("mixamorig_Neck")
	var b_head = sk.find_bone("mixamorig_Head")
	var b_l_sh = sk.find_bone("mixamorig_LeftShoulder")
	var b_r_sh = sk.find_bone("mixamorig_RightShoulder")
	var b_l_arm = sk.find_bone("mixamorig_LeftArm")
	var b_r_arm = sk.find_bone("mixamorig_RightArm")
	var b_l_fa = sk.find_bone("mixamorig_LeftForeArm")
	var b_r_fa = sk.find_bone("mixamorig_RightForeArm")

	var r_hips_pos = sk.get_bone_rest(b_hips).origin
	var r_hips_rot = sk.get_bone_rest(b_hips).basis.get_rotation_quaternion()
	var r_spine = sk.get_bone_rest(b_spine).basis.get_rotation_quaternion()
	var r_spine1 = sk.get_bone_rest(b_spine1).basis.get_rotation_quaternion()
	var r_spine2 = sk.get_bone_rest(b_spine2).basis.get_rotation_quaternion()
	var r_neck = sk.get_bone_rest(b_neck).basis.get_rotation_quaternion()
	var r_head = sk.get_bone_rest(b_head).basis.get_rotation_quaternion()
	var r_l_arm = sk.get_bone_rest(b_l_arm).basis.get_rotation_quaternion()
	var r_r_arm = sk.get_bone_rest(b_r_arm).basis.get_rotation_quaternion()
	var r_l_fa = sk.get_bone_rest(b_l_fa).basis.get_rotation_quaternion()
	var r_r_fa = sk.get_bone_rest(b_r_fa).basis.get_rotation_quaternion()

	# 1. Capture IDLE
	var t := 2.5
	var breath := sin(t * 1.5)
	var sway := sin(t * 0.75)
	sk.set_bone_pose_position(b_hips, r_hips_pos + Vector3(sway * 0.012, breath * 0.004, 0.0))
	sk.set_bone_pose_rotation(b_hips, r_hips_rot * Quaternion(Vector3.FORWARD, deg_to_rad(sway * 1.2)))
	sk.set_bone_pose_rotation(b_spine, r_spine * Quaternion(Vector3.FORWARD, deg_to_rad(-sway * 1.0)) * Quaternion(Vector3.RIGHT, deg_to_rad(breath * 0.6)))
	sk.set_bone_pose_rotation(b_spine1, r_spine1)
	sk.set_bone_pose_rotation(b_spine2, r_spine2 * Quaternion(Vector3.RIGHT, deg_to_rad(breath * 1.2)))
	sk.set_bone_pose_rotation(b_neck, r_neck * Quaternion(Vector3.RIGHT, deg_to_rad(-breath * 0.4)))
	sk.set_bone_pose_rotation(b_head, r_head * Quaternion(Vector3.UP, deg_to_rad(sway * 2.0)))
	sk.set_bone_pose_rotation(b_l_arm, r_l_arm * Quaternion(Vector3.FORWARD, deg_to_rad(breath * 0.8)))
	sk.set_bone_pose_rotation(b_r_arm, r_r_arm * Quaternion(Vector3.FORWARD, deg_to_rad(-breath * 0.8)))
	sk.set_bone_pose_rotation(b_l_fa, r_l_fa)
	sk.set_bone_pose_rotation(b_r_fa, r_r_fa)

	for i in range(15): await process_frame
	vp.get_texture().get_image().save_png("res://evidence/baseline/menu_v4_idle.png")
	print("Saved menu_v4_idle.png")

	# 2. Capture NEW GAME (Welcoming gesture toward hallway)
	sk.set_bone_pose_position(b_hips, r_hips_pos + Vector3(-0.012, 0.0, 0.0))
	sk.set_bone_pose_rotation(b_hips, r_hips_rot * Quaternion(Vector3.UP, deg_to_rad(-6.0)))
	sk.set_bone_pose_rotation(b_spine, r_spine)
	sk.set_bone_pose_rotation(b_spine1, r_spine1 * Quaternion(Vector3.UP, deg_to_rad(-12.0)))
	sk.set_bone_pose_rotation(b_spine2, r_spine2 * Quaternion(Vector3.UP, deg_to_rad(-14.0)))
	sk.set_bone_pose_rotation(b_neck, r_neck * Quaternion(Vector3.UP, deg_to_rad(-10.0)))
	sk.set_bone_pose_rotation(b_head, r_head * Quaternion(Vector3.UP, deg_to_rad(-16.0)) * Quaternion(Vector3.RIGHT, deg_to_rad(4.0)))
	sk.set_bone_pose_rotation(b_l_arm, r_l_arm)
	sk.set_bone_pose_rotation(b_r_arm, r_r_arm * Quaternion(Vector3.FORWARD, deg_to_rad(-22.0)) * Quaternion(Vector3.UP, deg_to_rad(12.0)))
	sk.set_bone_pose_rotation(b_r_fa, r_r_fa * Quaternion(Vector3.FORWARD, deg_to_rad(-35.0)))

	for i in range(15): await process_frame
	vp.get_texture().get_image().save_png("res://evidence/baseline/menu_v4_newgame.png")
	print("Saved menu_v4_newgame.png")

	# 3. Capture CONTINUE (Watch check gesture)
	sk.set_bone_pose_position(b_hips, r_hips_pos + Vector3(0.008, 0.0, 0.0))
	sk.set_bone_pose_rotation(b_hips, r_hips_rot * Quaternion(Vector3.UP, deg_to_rad(4.0)))
	sk.set_bone_pose_rotation(b_spine1, r_spine1 * Quaternion(Vector3.RIGHT, deg_to_rad(6.0)))
	sk.set_bone_pose_rotation(b_spine2, r_spine2 * Quaternion(Vector3.RIGHT, deg_to_rad(8.0)))
	sk.set_bone_pose_rotation(b_neck, r_neck * Quaternion(Vector3.RIGHT, deg_to_rad(10.0)))
	sk.set_bone_pose_rotation(b_head, r_head * Quaternion(Vector3.RIGHT, deg_to_rad(14.0)) * Quaternion(Vector3.UP, deg_to_rad(8.0)))
	sk.set_bone_pose_rotation(b_l_arm, r_l_arm * Quaternion(Vector3.FORWARD, deg_to_rad(18.0)) * Quaternion(Vector3.RIGHT, deg_to_rad(15.0)))
	sk.set_bone_pose_rotation(b_l_fa, r_l_fa * Quaternion(Vector3.FORWARD, deg_to_rad(30.0)))
	sk.set_bone_pose_rotation(b_r_arm, r_r_arm)
	sk.set_bone_pose_rotation(b_r_fa, r_r_fa)

	for i in range(15): await process_frame
	vp.get_texture().get_image().save_png("res://evidence/baseline/menu_v4_continue.png")
	print("Saved menu_v4_continue.png")

	# 4. Capture SETTINGS (Turns to radio table)
	sk.set_bone_pose_position(b_hips, r_hips_pos + Vector3(0.015, 0.0, 0.0))
	sk.set_bone_pose_rotation(b_hips, r_hips_rot * Quaternion(Vector3.UP, deg_to_rad(8.0)))
	sk.set_bone_pose_rotation(b_spine1, r_spine1 * Quaternion(Vector3.UP, deg_to_rad(16.0)))
	sk.set_bone_pose_rotation(b_spine2, r_spine2 * Quaternion(Vector3.UP, deg_to_rad(20.0)))
	sk.set_bone_pose_rotation(b_neck, r_neck * Quaternion(Vector3.UP, deg_to_rad(14.0)))
	sk.set_bone_pose_rotation(b_head, r_head * Quaternion(Vector3.UP, deg_to_rad(22.0)) * Quaternion(Vector3.RIGHT, deg_to_rad(-4.0)))
	sk.set_bone_pose_rotation(b_l_arm, r_l_arm)
	sk.set_bone_pose_rotation(b_l_fa, r_l_fa)
	sk.set_bone_pose_rotation(b_r_arm, r_r_arm * Quaternion(Vector3.FORWARD, deg_to_rad(18.0)) * Quaternion(Vector3.RIGHT, deg_to_rad(25.0)))
	sk.set_bone_pose_rotation(b_r_fa, r_r_fa * Quaternion(Vector3.RIGHT, deg_to_rad(30.0)))

	for i in range(15): await process_frame
	vp.get_texture().get_image().save_png("res://evidence/baseline/menu_v4_settings.png")
	print("Saved menu_v4_settings.png")

	# 5. Capture CREDITS (Looking at family photo)
	sk.set_bone_pose_position(b_hips, r_hips_pos + Vector3(-0.008, 0.0, 0.0))
	sk.set_bone_pose_rotation(b_hips, r_hips_rot)
	sk.set_bone_pose_rotation(b_spine1, r_spine1 * Quaternion(Vector3.UP, deg_to_rad(-8.0)) * Quaternion(Vector3.RIGHT, deg_to_rad(-4.0)))
	sk.set_bone_pose_rotation(b_spine2, r_spine2 * Quaternion(Vector3.UP, deg_to_rad(-12.0)) * Quaternion(Vector3.RIGHT, deg_to_rad(-6.0)))
	sk.set_bone_pose_rotation(b_neck, r_neck * Quaternion(Vector3.UP, deg_to_rad(-10.0)) * Quaternion(Vector3.RIGHT, deg_to_rad(-8.0)))
	sk.set_bone_pose_rotation(b_head, r_head * Quaternion(Vector3.UP, deg_to_rad(-16.0)) * Quaternion(Vector3.RIGHT, deg_to_rad(-14.0)))
	sk.set_bone_pose_rotation(b_l_arm, r_l_arm)
	sk.set_bone_pose_rotation(b_l_fa, r_l_fa)
	sk.set_bone_pose_rotation(b_r_arm, r_r_arm)
	sk.set_bone_pose_rotation(b_r_fa, r_r_fa)

	for i in range(15): await process_frame
	vp.get_texture().get_image().save_png("res://evidence/baseline/menu_v4_credits.png")
	print("Saved menu_v4_credits.png")

	# 6. Capture QUIT (Dead freeze direct camera stare)
	sk.set_bone_pose_position(b_hips, r_hips_pos)
	sk.set_bone_pose_rotation(b_hips, r_hips_rot)
	sk.set_bone_pose_rotation(b_spine, r_spine)
	sk.set_bone_pose_rotation(b_spine1, r_spine1)
	sk.set_bone_pose_rotation(b_spine2, r_spine2)
	sk.set_bone_pose_rotation(b_neck, r_neck)
	sk.set_bone_pose_rotation(b_head, r_head * Quaternion(Vector3.UP, deg_to_rad(-4.0)))
	sk.set_bone_pose_rotation(b_l_arm, r_l_arm)
	sk.set_bone_pose_rotation(b_l_fa, r_l_fa)
	sk.set_bone_pose_rotation(b_r_arm, r_r_arm)
	sk.set_bone_pose_rotation(b_r_fa, r_r_fa)

	for i in range(15): await process_frame
	vp.get_texture().get_image().save_png("res://evidence/baseline/menu_v4_quit.png")
	print("Saved menu_v4_quit.png")

	quit(0)
