@tool
extends SceneTree

func _init() -> void:
	var vp := SubViewport.new()
	vp.size = Vector2i(1280, 720)
	vp.own_world_3d = true
	root.add_child(vp)

	var scene: PackedScene = load("res://assets/animations/guest_idle.glb")
	var uncle: Node3D = scene.instantiate()
	uncle.position = Vector3(0.55, 0.0, 0.1)
	uncle.rotation_degrees = Vector3(0.0, -92.0, 0.0)
	vp.add_child(uncle)

	var ap: AnimationPlayer = uncle.find_children("*", "AnimationPlayer", true, false)[0]
	var anim: Animation = ap.get_animation("guest_idle")
	anim.loop_mode = Animation.LOOP_LINEAR
	# Disable the translation track 0 so it does not displace hips by 10 meters!
	anim.track_set_enabled(0, false)
	ap.play("guest_idle")

	# Add camera and light
	var cam := Camera3D.new()
	cam.fov = 43.0
	cam.position = Vector3(0.0, 1.15, 2.65)
	cam.current = true
	vp.add_child(cam)

	var light := DirectionalLight3D.new()
	light.position = Vector3(1, 2, 2)
	vp.add_child(light)

	for i in range(15):
		await process_frame

	var sk: Skeleton3D = uncle.find_children("*", "Skeleton3D", true, false)[0]
	var hips = sk.find_bone("mixamorig_Hips")
	print("Hips pose position: ", sk.get_bone_pose_position(hips))
	print("Uncle global position: ", uncle.global_position)
	var mi: MeshInstance3D = uncle.find_children("*", "MeshInstance3D", true, false)[0]
	print("Mesh AABB: ", mi.get_aabb())

	var img := vp.get_texture().get_image()
	img.save_png("res://evidence/baseline/test_uncle_sanitized.png")
	print("Saved test_uncle_sanitized.png!")
	quit(0)
