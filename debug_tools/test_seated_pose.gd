extends SceneTree

func _init():
	var root_node = Node3D.new()
	root.add_child(root_node)
	
	# Load Uncle
	var uncle_scene: PackedScene = load("res://assets/animations/guest_idle.glb")
	var uncle = uncle_scene.instantiate()
	uncle.name = "Uncle"
	root_node.add_child(uncle)
	
	var sk: Skeleton3D = null
	for c in uncle.find_children("*", "Skeleton3D", true, false):
		sk = c
		break
		
	var b_hips = sk.find_bone("mixamorig_Hips")
	var b_l_upleg = sk.find_bone("mixamorig_LeftUpLeg")
	var b_r_upleg = sk.find_bone("mixamorig_RightUpLeg")
	var b_l_leg = sk.find_bone("mixamorig_LeftLeg")
	var b_r_leg = sk.find_bone("mixamorig_RightLeg")
	var b_spine = sk.find_bone("mixamorig_Spine")
	var b_spine1 = sk.find_bone("mixamorig_Spine1")
	var b_l_arm = sk.find_bone("mixamorig_LeftArm")
	var b_r_arm = sk.find_bone("mixamorig_RightArm")
	var b_l_fa = sk.find_bone("mixamorig_LeftForeArm")
	var b_r_fa = sk.find_bone("mixamorig_RightForeArm")
	var b_head = sk.find_bone("mixamorig_Head")
	
	var r_hips = sk.get_bone_rest(b_hips).origin
	var r_l_upleg = sk.get_bone_rest(b_l_upleg).basis.get_rotation_quaternion()
	var r_r_upleg = sk.get_bone_rest(b_r_upleg).basis.get_rotation_quaternion()
	var r_l_leg = sk.get_bone_rest(b_l_leg).basis.get_rotation_quaternion()
	var r_r_leg = sk.get_bone_rest(b_r_leg).basis.get_rotation_quaternion()
	var r_l_arm = sk.get_bone_rest(b_l_arm).basis.get_rotation_quaternion()
	var r_r_arm = sk.get_bone_rest(b_r_arm).basis.get_rotation_quaternion()
	var r_l_fa = sk.get_bone_rest(b_l_fa).basis.get_rotation_quaternion()
	var r_r_fa = sk.get_bone_rest(b_r_fa).basis.get_rotation_quaternion()
	
	# Apply seated pose:
	# 1. Hips lower by ~0.44m (down to chair seat)
	sk.set_bone_pose_position(b_hips, r_hips + Vector3(0.0, -0.44, 0.0))
	
	# 2. Thighs forward 85 deg
	sk.set_bone_pose_rotation(b_l_upleg, r_l_upleg * Quaternion(Vector3.RIGHT, deg_to_rad(85.0)))
	sk.set_bone_pose_rotation(b_r_upleg, r_r_upleg * Quaternion(Vector3.RIGHT, deg_to_rad(85.0)))
	
	# 3. Knees down -85 deg
	sk.set_bone_pose_rotation(b_l_leg, r_l_leg * Quaternion(Vector3.RIGHT, deg_to_rad(-85.0)))
	sk.set_bone_pose_rotation(b_r_leg, r_r_leg * Quaternion(Vector3.RIGHT, deg_to_rad(-85.0)))
	
	# 4. Arms rest on tabletop / lap
	sk.set_bone_pose_rotation(b_l_arm, r_l_arm * Quaternion(Vector3.RIGHT, deg_to_rad(30.0)) * Quaternion(Vector3.FORWARD, deg_to_rad(-10.0)))
	sk.set_bone_pose_rotation(b_r_arm, r_r_arm * Quaternion(Vector3.RIGHT, deg_to_rad(30.0)) * Quaternion(Vector3.FORWARD, deg_to_rad(10.0)))
	sk.set_bone_pose_rotation(b_l_fa, r_l_fa * Quaternion(Vector3.RIGHT, deg_to_rad(55.0)))
	sk.set_bone_pose_rotation(b_r_fa, r_r_fa * Quaternion(Vector3.RIGHT, deg_to_rad(55.0)))
	
	# Place Uncle at Chair_04 position facing the table (+X direction):
	uncle.position = Vector3(6.39, 0.6114, -6.89)
	uncle.rotation_degrees = Vector3(0, 0.0, 0)
	
	# Floor
	var floor_mi = MeshInstance3D.new()
	var f_box = BoxMesh.new()
	f_box.size = Vector3(10.0, 0.1, 10.0)
	floor_mi.mesh = f_box
	floor_mi.position = Vector3(7.5, 0.56, -7.0)
	root_node.add_child(floor_mi)
	
	# Chair
	var chair_path = "res://assets/interior/props/chair.glb"
	if ResourceLoader.exists(chair_path):
		var ch_scene: PackedScene = load(chair_path)
		var chair = ch_scene.instantiate()
		chair.position = Vector3(6.39, 0.6114, -6.89)
		chair.rotation_degrees = Vector3(0, 90.0, 0)
		root_node.add_child(chair)
		
	# Table
	var table_box = MeshInstance3D.new()
	var t_mesh = BoxMesh.new()
	t_mesh.size = Vector3(1.2, 0.75, 1.8)
	table_box.mesh = t_mesh
	table_box.position = Vector3(7.57, 0.6114 + 0.375, -6.89)
	root_node.add_child(table_box)
	
	# Light
	var light = OmniLight3D.new()
	light.position = Vector3(7.57, 2.7, -6.81)
	light.light_energy = 2.0
	light.omni_range = 6.0
	root_node.add_child(light)
	
	# Camera looking from Aarav's seated viewpoint across table
	var cam = Camera3D.new()
	cam.position = Vector3(8.70, 0.6114 + 0.85, -6.89)
	cam.current = true
	cam.look_at_from_position(cam.position, Vector3(6.39, 0.6114 + 0.85, -6.89), Vector3.UP)
	root_node.add_child(cam)
	
	# Viewport capture
	var vp = SubViewport.new()
	vp.size = Vector2i(1280, 720)
	root.add_child(vp)
	
	for i in range(15):
		await process_frame
		
	var img = root.get_viewport().get_texture().get_image()
	img.save_png("res://evidence/baseline/test_seated_uncle.png")
	print("Saved test_seated_uncle.png")
	quit(0)
