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

	var ap: AnimationPlayer = uncle.find_children("*", "AnimationPlayer", true, false)[0]
	var anim: Animation = ap.get_animation("guest_idle")
	# Lock hip translation track so he does not walk off-screen
	for i in range(anim.get_track_count()):
		if anim.track_get_type(i) == Animation.TYPE_POSITION_3D and str(anim.track_get_path(i)).contains("Hips"):
			anim.track_set_enabled(i, false)
			print("Disabled hip translation track ", i)

	ap.play("guest_idle")

	var cam := Camera3D.new()
	cam.fov = 43.0
	cam.position = Vector3(0.0, 1.15, 2.65)
	cam.current = true
	add_child(cam)

	for frame in range(25):
		await get_tree().process_frame

	var img := get_viewport().get_texture().get_image()
	if img:
		img.save_png("res://evidence/baseline/test_native_idle.png")
		print("Saved test_native_idle.png!")
	get_tree().quit()
