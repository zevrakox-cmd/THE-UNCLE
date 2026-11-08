@tool
extends SceneTree

func _init() -> void:
	var s: PackedScene = load("res://assets/animations/guest_idle.glb")

	var poses = [
		{"name": "test_pose_v6_idle", "action": ""},
		{"name": "test_pose_v6_newgame", "action": "new_game"},
		{"name": "test_pose_v6_continue", "action": "continue"},
		{"name": "test_pose_v6_settings", "action": "settings"},
		{"name": "test_pose_v6_quit", "action": "quit"}
	]

	for p in poses:
		var root := Node3D.new()

		var uncle: Node3D = s.instantiate()
		uncle.position = Vector3(0.65, 0.0, 0.0)
		uncle.rotation_degrees = Vector3(0.0, -82.0, 0.0)

		var sk: Skeleton3D = uncle.find_children("*", "Skeleton3D", true, false)[0]
		var ap: AnimationPlayer = uncle.find_children("*", "AnimationPlayer", true, false)[0]
		ap.stop()

		var b_hips = sk.find_bone("mixamorig_Hips")
		var b_spine = sk.find_bone("mixamorig_Spine")
		var b_spine1 = sk.find_bone("mixamorig_Spine1")
		var b_spine2 = sk.find_bone("mixamorig_Spine2")
		var b_neck = sk.find_bone("mixamorig_Neck")
		var b_head = sk.find_bone("mixamorig_Head")
		var b_l_arm = sk.find_bone("mixamorig_LeftArm")
		var b_r_arm = sk.find_bone("mixamorig_RightArm")
		var b_l_fa = sk.find_bone("mixamorig_LeftForeArm")
		var b_r_fa = sk.find_bone("mixamorig_RightForeArm")

		var r_spine1 = sk.get_bone_rest(b_spine1).basis.get_rotation_quaternion()
		var r_spine2 = sk.get_bone_rest(b_spine2).basis.get_rotation_quaternion()
		var r_neck = sk.get_bone_rest(b_neck).basis.get_rotation_quaternion()
		var r_head = sk.get_bone_rest(b_head).basis.get_rotation_quaternion()
		var r_l_arm = sk.get_bone_rest(b_l_arm).basis.get_rotation_quaternion()
		var r_r_arm = sk.get_bone_rest(b_r_arm).basis.get_rotation_quaternion()
		var r_l_fa = sk.get_bone_rest(b_l_fa).basis.get_rotation_quaternion()
		var r_r_fa = sk.get_bone_rest(b_r_fa).basis.get_rotation_quaternion()

		match p["action"]:
			"new_game":
				# Turn upper body slightly toward hallway, head toward player, left arm gestures toward hallway door
				sk.set_bone_pose_rotation(b_spine1, r_spine1 * Quaternion(Vector3.UP, deg_to_rad(8.0)))
				sk.set_bone_pose_rotation(b_spine2, r_spine2 * Quaternion(Vector3.UP, deg_to_rad(10.0)))
				sk.set_bone_pose_rotation(b_head, r_head * Quaternion(Vector3.UP, deg_to_rad(-14.0)))
				# Gesture left arm outward/backward towards the door:
				sk.set_bone_pose_rotation(b_l_arm, r_l_arm * Quaternion(Vector3.FORWARD, deg_to_rad(-22.0)) * Quaternion(Vector3.RIGHT, deg_to_rad(28.0)))
				sk.set_bone_pose_rotation(b_l_fa, r_l_fa * Quaternion(Vector3.RIGHT, deg_to_rad(25.0)))

			"continue":
				# Thoughtful wrist check: left arm lifts up, forearm bends up across chest towards chin, head tilts down to look at watch
				sk.set_bone_pose_rotation(b_spine1, r_spine1 * Quaternion(Vector3.RIGHT, deg_to_rad(2.0)))
				sk.set_bone_pose_rotation(b_head, r_head * Quaternion(Vector3.RIGHT, deg_to_rad(18.0)) * Quaternion(Vector3.UP, deg_to_rad(8.0)))
				# Lift upper arm forward/up:
				sk.set_bone_pose_rotation(b_l_arm, r_l_arm * Quaternion(Vector3.FORWARD, deg_to_rad(20.0)) * Quaternion(Vector3.RIGHT, deg_to_rad(-45.0)))
				# Bend elbow up across chest:
				sk.set_bone_pose_rotation(b_l_fa, r_l_fa * Quaternion(Vector3.FORWARD, deg_to_rad(75.0)))


			"settings":
				# Turn toward radio table on left (Uncle's left/back side):
				sk.set_bone_pose_rotation(b_spine1, r_spine1 * Quaternion(Vector3.UP, deg_to_rad(14.0)))
				sk.set_bone_pose_rotation(b_spine2, r_spine2 * Quaternion(Vector3.UP, deg_to_rad(18.0)))
				sk.set_bone_pose_rotation(b_head, r_head * Quaternion(Vector3.UP, deg_to_rad(18.0)) * Quaternion(Vector3.RIGHT, deg_to_rad(14.0)))
				# Reach left arm down and accurately toward radio dial:
				sk.set_bone_pose_rotation(b_l_arm, r_l_arm * Quaternion(Vector3.FORWARD, deg_to_rad(-8.0)) * Quaternion(Vector3.RIGHT, deg_to_rad(42.0)))
				sk.set_bone_pose_rotation(b_l_fa, r_l_fa * Quaternion(Vector3.RIGHT, deg_to_rad(48.0)))


			"quit":
				# Dead still stare locking eyes directly into the camera lens:
				sk.set_bone_pose_rotation(b_head, r_head * Quaternion(Vector3.UP, deg_to_rad(-8.0)))

		root.add_child(uncle)

		# Room
		var floor_mi := MeshInstance3D.new()
		var f_mesh := BoxMesh.new()
		f_mesh.size = Vector3(14.0, 0.2, 12.0)
		floor_mi.mesh = f_mesh
		floor_mi.position = Vector3(0.0, -0.1, 0.0)
		var floor_mat := StandardMaterial3D.new()
		floor_mat.albedo_color = Color(0.24, 0.21, 0.18)
		floor_mat.roughness = 0.95
		floor_mi.material_override = floor_mat
		root.add_child(floor_mi)

		var wall_back := MeshInstance3D.new()
		var wb_mesh := BoxMesh.new()
		wb_mesh.size = Vector3(14.0, 5.0, 0.3)
		wall_back.mesh = wb_mesh
		wall_back.position = Vector3(0.0, 2.4, -2.5)
		var wall_mat := StandardMaterial3D.new()
		wall_mat.albedo_color = Color(0.38, 0.39, 0.36)
		wall_mat.roughness = 0.92
		wall_back.material_override = wall_mat
		root.add_child(wall_back)

		var wall_side := MeshInstance3D.new()
		var ws_mesh := BoxMesh.new()
		ws_mesh.size = Vector3(0.3, 5.0, 8.0)
		wall_side.mesh = ws_mesh
		wall_side.position = Vector3(2.45, 2.4, 1.0)
		wall_side.material_override = wall_mat
		root.add_child(wall_side)

		# Door
		var door_path := "res://assets/models/doors/door_wood_01.glb"
		if ResourceLoader.exists(door_path):
			var d_scene: PackedScene = load(door_path)
			var door: Node3D = d_scene.instantiate()
			door.position = Vector3(1.15, 0.0, -2.42)
			door.rotation_degrees = Vector3(0.0, -6.0, 0.0)
			root.add_child(door)

		# Table & Radio
		var table_path := "res://assets/interior/props/tableSmall.glb"
		if ResourceLoader.exists(table_path):
			var t_scene: PackedScene = load(table_path)
			var table: Node3D = t_scene.instantiate()
			table.position = Vector3(1.65, 0.0, -0.55)
			root.add_child(table)

		var radio_path := "res://assets/props/interior/radio.glb"
		if ResourceLoader.exists(radio_path):
			var r_scene: PackedScene = load(radio_path)
			var radio: Node3D = r_scene.instantiate()
			radio.position = Vector3(1.65, 0.64, -0.55)
			radio.rotation_degrees = Vector3(0, -32.0, 0)
			root.add_child(radio)

		# Lights
		var lamp := OmniLight3D.new()
		lamp.position = Vector3(1.65, 1.15, -0.55)
		lamp.light_color = Color(1.0, 0.75, 0.45)
		lamp.light_energy = 1.7
		lamp.omni_range = 4.5
		root.add_child(lamp)

		var rim := OmniLight3D.new()
		rim.position = Vector3(0.35, 1.75, -1.5)
		rim.light_color = Color(0.28, 0.38, 0.58)
		rim.light_energy = 1.1
		rim.omni_range = 4.2
		root.add_child(rim)

		var key := DirectionalLight3D.new()
		key.rotation_degrees = Vector3(-25.0, -30.0, 0.0)
		key.light_energy = 0.42
		key.light_color = Color(1.0, 0.88, 0.75)
		root.add_child(key)

		# Camera
		var cam := Camera3D.new()
		cam.position = Vector3(0.0, 1.15, 2.65)
		cam.fov = 43.0
		cam.current = true
		root.add_child(cam)

		get_root().add_child(root)

		for i in range(8):
			await process_frame

		var img: Image = get_root().get_viewport().get_texture().get_image()
		var filename: String = p["name"] + ".png"
		img.save_png("res://evidence/baseline/" + filename)
		print("Saved: ", filename)

		root.queue_free()
		await process_frame

	quit(0)
