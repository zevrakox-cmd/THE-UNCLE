extends Node3D

func _ready() -> void:
	var env := WorldEnvironment.new()
	var e := Environment.new()
	e.background_mode = Environment.BG_COLOR
	e.background_color = Color(0.1, 0.1, 0.12)
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color = Color(0.4, 0.38, 0.35)
	env.environment = e
	add_child(env)

	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-30, -35, 0)
	sun.light_energy = 1.6
	sun.light_color = Color(1.0, 0.85, 0.7)
	add_child(sun)

	var uncle_scene: PackedScene = load("res://assets/animations/guest_idle.glb")
	var uncle: Node3D = uncle_scene.instantiate()
	uncle.position = Vector3(0.55, 0.0, 0.1)
	uncle.rotation_degrees = Vector3(0, -92.0, 0)
	add_child(uncle)

	var skeleton: Skeleton3D = uncle.find_children("*", "Skeleton3D", true, false)[0]
	var head_bone = skeleton.find_bone("mixamorig_Head")
	var neck_bone = skeleton.find_bone("mixamorig_Neck")
	var l_arm = skeleton.find_bone("mixamorig_LeftArm")
	var l_forearm = skeleton.find_bone("mixamorig_LeftForeArm")

	var rest_head = skeleton.get_bone_rest(head_bone).basis.get_rotation_quaternion()
	var rest_neck = skeleton.get_bone_rest(neck_bone).basis.get_rotation_quaternion()
	var rest_l_arm = skeleton.get_bone_rest(l_arm).basis.get_rotation_quaternion()
	var rest_l_forearm = skeleton.get_bone_rest(l_forearm).basis.get_rotation_quaternion()

	# Let's test a downward nod: In Armature coordinates, let's see which axis points down/chin to chest
	# Try Vector3(0, 0, 1) or Vector3(1, 0, 0) or Vector3(-1, 0, 0)
	var nod := Quaternion(Vector3.FORWARD, deg_to_rad(20.0))
	skeleton.set_bone_pose_rotation(head_bone, rest_head * nod)

	var cam := Camera3D.new()
	cam.fov = 43.0
	cam.position = Vector3(0.0, 1.15, 2.65)
	cam.current = true
	add_child(cam)

	for i in range(15):
		await get_tree().process_frame

	var img := get_viewport().get_texture().get_image()
	if img:
		img.save_png("res://evidence/baseline/test_nod_forward.png")
		print("Saved test_nod_forward.png")
	get_tree().quit()
